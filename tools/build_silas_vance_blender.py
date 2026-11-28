r"""Build Silas Vance in FORM 19's signature Mouthwashing-inspired 1890 PSX style.

Run from repo root:
    "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" -b -P tools/build_silas_vance_blender.py

Design pillars (Wrong Organ / Mouthwashing x 1890 Colorado Frontier):
  - Grounded 1.82 m adult male proportions: proportional cranium (H/W ~1.25, full
    occiput depth), crisp submental under-chin shelf, short grounded neck in a snug
    high 1890s collar, natural 49-50 cm shoulders tucked cleanly inside the waistcoat
    armholes (zero shoulder puffs), and relaxed elbows.
  - Undistorted 1:1 UV projection calibrated to measured orbital/jaw landmarks on
    mw_face_uv.png, with a low-profile integrated mustache contour and close-fitted
    swept hair + sideburns.
  - Continuous welded forearm -> 3-ring wrist -> palm -> tight curled PSX fingers
    holding a genuinely soft, pleated off-white striped frontier bar towel inside the
    right hand grip, and a translucent 8-sided empty saloon tumbler in the left hand.
  - Preserves all 22 humanoid rig bones, zero neck/head roll, four 30 fps LINEAR
    clips, and all counter/grip clearance contracts.
"""
import json
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from office_blender_look import bake_vertex_ao
from psx_npc_rig_lib import animate, atlas_material, export_character, humanoid_rig, new_collection, skin
from silas_painted_atlas import ISLANDS, paint_atlas

OUT = ROOT / "assets/models/npc"
SOURCE = ROOT / ".dream-loop/npc_sources"
OUT.mkdir(parents=True, exist_ok=True)
SOURCE.mkdir(parents=True, exist_ok=True)
(SOURCE / ".gdignore").write_text("", encoding="utf-8")

# Exact bottom-up V landmarks matched 1:1 to measured features on mw_face_uv.png
# (chin border v=0.125 -> eye centers v=0.622, IPD=0.078 m, chin-to-eye dz=0.098 m -> zero stretch)
FACE_LANDMARKS_V = [
    (1.515, 0.175),   # shadowed neck base inside high collar (warm skin shadow, no black choker ring)
    (1.572, 0.145),   # submental throat plane
    (1.594, 0.126),   # square chin & jawline bottom
    (1.618, 0.258),   # dry-wit mouth line
    (1.644, 0.400),   # nose base & upper mustache arch
    (1.668, 0.542),   # plum-umber under-eye bags
    (1.692, 0.622),   # eye centers (sclera/iris)
    (1.718, 0.728),   # thick salt-and-pepper brow ridge
    (1.752, 0.868),   # weathered forehead furrows
    (1.782, 0.960),   # upper forehead into hairline
]


def _clamp(v: float, lo: float = 0.0, hi: float = 1.0) -> float:
    return lo if v < lo else hi if v > hi else v


def _piecewise_face_v(z: float) -> float:
    if z <= FACE_LANDMARKS_V[0][0]:
        return FACE_LANDMARKS_V[0][1]
    for (z0, v0), (z1, v1) in zip(FACE_LANDMARKS_V, FACE_LANDMARKS_V[1:]):
        if z <= z1:
            t = (z - z0) / max(z1 - z0, 1e-6)
            return v0 + (v1 - v0) * t
    return FACE_LANDMARKS_V[-1][1]


def _face_uv(p: Vector) -> tuple[float, float]:
    """Map 3D head point (Blender coords, front = -Y) 1:1 onto mw_face_uv.png.

    Measured eye centers on mw_face_uv.png sit at u = 0.296 and u = 0.696 (dx = +/-0.200).
    Orbital centers on the head mesh sit at x = +/-0.039, y = -0.090 -> u = 0.500 +/- 0.200.
    """
    ang = math.atan2(p.x, max(0.018, -p.y + 0.024))
    u = _clamp(0.500 + ang * 0.606, 0.04, 0.96)
    v = _piecewise_face_v(p.z)
    return u, v


def _atlas_uv(island: str, u: float, v: float) -> tuple[float, float]:
    x, y, w, h = ISLANDS[island]
    return ((x + 1.5 + _clamp(u) * (w - 3.0)) / 256.0, (y + 1.5 + _clamp(v) * (h - 3.0)) / 256.0)


