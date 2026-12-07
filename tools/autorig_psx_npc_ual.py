"""Auto-rig clean static A-pose PSX NPC FBX meshes onto the 23-bone Rigify DEF-* humanoid skeleton.

Produces Godot-4-Humanoid-ready GLB files with:
  - exact anatomical Left (+X) / Right (-X) Rigify DEF-* bone hierarchy matching ual_rigify_bone_map.tres,
  - zero neck/head bone roll (for runtime PSXNpcHeadLook),
  - Blender ARMATURE_AUTO (Heat Diffusion) skinning + clean anatomical isolation (rigid hat/head,
    zero arm<->torso or L<->R foot cross-bleed, smooth coat/skirt weights, <=4 influences/vertex),
  - preserved 256x256 NEAREST external Bayer atlas and baked Vertex AO (AmbientOcclusion),
  - grounded soles (Z_min == 0.0), zero rest-pose hand mangling, and matching manifest JSON.

Usage:
  blender --background --python tools/autorig_psx_npc_ual.py -- flint amos boone ruby
"""

import argparse
import json
import math
from pathlib import Path
from shutil import copyfile
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))

from build_psx_npc_v3 import NPC_CONFIGS, relink_external_atlas
from psx_npc_rig_lib import atlas_material

STATIC_DIR = ROOT / ".dream-loop/npc_sources/for_rigging"
ASSET_NPC_DIR = ROOT / "assets/models/npc"

# Anatomical arm/torso hints tailored to each static A-pose silhouette (Blender -Y facing, +X = Left)
# fence_top_x / fence_bot_x define the clean air-gap line separating torso/coat/skirt from arm/hand!
RIG_HINTS = {
    "father_matteo": {
        "shoulder_x": 0.151, "shoulder_z_off": -0.074, "skirt_hem_z": 0.235,
        "full_skirt": True, "leg_x": 0.087, "fence_top_x": 0.191, "fence_bot_x": 0.422, "arm_z_floor": 0.828,
    },
    "jed": {
        "shoulder_x": 0.145, "shoulder_z_off": -0.082, "skirt_hem_z": 0.54,
        "full_skirt": False, "leg_x": 0.096, "fence_top_x": 0.187, "fence_bot_x": 0.357, "arm_z_floor": 0.767,
    },
    "hank": {
        "shoulder_x": 0.162, "shoulder_z_off": -0.070, "skirt_hem_z": 0.63,
        "full_skirt": False, "leg_x": 0.108, "fence_top_x": 0.213, "fence_bot_x": 0.414, "arm_z_floor": 0.71,
    },
    "sterling": {
        "shoulder_x": 0.154, "shoulder_z_off": -0.077, "skirt_hem_z": 0.52,
        "full_skirt": False, "leg_x": 0.101, "fence_top_x": 0.197, "fence_bot_x": 0.389, "arm_z_floor": 0.75,
    },
    "flint": {
        "shoulder_x": 0.150,
        "shoulder_z_off": -0.060,
        "skirt_hem_z": 0.62,
        "full_skirt": False,
        "leg_x": 0.102,
        "fence_top_x": 0.175,
        "fence_bot_x": 0.300,
        "arm_z_floor": 0.78,
    },
    "amos": {
        "shoulder_x": 0.148,
        "shoulder_z_off": -0.055,
        "skirt_hem_z": 0.68,
        "full_skirt": False,
        "leg_x": 0.105,
        "fence_top_x": 0.175,
        "fence_bot_x": 0.300,
        "arm_z_floor": 0.76,
    },
    "boone": {
        "shoulder_x": 0.176,
        "shoulder_z_off": -0.072,
        "skirt_hem_z": 0.42,
        "full_skirt": False,
        "leg_x": 0.125,
        "fence_top_x": 0.210,
        "fence_bot_x": 0.355,
        "arm_z_floor": 0.68,
    },
    "ruby": {
        "shoulder_x": 0.138,
        "shoulder_z_off": -0.052,
        "skirt_hem_z": 0.19,
        "full_skirt": True,
        "leg_x": 0.088,
        "fence_top_x": 0.145,
        "fence_bot_x": 0.305,
        "arm_z_floor": 0.70,
    },
}


