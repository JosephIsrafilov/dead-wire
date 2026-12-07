"""Generalized PSX v3 humanoid converter (Tripo 2K GLB -> ~1600-tri 22-bone Godot GLB + 256x256 Bayer atlas).

Usage:
  blender --background --python tools/build_psx_npc_v3.py -- all
  blender --background --python tools/build_psx_npc_v3.py -- ruby amos flint
"""
import argparse
import json
import math
from pathlib import Path
from shutil import copyfile
import struct
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Quaternion, Vector
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))

from office_blender_look import bake_vertex_ao
from block4_5_npc_props import attach_props
from psx_npc_rig_lib import (
    _aim_bone_in_plane,
    _clamp_01,
    _ease,
    _normalise_psx_glb,
    _reach_with_arm,
    atlas_material,
    coord,
    export_character,
    humanoid_rig,
    skin,
)

BANK_DIR = ROOT / ".dream-loop/npc_sources/tripo_bank"
ASSET_NPC_DIR = ROOT / "assets/models/npc"
STATIC_FBX_DIR = ROOT / ".dream-loop/npc_sources/for_rigging"

NPC_CONFIGS = {
    "ruby": {
        "out_stem": "ruby_delacroix",
        "source_glb": BANK_DIR / "ruby/ruby_tripo_v2_hd.glb",
        "height_m": 1.71,
        "face_rel_z": (0.815, 0.945),
        "hair_rel_z": 0.945,
        "face_half_w": 0.105,
        "head_half_w": 0.17,
        "skirt_top_rel_z": 0.55,
        "cloth_bottom_rel_z": 0.148,
        "protected_hands": True,
        "comb_object": None,
        "procedural_head_prop": None,
        "comb_swatch": (0.20, 0.10, 0.05),
        "pupils": [(-0.0315, -0.1035, 1.491), (0.0310, -0.1035, 1.490)],
        "stance": {
            "spine_pitch": -0.01,
            "upper_out": 0.28,
            "fore_out": 0.15,
            "forearm_roll": 0.12,
            "hand_roll": 0.16,
            "finger_curl": 0.24,
        },
        "tell_style": "ruby_skeptic",
        "nod_style": "poised",
    },
    "amos": {
        "out_stem": "old_amos",
        "source_glb": BANK_DIR / "amos/amos_tripo.glb",
        "height_m": 1.74,
        "face_rel_z": (0.760, 0.905),
        "hair_rel_z": 0.905,
        "brim_rel_z": 0.892,
        "face_half_w": 0.100,
        "head_half_w": 0.24,
        "face_front_y_min": -0.172,
        "skirt_top_rel_z": 0.50,
        "cloth_bottom_rel_z": 0.32,
        "hand_scale": 0.88,
        "protected_hands": True,
        "comb_object": None,
        "procedural_head_prop": None,
        "comb_swatch": (0.28, 0.22, 0.14),
        "stance": {
            "spine_pitch": 0.04,
            "upper_out": 0.24,
            "fore_out": 0.10,
            "forearm_roll": 0.12,
            "hand_roll": 0.16,
            "finger_curl": 0.32,
        },
        "tell_style": "amos_agitated",
        "nod_style": "abrupt",
    },
    "flint": {
        "out_stem": "barnaby_flint",
        "source_glb": BANK_DIR / "flint/flint_tripo.glb",
        "height_m": 1.94,
        "face_rel_z": (0.750, 0.878),
        "hair_rel_z": 0.878,
        "brim_rel_z": 0.865,
        "face_half_w": 0.102,
        "head_half_w": 0.22,
        "face_front_y_min": -0.168,
        "skirt_top_rel_z": 0.50,
        "cloth_bottom_rel_z": 0.32,
        "hand_scale": 0.78,
        "protected_hands": True,
        "comb_object": None,
        "procedural_head_prop": "flint_mustache",
        "comb_swatch": (0.145, 0.120, 0.095),
        "stance": {
            "spine_pitch": -0.02,
            "upper_out": 0.19,
            "fore_out": 0.08,
            "forearm_roll": 0.65,
            "hand_roll": 1.08,
            "r_forearm_roll": 0.52,
            "r_hand_roll": 0.85,
            "finger_curl": 0.28,
            "finger_tuck": 0.86,
            "r_arm_hold": True,
            "r_cyl_grip": True,
        },
        "tell_style": "flint_flourish",
        "nod_style": "salesman",
    },
    "boone": {
        "out_stem": "sheriff_boone",
        "source_glb": BANK_DIR / "boone/boone_tripo_v2_hd.glb",
        "height_m": 1.85,
        "face_rel_z": (0.785, 0.896),
        "hair_rel_z": 0.896,
        "brim_rel_z": 0.894,
        "face_half_w": 0.122,
        "head_half_w": 0.28,
        "face_front_y_min": -0.238,
        "skirt_top_rel_z": 0.50,
        "cloth_bottom_rel_z": 0.245,
        "hand_scale": 0.92,
        "protected_hands": True,
        "comb_object": None,
        "procedural_head_prop": None,
        "comb_swatch": (0.22, 0.19, 0.15),
        "stance": {
            "spine_pitch": 0.0,
            "upper_out": 0.25,
            "fore_out": 0.10,
            "forearm_roll": 0.10,
            "hand_roll": 0.14,
            "finger_curl": 0.28,
        },
        "tell_style": "boone_warning",
        "nod_style": "abrupt",
    },
    "clara": {
        "out_stem": "clara_hargrove",
        "source_glb": BANK_DIR / "clara/clara_tripo_v2_hd.glb",
        "height_m": 1.68,
        "face_rel_z": (0.805, 0.930),
        "hair_rel_z": 0.930,
        "face_half_w": 0.105,
        "head_half_w": 0.17,
        "trace_bun_surface": False,
        "seated_rest": True,
        "skirt_top_rel_z": 0.52,
        "cloth_bottom_rel_z": 0.115,
        "protected_hands": True,
        "comb_object": None,
        "procedural_head_prop": None,
        "comb_swatch": (0.24, 0.15, 0.13),
        "stance": {
            "spine_pitch": 0.0,
            "upper_out": 0.30,
            "fore_out": 0.16,
            "forearm_roll": 0.24,
            "hand_roll": 0.28,
            "finger_curl": 0.24,
        },
        "tell_style": "clara_pause",
        "nod_style": "poised",
    },
}

for _key, _stem, _height, _fz, _fw, _cbot, _narrow, _tell, _up_out, _fo_out, _sp in (
    ("jed", "jed_mercer", 1.76, (0.808, 0.940), 0.115, 0.300, False, "jed_nervous", 0.29, 0.15, 0.02),
    ("hank", "hank_miller", 1.83, (0.828, 0.955), 0.110, 0.300, False, "hank_steady", 0.33, 0.17, 0.0),
    ("father_matteo", "father_matteo", 1.84, (0.828, 0.955), 0.110, 0.130, True, "matteo_solemn", 0.29, 0.14, 0.0),
    ("sterling", "arthur_sterling", 1.88, (0.828, 0.955), 0.110, 0.280, True, "sterling_austere", 0.28, 0.13, -0.02),
):
    NPC_CONFIGS[_key] = {
        "out_stem": _stem,
        "source_glb": BANK_DIR / _key / f"{_key}_tripo_v2_hd.glb",
        "height_m": _height,
        "face_rel_z": _fz,
        "hair_rel_z": _fz[1],
        "face_half_w": _fw,
        "head_half_w": 0.175,
        "skirt_top_rel_z": 0.50,
        "cloth_bottom_rel_z": _cbot,
        "narrow_arms": _narrow,
        "protected_hands": True,
        "comb_object": None,
        "procedural_head_prop": None,
        "comb_swatch": (0.22, 0.19, 0.15),
        "stance": {
            "spine_pitch": _sp,
            "upper_out": _up_out,
            "fore_out": _fo_out,
            "forearm_roll": 0.10,
            "hand_roll": 0.14,
            "finger_curl": 0.26,
        },
        "tell_style": _tell,
        "nod_style": "poised",
    }


def smooth(start: float, end: float, value: float) -> float:
    t = min(1.0, max(0.0, (value - start) / max(end - start, 1e-6)))
    return t * t * (3.0 - 2.0 * t)


def activate(obj: bpy.types.Object) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def scan_arm_gaps(pts: np.ndarray, h: float) -> list[tuple[float, float]]:
    """Scan top-down for torso-to-arm air gaps; stop before inner-leg gaps below fingertips."""
    gap_samples: list[tuple[float, float]] = []
    prev_mid: float | None = None
    for fraction in (0.63, 0.59, 0.55, 0.51, 0.47, 0.43, 0.39):
        z = h * fraction
        mids = []
        for sign in (-1, 1):
            xs = np.sort(pts[(np.abs(pts[:, 2] - z) < 0.005) & (pts[:, 0] * sign > 0.055), 0] * sign)
            if len(xs) < 2:
                continue
            gaps = np.diff(xs)
            index = int(np.argmax(gaps))
            # Inner torso/coat wall must sit outside >= 0.105 m (never inner-thigh space!)
            if gaps[index] >= 0.015 and xs[index] >= 0.105:
                mids.append(float((xs[index] + xs[index + 1]) * 0.5))
        if not mids:
            if prev_mid is not None:
                break
            continue
        mid = float(np.mean(mids))
        if prev_mid is not None and fraction < 0.55 and (mid < prev_mid - 0.045 or (mid < 0.16 and prev_mid > 0.25)):
            break
        prev_mid = mid
        gap_samples.append((z, mid))
    gap_samples.sort(key=lambda item: item[0])
    return gap_samples


def measure_body_landmarks(obj: bpy.types.Object, cfg: dict) -> dict:
    """Measure height-normalized 3D landmarks directly from mesh geometry (facing -Y)."""
    mesh = obj.data
    n_v = len(mesh.vertices)
    cos = np.empty(n_v * 3, dtype=np.float32)
    mesh.vertices.foreach_get("co", cos)
    pts = cos.reshape((n_v, 3))

    h = float(pts[:, 2].max() - pts[:, 2].min())
    fz0 = h * cfg["face_rel_z"][0]
    fz1 = h * cfg["face_rel_z"][1]
    hair_z = h * cfg["hair_rel_z"]

    # Torso half-width in chest band (z ~ 0.68..0.80 of shoulder height)
    chest_z0 = h * (cfg["face_rel_z"][0] - 0.15)
    chest_z1 = fz0
    chest_pts = pts[(pts[:, 2] >= chest_z0) & (pts[:, 2] <= chest_z1) & (np.abs(pts[:, 0]) < 0.25)]
    shoulder_x = float(np.percentile(np.abs(chest_pts[:, 0]), 88)) if len(chest_pts) else 0.17
    shoulder_x = float(np.clip(shoulder_x, 0.145, 0.22))
    shoulder_z = float(fz0 - 0.045)

    # Hip & leg heights & true skirt/coat hem clearance above ankles
    hip_z = float(h * 0.51)
    knee_z = float(h * 0.28)
    ankle_z = float(h * 0.075)
    mid_hem_zs = pts[(np.abs(pts[:, 0]) < 0.03) & (pts[:, 2] > 0.05) & (pts[:, 2] < 0.65), 2]
    hem_z = float(mid_hem_zs.min()) if len(mid_hem_zs) else 0.50
    foot_cut = max(0.105, min(0.145, hem_z - 0.020))

    leg_pts = pts[(pts[:, 2] >= ankle_z) & (pts[:, 2] <= knee_z) & (np.abs(pts[:, 0]) < 0.22)]
    thigh_x = float(np.median(np.abs(leg_pts[:, 0]))) if len(leg_pts) else 0.10
    thigh_x = float(np.clip(thigh_x, 0.075, 0.135))

    # Measure torso-to-arm air gap samples top-down (stops cleanly above legs/trouser gaps!)
    gap_samples = scan_arm_gaps(pts, h)

    # Trace arm & palm joints directly from gap-isolated arm points along shoulder->tip axis
    arm_threshold = shoulder_x + 0.045
    hand_info = {}
    arm_min_zs = []
    lowest_arm_z = (gap_samples[0][0] - 0.10) if gap_samples else (h * 0.35)
    for side, sign in (("L", -1.0), ("R", 1.0)):
        if gap_samples:
            gz = [g[0] for g in gap_samples]
            gx = [g[1] for g in gap_samples]
            sep = np.interp(pts[:, 2], gz, gx)
            blend = np.clip((pts[:, 2] - gz[-1]) / max(shoulder_z - gz[-1], 0.001), 0.0, 1.0)
            inner_lim = np.maximum(sep * (1.0 - blend) + max(0.13, shoulder_x - 0.02) * blend + 0.004, shoulder_x + 0.022)
        else:
            inner_lim = np.full(len(pts), arm_threshold, dtype=np.float32)

        side_pts = pts[
            (pts[:, 0] * sign > inner_lim)
            & (pts[:, 2] >= max(h * 0.32, lowest_arm_z))
            & (pts[:, 2] <= h * 0.80)
        ]
        if len(side_pts) >= 20:
            arm_min_zs.append(float(side_pts[:, 2].min()))
            # Refined shoulder near gap-top (x ~ shoulder_x - 0.01..+0.02)
            sh_band = side_pts[(side_pts[:, 2] >= shoulder_z - 0.08) & (side_pts[:, 2] <= shoulder_z + 0.05) & (side_pts[:, 0] * sign < shoulder_x + 0.07)]
            sh_pt = sh_band.mean(axis=0) if len(sh_band) >= 4 else np.array([sign * shoulder_x, 0.0, shoulder_z])
            # Vector from shoulder to farthest reach point works equally well on 45-deg & steep hanging arms
            dists = np.linalg.norm(side_pts - sh_pt, axis=1)
            far_pt = side_pts[np.argsort(-dists)[:8]].mean(axis=0)
            arm_vec = far_pt - sh_pt
            arm_len = max(float(np.linalg.norm(arm_vec)), 1e-4)
            u_along = ((side_pts - sh_pt) @ arm_vec) / (arm_len * arm_len)
            elbow_pts = side_pts[(u_along >= 0.39) & (u_along <= 0.51)]
            wrist_pts = side_pts[(u_along >= 0.74) & (u_along <= 0.83)]
            palm_pts = side_pts[(u_along >= 0.84) & (u_along <= 0.94)]
            elbow_c = elbow_pts.mean(axis=0) if len(elbow_pts) >= 4 else 0.55 * sh_pt + 0.45 * far_pt
            wrist_c = wrist_pts.mean(axis=0) if len(wrist_pts) >= 4 else 0.22 * sh_pt + 0.78 * far_pt
            palm_c = palm_pts.mean(axis=0) if len(palm_pts) >= 4 else 0.10 * sh_pt + 0.90 * far_pt
            hand_info[side] = {
                "shoulder": [round(float(sh_pt[0]), 4), round(float(sh_pt[1]), 4), round(float(sh_pt[2]), 4)],
                "elbow": [round(float(elbow_c[0]), 4), round(float(elbow_c[1]), 4), round(float(elbow_c[2]), 4)],
                "wrist": [round(float(wrist_c[0]), 4), round(float(wrist_c[1]), 4), round(float(wrist_c[2]), 4)],
                "palm": [round(float(palm_c[0]), 4), round(float(palm_c[1]), 4), round(float(palm_c[2]), 4)],
                "wrist_x_abs": round(float(abs(wrist_c[0])), 4),
            }
        else:
            hand_info[side] = {
                "shoulder": [sign * 0.17, 0.0, shoulder_z],
                "elbow": [sign * 0.33, 0.0, shoulder_z - 0.19],
                "wrist": [sign * 0.48, 0.0, shoulder_z - 0.37],
                "palm": [sign * 0.55, 0.0, shoulder_z - 0.44],
                "wrist_x_abs": 0.48,
            }

    if cfg.get("arm_fit"):
        for side, sign in (("L", -1), ("R", 1)):
            for part, (x, y, z) in zip(("shoulder", "elbow", "wrist", "palm"), cfg["arm_fit"]):
                hand_info[side][part] = [sign * x, y, z]
            hand_info[side]["wrist_x_abs"] = abs(hand_info[side]["wrist"][0])

    hand_bottom_z = min(arm_min_zs) - 0.022 if arm_min_zs else h * 0.33
    sh = hand_info["R"]["shoulder"]
    wr = hand_info["R"]["wrist"]
    arm_slope = max(0.06, (abs(wr[0]) - abs(sh[0])) / max(sh[2] - wr[2], 0.05))
    return {
        "protected_hands": cfg.get("protected_hands", False),
        "narrow_arms": cfg.get("narrow_arms", False),
        "has_brim": "brim_rel_z" in cfg,
        "trace_bun_surface": cfg.get("trace_bun_surface", False),
        "cloth_bottom": cfg.get("cloth_bottom_rel_z", 0.30) * h,
        "head_half_w": cfg.get("head_half_w", 0.17),
        "brim_z": cfg.get("brim_rel_z", 2.0) * h,
        "height": round(h, 4),
        "face_z_min": round(fz0, 4),
        "face_z_max": round(fz1, 4),
        "hair_z": round(hair_z, 4),
        "face_half_w": cfg["face_half_w"],
        "face_front_y_min": float(cfg.get("face_front_y_min", -0.50)),
        "shoulder_x": round(shoulder_x, 4),
        "shoulder_z": round(shoulder_z, 4),
        "arm_threshold": round(arm_threshold, 4),
        "hip_z": round(hip_z, 4),
        "knee_z": round(knee_z, 4),
        "ankle_z": round(ankle_z, 4),
        "thigh_x": round(thigh_x, 4),
        "hem_z": round(hem_z, 4),
        "foot_cut": round(foot_cut, 4),
        "hand_bottom_z": round(hand_bottom_z, 4),
        "skirt_top_z": round(h * cfg["skirt_top_rel_z"], 4),
        "hands": hand_info,
        "arm_gap_samples": gap_samples,
        "arm_slope": arm_slope,
        "pupils": list(cfg["pupils"]) if cfg.get("pupils") else None,
    }


