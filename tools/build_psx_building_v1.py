"""Tripo 2K Architecture GLB -> FORM 19 PSX Building Converter (v1).

Converts a raw Tripo 2K building GLB into a cohesive PSX-graded Godot GLB
matching the visual language of FORM 19's Tripo PSX v3 characters:
  - Controlled decimation + crisp 44 deg edge split (clean silhouette + faceted craft)
  - 512x512 box-downsampled + 4x4 Bayer-dithered basecolor in muted 1890 Colorado palette
  - 512x512 subtle normal map + matte roughness (0.88-0.94, zero plastic specular)
  - BVHTree Vertex Color AO + bottom 0.45 m ground-contact grime (clamped against black-crush)

Usage:
  blender -b -P tools/build_psx_building_v1.py -- \
    --input .dream-loop/hargrove_tripo_pilot/hargrove_tripo_raw.glb \
    --output assets/models/town/hargrove_house_tripo_pilot.glb \
    --yaw-deg 90 --scale 8.9 --offset 0.625 2.35 -0.056 --target-tris 4500
"""
import argparse
import math
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

BAYER_4X4 = (
    np.array(
        [
            [0, 8, 2, 10],
            [12, 4, 14, 6],
            [3, 11, 1, 9],
            [15, 7, 13, 5],
        ],
        dtype=np.float32,
    )
    / 16.0
    - 0.5
)


def parse_args() -> argparse.Namespace:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--input", required=True)
    p.add_argument("--output", required=True)
    p.add_argument("--yaw-deg", type=float, default=90.0)
    p.add_argument("--scale", type=float, default=8.9)
    p.add_argument("--offset", type=float, nargs=3, default=[0.0, 0.0, 0.0])
    p.add_argument("--target-tris", type=int, default=4500)
    p.add_argument("--tex-size", type=int, default=512)
    p.add_argument("--desat", type=float, default=0.30)
    p.add_argument("--green-tame", type=float, default=0.32)
    p.add_argument("--value-scale", type=float, default=0.86)
    p.add_argument("--bayer-levels", type=int, default=28)
    p.add_argument("--normal-strength", type=float, default=1.15)
    p.add_argument("--no-synth-normal", action="store_true")
    p.add_argument("--sharp", type=float, default=1.0)
    p.add_argument("--canopy-sign", type=str, default="")
    p.add_argument("--seed", type=int, default=1890)
    return p.parse_args(argv)


def _image_to_np(img: bpy.types.Image) -> np.ndarray:
    orig_cs = img.colorspace_settings.name
    img.colorspace_settings.name = "Non-Color"
    w, h = img.size[0], img.size[1]
    buf = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(buf)
    img.colorspace_settings.name = orig_cs
    return buf.reshape((h, w, 4))


def _box_downsample(arr: np.ndarray, out_size: int) -> np.ndarray:
    h, w, c = arr.shape
    if h == out_size and w == out_size:
        return arr.copy()
    if h % out_size == 0 and w % out_size == 0:
        fh = h // out_size
        fw = w // out_size
        return arr.reshape(out_size, fh, out_size, fw, c).mean(axis=(1, 3))
    ys = (np.arange(out_size) * h / out_size).astype(int)
    xs = (np.arange(out_size) * w / out_size).astype(int)
    return arr[np.ix_(ys, xs)]