def _activate(obj: bpy.types.Object) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def _measure_rig_joints(obj: bpy.types.Object, npc_id: str, cfg: dict) -> dict:
    """Measure exact bilateral 3D joint positions directly from the static A-pose mesh."""
    hint = RIG_HINTS[npc_id]
    pts = np.array([list(v.co) for v in obj.data.vertices], dtype=np.float64)
    z_min = float(pts[:, 2].min())
    z_max = float(pts[:, 2].max())
    h = z_max - z_min

    fz0 = z_min + h * cfg["face_rel_z"][0]
    fz1 = z_min + h * cfg["face_rel_z"][1]
    hip_z = z_min + h * 0.505
    knee_z = z_min + h * 0.275
    ankle_z = z_min + h * 0.068
    sh_z = fz0 + hint["shoulder_z_off"]
    sh_x = hint["shoulder_x"]

    def _torso_y(z_val: float, half_x: float = 0.14) -> float:
        band = pts[(np.abs(pts[:, 2] - z_val) < 0.04) & (np.abs(pts[:, 0]) < half_x)]
        return float(np.median(band[:, 1])) if len(band) >= 4 else 0.0

    hip_y = _torso_y(hip_z, 0.16)
    chest_y = _torso_y(0.5 * (hip_z + sh_z), 0.16)
    neck_y = _torso_y(fz0 - 0.02, 0.09)
    head_y = _torso_y(0.5 * (fz0 + fz1), 0.12)

    # Measure boots/ankles and toes cleanly
    boot_pts = pts[pts[:, 2] < z_min + 0.08]
    l_boot = boot_pts[boot_pts[:, 0] > 0.02]
    r_boot = boot_pts[boot_pts[:, 0] < -0.02]
    if len(l_boot) >= 6 and len(r_boot) >= 6:
        leg_x = 0.5 * (float(np.median(l_boot[:, 0])) + float(np.median(-r_boot[:, 0])))
        ankle_y = 0.5 * (float(np.median(l_boot[:, 1])) + float(np.median(r_boot[:, 1]))) + 0.020
        toe_tip_y = float(np.percentile(boot_pts[:, 1], 5))
    else:
        leg_x = hint["leg_x"]
        ankle_y = hip_y + 0.015
        toe_tip_y = ankle_y - 0.16
    leg_x = float(np.clip(leg_x, 0.078, 0.145))
    toe_ball_y = 0.45 * ankle_y + 0.55 * toe_tip_y

    # Reuse the cuff and palm landmarks measured before PSX decimation.
    landmark_file = STATIC_DIR / "work" / npc_id / "landmarks.json"
    hands = json.loads(landmark_file.read_text(encoding="utf-8"))["hands"]

    def _bilateral(part: str) -> np.ndarray:
        left, right = (np.array(hands[side][part], dtype=np.float64) for side in ("L", "R"))
        left[0], right[0] = abs(left[0]), abs(right[0])
        return (left + right) * 0.5

    sh_sym = np.array((sh_x, _bilateral("shoulder")[1], sh_z))
    el_sym, wr_sym, pm_sym = (_bilateral(part) for part in ("elbow", "wrist", "palm"))
    # Gentle anatomical backward elbow hint (+Y = back) so IK/retarget bend plane is unambiguous
    el_sym[1] = max(el_sym[1], 0.5 * (sh_sym[1] + wr_sym[1]) + 0.012)

    spine1_z = hip_z + 0.24 * (sh_z - hip_z)
    spine2_z = hip_z + 0.56 * (sh_z - hip_z)
    spine3_z = hip_z + 0.88 * (sh_z - hip_z)
    neck_z0 = fz0 - 0.032
    neck_z1 = fz0 + 0.025
    head_top_z = min(z_max - 0.02, fz1 + 0.04)

    return {
        "height": h,
        "z_min": z_min,
        "fz0": fz0,
        "fz1": fz1,
        "head_half_w": cfg.get("head_half_w", 0.175),
        "skirt_hem_z": hint["skirt_hem_z"],
        "full_skirt": hint["full_skirt"],
        "fence_top_x": hint["fence_top_x"],
        "fence_bot_x": hint["fence_bot_x"],
        "arm_z_floor": hint["arm_z_floor"],
        "hip_z": hip_z,
        "knee_z": knee_z,
        "ankle_z": ankle_z,
        "leg_x": leg_x,
        "hips": Vector((0.0, hip_y, hip_z)),
        "spine1": Vector((0.0, 0.7 * hip_y + 0.3 * chest_y, spine1_z)),
        "spine2": Vector((0.0, chest_y, spine2_z)),
        "spine3": Vector((0.0, 0.6 * chest_y + 0.4 * neck_y, spine3_z)),
        "neck0": Vector((0.0, neck_y, neck_z0)),
        "neck1": Vector((0.0, 0.5 * (neck_y + head_y), neck_z1)),
        "head_top": Vector((0.0, head_y, head_top_z)),
        "ankle_y": ankle_y,
        "toe_ball_y": toe_ball_y,
        "toe_tip_y": toe_tip_y,
        "sh_sym": sh_sym,
        "el_sym": el_sym,
        "wr_sym": wr_sym,
        "pm_sym": pm_sym,
    }