class MouthwashingMesh:
    """Clean low-poly angular mesh assembler in Blender native coords (front=-Y, up=+Z)."""

    def __init__(self) -> None:
        self.verts: list[Vector] = []
        self.weights: list[dict[str, float]] = []
        self.faces: list[tuple[int, ...]] = []
        self.uvs: list[list[tuple[float, float]]] = []
        self.mats: list[int] = []
        self.smooth: list[bool] = []
        self.min_ao: list[float] = []
        self.out_refs: list[Vector] = []

    def v(self, pt: tuple | Vector, w: str | dict[str, float]) -> int:
        self.verts.append(Vector(pt))
        self.weights.append({w: 1.0} if isinstance(w, str) else dict(w))
        return len(self.verts) - 1

    def f(
        self,
        idxs: tuple[int, ...],
        island: str,
        uv_pts: list[tuple[float, float]],
        mat_idx: int = 0,
        smooth: bool = True,
        min_ao: float = 0.72,
        out_ref: Vector | None = None,
    ) -> None:
        self.faces.append(tuple(idxs))
        self.uvs.append([_atlas_uv(island, u, v) for u, v in uv_pts])
        self.mats.append(mat_idx)
        self.smooth.append(smooth)
        self.min_ao.append(min_ao)
        if out_ref is None:
            mean_z = sum(self.verts[k].z for k in idxs) / len(idxs)
            out_ref = Vector((0.0, 0.0, mean_z))
        self.out_refs.append(out_ref)

    def loft(
        self,
        rings: list[list[Vector]],
        weights_per_ring: list | str | dict,
        island: str,
        uv_fn,
        mat_idx: int = 0,
        smooth: bool = True,
        closed: bool = True,
        caps: tuple[bool, bool] = (False, False),
        min_ao: float = 0.72,
        out_ref: Vector | None = None,
        uv_ring_pts: list[Vector] | None = None,
        cap_smooth: bool = False,
    ) -> list[list[int]]:
        w_list = weights_per_ring if isinstance(weights_per_ring, list) else [weights_per_ring] * len(rings)
        r_ids = [[self.v(p, w) for p in ring] for ring, w in zip(rings, w_list)]
        n = len(r_ids[0])
        seg_count = n if closed else n - 1
        for r_idx, (r0, r1) in enumerate(zip(r_ids, r_ids[1:])):
            ring_center = out_ref
            if ring_center is None and closed:
                all_r = [self.verts[k] for k in r0 + r1]
                ring_center = sum(all_r, Vector((0.0, 0.0, 0.0))) / len(all_r)
            for i in range(seg_count):
                j = (i + 1) % n
                quad = (r0[i], r0[j], r1[j], r1[i])
                uv_quad = [uv_fn(self.verts[k], i if idx in (0, 3) else j, r_idx + (0 if idx < 2 else 1), n) for idx, k in enumerate(quad)]
                us = [uv[0] for uv in uv_quad]
                if closed and max(us) - min(us) > 0.65:
                    uv_quad = [(u + 1.0 if u < 0.35 else u, vv) for u, vv in uv_quad]
                self.f(quad, island, uv_quad, mat_idx, smooth, min_ao, ring_center)
        if caps[0] and closed:
            c0 = tuple(reversed(r_ids[0]))
            mid_all = sum((self.verts[k] for k in r_ids[0] + r_ids[-1]), Vector((0.0, 0.0, 0.0))) / (2 * n)
            self.f(c0, island, [uv_fn(self.verts[k], k_i, 0, n) for k_i, k in enumerate(c0)], mat_idx, cap_smooth, min_ao, out_ref or mid_all)
        if caps[1] and closed:
            c1 = tuple(r_ids[-1])
            mid_all = sum((self.verts[k] for k in r_ids[0] + r_ids[-1]), Vector((0.0, 0.0, 0.0))) / (2 * n)
            self.f(c1, island, [uv_fn(self.verts[k], k_i, len(r_ids) - 1, n) for k_i, k in enumerate(c1)], mat_idx, cap_smooth, min_ao, out_ref or mid_all)
        return r_ids

    def tube(
        self,
        pts: list[tuple | Vector],
        radii: list[float | tuple[float, float]],
        weights: list | str | dict,
        island: str,
        sides: int = 7,
        uv_v_range: tuple[float, float] = (0.05, 0.95),
        mat_idx: int = 0,
        smooth: bool = True,
        caps: tuple[bool, bool] = (False, True),
        min_ao: float = 0.72,
    ) -> list[list[int]]:
        rings = []
        centers = []
        n_pts = len(pts)
        side, up, prev_tang = None, None, None
        for idx, raw_p in enumerate(pts):
            c = Vector(raw_p)
            centers.append(c)
            p_prev = Vector(pts[max(0, idx - 1)])
            p_next = Vector(pts[min(n_pts - 1, idx + 1)])
            tang = (p_next - p_prev).normalized()
            # Parallel transport prevents 90-deg axis flips across steep shoulder/elbow bends.
            if side is None:
                ref = Vector((0, 0, 1)) if abs(tang.z) < 0.85 else Vector((0, 1, 0))
                side = tang.cross(ref).normalized()
                up = tang.cross(side).normalized()
            else:
                rot = prev_tang.rotation_difference(tang)
                side = (rot @ side).normalized()
                up = tang.cross(side).normalized()
            prev_tang = tang
            r = radii[idx]
            rx, ry = r if isinstance(r, tuple) else (r, r)
            rings.append([c + side * (math.cos(a) * rx) + up * (math.sin(a) * ry) for a in (math.tau * k / sides for k in range(sides))])

        w_list = weights if isinstance(weights, list) else [weights] * n_pts
        r_ids = [[self.v(p, w) for p in ring] for ring, w in zip(rings, w_list)]
        v0, v1 = uv_v_range
        for r_idx, (r0, r1) in enumerate(zip(r_ids, r_ids[1:])):
            va = v0 + (v1 - v0) * (r_idx / max(n_pts - 1, 1))
            vb = v0 + (v1 - v0) * ((r_idx + 1) / max(n_pts - 1, 1))
            seg_mid = centers[r_idx].lerp(centers[r_idx + 1], 0.5)
            for i in range(sides):
                j = (i + 1) % sides
                ua, ub = i / sides, (i + 1) / sides
                self.f((r0[i], r0[j], r1[j], r1[i]), island, [(ua, va), (ub, va), (ub, vb), (ua, vb)], mat_idx, smooth, min_ao, seg_mid)
        tube_mid = centers[0].lerp(centers[-1], 0.5)
        if caps[0]:
            c0 = tuple(reversed(r_ids[0]))
            self.f(c0, island, [(0.5 + 0.35 * math.cos(k * math.tau / sides), v0) for k in range(sides)], mat_idx, False, min_ao, tube_mid)
        if caps[1]:
            c1 = tuple(r_ids[-1])
            self.f(c1, island, [(0.5 + 0.35 * math.cos(k * math.tau / sides), v1) for k in range(sides)], mat_idx, False, min_ao, tube_mid)
        return r_ids

    def box(self, center: tuple, size: tuple, w: str | dict, island: str, mat_idx: int = 0, uv_rect=(0.15, 0.15, 0.85, 0.85)) -> None:
        cx, cy, cz = center
        c_vec = Vector(center)
        hx, hy, hz = size[0] * 0.5, size[1] * 0.5, size[2] * 0.5
        pts = [
            (cx - hx, cy - hy, cz - hz), (cx + hx, cy - hy, cz - hz),
            (cx + hx, cy + hy, cz - hz), (cx - hx, cy + hy, cz - hz),
            (cx - hx, cy - hy, cz + hz), (cx + hx, cy - hy, cz + hz),
            (cx + hx, cy + hy, cz + hz), (cx - hx, cy + hy, cz + hz),
        ]
        vs = [self.v(p, w) for p in pts]
        u0, v0, u1, v1 = uv_rect
        uvq = [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]
        for f_idx in ((0, 3, 2, 1), (4, 5, 6, 7), (0, 4, 7, 3), (1, 2, 6, 5), (3, 7, 6, 2), (0, 1, 5, 4)):
            self.f(tuple(vs[k] for k in f_idx), island, uvq, mat_idx, False, 0.74, c_vec)

    def build_object(self, name: str, collection: bpy.types.Collection, materials: list) -> bpy.types.Object:
        bm = bmesh.new()
        uv_layer = bm.loops.layers.uv.verify()
        ao_floor_layer = bm.faces.layers.float.new("ao_floor")
        src_layer = bm.verts.layers.int.new("src_idx")

        for idx, pt in enumerate(self.verts):
            bv = bm.verts.new(pt)
            bv[src_layer] = idx
        bm.verts.ensure_lookup_table()

        for f_idxs, uv_pts, m_idx, sm, ao_fl, o_ref in zip(
            self.faces, self.uvs, self.mats, self.smooth, self.min_ao, self.out_refs
        ):
            try:
                nf = bm.faces.new([bm.verts[i] for i in f_idxs])
            except ValueError:
                continue
            nf.material_index = m_idx
            nf.smooth = sm
            nf[ao_floor_layer] = ao_fl
            for loop, uv in zip(nf.loops, uv_pts):
                loop[uv_layer].uv = uv
            nf.normal_update()
            if nf.normal.dot(nf.calc_center_median() - o_ref) < 0.0:
                nf.normal_flip()

        # Selective PSX faceting: split flat panels, material borders, and sharp creases > 72 deg
        bm.faces.ensure_lookup_table()
        bm.edges.ensure_lookup_table()
        sharp = []
        for e in bm.edges:
            if len(e.link_faces) == 2:
                f0, f1 = e.link_faces
                ang = f0.normal.angle(f1.normal, 0.0)
                if (not f0.smooth or not f1.smooth) or (f0.material_index != f1.material_index) or ang > math.radians(72.0):
                    sharp.append(e)
        if sharp:
            bmesh.ops.split_edges(bm, edges=sharp)

        bmesh.ops.triangulate(bm, faces=list(bm.faces))
        for f in bm.faces:
            f.normal_update()

        bm.verts.ensure_lookup_table()
        bm.faces.ensure_lookup_table()
        vert_src = [v[src_layer] for v in bm.verts]
        poly_floors = [f[ao_floor_layer] for f in bm.faces]

        mesh = bpy.data.meshes.new(name + "Mesh")
        bm.to_mesh(mesh)
        bm.free()

        obj = bpy.data.objects.new(name, mesh)
        collection.objects.link(obj)
        for mat in materials:
            mesh.materials.append(mat)

        # Exact vertex-group transfer via preserved source vertex index
        for v_idx, mv in enumerate(mesh.vertices):
            src_i = vert_src[v_idx] if v_idx < len(vert_src) else -1
            if src_i < 0 or src_i >= len(self.weights):
                p = mv.co
                best_i, best_d2 = 0, 1e9
                for i, sv in enumerate(self.verts):
                    d2 = (sv - p).length_squared
                    if d2 < best_d2:
                        best_d2, best_i = d2, i
                src_i = best_i
            for bname, wval in self.weights[src_i].items():
                vg = obj.vertex_groups.get(bname) or obj.vertex_groups.new(name=bname)
                vg.add([v_idx], wval, "REPLACE")

        bpy.context.view_layer.update()
        bake_vertex_ao(obj)
        ao_attr = mesh.color_attributes.active_color
        for poly, fl in zip(mesh.polygons, poly_floors):
            for li in poly.loop_indices:
                c = ao_attr.data[li].color
                ao_attr.data[li].color = (max(fl, c[0]), max(fl, c[1]), max(fl, c[2]), 1.0)
        return obj


