"""Sculpted, UV-mapped 1890s signature props sharing each NPC's reserved atlas strip."""
import math

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector


def _palm_grip_frame(body: bpy.types.Object, rig: bpy.types.Object, side: str) -> tuple[Vector, Vector]:
    """Find the posed inner-palm grip center and finger-to-tip axis directly on the rest mesh."""
    sign = -1.0 if side == "L" else 1.0
    hand_b = rig.data.bones[f"hand_{side}"]
    wrist = hand_b.head_local.copy()
    tip = hand_b.tail_local.copy()
    axis = (tip - wrist).normalized()

    g = body.vertex_groups.get(f"hand_{side}")
    pts = []
    if g is not None:
        g_idx = g.index
        for v in body.data.vertices:
            w = next((gr.weight for gr in v.groups if gr.group == g_idx), 0.0)
            if w > 0.55 and (v.co - wrist).dot(axis) > 0.015:
                pts.append(v.co.copy())
    if len(pts) >= 6:
        palm = sum(pts, Vector()) / len(pts)
        # Step slightly inward toward the curled palm pocket (-X on R arm, +X on L arm) & slightly forward (-Y)
        pocket = palm + Vector((-sign * 0.022, -0.014, 0.004))
    else:
        pocket = wrist.lerp(tip, 0.52) + Vector((-sign * 0.020, -0.014, 0.0))
    return pocket, axis


def _finalize_bm_piece(
    bm: bmesh.types.BMesh,
    name: str,
    bone: str,
    mat: bpy.types.Material,
    uv_rect: tuple[float, float, float, float] | None = None,
    mat_faces: list[int] | None = None,
    alt_rect: tuple[float, float, float, float] | None = None,
    recalc: bool = True,
) -> bpy.types.Object:
    """Triangulate, crease, UV-map into the reserved atlas strip, and weight cleanly."""
    bmesh.ops.triangulate(bm, faces=list(bm.faces))
    if recalc:
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    for e in bm.edges:
        e.smooth = False
    for f in bm.faces:
        f.smooth = False

    mesh = bpy.data.meshes.new(f"{name}_Mesh")
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    uv_layer = mesh.uv_layers.new(name="UVMap")

    # Preserve existing planar/per-face UVs if uv_rect is None (custom painted UV helper sets them).
    if uv_rect is not None:
        u0, v0, u1, v1 = uv_rect
        pts = [v.co for v in mesh.vertices]
        xs = [p.x for p in pts] or [0.0]
        zs = [p.z for p in pts] or [0.0]
        x0, x1 = min(xs), max(xs)
        z0, z1 = min(zs), max(zs)
        dx = max(x1 - x0, 1e-4)
        dz = max(z1 - z0, 1e-4)
        alt_set = set(mat_faces or [])
        for f in mesh.polygons:
            rect = alt_rect if (alt_rect is not None and f.index in alt_set) else uv_rect
            ru0, rv0, ru1, rv1 = rect
            for li in f.loop_indices:
                co = mesh.vertices[mesh.loops[li].vertex_index].co
                tu = (co.x - x0) / dx
                tv = (co.z - z0) / dz
                uv_layer.data[li].uv = (ru0 + tu * (ru1 - ru0), rv0 + tv * (rv1 - rv0))

    mesh.materials.clear()
    mesh.materials.append(mat)
    obj.vertex_groups.new(name=bone).add(list(range(len(mesh.vertices))), 1.0, "REPLACE")
    return obj