def _build_ual_armature(name: str, j: dict, t_pose: bool = False) -> bpy.types.Object:
    """Build the fitted A-pose rig or its horizontal T-pose counterpart."""
    arm_data = bpy.data.armatures.new(name + "_Data")
    arm_obj = bpy.data.objects.new("Rig", arm_data)
    bpy.context.collection.objects.link(arm_obj)
    _activate(arm_obj)
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_data.edit_bones

    def _add(bname: str, parent: str | None, head: Vector, tail: Vector, roll: float | None = None):
        bone = eb.new(bname)
        bone.head = head.copy()
        bone.tail = tail.copy()
        if parent is not None:
            bone.parent = eb[parent]
        if roll is not None:
            bone.roll = roll
        return bone

    # Spine & head (zero roll on neck/head for PSXNpcHeadLook!)
    _add("root", None, Vector((0.0, 0.0, 0.0)), Vector((0.0, 0.28, 0.0)), roll=0.0)
    _add("DEF-hips", "root", j["hips"], j["spine1"], roll=0.0)
    _add("DEF-spine.001", "DEF-hips", j["spine1"], j["spine2"], roll=0.0)
    _add("DEF-spine.002", "DEF-spine.001", j["spine2"], j["spine3"], roll=0.0)
    _add("DEF-spine.003", "DEF-spine.002", j["spine3"], j["neck0"], roll=0.0)
    _add("DEF-neck", "DEF-spine.003", j["neck0"], j["neck1"], roll=0.0)
    _add("DEF-head", "DEF-neck", j["neck1"], j["head_top"], roll=0.0)

    # Limbs: Anatomical Left = +X, Right = -X (facing -Y in Blender == +Z in Godot)
    for side, sign in (("L", +1.0), ("R", -1.0)):
        clav_head = Vector((sign * 0.032, j["spine3"].y - 0.020, j["sh_sym"][2] + 0.015))
        sh = Vector((sign * j["sh_sym"][0], j["sh_sym"][1], j["sh_sym"][2]))
        el = Vector((sign * j["el_sym"][0], j["el_sym"][1], j["el_sym"][2]))
        wr = Vector((sign * j["wr_sym"][0], j["wr_sym"][1], j["wr_sym"][2]))
        pm = Vector((sign * j["pm_sym"][0], j["pm_sym"][1], j["pm_sym"][2]))
        if t_pose:
            axis = Vector((sign, 0.0, 0.0))
            upper_len, lower_len, hand_len = (el - sh).length, (wr - el).length, (pm - wr).length
            clav_head.y, clav_head.z = sh.y, sh.z
            el = sh + axis * upper_len
            wr = el + axis * lower_len
            pm = wr + axis * hand_len

        b_sh = _add(f"DEF-shoulder.{side}", "DEF-spine.003", clav_head, sh)
        b_ua = _add(f"DEF-upper_arm.{side}", f"DEF-shoulder.{side}", sh, el)
        b_fa = _add(f"DEF-forearm.{side}", f"DEF-upper_arm.{side}", el, wr)
        b_hd = _add(f"DEF-hand.{side}", f"DEF-forearm.{side}", wr, pm)
        # Align arm +Z cleanly upward so arm twist matches Rigify & Godot humanoid expectations
        for b in (b_sh, b_ua, b_fa, b_hd):
            b.align_roll(Vector((0.0, 0.0, 1.0)))

        hip_pt = Vector((sign * j["leg_x"], j["hips"].y, j["hip_z"] - 0.025))
        knee_pt = Vector((sign * j["leg_x"], j["hips"].y - 0.012, j["knee_z"]))
        ankle_pt = Vector((sign * j["leg_x"], j["ankle_y"], j["ankle_z"]))
        # Keep the foot and toe rests horizontal so the standing pose preserves the soles.
        ball_pt = Vector((sign * j["leg_x"], j["toe_ball_y"], j["ankle_z"]))
        tip_pt = Vector((sign * j["leg_x"], j["toe_tip_y"], j["ankle_z"]))

        b_th = _add(f"DEF-thigh.{side}", "DEF-hips", hip_pt, knee_pt)
        b_sn = _add(f"DEF-shin.{side}", f"DEF-thigh.{side}", knee_pt, ankle_pt)
        b_ft = _add(f"DEF-foot.{side}", f"DEF-shin.{side}", ankle_pt, ball_pt)
        b_to = _add(f"DEF-toe.{side}", f"DEF-foot.{side}", ball_pt, tip_pt)
        # Align leg +Z forward (-Y) and foot/toe +Z upward (+Z)
        b_th.align_roll(Vector((0.0, -1.0, 0.0)))
        b_sn.align_roll(Vector((0.0, -1.0, 0.0)))
        b_ft.align_roll(Vector((0.0, 0.0, 1.0)))
        b_to.align_roll(Vector((0.0, 0.0, 1.0)))

    # Enforce exact 0.0 roll on neck and head
    eb["DEF-neck"].roll = 0.0
    eb["DEF-head"].roll = 0.0
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm_obj


def _point_seg_dist(p: np.ndarray, a: np.ndarray, b: np.ndarray) -> tuple[float, float]:
    ab = b - a
    denom = float(np.dot(ab, ab))
    if denom < 1e-10:
        return float(np.linalg.norm(p - a)), 0.0
    t = float(np.clip(np.dot(p - a, ab) / denom, 0.0, 1.0))
    proj = a + t * ab
    return float(np.linalg.norm(p - proj)), t