def _build_head_and_hair(m: MouthwashingMesh) -> None:
    """Grounded adult male cranium (W=18.2 cm, D=19.6 cm, H=22.6 cm -> 1.24 H/W), clean neck, snug hair."""
    angles = [-math.pi * 0.5 + k * (math.tau / 12.0) for k in range(12)]

    # 1. Clean warm shaded neck column (uses skin_body so zero dark chin-outline stripes appear on neck!)
    neck_levels = [
        # (z, rx, ry_front, ry_back, y_off, w)
        (1.515, 0.066, 0.060, 0.062, -0.004, {"chest": 0.60, "neck": 0.40}),
        (1.548, 0.064, 0.058, 0.062, -0.006, {"chest": 0.15, "neck": 0.85}),
        (1.578, 0.064, 0.056, 0.062, -0.008, {"neck": 0.60, "head": 0.40}),
        (1.594, 0.077, 0.088, 0.070, -0.012, "head"),
    ]
    neck_rings: list[list[Vector]] = []
    neck_weights = [lvl[5] for lvl in neck_levels]
    for r_idx, (z, rx, ry_f, ry_b, y_off, _) in enumerate(neck_levels):
        ring = []
        for k, a in enumerate(angles):
            ca, sa = math.cos(a), math.sin(a)
            ry = ry_f if sa < 0 else ry_b
            x = ca * rx
            y = y_off + sa * ry
            zz = z
            if r_idx == 3:
                if k == 0:
                    y -= 0.005
                elif k in (1, 11):
                    x = (1 if k == 1 else -1) * 0.042
                    y -= 0.005
                elif k in (2, 10):
                    x = (1 if k == 2 else -1) * 0.068
                    y += 0.004
                    zz += 0.004
            ring.append(Vector((x, y, zz)))
        neck_rings.append(ring)
    m.loft(
        neck_rings,
        neck_weights,
        "skin_body",
        lambda _p, i, r_i, n: (0.20 + 0.60 * (i / n), 0.16 + 0.18 * (r_i / 3.0)),
        mat_idx=0,
        smooth=True,
        closed=True,
        caps=(False, False),
        min_ao=0.78,
    )

    # 2. Adult skull (chin z=1.594 .. tucked crown z=1.792) mapped 1:1 to mw_face_uv.png
    levels = [
        # (z, rx, ry_front, ry_back, y_off, w)
        (1.594, 0.077, 0.088, 0.070, -0.012, "head"),                          # square jaw & forward chin
        (1.618, 0.084, 0.090, 0.082, -0.010, "head"),                          # mouth / cheek mass
        (1.644, 0.090, 0.092, 0.092, -0.006, "head"),                          # cheekbones & nose base (18.0 cm)
        (1.668, 0.091, 0.090, 0.095, -0.004, "head"),                          # under-eye / mid-skull
        (1.692, 0.091, 0.088, 0.095, -0.002, "head"),                          # eye sockets / balanced occiput
        (1.718, 0.092, 0.094, 0.095, -0.002, "head"),                          # strong brow shelf
        (1.756, 0.086, 0.090, 0.089, -0.002, "head"),                          # forehead taper
        (1.792, 0.056, 0.060, 0.065, -0.002, "head"),                          # tucked upper cranium inside hair
    ]

    head_rings: list[list[Vector]] = []
    head_weights = [lvl[5] for lvl in levels]
    for r_idx, (z, rx, ry_f, ry_b, y_off, _) in enumerate(levels):
        ring: list[Vector] = []
        for k, a in enumerate(angles):
            ca, sa = math.cos(a), math.sin(a)
            ry = ry_f if sa < 0 else ry_b
            x = ca * rx
            y = y_off + sa * ry
            zz = z
            if k == 0:
                if r_idx == 0:
                    y -= 0.005  # clean chin prominence
                elif r_idx == 1:
                    y -= 0.006  # integrated subtle mouth/mustache fullness
                elif r_idx == 2:
                    y -= 0.018  # realistic Frontier nose tip (never bird-beak!)
                    zz -= 0.001
                elif r_idx == 3:
                    y -= 0.014  # nose bridge
                elif r_idx == 4:
                    y -= 0.006  # glabella bridge
                elif r_idx == 5:
                    y -= 0.008  # central brow
            elif k in (1, 11):
                s_x = 1 if k == 1 else -1
                if r_idx == 0:
                    x = s_x * 0.042
                    y -= 0.005
                elif r_idx == 1:
                    x = s_x * 0.044
                    y -= 0.004
                elif r_idx == 2:
                    x = s_x * 0.036
                    y += 0.002
                elif r_idx == 3:
                    x = s_x * 0.039
                    y += 0.004  # under-eye cheek plane
                elif r_idx == 4:
                    x = s_x * 0.039
                    y += 0.007  # subtle orbital socket hollow
                elif r_idx == 5:
                    x = s_x * 0.040
                    y -= 0.008  # brow ridge overhang
                    if s_x > 0:
                        zz += 0.003  # dry-wit asymmetric raised eyebrow
            elif k in (2, 10):
                s_x = 1 if k == 2 else -1
                if r_idx == 0:
                    x = s_x * 0.068
                    y += 0.004
                    zz += 0.004  # crisp gonial jaw angle
                elif r_idx in (2, 3):
                    x = s_x * 0.084
                    y -= 0.003
            ring.append(Vector((x, y, zz)))
        head_rings.append(ring)

    m.loft(
        head_rings,
        head_weights,
        "face",
        lambda p, _i, _j, _n: _face_uv(p),
        mat_idx=0,
        smooth=True,
        closed=True,
        caps=(False, True),
        min_ao=0.84,
        cap_smooth=True,
    )

    # Low-profile integrated 3D mustache contour (smoothly blended into upper lip, zero side-profile bar!)
    stache_front = []
    stache_pts = [
        (-0.038, -0.086, 1.606, 0.003),
        (-0.025, -0.097, 1.628, 0.005),
        (0.000, -0.102, 1.636, 0.006),
        (0.025, -0.097, 1.628, 0.005),
        (0.038, -0.086, 1.606, 0.003),
    ]
    for sx, sy, sz, thick in stache_pts:
        stache_front.append((
            m.v((sx, sy - thick, sz + 0.005), "head"),
            m.v((sx, sy - thick * 0.75, sz - 0.005), "head"),
            m.v((sx, sy + 0.004, sz + 0.005), "head"),
            m.v((sx, sy + 0.004, sz - 0.005), "head"),
        ))
    for i in range(len(stache_front) - 1):
        t0, b0, it0, ib0 = stache_front[i]
        t1, b1, it1, ib1 = stache_front[i + 1]
        st_mid = (m.verts[t0] + m.verts[b0] + m.verts[it0] + m.verts[ib0] + m.verts[t1] + m.verts[b1] + m.verts[it1] + m.verts[ib1]) / 8.0
        for quad in ((t0, b0, b1, t1), (it0, t0, t1, it1), (b0, ib0, ib1, b1)):
            m.f(quad, "face", [_face_uv(m.verts[k]) for k in quad], mat_idx=0, smooth=True, min_ao=0.82, out_ref=st_mid)

    # Tucked Low-Poly Ears nestled cleanly beside jawline/temples (z=1.644..1.702, clear of nape hair!)
    for s in (-1, 1):
        e0 = m.v((s * 0.083, -0.020, 1.646), "head")
        e1 = m.v((s * 0.097, -0.004, 1.646), "head")
        e2 = m.v((s * 0.099, 0.006, 1.696), "head")
        e3 = m.v((s * 0.084, -0.015, 1.702), "head")
        e_back = m.v((s * 0.084, 0.016, 1.674), "head")
        ear_mid = Vector((s * 0.086, -0.002, 1.674))
        m.f((e0, e1, e2, e3), "ear", [(0.15, 0.15), (0.85, 0.15), (0.85, 0.85), (0.15, 0.85)], 0, False, 0.78, ear_mid)
        for tri in ((e1, e_back, e2), (e0, e_back, e1), (e2, e_back, e3), (e0, e3, e_back)):
            m.f(tri, "ear", [(0.15, 0.2), (0.3, 0.5), (0.15, 0.8)], 0, False, 0.76, ear_mid)

    # Snugly Fitted 1890s Combed Side-Part Hair Cap & Nape (clears ears neatly, smooth temples!)
    hair_rings: list[list[Vector]] = []
    hair_levels = [
        # (z, rx, ry_front, ry_back, y_off, front_deg)
        (1.606, 0.079, 0.068, 0.076, -0.002, -10.0),  # sits neatly behind the ears
        (1.662, 0.092, 0.084, 0.096, -0.002, -6.0),   # hugs behind ears
        (1.724, 0.095, 0.094, 0.100, -0.002, 24.0),   # sweeps forward above temples/ears
        (1.768, 0.089, 0.094, 0.095, -0.002, 50.0),   # frames forehead hairline cleanly
    ]
    for hz, hrx, hrf, hrb, hyo, fdeg in hair_levels:
        ring = []
        a_start = -math.radians(fdeg)
        a_end = math.pi + math.radians(fdeg)
        for k in range(9):
            a = a_start + (a_end - a_start) * (k / 8.0)
            ca, sa = math.cos(a), math.sin(a)
            ry = hrf if sa < 0 else hrb
            ring.append(Vector((ca * hrx, hyo + sa * ry, hz)))
        hair_rings.append(ring)

    h_ids = m.loft(
        hair_rings,
        "head",
        "hair",
        lambda p, i, _j, n: (i / max(n - 1, 1), (p.z - 1.59) / 0.23),
        mat_idx=0,
        smooth=True,
        closed=False,
        min_ao=0.78,
        out_ref=Vector((0.0, 0.0, 1.70)),
    )

    fore_hairline = [
        h_ids[3][0],
        m.v((0.052, -0.088, 1.772), "head"),
        m.v((0.016, -0.094, 1.768), "head"),
        m.v((-0.025, -0.094, 1.778), "head"),
        m.v((-0.056, -0.086, 1.772), "head"),
        h_ids[3][-1],
    ]
    perim_ring = fore_hairline[:-1] + list(reversed(h_ids[3][1:]))
    dome_mid_ring = []
    for vid in perim_ring:
        vp = m.verts[vid]
        dome_mid_ring.append(
            m.v(
                (
                    vp.x * 0.72,
                    vp.y * 0.74 - (0.004 if vp.y < 0 else 0.0),
                    1.808 if vp.x < -0.008 and vp.y < -0.02 else 1.802,
                ),
                "head",
            )
        )
    crown_apex = m.v((-0.006, 0.002, 1.820), "head")
    dome_ref = Vector((0.0, 0.0, 1.72))
    n_p = len(perim_ring)
    for i in range(n_p):
        j = (i + 1) % n_p
        u0, u1 = (i % 6) / 6.0, ((i % 6) + 1) / 6.0
        m.f(
            (perim_ring[i], perim_ring[j], dome_mid_ring[j], dome_mid_ring[i]),
            "hair",
            [(u0, 0.12), (u1, 0.12), (u1, 0.68), (u0, 0.68)],
            0,
            True,
            0.80,
            dome_ref,
        )
        m.f(
            (dome_mid_ring[i], dome_mid_ring[j], crown_apex),
            "hair",
            [(u0, 0.68), (u1, 0.68), (0.5, 0.96)],
            0,
            True,
            0.80,
            dome_ref,
        )