def _make_uv_prism(
    bm: bmesh.types.BMesh,
    center: Vector,
    size: Vector,
    euler: Euler,
    uv_rect: tuple[float, float, float, float],
    back_rect: tuple[float, float, float, float] | None = None,
) -> None:
    """Create a sharp faceted prism with exact front/back planar UV mapping."""
    hx, hy, hz = size.x * 0.5, size.y * 0.5, size.z * 0.5
    rot = euler.to_matrix()
    local_corners = [
        Vector((-hx, -hy, -hz)),  # 0: front bottom left (-Y is viewer/front)
        Vector((+hx, -hy, -hz)),  # 1: front bottom right
        Vector((+hx, -hy, +hz)),  # 2: front top right
        Vector((-hx, -hy, +hz)),  # 3: front top left
        Vector((-hx, +hy, -hz)),  # 4: back bottom left (+Y is back)
        Vector((+hx, +hy, -hz)),  # 5: back bottom right
        Vector((+hx, +hy, +hz)),  # 6: back top right
        Vector((-hx, +hy, +hz)),  # 7: back top left
    ]
    verts = [bm.verts.new(center + rot @ p) for p in local_corners]
    uv_lay = bm.loops.layers.uv.verify()

    # Quad indices ordered CCW from outside
    quads = [
        ((0, 1, 2, 3), uv_rect),                # -Y front
        ((5, 4, 7, 6), back_rect or uv_rect),   # +Y back
        ((4, 0, 3, 7), back_rect or uv_rect),   # -X side
        ((1, 5, 6, 2), back_rect or uv_rect),   # +X side
        ((3, 2, 6, 7), back_rect or uv_rect),   # +Z top
        ((4, 5, 1, 0), back_rect or uv_rect),   # -Z bottom
    ]
    corners_uv = [(0.05, 0.05), (0.95, 0.05), (0.95, 0.95), (0.05, 0.95)]
    for idxs, (u0, v0, u1, v1) in quads:
        face = bm.faces.new([verts[i] for i in idxs])
        for loop, (su, sv) in zip(face.loops, corners_uv):
            loop[uv_lay].uv = (u0 + su * (u1 - u0), v0 + sv * (v1 - v0))