def normalize_highpoly(hp: bpy.types.Object, comb: bpy.types.Object | None, target_h: float) -> Matrix:
    """Scale whole character uniformly to target_h, soles at Z=0, torso centered X/Y."""
    objs = [hp] + ([comb] if comb else [])
    all_pts = []
    for o in objs:
        activate(o)
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        wm = o.matrix_world
        all_pts.extend([wm @ v.co for v in o.data.vertices])

    mn = Vector((min(p.x for p in all_pts), min(p.y for p in all_pts), min(p.z for p in all_pts)))
    mx = Vector((max(p.x for p in all_pts), max(p.y for p in all_pts), max(p.z for p in all_pts)))
    height = max(mx.z - mn.z, 1e-4)
    scale_f = target_h / height

    hp_pts = np.array([[v.co.x, v.co.y, v.co.z] for v in hp.data.vertices], dtype=np.float32)
    t_mask = (hp_pts[:, 2] >= mn.z + 0.50 * height) & (hp_pts[:, 2] <= mn.z + 0.80 * height) & (np.abs(hp_pts[:, 0]) < 0.25 * height)
    t_pts = hp_pts[t_mask] if np.any(t_mask) else hp_pts
    cx = 0.5 * float(t_pts[:, 0].min() + t_pts[:, 0].max())
    cy = 0.5 * float(t_pts[:, 1].min() + t_pts[:, 1].max())

    offset = Vector((-cx * scale_f, -cy * scale_f, -mn.z * scale_f))
    for o in objs:
        o.parent = None
        o.location = offset
        o.scale = (scale_f, scale_f, scale_f)
        activate(o)
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    return Matrix.Translation(offset) @ Matrix.Scale(scale_f, 4)


def _count_zone_faces(obj: bpy.types.Object, mask_fn) -> int:
    mesh = obj.data
    n_p = len(mesh.polygons)
    if n_p == 0:
        return 0
    ctrs = np.empty(n_p * 3, dtype=np.float32)
    mesh.polygons.foreach_get("center", ctrs)
    c_pts = ctrs.reshape((n_p, 3))
    return int(np.count_nonzero(mask_fn(c_pts[:, 0], c_pts[:, 1], c_pts[:, 2])))


def _edit_decimate_faces(obj: bpy.types.Object, mask_fn, ratio: float) -> None:
    activate(obj)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_mode(type="FACE")
    bpy.ops.mesh.select_all(action="DESELECT")
    bm_e = bmesh.from_edit_mesh(obj.data)
    bm_e.faces.ensure_lookup_table()
    if bm_e.faces:
        ctrs = np.array(
            [(f.calc_center_median().x, f.calc_center_median().y, f.calc_center_median().z) for f in bm_e.faces],
            dtype=np.float32,
        )
        in_mask = mask_fn(ctrs[:, 0], ctrs[:, 1], ctrs[:, 2])
        for f, flag in zip(bm_e.faces, in_mask):
            f.select = bool(flag)
    bmesh.update_edit_mesh(obj.data)
    bpy.ops.mesh.decimate(ratio=ratio)
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.quads_convert_to_tris(quad_method="BEAUTY", ngon_method="BEAUTY")
    bpy.ops.object.mode_set(mode="OBJECT")


def _decimate_zone(obj: bpy.types.Object, label: str, mask_fn, target_zone_tris: int) -> None:
    for step in range(3):
        cur_zone = _count_zone_faces(obj, mask_fn)
        if cur_zone <= target_zone_tris + 20:
            print(f"  zone={label} step={step} tris={cur_zone}/{target_zone_tris} total={len(obj.data.polygons)}", flush=True)
            break
        ratio = max(0.015, min(0.98, float(target_zone_tris) / max(cur_zone, 1)))
        _edit_decimate_faces(obj, mask_fn, ratio)
        new_zone = _count_zone_faces(obj, mask_fn)
        print(f"  zone={label} step={step} ratio={ratio:.4f} tris={new_zone}/{target_zone_tris} total={len(obj.data.polygons)}", flush=True)
        if abs(cur_zone - new_zone) < 10 or new_zone <= target_zone_tris + 20:
            break


def arm_sep_x(z, lm):
    sh = lm["hands"]["R"]["shoulder"]
    samples = lm.get("arm_gap_samples", [])
    if samples:
        separator = np.interp(z, [p[0] for p in samples], [p[1] for p in samples])
        blend = np.clip((np.asarray(z) - samples[-1][0]) / max(sh[2] - samples[-1][0], .001), 0, 1)
        return separator * (1 - blend) + (abs(sh[0]) - .015) * blend
    return abs(sh[0]) - .015 + lm.get("arm_slope", .3) * np.maximum(sh[2] - z, 0)


def arm_region(x, z, lm):
    if not lm.get("protected_hands"):
        return np.abs(x) >= lm["arm_threshold"]
    z_floor = lm.get("hand_bottom_z", lm["height"] * 0.34)
    return (z >= z_floor) & (z < lm["brim_z"] - .02) & (np.abs(x) > arm_sep_x(z, lm))


def rebuild_clara_head_surface(bm, neck_z):
    """Trace the outside of the bun and face as one surface before the head decimation."""
    tree = BVHTree.FromBMesh(bm)
    top = max(bm.verts, key=lambda v: v.co.z).co.copy()
    cut = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:],
                                 plane_co=(0, 0, neck_z), plane_no=(0, 0, 1),
                                 dist=1e-6, clear_outer=True)
    neck = [e for e in cut["geom_cut"] if isinstance(e, bmesh.types.BMEdge) and e.is_boundary]
    angles = np.arange(64) * math.tau / 64
    ang_signed = np.where(angles > math.pi, angles - math.tau, angles)
    directions = [Vector((math.sin(a), -math.cos(a), 0)) for a in angles]
    zs = np.linspace(neck_z + .003, top.z - .004, 62)
    rings = []
    depths = []
    for z in zs:
        # The centre follows the bun backwards above the forehead.
        center = Vector((0, .074 * smooth(1.57, 1.65, z), z))
        radii = []
        for d in directions:
            hit = tree.ray_cast(center + .4*d, -d)[0]
            if hit is None:
                raise ValueError(f"Missing Clara head section at {z:.4f}")
            radii.append((hit - center).dot(d))
        rings.append(center)
        depths.append(radii)
    depths = np.array(depths)
    pad1 = np.pad(depths, ((1, 1), (0, 0)), mode="edge")
    med3 = np.median([np.roll(pad1[1 + dz : 1 + dz + len(zs)], dth, axis=1) for dz in (-1, 0, 1) for dth in (-1, 0, 1)], axis=0)
    pad2 = np.pad(med3, ((2, 2), (0, 0)), mode="edge")
    avg5 = np.mean([np.roll(pad2[2 + dz : 2 + dz + len(zs)], dth, axis=1) for dz in range(-2, 3) for dth in range(-2, 3)], axis=0)
    ang_t = np.clip((np.abs(ang_signed) - math.radians(24)) / math.radians(20), 0.0, 1.0)
    ang_w = 1.0 - ang_t * ang_t * (3.0 - 2.0 * ang_t)
    for i, (z, center) in enumerate(zip(zs, rings)):
        # Retain sculpted central features while smoothing swept hair/temple steps and strand tunnels.
        face_w = ang_w * smooth(1.335, 1.365, float(z)) * (1.0 - smooth(1.485, 1.520, float(z)))
        face_row = .55 * depths[i] + .45 * med3[i]
        hair_row = .25 * med3[i] + .75 * avg5[i]
        row = face_w * face_row + (1.0 - face_w) * hair_row
        ring = [bm.verts.new(center + float(r)*d) for r, d in zip(row, directions)]
        if i == 0:
            edges = [bm.edges.new((ring[j-1], ring[j])) for j in range(len(ring))]
            bmesh.ops.bridge_loops(bm, edges=neck + edges)
        else:
            for j in range(len(ring)):
                bm.faces.new((previous[j-1], previous[j], ring[j], ring[j-1]))
        previous = ring
    tip = bm.verts.new(top)
    for j in range(len(previous)):
        bm.faces.new((previous[j-1], previous[j], tip))


def create_lowpoly_body(hp: bpy.types.Object, lm: dict) -> bpy.types.Object:
    """Direct manifold cleanup + zonal Edit-Mode PSX decimation (preserves hands, skirts, hat brims)."""
    activate(hp)
    bpy.ops.object.duplicate()
    lp = bpy.context.active_object
    lp.name = "NpcLowPoly"
    lp.data.materials.clear()
    if lm.get("protected_hands") and lp.data.has_custom_normals:
        bpy.ops.mesh.customdata_custom_splitnormals_clear()

    # Weld close seams and gently pre-decimate 29k -> ~4.5k before zonal prioritization
    weld_dist = 0.0001 if lm.get("protected_hands") else 0.0005
    bm = bmesh.new()
    bm.from_mesh(lp.data)
    bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=weld_dist)
    if lm["trace_bun_surface"]:
        rebuild_clara_head_surface(bm, lm["face_z_min"] - .01)
    bmesh.ops.triangulate(bm, faces=list(bm.faces))
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    if lm.get("protected_hands"):
        for edge in bm.edges:
            edge.smooth = True
    bm.to_mesh(lp.data)
    bm.free()
    lp.data.update()

    pre = lp.modifiers.new("PreDecimate", "DECIMATE")
    pre.decimate_type = "COLLAPSE"
    pre.ratio = min(1.0, (7500 if lm.get("protected_hands") else 5200) / max(len(lp.data.polygons), 1))
    foot_cut = lm.get("foot_cut", 0.145)
    if lm.get("protected_hands"):
        reserve = lp.vertex_groups.new(name="PreDecimate anatomy reserve")
        for v in lp.data.vertices:
            x, y, z = v.co
            finger = abs(x) > lm["hands"]["L"]["wrist_x_abs"] - .025 and z >= lm.get("hand_bottom_z", 0.50)
            face = lm["face_z_min"] < z < lm["hair_z"] and y < -.035 and abs(x) < lm["face_half_w"]
            weight = .12 if z < foot_cut else .34 if finger else .58 if face else 1.0
            reserve.add([v.index], weight, "REPLACE")
        pre.vertex_group, pre.vertex_group_factor = reserve.name, .7
    pre.use_collapse_triangulate = True
    activate(lp)
    bpy.ops.object.modifier_apply(modifier=pre.name)

    arm_x = lm["arm_threshold"]
    hand_x = 0.5 * (lm["hands"]["L"]["wrist_x_abs"] + lm["hands"]["R"]["wrist_x_abs"]) - 0.025
    fz0 = lm["face_z_min"]
    hip_z = lm["hip_z"]
    sx = lm["shoulder_x"] + 0.035

    m_head = lambda x, y, z: (z >= fz0 - 0.01) & (np.abs(x) < lm["head_half_w"])
    y_fmin = lm.get("face_front_y_min", -0.50)
    m_face_front = (
        lambda x, y, z: (z >= fz0)
        & (z <= lm["hair_z"] + 0.005)
        & (np.abs(x) <= lm["face_half_w"] + 0.005)
        & (y <= -0.02)
        & (y >= y_fmin)
    )
    m_hat_hair = lambda x, y, z: m_head(x, y, z) & ~m_face_front(x, y, z)
    hand_floor = lm.get("hand_bottom_z", lm["height"] * 0.34)
    m_hands = lambda x, y, z: arm_region(x, z, lm) & (np.abs(x) >= hand_x) & (z >= hand_floor)
    m_arms = lambda x, y, z: arm_region(x, z, lm) & ~m_hands(x, y, z) & ~m_head(x, y, z)
    m_torso = lambda x, y, z: (z >= hip_z) & ~m_head(x, y, z) & ~m_hands(x, y, z) & ~m_arms(x, y, z)
    m_hips_skirt = lambda x, y, z: (z >= lm["knee_z"]) & (z < hip_z) & ~m_hands(x, y, z) & ~m_arms(x, y, z)
    m_feet = lambda x, y, z: (z < foot_cut) & ~m_hands(x, y, z)
    m_legs = lambda x, y, z: (z >= foot_cut) & (z < lm["knee_z"]) & ~m_hands(x, y, z) & ~m_arms(x, y, z)

    careful = lm.get("protected_hands")
    if lm.get("sterling_static"):
        # Keep the whole skull and its silhouette, not just the original face chart.
        for label, zone, budget in (
            ("feet", m_feet, 160), ("legs", m_legs, 175), ("hips_skirt", m_hips_skirt, 225),
            ("torso", m_torso, 300), ("arms", m_arms, 215), ("hands", m_hands, 290),
            ("head", m_head, 530),
        ):
            _decimate_zone(lp, label, zone, budget)
    else:
        _decimate_zone(lp, "feet", m_feet, 210 if careful else 150)
        _decimate_zone(lp, "legs", m_legs, 210 if careful else 190)
        _decimate_zone(lp, "hips_skirt", m_hips_skirt, 240 if careful else 260)
        _decimate_zone(lp, "torso", m_torso, 310 if careful else 380)
        _decimate_zone(lp, "arms", m_arms, 195 if careful else 230)
        _decimate_zone(lp, "hands", m_hands, 360 if careful else 260)
        if y_fmin > -0.40:
            _decimate_zone(lp, "hat_hair", m_hat_hair, 240)
            if careful:
                while _count_zone_faces(lp, m_face_front) > 720:
                    previous = _count_zone_faces(lp, m_face_front)
                    _edit_decimate_faces(lp, m_face_front, .58)
                    print(f"  face prepass: {previous} -> {_count_zone_faces(lp, m_face_front)}", flush=True)
                    if _count_zone_faces(lp, m_face_front) >= previous:
                        break
            _decimate_zone(lp, "face_front", m_face_front, 410 if careful else 250)
        else:
            if careful:
                while _count_zone_faces(lp, m_head) > 850:
                    previous = _count_zone_faces(lp, m_head)
                    _edit_decimate_faces(lp, m_head, .62)
                    print(f"  head prepass: {previous} -> {_count_zone_faces(lp, m_head)}", flush=True)
                    if _count_zone_faces(lp, m_head) >= previous:
                        break
            _decimate_zone(lp, "head_hat", m_head, 505 if careful else 440)

    # Trim cloth, preserving the high-priority eyes, fingers and outlines.
    budget = lm.get("triangle_budget", 1860)
    if len(lp.data.polygons) > budget:
        m_trim = lambda x, y, z: (z >= lm["knee_z"]) & (z < fz0 - 0.02) & (np.abs(x) < sx)
        for _ in range(2):
            cur = len(lp.data.polygons)
            if cur <= budget:
                break
            cz = _count_zone_faces(lp, m_trim)
            if cz < (cur - 1780) + 40:
                break
            ratio = max(0.55, 1.0 - float(cur - 1780) / max(cz, 1))
            _edit_decimate_faces(lp, m_trim, ratio)

    bm = bmesh.new()
    bm.from_mesh(lp.data)
    bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=0.0001 if careful else 0.0004)
    for f in list(bm.faces):
        if f.calc_area() < 1e-8:
            bm.faces.remove(f)
    bmesh.ops.triangulate(bm, faces=list(bm.faces))
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    for f in bm.faces:
        f.smooth = True
    bm.to_mesh(lp.data)
    bm.free()
    lp.data.update()
    if lm.get("sterling_static"):
        lm["head_triangles"] = _count_zone_faces(lp, m_head)
        if len(lp.data.polygons) > budget or not 500 <= lm["head_triangles"] <= 560:
            raise RuntimeError(f"Sterling budget: {len(lp.data.polygons)} total, {lm['head_triangles']} head")
    print(f"FINAL_BODY_TRIS={len(lp.data.polygons)} VERTS={len(lp.data.vertices)}", flush=True)
    return lp


def _zone_of_point(co: Vector, lm: dict) -> str:
    x, y, z = co.x, co.y, co.z
    if lm.get("sterling_static") and z >= lm["face_z_min"] - .01 and abs(x) < lm["head_half_w"]:
        return "head_face" if y <= .01 else "head_hair"
    if z >= lm["brim_z"] - .020 and abs(x) < lm["head_half_w"] and (abs(x) > lm["face_half_w"] or y < lm.get("face_front_y_min", -.50)):
        return "head_hair"
    if z >= lm["face_z_min"] - 0.01 and abs(x) < lm["head_half_w"]:
        if z <= lm["hair_z"] and abs(x) <= lm["face_half_w"] and y <= 0.020 and y >= lm.get("face_front_y_min", -0.50):
            return "head_face"
        return "head_hair"
    if arm_region(x, z, lm):
        return "hands_arms"
    if z >= (lm["skirt_top_z"] if lm.get("protected_hands") else lm["hip_z"] + 0.04):
        return "torso_upper"
    return "lower_body"


def _map_uv_zone_to_rect(bm: bmesh.types.BMesh, uv_layer, face_indices: list[int], rect: tuple[float, float, float, float]) -> None:
    us = [l[uv_layer].uv.x for fi in face_indices for l in bm.faces[fi].loops]
    vs = [l[uv_layer].uv.y for fi in face_indices for l in bm.faces[fi].loops]
    if not us:
        return
    u0, u1 = min(us), max(us)
    v0, v1 = min(vs), max(vs)
    du = max(u1 - u0, 1e-6)
    dv = max(v1 - v0, 1e-6)
    rx0, ry0, rx1, ry1 = rect
    rw, rh = rx1 - rx0, ry1 - ry0
    for fi in face_indices:
        for l in bm.faces[fi].loops:
            l[uv_layer].uv.x = rx0 + ((l[uv_layer].uv.x - u0) / du) * rw
            l[uv_layer].uv.y = ry0 + ((l[uv_layer].uv.y - v0) / dv) * rh


