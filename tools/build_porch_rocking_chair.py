"""Build a late Victorian oak porch rocker in an isolated output directory.

Reference: https://collectionsportal.northwestmuseum.org/document/rocking-chair/666c014f2863bc4c5f82718c
Run: blender --background --python tools/build_porch_rocking_chair.py -- <output directory>
"""
import math
import sys
from pathlib import Path

import bpy
import bmesh
import numpy as np
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from office_blender_look import bake_vertex_ao


def beam(name, start, end, radius, sides=6):
    a, b = Vector(start), Vector(end)
    bpy.ops.mesh.primitive_cylinder_add(vertices=sides, radius=radius, depth=(b-a).length, location=(a+b)/2)
    obj = bpy.context.object
    obj.name = name
    obj.rotation_euler = (b-a).to_track_quat("Z", "Y").to_euler()
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    return obj


def box(name, location, scale):
    bpy.ops.mesh.primitive_cube_add(size=1, location=location)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return obj


def rocker(x):
    vertices = []
    for i in range(9):
        y = -.41 + i * .82 / 8
        bottom = .85 - math.sqrt(.85 ** 2 - y ** 2)
        vertices.extend([(x-.022, y, bottom), (x+.022, y, bottom),
                         (x-.022, y, bottom+.038), (x+.022, y, bottom+.038)])
    faces = []
    for i in range(8):
        a, b = i*4, (i+1)*4
        faces.extend([(a,b,b+1,a+1), (a+2,a+3,b+3,b+2),
                      (a,a+2,b+2,b), (a+1,b+1,b+3,a+3)])
    faces.extend([(0,1,3,2),(32,34,35,33)])
    mesh = bpy.data.meshes.new("curved oak rocker")
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    obj = bpy.data.objects.new("Rocker", mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def build(output):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    parts = []
    for sign in (-1, 1):
        parts.append(rocker(sign*.265))
        for y in (-.19, .18):
            parts.append(beam("Leg", (sign*.25,y,.045), (sign*.25,y,.43), .021, 8))
        parts.append(beam("Side stretcher", (sign*.25,-.19,.20), (sign*.25,.18,.20), .012))
        parts.append(beam("Arm support", (sign*.25,-.18,.40), (sign*.285,-.18,.655), .014))
        parts.append(beam("Armrest", (sign*.285,-.24,.655), (sign*.26,.21,.655), .022))
        parts.append(beam("Back stile", (sign*.25,.17,.40), (sign*.25,.30,1.02), .022, 8))
    parts.append(beam("Front rung", (-.25,-.19,.22), (.25,-.19,.22), .012))
    parts.append(box("Front rail", (0,-.215,.397), (.53,.035,.065)))
    parts.append(box("Back rail", (0,.20,.395), (.49,.035,.065)))
    for i in range(6):
        parts.append(box("Oak seat slat", (-.225+i*.09,-.003,.42), (.084,.43,.028)))
    for i in range(7):
        x = -.18 + i*.06
        parts.append(beam("Back spindle", (x,.19,.43), (x,.29,.96), .009, 6))
    parts.append(box("Crest rail", (0,.295,.99), (.53,.045,.075)))
    bpy.ops.object.select_all(action="DESELECT")
    for obj in parts:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    chair = bpy.context.object
    chair.name = "PorchRockingChair"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for poly in chair.data.polygons:
        poly.use_smooth = False
    uv = chair.data.uv_layers.active or chair.data.uv_layers.new(name="OakUV")
    for poly in chair.data.polygons:
        for li in poly.loop_indices:
            p = chair.data.vertices[chair.data.loops[li].vertex_index].co
            uv.data[li].uv = ((p.x * .31 + p.y * .21) % 1, (p.z * .73 + p.y * .12) % 1)
    image = bpy.data.images.new("Porch oak", width=256, height=256)
    yy, xx = np.mgrid[:256,:256]
    grain = .035*np.sin(xx*.17 + 1.2*np.sin(yy*.028)) + .018*np.sin(xx*.63)
    rgb = np.clip(np.array([.435,.306,.208])[None,None,:] + grain[...,None],0,1)
    rgba = np.ones((256,256,4),dtype=np.float32)
    rgba[:,:,:3] = np.round(rgb*24)/24
    image.pixels.foreach_set(rgba.ravel())
    image.pack()
    mat = bpy.data.materials.new("Weathered oak")
    mat.use_nodes = True
    tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = image
    tex.interpolation = "Closest"
    mat.node_tree.links.new(tex.outputs["Color"], mat.node_tree.nodes.get("Principled BSDF").inputs["Base Color"])
    chair.data.materials.clear()
    chair.data.materials.append(mat)
    mesh_edit = bmesh.new()
    mesh_edit.from_mesh(chair.data)
    bmesh.ops.triangulate(mesh_edit, faces=mesh_edit.faces[:])
    mesh_edit.to_mesh(chair.data)
    mesh_edit.free()
    bake_vertex_ao(chair)
    output.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(output / "porch_rocking_chair.glb"), export_format="GLB",
                              export_yup=True, export_apply=True, export_vertex_color="ACTIVE")
    print("CHAIR_TRIANGLES", sum(len(p.vertices)-2 for p in chair.data.polygons), flush=True)
    return chair


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
    if len(args) != 1:
        raise SystemExit("Supply an output directory")
    build(Path(args[0]).resolve())