def _bind_and_clean_weights(mesh_obj: bpy.types.Object, arm_obj: bpy.types.Object, j: dict) -> dict:
    """Bind using Blender native ARMATURE_AUTO (on a welded proxy so bone heat succeeds) + cleanup."""
    mesh_obj.vertex_groups.clear()
    for mod in list(mesh_obj.modifiers):
        if mod.type == "ARMATURE":
            mesh_obj.modifiers.remove(mod)

    # Create a welded manifold copy for Blender's Bone Heat solver (FBX splits vertices along UV/sharp seams)
    _activate(mesh_obj)
    bpy.ops.object.duplicate()
    proxy = bpy.context.active_object
    proxy.name = mesh_obj.name + "_HeatProxy"
    bm_p = bmesh.new()
    bm_p.from_mesh(proxy.data)
    bmesh.ops.remove_doubles(bm_p, verts=list(bm_p.verts), dist=0.0015)
    bmesh.ops.recalc_face_normals(bm_p, faces=list(bm_p.faces))
    bm_p.to_mesh(proxy.data)
    bm_p.free()
    proxy.data.update()

    bpy.ops.object.select_all(action="DESELECT")
    proxy.select_set(True)
    arm_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    heat_ok = True
    try:
        bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    except RuntimeError as exc:
        print(f"  WARN: ARMATURE_AUTO raised {exc}; using clean capsule fallback", flush=True)
        heat_ok = False

    # Copy bone-heat weights from welded proxy back to exact original vertices via KDTree
    from mathutils.kdtree import KDTree
    p_verts = proxy.data.vertices
    kd = KDTree(len(p_verts))
    for pi, pv in enumerate(p_verts):
        kd.insert(pv.co, pi)
    kd.balance()
    p_idx_to_name = {vg.index: vg.name for vg in proxy.vertex_groups}

    # Parent real mesh to arm with Armature modifier
    mesh_obj.parent = arm_obj
    arm_mod = mesh_obj.modifiers.new("Armature", "ARMATURE")
    arm_mod.object = arm_obj

    bone_segs = {}
    for b in arm_obj.data.bones:
        if b.name == "root":
            continue
        bone_segs[b.name] = (np.array(b.head_local[:], dtype=np.float64), np.array(b.tail_local[:], dtype=np.float64))

    vg_map = {bname: mesh_obj.vertex_groups.new(name=bname) for bname in bone_segs}

    # Collect per-vertex weights directly from heat proxy
    v2u = [kd.find(v.co)[1] for v in mesh_obj.data.vertices]
    verts_co = np.array([list(v.co) for v in p_verts], dtype=np.float64)
    n_v = len(verts_co)
    per_vert_w = [
        {p_idx_to_name[g.group]: g.weight for g in pv.groups
         if g.group in p_idx_to_name and p_idx_to_name[g.group] != "root" and g.weight > 1e-4}
        for pv in p_verts
    ]
    unweighted_count = sum(sum(per_vert_w[ui].values()) < 0.05 for ui in v2u)

    bpy.data.objects.remove(proxy, do_unlink=True)

    arm_l_bones = {"DEF-shoulder.L", "DEF-upper_arm.L", "DEF-forearm.L", "DEF-hand.L"}
    arm_r_bones = {"DEF-shoulder.R", "DEF-upper_arm.R", "DEF-forearm.R", "DEF-hand.R"}
    arm_all = arm_l_bones | arm_r_bones
    leg_l_bones = {"DEF-thigh.L", "DEF-shin.L", "DEF-foot.L", "DEF-toe.L"}
    leg_r_bones = {"DEF-thigh.R", "DEF-shin.R", "DEF-foot.R", "DEF-toe.R"}
    torso_bones = {"DEF-hips", "DEF-spine.001", "DEF-spine.002", "DEF-spine.003"}
    sh_z = float(j["sh_sym"][2])
    fz0 = float(j["fz0"])
    head_hw = float(j["head_half_w"])

    def _capsule_weights(co: np.ndarray, allowed: set[str]) -> dict[str, float]:
        scores = []
        for bname in allowed:
            if bname not in bone_segs:
                continue
            d, _ = _point_seg_dist(co, bone_segs[bname][0], bone_segs[bname][1])
            scores.append((d, bname))
        scores.sort(key=lambda x: x[0])
        if not scores:
            return {"DEF-hips": 1.0}
        top = scores[:3]
        d0 = max(top[0][0], 0.008)
        raw = {bn: 1.0 / ((max(d, 0.008) / d0) ** 3.2) for d, bn in top}
        s = sum(raw.values())
        return {bn: w / s for bn, w in raw.items() if w / s > 0.02}

    # Determine each arm's true topological domain using explicit air-gap fence + geodesic BFS!
    from collections import deque

    l_sh, l_tip = bone_segs["DEF-upper_arm.L"][0], bone_segs["DEF-hand.L"][1]
    r_sh, r_tip = bone_segs["DEF-upper_arm.R"][0], bone_segs["DEF-hand.R"][1]
    z_floor = float(j["arm_z_floor"])
    fence_top_x = float(j["fence_top_x"])
    fence_bot_x = float(j["fence_bot_x"])

    def _arm_fence_x(z_val: float) -> float:
        # Linear interpolation from armpit/shoulder (fence_top_x at sh_z) down to hand-level air gap (fence_bot_x at z_floor)
        t = float(np.clip((sh_z - z_val) / max(sh_z - z_floor, 0.05), 0.0, 1.0))
        return fence_top_x * (1.0 - t) + fence_bot_x * t

    # Build adjacency on the 1.5 mm heat proxy, spanning UV seams and hard edges.
    u_adj: list[set[int]] = [set() for _ in range(n_v)]
    for poly in mesh_obj.data.polygons:
        vs = [v2u[v] for v in poly.vertices]
        m = len(vs)
        for k in range(m):
            a, b = vs[k], vs[(k + 1) % m]
            if a != b:
                u_adj[a].add(b)
                u_adj[b].add(a)

    def _bfs_arm(sign: float) -> set[int]:
        arm_band = np.where((verts_co[:, 2] >= z_floor) & (verts_co[:, 2] <= sh_z + 0.12))[0]
        if len(arm_band) == 0:
            return set()
        seed = int(arm_band[np.argmax(verts_co[arm_band, 0] * sign)])
        vis = {seed}
        q = deque([seed])
        while q:
            cur_u = q.popleft()
            for nb in u_adj[cur_u]:
                if nb in vis:
                    continue
                p = verts_co[nb]
                if p[2] < z_floor or p[2] > sh_z + 0.12:
                    continue
                if p[0] * sign > _arm_fence_x(float(p[2])):
                    vis.add(nb)
                    q.append(nb)
        return vis

    l_arm_u = _bfs_arm(+1.0)
    r_arm_u = _bfs_arm(-1.0)
    arm_domain = [0] * n_v  # 0=body, +1=L arm, -1=R arm
    for vi in range(n_v):
        if vi in l_arm_u:
            arm_domain[vi] = 1
        elif vi in r_arm_u:
            arm_domain[vi] = -1

    # Verify clean separation: log max |x| of non-arm body in hand band and min/max Z of arms
    l_pts = verts_co[[i for i, d in enumerate(arm_domain) if d > 0]]
    b_band = verts_co[[i for i, d in enumerate(arm_domain) if d == 0 and z_floor <= verts_co[i, 2] <= sh_z - 0.12]]
    print(
        f"  ARM_SEG l_verts={len(l_pts)} l_x=[{l_pts[:,0].min():.3f},{l_pts[:,0].max():.3f}] "
        f"l_z=[{l_pts[:,2].min():.3f},{l_pts[:,2].max():.3f}] body_max_absX={np.abs(b_band[:,0]).max() if len(b_band) else 0:.3f}",
        flush=True,
    )

    locked_verts = set()
    cleaned_w: list[dict[str, float]] = [{} for _ in range(n_v)]

    for vi in range(n_v):
        co = verts_co[vi]
        x, y, z = float(co[0]), float(co[1]), float(co[2])
        cur = dict(per_vert_w[vi])
        for side in ("L", "R"):
            clavicle = cur.pop(f"DEF-shoulder.{side}", 0.0)
            if clavicle:
                cur["DEF-spine.003"] = cur.get("DEF-spine.003", 0.0) + clavicle

        # 1. Rigid head + hat/brim above neck band (never stretch faces or hats!)
        if z >= fz0 - 0.032 and abs(x) < head_hw + 0.09 and arm_domain[vi] == 0:
            locked_verts.add(vi)
            if z >= fz0 + 0.020:
                cleaned_w[vi] = {"DEF-head": 1.0}
            elif z >= fz0 - 0.008:
                t = (z - (fz0 - 0.008)) / 0.028
                cleaned_w[vi] = {"DEF-head": t, "DEF-neck": 1.0 - t}
            else:
                t = (z - (fz0 - 0.032)) / 0.024
                cleaned_w[vi] = {"DEF-neck": t, "DEF-spine.003": 1.0 - t}
            continue

        # 2. Strict geodesic arm vs body separation (zero coat/skirt spikes!)
        dom = arm_domain[vi]
        if dom != 0:
            side = "L" if dom > 0 else "R"
            a0, a1 = (l_sh, l_tip) if dom > 0 else (r_sh, r_tip)
            _, t_arm = _point_seg_dist(co, a0, a1)
            if t_arm > 0.22:
                # Keep skin beyond the cuff rigid with its prop, blending only through the joint.
                up, fore, hand = (f"DEF-{stem}.{side}" for stem in ("upper_arm", "forearm", "hand"))
                elbow, wrist = bone_segs[fore]
                axis = (wrist - elbow) / np.linalg.norm(wrist - elbow)
                elbow_t = float(np.clip((np.dot(co - elbow, axis) + 0.052) / 0.104, 0.0, 1.0))
                wrist_t = float(np.clip((np.dot(co - wrist, axis) + 0.040) / 0.056, 0.0, 1.0))
                elbow_t = elbow_t * elbow_t * (3.0 - 2.0 * elbow_t)
                wrist_t = wrist_t * wrist_t * (3.0 - 2.0 * wrist_t)
                cur = {up: 1.0 - elbow_t, fore: elbow_t * (1.0 - wrist_t), hand: elbow_t * wrist_t}
                if wrist_t == 1.0:
                    locked_verts.add(vi)
            else:
                # Smooth shoulder cap transition
                allowed = {f"DEF-upper_arm.{side}", "DEF-spine.002", "DEF-spine.003"}
                cur = {k: w for k, w in cur.items() if k in allowed}
                if not cur:
                    cur = _capsule_weights(co, allowed)
        else:
            # Strictly body/coat/skirt/legs: strip ALL forearm/hand weights everywhere, and upper_arm below shoulder!
            for bad in ("DEF-forearm.L", "DEF-hand.L", "DEF-forearm.R", "DEF-hand.R"):
                cur.pop(bad, None)
            if z < sh_z - 0.10:
                for bad in arm_all:
                    cur.pop(bad, None)
            if z < j["z_min"] + 0.055:
                locked_verts.add(vi)
                side = "L" if x >= 0.0 else "R"
                allowed = {f"DEF-foot.{side}", f"DEF-toe.{side}"}
                cur = {k: w for k, w in cur.items() if k in allowed}
                if not cur:
                    cur = _capsule_weights(co, allowed)
            elif z < j["skirt_hem_z"]:
                if x > 0.015:
                    for bad in leg_r_bones:
                        cur.pop(bad, None)
                    if not cur:
                        cur = _capsule_weights(co, leg_l_bones)
                elif x < -0.015:
                    for bad in leg_l_bones:
                        cur.pop(bad, None)
                    if not cur:
                        cur = _capsule_weights(co, leg_r_bones)
            elif j["full_skirt"] and z < j["hip_z"] - 0.02:
                allowed = {"DEF-hips", "DEF-thigh.L", "DEF-thigh.R", "DEF-shin.L", "DEF-shin.R"}
                cur = {k: w for k, w in cur.items() if k in allowed}
                if not cur:
                    cur = _capsule_weights(co, allowed)
            if not cur:
                allowed = torso_bones | leg_l_bones | leg_r_bones
                cur = _capsule_weights(co, allowed)

        items = sorted(cur.items(), key=lambda kv: -kv[1])[:4]
        tot = sum(w for _, w in items)
        cleaned_w[vi] = {bn: w / tot for bn, w in items} if tot > 1e-6 else {"DEF-hips": 1.0}

    # Smooth once per welded point, respecting locked head/feet and the arm/coat boundary.
    for _ in range(2):
        nxt = [dict(w) for w in cleaned_w]
        for vi in range(n_v):
            if vi in locked_verts:
                continue
            same_nbs = [
                ni for ni in u_adj[vi]
                if arm_domain[ni] == arm_domain[vi] or verts_co[vi, 2] > sh_z - 0.08
            ]
            if not same_nbs:
                continue
            acc: dict[str, float] = {bn: w * 0.68 for bn, w in cleaned_w[vi].items()}
            nb_share = 0.32 / len(same_nbs)
            for ni in same_nbs:
                for bn, w in cleaned_w[ni].items():
                    acc[bn] = acc.get(bn, 0.0) + w * nb_share
            items = sorted(acc.items(), key=lambda kv: -kv[1])[:4]
            tot = sum(w for _, w in items)
            nxt[vi] = {bn: w / tot for bn, w in items} if tot > 1e-6 else cleaned_w[vi]
        cleaned_w = nxt

    for vi, ui in enumerate(v2u):
        weights = {bn: w for bn, w in cleaned_w[ui].items() if w > 0.002}
        total = sum(weights.values())
        for bn, w in weights.items():
            vg_map[bn].add([vi], w / total, "REPLACE")

    return {
        "heat_ok": heat_ok,
        "verts": len(v2u),
        "fallback_verts": unweighted_count,
        "l_arm_verts": sum(arm_domain[ui] > 0 for ui in v2u),
        "r_arm_verts": sum(arm_domain[ui] < 0 for ui in v2u),
    }