def _build_amos_onion(body: bpy.types.Object, rig: bpy.types.Object, matte: bpy.types.Material,
                      center: Vector | None = None) -> list[bpy.types.Object]:
    """Faceted raw 1890s golden-amber onion with crisp cream bitten facet & olive shoot in hand_R."""
    if center is None:
        center, _ = _palm_grip_frame(body, rig, "R")
    rot = Euler((0.18, -0.25, 0.35), "XYZ").to_matrix()

    bm = bmesh.new()
    uv_lay = bm.loops.layers.uv.verify()

    # 8-sided tapered bulb flattened on front-inner bite quadrant (-X, -Y)
    segs = 8
    rings_spec = [
        (-0.036, 0.008),
        (-0.025, 0.028),
        (-0.004, 0.041),
        (+0.017, 0.036),
        (+0.032, 0.017),
        (+0.042, 0.007),
    ]
    ring_verts = []
    ring_bitten = []
    for z_off, rad in rings_spec:
        rv = []
        rb = []
        for s in range(segs):
            ang = math.tau * s / segs
            lx = math.cos(ang) * rad
            ly = math.sin(ang) * rad
            # Flatten a crisp bitten notch on the facing -Y/-X side (angles ~190..290 deg)
            is_bite = (-0.018 <= z_off <= +0.024) and (ly < -0.25 * rad) and (lx < 0.45 * rad)
            if is_bite:
                # Recessed planar bite facet facing (-0.35, -0.94, 0)
                depth = min(ly, -0.45 * rad)
                ly = -0.48 * rad
                lx *= 0.86
            rv.append(bm.verts.new(center + rot @ Vector((lx, ly, z_off))))
            rb.append(is_bite)
        ring_verts.append(rv)
        ring_bitten.append(rb)

    # Swatch bands in atlas [0..1] (256px width: amber skin 145..195, cut cream 197..233, sprout 235..254)
    u_skin = (147 / 256.0, 2 / 256.0, 193 / 256.0, 28 / 256.0)
    u_cut = (199 / 256.0, 2 / 256.0, 231 / 256.0, 28 / 256.0)
    u_sprout = (237 / 256.0, 2 / 256.0, 253 / 256.0, 28 / 256.0)

    def _map_quad(face, rect, is_cut=False):
        u0, v0, u1, v1 = rect
        for loop in face.loops:
            local = rot.inverted() @ (loop.vert.co - center)
            if is_cut:
                tu = min(1.0, max(0.0, (local.x + 0.036) / 0.072))
                tv = min(1.0, max(0.0, (local.z + 0.025) / 0.052))
            else:
                ang = (math.atan2(local.y, local.x) + math.pi) / math.tau
                tu = ang
                tv = min(1.0, max(0.0, (local.z + 0.038) / 0.082))
            loop[uv_lay].uv = (u0 + tu * (u1 - u0), v0 + tv * (v1 - v0))

    for ri in range(len(ring_verts) - 1):
        r0, r1 = ring_verts[ri], ring_verts[ri + 1]
        b0, b1 = ring_bitten[ri], ring_bitten[ri + 1]
        for s in range(segs):
            sn = (s + 1) % segs
            face = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            cut_face = (b0[s] and b0[sn]) or (b1[s] and b1[sn])
            _map_quad(face, u_cut if cut_face else u_skin, is_cut=cut_face)

    bot_v = bm.verts.new(center + rot @ Vector((0.0, 0.0, -0.042)))
    top_v = bm.verts.new(center + rot @ Vector((0.0, 0.0, +0.056)))
    for s in range(segs):
        sn = (s + 1) % segs
        f_bot = bm.faces.new((ring_verts[0][sn], ring_verts[0][s], bot_v))
        _map_quad(f_bot, u_sprout)
        f_top = bm.faces.new((ring_verts[-1][s], ring_verts[-1][sn], top_v))
        _map_quad(f_top, u_sprout)

    # Small dry green sprout shoot emerging cleanly from neck
    sprout_pts = [
        (-0.004, -0.004, 0.040), (0.004, -0.004, 0.040), (0.004, 0.004, 0.040), (-0.004, 0.004, 0.040),
        (-0.002, -0.005, 0.062), (0.005, -0.005, 0.062), (0.005, 0.001, 0.062), (-0.002, 0.001, 0.062),
    ]
    svs = [bm.verts.new(center + rot @ Vector(p)) for p in sprout_pts]
    for q in ((0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 6, 7)):
        sf = bm.faces.new([svs[i] for i in q])
        _map_quad(sf, u_sprout)

    obj = _finalize_bm_piece(bm, "Amos_Onion", "prop_R", matte, uv_rect=None)
    return [obj]


