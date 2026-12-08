"""Build the 1890s Victorian cast-brass desk ashtray (desk_ashtray.glb) in Blender 5.2."""

import math
from pathlib import Path
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from office_blender_look import bake_vertex_ao  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
OUT_GLB = ROOT / "assets/models/office_props_v1/desk_ashtray.glb"
BRASS_TEX = ROOT / "assets/textures/town_v2/surfaces/aged_brass_albedo.png"
IRON_TEX = ROOT / "assets/textures/town_v2/surfaces/cast_iron_albedo.png"

SEGMENTS = 24
NOTCH_ANGLES = (0.28, 0.28 + math.tau / 3.0, 0.28 + 2.0 * math.tau / 3.0)


def _notch_depth(angle: float) -> float:
    """Return radial notch carve amount (0..1) at the three 120-deg rest cradles."""
    best = 0.0
    for center in NOTCH_ANGLES:
        diff = abs(math.atan2(math.sin(angle - center), math.cos(angle - center)))
        width = 0.26
        if diff < width:
            t = 1.0 - diff / width
            best = max(best, t * t * (3.0 - 2.0 * t))
    return best


def _create_material(name: str, tex_path: Path, metallic: float, roughness: float, tint: tuple[float, float, float]):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Roughness"].default_value = roughness
    if tex_path.exists():
        image = bpy.data.images.load(str(tex_path), check_existing=True)
        image.pack()
        tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
        tex.image = image
        tex.interpolation = "Closest"
        mat.node_tree.links.new(tex.outputs["Color"], shader.inputs["Base Color"])
    else:
        shader.inputs["Base Color"].default_value = (*tint, 1.0)
    return mat