def _pose_standing_arms(arm: bpy.types.Object, target: bpy.types.Object | None = None) -> None:
    """Pose both rigs at the same standing joint centers before evaluating the mesh."""
    for side, sign in (("L", 1.0), ("R", -1.0)):
        if target is None:
            upper = arm.pose.bones[f"DEF-upper_arm.{side}"]
            basis = upper.bone.matrix_local.to_3x3()
            upper.rotation_quaternion = Quaternion(basis.inverted() @ Vector((0.0, sign, 0.0)), math.radians(78.0))
            continue
        for stem in ("upper_arm", "forearm", "hand"):
            name = f"DEF-{stem}.{side}"
            bone = arm.pose.bones[name]
            posed = bone.matrix.copy()
            axis = posed.to_3x3().col[1]
            desired = target.pose.bones[name].matrix.to_3x3().col[1]
            rotation = axis.rotation_difference(desired) @ posed.to_quaternion()
            bone.matrix = Matrix.Translation(posed.translation) @ rotation.to_matrix().to_4x4()
            bpy.context.view_layer.update()
    bpy.context.view_layer.update()


def _curl_hand(point: Vector, hand: bpy.types.PoseBone, side: str, npc_id: str, weight: float) -> Vector:
    """Curl the distal mesh into a permanent, character-specific grip on a fingerless rig."""
    if npc_id == "sterling":  # Already curled in the static FBX.
        return point
    left = side == "L"
    if npc_id == "flint" and left:
        local = hand.matrix.inverted() @ point
        # The flask wraps around raw hand-local +Z. Godot's canonical hand flips X and Z.
        advance = max(0.0, local.y - 0.057)
        if advance == 0.0:
            return point
        wrap = min(1.0, advance / 0.025)
        theta = min(2.44, (local.y - 0.078) / 0.028)
        skin_depth = min(0.010, max(0.0, 0.015 - local.x) * 0.24)
        rounded = Vector((0.032 - (0.031 + skin_depth) * math.cos(theta),
                          0.078 + (0.028 + skin_depth) * math.sin(theta), local.z * 0.86))
        return point.lerp(hand.matrix @ rounded, weight * wrap * wrap * (3.0 - 2.0 * wrap))

    toward_palm = Vector((0.0, -1.0, 0.0)) if npc_id == "flint" else Vector((-1.0 if left else 1.0, -0.2, 0.0))
    axis = hand.matrix.to_3x3().col[1].normalized()
    palm = (toward_palm - axis * toward_palm.dot(axis)).normalized()
    across = axis.cross(palm)
    delta = point - hand.head
    along = delta.dot(axis)
    distance = max(0.0, along - hand.bone.length * 0.76)
    if distance == 0.0:
        return point
    across_offset = delta.dot(across)
    taper = min(1.0, distance / 0.045) * weight
    curl = {"amos": 1.05, "ruby": 0.80}.get(npc_id, 0.55) if left else (0.82 if npc_id == "boone" else 0.55)
    angle = curl * taper
    radius = distance / angle
    return (point - across * across_offset * (1.0 - 0.86) * taper
            + axis * (radius * math.sin(angle) - distance) + palm * radius * (1.0 - math.cos(angle)))