def _build_torso_garments_and_legs(m: MouthwashingMesh) -> None:
    """Grounded 1890s bartender torso: high starched collar, tailored 49-50 cm shoulders, vest, apron, boots."""
    # 1. Exposed Rumpled Cream Shirt Chest Placket
    sh_rows = [
        (1.19, 0.090, -0.146, {"spine": 0.4, "chest": 0.6}),
        (1.36, 0.112, -0.150, "chest"),
        (1.485, 0.118, -0.104, "chest"),
        (1.525, 0.068, -0.064, {"chest": 0.65, "neck": 0.35}),
    ]
    sh_ids = []
    for sz, sx_max, sy_mid, sw in sh_rows:
        row = []
        for frac in (-1.0, -0.45, 0.0, 0.45, 1.0):
            px = frac * sx_max
            py = sy_mid + 0.020 * (frac ** 2)
            row.append(m.v((px, py, sz), sw))
        sh_ids.append(row)
    for r0, r1 in zip(sh_ids, sh_ids[1:]):
        for i in range(4):
            q = (r0[i], r1[i], r1[i + 1], r0[i + 1])
            uvs = [((m.verts[k].x + 0.15) / 0.30, (m.verts[k].z - 1.18) / 0.36) for k in q]
            m.f(q, "shirt", uvs, 0, False, 0.78)

    # 2. Tailored Pinstripe Waistcoat (broad shoulder yoke sits smoothly over sleeve insertion!)
    vest_levels = [
        # (z, rx, ry_front, ry_back, v_gap, weight)
        (0.90, 0.194, 0.132, 0.122, 0.000, "hips"),
        (1.05, 0.188, 0.148, 0.126, 0.000, {"hips": 0.35, "spine": 0.65}),
        (1.23, 0.210, 0.158, 0.134, 0.014, {"spine": 0.35, "chest": 0.65}),
        (1.38, 0.212, 0.156, 0.132, 0.066, "chest"),
        (1.524, 0.194, 0.116, 0.104, 0.070, "chest"),
    ]
    v_rings = []
    v_weights = []
    for lvl_i, (vz, vrx, vrf, vrb, vgap, vw) in enumerate(vest_levels):
        ring = []
        half_open = math.asin(_clamp(vgap / vrx, 0.0, 0.85))
        a0 = -math.pi * 0.5 + half_open
        a1 = math.pi * 1.5 - half_open
        for k in range(10):
            a = a0 + (a1 - a0) * (k / 9.0)
            ca, sa = math.cos(a), math.sin(a)
            ry = vrf if sa < 0 else vrb
            # Smooth anatomical trapezius slope so waistcoat shoulder sits OVER sleeve insertion at z ~ 1.486
            z_adj = vz - (0.038 * (abs(ca) ** 1.25) if lvl_i == 4 else 0.0)
            ring.append(Vector((ca * vrx, sa * ry - 0.006, z_adj)))
        v_rings.append(ring)
        v_weights.append(vw)

    v_ids = m.loft(
        v_rings,
        v_weights,
        "waistcoat",
        lambda p, i, _j, n: (0.06 + 0.88 * (i / max(n - 1, 1)), (p.z - 0.89) / 0.64),
        mat_idx=0,
        smooth=True,
        closed=False,
        min_ao=0.74,
    )
    for r_i in (0, 1):
        q_placket = (v_ids[r_i][-1], v_ids[r_i][0], v_ids[r_i + 1][0], v_ids[r_i + 1][-1])
        m.f(q_placket, "waistcoat", [(0.20, 0.15), (0.30, 0.15), (0.30, 0.55), (0.20, 0.55)], 0, True, 0.76)

    for s in (-1, 1):
        e2 = v_rings[2][-1 if s == -1 else 0]
        e3 = v_rings[3][-1 if s == -1 else 0]
        e4 = v_rings[4][-1 if s == -1 else 0]
        lp = [
            m.v((e2.x, e2.y - 0.005, e2.z), {"spine": 0.35, "chest": 0.65}),
            m.v((e3.x, e3.y - 0.006, e3.z), "chest"),
            m.v((e4.x, e4.y - 0.005, e4.z), "chest"),
            m.v((e2.x + s * 0.015, e2.y - 0.003, e2.z + 0.010), {"spine": 0.35, "chest": 0.65}),
            m.v((e3.x + s * 0.036, e3.y + 0.004, e3.z - 0.004), "chest"),
            m.v((e4.x + s * 0.032, e4.y + 0.004, e4.z - 0.006), "chest"),
        ]
        lapel_ref = Vector((s * 0.04, 0.08, 1.38))
        for k0, k1 in ((0, 1), (1, 2)):
            q = (lp[k0], lp[k0 + 3], lp[k1 + 3], lp[k1]) if s == 1 else (lp[k0], lp[k1], lp[k1 + 3], lp[k0 + 3])
            m.f(q, "waistcoat", [(0.08, 0.2), (0.24, 0.2), (0.24, 0.85), (0.08, 0.85)], 0, True, 0.78, lapel_ref)

    # Connect waistcoat trapezius yoke cleanly into snug collar base (z=1.524)
    col_base_ring = [
        Vector((math.cos(a) * 0.071, math.sin(a) * 0.065 - 0.006, 1.524))
        for a in [
            -math.pi * 0.5 + math.asin(_clamp(0.070 / 0.194, 0.0, 0.85))
            + (math.pi * 2.0 - 2.0 * math.asin(_clamp(0.070 / 0.194, 0.0, 0.85))) * (k / 9.0)
            for k in range(10)
        ]
    ]
    c_base_ids = [m.v(p, {"chest": 0.65, "neck": 0.35}) for p in col_base_ring]
    for k in range(9):
        q_yoke = (v_ids[4][k], v_ids[4][k + 1], c_base_ids[k + 1], c_base_ids[k])
        m.f(
            q_yoke,
            "waistcoat",
            [(0.1 + 0.8 * (k / 9.0), 0.75), (0.1 + 0.8 * ((k + 1) / 9.0), 0.75), (0.1 + 0.8 * ((k + 1) / 9.0), 0.95), (0.1 + 0.8 * (k / 9.0), 0.95)],
            0,
            True,
            0.76,
            Vector((0.0, 0.0, 1.40)),
        )

    # 3. Snug High 1890s Turn-Down Collar hugging proportional neck (z = 1.522 .. 1.564)
    col_rings = []
    for cz, crx, cry in ((1.522, 0.072, 0.067), (1.564, 0.068, 0.064)):
        col_rings.append([Vector((math.cos(a) * crx, math.sin(a) * cry - 0.006, cz)) for a in (math.tau * i / 10 for i in range(10))])
    m.loft(col_rings, [{"chest": 0.45, "neck": 0.55}, "neck"], "collar", lambda _p, i, _j, n: (i / n, 0.35), 0, False, True, min_ao=0.80)
    for s in (-1, 1):
        c_in = m.v((s * 0.008, -0.072, 1.560), "neck")
        c_out = m.v((s * 0.056, -0.044, 1.562), "neck")
        c_tip = m.v((s * 0.052, -0.090, 1.516), {"chest": 0.65, "neck": 0.35})
        c_mid = m.v((s * 0.013, -0.088, 1.522), {"chest": 0.65, "neck": 0.35})
        q = (c_in, c_mid, c_tip, c_out) if s == 1 else (c_in, c_out, c_tip, c_mid)
        m.f(q, "collar", [(0.15, 0.92), (0.15, 0.08), (0.85, 0.08), (0.85, 0.92)], 0, False, 0.82)

    # 4. Angular Faceted Black 1890s Necktie (clean clearance ahead of cream shirt placket!)
    m.box((0.0, -0.100, 1.516), (0.025, 0.020, 0.024), {"chest": 0.6, "neck": 0.4}, "necktie")
    tie_pts = [
        (1.502, 0.014, -0.114),
        (1.400, 0.020, -0.156),
        (1.265, 0.022, -0.166),
        (1.215, 0.000, -0.168),
    ]
    t_rows = []
    for tz, tw, ty in tie_pts:
        if tw > 0:
            t_rows.append((m.v((-tw, ty, tz), "chest"), m.v((tw, ty, tz), "chest")))
        else:
            t_rows.append((m.v((0.0, ty, tz), "chest"),))
    for i in range(2):
        l0, r0 = t_rows[i]
        l1, r1 = t_rows[i + 1]
        m.f((l0, l1, r1, r0), "necktie", [(0.2, 0.85 - i * 0.35), (0.2, 0.50 - i * 0.35), (0.8, 0.50 - i * 0.35), (0.8, 0.85 - i * 0.35)], 0, False, 0.78)
    m.f((t_rows[2][0], t_rows[3][0], t_rows[2][1]), "necktie", [(0.2, 0.2), (0.5, 0.05), (0.8, 0.2)], 0, False, 0.78)

    # 5. Tarnished Brass Waistcoat Buttons & Flush Draped Watch Chain (ends tucked into vest pockets!)
    for bz, by in ((1.19, -0.166), (1.12, -0.160), (1.05, -0.155), (0.98, -0.148)):
        m.box((0.0, by, bz), (0.014, 0.010, 0.014), "chest", "brass", mat_idx=1)
    chain = []
    for k in range(7):
        t = k / 6.0
        cx = -0.084 + 0.168 * t
        cz = 1.242 - 0.032 * math.sin(math.pi * t)
        cy = -0.162 + 0.034 * (cx / 0.084) ** 2
        chain.append((cx, cy, cz))
    m.tube(chain, [0.0036] * len(chain), {"spine": 0.25, "chest": 0.75}, "brass", sides=4, mat_idx=1, smooth=False, caps=(True, True))

    # 6. Pleated Weathered Frontier Linen Apron (tied cleanly below waistcoat hem at hip level)
    apron_z = [0.935, 0.675, 0.410]
    apron_w = [0.184, 0.204, 0.220]
    ap_ids = []
    ap_weights = ["hips", {"hips": 0.5, "thigh_L": 0.25, "thigh_R": 0.25}, {"thigh_L": 0.5, "thigh_R": 0.5}]
    for az, aw, wt in zip(apron_z, apron_w, ap_weights):
        row = []
        for c_i in range(7):
            frac = -1.0 + 2.0 * (c_i / 6.0)
            px = frac * aw
            pleat = 0.008 * math.cos(c_i * math.pi)
            py = -0.156 + 0.040 * (frac ** 2) - pleat
            row.append(m.v((px, py, az), wt))
        ap_ids.append(row)
    for r0, r1 in zip(ap_ids, ap_ids[1:]):
        for i in range(6):
            q = (r0[i], r1[i], r1[i + 1], r0[i + 1])
            u0, u1 = i / 6.0, (i + 1) / 6.0
            v0 = 0.36 + 0.60 * ((m.verts[r0[i]].z - 0.41) / 0.525)
            v1 = 0.36 + 0.60 * ((m.verts[r1[i]].z - 0.41) / 0.525)
            m.f(q, "apron_towel", [(u0, v0), (u0, v1), (u1, v1), (u1, v0)], 0, False, 0.76)
    s_bot = [m.v((m.verts[k].x, m.verts[k].y - 0.003, 0.916), "hips") for k in ap_ids[0]]
    s_top = [m.v((m.verts[k].x, m.verts[k].y - 0.003, 0.942), "hips") for k in ap_ids[0]]
    for i in range(6):
        m.f((s_bot[i], s_top[i], s_top[i + 1], s_bot[i + 1]), "apron_towel", [(0.1, 0.55), (0.1, 0.72), (0.9, 0.72), (0.9, 0.55)], 0, False, 0.78)

    # 7. Connected Pelvis/Seat Bridge, Tailored Wool Trousers & Sculpted 1890s Leather Boots
    pelvis_rings = [
        [Vector((math.cos(a) * 0.198, math.sin(a) * 0.128 - 0.006, 0.915)) for a in (math.tau * i / 10 for i in range(10))],
        [Vector((math.cos(a) * 0.194, math.sin(a) * 0.132 - 0.002, 0.840)) for a in (math.tau * i / 10 for i in range(10))],
        [Vector((math.cos(a) * 0.178, math.sin(a) * 0.115 + 0.004, 0.775)) for a in (math.tau * i / 10 for i in range(10))],
    ]
    m.loft(
        pelvis_rings,
        ["hips", {"hips": 0.75, "thigh_L": 0.125, "thigh_R": 0.125}, {"hips": 0.4, "thigh_L": 0.3, "thigh_R": 0.3}],
        "trousers",
        lambda p, i, _j, n: (i / n, (p.z - 0.77) / 0.16),
        mat_idx=0,
        smooth=True,
        closed=True,
        caps=(True, False),
        min_ao=0.70,
    )

    for side, s in (("L", -1), ("R", 1)):
        th = f"thigh_{side}"
        sh = f"shin_{side}"
        ft = f"foot_{side}"
        m.tube(
            [
                (s * 0.118, 0.004, 0.835),
                (s * 0.128, -0.006, 0.660),
                (s * 0.134, -0.018, 0.495),
                (s * 0.138, -0.008, 0.295),
                (s * 0.140, -0.012, 0.168),
                (s * 0.140, -0.014, 0.136),
            ],
            [(0.096, 0.104), (0.088, 0.094), (0.080, 0.084), (0.072, 0.076), (0.074, 0.080), (0.068, 0.074)],
            [th, th, {th: 0.45, sh: 0.55}, sh, sh, {sh: 0.7, ft: 0.3}],
            "trousers",
            sides=8,
            uv_v_range=(0.95, 0.10),
            smooth=True,
            caps=(False, True),
            min_ao=0.72,
        )

        yaw = math.radians(s * -8.0)
        cy_a, sy_a = math.cos(yaw), math.sin(yaw)

        def _boot_pt(lx: float, ly: float, lz: float) -> Vector:
            rx_w = s * 0.140 + lx * cy_a - ly * sy_a
            ry_w = -0.010 + lx * sy_a + ly * cy_a
            return Vector((rx_w, ry_w, lz))

        unit_foot = [
            (0.00, 1.00), (0.78, 0.65), (1.00, -0.05), (0.82, -0.78),
            (0.00, -1.00), (-0.82, -0.78), (-1.00, -0.05), (-0.78, 0.65),
        ]
        boot_upper_specs = [
            (0.150, 0.056, 0.060, 0.064, 0.000),
            (0.102, 0.055, 0.064, 0.078, -0.004),
            (0.062, 0.058, 0.068, 0.145, -0.012),
            (0.036, 0.057, 0.068, 0.196, -0.016),
            (0.018, 0.059, 0.070, 0.204, -0.016),
        ]
        b_rings = []
        for bz, bw, lb, lf, bys in boot_upper_specs:
            ring = []
            for ux, uy in unit_foot:
                ly = bys + (uy * lb if uy >= 0 else uy * lf)
                arch_in = 0.88 if (ux * s < -0.5 and -0.3 < uy < 0.5 and bz < 0.07) else 1.0
                ring.append(_boot_pt(ux * bw * arch_in, ly, bz))
            b_rings.append(ring)

        m.loft(
            b_rings,
            [{sh: 0.35, ft: 0.65}, ft, ft, ft, ft],
            "boots",
            lambda p, i, _j, n: (i / n, 0.16 + 0.78 * ((p.z - 0.018) / 0.135)),
            mat_idx=0,
            smooth=True,
            closed=True,
            caps=(False, False),
            min_ao=0.72,
            out_ref=_boot_pt(0.0, -0.05, 0.06),
        )
        sole_rings = []
        for sz in (0.018, 0.002):
            ring = []
            for ux, uy in unit_foot:
                ly = -0.016 + (uy * 0.073 if uy >= 0 else uy * 0.210)
                ring.append(_boot_pt(ux * 0.062, ly, sz))
            sole_rings.append(ring)
        m.loft(
            sole_rings,
            ft,
            "boots",
            lambda _p, i, _j, n: (i / n, 0.08),
            mat_idx=0,
            smooth=False,
            closed=True,
            caps=(False, True),
            min_ao=0.68,
            out_ref=_boot_pt(0.0, -0.05, 0.01),
        )
        heel_c = _boot_pt(0.0, 0.026, 0.011)
        m.box((heel_c.x, heel_c.y, heel_c.z), (0.098, 0.072, 0.022), ft, "boots", mat_idx=0, uv_rect=(0.1, 0.02, 0.9, 0.14))


