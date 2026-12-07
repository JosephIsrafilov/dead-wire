"""Export standalone local-space NPC props with embedded textures and vertex AO."""

import math
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))

from block4_5_npc_props import (
    _build_amos_onion,
    _build_flint_tonic_bottle,
    _build_ruby_faro_cards,
    _finalize_bm_piece,
    _make_uv_prism,
)
from office_blender_look import bake_vertex_ao
from psx_npc_rig_lib import atlas_material

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "assets/models/props/npc"


def build_holstered_prop(metal_material, wood_material):
    """Use the origin at the top of the holster. Model the exposed silhouette."""
    steel_uv = (147 / 256, 2 / 256, 181 / 256, 28 / 256)
    wood_uv = (187 / 256, 2 / 256, 221 / 256, 28 / 256)
    metal = bmesh.new()
    _make_uv_prism(metal, Vector((0, -.006, .010)), Vector((.024, .046, .023)),
                   Euler((0, 0, 0)), steel_uv)
    _make_uv_prism(metal, Vector((0, .018, .026)), Vector((.008, .015, .014)),
                   Euler((.45, 0, 0)), steel_uv)
    frame = _finalize_bm_piece(metal, "Frame and hammer", "hips", metal_material, None)

    grip = bmesh.new()
    rings = []
    for y, z, width, depth in ((.013, .015, .017, .018), (.029, .030, .021, .021),
                                (.046, .044, .026, .030), (.058, .047, .027, .029)):
        ring = []
        for step in range(6):
            angle = step * math.tau / 6
            ring.append(grip.verts.new((
                width * math.cos(angle) / 2,
                y + depth * math.sin(angle) / 2,
                z - depth * math.sin(angle) / 4,
            )))
        rings.append(ring)
    grip.faces.new(list(reversed(rings[0])))
    for lower, upper in zip(rings, rings[1:]):
        for i in range(6):
            j = (i + 1) % 6
            grip.faces.new((lower[i], lower[j], upper[j], upper[i]))
    grip.faces.new(rings[-1])
    handle = _finalize_bm_piece(grip, "Walnut grip", "hips", wood_material, wood_uv)
    return [frame, handle]


def prop_atlas(stem: str):
    image = bpy.data.images.load(str(ROOT / "assets/models/npc" / f"{stem}_atlas_256.png"))
    if stem == "barnaby_flint":
        pixels = np.empty(len(image.pixels), dtype=np.float32)
        image.pixels.foreach_get(pixels)
        rgba = pixels.reshape((256, 256, 4))
        cobalt = rgba[:30, 144:182, :3]
        detail = np.mean(cobalt, axis=2, keepdims=True)
        cobalt[:] = np.clip(np.array([28, 54, 99]) / 255 + (detail - np.median(detail)) * .38, 0, 1)
        image.pixels.foreach_set(pixels)
        image.update()
    image.pack()
    return image


def export_prop(stem: str, filename: str):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()
    atlas = prop_atlas(stem)
    matte = atlas_material(atlas, "PSX prop matte")
    if stem == "barnaby_flint":
        glass = atlas_material(atlas, "PSX prop glass")
        shader = glass.node_tree.nodes.get("Principled BSDF")
        shader.inputs["Roughness"].default_value = .20
        shader.inputs["Metallic"].default_value = .06
        shader.inputs["Specular IOR Level"].default_value = .54
        parts = _build_flint_tonic_bottle(None, None, glass, matte, bottle_center=(0, 0, 0))
    elif stem == "old_amos":
        parts = _build_amos_onion(None, None, matte, center=Vector((0, -.026, .018)))
    elif stem == "ruby_delacroix":
        parts = _build_ruby_faro_cards(None, None, matte, fan_pivot=Vector((0, 0, 0)))
    else:
        metal = atlas_material(atlas, "PSX prop metal", metal=True)
        metal.node_tree.nodes.get("Principled BSDF").inputs["Metallic"].default_value = .72
        parts = build_holstered_prop(metal, matte)

    for part in parts:
        part.vertex_groups.clear()
        part.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1:
        bpy.ops.object.join()
    mesh = bpy.context.object
    mesh.name = filename
    bake_vertex_ao(mesh)
    path = OUTPUT / f"{filename}.glb"
    result = bpy.ops.export_scene.gltf(filepath=str(path), use_selection=True, export_animations=False,
                                      export_format="GLB", export_vertex_color="ACTIVE")
    if "FINISHED" not in result:
        raise RuntimeError(f"Prop export failed: {path}")


def _foundation_material(name, rgba, roughness=.72, metal=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = rgba
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metal
    return mat


def _piece(name, at, size, mat, round_piece=False, angle=(0, 0, 0)):
    if round_piece:
        bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=size[0], depth=size[2], location=at)
    else:
        bpy.ops.mesh.primitive_cube_add(size=1, location=at)
        bpy.context.object.dimensions = size
    mesh = bpy.context.object
    mesh.name = name
    mesh.rotation_euler = angle
    mesh.data.materials.append(mat)
    return mesh