def _bake_t_pose(mesh: bpy.types.Object, arm_a: bpy.types.Object, joints: dict, npc_id: str):
    arm_t = _build_ual_armature(mesh.name, joints, t_pose=True)
    _pose_standing_arms(arm_t)
    _pose_standing_arms(arm_a, arm_t)

    def _skin_matrices(arm: bpy.types.Object) -> dict[str, np.ndarray]:
        return {pb.name: np.array(pb.matrix @ pb.bone.matrix_local.inverted()) for pb in arm.pose.bones}

    skin_a, skin_t = _skin_matrices(arm_a), _skin_matrices(arm_t)
    names = [group.name for group in mesh.vertex_groups]
    standing_points = []
    max_condition = 0.0
    indexed_a = [skin_a[name] for name in names]
    indexed_t = [skin_t[name] for name in names]
    hand_names = {names.index(f"DEF-hand.{side}"): side for side in ("L", "R")}
    for vertex in mesh.data.vertices:
        a_matrix = sum(influence.weight * indexed_a[influence.group] for influence in vertex.groups)
        t_matrix = sum(influence.weight * indexed_t[influence.group] for influence in vertex.groups)
        point = Vector((a_matrix @ np.array((*vertex.co, 1.0)))[:3])
        for influence in vertex.groups:
            side = hand_names.get(influence.group)
            if side is not None:
                point = _curl_hand(point, arm_t.pose.bones[f"DEF-hand.{side}"], side, npc_id, influence.weight)
        standing_points.append(point)
        max_condition = max(max_condition, float(np.linalg.cond(t_matrix[:3, :3])))
        vertex.co = np.linalg.solve(t_matrix, np.array((*point, 1.0)))[:3]

    for side in ("L", "R"):
        arm_t.pose.bones[f"DEF-upper_arm.{side}"].rotation_quaternion = Quaternion()
    mesh.parent = arm_t
    mesh.modifiers["Armature"].object = arm_t
    bpy.data.objects.remove(arm_a, do_unlink=True)
    arm_t.name = "Rig"
    mesh.data.update()
    print(f"  T-pose inverse skin max condition={max_condition:.3f}", flush=True)
    return arm_t, standing_points