def _build_arm_and_palm_loft(
    m: MouthwashingMesh,
    ring_specs: list[tuple[Vector, float, float, float, str | dict[str, float]]],
    v_coords: list[float],
) -> None:
    """Build ONE continuous welded 8-sided mesh from forearm exit -> 3-ring wrist -> sculpted palm."""
    rings = []
    weights = []
    for idx, (center, w_h, t_v, roll, wt) in enumerate(ring_specs):
        p_prev = ring_specs[max(0, idx - 1)][0]
        p_next = ring_specs[min(len(ring_specs) - 1, idx + 1)][0]
        tang = (p_next - p_prev).normalized()
        ref = Vector((0, 0, 1)) if abs(tang.z) < 0.85 else Vector((0, 1, 0))
        side_base = ref.cross(tang).normalized()
        up_base = tang.cross(side_base).normalized()
        cr, sr = math.cos(roll), math.sin(roll)
        u_dir = side_base * cr + up_base * sr
        v_dir = -side_base * sr + up_base * cr
        ring = []
        for k in range(8):
            a = math.tau * k / 8.0
            ring.append(center + u_dir * (math.cos(a) * w_h) + v_dir * (math.sin(a) * t_v))
        rings.append(ring)
        weights.append(wt)
    m.loft(
        rings,
        weights,
        "skin_body",
        lambda _p, i, r_i, n: (0.10 + 0.80 * (i / n), v_coords[min(r_i, len(v_coords) - 1)]),
        mat_idx=0,
        smooth=True,
        closed=True,
        caps=(False, True),
        min_ao=0.80,
        cap_smooth=True,
    )