def _build_brass_body(mat) -> bpy.types.Object:
    bm = bmesh.new()
    # Lathe profile (radius, z_up, is_rim_crest, notch_weight) from bottom center outward & into concave bowl.
    rings_spec = [
        (0.036, 0.0000, 0.00),   # bottom recessed foot ring outer
        (0.041, 0.0000, 0.00),   # footed pedestal contact base (flush Y=0)
        (0.041, 0.0030, 0.00),   # lower foot plinth step
        (0.035, 0.0062, 0.00),   # pinched Victorian cove waist
        (0.044, 0.0138, 0.00),   # swelling fluted belly
        (0.048, 0.0192, 0.35),   # shoulder under rolled rim
        (0.047, 0.0235, 1.00),   # rolled outer rim crest (carved by 3 U-notches)
        (0.042, 0.0240, 1.00),   # top rim flat land
        (0.037, 0.0218, 0.90),   # inner lip chamfer into bowl
        (0.033, 0.0120, 0.00),   # concave inner wall
        (0.028, 0.0062, 0.00),   # inner ash well floor perimeter
    ]

    ring_verts: list[list[bmesh.types.BMVert]] = []
    for r, z, nw in rings_spec:
        verts = []
        for s in range(SEGMENTS):
            ang = (s / SEGMENTS) * math.tau
            notch = _notch_depth(ang) * nw
            # Subtle scalloped Victorian flute around belly & outer rim shoulder
            flute = 0.0008 * math.cos(ang * 12.0) if (0.010 < z < 0.021) else 0.0
            rad = r + flute - 0.0018 * notch
            z_cur = max(0.0055, z - 0.0074 * notch) if nw > 0.0 else z
            verts.append(bm.verts.new((rad * math.cos(ang), rad * math.sin(ang), z_cur)))
        ring_verts.append(verts)

    # Bottom center recess slightly above y=0 so outer foot ring makes crisp desk contact
    bot_center = bm.verts.new((0.0, 0.0, 0.0008))
    top_center = bm.verts.new((0.0, 0.0, 0.0054))

    for s in range(SEGMENTS):
        s_next = (s + 1) % SEGMENTS
        bm.faces.new((bot_center, ring_verts[0][s_next], ring_verts[0][s]))
        bm.faces.new((top_center, ring_verts[-1][s], ring_verts[-1][s_next]))

    for ri in range(len(ring_verts) - 1):
        a = ring_verts[ri]
        b = ring_verts[ri + 1]
        for s in range(SEGMENTS):
            s_next = (s + 1) % SEGMENTS
            bm.faces.new((a[s], a[s_next], b[s_next], b[s]))

    # Embossed Victorian thumb-lug / handle tab on one side (+X, mid-between two notches)
    lug_ang = 0.28 + math.pi
    lug_dir = Vector((math.cos(lug_ang), math.sin(lug_ang), 0.0))
    lug_tan = Vector((-math.sin(lug_ang), math.cos(lug_ang), 0.0))
    lug_base = lug_dir * 0.044
    lug_rings = [
        (0.000, 0.0155, 0.013, 0.0020),
        (0.011, 0.0175, 0.011, 0.0028),
        (0.016, 0.0195, 0.007, 0.0020),
    ]
    lug_loop_verts = []
    for dist, z_mid, half_w, half_h in lug_rings:
        c = lug_base + lug_dir * dist + Vector((0.0, 0.0, z_mid))
        v0 = bm.verts.new(c - lug_tan * half_w + Vector((0.0, 0.0, half_h)))
        v1 = bm.verts.new(c + lug_tan * half_w + Vector((0.0, 0.0, half_h)))
        v2 = bm.verts.new(c + lug_tan * half_w - Vector((0.0, 0.0, half_h)))
        v3 = bm.verts.new(c - lug_tan * half_w - Vector((0.0, 0.0, half_h)))
        lug_loop_verts.append((v0, v1, v2, v3))

    for li in range(len(lug_loop_verts) - 1):
        p = lug_loop_verts[li]
        q = lug_loop_verts[li + 1]
        for k in range(4):
            kn = (k + 1) % 4
            bm.faces.new((p[k], p[kn], q[kn], q[k]))
    bm.faces.new(lug_loop_verts[-1])
    bm.faces.new(list(reversed(lug_loop_verts[0])))

    uv_layer = bm.loops.layers.uv.new("UVMap")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    for face in bm.faces:
        for loop in face.loops:
            co = loop.vert.co
            u = 0.5 + math.atan2(co.y, co.x) / math.tau
            v = min(1.0, max(0.0, co.z / 0.025 + co.xy.length * 4.0))
            loop[uv_layer].uv = (u, v)

    mesh = bpy.data.meshes.new("BrassBodyMesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("BrassBody", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    bake_vertex_ao(obj)
    return obj


def _build_ash_bed(mat) -> bpy.types.Object:
    bm = bmesh.new()
    ash_segs = 18
    rings = [0.011, 0.022, 0.0315]
    ring_verts = []
    for ri, r in enumerate(rings):
        verts = []
        for s in range(ash_segs):
            ang = (s / ash_segs) * math.tau
            bump = 0.0014 * math.sin(ang * 3.0 + ri * 1.4) + 0.0007 * math.cos(ang * 5.0 - ri)
            z = (0.0102 - ri * 0.0014) + bump
            verts.append(bm.verts.new((r * math.cos(ang), r * math.sin(ang), max(0.0060, z))))
        ring_verts.append(verts)

    center = bm.verts.new((0.0, 0.0, 0.0112))
    for s in range(ash_segs):
        sn = (s + 1) % ash_segs
        bm.faces.new((center, ring_verts[0][s], ring_verts[0][sn]))
    for ri in range(len(ring_verts) - 1):
        a = ring_verts[ri]
        b = ring_verts[ri + 1]
        for s in range(ash_segs):
            sn = (s + 1) % ash_segs
            bm.faces.new((a[s], b[s], b[sn], a[sn]))

    uv_layer = bm.loops.layers.uv.new("UVMap")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    for face in bm.faces:
        for loop in face.loops:
            co = loop.vert.co
            loop[uv_layer].uv = (0.5 + co.x / 0.07, 0.5 + co.y / 0.07)

    mesh = bpy.data.meshes.new("AshBedMesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("AshBed", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    bake_vertex_ao(obj)
    return obj


def main() -> None:
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)

    brass_mat = _create_material("BrassCast1890", BRASS_TEX, 0.72, 0.52, (0.45, 0.34, 0.16))
    ash_mat = _create_material("AshCharBed", IRON_TEX, 0.0, 0.98, (0.28, 0.27, 0.26))

    brass = _build_brass_body(brass_mat)
    ash = _build_ash_bed(ash_mat)

    OUT_GLB.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    brass.select_set(True)
    ash.select_set(True)
    bpy.context.view_layer.objects.active = brass

    valid_props = {p.identifier for p in bpy.ops.export_scene.gltf.get_rna_type().properties}
    kwargs = {
        "filepath": str(OUT_GLB),
        "use_selection": True,
        "export_format": "GLB",
        "export_animations": False,
        "export_apply": True,
    }
    if "export_vertex_color" in valid_props:
        kwargs["export_vertex_color"] = "ACTIVE"
    if "export_all_vertex_colors" in valid_props:
        kwargs["export_all_vertex_colors"] = True

    res = bpy.ops.export_scene.gltf(**kwargs)
    if "FINISHED" not in res:
        raise RuntimeError(f"GLB export failed: {res}")

    tris = len(brass.data.polygons) + len(ash.data.polygons)
    print(f"PASS: Built {OUT_GLB} ({tris} triangles)")


if __name__ == "__main__":
    main()