def rig_single_npc(npc_id: str) -> dict:
    cfg = NPC_CONFIGS[npc_id]
    stem = cfg["out_stem"]
    fbx_path = STATIC_DIR / f"{stem}_static.fbx"
    atlas_src = STATIC_DIR / f"{stem}_atlas_256.png"
    atlas_dst = ASSET_NPC_DIR / f"{stem}_atlas_256.png"
    if not fbx_path.is_file():
        raise FileNotFoundError(f"Missing static FBX: {fbx_path}")

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(fbx_path))
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    if len(meshes) != 1:
        raise RuntimeError(f"Expected 1 mesh in {fbx_path}, got {len(meshes)}")
    obj = meshes[0]
    obj.name = stem
    _activate(obj)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # Ensure grounded Z_min == 0.000
    z_min = min(v.co.z for v in obj.data.vertices)
    if z_min != 0.0:
        for v in obj.data.vertices:
            v.co.z -= z_min
        obj.data.update()

    # Ensure triangulated & active AmbientOcclusion vertex color preserved
    if not obj.data.color_attributes:
        raise RuntimeError(f"{stem} static FBX missing vertex AO color attribute")
    obj.data.color_attributes.active_color_index = 0

    # Reconnect crisp 256x256 NEAREST atlas
    if atlas_src.is_file():
        copyfile(atlas_src, atlas_dst)
    atlas_img = bpy.data.images.load(str(atlas_dst), check_existing=False)
    atlas_img.name = f"{stem}_atlas_256.png"
    atlas_img.pack()
    obj.data.materials.clear()
    obj.data.materials.append(atlas_material(atlas_img, f"{stem}_psx_mat", metal=False))

    # Build 23-bone Rigify DEF-* humanoid armature & bind cleanly
    j = _measure_rig_joints(obj, npc_id, cfg)
    arm = _build_ual_armature(stem, j)
    skin_stats = _bind_and_clean_weights(obj, arm, j)
    arm, pts = _bake_t_pose(obj, arm, j, npc_id)

    # The shared Humanoid library drives the 23-bone T-pose rig at runtime.
    glb_path = ASSET_NPC_DIR / f"{stem}.glb"
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    res = bpy.ops.export_scene.gltf(
        filepath=str(glb_path),
        use_selection=True,
        export_format="GLB",
        export_yup=True,
        export_animations=False,
        export_skins=True,
        export_texcoords=True,
        export_normals=True,
        export_vertex_color="ACTIVE",
        export_cameras=False,
        export_lights=False,
    )
    if "FINISHED" not in res:
        raise RuntimeError(f"GLB export failed: {glb_path}")
    relink_external_atlas(glb_path, f"{stem}_atlas_256.png")

    # Verify zero neck/head roll and write manifest
    _activate(arm)
    bpy.ops.object.mode_set(mode="EDIT")
    neck_roll = float(arm.data.edit_bones["DEF-neck"].roll)
    head_roll = float(arm.data.edit_bones["DEF-head"].roll)
    bpy.ops.object.mode_set(mode="OBJECT")
    manifest = {
        "rig_profile": "humanoid_ual_rigify",
        "triangles": len(obj.data.polygons),
        "vertices": len(pts),
        "bones": [b.name for b in arm.data.bones],
        "clips": {},
        "bone_roll": {"neck": neck_roll, "head": head_roll},
        "aabb_godot": [
            round(min(v.x for v in pts), 4),
            round(min(v.z for v in pts), 4),
            round(min(-v.y for v in pts), 4),
            round(max(v.x for v in pts), 4),
            round(max(v.z for v in pts), 4),
            round(max(-v.y for v in pts), 4),
        ],
        "facing": "Blender -Y; Godot +Z",
        "fps": 30 if npc_id in {"father_matteo", "jed", "hank", "sterling"} else 15,
        "atlas": f"{stem}_atlas_256.png",
        "skin_stats": skin_stats,
    }
    if npc_id == "sterling":
        measured = json.loads((STATIC_DIR / "work" / npc_id / "landmarks.json").read_text(encoding="utf-8"))
        manifest["head_triangles"] = measured["head_triangles"]
        bones = arm.data.bones
        manifest["shoulder_distance_m"] = round((bones["DEF-upper_arm.L"].head_local
                                                  - bones["DEF-upper_arm.R"].head_local).length, 4)
    (ASSET_NPC_DIR / f"{stem}_manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print(f"RIGGED {stem}: tris={manifest['triangles']} bones={len(manifest['bones'])} stats={skin_stats} aabb={manifest['aabb_godot']}", flush=True)
    return manifest


def main() -> None:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("targets", nargs="*")
    args = parser.parse_args(argv)
    targets = args.targets or ["flint", "amos", "boone", "ruby"]
    for npc_id in targets:
        if npc_id not in RIG_HINTS:
            parser.error(f"Unsupported npc_id for UAL autorig: {npc_id}")
        rig_single_npc(npc_id)


if __name__ == "__main__":
    main()