def _build_arms_hands_and_props(m: MouthwashingMesh) -> None:
    """Natural 49 cm shoulders, welded forearm-wrist-palms, cohesive PSX fingers, real folded striped towel."""
    glass_xy = (-0.052, -0.415)
    for side, s in (("L", -1), ("R", 1)):
        upper = f"upper_arm_{side}"
        fore = f"forearm_{side}"
        hand = f"hand_{side}"
        shld = f"shoulder_{side}"

        # 1. Smoothly graded 6-ring deltoid & rolled shirtsleeve (parallel-transported: zero twist, zero spike!)
        sl_pts = [
            (s * 0.156, -0.010, 1.418),   # tucked deep inside waistcoat
            (s * 0.188, -0.014, 1.406),   # clavicle/shoulder exit under vest strap
            (s * 0.205, -0.024, 1.374),   # rounded deltoid slope
            (s * 0.210, -0.044, 1.322),   # sleeve garter
            (s * 0.213, -0.070, 1.240),   # gentle cloth fold above elbow
            (s * 0.214, -0.096, 1.158),   # elbow joint (exact rig tail!)
        ]
        m.tube(
            sl_pts,
            [0.044, 0.050, 0.052, 0.046, 0.052, 0.046],
            [
                {"chest": 0.78, shld: 0.22},
                {"chest": 0.42, shld: 0.46, upper: 0.12},
                {shld: 0.45, upper: 0.55},
                {shld: 0.12, upper: 0.88},
                {upper: 0.72, fore: 0.28},
                {upper: 0.30, fore: 0.70},
            ],
            "shirt",
            sides=10,
            uv_v_range=(0.12, 0.92),
            smooth=True,
            caps=(False, False),
            min_ao=0.76,
        )
        # Black 1890s sleeve garter + small brass clasp
        m.tube(
            [(s * 0.208, -0.038, 1.334), (s * 0.211, -0.050, 1.306)],
            [0.048, 0.048],
            {shld: 0.12, upper: 0.88},
            "trousers",
            sides=10,
            smooth=False,
            caps=(False, False),
        )
        m.box((s * 0.256, -0.044, 1.320), (0.010, 0.013, 0.016), {shld: 0.12, upper: 0.88}, "brass", mat_idx=1)

        wr_end = Vector((-0.118, -0.336, 1.200)) if side == "L" else Vector((0.122, -0.336, 1.202))
        elbow = Vector((s * 0.214, -0.096, 1.158))
        cuff_mid = elbow.lerp(wr_end, 0.14)
        cuff_end = elbow.lerp(wr_end, 0.28)
        m.tube(
            [elbow, cuff_mid, cuff_end],
            [0.048, 0.054, 0.045],
            [{upper: 0.25, fore: 0.75}, fore, fore],
            "shirt",
            sides=10,
            uv_v_range=(0.25, 0.65),
            smooth=True,
            caps=(False, True),
            min_ao=0.78,
        )

        # 2. ONE CONTINUOUS WELDED MESH: forearm -> 3-ring wrist -> softly tapered rounded palm!
        arm_start = elbow.lerp(wr_end, 0.24)
        if side == "L":
            arm_rings = [
                (arm_start, 0.042, 0.044, 0.08, fore),
                (elbow.lerp(wr_end, 0.58), 0.040, 0.042, 0.06, fore),
                (elbow.lerp(wr_end, 0.87), 0.030, 0.034, 0.02, {fore: 0.85, hand: 0.15}),
                (elbow.lerp(wr_end, 0.94), 0.026, 0.031, 0.00, {fore: 0.68, hand: 0.32}),
                (wr_end, 0.025, 0.030, -0.04, {fore: 0.45, hand: 0.55}),
                (Vector((-0.112, -0.354, 1.202)), 0.024, 0.032, -0.08, {fore: 0.18, hand: 0.82}),
                (Vector((-0.104, -0.378, 1.204)), 0.020, 0.035, -0.10, hand),
                (Vector((-0.098, -0.398, 1.206)), 0.015, 0.034, -0.12, hand),
                (Vector((-0.095, -0.405, 1.206)), 0.011, 0.029, -0.12, hand),
            ]
            _build_arm_and_palm_loft(m, arm_rings, [0.10, 0.24, 0.38, 0.44, 0.49, 0.54, 0.61, 0.68, 0.74])

            # Tightly grouped 4 masculine fingers seated cleanly INSIDE palm knuckles
            l_fingers = [
                ((-0.095, -0.394, 1.230), (-0.090, -0.434, 1.231), (-0.068, -0.459, 1.227), 0.0102),
                ((-0.097, -0.396, 1.215), (-0.091, -0.438, 1.216), (-0.066, -0.462, 1.212), 0.0104),
                ((-0.097, -0.394, 1.200), (-0.091, -0.434, 1.201), (-0.069, -0.459, 1.199), 0.0098),
                ((-0.095, -0.390, 1.187), (-0.089, -0.424, 1.188), (-0.072, -0.446, 1.186), 0.0088),
            ]
            for f0, f1, f2, rad in l_fingers:
                m.tube(
                    [f0, f1, f2],
                    [rad, rad * 0.90, rad * 0.74],
                    hand,
                    "skin_body",
                    sides=5,
                    uv_v_range=(0.74, 0.96),
                    smooth=True,
                    caps=(False, True),
                    min_ao=0.80,
                )
            m.tube(
                [(-0.106, -0.360, 1.212), (-0.092, -0.376, 1.234), (-0.078, -0.386, 1.242)],
                [0.0135, 0.0108, 0.0088],
                hand,
                "skin_body",
                sides=5,
                uv_v_range=(0.62, 0.90),
                smooth=True,
                caps=(True, True),
                min_ao=0.82,
            )
        else:
            # Right hand rests in relaxed ~30 deg pronation (rounded knuckle taper, zero cliff!)
            arm_rings = [
                (arm_start, 0.043, 0.041, -0.20, fore),
                (elbow.lerp(wr_end, 0.58), 0.041, 0.039, -0.28, fore),
                (elbow.lerp(wr_end, 0.86), 0.035, 0.031, -0.36, {fore: 0.84, hand: 0.16}),
                (elbow.lerp(wr_end, 0.94), 0.033, 0.029, -0.42, {fore: 0.66, hand: 0.34}),
                (wr_end, 0.032, 0.028, -0.48, {fore: 0.45, hand: 0.55}),
                (Vector((0.112, -0.354, 1.203)), 0.035, 0.025, -0.54, {fore: 0.18, hand: 0.82}),
                (Vector((0.099, -0.378, 1.204)), 0.037, 0.021, -0.60, hand),
                (Vector((0.089, -0.397, 1.204)), 0.034, 0.016, -0.64, hand),
                (Vector((0.085, -0.404, 1.204)), 0.029, 0.012, -0.64, hand),
            ]
            _build_arm_and_palm_loft(m, arm_rings, [0.10, 0.24, 0.38, 0.44, 0.49, 0.54, 0.61, 0.68, 0.74])

            # Snug touching curled masculine fingers emerging organically from inside the palm ridge
            idx_kn = Vector((0.075, -0.392, 1.215))
            pnk_kn = Vector((0.098, -0.387, 1.195))
            for f_idx, (reach_scale, rad) in enumerate(((0.95, 0.0118), (1.02, 0.0120), (0.96, 0.0112), (0.86, 0.0102))):
                kn = idx_kn.lerp(pnk_kn, f_idx / 3.0)
                mid = kn + Vector((-0.021, -0.034, 0.003)) * reach_scale
                tip = kn + Vector((-0.034, -0.041, -0.013)) * reach_scale
                tip.z = max(tip.z, 1.184)
                m.tube(
                    [kn, mid, tip],
                    [rad, rad * 0.90, rad * 0.76],
                    hand,
                    "skin_body",
                    sides=5,
                    uv_v_range=(0.74, 0.96),
                    smooth=True,
                    caps=(False, True),
                    min_ao=0.80,
                )
            m.tube(
                [(0.094, -0.362, 1.214), (0.072, -0.386, 1.224), (0.048, -0.404, 1.222)],
                [0.0138, 0.0112, 0.0090],
                hand,
                "skin_body",
                sides=5,
                uv_v_range=(0.62, 0.90),
                smooth=True,
                caps=(True, True),
                min_ao=0.82,
            )

    # 3. Clean Empty 8-sided Faceted Saloon Tumbler (prop_L centered at exact anchor (-0.052, -0.415))
    gx, gy = glass_xy
    g_prof = [
        (1.170, 0.034),
        (1.186, 0.036),
        (1.272, 0.041),
        (1.272, 0.036),
        (1.188, 0.031),
    ]
    g_rings = [
        [Vector((gx + math.cos(a) * gr, gy + math.sin(a) * gr, gz)) for a in (math.tau * i / 8 for i in range(8))]
        for gz, gr in g_prof
    ]
    m.loft(
        g_rings,
        "prop_L",
        "glass",
        lambda p, i, _j, n: (i / n, (p.z - 1.170) / 0.104),
        mat_idx=2,
        smooth=False,
        closed=True,
        caps=(True, True),
        min_ao=0.92,
    )

    # 4. Real Soft Folded Striped Frontier Linen Bar Towel Held INSIDE Right Hand (100% prop_R)
    towel_grip_slices = [
        (Vector((0.044, -0.438, 1.206)), 0.011, 0.016),
        (Vector((0.058, -0.418, 1.208)), 0.013, 0.017),
        (Vector((0.072, -0.394, 1.202)), 0.014, 0.017),
        (Vector((0.082, -0.378, 1.192)), 0.011, 0.013),
    ]
    t_rings = []
    for center, hx, hz in towel_grip_slices:
        t_rings.append([
            Vector((center.x - hx, center.y, center.z - hz * 0.85)),
            Vector((center.x, center.y - 0.002, center.z - hz)),
            Vector((center.x + hx, center.y, center.z - hz * 0.85)),
            Vector((center.x + hx * 0.90, center.y, center.z + hz * 0.85)),
            Vector((center.x, center.y + 0.002, center.z + hz)),
            Vector((center.x - hx * 0.90, center.y, center.z + hz * 0.85)),
        ])
    m.loft(
        t_rings,
        "prop_R",
        "apron_towel",
        lambda _p, i, r_i, n: (0.12 + 0.76 * (i / n), 0.45 + 0.45 * (r_i / 3.0)),
        mat_idx=0,
        smooth=True,
        closed=True,
        caps=(True, True),
        min_ao=0.90,
    )

    drape_rows = [
        (1.200, 0.038, 0.082, -0.430, -0.388),
        (1.178, 0.035, 0.084, -0.436, -0.386),
        (1.156, 0.034, 0.086, -0.432, -0.384),
    ]
    front_grid = []
    back_grid = []
    for row_i, (dz, x0, x1, y0, y1) in enumerate(drape_rows):
        f_row = []
        b_row = []
        for col_i in range(5):
            t = col_i / 4.0
            px = x0 + (x1 - x0) * t
            py = y0 + (y1 - y0) * t
            wave = 0.005 * math.sin(t * math.pi * 2.5 + row_i * 0.4)
            hem_arc = -0.004 * math.sin(t * math.pi) if row_i == 2 else 0.0
            thick_n = Vector((0.004, -0.002, 0.0))
            pt_f = Vector((px - wave, py + wave * 0.5, dz + hem_arc))
            f_row.append(m.v(pt_f, "prop_R"))
            b_row.append(m.v(pt_f + thick_n, "prop_R"))
        front_grid.append(f_row)
        back_grid.append(b_row)
    for r_i in range(2):
        va, vb = 0.36 - r_i * 0.14, 0.36 - (r_i + 1) * 0.14
        for c_i in range(4):
            ua, ub = 0.12 + c_i * 0.19, 0.12 + (c_i + 1) * 0.19
            qf = (front_grid[r_i][c_i], front_grid[r_i + 1][c_i], front_grid[r_i + 1][c_i + 1], front_grid[r_i][c_i + 1])
            qb = (back_grid[r_i][c_i + 1], back_grid[r_i + 1][c_i + 1], back_grid[r_i + 1][c_i], back_grid[r_i][c_i])
            m.f(qf, "apron_towel", [(ua, va), (ua, vb), (ub, vb), (ub, va)], 0, True, 0.90, Vector((0.01, -0.41, 1.16)))
            m.f(qb, "apron_towel", [(ub, va), (ub, vb), (ua, vb), (ua, va)], 0, True, 0.86, Vector((0.12, -0.41, 1.16)))

    # Enforce mandatory left-hand tumbler grip clearance & hand bar-cap height floor
    for pt, wt in zip(m.verts, m.weights):
        if wt.get("hand_L", 0.0) > 0.5:
            dx, dy = pt.x - gx, pt.y - gy
            rad = math.hypot(dx, dy)
            if rad < 0.044:
                sc = 0.044 / max(rad, 1e-6)
                pt.x = gx + dx * sc
                pt.y = gy + dy * sc
        if (wt.get("hand_L", 0.0) > 0.2 or wt.get("hand_R", 0.0) > 0.2) and pt.z < 1.174:
            pt.z = 1.174