def _grade_basecolor(
    rgba_2k: np.ndarray,
    tex_size: int,
    desat: float,
    green_tame: float,
    value_scale: float,
    bayer_levels: int,
    seed: int,
    sharp_amount: float = 1.0,
) -> np.ndarray:
    rgb = rgba_2k[..., :3].astype(np.float32)

    if sharp_amount > 0.0:
        pad = np.pad(rgb, ((1, 1), (1, 1), (0, 0)), mode="edge")
        blur1 = (
            pad[:-2, :-2] + pad[:-2, 1:-1] + pad[:-2, 2:]
            + pad[1:-1, :-2] + pad[1:-1, 1:-1] + pad[1:-1, 2:]
            + pad[2:, :-2] + pad[2:, 1:-1] + pad[2:, 2:]
        ) / 9.0
        pad2 = np.pad(blur1, ((1, 1), (1, 1), (0, 0)), mode="edge")
        blur2 = (
            pad2[:-2, :-2] + pad2[:-2, 1:-1] + pad2[:-2, 2:]
            + pad2[1:-1, :-2] + pad2[1:-1, 1:-1] + pad2[1:-1, 2:]
            + pad2[2:, :-2] + pad2[2:, 1:-1] + pad2[2:, 2:]
        ) / 9.0
        sharp = np.clip(
            rgb + sharp_amount * (0.45 * (rgb - blur1) + 0.25 * (rgb - blur2)),
            0.0,
            1.0,
        )
    else:
        sharp = rgb

    small = _box_downsample(sharp, tex_size)

    # Tame overly minty/pastel greens into dusty 1890 Colorado mineral sage
    r, g, b = small[..., 0], small[..., 1], small[..., 2]
    green_excess = np.clip(g - np.maximum(r, b), 0.0, 1.0)
    g = g - green_excess * green_tame
    # Slight warm mineral nudge on greenish surfaces so wood feels sun-aged
    r = np.clip(r + green_excess * (green_tame * 0.22), 0.0, 1.0)
    b = np.clip(b - green_excess * (green_tame * 0.12), 0.0, 1.0)
    graded = np.stack([r, g, b], axis=-1)

    # Muted frontier desaturation + warm ochre paper bias (matches Silas/NPC palette)
    lum = (0.299 * graded[..., 0] + 0.587 * graded[..., 1] + 0.114 * graded[..., 2])[..., None]
    graded = graded * (1.0 - desat) + lum * desat
    graded = graded * np.array([0.99, 0.95, 0.89], dtype=np.float32)[None, None, :]
    graded = np.power(np.clip(graded * value_scale, 0.0, 1.0), 0.96)

    # Optional organic paint grain + 4x4 ordered Bayer PSX quantization (0 = let screen psx_grade handle it)
    if bayer_levels > 0:
        rng = np.random.default_rng(seed)
        graded = np.clip(graded + rng.normal(0.0, 0.009, graded.shape).astype(np.float32), 0.0, 1.0)
        bayer = np.tile(BAYER_4X4, (tex_size // 4 + 1, tex_size // 4 + 1))[:tex_size, :tex_size][..., None]
        levels = max(8, bayer_levels)
        quant = np.floor(np.clip(graded + bayer / levels, 0.0, 1.0) * (levels - 1) + 0.5) / (levels - 1)
    else:
        quant = graded

    out = np.ones((tex_size, tex_size, 4), dtype=np.float32)
    out[..., :3] = np.clip(quant, 0.0, 1.0)
    return out


def _synthesize_normal_from_albedo(rgba: np.ndarray, strength: float = 2.6) -> np.ndarray:
    """Build a crisp tangent-space normal map from basecolor luminance when source GLB lacks one."""
    lum = (
        0.299 * rgba[..., 0] + 0.587 * rgba[..., 1] + 0.114 * rgba[..., 2]
    ).astype(np.float32)
    p = np.pad(lum, ((1, 1), (1, 1)), mode="edge")
    gx = (
        -p[:-2, :-2] + p[:-2, 2:]
        - 2.0 * p[1:-1, :-2] + 2.0 * p[1:-1, 2:]
        - p[2:, :-2] + p[2:, 2:]
    ) * strength
    gy = (
        -p[:-2, :-2] - 2.0 * p[:-2, 1:-1] - p[:-2, 2:]
        + p[2:, :-2] + 2.0 * p[2:, 1:-1] + p[2:, 2:]
    ) * strength
    nz = np.ones_like(gx, dtype=np.float32)
    inv_len = 1.0 / np.sqrt(gx * gx + gy * gy + nz * nz + 1e-8)
    nx = -gx * inv_len
    ny = -gy * inv_len
    nz = nz * inv_len
    out = np.ones((lum.shape[0], lum.shape[1], 4), dtype=np.float32)
    out[..., 0] = np.clip(nx * 0.5 + 0.5, 0.0, 1.0)
    out[..., 1] = np.clip(ny * 0.5 + 0.5, 0.0, 1.0)
    out[..., 2] = np.clip(nz * 0.5 + 0.5, 0.0, 1.0)
    return out


def _np_to_image(name: str, rgba: np.ndarray, colorspace: str) -> bpy.types.Image:
    h, w, _ = rgba.shape
    img = bpy.data.images.new(name, width=w, height=h, alpha=False, float_buffer=False)
    img.colorspace_settings.name = "Non-Color"
    img.pixels.foreach_set(rgba.ravel())
    img.pack()
    img.colorspace_settings.name = colorspace
    return img


def _bake_building_vertex_ao(obj: bpy.types.Object) -> None:
    """Bake near-field crevice AO + subtle bottom ground-splash darkening without black-crush."""
    mesh = obj.data
    points = [v.co.copy() for v in mesh.vertices]
    polys = [f.vertices[:] for f in mesh.polygons]
    tree = BVHTree.FromPolygons(points, polys, all_triangles=True)

    while mesh.color_attributes:
        mesh.color_attributes.remove(mesh.color_attributes[0])
    layer = mesh.color_attributes.new(name="Col", type="BYTE_COLOR", domain="CORNER")
    mesh.color_attributes.active_color = layer

    radius = 0.42
    up = Vector((0.0, 0.0, 1.0))
    for face in mesh.polygons:
        n = face.normal
        ref = up if abs(n.dot(up)) < 0.9 else Vector((1.0, 0.0, 0.0))
        side = n.cross(ref).normalized()
        tangent = n.cross(side).normalized()
        dirs = (
            (n + side * 1.15).normalized(),
            (n - side * 1.15).normalized(),
            (n + tangent * 1.15).normalized(),
            (n - tangent * 1.15).normalized(),
            (n + (side + tangent) * 0.85).normalized(),
            (n - (side + tangent) * 0.85).normalized(),
        )
        for idx in face.loop_indices:
            pt = points[mesh.loops[idx].vertex_index]
            origin = pt.lerp(face.center, 0.08) + n * 0.004
            shade = 0.0
            for d in dirs:
                _, _, _, dist = tree.ray_cast(origin, d, radius)
                if dist is not None:
                    shade += 1.0 - dist / radius
            ao = max(0.74, 1.0 - shade * 0.048)
            # Subtle Colorado mud/damp contact band on bottom 0.45 m
            ground_t = min(1.0, max(0.0, pt.z / 0.48))
            mud = 0.82 + 0.18 * ground_t
            val = max(0.68, min(1.0, ao * mud))
            layer.data[idx].color = (val, val * 0.99, val * 0.97, 1.0)


def main() -> None:
    args = parse_args()
    in_path = Path(args.input).resolve()
    out_path = Path(args.output).resolve()
    out_path.parent.mkdir(parents=True, exist_ok=True)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(in_path))

    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    if not meshes:
        raise RuntimeError(f"No mesh found in {in_path}")

    bpy.ops.object.select_all(action="DESELECT")
    for m in meshes:
        m.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    if len(meshes) > 1:
        bpy.ops.object.join()
    obj = bpy.context.active_object
    obj.name = out_path.stem

    # Normalize orientation, scale, and placement
    obj.rotation_mode = "XYZ"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    obj.rotation_euler = (0.0, 0.0, math.radians(args.yaw_deg))
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    obj.scale = (args.scale, args.scale, args.scale)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    pts = np.array([list(v.co) for v in obj.data.vertices], dtype=np.float32)
    z_min = float(pts[:, 2].min())
    obj.location = (args.offset[0], args.offset[1], args.offset[2] - z_min)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # Extract Tripo source textures before rebuilding material
    src_base = None
    src_norm = None
    for mat in obj.data.materials:
        if not mat or not mat.use_nodes:
            continue
        for node in mat.node_tree.nodes:
            if node.type == "TEX_IMAGE" and node.image:
                lname = node.image.name.lower()
                if "normal" in lname:
                    src_norm = node.image
                elif "rm" not in lname and "rough" not in lname and "metal" not in lname:
                    src_base = node.image
    if src_base is None:
        raise RuntimeError("Could not find basecolor image in imported GLB")

    base_np = _image_to_np(src_base)
    psx_base_np = _grade_basecolor(
        base_np,
        tex_size=args.tex_size,
        desat=args.desat,
        green_tame=args.green_tame,
        value_scale=args.value_scale,
        bayer_levels=args.bayer_levels,
        seed=args.seed,
        sharp_amount=args.sharp,
    )
    psx_base_img = _np_to_image(f"{out_path.stem}_psx_albedo", psx_base_np, "sRGB")

    psx_norm_img = None
    if src_norm is not None:
        norm_np = _box_downsample(_image_to_np(src_norm), args.tex_size)
        psx_norm_img = _np_to_image(f"{out_path.stem}_psx_normal", norm_np, "Non-Color")
    elif not args.no_synth_normal:
        norm_np = _synthesize_normal_from_albedo(_box_downsample(base_np, args.tex_size), strength=args.normal_strength)
        psx_norm_img = _np_to_image(f"{out_path.stem}_psx_normal", norm_np, "Non-Color")

    # Save debug preview of graded atlas alongside raw input for inspection
    debug_atlas = in_path.parent / f"{out_path.stem}_atlas_{args.tex_size}.png"
    psx_base_img.filepath_raw = str(debug_atlas)
    psx_base_img.file_format = "PNG"
    psx_base_img.save()

    # Controlled PSX decimation preserving UVs and architectural crispness
    raw_tris = len(obj.data.polygons)
    if raw_tris > args.target_tris:
        dec = obj.modifiers.new("PSXDecimate", "DECIMATE")
        dec.decimate_type = "COLLAPSE"
        dec.ratio = max(0.05, float(args.target_tris) / float(raw_tris))
        dec.use_collapse_triangulate = True
        dec.delimit = {"UV"}
        bpy.ops.object.modifier_apply(modifier=dec.name)

    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=0.002)
    for f in list(bm.faces):
        if f.calc_area() < 1e-7:
            bm.faces.remove(f)
    bmesh.ops.triangulate(bm, faces=list(bm.faces))
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    for f in bm.faces:
        f.smooth = True
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()

    # Edge split at 44 deg keeps corners/roofs/posts sharp while curving worn planks naturally
    es = obj.modifiers.new("PSXEdgeSplit", "EDGE_SPLIT")
    es.split_angle = math.radians(44.0)
    es.use_edge_angle = True
    es.use_edge_sharp = False
    bpy.ops.object.modifier_apply(modifier=es.name)

    # Bake Vertex Color AO + bottom ground dirt
    _bake_building_vertex_ao(obj)

    # Build clean matte PSX material
    mat = bpy.data.materials.new(f"{out_path.stem}_PSX")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out_n = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = 0.90
    bsdf.inputs["Metallic"].default_value = 0.0
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.25

    tex_albedo = nt.nodes.new("ShaderNodeTexImage")
    tex_albedo.image = psx_base_img
    tex_albedo.interpolation = "Closest"

    vcol = nt.nodes.new("ShaderNodeVertexColor")
    vcol.layer_name = "Col"
    mix_ao = nt.nodes.new("ShaderNodeMix")
    mix_ao.data_type = "RGBA"
    mix_ao.blend_type = "MULTIPLY"
    mix_ao.inputs["Factor"].default_value = 1.0
    nt.links.new(tex_albedo.outputs["Color"], mix_ao.inputs["A"])
    nt.links.new(vcol.outputs["Color"], mix_ao.inputs["B"])
    nt.links.new(mix_ao.outputs["Result"], bsdf.inputs["Base Color"])

    if psx_norm_img is not None:
        tex_norm = nt.nodes.new("ShaderNodeTexImage")
        tex_norm.image = psx_norm_img
        tex_norm.interpolation = "Closest"
        norm_map = nt.nodes.new("ShaderNodeNormalMap")
        norm_map.inputs["Strength"].default_value = 0.42
        nt.links.new(tex_norm.outputs["Color"], norm_map.inputs["Color"])
        nt.links.new(norm_map.outputs["Normal"], bsdf.inputs["Normal"])

    nt.links.new(bsdf.outputs["BSDF"], out_n.inputs["Surface"])
    obj.data.materials.clear()
    obj.data.materials.append(mat)

    # Optional crisp planar-mapped canopy sign surface (replaces blurry AI lettering on fascia)
    if args.canopy_sign:
        sign_path = Path(args.canopy_sign).resolve()
        sign_img = bpy.data.images.load(str(sign_path))
        sign_img.pack()
        sign_mat = bpy.data.materials.new("CanopySign")
        sign_mat.use_nodes = True
        snt = sign_mat.node_tree
        snt.nodes.clear()
        s_out = snt.nodes.new("ShaderNodeOutputMaterial")
        s_bsdf = snt.nodes.new("ShaderNodeBsdfPrincipled")
        s_bsdf.inputs["Roughness"].default_value = 0.90
        s_bsdf.inputs["Metallic"].default_value = 0.0
        if "Specular IOR Level" in s_bsdf.inputs:
            s_bsdf.inputs["Specular IOR Level"].default_value = 0.20
        s_tex = snt.nodes.new("ShaderNodeTexImage")
        s_tex.image = sign_img
        s_vcol = snt.nodes.new("ShaderNodeVertexColor")
        s_vcol.layer_name = "Col"
        s_mix = snt.nodes.new("ShaderNodeMix")
        s_mix.data_type = "RGBA"
        s_mix.blend_type = "MULTIPLY"
        s_mix.inputs["Factor"].default_value = 0.25
        snt.links.new(s_tex.outputs["Color"], s_mix.inputs["A"])
        snt.links.new(s_vcol.outputs["Color"], s_mix.inputs["B"])
        snt.links.new(s_mix.outputs["Result"], s_bsdf.inputs["Base Color"])
        snt.links.new(s_bsdf.outputs["BSDF"], s_out.inputs["Surface"])
        obj.data.materials.append(sign_mat)

        sign_faces = [
            f for f in obj.data.polygons
            if f.normal.y > 0.65 and abs(f.center.x) < 3.60 and 2.96 < f.center.z < 3.88 and f.center.y > 5.56
        ]
        if sign_faces:
            uv_data = obj.data.uv_layers.active.data
            xs = [obj.data.vertices[obj.data.loops[li].vertex_index].co.x for f in sign_faces for li in f.loop_indices]
            zs = [obj.data.vertices[obj.data.loops[li].vertex_index].co.z for f in sign_faces for li in f.loop_indices]
            x_min, x_max = min(xs), max(xs)
            z_min, z_max = min(zs), max(zs)
            x_span = max(1e-5, x_max - x_min)
            z_span = max(1e-5, z_max - z_min)
            for f in sign_faces:
                f.material_index = 1
                for li in f.loop_indices:
                    co = obj.data.vertices[obj.data.loops[li].vertex_index].co
                    # Front faces +Y in Blender (-Z in Godot), so +X is screen-left -> U=0 at x_max
                    u = (x_max - co.x) / x_span
                    v = (co.z - z_min) / z_span
                    uv_data[li].uv = (u, v)
            print(
                f"MAPPED CanopySign: {len(sign_faces)} faces "
                f"X=[{x_min:.2f},{x_max:.2f}] Z=[{z_min:.2f},{z_max:.2f}]",
                flush=True,
            )

    # Report final geometry metrics
    final_pts = np.array([list(v.co) for v in obj.data.vertices], dtype=np.float32)
    mn = final_pts.min(axis=0)
    mx = final_pts.max(axis=0)
    print(
        f"BUILT {out_path.name}: raw_tris={raw_tris} -> final_tris={len(obj.data.polygons)} "
        f"verts={len(obj.data.vertices)} "
        f"X=[{mn[0]:.2f},{mx[0]:.2f}] Y=[{mn[1]:.2f},{mx[1]:.2f}] Z=[{mn[2]:.2f},{mx[2]:.2f}]",
        flush=True,
    )

    bpy.ops.export_scene.gltf(
        filepath=str(out_path),
        export_format="GLB",
        use_selection=True,
        export_normals=True,
        export_texcoords=True,
        export_attributes=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_yup=True,
    )
    print(f"EXPORTED {out_path}", flush=True)


if __name__ == "__main__":
    main()
