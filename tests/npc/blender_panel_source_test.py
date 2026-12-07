"""Run with Blender --background --python-exit-code 1 --python <this file>."""
import sys
from pathlib import Path

import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools"))
from build_psx_npc_v3 import sample_visible_panels


bpy.ops.mesh.primitive_plane_add()
obj = bpy.context.object
first = bpy.data.materials.new("material without image")
first.use_nodes = True
second = bpy.data.materials.new("material with image")
second.use_nodes = True
image_node = second.node_tree.nodes.new("ShaderNodeTexImage")
image_node.image = bpy.data.images.new("test texture", width=2, height=2)
second.node_tree.nodes.active = second.node_tree.nodes.get("Principled BSDF")
obj.data.materials.append(first)
obj.data.materials.append(second)
diffuse = np.zeros((2, 2, 3), dtype=np.float32)
ao = np.zeros((2, 2, 1), dtype=np.float32)
inside = np.zeros((2, 2), dtype=bool)
sample_visible_panels(obj, [], diffuse, ao, inside)
print("PASS: image in a non-active node of a later material")

image_node.image = None
try:
    sample_visible_panels(obj, [], diffuse, ao, inside)
except RuntimeError as error:
    assert "No basecolor image" in str(error)
    print("PASS: missing image reports a useful error")
else:
    raise AssertionError("missing image should fail")