def _build_flint_tonic_bottle(
    body: bpy.types.Object,
    rig: bpy.types.Object,
    glass_mat: bpy.types.Material,
    matte: bpy.types.Material,
    bottle_center: tuple[float, float, float] | None = None,
) -> list[bpy.types.Object]:
    """Octagonal 1890s cobalt patent-medicine bottle seated snugly in hand_R cylindrical wrap."""
    if bottle_center is not None:
        center = Vector(bottle_center)
    else:
        hand_b = rig.data.bones["hand_R"]
        wrist = hand_b.head_local.copy()
        tip = hand_b.tail_local.copy()
        axis = (tip - wrist).normalized()
        g = body.vertex_groups.get("hand_R")
        pts = []
        if g is not None:
            g_idx = g.index
            for v in body.data.vertices:
                w = next((gr.weight for gr in v.groups if gr.group == g_idx), 0.0)
                if w > 0.55 and (v.co - wrist).dot(axis) > 0.015:
                    pts.append(v.co.copy())
        palm = sum(pts, Vector()) / len(pts) if len(pts) >= 6 else wrist.lerp(tip, 0.55)
        center = palm + Vector((-0.018, -0.012, 0.032))
    rot = Euler((0.0, 0.0, 0.04), "XYZ").to_matrix()

    u_cobalt = (147 / 256.0, 2 / 256.0, 180 / 256.0, 28 / 256.0)
    u_label = (185 / 256.0, 2 / 256.0, 216 / 256.0, 28 / 256.0)
    u_cork = (220 / 256.0, 2 / 256.0, 234 / 256.0, 28 / 256.0)

    # 1. Cobalt glass flask matching R_bottle=0.025 so wrapped fingers sit just outside the glass wall
    bm_g = bmesh.new()
    uv_g = bm_g.loops.layers.uv.verify()
    segs = 8
    profile = [
        (-0.068, 0.025, 0.022),
        (-0.062, 0.026, 0.023),
        (+0.052, 0.026, 0.023),
        (+0.072, 0.014, 0.013),
        (+0.095, 0.012, 0.012),
        (+0.100, 0.016, 0.016),
        (+0.106, 0.012, 0.012),
    ]
    rings = []
    for z_off, rx, ry in profile:
        rv = []
        for s in range(segs):
            ang = math.tau * s / segs + math.pi / 8.0
            rv.append(bm_g.verts.new(center + rot @ Vector((math.cos(ang) * rx, math.sin(ang) * ry, z_off))))
        rings.append(rv)

    def _map_cobalt(face):
        u0, v0, u1, v1 = u_cobalt
        for loop in face.loops:
            local = rot.inverted() @ (loop.vert.co - center)
            tu = (math.atan2(local.y, local.x) + math.pi) / math.tau
            tv = min(1.0, max(0.0, (local.z + 0.070) / 0.178))
            loop[uv_g].uv = (u0 + tu * (u1 - u0), v0 + tv * (v1 - v0))

    for ri in range(len(rings) - 1):
        r0, r1 = rings[ri], rings[ri + 1]
        for s in range(segs):
            sn = (s + 1) % segs
            _map_cobalt(bm_g.faces.new((r0[s], r0[sn], r1[sn], r1[s])))
    c_bot = bm_g.verts.new(center + rot @ Vector((0.0, 0.0, -0.070)))
    c_top = bm_g.verts.new(center + rot @ Vector((0.0, 0.0, +0.102)))
    for s in range(segs):
        sn = (s + 1) % segs
        _map_cobalt(bm_g.faces.new((rings[0][sn], rings[0][s], c_bot)))
        _map_cobalt(bm_g.faces.new((rings[-1][s], rings[-1][sn], c_top)))

    glass_obj = _finalize_bm_piece(bm_g, "Flint_TonicBottle", "prop_R", glass_mat, uv_rect=None)

    # 2. Matte front parchment label (cleanly above wrapped fingers) + tapered stopper cork
    bm_m = bmesh.new()
    label_rot = Euler((0.0, 0.0, 0.04), "XYZ")
    _make_uv_prism(
        bm_m,
        center + rot @ Vector((0.0, -0.0235, +0.016)),
        Vector((0.040, 0.0030, 0.062)),
        label_rot,
        u_label,
        u_label,
    )
    _make_uv_prism(
        bm_m,
        center + rot @ Vector((0.0, 0.0, +0.114)),
        Vector((0.018, 0.018, 0.022)),
        label_rot,
        u_cork,
        u_cork,
    )
    label_obj = _finalize_bm_piece(bm_m, "Flint_TonicLabelCork", "prop_R", matte, uv_rect=None)
    return [glass_obj, label_obj]


