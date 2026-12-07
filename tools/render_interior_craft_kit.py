"""Studio evidence of the nine delivered GLBs, rendered after re-import into Blender."""
from pathlib import Path
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_interior_craft_kit import CACHE, KIT, OUTPUT


def look_at(obj, point):
    obj.rotation_euler = (Vector(point) - obj.location).to_track_quat('-Z', 'Y').to_euler()


def light(name, position, target, power, extent, color):
    data = bpy.data.lights.new(name, 'AREA')
    data.energy, data.shape, data.size, data.color = power, 'DISK', extent, color
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.location = position
    look_at(obj, target)


def studio(name, dest):
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)
    result = bpy.ops.import_scene.gltf(filepath=str(OUTPUT / (name + '.glb')))
    assert 'FINISHED' in result
    meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH']
    coords = [obj.matrix_world @ Vector(corner) for obj in meshes for corner in obj.bound_box]
    low = Vector([min(v[i] for v in coords) for i in range(3)])
    high = Vector([max(v[i] for v in coords) for i in range(3)])
    center = (low + high) / 2
    size = max(high-low)
    bpy.ops.mesh.primitive_plane_add(size=size*200, location=(0,0,low.z-size*.014))
    ground = bpy.data.materials.new('Studio sweep')
    ground.use_nodes = True
    bsdf = ground.node_tree.nodes.get('Principled BSDF')
    bsdf.inputs['Base Color'].default_value = (.055,.047,.037,1)
    bsdf.inputs['Roughness'].default_value = .95
    bpy.context.object.data.materials.append(ground)
    camera_data = bpy.data.cameras.new('Craft inspection')
    camera = bpy.data.objects.new('Craft inspection', camera_data)
    bpy.context.collection.objects.link(camera)
    direction = (.38,-.80,.91) if name == 'kit_open_ledger_1890' else (.66,-1,.50)
    if 'pendant' in name or 'lamp_' in name:
        direction = (.37,-1,.12)
    camera.location = center + Vector(direction).normalized() * size * 3.8
    look_at(camera, center)
    camera_data.type = 'ORTHO'
    scene = bpy.context.scene
    scene.camera = camera
    scene.render.resolution_x,scene.render.resolution_y = 688,502
    scene.render.resolution_percentage = 100
    # Fit the silhouette rather than normalizing its apparent size by height alone.
    bpy.context.view_layer.update()
    inv = camera.matrix_world.inverted()
    camera_data.ortho_scale = 2.30 * max(max(abs((inv@p).x), 688/502*abs((inv@p).y)) for p in coords)
    for title, loc, power, extent, tint in (
        ('Warm window',(-1.9,-2.1,3),720,2.50,(1,.86,.72)),
        ('Cool bounce',(2.4,-1.0,1.3),380,2.85,(.67,.79,1)),
        ('Rim',(.3,2.4,2.9),800,2.20,(1,.94,.80)),
    ):
        light(title,center+Vector(loc)*size,center,power*size**2,extent*size,tint)
    scene.world.use_nodes = True
    scene.world.node_tree.nodes.get('Background').inputs['Strength'].default_value = .25
    scene.view_settings.view_transform = 'AgX'
    scene.render.engine = 'CYCLES'
    scene.cycles.device = 'CPU'
    scene.cycles.samples = 24
    scene.cycles.use_denoising = True
    scene.render.image_settings.file_format = 'PNG'
    scene.render.filepath = str(dest / (name + '.png'))
    bpy.ops.render.render(write_still=True)
    print(f'PASS: rendered {name}', flush=True)


def main():
    dest = CACHE / 'kit-renders'
    dest.mkdir(parents=True, exist_ok=True)
    names = sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
    for name in names or KIT:
        studio(name, dest)


if __name__ == '__main__':
    main()