def main() -> None:
    collection = new_collection("FORM19_SilasVance")
    image = paint_atlas(OUT / "silas_vance_atlas_256.png")
    materials = [
        atlas_material(image, "Silas painted skin cloth hair"),
        atlas_material(image, "Silas antique brass", metal=True),
        atlas_material(image, "Silas bar glass"),
    ]

    builder = MouthwashingMesh()
    _build_head_and_hair(builder)
    _build_torso_garments_and_legs(builder)
    _build_arms_hands_and_props(builder)
    hero_mesh = builder.build_object("SilasVanceSkin", collection, materials)

    rig = humanoid_rig(collection)
    skin(hero_mesh, rig)

    bpy.ops.object.select_all(action="DESELECT")
    hero_mesh.select_set(True)
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    clips = animate(rig)
    manifest = export_character(hero_mesh, rig, OUT / "silas_vance.glb", clips)
    manifest.update(
        atlas_resolution=[256, 256],
        uv_islands={name: list(rect) for name, rect in ISLANDS.items()},
        authoring="FORM 19 x Mouthwashing angular PSX cage + hand-painted gouache 256px Bayer-crunch atlas",
    )
    (OUT / "silas_vance_manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE / "silas_vance.blend"))
    print("SILAS_MOUTHWASHING_MANIFEST", json.dumps(manifest))


if __name__ == "__main__":
    main()