def _build_boone_revolver(rig: bpy.types.Object, metal_mat: bpy.types.Material, matte: bpy.types.Material) -> list[bpy.types.Object]:
    """1890s Colt SAA Peacemaker seated proudly in Boone's -X right-hip leather holster."""
    # Outer hip/holster wall sits at x=-0.273..-0.290, z=0.80..0.90; seat pocket at x=-0.282, y=-0.130, z=0.848.
    pocket = Vector((-0.282, -0.130, 0.848))
    holster_rot = Euler((math.radians(-16.0), math.radians(12.0), math.radians(16.0)), "XYZ").to_matrix()

    u_steel = (147 / 256.0, 2 / 256.0, 181 / 256.0, 28 / 256.0)
    u_walnut = (187 / 256.0, 2 / 256.0, 221 / 256.0, 28 / 256.0)
    u_brass = (227 / 256.0, 2 / 256.0, 253 / 256.0, 28 / 256.0)

    def _add_cyl(bm, uv_l, local_c, rad_x, rad_y, depth, segs, rect, extra_euler=Euler()):
        r_mat = holster_rot @ extra_euler.to_matrix()
        ctr = pocket + holster_rot @ local_c
        bot_v, top_v = [], []
        for s in range(segs):
            a = math.tau * s / segs
            bot_v.append(bm.verts.new(ctr + r_mat @ Vector((math.cos(a) * rad_x, math.sin(a) * rad_y, -depth * 0.5))))
            top_v.append(bm.verts.new(ctr + r_mat @ Vector((math.cos(a) * rad_x, math.sin(a) * rad_y, +depth * 0.5))))
        u0, v0, u1, v1 = rect
        def _uv(f):
            for l in f.loops:
                q = r_mat.inverted() @ (l.vert.co - ctr)
                tu = (math.atan2(q.y, q.x) + math.pi) / math.tau
                tv = min(1.0, max(0.0, (q.z + depth * 0.5) / max(depth, 1e-4)))
                l[uv_l].uv = (u0 + tu * (u1 - u0), v0 + tv * (v1 - v0))
        for s in range(segs):
            sn = (s + 1) % segs
            _uv(bm.faces.new((bot_v[s], bot_v[sn], top_v[sn], top_v[s])))
        _uv(bm.faces.new(list(reversed(bot_v))))
        _uv(bm.faces.new(top_v))

    # 1. Bold PSX blued-steel fluted cylinder + frame/recoil shield/hammer + brass backstrap/guard
    bm_metal = bmesh.new()
    uv_m = bm_metal.loops.layers.uv.verify()
    _add_cyl(bm_metal, uv_m, Vector((0.0, 0.0, -0.024)), 0.023, 0.023, 0.048, 8, u_steel)
    # Barrel stub entering holster pouch cleanly
    _add_cyl(bm_metal, uv_m, Vector((0.0, -0.004, -0.072)), 0.011, 0.012, 0.056, 6, u_steel)
    # Frame + recoil shield + spur hammer peeking cleanly above holster mouth
    base_e = holster_rot.to_euler()
    _make_uv_prism(bm_metal, pocket + holster_rot @ Vector((0.0, +0.004, +0.010)), Vector((0.027, 0.050, 0.040)), base_e, u_steel, u_steel)
    _make_uv_prism(
        bm_metal,
        pocket + holster_rot @ Vector((0.0, +0.031, +0.036)),
        Vector((0.010, 0.020, 0.020)),
        (holster_rot @ Euler((0.45, 0.0, 0.0), "XYZ").to_matrix()).to_euler(),
        u_steel,
        u_steel,
    )
    # Brass trigger guard & curved backstrap spine
    _make_uv_prism(bm_metal, pocket + holster_rot @ Vector((0.0, -0.014, +0.016)), Vector((0.016, 0.022, 0.032)), base_e, u_brass, u_brass)
    _make_uv_prism(
        bm_metal,
        pocket + holster_rot @ Vector((0.0, +0.040, +0.052)),
        Vector((0.020, 0.011, 0.082)),
        (holster_rot @ Euler((math.radians(-38.0), 0.0, 0.0), "XYZ").to_matrix()).to_euler(),
        u_brass,
        u_brass,
    )
    metal_obj = _finalize_bm_piece(bm_metal, "Boone_Revolver", "hips", metal_mat, uv_rect=None)

    # 2. Classic 1873 SAA swept walnut plow-handle grip protruding back-up above leather holster mouth
    bm_w = bmesh.new()
    grip_rot = holster_rot @ Euler((math.radians(-40.0), 0.0, 0.0), "XYZ").to_matrix()
    _make_uv_prism(bm_w, pocket + holster_rot @ Vector((0.0, +0.028, +0.060)), Vector((0.030, 0.036, 0.084)), grip_rot.to_euler(), u_walnut, u_walnut)
    # Flared butt pommel
    _make_uv_prism(bm_w, pocket + holster_rot @ Vector((0.0, +0.054, +0.090)), Vector((0.032, 0.042, 0.024)), grip_rot.to_euler(), u_walnut, u_walnut)
    wood_obj = _finalize_bm_piece(bm_w, "Boone_RevolverGrip", "hips", matte, uv_rect=None)
    return [metal_obj, wood_obj]