def layout_layered_cloth(bm, uv, indices, rect, folds_rect, front, lm):
    """Keep the outward-facing panel continuous and give each overlapping fold its own tile."""
    sign = 1 if front else -1
    panels, folds = [], []
    charts = []
    surface = BVHTree.FromBMesh(bm)
    def panel_order(f):
        center = f.calc_center_median()
        origin = Vector((center.x, -sign, center.z))
        hit = surface.ray_cast(origin, Vector((0, sign, 0)))[2]
        return (hit != f.index, sign * f.normal.y)

    faces = sorted((bm.faces[i] for i in indices), key=panel_order)
    for f in faces:
        pts = np.array([(sign*v.co.x, v.co.z) for v in f.verts])
        lo, hi = pts.min(0), pts.max(0)
        edges = pts - np.roll(pts, 1, axis=0)
        axes = np.column_stack((-edges[:, 1], edges[:, 0]))
        if sign*f.normal.y < -.02:
            for q, low, high, other_axes in charts:
                if np.any(lo >= high) or np.any(low >= hi):
                    continue
                normals = np.vstack((axes, other_axes)).T
                p1, p2 = pts @ normals, q @ normals
                if np.all(np.minimum(p1.max(0), p2.max(0)) - np.maximum(p1.min(0), p2.min(0)) > 1e-11):
                    break
            else:
                for loop, point in zip(f.loops, pts):
                    loop[uv].uv = point
                panels.append(f.index)
                charts.append((pts, lo, hi, axes))
                continue
        folds.append(f)

    bounds = np.concatenate([item[0] for item in charts])
    lm["projection_bakes"].append((rect, bounds.min(0).tolist(), bounds.max(0).tolist(), sign))
    _map_uv_zone_to_rect(bm, uv, panels, rect)
    x0, y0, x1, y1 = folds_rect
    if lm["trace_bun_surface"]:
        # The thin apron can recede behind a fold even on a camera-visible face.
        # Peel those triangles into disjoint X/Z charts with the same source view.
        layers = []
        for f in folds:
            pts = np.array([(sign*v.co.x, v.co.z) for v in f.verts])
            lo, hi = pts.min(0), pts.max(0)
            for layer in layers:
                if all(np.any(lo >= other_hi) or np.any(other_lo >= hi) for _, other_lo, other_hi in layer):
                    break
            else:
                layer = []
                layers.append(layer)
            layer.append((f, lo, hi))
        widths = [math.sqrt(sum(f.calc_area() for f, _, _ in layer)) for layer in layers]
        start = x0
        for layer, weight in zip(layers, widths):
            end = start + (x1-x0)*weight/sum(widths)
            tile = (start+.002, y0, end-.002, y1)
            lo = np.min([low for _,low,_ in layer], axis=0)
            hi = np.max([high for _,_,high in layer], axis=0)
            for f, _, _ in layer:
                for l in f.loops:
                    l[uv].uv = (sign*l.vert.co.x, l.vert.co.z)
            _map_uv_zone_to_rect(bm, uv, [f.index for f,_,_ in layer], tile)
            lm["projection_bakes"].append((tile, lo.tolist(), hi.tolist(), sign))
            start = end
        return
    cols = max(1, math.ceil(math.sqrt(len(folds)*(x1-x0)/(y1-y0))))
    rows = max(1, math.ceil(len(folds)/cols))
    w, h = (x1-x0)/cols, (y1-y0)/rows
    for i, f in enumerate(folds):
        tangent = (f.verts[1].co-f.verts[0].co).normalized()
        across = f.normal.cross(tangent)
        for l in f.loops:
            l[uv].uv = (l.vert.co.dot(tangent), l.vert.co.dot(across))
        x, y = x0 + (i % cols)*w, y0 + (i // cols)*h
        _map_uv_zone_to_rect(bm, uv, [f.index], (x+.08*w, y+.08*h, x+.92*w, y+.92*h))
    print(f"Garment {rect}: {len(panels)} panel triangles, {len(folds)} isolated folds", flush=True)


def build_priority_uvs(lp: bpy.types.Object, lm: dict) -> dict:
    """Zero-overlap PSX priority UV layout matching Silas v3."""
    activate(lp)
    while len(lp.data.uv_layers) > 1:
        lp.data.uv_layers.remove(lp.data.uv_layers[-1])
    if not lp.data.uv_layers:
        lp.data.uv_layers.new(name="UVMap")
    lp.data.uv_layers[0].name = "UVMap"

    sub_rects = {
        "head_face": (0.012, 0.560, 0.440, 0.988),
        "head_hair": (0.452, 0.610, 0.598, 0.988),
        "arm_l_front": (0.610, 0.545, 0.698, 0.988),
        "arm_l_back": (0.706, 0.545, 0.794, 0.988),
        "arm_r_front": (0.802, 0.545, 0.890, 0.988),
        "arm_r_back": (0.898, 0.545, 0.988, 0.988),
        "torso_front": (0.012, 0.130, 0.365, 0.545),
        "torso_back": (0.378, 0.130, 0.595, 0.545),
        "apron_front": (0.610, 0.338, 0.808, 0.530),
        "apron_back": (0.818, 0.338, 0.988, 0.530),
        "legs_l_front": (0.610, 0.130, 0.700, 0.328),
        "legs_r_front": (0.706, 0.130, 0.796, 0.328),
        "legs_l_back": (0.802, 0.130, 0.892, 0.328),
        "legs_r_back": (0.898, 0.130, 0.988, 0.328),
    }

    if lm.get("sterling_static"):
        sub_rects["head_hair"] = (.380, .575, .598, .988)
        sub_rects["head_face"] = (.012, .560, .368, .988)

    bm = bmesh.new()
    bm.from_mesh(lp.data)
    bm.faces.ensure_lookup_table()
    bm.normal_update()
    uv_layer = bm.loops.layers.uv.active

    zones = {"head_face": [], "head_hair": [], "hands_arms": [], "torso_upper": [], "lower_body": []}
    lm["projection_bakes"] = []
    for f in bm.faces:
        c = f.calc_center_median()
        zone = _zone_of_point(c, lm)
        if lm.get("has_brim") and zone == "head_face":
            if min(v.co.z for v in f.verts) < lm["face_z_min"] - .012:
                zone = "torso_upper"
            elif c.y > -.043 or (c.z > lm["brim_z"] + .034 and abs(f.normal.z) > .6):
                zone = "head_hair"
        zones[zone].append(f.index)

    def face_u(x, y):
        if lm.get("protected_hands") and not lm.get("sterling_static"):
            return x
        return math.atan2(x, -y + .025)

    for fi in zones["head_face"]:
        for loop in bm.faces[fi].loops:
            p = loop.vert.co
            loop[uv_layer].uv = (face_u(p.x, p.y), p.z)
    face_loops = [l for fi in zones["head_face"] for l in bm.faces[fi].loops]
    face_min = np.min([tuple(l[uv_layer].uv) for l in face_loops], axis=0)
    face_max = np.max([tuple(l[uv_layer].uv) for l in face_loops], axis=0)
    _map_uv_zone_to_rect(bm, uv_layer, zones["head_face"], sub_rects["head_face"])
    if lm.get("protected_hands") and not lm.get("sterling_static"):
        lm["projection_bakes"].append((sub_rects["head_face"], face_min.tolist(), face_max.tolist(), 1))
    if lm.get("pupils"):
        x0, y0, x1, y1 = sub_rects["head_face"]
        lm["eye_uv"] = []
        for x, y, z in lm["pupils"]:
            u, v = (np.array((face_u(x, y), z)) - face_min) / (face_max - face_min)
            lm["eye_uv"].append((x0 + float(u)*(x1-x0), y0 + float(v)*(y1-y0)))

    def _is_front(f, c) -> bool:
        return (f.normal.y <= 0.20) or (c.y < -0.04 and f.normal.y <= 0.55)

    if lm["trace_bun_surface"]:
        for front, rect in ((True, (.452,.803,.598,.988)), (False, (.452,.610,.598,.79))):
            selected = []
            sign = 1 if front else -1
            for fi in zones["head_hair"]:
                f = bm.faces[fi]
                c = f.calc_center_median()
                if (c.y < .074 * smooth(1.57, 1.65, c.z)) != front:
                    continue
                for l in f.loops:
                    l[uv_layer].uv = (sign*l.vert.co.x, l.vert.co.z)
                selected.append(fi)
            points = np.array([tuple(l[uv_layer].uv) for i in selected for l in bm.faces[i].loops])
            lm["projection_bakes"].append((rect, points.min(0).tolist(), points.max(0).tolist(), sign))
            _map_uv_zone_to_rect(bm, uv_layer, selected, rect)
    elif lm.get("sterling_static"):
        for fi in zones["head_hair"]:
            for loop in bm.faces[fi].loops:
                p = loop.vert.co
                loop[uv_layer].uv = (math.atan2(-p.x, max(.002, p.y + .026)), p.z)
        _map_uv_zone_to_rect(bm, uv_layer, zones["head_hair"], sub_rects["head_hair"])
    elif lm.get("has_brim"):
        # Coherent loft charts, with a separate planar patch for the brim top
        # and underside: projecting those onto X/Z collapses them to a line.
        hair = [[], [], []]
        for fi in zones["head_hair"]:
            f = bm.faces[fi]
            c = f.calc_center_median()
            brim = lm["brim_z"] - .02 < c.z < lm["brim_z"] + .078 and abs(f.normal.z) > .46
            chart = (1 if f.normal.z > 0 else 2) if brim else 0
            hair[chart].append(fi)
            angles = [math.atan2(l.vert.co.x, -l.vert.co.y + .014) for l in f.loops]
            if max(angles) - min(angles) > math.pi:
                angles = [a + math.tau if a < 0 else a for a in angles]
            for l, a in zip(f.loops, angles):
                p = l.vert.co
                l[uv_layer].uv = (a, p.z) if chart == 0 else (p.x, p.y)
        rects = ((.451,.611,.598,.833),(.451,.850,.598,.914),(.451,.931,.598,.989)) if any(hair[1:]) else (sub_rects["head_hair"],)
        for ids, rect in zip(hair, rects):
            _map_uv_zone_to_rect(bm, uv_layer, ids, rect)
    else:
        for fi in zones["head_hair"]:
            f = bm.faces[fi]
            front_bias = 0.0 if _is_front(f, f.calc_center_median()) else 0.32
            for loop in f.loops:
                p = loop.vert.co
                loop[uv_layer].uv = (p.x + front_bias, p.z + (0.0 if front_bias == 0.0 else 0.12))
        _map_uv_zone_to_rect(bm, uv_layer, zones["head_hair"], sub_rects["head_hair"])

    arm_axes = {}
    for s_key, s_sign in (("L", -1.0), ("R", 1.0)):
        sh = lm["hands"][s_key]["shoulder"]
        pl = lm["hands"][s_key]["palm"]
        ax = np.array([pl[0] - sh[0], pl[2] - sh[2]], dtype=np.float64)
        ax /= max(float(np.linalg.norm(ax)), 1e-4)
        # Across vector points outward/upward consistently in 2D sheet coords
        px, pz = (-ax[1] * s_sign, ax[0] * s_sign)
        arm_axes[s_key] = (float(px), float(pz), float(-ax[0]), float(-ax[1]))

    sub_buckets = {k: [] for k in sub_rects if k not in ("head_face", "head_hair")}
    for fi in zones["hands_arms"]:
        f = bm.faces[fi]
        c = f.calc_center_median()
        front = _is_front(f, c)
        s_key = "L" if c.x < 0.0 else "R"
        px, pz, vx, vz = arm_axes[s_key]
        bkey = f"arm_{s_key.lower()}_{'front' if front else 'back'}"
        u_sign = 1.0 if front else -1.0
        sub_buckets[bkey].append(fi)
        for loop in f.loops:
            pt = loop.vert.co
            loop[uv_layer].uv = (u_sign * (px * pt.x + pz * pt.z), vx * pt.x + vz * pt.z)

    for fi in zones["torso_upper"]:
        f = bm.faces[fi]
        c = f.calc_center_median()
        bkey = "torso_front" if _is_front(f, c) else "torso_back"
        sub_buckets[bkey].append(fi)
        for loop in f.loops:
            p = loop.vert.co
            loop[uv_layer].uv = (p.x if bkey == "torso_front" else -p.x, p.z)

    skirt_cut = lm["cloth_bottom"] if lm.get("protected_hands") else lm["knee_z"] + 0.04
    apron_faces: list[int] = []
    for fi in zones["lower_body"]:
        f = bm.faces[fi]
        c = f.calc_center_median()
        if c.z >= skirt_cut:
            if lm.get("protected_hands"):
                front = c.y < .005 if lm["trace_bun_surface"] else f.normal.y < .025
                bkey = "apron_front" if front else "apron_back"
                sub_buckets[bkey].append(fi)
                for loop in f.loops:
                    p = loop.vert.co
                    loop[uv_layer].uv = (p.x if front else -p.x, p.z)
            else:
                apron_faces.append(fi)
            continue
        if c.x < 0.0 and f.normal.y <= 0.05:
            bkey = "legs_l_front"
            proj_fn = lambda p: (p.x, p.z)
        elif c.x >= 0.0 and f.normal.y <= 0.05:
            bkey = "legs_r_front"
            proj_fn = lambda p: (p.x, p.z)
        elif c.x < 0.0:
            bkey = "legs_l_back"
            proj_fn = lambda p: (-p.x, p.z)
        else:
            bkey = "legs_r_back"
            proj_fn = lambda p: (-p.x, p.z)
        sub_buckets[bkey].append(fi)
        for loop in f.loops:
            loop[uv_layer].uv = proj_fn(loop.vert.co)

    for bkey, flist in sub_buckets.items():
        if not flist:
            continue
        if lm.get("protected_hands") and bkey in ("apron_front", "apron_back", "torso_front"):
            if bkey != "torso_front" or lm["has_brim"]:
                tile = {"torso_front": (.008,.008,.220,.108), "apron_front": (.230,.008,.382,.108),
                        "apron_back": (.392,.008,.545,.108)}[bkey]
                layout_layered_cloth(bm, uv_layer, flist, sub_rects[bkey], tile, bkey != "apron_back", lm)
                continue
        _map_uv_zone_to_rect(bm, uv_layer, flist, sub_rects[bkey])

    bm.to_mesh(lp.data)
    bm.free()
    lp.data.update()

    if apron_faces:
        activate(lp)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_mode(type="FACE")
        bpy.ops.mesh.select_all(action="DESELECT")
        bm_e = bmesh.from_edit_mesh(lp.data)
        bm_e.faces.ensure_lookup_table()
        for fi in apron_faces:
            bm_e.faces[fi].select = True
        bmesh.update_edit_mesh(lp.data)
        bpy.ops.uv.smart_project(angle_limit=math.radians(66.0), island_margin=0.03, scale_to_bounds=True)
        uv_e = bm_e.loops.layers.uv.active
        _map_uv_zone_to_rect(bm_e, uv_e, apron_faces, (0.614, 0.342, 0.984, 0.526))
        bmesh.update_edit_mesh(lp.data)
        bpy.ops.object.mode_set(mode="OBJECT")

    return sub_rects


def bake_1024_maps(hp: bpy.types.Object, lp: bpy.types.Object, bake_dir: Path, cage: float = .018) -> tuple[Path, Path, Path]:
    """Bake 1024x1024 EMIT albedo, AO, and UV coverage mask from untouched Tripo HP mesh."""
    bake_dir.mkdir(parents=True, exist_ok=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.use_denoising = False

    orig_mats = list(hp.data.materials)
    base_img = None
    for mat in orig_mats:
        if mat and mat.use_nodes:
            for n in mat.node_tree.nodes:
                if n.type == "TEX_IMAGE" and n.image:
                    base_img = n.image
                    break
        if base_img:
            break
    if base_img is None:
        raise RuntimeError("No basecolor image found on Tripo highpoly mesh")

    emit_mat = bpy.data.materials.new("TempBakeEmit")
    emit_mat.use_nodes = True
    nt = emit_mat.node_tree
    nt.nodes.clear()
    out_n = nt.nodes.new("ShaderNodeOutputMaterial")
    em_n = nt.nodes.new("ShaderNodeEmission")
    tex_n = nt.nodes.new("ShaderNodeTexImage")
    tex_n.image = base_img
    nt.links.new(tex_n.outputs["Color"], em_n.inputs["Color"])
    nt.links.new(em_n.outputs["Emission"], out_n.inputs["Surface"])

    lp_bake_mat = bpy.data.materials.new("BakeTargetMat")
    lp_bake_mat.use_nodes = True
    lp_nt = lp_bake_mat.node_tree
    target_node = lp_nt.nodes.new("ShaderNodeTexImage")
    lp.data.materials.clear()
    lp.data.materials.append(lp_bake_mat)

    def _run_bake(img_name: str, bake_type: str, samples: int, color_space: str, out_file: Path) -> None:
        img = bpy.data.images.new(img_name, width=1024, height=1024, alpha=False, float_buffer=False)
        img.colorspace_settings.name = color_space
        target_node.image = img
        for n in lp_nt.nodes:
            n.select = False
        target_node.select = True
        lp_nt.nodes.active = target_node
        scene.cycles.samples = samples
        scene.render.bake.use_selected_to_active = True
        scene.render.bake.cage_extrusion = cage
        scene.render.bake.max_ray_distance = 0.060
        scene.render.bake.margin = 4
        scene.render.bake.use_clear = True
        bpy.ops.object.select_all(action="DESELECT")
        hp.select_set(True)
        lp.select_set(True)
        bpy.context.view_layer.objects.active = lp
        bpy.ops.object.bake(type=bake_type)
        img.filepath_raw = str(out_file)
        img.file_format = "PNG"
        img.save()

    diff_path = bake_dir / "bake_diffuse_1024.png"
    ao_path = bake_dir / "bake_ao_1024.png"
    mask_path = bake_dir / "bake_uv_mask_1024.png"

    hp.data.materials.clear()
    hp.data.materials.append(emit_mat)
    _run_bake("BakeDiff", "EMIT", 4, "sRGB", diff_path)

    hp.data.materials.clear()
    for m in orig_mats:
        hp.data.materials.append(m)
    _run_bake("BakeAO", "AO", 24, "Non-Color", ao_path)

    mask_mat = bpy.data.materials.new("TempMaskMat")
    mask_mat.use_nodes = True
    mnt = mask_mat.node_tree
    mnt.nodes.clear()
    m_out = mnt.nodes.new("ShaderNodeOutputMaterial")
    m_em = mnt.nodes.new("ShaderNodeEmission")
    m_em.inputs["Color"].default_value = (1.0, 1.0, 1.0, 1.0)
    mnt.links.new(m_em.outputs["Emission"], m_out.inputs["Surface"])
    m_tex = mnt.nodes.new("ShaderNodeTexImage")
    m_img = bpy.data.images.new("BakeMask", width=1024, height=1024, alpha=False, is_data=True)
    m_img.colorspace_settings.name = "Non-Color"
    m_tex.image = m_img
    for n in mnt.nodes:
        n.select = False
    m_tex.select = True
    mnt.nodes.active = m_tex
    lp.data.materials.clear()
    lp.data.materials.append(mask_mat)
    scene.cycles.samples = 1
    scene.render.bake.use_selected_to_active = False
    scene.render.bake.margin = 2
    scene.render.bake.use_clear = True
    bpy.ops.object.select_all(action="DESELECT")
    lp.select_set(True)
    bpy.context.view_layer.objects.active = lp
    bpy.ops.object.bake(type="EMIT")
    m_img.filepath_raw = str(mask_path)
    m_img.file_format = "PNG"
    m_img.save()

    bpy.data.materials.remove(mask_mat)
    bpy.data.materials.remove(emit_mat)
    bpy.data.materials.remove(lp_bake_mat)
    return diff_path, ao_path, mask_path


def _load_np(path: Path) -> np.ndarray:
    img = bpy.data.images.load(str(path), check_existing=False)
    img.colorspace_settings.name = "Non-Color"
    w, h = img.size[0], img.size[1]
    arr = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)[..., :3]
    bpy.data.images.remove(img)
    return arr


def _save_np(path: Path, rgb_01: np.ndarray) -> None:
    h, w, _ = rgb_01.shape
    rgba = np.ones((h, w, 4), dtype=np.float32)
    rgba[..., :3] = np.clip(rgb_01, 0.0, 1.0)
    img = bpy.data.images.new(path.stem, width=w, height=h, alpha=False, is_data=True)
    img.colorspace_settings.name = "Non-Color"
    img.pixels[:] = rgba.ravel()
    img.filepath_raw = str(path)
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def _dilate_uv_margins(diff: np.ndarray, ao: np.ndarray, mask: np.ndarray, iters: int = 16) -> tuple[np.ndarray, np.ndarray]:
    d_out = diff.copy()
    a_out = ao.copy()
    filled = mask > 0.5
    yy = np.arange(diff.shape[0])[:, None] >= 0
    reserved = ((np.arange(diff.shape[0])[:, None] < diff.shape[0] * 31 / 256)
                & (np.arange(diff.shape[1])[None, :] >= diff.shape[1] * 140 / 256))
    for _ in range(iters):
        target = yy & (~filled) & (~reserved)
        if not np.any(target):
            break
        pad_d = np.pad(d_out, ((1, 1), (1, 1), (0, 0)), mode="edge")
        pad_a = np.pad(a_out, ((1, 1), (1, 1), (0, 0)), mode="edge")
        pad_v = np.pad(filled.astype(np.float32), ((1, 1), (1, 1)), mode="constant", constant_values=0.0)
        acc_d = np.zeros_like(d_out)
        acc_a = np.zeros_like(a_out)
        acc_w = np.zeros(diff.shape[:2], dtype=np.float32)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                if dy == 0 and dx == 0:
                    continue
                w = pad_v[1 + dy : 1 + dy + diff.shape[0], 1 + dx : 1 + dx + diff.shape[1]]
                acc_d += pad_d[1 + dy : 1 + dy + diff.shape[0], 1 + dx : 1 + dx + diff.shape[1]] * w[..., None]
                acc_a += pad_a[1 + dy : 1 + dy + diff.shape[0], 1 + dx : 1 + dx + diff.shape[1]] * w[..., None]
                acc_w += w
        fillable = target & (acc_w > 0.0)
        if not np.any(fillable):
            break
        d_out[fillable] = acc_d[fillable] / acc_w[fillable][..., None]
        a_out[fillable] = acc_a[fillable] / acc_w[fillable][..., None]
        filled[fillable] = True
    return d_out, a_out


def sample_visible_panels(hp, charts, diffuse, ao, inside):
    """Transfer the visible source texels along each panel's projection axis."""
    mesh = hp.data
    mesh.calc_loop_triangles()
    triangles = np.array([t.vertices[:] for t in mesh.loop_triangles])
    coords = np.array([v.co[:] for v in mesh.vertices])
    xz = coords[triangles][:,:,[0,2]]
    texture_uv = np.array([u.vector[:] for u in mesh.uv_layers.active.uv])
    tri_uv = texture_uv[[t.loops[:] for t in mesh.loop_triangles]]
    tree = BVHTree.FromPolygons(coords.tolist(), triangles.tolist(), all_triangles=True)
    tex = None
    for mat in hp.data.materials:
        if mat and mat.use_nodes:
            for node in mat.node_tree.nodes:
                if node.type == "TEX_IMAGE" and node.image:
                    tex = node.image
                    break
        if tex:
            break
    if tex is None:
        raise RuntimeError("No basecolor image found on Tripo highpoly mesh")
    original_space = tex.colorspace_settings.name
    tex.colorspace_settings.name = "Non-Color"
    width, height = tex.size
    pixels = np.empty((height, width, 4), dtype="f")
    tex.pixels.foreach_get(pixels.ravel())
    tex.colorspace_settings.name = original_space
    for (u0,v0,u1,v1), lo, hi, sign in charts:
        rows, cols = np.nonzero(inside)
        u, v = (cols+.5)/1024, (rows+.5)/1024
        use = (u >= u0) & (u <= u1) & (v >= v0) & (v <= v1)
        rows, cols = rows[use], cols[use]
        if len(rows) == 0:
            continue
        x = sign * (lo[0] + (u[use]-u0)/max(u1-u0, 1e-6)*(hi[0]-lo[0]))
        z = lo[1] + (v[use]-v0)/max(v1-v0, 1e-6)*(hi[1]-lo[1])
        direction = Vector((0,sign,0))
        hits = [tree.ray_cast(Vector((a,-sign,b)), direction)[2] for a,b in zip(x,z)]
        ids = np.array([-1 if i is None else i for i in hits], dtype=np.int64)
        valid = ids >= 0
        if not np.any(valid):
            continue
        ids, rows, cols = ids[valid], rows[valid], cols[valid]
        a, b, c = xz[ids].transpose(1,0,2)
        ab, ac, ap = b-a, c-a, np.column_stack((x[valid], z[valid]))-a
        cross = lambda p,q: p[:,0]*q[:,1]-p[:,1]*q[:,0]
        det = cross(ab,ac)
        uv0, uv1, uv2 = tri_uv[ids].transpose(1,0,2)
        uv = uv0 + (cross(ap,ac)/det)[:,None]*(uv1-uv0) + (cross(ab,ap)/det)[:,None]*(uv2-uv0)
        xy = np.clip(uv*(width,height)-.5, (0,0), (width-1.001,height-1.001))
        ix, iy = xy.astype(int).T
        wx, wy = (xy-xy.astype(int)).T[:,:,None]
        low = pixels[iy,ix,:3]*(1-wx) + pixels[iy,ix+1,:3]*wx
        high = pixels[iy+1,ix,:3]*(1-wx) + pixels[iy+1,ix+1,:3]*wx
        diffuse[rows,cols] = low*(1-wy) + high*wy
        ao[rows,cols,0] = np.maximum(.72, ao[rows,cols,0])


def build_psx_atlas_256(
    diff_path: Path,
    ao_path: Path,
    mask_path: Path,
    out_atlas: Path,
    swatch_rgb: tuple[float, float, float],
    seed: int,
    npc_id: str = "",
    eye_uv: list | None = None,
    panel_source=None,
) -> None:
    """Convert 1024px Cycles bakes into Silas-matched 256x256 5-bit Bayer PSX atlas."""
    diff_1024 = _load_np(diff_path)
    ao_1024 = _load_np(ao_path)[..., :1]
    uv_mask = _load_np(mask_path)[..., 0]

    # Heal black ray-miss holes safely + Silas-style overhang pocket heal outside head_face
    inside = uv_mask > 0.5
    if panel_source:
        sample_visible_panels(*panel_source, diff_1024, ao_1024, inside)
    yy, xx = np.mgrid[0:1024, 0:1024]
    in_face = (
        (xx >= int(0.008 * 1024))
        & (xx <= int(0.448 * 1024))
        & (yy >= int(0.554 * 1024))
        & (yy <= int(0.994 * 1024))
    )
    body_bad_core = inside & (~in_face) & ((diff_1024.max(axis=-1) < 0.045) | (ao_1024[..., 0] < 0.18))
    b_pad = np.pad(body_bad_core, ((2, 2), (2, 2)), mode="constant", constant_values=False)
    body_bad_dil = np.zeros_like(body_bad_core)
    for dy in range(-2, 3):
        for dx in range(-2, 3):
            if dx * dx + dy * dy <= 5:
                body_bad_dil |= b_pad[2 + dy : 2 + dy + 1024, 2 + dx : 2 + dx + 1024]
    face_bad = inside & in_face & ((diff_1024.max(axis=-1) < 0.025) | (ao_1024[..., 0] < 0.06))
    bad = face_bad | (inside & (~in_face) & body_bad_dil)
    for _ in range(80):
        if not np.any(bad):
            break
        valid = inside & (~bad)
        pad_d = np.pad(diff_1024, ((1, 1), (1, 1), (0, 0)), mode="edge")
        pad_a = np.pad(ao_1024, ((1, 1), (1, 1), (0, 0)), mode="edge")
        pad_v = np.pad(valid.astype(np.float32), ((1, 1), (1, 1)), mode="constant", constant_values=0.0)
        acc_d = np.zeros_like(diff_1024)
        acc_a = np.zeros_like(ao_1024)
        acc_w = np.zeros(diff_1024.shape[:2], dtype=np.float32)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                if dy == 0 and dx == 0:
                    continue
                w = pad_v[1 + dy : 1 + dy + 1024, 1 + dx : 1 + dx + 1024]
                acc_d += pad_d[1 + dy : 1 + dy + 1024, 1 + dx : 1 + dx + 1024] * w[..., None]
                acc_a += pad_a[1 + dy : 1 + dy + 1024, 1 + dx : 1 + dx + 1024] * w[..., None]
                acc_w += w
        fill = bad & (acc_w > 0.0)
        if not np.any(fill):
            break
        diff_1024[fill] = acc_d[fill] / acc_w[fill][..., None]
        ao_1024[fill] = acc_a[fill] / acc_w[fill][..., None]
        bad[fill] = False

    if eye_uv:
        for u, v in eye_uv:
            r = np.hypot((xx / 1024 - u) / 0.050, (yy / 1024 - v) / 0.034)
            amount = np.clip((1.28 - r) / 0.45, 0, 1) * inside
            ao_1024[..., 0] += np.maximum(0, 0.72 - ao_1024[..., 0]) * amount
    ao_1024[..., 0] = np.where(inside & in_face, np.maximum(ao_1024[..., 0], 0.72), ao_1024[..., 0])

    # Restore crisp dark-hazel iris & pupil directly at Ruby's verified 1024px sclera sockets
    if npc_id == "ruby":
        ruby_eye_px = [(166.5, 803.0), (301.0, 803.0)]
        eye_uv = [(px / 1024.0, py / 1024.0) for px, py in ruby_eye_px]
        for cx, cy in ruby_eye_px:
            dx = xx - cx
            dy = yy - cy
            ir = np.hypot(dx, dy)
            # Clip strictly below upper lid lash line (dy <= 7.0) so we never paint over lashes
            in_open = (dy <= 7.0) & inside
            iris_w = np.clip((11.5 - ir) / 1.8, 0.0, 1.0) * in_open
            hazel = np.where(
                (dy < -1.5)[..., None],
                np.array([0.34, 0.19, 0.09], dtype=np.float32),
                np.array([0.17, 0.095, 0.055], dtype=np.float32),
            )
            diff_1024 = diff_1024 * (1.0 - 0.88 * iris_w[..., None]) + hazel * (0.88 * iris_w[..., None])
            pupil_w = np.clip((5.2 - ir) / 1.2, 0.0, 1.0) * in_open
            diff_1024 = diff_1024 * (1.0 - 0.94 * pupil_w[..., None]) + np.array([0.025, 0.020, 0.020], dtype=np.float32) * (0.94 * pupil_w[..., None])
            glint = (np.hypot(dx + 3.0, dy - 2.5) <= 1.8) & in_open
            diff_1024[glint] = np.array([0.92, 0.88, 0.80], dtype=np.float32)

    diff_pad, ao_pad = _dilate_uv_margins(diff_1024, ao_1024, uv_mask, iters=20)

    # Silas v3 unsharp mask before box downsampling.
    pad = np.pad(diff_pad, ((2, 2), (2, 2), (0, 0)), mode="edge")
    blur = sum(pad[y:y + 1024, x:x + 1024] for y in range(5) for x in range(5)) / 25.0
    diff_pad = np.clip(diff_pad + .35 * (diff_pad - blur), 0.0, 1.0)
    blocks_d = diff_pad.reshape(256, 4, 256, 4, 3)
    d_256 = blocks_d.mean(axis=(1, 3))
    ao_256 = ao_pad.reshape(256, 4, 256, 4, 1).mean(axis=(1, 3))

    # Preserve tiny dark pupils/lashes from washing out in 4x4 averaging inside high-contrast eye cells
    eye_specs = {
        "flint": (0.145, 0.295, 0.880, 0.945, 0.10, 0.55, 1.00),
        "amos": (0.135, 0.315, 0.895, 0.968, 0.09, 0.62, 0.78),
        "boone": (0.012, 0.440, 0.560, 0.988, 0.075, 0.48, 0.88),
        "clara": (0.012, 0.440, 0.560, 0.988, 0.095, 0.42, 1.00),
        "ruby": (0.012, 0.440, 0.560, 0.988, 0.085, 0.52, 0.86),
        "father_matteo": (0.012, 0.440, 0.560, 0.988, 0.105, 0.29, 1.00),
        "jed": (0.012, 0.440, 0.560, 0.988, 0.105, 0.28, 1.00),
        "hank": (0.012, 0.440, 0.560, 0.988, 0.100, 0.34, 1.00),
        "sterling": (0.012, 0.440, 0.560, 0.988, 0.100, 0.34, 1.00),
    }
    if npc_id in eye_specs:
        u0, u1, v0, v1, c_thr, max_b, dark_gain = eye_specs[npc_id]
        flat_b = blocks_d.transpose(0, 2, 1, 3, 4).reshape(256, 256, 16, 3)
        b_lum = 0.299 * flat_b[..., 0] + 0.587 * flat_b[..., 1] + 0.114 * flat_b[..., 2]
        order = np.argsort(b_lum, axis=2)
        q2_idx = order[..., 2]  # 2nd-darkest subpixel out of 16 avoids single-pixel dark noise
        yy256, xx256 = np.mgrid[0:256, 0:256]
        dark_rgb = flat_b[yy256, xx256, q2_idx]
        contrast = b_lum.max(axis=2) - b_lum.min(axis=2)
        eye_zone = (
            (xx256 >= int(u0 * 256))
            & (xx256 <= int(u1 * 256))
            & (yy256 >= int(v0 * 256))
            & (yy256 <= int(v1 * 256))
        )
        if eye_uv:
            eye_zone &= np.logical_or.reduce([
                ((xx256+.5-u*256)/5.8)**2 + ((yy256+.5-v*256)/3.4)**2 < 1.
                for u, v in eye_uv
            ])
        blend = np.where(eye_zone & (contrast > c_thr), np.clip((contrast - c_thr) * 2.2, 0.0, max_b), 0.0)[..., None]
        d_256 = d_256 * (1.0 - blend) + dark_rgb * blend
        if dark_gain < 0.999:
            lum_256 = 0.299 * d_256[..., 0] + 0.587 * d_256[..., 1] + 0.114 * d_256[..., 2]
            darken_mask = eye_zone & (lum_256 < 0.28)
            d_256 = np.where(darken_mask[..., None], d_256 * dark_gain, d_256)

    # Silas v3 frontier AO multiply + muted saturation + slight gamma lift
    ao_mult = np.clip(0.50 + 0.54 * (ao_256 ** 1.20), 0.36, 1.04)
    lit = d_256 * ao_mult
    lum = (0.299 * lit[..., 0] + 0.587 * lit[..., 1] + 0.114 * lit[..., 2])[..., None]
    desat = lit * 0.85 + lum * 0.15
    lifted = np.power(np.clip(desat, 0.0, 1.0), 0.90)

    rng = np.random.default_rng(seed)
    gritty = np.clip(lifted + rng.normal(0.0, 0.012, lifted.shape).astype(np.float32), 0.0, 1.0)

    # Paint 1890s miniature PSX textures into reserved bottom-right swatch strip (rows 0..30, cols 143..255)
    y_band = int(256 * 0.118)
    patina = rng.normal(0.0, 0.016, (y_band, 113, 1)).astype(np.float32)
    gritty[0:y_band, 143:256] = np.clip(np.array(swatch_rgb, dtype=np.float32)[None, None, :] + patina, 0.0, 1.0)
    sy, sx = np.mgrid[0:y_band, 0:113]
    if npc_id == "amos":
        # 144..195: amber-ochre papery onion skin with vertical fibrous ribs
        rib = 0.055 * np.sin((sx - 2.0) * 0.52) - 0.08 * np.clip((7.0 - sy) / 7.0, 0.0, 1.0)
        gritty[0:y_band, 144:196] = np.clip(np.array([0.71, 0.50, 0.21]) + rib[:, 1:53, None] + patina[:, 1:53], 0.0, 1.0)
        # 197..233: concentric cream cut-onion rings
        dist_r = np.hypot((sx - 72.0) * 0.9, (sy - 15.0) * 1.1)
        rings = 0.075 * np.sin(dist_r * 1.45)
        cut_base = np.array([0.87, 0.84, 0.72]) + rings[:, 54:90, None]
        rim_t = np.clip((dist_r[:, 54:90] - 13.0) / 3.0, 0.0, 1.0)[..., None]
        cut_col = cut_base * (1.0 - rim_t) + np.array([0.66, 0.45, 0.19]) * rim_t
        gritty[0:y_band, 197:233] = np.clip(cut_col + patina[:, 54:90], 0.0, 1.0)
        # 235..255: olive shoot + dry root tuft
        root_t = np.clip((8.0 - sy[:, 92:112]) / 8.0, 0.0, 1.0)[..., None]
        sp_col = np.array([0.36, 0.42, 0.23]) * (1.0 - root_t) + np.array([0.30, 0.23, 0.15]) * root_t
        gritty[0:y_band, 235:255] = np.clip(sp_col + patina[:, 92:112], 0.0, 1.0)
    elif npc_id == "flint":
        # 144..182: cobalt glass (matches flint_wagon.glb #1C48B0) with crisp vertical glint column
        glint_c = np.exp(-((sx[:, 1:39] - 14.0) / 3.2) ** 2)[..., None] * 0.16
        cob = np.array([0.11, 0.28, 0.70]) + glint_c - 0.03 * np.cos((sx[:, 1:39] - 19.0) * 0.25)[..., None]
        gritty[0:y_band, 144:182] = np.clip(cob + patina[:, 1:39], 0.0, 1.0)
        # 184..217: bordered 1890s cream parchment apothecary label w/ crimson header & sepia ink lines
        lbl = np.full((y_band, 33, 3), np.array([0.84, 0.78, 0.63], dtype=np.float32))
        lx, ly = np.mgrid[0:y_band, 0:33][1], np.mgrid[0:y_band, 0:33][0]
        border = (lx <= 1) | (lx >= 31) | (ly <= 1) | (ly >= y_band - 2)
        lbl[border] = np.array([0.24, 0.17, 0.12])
        lbl[(ly >= 20) & (ly <= 23) & (lx >= 3) & (lx <= 29)] = np.array([0.52, 0.13, 0.13])
        for row_t in (15, 11, 7):
            lbl[(ly == row_t) & (lx >= 4) & (lx <= 28) & ((lx % 2 == 0) | (lx < 16))] = np.array([0.18, 0.14, 0.10])
        gritty[0:y_band, 184:217] = np.clip(lbl + patina[:, 41:74] * 0.5, 0.0, 1.0)
        # 219..235: porous cork + 237..255: dark chestnut mustache hair grain
        gritty[0:y_band, 219:235] = np.clip(np.array([0.55, 0.42, 0.26]) + patina[:, 76:92] * 1.4, 0.0, 1.0)
        m_shade = 0.025 * np.sin((sx[:, 94:112] - 94.0) * 0.9) - 0.025 * (1.0 - sy[:, 94:112] / max(y_band, 1))
        gritty[0:y_band, 237:255] = np.clip(np.array([0.145, 0.118, 0.094]) + m_shade[..., None] + patina[:, 94:112] * 0.6, 0.0, 1.0)
    elif npc_id == "boone":
        # 144..183: blued steel (fluted metallic gleam) | 185..223: oiled walnut | 225..255: tarnished brass
        glint_s = 0.08 * np.exp(-((sx[:, 1:40] - 18.0) / 4.0) ** 2)[..., None]
        gritty[0:y_band, 144:183] = np.clip(np.array([0.21, 0.24, 0.28]) + glint_s + patina[:, 1:40], 0.0, 1.0)
        w_grain = 0.035 * np.sin((sx[:, 42:80] * 0.6 + sy[:, 42:80] * 0.25))
        gritty[0:y_band, 185:223] = np.clip(np.array([0.38, 0.21, 0.12]) + w_grain[..., None] + patina[:, 42:80], 0.0, 1.0)
        gritty[0:y_band, 225:255] = np.clip(np.array([0.62, 0.49, 0.24]) + patina[:, 82:112], 0.0, 1.0)
    elif npc_id == "ruby":
        # 145..205: crisp square-cornered ivory Faro card face w/ dark border, red corner pips & diamond center
        fc = np.full((y_band, 60, 3), np.array([0.88, 0.84, 0.74], dtype=np.float32))
        fy, fx = np.mgrid[0:y_band, 0:60]
        fc[(fx <= 1) | (fx >= 58) | (fy <= 1) | (fy >= y_band - 2)] = np.array([0.24, 0.20, 0.18])
        pip = ((np.abs(fx - 30) + np.abs(fy - 15) <= 5)
               | ((np.abs(fx - 7) + np.abs(fy - 22)) <= 3)
               | ((np.abs(fx - 52) + np.abs(fy - 7)) <= 3))
        fc[pip] = np.array([0.58, 0.13, 0.14])
        gritty[0:y_band, 145:205] = np.clip(fc + patina[:, 2:62] * 0.4, 0.0, 1.0)
        # 207..255: Russell & Morgan Squared Faro #366 crimson full-bleed diamond lattice back
        bk = np.full((y_band, 48, 3), np.array([0.48, 0.12, 0.14], dtype=np.float32))
        by, bx = np.mgrid[0:y_band, 0:48]
        lattice = (((bx + by) % 5 == 0) | ((bx - by) % 5 == 0)) & (bx >= 2) & (bx <= 45) & (by >= 2) & (by <= y_band - 3)
        bk[lattice] = np.array([0.84, 0.78, 0.68])
        bk[(bx == 1) | (bx == 46) | (by == 1) | (by == y_band - 2)] = np.array([0.84, 0.78, 0.68])
        gritty[0:y_band, 207:255] = np.clip(bk + patina[:, 64:112] * 0.4, 0.0, 1.0)
    elif npc_id == "clara":
        gritty[:y_band, 232:256] = np.clip(np.array([0.09, 0.07, 0.06])[None, None, :] + patina[:, 89:113], 0.0, 1.0)

    bayer = (
        np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=np.float32) / 16.0 - 0.5
    )
    tile = np.tile(bayer, (256 // 4, 256 // 4))[:, :, None]
    dithered = np.clip(gritty + tile * 0.036, 0.0, 1.0)
    final_rgb = np.clip(np.round(dithered * 24.0) / 24.0, 0.0, 1.0)
    _save_np(out_atlas, final_rgb)


def build_flint_mustache_mesh() -> bpy.types.Object:
    """Build closed, faceted PSX 3D handlebar mustache anchored to Barnaby Flint's upper lip."""
    stations = [
        (0.000, -0.149, 1.592, 0.0085, 0.0060, 0.0062, 0.0075),
        (0.012, -0.151, 1.590, 0.0115, 0.0070, 0.0084, 0.0110),
        (0.024, -0.147, 1.585, 0.0112, 0.0070, 0.0082, 0.0108),
        (0.036, -0.140, 1.581, 0.0096, 0.0065, 0.0070, 0.0092),
        (0.047, -0.132, 1.584, 0.0074, 0.0052, 0.0054, 0.0064),
        (0.055, -0.128, 1.592, 0.0046, 0.0038, 0.0036, 0.0038),
    ]
    bm = bmesh.new()

    def _ring(sign: float, row: tuple[float, float, float, float, float, float, float]) -> list:
        xa, yc, zc, ryf, ryb, rzt, rzb = row
        x = sign * xa
        return [
            bm.verts.new((x, yc, zc + rzt)),
            bm.verts.new((x, yc - ryf, zc - 0.001)),
            bm.verts.new((x, yc + 0.001, zc - rzb)),
            bm.verts.new((x, yc + ryb, zc)),
        ]

    center_ring = _ring(1.0, stations[0])
    for sign in (-1.0, 1.0):
        rings = [center_ring] + [_ring(sign, st) for st in stations[1:]]
        for r0, r1 in zip(rings[:-1], rings[1:]):
            for k in range(4):
                kn = (k + 1) % 4
                quad = (r0[k], r0[kn], r1[kn], r1[k]) if sign > 0 else (r1[k], r1[kn], r0[kn], r0[k])
                bm.faces.new(quad)
        tip_v = bm.verts.new((sign * 0.060, -0.130, 1.600))
        last = rings[-1]
        for k in range(4):
            kn = (k + 1) % 4
            tri = (last[k], last[kn], tip_v) if sign > 0 else (last[kn], last[k], tip_v)
            bm.faces.new(tri)

    bmesh.ops.triangulate(bm, faces=list(bm.faces))
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    for e in bm.edges:
        e.smooth = False
    for f in bm.faces:
        f.smooth = False

    mesh = bpy.data.meshes.new("Flint_MustacheMesh")
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    obj = bpy.data.objects.new("Flint_Mustache", mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def attach_comb_to_body(body: bpy.types.Object, comb: bpy.types.Object, rig_temp: bpy.types.Object) -> None:
    """UV-map head prop (comb/mustache) across the bottom swatch band and join rigidly to head."""
    mesh = comb.data
    while len(mesh.uv_layers) > 1:
        mesh.uv_layers.remove(mesh.uv_layers[-1])
    if not mesh.uv_layers:
        mesh.uv_layers.new(name="UVMap")
    mesh.uv_layers[0].name = body.data.uv_layers[0].name
    uv_layer = mesh.uv_layers[0].data
    xs = [v.co.x for v in mesh.vertices]
    zs = [v.co.z for v in mesh.vertices]
    x0, x1 = min(xs), max(xs)
    z0, z1 = min(zs), max(zs)
    dx = max(x1 - x0, 1e-4)
    dz = max(z1 - z0, 1e-4)
    for f in mesh.polygons:
        f.use_smooth = False
        for li in f.loop_indices:
            co = mesh.vertices[mesh.loops[li].vertex_index].co
            uv_layer[li].uv = (238.5 / 256.0 + (15.0 / 256.0) * ((co.x - x0) / dx), 0.015 + 0.085 * ((co.z - z0) / dz))

    comb.data.materials.clear()
    comb.data.materials.append(body.data.materials[0])
    comb.vertex_groups.clear()
    comb.vertex_groups.new(name="head").add(list(range(len(mesh.vertices))), 1.0, "REPLACE")

    # Mark sharp edges on comb so edge-split keeps crisp facets
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.triangulate(bm, faces=list(bm.faces))
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    for e in bm.edges:
        e.smooth = False
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()

    activate(body)
    comb.select_set(True)
    bpy.ops.object.join()


def build_rig_for_landmarks(collection, name: str, lm: dict, standing_pose: dict | None = None):
    """Build canonical 22-bone PSX rig fitted to measured landmarks (roll=0 on neck/head!)."""
    rig = humanoid_rig(collection)
    rig.name = name
    activate(rig)
    bpy.ops.object.mode_set(mode="EDIT")
    bones = rig.data.edit_bones

    h = lm["height"]
    neck_z = lm["face_z_min"] - 0.015
    head_mid = lm["face_z_min"] + 0.045
    hip_z = lm["hip_z"]
    spine_z = hip_z + (neck_z - hip_z) * 0.42
    sh_z = lm["shoulder_z"]
    tx = lm["thigh_x"]
    kz = lm["knee_z"]
    az = lm["ankle_z"]

    bones["root"].head = coord((0.0, 0.0, 0.0))
    bones["root"].tail = coord((0.0, 0.14, 0.0))
    bones["hips"].head = coord((0.0, hip_z - 0.04, 0.0))
    bones["hips"].tail = coord((0.0, spine_z, 0.0))
    bones["spine"].head = coord((0.0, spine_z, 0.0))
    bones["spine"].tail = coord((0.0, spine_z + (neck_z - spine_z) * 0.50, 0.0))
    bones["chest"].head = bones["spine"].tail.copy()
    bones["chest"].tail = coord((0.0, neck_z, 0.0))
    bones["neck"].head = coord((0.0, neck_z, 0.0))
    bones["neck"].tail = coord((0.0, head_mid, 0.0))
    bones["head"].head = coord((0.0, head_mid, 0.0))
    bones["head"].tail = coord((0.0, h - 0.02, 0.0))

    for side, sign in (("L", -1.0), ("R", 1.0)):
        hinfo = lm["hands"][side]
        sh = coord((hinfo["shoulder"][0], hinfo["shoulder"][2], -hinfo["shoulder"][1]))
        el_a = coord((hinfo["elbow"][0], hinfo["elbow"][2], -hinfo["elbow"][1]))
        wr_a = coord((hinfo["wrist"][0], hinfo["wrist"][2], -hinfo["wrist"][1]))
        plm_a = coord((hinfo["palm"][0], hinfo["palm"][2], -hinfo["palm"][1]))
        htip_a = wr_a.lerp(plm_a, 1.55)

        if standing_pose is None:
            el, wr, htip = el_a, wr_a, htip_a
        else:
            # Preserve exact Tripo segment lengths so lowering arms never stretches or pinches elbows/wrists!
            u_len = (el_a - sh).length
            f_len = (wr_a - el_a).length
            h_len = (htip_a - wr_a).length
            fitted = lm.get("protected_hands")
            if standing_pose.get("r_arm_hold") and side == "R":
                u_dir = Vector((0.16, -0.04, -0.985)).normalized()
                f_dir = Vector((-0.14, -0.98, 0.10)).normalized()
                h_dir = Vector((-0.14, -0.98, 0.10)).normalized()
            else:
                u_dir = Vector((sign * standing_pose.get("upper_out", .34), .015 if fitted else .04, -.94)).normalized()
                f_dir = Vector((sign * standing_pose.get("fore_out", .22), -.22, -.95)).normalized()
                h_dir = Vector((sign * (.05 if fitted else .14), -.24, -.96)).normalized()
            el = sh + u_dir * u_len
            wr = el + f_dir * f_len
            htip = wr + h_dir * h_len

        bones[f"shoulder_{side}"].head = coord((0.0, sh_z + 0.02, 0.0))
        bones[f"shoulder_{side}"].tail = sh
        bones[f"upper_arm_{side}"].head = sh
        bones[f"upper_arm_{side}"].tail = el
        bones[f"forearm_{side}"].head = el
        bones[f"forearm_{side}"].tail = wr
        bones[f"hand_{side}"].head = wr
        bones[f"hand_{side}"].tail = htip

        p_base = wr.lerp(htip, 0.65)
        bones[f"prop_{side}"].head = p_base
        bones[f"prop_{side}"].tail = p_base + Vector((0.0, -0.08, 0.0))

        bones[f"thigh_{side}"].head = coord((sign * tx, hip_z, 0.0))
        bones[f"thigh_{side}"].tail = coord((sign * tx, kz, 0.0))
        bones[f"shin_{side}"].head = coord((sign * tx, kz, 0.0))
        bones[f"shin_{side}"].tail = coord((sign * tx, az, 0.015))
        bones[f"foot_{side}"].head = coord((sign * tx, az, 0.015))
        bones[f"foot_{side}"].tail = coord((sign * tx, 0.05, 0.18))

    for bone in bones:
        bone.roll = 0.0

    bpy.ops.object.mode_set(mode="OBJECT")
    return rig


def seat_rig(rig: bpy.types.Object, lm: dict) -> None:
    """Seat Clara cleanly inside the oak porch rocker while preserving exact limb lengths."""
    activate(rig)
    bpy.ops.object.mode_set(mode="EDIT")
    bones = rig.data.edit_bones
    shift = Vector((0.0, 0.025, 0.500 - bones["hips"].head.z))
    for name in ("hips", "spine", "chest", "neck", "head"):
        bones[name].head += shift
        bones[name].tail += shift
    # Gentle 4-deg back recline into spindle backrest; keep neck/head vertical for runtime look-at.
    bones["spine"].tail.y += 0.012
    bones["chest"].head.y += 0.012
    bones["chest"].tail.y += 0.026
    for part in ("neck", "head"):
        bones[part].head.y += 0.026
        bones[part].tail.y += 0.026

    for side, sign in (("L", -1.0), ("R", 1.0)):
        for name in ("shoulder", "upper_arm", "forearm", "hand", "prop"):
            b = bones[f"{name}_{side}"]
            b.head += shift + Vector((0.0, 0.024, 0.0))
            b.tail += shift + Vector((0.0, 0.024, 0.0))

        thigh = bones[f"thigh_{side}"]
        shin = bones[f"shin_{side}"]
        foot = bones[f"foot_{side}"]
        thigh_len = max((thigh.tail - thigh.head).length, 0.15)
        shin_len = max((shin.tail - shin.head).length, 0.15)
        foot_len = max((foot.tail - foot.head).length, 0.08)

        thigh.head = Vector((sign * 0.100, 0.020, 0.495))
        thigh.tail = thigh.head + Vector((sign * 0.02, -1.0, -0.10)).normalized() * thigh_len
        shin.head = thigh.tail
        shin.tail = shin.head + Vector((0.0, -0.05, -1.0)).normalized() * shin_len
        foot.head = shin.tail
        foot.tail = foot.head + Vector((0.0, -0.165, -0.076)).normalized() * foot_len

        upper = bones[f"upper_arm_{side}"]
        fore = bones[f"forearm_{side}"]
        hand = bones[f"hand_{side}"]
        prop = bones[f"prop_{side}"]
        u_len = max((upper.tail - upper.head).length, 0.10)
        f_len = max((fore.tail - fore.head).length, 0.10)
        h_len = max((hand.tail - hand.head).length, 0.05)

        upper.tail = upper.head + Vector((sign * 0.18, -0.20, -0.96)).normalized() * u_len
        fore.head = upper.tail
        fore.tail = fore.head + Vector((-sign * 0.66, -0.62, -0.42)).normalized() * f_len
        hand.head = fore.tail
        hand.tail = hand.head + Vector((-sign * 0.56, -0.68, -0.47)).normalized() * h_len
        prop.head = hand.head.lerp(hand.tail, 0.60)
        prop.tail = prop.head + Vector((0.0, -0.08, 0.0))

    for bone in bones:
        bone.roll = 0.0
    bpy.ops.object.mode_set(mode="OBJECT")


def _point_to_segment_dist(p: Vector, a: Vector, b: Vector) -> float:
    ab = b - a
    t = min(1.0, max(0.0, (p - a).dot(ab) / max(ab.length_squared, 1e-6)))
    return (p - (a + ab * t)).length


def assign_apose_weights(obj: bpy.types.Object, rig: bpy.types.Object, lm: dict) -> None:
    """Assign clean 4-bone normalized weights in A-pose (captures 100% of hands/fingers cleanly!)."""
    bones = rig.data.bones
    groups = {b.name: (obj.vertex_groups.get(b.name) or obj.vertex_groups.new(name=b.name)) for b in bones}

    h = lm["height"]
    neck_z = lm["face_z_min"] - 0.015
    hip_z = lm["hip_z"]
    kz = lm["knee_z"]
    az = lm["ankle_z"]
    sx = lm["shoulder_x"]

    comb_locked = set()
    if "head" in obj.vertex_groups:
        h_idx = obj.vertex_groups["head"].index
        for v in obj.data.vertices:
            if any(g.group == h_idx and g.weight > 0.99 for g in v.groups):
                comb_locked.add(v.index)

    # Precompute piecewise 3-segment A-pose arm chains (prevents flared cassock/holster vertices entering arm weights!)
    arm_chains = {}
    for s_key in ("L", "R"):
        sh_p = bones[f"upper_arm_{s_key}"].head_local.copy()
        el_p = bones[f"forearm_{s_key}"].head_local.copy()
        wr_p = bones[f"hand_{s_key}"].head_local.copy()
        tp_p = bones[f"hand_{s_key}"].tail_local.copy()
        arm_chains[s_key] = ((sh_p, el_p), (el_p, wr_p), (wr_p, tp_p))

    max_arm_rad = 0.092 if lm.get("narrow_arms") else 0.148
    hand_floor = lm.get("hand_bottom_z", h * 0.33)
    fitted = lm.get("protected_hands")

    for v in obj.data.vertices:
        if v.index in comb_locked:
            continue
        p = v.co
        x, z = p.x, p.z
        side = "L" if x < 0.0 else "R"
        lateral = abs(x)

        d_arm = min(_point_to_segment_dist(p, a, b) for a, b in arm_chains[side])
        in_arm_wing = (d_arm <= max_arm_rad) and (lateral >= sx - 0.015) and (z >= hand_floor)
        arm_blend = 0.0
        if fitted:
            inner = float(arm_sep_x(z, lm))
            arm_blend = smooth(inner - 0.008, inner + 0.008, lateral)
            in_arm_wing = (arm_blend > 0.001) and (d_arm <= max_arm_rad) and (hand_floor <= z < neck_z)

        if fitted and z >= lm["brim_z"] - .020:
            weights = {"head": 1.0}
        elif z >= neck_z - 0.025 and lateral < sx + 0.02:
            head_w = smooth(neck_z - 0.025, neck_z + 0.035, z)
            weights = {"chest": 0.25 * (1.0 - head_w), "neck": 0.75 * (1.0 - head_w), "head": head_w}
        elif z < hip_z and not in_arm_wing:
            shin_w = 1.0 - smooth(kz - 0.06, kz + 0.08, z)
            foot_w = 1.0 - smooth(az - 0.03, az + 0.06, z)
            hip_w = smooth(hip_z - 0.12, hip_z, z)
            if abs(x) < 0.045:
                r_fac = smooth(-0.045, 0.045, x)
                l_fac = 1.0 - r_fac
                weights = {
                    "hips": hip_w,
                    "thigh_L": l_fac * (1.0 - hip_w) * (1.0 - shin_w),
                    "thigh_R": r_fac * (1.0 - hip_w) * (1.0 - shin_w),
                    "shin_L": l_fac * shin_w * (1.0 - foot_w),
                    "shin_R": r_fac * shin_w * (1.0 - foot_w),
                    "foot_L": l_fac * foot_w,
                    "foot_R": r_fac * foot_w,
                }
            else:
                weights = {
                    "hips": hip_w,
                    f"thigh_{side}": (1.0 - hip_w) * (1.0 - shin_w),
                    f"shin_{side}": shin_w * (1.0 - foot_w),
                    f"foot_{side}": foot_w,
                }
        else:
            chest_w = smooth(hip_z + 0.12, neck_z - 0.10, z)
            hip_w = 1.0 - smooth(hip_z - 0.02, hip_z + 0.18, z)
            weights = {"hips": hip_w, "spine": (1.0 - hip_w) * (1.0 - chest_w), "chest": chest_w}

            if in_arm_wing:
                arm_w = arm_blend if fitted else smooth(sx - 0.015, sx + 0.065, lateral)
                sh_b = bones[f"shoulder_{side}"]
                up_b = bones[f"upper_arm_{side}"]
                fo_b = bones[f"forearm_{side}"]
                hd_b = bones[f"hand_{side}"]
                elbow_axis = (fo_b.tail_local - up_b.head_local).normalized()
                elbow_w = smooth(-0.045, 0.045, (p - fo_b.head_local).dot(elbow_axis))
                wrist_axis = (hd_b.tail_local - hd_b.head_local).normalized()
                wrist_w = smooth(-0.032, 0.028, (p - hd_b.head_local).dot(wrist_axis))
                sh_blend = (1. - arm_w) * (1. - elbow_w) if fitted else 1.0 - smooth(sx - 0.015, sx + 0.065, lateral)
                weights = {k: w * (1.0 - arm_w) for k, w in weights.items()}
                weights.update(
                    {
                        sh_b.name: arm_w * sh_blend,
                        up_b.name: arm_w * (1.0 - sh_blend) * (1.0 - elbow_w),
                        fo_b.name: arm_w * elbow_w * (1.0 - wrist_w),
                        hd_b.name: arm_w * elbow_w * wrist_w,
                    }
                )

        top4 = [(k, w) for k, w in sorted(weights.items(), key=lambda kv: -kv[1])[:4] if w > 1e-4]
        tot = sum(w for _, w in top4) or 1.0
        for k, w in top4:
            groups[k].add([v.index], w / tot, "REPLACE")


def bake_standing_rest_pose(body: bpy.types.Object, temp_apose: bpy.types.Object, stand_rig: bpy.types.Object, cfg: dict) -> None:
    """Lower A-pose arms naturally into standing rest pose via clean FK bone chain rotations."""
    skin(body, temp_apose)
    mod = body.modifiers[-1]
    original = [v.co.copy() for v in body.data.vertices] if cfg.get("seated_rest") else []
    hip_z = temp_apose.data.bones["thigh_L"].head_local.z

    names = []
    if cfg.get("seated_rest"):
        names.extend(("hips", "spine", "chest", "neck", "head"))
        names.extend(f"{part}_{side}" for side in ("L", "R") for part in ("thigh", "shin", "foot"))
    names.extend(f"{part}_{side}" for side in ("L", "R")
                 for part in ("shoulder", "upper_arm", "forearm", "hand"))
    for name in names:
            part = name.rsplit("_", 1)[0] if name.endswith(("_L", "_R")) else name
            side = name[-1] if name.endswith(("_L", "_R")) else "R"
            pb = temp_apose.pose.bones[name]
            src = temp_apose.data.bones[name]
            dst = stand_rig.data.bones[name]
            src_axis = (src.tail_local - src.head_local).normalized()
            dst_axis = (dst.tail_local - dst.head_local).normalized()
            # Keep palm facing smoothly inward along rest-axis rotation without gimbal flip
            swing = src_axis.rotation_difference(dst_axis)
            roll = cfg["stance"].get(f"{part}_roll", 0.)
            if side == "R" and part in ("forearm", "hand"):
                roll = cfg["stance"].get(f"r_{part}_roll", roll)
            if roll:
                swing = Quaternion(dst_axis, roll if side == "R" else -roll) @ swing
            # Rotate parented chain smoothly by computing global target basis from src local
            target_rot = swing.to_matrix() @ src.matrix_local.to_3x3()
            pose_m = target_rot.to_4x4()
            pose_m.translation = dst.head_local
            pb.matrix = pose_m
            bpy.context.view_layer.update()

    activate(body)
    bpy.ops.object.modifier_apply(modifier=mod.name)
    body.parent = None
    if original:
        # Preserve Clara's real sculpted boots/skirt! Only smooth seated lap drape & prevent chair-seat wood poking through skirt.
        for vertex, source in zip(body.data.vertices, original):
            arm_weight = sum(
                g.weight
                for g in vertex.groups
                if body.vertex_groups[g.group].name.startswith(("shoulder_", "upper_arm_", "forearm_", "hand_"))
            )
            if arm_weight > 0.20 or source.z < 0.20 or source.z > hip_z + 0.04:
                continue
            # Ensure seated rear/mid skirt sits cleanly above chair slats (z >= 0.444) over seat deck
            p = vertex.co
            if -0.27 <= p.x <= 0.27 and -0.22 <= p.y <= 0.22 and source.z >= 0.42:
                seat_floor = 0.446 if p.y < 0.0 else 0.444
                if p.z < seat_floor:
                    p.z = seat_floor
            # Gently lift deep inner-thigh apron valley so apron front lies cleanly across lap without hard V-creases
            if abs(p.x) < 0.11 and -0.34 < p.y < -0.02 and source.z >= 0.42:
                cx_t = 1.0 - smooth(0.02, 0.11, abs(p.x))
                if p.z < 0.470:
                    p.z = p.z + (0.470 - p.z) * (0.65 * cx_t)
        body.data.update()
    hand_scale = cfg.get("hand_scale", 1.0)
    if hand_scale != 1.0:
        for side in ("L", "R"):
            group = body.vertex_groups[f"hand_{side}"].index
            wrist = stand_rig.data.bones[f"hand_{side}"].head_local
            for vertex in body.data.vertices:
                weight = next((g.weight for g in vertex.groups if g.group == group), 0.0)
                vertex.co = wrist + (vertex.co - wrist) * (1.0 - (1.0 - hand_scale) * weight)
        body.data.update()
    tuck = cfg["stance"].get("finger_tuck", 1.0)
    r_arm_hold = bool(cfg["stance"].get("r_arm_hold", False))
    if tuck < 1.0:
        for side, sign in (("L", -1), ("R", 1)):
            group = body.vertex_groups[f"hand_{side}"].index
            hand = stand_rig.data.bones[f"hand_{side}"]
            wrist = hand.head_local
            axis = (hand.tail_local - wrist).normalized()
            width_axis = axis.cross(Vector((-sign, 0.0, 0.0))).normalized()
            for v in body.data.vertices:
                weight = next((g.weight for g in v.groups if g.group == group), 0.0)
                if weight <= 0.0:
                    continue
                delta = v.co - wrist
                d_along = delta.dot(axis)
                if d_along <= 0.032:
                    continue
                off_w = delta.dot(width_axis)
                scale_w = 1.0 - (1.0 - tuck) * smooth(0.030, 0.085, d_along) * weight
                v.co -= width_axis * (off_w * (1.0 - scale_w))
        body.data.update()
    curl = cfg["stance"].get("finger_curl", 0.0)
    if curl or r_arm_hold:
        for side, sign in (("L", -1), ("R", 1)):
            group = body.vertex_groups[f"hand_{side}"].index
            hand = stand_rig.data.bones[f"hand_{side}"]
            wrist = hand.head_local
            axis = (hand.tail_local - wrist).normalized()
            if side == "R" and cfg["stance"].get("r_cyl_grip"):
                hand_pts = [
                    v.co.copy()
                    for v in body.data.vertices
                    if any(g.group == group and g.weight > 0.55 for g in v.groups)
                ]
                if hand_pts:
                    x_palm_inner = float(np.percentile([p.x for p in hand_pts], 20))
                    y_knuckle = wrist.y - 0.038
                    finger_pts = [p for p in hand_pts if p.z <= wrist.z + 0.014]
                    z_palm_mid = (
                        sum(p.z for p in finger_pts) / len(finger_pts) if finger_pts else wrist.z - 0.02
                    )
                    r_inner = 0.026
                    bx = x_palm_inner - 0.021
                    by = y_knuckle - 0.022
                    bz = z_palm_mid + 0.042
                    cfg["_bottle_center"] = (bx, by, bz)
                    for v in body.data.vertices:
                        weight = next((g.weight for g in v.groups if g.group == group), 0.0)
                        if weight <= 0.0:
                            continue
                        thumb_t = smooth(0.014, 0.030, v.co.z - wrist.z)
                        finger_w = (1.0 - thumb_t) * weight
                        s = y_knuckle - v.co.y
                        if s > 0.0 and finger_w > 0.0:
                            t_thick = max(0.0, v.co.x - x_palm_inner)
                            r_v = r_inner + t_thick
                            theta = min(2.05, s / 0.031)
                            tx = bx + r_v * math.cos(theta)
                            ty = by - r_v * math.sin(theta)
                            b = finger_w * smooth(0.0, 0.014, s)
                            v.co.x += (tx - v.co.x) * b
                            v.co.y += (ty - v.co.y) * b
                        thumb_w = thumb_t * weight
                        s_th = (wrist.y - 0.010) - v.co.y
                        if s_th > 0.0 and thumb_w > 0.0:
                            r_th = 0.025 + max(0.0, (v.co.z - (wrist.z + 0.014)) * 0.14)
                            phi = min(1.22, 0.35 + s_th / 0.036)
                            tx = bx - r_th * math.sin(phi)
                            ty = by + r_th * math.cos(phi)
                            tz = min(v.co.z, bz + 0.014)
                            b = thumb_w * smooth(0.0, 0.014, s_th)
                            v.co.x += (tx - v.co.x) * b
                            v.co.y += (ty - v.co.y) * b
                            v.co.z += (tz - v.co.z) * b
            elif side == "R" and r_arm_hold:
                hinge = wrist + axis * 0.042
                bend_axis = Vector((0.0, 0.0, -1.0))
                grip_curl = cfg["stance"].get("r_grip_curl", 0.56)
                for v in body.data.vertices:
                    weight = next((g.weight for g in v.groups if g.group == group), 0.0)
                    delta = v.co - hinge
                    along = max(0.0, delta.dot(axis))
                    if along <= 0.0 or weight <= 0.0:
                        continue
                    thumb_t = smooth(0.016, 0.036, v.co.z - wrist.z)
                    target_curl = grip_curl * (1.0 - thumb_t) + 0.22 * thumb_t
                    angle = target_curl * smooth(0.0, 0.048, along) * weight
                    if angle > 0.0:
                        v.co = hinge + Quaternion(bend_axis, angle) @ delta
            elif curl:
                hinge = wrist + axis * 0.036
                bend_axis = axis.cross(Vector((-sign, -0.09, 0.0))).normalized()
                for v in body.data.vertices:
                    weight = next((g.weight for g in v.groups if g.group == group), 0.0)
                    delta = v.co - hinge
                    angle = curl * smooth(0.0, 0.055, delta.dot(axis)) * weight
                    if angle > 0:
                        v.co = hinge + Quaternion(bend_axis, angle) @ delta
        body.data.update()

    if cfg.get("protected_hands"):
        # Seat both real sculpted boot soles cleanly at floor Z = 0.002 with smooth ankle blend
        for sign in (-1, 1):
            foot = [v for v in body.data.vertices if sign * v.co.x > 0 and v.co.z < 0.14]
            if not foot:
                continue
            sole = min(v.co.z for v in foot)
            shift_z = sole - 0.002
            for v in foot:
                v.co.z -= shift_z * (1.0 - smooth(sole, 0.14, v.co.z))
        body.data.update()


def apply_psx_creases(body: bpy.types.Object, lm: dict) -> None:
    """Faceted PSX edge-split matching Silas v3 (crisply reveals faceted cheeks, clothes, hands)."""
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bm.verts.index_update()
    fz0 = lm["face_z_min"] - 0.02
    for e in bm.edges:
        mid = 0.5 * (e.verts[0].co + e.verts[1].co)
        max_deg = 48.0 if mid.z >= fz0 else 36.0
        e.smooth = e.is_manifold and e.calc_face_angle() <= math.radians(max_deg)
    bm.to_mesh(body.data)
    bm.free()
    body.data.update()

    mod = body.modifiers.new("PSX faceted creases", "EDGE_SPLIT")
    mod.use_edge_angle = False
    mod.use_edge_sharp = True
    activate(body)
    bpy.ops.object.modifier_apply(modifier=mod.name)


def bake_npc_vertex_ao(body: bpy.types.Object, lm: dict) -> None:
    bpy.context.view_layer.update()
    bake_vertex_ao(body)
    mesh = body.data
    colors = mesh.color_attributes.active_color
    fz0 = lm["face_z_min"] - 0.02
    pupils = lm.get("pupils") or []
    for face in mesh.polygons:
        for index in face.loop_indices:
            v = mesh.vertices[mesh.loops[index].vertex_index]
            closeup = v.co.z >= fz0 or abs(v.co.x) >= lm["shoulder_x"] + 0.04
            floor = 0.80 if closeup else 0.68
            if lm.get("has_brim") and pupils and any(
                abs(v.co.x - px) < 0.032 and abs(v.co.z - pz) < 0.024 and v.co.y < -0.09
                for px, _py, pz in pupils
            ):
                floor = 0.82
            shade = max(floor, colors.data[index].color_srgb[0])
            colors.data[index].color_srgb = (shade, shade, shade, 1.0)


def animate_npc_clips(rig: bpy.types.Object, cfg: dict, lm: dict) -> dict:
    """Author 3 distinct 30 fps LINEAR clips per NPC (idle_prop, talk_nod, react_tell); neck/head strictly free."""
    scene = bpy.context.scene
    fps = 30
    scene.render.fps = fps
    scene.render.fps_base = 1.0
    rig.animation_data_create()

    idle_frames = {
        "old_amos": 180,
        "barnaby_flint": 150,
        "sheriff_boone": 180,
        "ruby_delacroix": 150,
        "clara_hargrove": 132,
    }
    stem = cfg["out_stem"]
    idle = idle_frames.get(stem, 120)
    clips = {"idle_prop": (idle, True), "talk_nod": (42, False), "react_tell": (36, False)}
    keyed = [
        "hips", "spine", "chest",
        "shoulder_L", "shoulder_R",
        "upper_arm_L", "forearm_L", "hand_L",
        "upper_arm_R", "forearm_R", "hand_R",
        "prop_L", "prop_R",
    ]
    base_pitch = cfg["stance"]["spine_pitch"]

    sh_l = rig.data.bones["upper_arm_L"].head_local.copy()
    sh_r = rig.data.bones["upper_arm_R"].head_local.copy()
    w0_l = rig.data.bones["forearm_L"].tail_local.copy()
    w0_r = rig.data.bones["forearm_R"].tail_local.copy()
    pole_l = Vector((sh_l.x - 0.16, sh_l.y + 0.34, sh_l.z - 0.24))
    pole_r = Vector((sh_r.x + 0.16, sh_r.y + 0.34, sh_r.z - 0.24))
    chest_z = rig.data.bones["chest"].head_local.lerp(rig.data.bones["chest"].tail_local, 0.55).z
    mouth_z = lm["face_z_min"] - 0.005

    def _window(ph: float, t0: float, t1: float, edge: float = 0.20) -> float:
        if t1 <= t0:
            return 0.0
        u = _clamp_01((ph - t0) / (t1 - t0))
        return _ease(u / edge) * (1.0 - _ease((u - (1.0 - edge)) / edge))

    prev_prop_euler: dict[str, Euler] = {}

    def _orient_prop_upright(bone_name: str, target_euler: tuple[float, float, float]) -> None:
        pb = rig.pose.bones[bone_name]
        pb.rotation_euler = (0.0, 0.0, 0.0)
        bpy.context.view_layer.update()
        inherited = pb.matrix.to_3x3()
        rest_rot = pb.bone.matrix_local.to_3x3()
        desired = Euler(target_euler, "XYZ").to_matrix()
        local_rot = inherited.inverted() @ desired @ rest_rot
        prev = prev_prop_euler.get(bone_name)
        pb.rotation_euler = local_rot.to_euler("XYZ", prev) if prev is not None else local_rot.to_euler("XYZ")
        prev_prop_euler[bone_name] = pb.rotation_euler.copy()

    for name, (frames, _loop) in clips.items():
        prev_prop_euler.clear()
        action = bpy.data.actions.new(name)
        rig.animation_data.action = action
        for frame in range(frames + 1):
            phase = frame / frames
            for b in rig.pose.bones:
                b.rotation_mode = "XYZ"
                b.rotation_euler = (0.0, 0.0, 0.0)
                b.location = (0.0, 0.0, 0.0)

            breathe = math.sin(phase * math.tau) if frame < frames else 0.0
            sway = math.sin(phase * math.tau + 0.7) if frame < frames else math.sin(0.7)
            half_sway = math.sin(phase * math.tau * 0.5) if frame < frames else 0.0

            if stem == "clara_hargrove":
                if name == "idle_prop":
                    # Synced cleanly to 4.4s rocker period; torso/shoulders breathe calmly over stationary lap hands.
                    rig.pose.bones["spine"].rotation_euler.x = base_pitch + 0.018 * breathe
                    rig.pose.bones["spine"].rotation_euler.z = -0.010 * sway
                    rig.pose.bones["chest"].rotation_euler.x = 0.020 * breathe
                    rig.pose.bones["shoulder_L"].rotation_euler.z = 0.012 * breathe
                    rig.pose.bones["shoulder_R"].rotation_euler.z = -0.012 * breathe
                    rig.pose.bones["upper_arm_L"].rotation_euler.x = -0.022 * breathe
                    rig.pose.bones["upper_arm_R"].rotation_euler.x = -0.022 * breathe
                    rig.pose.bones["forearm_L"].rotation_euler.x = -0.025 * breathe
                    rig.pose.bones["forearm_R"].rotation_euler.x = -0.025 * breathe
                elif name == "talk_nod":
                    beat = _window(phase, 0.04, 0.96, 0.26)
                    rig.pose.bones["spine"].rotation_euler.x = base_pitch + 0.040 * beat
                    rig.pose.bones["chest"].rotation_euler.x = 0.058 * beat
                    rig.pose.bones["chest"].rotation_euler.z = 0.028 * beat
                    rig.pose.bones["upper_arm_R"].rotation_euler = (-0.16 * beat, 0.0, -0.10 * beat)
                    rig.pose.bones["forearm_R"].rotation_euler.x = -0.34 * beat
                    rig.pose.bones["hand_R"].rotation_euler = (-0.12 * beat, -0.16 * beat, 0.0)
                else:
                    beat = _window(phase, 0.06, 0.94, 0.25)
                    rig.pose.bones["spine"].rotation_euler.x = base_pitch - 0.030 * beat
                    rig.pose.bones["chest"].rotation_euler.x = -0.024 * beat
                    rig.pose.bones["chest"].rotation_euler.z = -0.025 * beat
                    rig.pose.bones["upper_arm_R"].rotation_euler = (-0.14 * beat, 0.0, 0.05 * beat)
                    rig.pose.bones["forearm_R"].rotation_euler.x = -0.44 * beat
                    rig.pose.bones["hand_R"].rotation_euler.y = -0.18 * beat

            elif stem == "old_amos":
                if name == "idle_prop":
                    # 0.00..0.16 guard -> 0.16..0.46 raise onion to bite/gnaw -> 0.46..0.78 collar wipe x2 ("от чертей") -> 0.78..1.00 settle
                    bite = _window(phase, 0.16, 0.46, 0.24)
                    chew = 0.015 * math.sin(math.tau * _clamp_01((phase - 0.22) / 0.18) * 2.0) * bite
                    rub = _window(phase, 0.46, 0.78, 0.22)
                    rub_sweep = math.sin(math.tau * _clamp_01((phase - 0.50) / 0.24) * 1.5) * rub
                    guard_w = w0_r + Vector((-0.07, -0.16, +0.20 + 0.02 * breathe))
                    bite_w = Vector((+0.07, -0.22, mouth_z - 0.02 + chew))
                    rub_w = Vector((-0.03 + 0.09 * rub_sweep, -0.22, chest_z + 0.01 - 0.03 * abs(rub_sweep)))
                    target_r = guard_w.lerp(bite_w, bite).lerp(rub_w, rub)

                    rig.pose.bones["hips"].rotation_euler.z = 0.018 * sway
                    rig.pose.bones["spine"].rotation_euler = (base_pitch + 0.05 * breathe + 0.06 * bite, 0.0, -0.02 * sway - 0.05 * rub_sweep)
                    rig.pose.bones["chest"].rotation_euler = (0.04 * breathe + 0.05 * bite, 0.0, -0.04 * rub)
                    rig.pose.bones["shoulder_R"].rotation_euler.z = 0.03 * bite + 0.02 * rub
                    bpy.context.view_layer.update()
                    _reach_with_arm(rig, "R", target_r, pole_r, forearm_roll=0.45 * bite + 0.30 * rub)
                    _reach_with_arm(rig, "L", w0_l + Vector((0.02, -0.06, +0.06 + 0.015 * breathe)), pole_l)
                    bpy.context.view_layer.update()
                    rig.pose.bones["hand_R"].rotation_euler = (0.28 * bite + 0.18 * rub_sweep, 0.24 * bite, -0.12 * rub)
                elif name == "talk_nod":
                    beat = _window(phase, 0.05, 0.95, 0.24)
                    rig.pose.bones["spine"].rotation_euler.x = base_pitch + 0.055 * beat
                    rig.pose.bones["chest"].rotation_euler = (0.075 * beat, 0.0, 0.03 * beat)
                    bpy.context.view_layer.update()
                    _reach_with_arm(rig, "R", w0_r + Vector((-0.08 * beat, -0.20 * beat, 0.24 * beat)), pole_r, forearm_roll=-0.18 * beat)
                    _reach_with_arm(rig, "L", w0_l + Vector((0.02, -0.05, 0.06)), pole_l)
                else:
                    beat = _window(phase, 0.06, 0.94, 0.22)
                    shake = math.sin(phase * math.tau * 3.0) * beat
                    rig.pose.bones["spine"].rotation_euler.x = base_pitch + 0.07 * beat
                    rig.pose.bones["chest"].rotation_euler.x = 0.06 * beat
                    bpy.context.view_layer.update()
                    _reach_with_arm(
                        rig,
                        "R",
                        w0_r + Vector((-0.09, -0.21, 0.28 * beat + 0.035 * shake)),
                        pole_r,
                        forearm_roll=0.22 * shake,
                    )
                    _reach_with_arm(rig, "L", w0_l + Vector((0.02, -0.09 * beat, 0.12 * beat)), pole_l)

            elif stem == "barnaby_flint":
                if name == "idle_prop":
                    # Showman contrapposto: arm already rests in bottle grip; hoist upright tonic cleanly and keep left hand relaxed.
                    show = _window(phase, 0.16, 0.82, 0.24)
                    twirl = math.sin(math.tau * _clamp_01((phase - 0.24) / 0.50)) * show
                    w_guard = w0_r + Vector((-0.01, -0.02, 0.02 + 0.012 * breathe))
                    w_show = w0_r + Vector((-0.035 + 0.012 * twirl, -0.05, 0.13))
                    rig.pose.bones["hips"].rotation_euler = (0.0, 0.018 * show - 0.012 * sway, -0.024 * sway + 0.03 * show)
                    rig.pose.bones["spine"].rotation_euler = (base_pitch - 0.02 * show + 0.012 * breathe, 0.0, 0.022 * sway)
                    rig.pose.bones["chest"].rotation_euler = (-0.025 * show + 0.014 * breathe, 0.0, -0.035 * show)
                    rig.pose.bones["shoulder_R"].rotation_euler.y = -0.05 * show
                    bpy.context.view_layer.update()
                    _reach_with_arm(rig, "R", w_guard.lerp(w_show, show), pole_r, forearm_roll=0.10 * twirl)
                    _reach_with_arm(rig, "L", w0_l + Vector((0.0, -0.01, 0.01 + 0.01 * show)), pole_l, forearm_roll=0.0)
                    bpy.context.view_layer.update()
                    rig.pose.bones["hand_R"].rotation_euler = (0.04 * show, 0.0, 0.0)
                    _orient_prop_upright("prop_R", (0.02 * show, -0.04 * show, 0.14 * show + 0.14 * twirl))
                elif name == "talk_nod":
                    beat = _window(phase, 0.05, 0.95, 0.24)
                    rig.pose.bones["spine"].rotation_euler.x = base_pitch + 0.045 * beat
                    rig.pose.bones["chest"].rotation_euler = (0.05 * beat, 0.0, 0.035 * beat)
                    bpy.context.view_layer.update()
                    _reach_with_arm(rig, "R", w0_r + Vector((-0.02, -0.04 * beat, 0.08 * beat)), pole_r, forearm_roll=0.06 * beat)
                    _reach_with_arm(rig, "L", w0_l + Vector((0.03 * beat, -0.09 * beat, 0.10 * beat)), pole_l, forearm_roll=-0.12 * beat)
                    bpy.context.view_layer.update()
                    _orient_prop_upright("prop_R", (0.03 * beat, -0.04 * beat, 0.12 * beat))
                else:
                    beat = _window(phase, 0.06, 0.94, 0.22)
                    twirl = math.sin(phase * math.tau * 2.0) * beat
                    rig.pose.bones["hips"].rotation_euler.z = 0.025 * beat
                    rig.pose.bones["spine"].rotation_euler.x = base_pitch - 0.03 * beat
                    rig.pose.bones["chest"].rotation_euler.z = -0.045 * beat
                    bpy.context.view_layer.update()
                    _reach_with_arm(rig, "R", w0_r + Vector((-0.03, -0.05 * beat, 0.15 * beat)), pole_r, forearm_roll=0.14 * twirl)
                    _reach_with_arm(rig, "L", w0_l + Vector((0.02 * beat, -0.07 * beat, 0.10 * beat)), pole_l)
                    bpy.context.view_layer.update()
                    _orient_prop_upright("prop_R", (0.04 * beat, -0.04 * beat, 0.12 * beat + 0.16 * twirl))

            elif stem == "sheriff_boone":
                # -X (*_L) right gun hand hovers cleanly outside holstered Peacemaker walnut butt at (-0.282, -0.130, 0.848).
                hover_base = Vector((-0.348, -0.155, 0.915))
                if name == "idle_prop":
                    alert = _window(phase, 0.22, 0.72, 0.28)
                    rig.pose.bones["hips"].rotation_euler = (0.0, -0.015 * sway, 0.015 * sway)
                    rig.pose.bones["spine"].rotation_euler = (base_pitch + 0.012 * breathe, 0.0, -0.014 * sway)
                    rig.pose.bones["chest"].rotation_euler = (0.016 * breathe, 0.0, 0.010 * alert)
                    bpy.context.view_layer.update()
                    _reach_with_arm(rig, "L", hover_base + Vector((0.010 * alert, -0.015 * breathe, -0.020 * alert + 0.012 * breathe)), pole_l, forearm_roll=0.06 * alert)
                    _reach_with_arm(rig, "R", w0_r + Vector((-0.02, -0.04 - 0.015 * breathe, 0.04 + 0.015 * breathe)), pole_r)
                elif name == "talk_nod":
                    beat = _window(phase, 0.05, 0.95, 0.24)
                    rig.pose.bones["spine"].rotation_euler.x = base_pitch + 0.040 * beat
                    rig.pose.bones["chest"].rotation_euler = (0.045 * beat, 0.0, -0.025 * beat)
                    bpy.context.view_layer.update()
                    _reach_with_arm(rig, "L", hover_base, pole_l)
                    _reach_with_arm(rig, "R", Vector((sh_r.x + 0.04, -0.22 * beat - 0.04, chest_z - 0.08 + 0.06 * beat)), pole_r, forearm_roll=-0.16 * beat)
                else:
                    beat = _window(phase, 0.08, 0.92, 0.22)
                    rig.pose.bones["spine"].rotation_euler.x = base_pitch + 0.03 * beat
                    rig.pose.bones["chest"].rotation_euler = (0.03 * beat, 0.0, -0.038 * beat)
                    bpy.context.view_layer.update()
                    _reach_with_arm(rig, "L", hover_base + Vector((0.028 * beat, +0.015 * beat, -0.038 * beat)), pole_l, forearm_roll=0.14 * beat)
                    _reach_with_arm(rig, "R", w0_r + Vector((-0.02, -0.06 * beat, 0.06 * beat)), pole_r)

            elif stem == "ruby_delacroix":
                # -X (*_L) open-room hand holds 3-card Faro fan; raises & tilts fan thoughtfully to study pips.
                card_idle = w0_l + Vector((0.04, -0.14, 0.17))
                card_study = Vector((sh_l.x + 0.02, -0.24, chest_z - 0.04))
                if name == "idle_prop":
                    study = _window(phase, 0.16, 0.78, 0.25)
                    tilt = math.sin(math.tau * _clamp_01((phase - 0.22) / 0.48)) * study
                    rig.pose.bones["hips"].rotation_euler = (0.0, 0.018 * sway, 0.022 * sway - 0.016 * study)
                    rig.pose.bones["spine"].rotation_euler = (base_pitch + 0.014 * breathe, 0.0, -0.020 * sway)
                    rig.pose.bones["chest"].rotation_euler = (0.016 * breathe - 0.02 * study, 0.0, 0.025 * study)
                    bpy.context.view_layer.update()
                    _reach_with_arm(rig, "L", card_idle.lerp(card_study, study), pole_l, forearm_roll=0.24 * study + 0.18 * tilt)
                    _reach_with_arm(rig, "R", w0_r + Vector((-0.02, -0.05, 0.05 + 0.015 * breathe)), pole_r)
                    bpy.context.view_layer.update()
                    rig.pose.bones["hand_L"].rotation_euler = (0.14 * study, 0.20 * tilt, 0.0)
                elif name == "talk_nod":
                    beat = _window(phase, 0.05, 0.95, 0.25)
                    rig.pose.bones["spine"].rotation_euler.x = base_pitch + 0.042 * beat
                    rig.pose.bones["chest"].rotation_euler = (0.048 * beat, 0.0, -0.028 * beat)
                    bpy.context.view_layer.update()
                    _reach_with_arm(rig, "L", card_idle + Vector((-0.02 * beat, -0.04 * beat, 0.05 * beat)), pole_l, forearm_roll=0.14 * beat)
                    _reach_with_arm(rig, "R", Vector((sh_r.x + 0.04, -0.20 * beat - 0.05, chest_z - 0.10 + 0.06 * beat)), pole_r, forearm_roll=-0.18 * beat)
                else:
                    beat = _window(phase, 0.06, 0.94, 0.22)
                    rig.pose.bones["hips"].rotation_euler.z = 0.025 * beat
                    rig.pose.bones["spine"].rotation_euler.x = base_pitch - 0.032 * beat
                    rig.pose.bones["chest"].rotation_euler = (-0.02 * beat, 0.0, -0.045 * beat)
                    bpy.context.view_layer.update()
                    _reach_with_arm(rig, "L", Vector((sh_l.x + 0.03, -0.25, chest_z + 0.04 * beat)), pole_l, forearm_roll=0.30 * beat)
                    _reach_with_arm(rig, "R", w0_r + Vector((-0.03, -0.09 * beat, 0.10 * beat)), pole_r)

            else:
                # Distinct contrapposto Wave 2 performances (jed, hank, father_matteo, sterling).
                tell = cfg["tell_style"]
                if name == "idle_prop":
                    amp = 0.016 if tell in ("jed_nervous", "hank_steady") else 0.011
                    rig.pose.bones["hips"].rotation_euler.z = (0.018 if tell == "jed_nervous" else 0.012) * sway
                    rig.pose.bones["spine"].rotation_euler = (base_pitch + amp * breathe, 0.0, -0.012 * sway)
                    rig.pose.bones["chest"].rotation_euler.x = amp * 1.15 * breathe
                    rig.pose.bones["shoulder_L"].rotation_euler.z = 0.012 * breathe
                    rig.pose.bones["shoulder_R"].rotation_euler.z = -0.012 * breathe
                    bpy.context.view_layer.update()
                    if tell == "matteo_solemn":
                        # Hands held quietly in front near crimson sash
                        _reach_with_arm(rig, "L", Vector((-0.14, -0.19, w0_l.z + 0.12 + 0.012 * breathe)), pole_l, forearm_roll=0.10)
                        _reach_with_arm(rig, "R", Vector((+0.14, -0.19, w0_r.z + 0.12 + 0.012 * breathe)), pole_r, forearm_roll=-0.10)
                    elif tell == "sterling_austere":
                        # Right hand (*_L) lightly near waistcoat pocket/lapel, left seam straight
                        _reach_with_arm(rig, "L", Vector((-0.17, -0.17, w0_l.z + 0.18 + 0.01 * breathe)), pole_l, forearm_roll=0.14)
                        _reach_with_arm(rig, "R", w0_r + Vector((-0.02, -0.03, 0.02 + 0.01 * breathe)), pole_r)
                    elif tell == "hank_steady":
                        # Broad heavy blacksmith breath
                        _reach_with_arm(rig, "L", w0_l + Vector((0.02, -0.06, 0.06 + 0.02 * breathe)), pole_l)
                        _reach_with_arm(rig, "R", w0_r + Vector((-0.02, -0.06, 0.06 + 0.02 * breathe)), pole_r)
                    else:
                        # Nervous telegrapher Jed fidgets cuff slightly
                        fidget = 0.025 * _window(phase, 0.25, 0.75, 0.25)
                        _reach_with_arm(rig, "L", w0_l + Vector((0.04, -0.10, 0.09 + fidget)), pole_l)
                        _reach_with_arm(rig, "R", w0_r + Vector((-0.04, -0.12, 0.11 + 0.015 * breathe)), pole_r)
                elif name == "talk_nod":
                    beat = _window(phase, 0.05, 0.95, 0.25)
                    rig.pose.bones["spine"].rotation_euler.x = base_pitch + 0.045 * beat
                    rig.pose.bones["chest"].rotation_euler = (0.055 * beat, 0.0, 0.028 * beat)
                    bpy.context.view_layer.update()
                    _reach_with_arm(rig, "R", Vector((sh_r.x + 0.05, -0.22 * beat - 0.04, chest_z - 0.12 + 0.08 * beat)), pole_r, forearm_roll=-0.18 * beat)
                    _reach_with_arm(rig, "L", w0_l + Vector((0.03, -0.07, 0.08 * beat)), pole_l)
                else:
                    beat = _window(phase, 0.08, 0.92, 0.24)
                    rig.pose.bones["spine"].rotation_euler.x = base_pitch + (0.05 if tell == "matteo_solemn" else -0.03) * beat
                    rig.pose.bones["chest"].rotation_euler = (0.04 * beat, 0.0, -0.035 * beat)
                    bpy.context.view_layer.update()
                    _reach_with_arm(rig, "L", Vector((-0.15, -0.22, chest_z - 0.04 * beat)), pole_l, forearm_roll=0.16 * beat)
                    _reach_with_arm(rig, "R", Vector((sh_r.x + 0.02, -0.18 * beat - 0.04, chest_z - 0.10 + 0.06 * beat)), pole_r)

            for bone in keyed:
                rig.pose.bones[bone].keyframe_insert(data_path="rotation_euler", frame=frame, group=bone)
                rig.pose.bones[bone].keyframe_insert(data_path="location", frame=frame, group=bone)

        for layer in action.layers:
            for strip in layer.strips:
                for slot in action.slots:
                    bag = strip.channelbag(slot)
                    if bag:
                        for curve in bag.fcurves:
                            for key in curve.keyframe_points:
                                key.interpolation = "LINEAR"
        track = rig.animation_data.nla_tracks.new()
        track.name = name
        strip = track.strips.new(name, 0, action)
        strip.name = name
        track.mute = True

    rig.animation_data.action = None
    for track in rig.animation_data.nla_tracks:
        track.mute = False
    scene.frame_set(0)
    return {k: round(v[0] / fps, 4) for k, v in clips.items()}


def relink_external_atlas(glb_path: Path, atlas_filename: str) -> None:
    data = glb_path.read_bytes()
    json_size = struct.unpack_from("<I", data, 12)[0]
    document = json.loads(data[20 : 20 + json_size])
    for img in document.get("images", []):
        img.pop("bufferView", None)
        img["uri"] = atlas_filename
    payload = json.dumps(document, separators=(",", ":")).encode("utf-8")
    payload += b" " * (-len(payload) % 4)
    binary = data[20 + json_size :]
    header = struct.pack("<IIIII", 0x46546C67, 2, 20 + len(payload) + len(binary), len(payload), 0x4E4F534A)
    glb_path.write_bytes(header + payload + binary)


def shape_sterling_hands(mesh: bpy.types.Object, lm: dict) -> None:
    """Preserve the cuff, taper the finger fan and curl the distal mesh before skinning."""
    for side, curl in (("L", 73.0), ("R", 47.0)):
        h = lm["hands"][side]
        wrist = Vector(h["wrist"])
        axis = (Vector(h["palm"]) - wrist).normalized()
        front = Vector((0, -1, 0))
        palm_normal = (front - axis * axis.dot(front)).normalized()
        # Mirror the fan axis so positive spread is the thumb edge on both hands.
        fan_width = axis.cross(palm_normal) * (1 if side == "L" else -1)
        tips = []
        for vertex in mesh.data.vertices:
            p = vertex.co
            if p.x * wrist.x <= 0 or not arm_region(p.x, p.z, lm) or abs(p.x) < abs(wrist.x) - .10:
                continue
            delta = p - wrist
            reach, spread, depth = (delta.dot(v) for v in (axis, fan_width, palm_normal))
            weight = smooth(.015, .045, reach)
            if weight == 0:
                continue
            fan = smooth(.046, .108, reach)
            # The source thumbs branch to positive fan at short reach, before the knuckles.
            thumb = smooth(.031, .062, spread) * (1 - smooth(.050, .085, reach))
            tucked = spread * (1 - .60 * fan - .46 * thumb)
            curled = axis * reach + fan_width * tucked + palm_normal * (depth + .020 * thumb)
            # Arc the distal fingers around a palmar pivot, carrying their thickness with them.
            short = max(0.0, reach - .055)
            angle = math.radians(curl) * min(1.0, short / .075)
            if angle > 1e-5:
                radius = short / angle - depth
                curled += axis * (radius * math.sin(angle) - short)
                curled += palm_normal * radius * (1 - math.cos(angle))
            placed = delta.lerp(curled * .86, weight)
            if reach >= .102:
                tips.append((spread, placed.dot(fan_width), (placed - delta).dot(palm_normal)))
            vertex.co = wrist + placed
        if len(tips) < 8:
            raise RuntimeError(f"Sterling {side}: missing distal finger geometry")
        original, shaped, lift = np.array(tips).T
        narrowing = 1 - np.ptp(shaped) / np.ptp(original)
        if narrowing < .35 or lift.min() <= .005:
            raise RuntimeError(f"Sterling {side}: finger fan {narrowing:.1%}, minimum palmar lift {lift.min():.4f} m")
        print(f"  Sterling {side}: finger fan {narrowing:.1%} narrower; palmar lift {lift.min()*1000:.1f}–"
              f"{lift.max()*1000:.1f} mm", flush=True)
    mesh.data.update()


def build_single_npc(npc_id: str, staging_dir: Path | None = None, export_static_fbx: bool = False) -> dict:
    cfg = NPC_CONFIGS[npc_id]
    out_stem = cfg["out_stem"]
    if "source_blend" in cfg and staging_dir is None and not export_static_fbx:
        raise ValueError(f"{npc_id} requires --staging-dir until approved")
    if export_static_fbx and npc_id in {"father_matteo", "jed", "hank", "sterling"}:
        # Use the hand-painted sockets and anatomically placed pupil measurements.
        restored = BANK_DIR / "batch2_eye_restore" / npc_id / f"{npc_id}_restored_hp.blend"
        cfg = dict(cfg, source_blend=restored, source_object=f"{npc_id}_highpoly")
    output = staging_dir or (STATIC_FBX_DIR if export_static_fbx else ASSET_NPC_DIR)
    work_dir = output / "work" / npc_id if staging_dir or export_static_fbx else BANK_DIR / npc_id / "psx_v3"
    work_dir.mkdir(parents=True, exist_ok=True)
    bake_dir = work_dir / "bakes"

    print(f"\n=== BUILDING PSX V3 NPC: {npc_id} -> {out_stem} ===", flush=True)
    clear_scene()
    if "source_blend" in cfg:
        with bpy.data.libraries.load(str(cfg["source_blend"]), link=False) as (source, loaded):
            if cfg["source_object"] not in source.objects:
                raise ValueError(f"Missing source object: {cfg['source_object']}")
            loaded.objects = [cfg["source_object"]]
        bpy.context.collection.objects.link(loaded.objects[0])
    else:
        bpy.ops.import_scene.gltf(filepath=str(cfg["source_glb"]))

    comb_obj = bpy.data.objects.get(cfg["comb_object"]) if cfg.get("comb_object") else None
    body_meshes = [o for o in bpy.context.scene.objects if o.type == "MESH" and o != comb_obj]
    if len(body_meshes) > 1:
        activate(body_meshes[0])
        for m in body_meshes[1:]:
            m.select_set(True)
        bpy.ops.object.join()
    hp = body_meshes[0]
    hp.name = f"{npc_id}_HighPoly"

    source_to_body = normalize_highpoly(hp, comb_obj, cfg["height_m"])
    lm = measure_body_landmarks(hp, cfg)
    if export_static_fbx and npc_id in {"father_matteo", "jed", "hank", "sterling"}:
        lm["triangle_budget"] = 1800
    if "source_blend" in cfg:
        info = json.loads(cfg["source_blend"].with_name("restoration.json").read_text(encoding="utf-8"))
        lm["pupils"] = [list(source_to_body @ Vector(p)) for p in info["pupil_centres_blender_front_x_order"]]

    if export_static_fbx and npc_id == "sterling":
        lm["sterling_static"] = True
    lp = create_lowpoly_body(hp, lm)
    build_priority_uvs(lp, lm)
    (work_dir / "landmarks.json").write_text(json.dumps(lm, indent=2), encoding="utf-8")
    diff_1024, ao_1024, mask_1024 = bake_1024_maps(hp, lp, bake_dir, .009 if cfg.get("protected_hands") else .018)

    atlas_name = f"{out_stem}_atlas_256.png"
    local_atlas = work_dir / atlas_name
    build_psx_atlas_256(
        diff_1024, ao_1024, mask_1024, local_atlas, cfg["comb_swatch"],
        seed=sum(ord(c) for c in npc_id), npc_id=npc_id, eye_uv=lm.get("eye_uv"),
        panel_source=(hp, lm["projection_bakes"]) if lm.get("protected_hands") else None,
    )

    # Remove HighPoly now that 1024px maps are baked
    bpy.data.objects.remove(hp, do_unlink=True)

    atlas_img = bpy.data.images.load(str(local_atlas), check_existing=False)
    atlas_img.name = atlas_name
    lp.data.materials.clear()
    lp.data.materials.append(atlas_material(atlas_img, f"{out_stem}_psx_mat", metal=False))

    if export_static_fbx:
        if npc_id == "sterling":
            shape_sterling_hands(lp, lm)
        lp.name = out_stem
        apply_psx_creases(lp, lm)
        bake_npc_vertex_ao(lp, lm)
        activate(lp)
        fbx = output / f"{out_stem}_static.fbx"
        copyfile(local_atlas, output / atlas_name)
        atlas_img.filepath = str(output / atlas_name)
        result = bpy.ops.export_scene.fbx(
            filepath=str(fbx), use_selection=True, object_types={"MESH"},
            axis_forward="-Z", axis_up="Y", path_mode="COPY", embed_textures=True,
            bake_anim=False, use_triangles=True,
        )
        if "FINISHED" not in result or not fbx.is_file():
            raise RuntimeError(f"Static FBX export failed: {fbx}")
        print(f"STATIC_FBX {fbx}", flush=True)
        return {}

    atlas_img.pack()
    collection = lp.users_collection[0]
    temp_apose = build_rig_for_landmarks(collection, f"{npc_id}_APoseTemp", lm, standing_pose=None)
    stand_rig = build_rig_for_landmarks(collection, f"{out_stem}_Rig", lm, standing_pose=cfg["stance"])
    if cfg.get("seated_rest"):
        seat_rig(stand_rig, lm)

    if comb_obj is None and cfg.get("procedural_head_prop") == "flint_mustache":
        comb_obj = build_flint_mustache_mesh()

    if comb_obj is not None:
        attach_comb_to_body(lp, comb_obj, temp_apose)

    assign_apose_weights(lp, temp_apose, lm)
    bake_standing_rest_pose(lp, temp_apose, stand_rig, cfg)
    bpy.data.objects.remove(temp_apose, do_unlink=True)

    attach_props(lp, stand_rig, npc_id, atlas_img, bottle_center=cfg.get("_bottle_center"))
    triangles = bmesh.new()
    triangles.from_mesh(lp.data)
    bmesh.ops.triangulate(triangles, faces=triangles.faces[:])
    triangles.to_mesh(lp.data)
    triangles.free()

    apply_psx_creases(lp, lm)
    bake_npc_vertex_ao(lp, lm)
    skin(lp, stand_rig)

    clips = animate_npc_clips(stand_rig, cfg, lm)

    bpy.context.preferences.filepaths.save_version = 0
    activate(lp)
    bpy.ops.wm.save_as_mainfile(filepath=str(work_dir / f"{out_stem}_psx_v3_rigged.blend"))

    local_glb = work_dir / f"{out_stem}.glb"
    manifest = export_character(lp, stand_rig, local_glb, clips)
    manifest["atlas"] = atlas_name
    relink_external_atlas(local_glb, atlas_name)

    output.mkdir(parents=True, exist_ok=True)
    copyfile(local_atlas, output / atlas_name)
    copyfile(local_glb, output / f"{out_stem}.glb")
    (output / f"{out_stem}_manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print(f"MANIFEST_{npc_id}: {json.dumps(manifest)}", flush=True)
    return manifest


def main() -> None:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument("--staging-dir", type=Path)
    parser.add_argument("--export-static-fbx", action="store_true")
    parser.add_argument("targets", nargs="*")
    args = parser.parse_args(argv)
    staging = args.staging_dir.resolve() if args.staging_dir else None
    assets = (ROOT / "assets").resolve()
    if staging and (staging == assets or assets in staging.parents):
        parser.error("--staging-dir must be outside production assets")
    targets = args.targets or (["flint", "amos", "boone", "ruby"] if args.export_static_fbx else ["all"])
    if targets == ["all"]:
        targets = [key for key, cfg in NPC_CONFIGS.items() if staging or args.export_static_fbx or "source_blend" not in cfg]
    for npc_id in targets:
        if npc_id not in NPC_CONFIGS:
            parser.error(f"Unknown npc_id: {npc_id}")
        if "source_blend" in NPC_CONFIGS[npc_id] and not staging and not args.export_static_fbx:
            parser.error(f"{npc_id} requires --staging-dir until approved")
    for npc_id in targets:
        build_single_npc(npc_id, staging, args.export_static_fbx)


if __name__ == "__main__":
    main()