def export_foundation_prop(name):
    """Grip origin sits at the middle of the book spine or lantern bail."""
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()
    leather = _foundation_material("Worn leather", (.068, .039, .027, 1))
    brass = _foundation_material("Tarnished brass", (.39, .257, .09, 1), .52, .72)
    ink = _foundation_material("Dark linen and iron", (.043, .052, .045, 1))
    vellum = _foundation_material("Uncut laid paper", (.56, .46, .31, 1))
    parts = []

    def place(*args, **kw):
        parts.append(_piece(*args, **kw))

    if name == "hank_lantern":
        glass = _foundation_material("Thick lantern glass", (.47, .43, .28, .35), .24)
        glass.surface_render_method = "DITHERED"
        glass.node_tree.nodes.get("Principled BSDF").inputs["Alpha"].default_value = .35
        place("Brass oil fount", (0, 0, -.183), (.058, 0, .046), brass, True)
        place("Globe", (0, 0, -.117), (.038, 0, .096), glass, True)
        place("Vented cap", (0, 0, -.06), (.056, 0, .028), brass, True)
        place("Wick", (0, 0, -.142), (.010, 0, .035), ink, True)
        for i in range(5):
            a = i * math.tau / 5
            place("Protective cage", (.048 * math.cos(a), .048 * math.sin(a), -.116), (.004, 0, .103), brass, True)
        for i in range(9):
            a = i * math.pi / 8
            place("Bail", (.061 * math.cos(a), 0, -.054 + .057 * math.sin(a)),
                  (.0032, 0, .026), brass, True, (0, -a, 0))
    elif name == "sterling_folio":
        # Ledger-board construction: sewn signatures, raised bands and restrained brass furniture.
        # The origin is on the spine near the top third, where the fingers close.
        cover = _foundation_material("Oxblood morocco", (.037, .014, .014, 1), .67)
        bands = _foundation_material("Polished spine bands", (.060, .024, .024, 1), .58)
        hardware = _foundation_material("Dark brass fittings", (.19, .119, .057, 1), .58, .65)
        strap = _foundation_material("Dark keeper strap", (.024, .009, .008, 1), .75)
        w, h, thick = .145, .215, .022
        z = -.048
        place("Cream laid paper", (.072, 0, z), (.133, .014, .204), vellum)
        for y in (-.009, .009):
            board = _piece("Morocco-covered board", (.071, y, z), (w, .004, h), cover)
            bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
            bevel = board.modifiers.new("Rounded board edges", "BEVEL")
            bevel.width, bevel.segments = .0014, 1
            bpy.ops.object.modifier_apply(modifier=bevel.name)
            parts.append(board)
            for end in (-1, 1):
                corner = z + end * (h * .5 - .004)
                place("Brass fore-edge corner", (.137, y * 1.23, corner), (.011, .0014, .005), hardware)
                place("Brass fore-edge return", (.141, y * 1.23, corner - end * .004),
                      (.004, .0014, .009), hardware)
        place("Rounded leather spine", (.003, 0, z), (thick * .48, 0, h), cover, True)
        for band in (-.073, -.024, .025, .073):
            place("Raised sewing band", (.003, 0, z + band), (.0115, 0, .0042), bands, True)
        for y in (-.0115, .0115):
            place("Leather clasp tab", (.131, y, z + .004), (.023, .0018, .013), strap)
        place("Fold over fore edge", (.144, 0, z + .004), (.003, thick, .013), strap)
        place("Small dark brass catch", (.129, -.013, z + .004), (.009, .0013, .011), hardware)
    else:
        w, h, thick = {"matteo_breviary": (.111, .167, .029), "jed_pad": (.085, .145, .012)}[name]
        cover = ink if name == "jed_pad" else leather
        place("Laid edges", (w * .49, 0, -.026), (w * .94, thick, h * .94), vellum)
        for side in (-1, 1):
            board = vellum if name == "jed_pad" and side == -1 else cover
            place("Exposed top sheet" if board == vellum else "Cover board",
                  (w * .49, side * (thick * .5 + .002), -.026), (w, .005, h), board)
        place("Bound spine", (.001, 0, -.026), (.013, thick + .009, h), cover)
        if name == "matteo_breviary":
            for sign in (-1, 1):
                place("Brass cross upright", (w * .57, sign * .020, -.010), (.006, .002, .057), brass)
                place("Brass cross arms", (w * .57, sign * .020, .001), (.035, .002, .007), brass)
        elif name == "jed_pad":
            place("Brass pencil clip", (w * .79, -.015, .026), (.024, .010, .016), brass)
            place("Cedar pencil", (w * .77, -.018, -.020), (.0047, 0, .113), leather, True, (0, .06, 0))
            place("Lead tip", (w * .73, -.018, -.079), (.0032, 0, .012), ink, True, (0, .06, 0))
            for row in range(5):
                place("Graphite rule", (w * .35, -.011, .013 - row * .017), (.038, .001, .0015), ink)
    bpy.ops.object.select_all(action="DESELECT")
    for part in parts:
        part.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    mesh = bpy.context.object
    mesh.name = name
    bpy.context.scene.cursor.location = (0, 0, 0)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    triangles = mesh.modifiers.new("Triangulate PSX prop", "TRIANGULATE")
    bpy.ops.object.modifier_apply(modifier=triangles.name)
    bake_vertex_ao(mesh)
    path = OUTPUT / f"prop_{name}.glb"
    result = bpy.ops.export_scene.gltf(filepath=str(path), use_selection=True, export_animations=False,
                                      export_format="GLB", export_vertex_color="ACTIVE")
    if "FINISHED" not in result:
        raise RuntimeError(f"Prop export failed: {path}")


if __name__ == "__main__":
    OUTPUT.mkdir(parents=True, exist_ok=True)
    if "--sterling-folio" in sys.argv:
        export_foundation_prop("sterling_folio")
        sys.exit(0)
    if "--foundation" in sys.argv:
        for name in ("matteo_breviary", "jed_pad", "hank_lantern", "sterling_folio"):
            export_foundation_prop(name)
        sys.exit(0)
    for npc, prop in (
        ("barnaby_flint", "prop_flint_tonic"),
        ("old_amos", "prop_amos_onion"),
        ("sheriff_boone", "prop_boone_revolver"),
        ("ruby_delacroix", "prop_ruby_cards"),
    ):
        export_prop(npc, prop)