def _build_ruby_faro_cards(body: bpy.types.Object, rig: bpy.types.Object, matte: bpy.types.Material,
                           fan_pivot: Vector | None = None) -> list[bpy.types.Object]:
    """Fan of 3 square-cornered 1890s Russell & Morgan 'Squared Faro #366' cards in hand_L."""
    if fan_pivot is None:
        pocket, _ = _palm_grip_frame(body, rig, "L")
        fan_pivot = pocket + Vector((0.010, -0.016, +0.010))
    # Orient normal roughly toward (-0.42, -0.88, +0.20) so both player & side angles read pips & crimson lattice backs
    base_rot = Euler((math.radians(14.0), math.radians(-18.0), math.radians(24.0)), "XYZ").to_matrix()

    u_face = (146 / 256.0, 2 / 256.0, 204 / 256.0, 28 / 256.0)
    u_back = (208 / 256.0, 2 / 256.0, 253 / 256.0, 28 / 256.0)

    bm = bmesh.new()
    card_w, card_t, card_h = 0.062, 0.0018, 0.088
    for idx, fan_deg in enumerate((-17.0, 0.0, +17.0)):
        card_rot = base_rot @ Euler((0.0, math.radians(fan_deg), 0.0), "XYZ").to_matrix()
        local_center = Vector((0.0, -0.0022 * idx, card_h * 0.44))
        _make_uv_prism(
            bm,
            fan_pivot + card_rot @ local_center,
            Vector((card_w, card_t, card_h)),
            card_rot.to_euler(),
            u_face,
            u_back,
        )

    cards_obj = _finalize_bm_piece(bm, "Ruby_FaroCards", "prop_L", matte, uv_rect=None)
    return [cards_obj]


def attach_props(
    body: bpy.types.Object,
    rig: bpy.types.Object,
    npc_id: str,
    image: bpy.types.Image,
    bottle_center: tuple[float, float, float] | None = None,
) -> None:
    """Attach sculpted 1890s props cleanly to each character's rest pose & atlas strip."""
    if npc_id not in ("amos", "flint", "boone", "ruby"):
        return
    matte = body.data.materials[0]
    pieces: list[bpy.types.Object] = []

    if npc_id == "amos":
        pieces.extend(_build_amos_onion(body, rig, matte))
    elif npc_id == "flint":
        glass_mat = matte.copy()
        glass_mat.name = "PSX prop glass"
        shader = next(n for n in glass_mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        shader.inputs["Roughness"].default_value = 0.20
        shader.inputs["Metallic"].default_value = 0.06
        shader.inputs["Specular IOR Level"].default_value = 0.54
        pieces.extend(_build_flint_tonic_bottle(body, rig, glass_mat, matte, bottle_center=bottle_center))
    elif npc_id == "boone":
        metal_mat = matte.copy()
        metal_mat.name = "PSX prop metal"
        shader = next(n for n in metal_mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        shader.inputs["Roughness"].default_value = 0.36
        shader.inputs["Metallic"].default_value = 0.72
        shader.inputs["Specular IOR Level"].default_value = 0.35
        pieces.extend(_build_boone_revolver(rig, metal_mat, matte))
    else:
        pieces.extend(_build_ruby_faro_cards(body, rig, matte))

    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True)
    for obj in pieces:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.join()
