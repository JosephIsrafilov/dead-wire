"""Reusable PSX humanoid authoring: metre-scale, -Y facing Blender / +Z Godot.

Only the caller's collection is touched. Meshes use a shared painted atlas and
rigid/blended bone weights; neck/head roll is deliberately zero. No generators
or asset libraries are downloaded, and no audio is synthesized here.
"""
import json
import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector

from office_blender_look import bake_vertex_ao


def coord(point):
    """Godot model-local coordinates to Blender's Z-up coordinates."""
    return Vector((point[0], -point[2], point[1]))


def new_collection(name):
    old = bpy.data.collections.get(name)
    if old:
        for obj in list(old.objects):
            bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.collections.remove(old)
    collection = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(collection)
    return collection


def atlas_material(image, name, metal=False):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    shader = next(n for n in material.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    shader.inputs['Base Color'].default_value = (1, 1, 1, 1)
    material_kind = 'brass' if metal else 'glass' if name == 'Silas bar glass' else 'matte'
    shader.inputs['Roughness'].default_value = {'brass': .36, 'glass': .16, 'matte': .91}[material_kind]
    shader.inputs['Metallic'].default_value = {'brass': .78, 'glass': .05, 'matte': 0.0}[material_kind]
    shader.inputs['Specular IOR Level'].default_value = .45 if material_kind == 'glass' else .28 if metal else .12
    texture = material.node_tree.nodes.new('ShaderNodeTexImage')
    texture.image = image
    texture.interpolation = 'Closest'
    material.node_tree.links.new(texture.outputs['Color'], shader.inputs['Base Color'])
    return material


class MeshBuilder:
    """Lofts, cloth panels and rods sharing one skin and two atlas surfaces."""
    def __init__(self):
        self.vertices = []
        self.weights = []
        self.faces = []
        self.tiles = []
        self.metals = []
        self.parts = {}
        self.face_parts = []
        self.smoothing = []
        self.current_part = ''
        self.smooth = True
        self.uv_regions = {}

    def part(self, name, smooth=True):
        self.parts[name] = len(self.vertices)
        self.current_part = name
        self.smooth = smooth

    def uv_region(self, part, rectangle, projection):
        """Register a continuous island mapping from model-space to unit UV."""
        self.uv_regions[part] = (rectangle, projection)

    def vertex(self, point, weights):
        self.vertices.append(coord(point))
        self.weights.append({weights: 1.0} if isinstance(weights, str) else weights)
        return len(self.vertices) - 1

    def face(self, indices, tile, metal=False):
        self.faces.append(tuple(indices))
        self.tiles.append(tile)
        self.metals.append(metal)
        self.face_parts.append(self.current_part)
        self.smoothing.append(self.smooth)

    def loft(self, rings, tile, bones, caps=True, metal=False):
        """Rings are (x,y,z,half_width,half_depth); clothing/face/limb helper."""
        count = len(bones) if not isinstance(bones, str) else 0
        sides = rings[0][5] if len(rings[0]) > 5 else 8
        base = len(self.vertices)
        for r, ring in enumerate(rings):
            x, y, z, rx, rz = ring[:5]
            weight = bones[r] if count else bones
            for i in range(sides):
                a = math.tau * i / sides
                self.vertex((x + math.cos(a) * rx, y, z + math.sin(a) * rz), weight)
        for r in range(len(rings) - 1):
            for i in range(sides):
                j = (i + 1) % sides
                self.face((base + r*sides+i, base + r*sides+j,
                           base + (r+1)*sides+j, base + (r+1)*sides+i), tile, metal)
        if caps:
            self.face(tuple(base+i for i in reversed(range(sides))), tile, metal)
            self.face(tuple(base+(len(rings)-1)*sides+i for i in range(sides)), tile, metal)

    def panel(self, points, tile, bone, metal=False):
        self.face([self.vertex(p, bone) for p in points], tile, metal)

    def box(self, center, size, tile, bone, metal=False):
        x, y, z = center
        a, b, c = [v/2 for v in size]
        base = len(self.vertices)
        for point in [(x-a,y-b,z-c),(x+a,y-b,z-c),(x+a,y+b,z-c),(x-a,y+b,z-c),
                      (x-a,y-b,z+c),(x+a,y-b,z+c),(x+a,y+b,z+c),(x-a,y+b,z+c)]:
            self.vertex(point, bone)
        for face in [(0,3,2,1),(4,5,6,7),(0,4,7,3),(1,2,6,5),(3,7,6,2),(0,1,5,4)]:
            self.face([base+i for i in face], tile, metal)

    def rod(self, start, end, radius, tile, bone, sides=4, metal=False):
        a, b = Vector(start), Vector(end)
        axis = (b-a).normalized()
        side = axis.cross(Vector((0,1,0)))
        if side.length < 0.01:
            side = axis.cross(Vector((1,0,0)))
        side.normalize()
        tangent = axis.cross(side).normalized()
        base = len(self.vertices)
        for center in (a,b):
            for i in range(sides):
                angle = math.tau*i/sides
                self.vertex(center + radius*(side*math.cos(angle)+tangent*math.sin(angle)), bone)
        for i in range(sides):
            j = (i+1)%sides
            self.face((base+i,base+j,base+sides+j,base+sides+i),tile,metal)
        self.face([base+i for i in reversed(range(sides))],tile,metal)
        self.face([base+sides+i for i in range(sides)],tile,metal)

    def build(self, collection, materials, name):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.vertices, [], self.faces)
        mesh.update()
        obj = bpy.data.objects.new(name, mesh)
        collection.objects.link(obj)
        for material in materials:
            mesh.materials.append(material)
        uv = mesh.uv_layers.new(name='PaintedAtlas')
        texture=next(n for n in materials[0].node_tree.nodes if n.type=='TEX_IMAGE')
        tex_width,tex_height=texture.image.size
        for face, tile, metal, part, smooth in zip(mesh.polygons,self.tiles,self.metals,
                                                   self.face_parts,self.smoothing):
            face.material_index = 1 if metal else 2 if part == 'glass' else 0
            face.use_smooth = smooth
            region = self.uv_regions.get(part)
            tx, ty = tile%8, tile//8
            n = len(face.loop_indices)
            mapped = []
            if region:
                rectangle, projection = region
                for loop in face.loop_indices:
                    co = mesh.vertices[mesh.loops[loop].vertex_index].co
                    mapped.append(projection((co.x, co.z, -co.y)))
                # Planar end-cap UVs: a cylindrical rim at one height must not
                # collapse the entire skull/crown/torso cap to a single texel row.
                area=sum(mapped[i][0]*mapped[(i+1)%n][1]-mapped[(i+1)%n][0]*mapped[i][1]
                         for i in range(n))
                if abs(area)<1e-8:
                    points=[mesh.vertices[mesh.loops[loop].vertex_index].co for loop in face.loop_indices]
                    spans=[max(p[axis] for p in points)-min(p[axis] for p in points) for axis in range(3)]
                    axes=sorted(range(3),key=lambda axis:spans[axis],reverse=True)[:2]
                    minima=[min(p[axis] for p in points) for axis in axes]
                    mapped=[tuple(.12+.76*(p[axis]-minimum)/max(spans[axis],1e-7)
                                  for axis,minimum in zip(axes,minima)) for p in points]
                # Split cylindrical UV seams on the rear, never across the face.
                elif max(p[0] for p in mapped)-min(p[0] for p in mapped) > .65:
                    mapped=[(u+1 if u<.3 else u,v) for u,v in mapped]
            for k, loop in enumerate(face.loop_indices):
                if region:
                    u,v=mapped[k]
                    x,y,w,h=rectangle
                    uv.data[loop].uv=((x+2+max(0,min(1,u))*(w-4))/tex_width,
                                      (y+2+max(0,min(1,v))*(h-4))/tex_height)
                else:
                    # Tiny hard-surface details only; body/face use real islands.
                    u,v=([(0,0),(1,0),(1,1),(0,1)][k] if n==4 else
                         (.5+.45*math.cos(math.tau*k/n),.5+.45*math.sin(math.tau*k/n)))
                    uv.data[loop].uv=((tx*32+4+u*24)/tex_width,
                                      (ty*32+4+v*24)/tex_height)
        for index, weights in enumerate(self.weights):
            for bone, weight in weights.items():
                group = obj.vertex_groups.get(bone) or obj.vertex_groups.new(name=bone)
                group.add([index],weight,'REPLACE')
        # Blender AO helper expects triangulated polygons.
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.triangulate(bm,faces=list(bm.faces))
        bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
        bm.to_mesh(mesh)
        bm.free()
        mesh.update()
        bpy.context.view_layer.update()
        bake_vertex_ao(obj)
        return obj


def humanoid_rig(collection):
    """Standard 22-bone rig in a relaxed, natural bartender bar-working rest pose."""
    data = bpy.data.armatures.new('PSX humanoid standard')
    obj = bpy.data.objects.new('SilasRig', data)
    collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    definitions = [
        ('root', None, (0, 0, 0), (0, .15, 0)),
        ('hips', 'root', (0, .89, 0), (0, 1.05, 0)),
        ('spine', 'hips', (0, 1.05, 0), (0, 1.24, 0)),
        ('chest', 'spine', (0, 1.24, 0), (0, 1.520, 0)),
        ('neck', 'chest', (0, 1.520, 0), (0, 1.588, 0)),
        ('head', 'neck', (0, 1.588, 0), (0, 1.812, 0)),
    ]
    for side, sign in [('L', -1), ('R', 1)]:
        wrist = (-0.118, 1.200, 0.336) if side == 'L' else (0.122, 1.202, 0.336)
        hand_tip = (-0.094, 1.206, 0.422) if side == 'L' else (0.088, 1.204, 0.415)
        prop_base = (-0.052, 1.170, 0.415) if side == 'L' else (0.068, 1.198, 0.408)
        prop_tip = (-0.052, 1.272, 0.415) if side == 'L' else (0.045, 1.158, 0.425)
        definitions += [
            (f'shoulder_{side}', 'chest', (0.0, 1.462, 0.0), (sign * 0.180, 1.438, 0.012)),
            (f'upper_arm_{side}', f'shoulder_{side}', (sign * 0.180, 1.438, 0.012), (sign * 0.214, 1.158, 0.096)),
            (f'forearm_{side}', f'upper_arm_{side}', (sign * 0.214, 1.158, 0.096), wrist),
            (f'hand_{side}', f'forearm_{side}', wrist, hand_tip),
            (f'prop_{side}', f'hand_{side}', prop_base, prop_tip),
            (f'thigh_{side}', 'hips', (sign * 0.13, 0.91, 0.0), (sign * 0.14, 0.50, 0.0)),
            (f'shin_{side}', f'thigh_{side}', (sign * 0.14, 0.50, 0.0), (sign * 0.14, 0.10, 0.015)),
            (f'foot_{side}', f'shin_{side}', (sign * 0.14, 0.10, 0.015), (sign * 0.14, 0.06, 0.19)),
        ]
    for name,parent,start,end in definitions:
        bone=data.edit_bones.new(name)
        bone.head=coord(start)
        bone.tail=coord(end)
        bone.roll=0.0
        if parent:
            bone.parent=data.edit_bones[parent]
    bpy.ops.object.mode_set(mode='OBJECT')
    obj.select_set(False)
    return obj


def skin(obj, rig):
    obj.parent = rig
    modifier = obj.modifiers.new('PSX standard skin','ARMATURE')
    modifier.object = rig


def animate(rig):
    """Weighty, fluid 30 fps bartender choreography with distributed forearm roll and animated cloth follow-through."""
    from mathutils import Euler
    scene = bpy.context.scene
    fps = 30
    scene.render.fps = fps
    rig.animation_data_create()
    clips = {'idle_prop': (120, True), 'talk_nod': (42, False), 'react_tell': (36, False), 'pour_serve': (54, False)}
    # Keep neck and head completely free for runtime Skeletal Head-Look tracking.
    for name, (frames, _loop) in clips.items():
        action = bpy.data.actions.new(name)
        rig.animation_data.action = action
        keyed = ['hips', 'spine', 'chest', 'shoulder_L', 'shoulder_R',
                 'upper_arm_L', 'forearm_L', 'hand_L', 'upper_arm_R', 'forearm_R', 'hand_R', 'prop_L', 'prop_R']
        for frame in range(frames + 1):
            phase = frame / frames
            for bone in rig.pose.bones:
                bone.rotation_mode = 'XYZ'
                bone.rotation_euler = (0.0, 0.0, 0.0)
                bone.location = (0.0, 0.0, 0.0)
            if name == 'idle_prop':
                # Seamless 4.0s loop: 0.00..0.52 circular rim wipe (cloth corner touches rim!) ->
                # 0.52..0.82 lift-to-light inspect -> 0.82..1.00 weighted settle back to frame 0.
                if phase <= 0.52:
                    t_w = phase / 0.52
                    wipe = _ease(t_w)
                    angle = wipe * math.tau * 2.0
                    orbit_env = math.sin(math.pi * _clamp_01(t_w)) ** 0.8
                else:
                    angle = 0.0
                    orbit_env = 0.0
                inspect = _ease((phase - 0.50) / 0.14) * (1.0 - _ease((phase - 0.80) / 0.20))
                breathe = math.sin(phase * math.tau) if frame < frames else 0.0
                sway = math.sin(phase * math.tau + 0.6) if frame < frames else math.sin(0.6)

                rig.pose.bones['hips'].rotation_euler.z = 0.032 * inspect - 0.012 * sway
                rig.pose.bones['hips'].rotation_euler.y = -0.022 * inspect
                rig.pose.bones['spine'].rotation_euler.z = -0.038 * inspect + 0.014 * sway
                rig.pose.bones['spine'].rotation_euler.x = 0.015 * breathe + 0.012 * orbit_env
                rig.pose.bones['chest'].rotation_euler.x = -0.030 * inspect + 0.014 * breathe
                rig.pose.bones['shoulder_L'].rotation_euler.z = -0.032 * inspect
                rig.pose.bones['shoulder_R'].rotation_euler.z = 0.020 * inspect + 0.022 * orbit_env
                bpy.context.view_layer.update()

                # Left arm subtly counter-tilts tumbler during wipe, then lifts toward warm saloon chandelier.
                w_l = coord((-0.118 + 0.024 * inspect + 0.008 * orbit_env,
                             1.200 + 0.126 * inspect + 0.008 * math.sin(angle * 0.5) * orbit_env,
                             0.336 + 0.038 * inspect))
                _reach_with_arm(rig, 'L', w_l, coord((-0.36, 1.12, -0.08)),
                                forearm_roll=0.14 * math.sin(angle * 0.5) * orbit_env - 0.10 * inspect)
                bpy.context.view_layer.update()
                hand_l = rig.pose.bones['hand_L']
                hand_l.rotation_euler = (hand_l.rotation_euler.to_matrix() @
                                         Euler((0.20 * inspect + 0.06 * math.sin(angle) * orbit_env,
                                                -0.14 * orbit_env + 0.18 * math.sin(angle * 0.5) * orbit_env - 0.08 * inspect,
                                                0.10 * orbit_env), 'XYZ').to_matrix()).to_euler()

                # Right hand brings soft cloth corner onto glass rim & buffs in 2 organic weighted passes.
                rx = 0.122 - 0.072 * orbit_env + 0.026 * math.cos(angle) * orbit_env + 0.024 * inspect
                ry = 1.202 + 0.060 * orbit_env + 0.018 * math.sin(angle) * orbit_env - 0.016 * inspect
                rz = 0.336 + 0.056 * orbit_env + 0.022 * math.sin(angle) * orbit_env - 0.018 * inspect
                w_r = coord((rx, ry, rz))
                _reach_with_arm(rig, 'R', w_r, coord((0.38, 1.12, -0.06)),
                                forearm_roll=0.22 * orbit_env - 0.12 * inspect)
                bpy.context.view_layer.update()
                hand_r = rig.pose.bones['hand_R']
                hand_r.rotation_euler = (hand_r.rotation_euler.to_matrix() @
                                         Euler((0.18 * math.sin(angle) * orbit_env - 0.06 * inspect,
                                                0.12 * orbit_env,
                                                -0.18 * math.cos(angle) * orbit_env - 0.08 * inspect), 'XYZ').to_matrix()).to_euler()
                # Subtle organic lag/swing on folded towel tail
                rig.pose.bones['prop_R'].rotation_euler = (
                    0.10 * math.sin(angle - 0.45) * orbit_env - 0.06 * inspect,
                    0.04 * orbit_env,
                    0.12 * math.cos(angle - 0.45) * orbit_env + 0.06 * sway,
                )
            elif name == 'talk_nod':
                beat = _ease((phase - 0.06) / 0.24) * (1.0 - _ease((phase - 0.54) / 0.46))
                accent = math.sin(math.pi * _clamp_01((phase - 0.08) / 0.60))
                rig.pose.bones['hips'].rotation_euler.z = -0.028 * beat
                rig.pose.bones['spine'].rotation_euler.x = 0.046 * beat
                rig.pose.bones['chest'].rotation_euler.x = 0.068 * beat
                rig.pose.bones['chest'].rotation_euler.z = 0.042 * beat
                rig.pose.bones['shoulder_R'].rotation_euler.y = -0.085 * beat
                rig.pose.bones['shoulder_L'].rotation_euler.z = 0.032 * beat
                bpy.context.view_layer.update()

                # Left holds tumbler calmly; right opens out conversationally with distributed roll (zero wrist pinch!)
                _reach_with_arm(rig, 'L', coord((-0.146, 1.182 - 0.006 * beat, 0.312)), coord((-0.36, 1.10, -0.08)))
                w_r = coord((0.122 + 0.108 * beat, 1.202 + 0.036 * accent, 0.336 + 0.128 * beat))
                _reach_with_arm(rig, 'R', w_r, coord((0.40, 1.10, -0.04)), forearm_roll=-0.34 * beat)
                bpy.context.view_layer.update()
                hand_r = rig.pose.bones['hand_R']
                hand_r.rotation_euler = (hand_r.rotation_euler.to_matrix() @
                                         Euler((0.16 * beat, -0.22 * beat, -0.24 * beat), 'XYZ').to_matrix()).to_euler()
                rig.pose.bones['prop_R'].rotation_euler = (0.14 * accent, 0.0, -0.10 * beat)
            elif name == 'pour_serve':
                antic = math.sin(math.pi * _clamp_01(phase / 0.22))
                reach = _ease((phase - 0.14) / 0.26) * (1.0 - _ease((phase - 0.68) / 0.32))
                slide = _ease((phase - 0.22) / 0.30) * (1.0 - _ease((phase - 0.72) / 0.28))
                rig.pose.bones['hips'].rotation_euler.z = -0.024 * reach
                rig.pose.bones['spine'].rotation_euler.x = 0.068 * reach - 0.018 * antic
                rig.pose.bones['chest'].rotation_euler.x = 0.088 * reach - 0.022 * antic
                rig.pose.bones['chest'].rotation_euler.z = -0.042 * reach + 0.018 * antic
                rig.pose.bones['shoulder_R'].rotation_euler.z = -0.072 * reach + 0.03 * antic
                rig.pose.bones['shoulder_L'].rotation_euler.z = 0.042 * reach
                bpy.context.view_layer.update()

                w_l = coord((-0.118 - 0.038 * reach, 1.200 - 0.014 * reach, 0.336 - 0.052 * reach))
                _reach_with_arm(rig, 'L', w_l, coord((-0.36, 1.10, -0.10)))
                w_r = coord((0.122 - 0.108 * slide + 0.018 * antic,
                             1.202 - 0.042 * reach + 0.014 * antic,
                             0.336 + 0.210 * slide - 0.030 * antic))
                _reach_with_arm(rig, 'R', w_r, coord((0.40, 1.12, 0.02)), forearm_roll=-0.26 * slide)
                bpy.context.view_layer.update()
                hand_r = rig.pose.bones['hand_R']
                hand_r.rotation_euler = (hand_r.rotation_euler.to_matrix() @
                                         Euler((0.06 * reach, -0.14 * slide, -0.14 * reach), 'XYZ').to_matrix()).to_euler()
                # Tuck folded bar towel back slightly during serve so it stays cleanly clear of the bar wood
                rig.pose.bones['prop_R'].rotation_euler = (-0.36 * reach, 0.0, 0.22 * slide)
            else:
                # react_tell: anticipation lift -> crisp plant at phase 0.36..0.78 onto y = 1.070 bar cap!
                antic = math.sin(math.pi * _clamp_01(phase / 0.16))
                beat = _ease((phase - 0.12) / 0.24) * (1.0 - _ease((phase - 0.78) / 0.22))
                arc = 0.026 * antic
                rig.pose.bones['hips'].rotation_euler.y = 0.016 * beat
                rig.pose.bones['spine'].rotation_euler.x = 0.054 * beat - 0.015 * antic
                rig.pose.bones['chest'].rotation_euler.x = 0.064 * beat - 0.018 * antic
                rig.pose.bones['shoulder_L'].rotation_euler.z = 0.044 * beat
                rig.pose.bones['shoulder_R'].rotation_euler.z = -0.044 * beat
                bpy.context.view_layer.update()

                w_l = coord((-0.118, 1.200 - 0.100 * beat + arc, 0.336 + 0.052 * beat))
                w_r = coord((0.122, 1.202 - 0.104 * beat + arc, 0.336 + 0.052 * beat))
                _reach_with_arm(rig, 'L', w_l, coord((-0.38, 1.14, -0.08)))
                _reach_with_arm(rig, 'R', w_r, coord((0.38, 1.14, -0.08)))
                bpy.context.view_layer.update()

                for side_key in ('L', 'R'):
                    h_bone = rig.pose.bones[f'hand_{side_key}']
                    rest_arm = h_bone.bone.matrix_local.to_3x3()
                    parent_pose_arm = (h_bone.parent.matrix @ h_bone.parent.bone.matrix_local.inverted() @ h_bone.bone.matrix_local).to_3x3()
                    level_q = (parent_pose_arm.inverted() @ rest_arm).to_quaternion()
                    h_bone.rotation_euler = h_bone.rotation_euler.to_quaternion().slerp(level_q, beat).to_euler()
                bpy.context.view_layer.update()

                if beat > 0.99:
                    _nudge_hand_contact(rig, 'L', coord((-0.052, 1.170, 0.415)), 1.070, coord((-0.38, 1.14, -0.08)))
                    _nudge_hand_contact(rig, 'R', coord((0.105, 1.175, 0.388)), 1.070, coord((0.38, 1.14, -0.08)))
                # Fold towel hem cleanly back/right under hand_R (clear of bar y=1.070 AND glass at x=-0.052)
                rig.pose.bones['prop_R'].rotation_euler = (1.13 * beat, 1.52 * beat, -0.90 * beat)

            for bone in keyed:
                rig.pose.bones[bone].keyframe_insert(data_path='rotation_euler', frame=frame, group=bone)
                rig.pose.bones[bone].keyframe_insert(data_path='location', frame=frame, group=bone)
        for layer in action.layers:
            for strip in layer.strips:
                for slot in action.slots:
                    bag = strip.channelbag(slot)
                    if bag:
                        for curve in bag.fcurves:
                            for key in curve.keyframe_points:
                                key.interpolation = 'LINEAR'
        track = rig.animation_data.nla_tracks.new()
        track.name = name
        strip = track.strips.new(name, 0, action)
        strip.name = name
        track.mute = True
    rig.animation_data.action = None
    for track in rig.animation_data.nla_tracks:
        track.mute = False
    scene.frame_set(1)
    for bone in rig.pose.bones:
        bone.rotation_euler = (0.0, 0.0, 0.0)
    return {name: round(frames / fps, 4) for name, (frames, _) in clips.items()}


def _clamp_01(value):
    return min(max(value, 0.0), 1.0)


def _ease(value):
    t = _clamp_01(value)
    return t * t * (3.0 - 2.0 * t)


def _reach_with_arm(rig, side, target, pole_world=None, forearm_roll=0.0):
    """Twist-free 2-bone analytical IK with optional distributed forearm pronation/supination."""
    upper = rig.pose.bones[f'upper_arm_{side}']
    forearm = rig.pose.bones[f'forearm_{side}']
    shoulder = upper.head.copy()
    delta = target - shoulder
    dist_raw = delta.length
    upper_length = upper.bone.length
    forearm_length = forearm.bone.length
    min_reach = abs(upper_length - forearm_length) + 0.025
    max_reach = upper_length + forearm_length - 0.008
    distance = min(max(dist_raw, min_reach), max_reach)
    axis = delta.normalized() if dist_raw > 1e-6 else Vector((0.0, -1.0, 0.0))

    sign = -1.0 if side == 'L' else 1.0
    pole_ref = (pole_world - shoulder) if pole_world is not None else Vector((sign * 0.65, 0.72, -0.35))
    bend = pole_ref - axis * pole_ref.dot(axis)
    if bend.length < 1e-5:
        bend = Vector((sign * 0.8, 0.6, 0.0)) - axis * axis.dot(Vector((sign * 0.8, 0.6, 0.0)))
    bend.normalize()

    along = (upper_length ** 2 - forearm_length ** 2 + distance ** 2) / (2.0 * distance)
    elbow = shoulder + axis * along + bend * math.sqrt(max(0.0, upper_length ** 2 - along ** 2))
    wrist = shoulder + axis * distance

    rest_u = (upper.bone.tail_local - upper.bone.head_local).normalized()
    rest_f = (forearm.bone.tail_local - forearm.bone.head_local).normalized()
    rest_normal = rest_u.cross(rest_f)
    if rest_normal.length < 1e-5:
        rest_normal = Vector((0.0, 0.0, 1.0))
    rest_normal.normalize()

    u_dir = (elbow - shoulder).normalized()
    f_dir = (wrist - elbow).normalized()
    pose_normal = u_dir.cross(f_dir)
    if pose_normal.length < 1e-5:
        pose_normal = rest_normal
    pose_normal.normalize()

    _aim_bone_in_plane(upper, u_dir, pose_normal, rest_u, rest_normal)
    bpy.context.view_layer.update()
    _aim_bone_in_plane(forearm, f_dir, pose_normal, rest_f, rest_normal)
    if abs(forearm_roll) > 1e-5:
        from mathutils import Matrix
        forearm.rotation_euler = (forearm.rotation_euler.to_matrix() @
                                  Matrix.Rotation(forearm_roll, 3, 'Y')).to_euler()


def _aim_bone_in_plane(bone, aim_dir, target_normal, rest_dir, rest_normal):
    from mathutils import Matrix
    r_side = (rest_normal - rest_dir * rest_normal.dot(rest_dir)).normalized()
    r_frame = Matrix((r_side, rest_dir, r_side.cross(rest_dir))).transposed()
    p_side = (target_normal - aim_dir * target_normal.dot(aim_dir)).normalized()
    p_frame = Matrix((p_side, aim_dir, p_side.cross(aim_dir))).transposed()
    local_in_plane = r_frame.inverted() @ bone.bone.matrix_local.to_3x3()
    base = (bone.parent.matrix @ bone.parent.bone.matrix_local.inverted() @ bone.bone.matrix_local).to_3x3()
    bone.rotation_euler = (base.inverted() @ p_frame @ local_in_plane).to_euler()


def _nudge_hand_contact(rig, side, rest_contact_armature, target_y_godot, pole_world):
    """Adjust forearm target once via IK so a specific contact point hits target_y_godot exactly."""
    hand = rig.pose.bones[f'hand_{side}']
    forearm = rig.pose.bones[f'forearm_{side}']
    posed_xform = hand.matrix @ hand.bone.matrix_local.inverted()
    cur_pt = posed_xform @ rest_contact_armature
    err_godot_y = target_y_godot - cur_pt.z
    if abs(err_godot_y) < 0.001:
        return
    new_wrist = forearm.tail.copy() + Vector((0.0, 0.0, err_godot_y))
    _reach_with_arm(rig, side, new_wrist, pole_world)
    bpy.context.view_layer.update()
    parent_pose_arm = (hand.parent.matrix @ hand.parent.bone.matrix_local.inverted() @ hand.bone.matrix_local).to_3x3()
    hand.rotation_euler = (parent_pose_arm.inverted() @ hand.bone.matrix_local.to_3x3()).to_euler()
    bpy.context.view_layer.update()


def _normalise_psx_glb(path):
    """Preserve 30 fps linear motion and leave head and neck to the runtime."""
    import struct
    data=Path(path).read_bytes()
    json_length=struct.unpack_from('<I',data,12)[0]
    document=json.loads(data[20:20+json_length])
    for animation in document.get('animations',[]):
        channels = []
        samplers = []
        for channel in animation['channels']:
            node = document['nodes'][channel['target']['node']]
            if node.get('name') in ('neck', 'head'):
                continue
            sampler = animation['samplers'][channel['sampler']]
            sampler['interpolation'] = 'LINEAR'
            channel['sampler'] = len(samplers)
            samplers.append(sampler)
            channels.append(channel)
        animation['channels'] = channels
        animation['samplers'] = samplers
    encoded=json.dumps(document,separators=(',',':')).encode('utf-8')
    encoded+=b' '*((-len(encoded))%4)
    remainder=data[20+json_length:]
    total=20+len(encoded)+len(remainder)
    Path(path).write_bytes(struct.pack('<III',0x46546C67,2,total)+
                           struct.pack('<II',len(encoded),0x4E4F534A)+encoded+remainder)


def export_character(obj,rig,path,clips):
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    rig.select_set(True)
    bpy.context.view_layer.objects.active=rig
    # Enum values must exist on this installed Blender, rather than silently using
    # a legacy 4.x exporter identifier.
    props=bpy.ops.export_scene.gltf.get_rna_type().properties
    kwargs=dict(filepath=str(path),use_selection=True,export_yup=True,
                export_animations=True,export_nla_strips=True,
                export_cameras=False,export_lights=False,export_apply=False,
                export_skins=True,export_texcoords=True,export_normals=True)
    sampling_key='export_sampling' if 'export_sampling' in props else 'export_force_sampling'
    if sampling_key not in props:
        raise RuntimeError('Installed glTF exporter has no sampling option')
    kwargs[sampling_key]=True
    if 'export_frame_range' in props:
        kwargs['export_frame_range']=False
    if 'export_negative_frame' in props:
        kwargs['export_negative_frame']='SLIDE'
    for key,value in [('export_format','GLB'),('export_vertex_color','ACTIVE'),('export_animation_mode','NLA_TRACKS')]:
        if key in props:
            valid=[item.identifier for item in props[key].enum_items]
            if valid and value not in valid:
                raise RuntimeError(f'{key}: {value} unavailable; got {valid}')
            # Dynamic exporter enums may expose an empty RNA list outside a UI
            # context; operator validation remains authoritative for those.
            kwargs[key]=value
    bpy.ops.export_scene.gltf(**kwargs)
    _normalise_psx_glb(path)
    bpy.context.view_layer.objects.active=rig
    bpy.ops.object.mode_set(mode='EDIT')
    measured_roll={name:float(rig.data.edit_bones[name].roll) for name in ['neck','head']}
    bpy.ops.object.mode_set(mode='OBJECT')
    points=[v.co for v in obj.data.vertices]
    return dict(triangles=len(obj.data.polygons),vertices=len(points),
                bones=[b.name for b in rig.data.bones],clips=clips,
                bone_roll=measured_roll,
                aabb_godot=[min(v.x for v in points),min(v.z for v in points),min(-v.y for v in points),
                            max(v.x for v in points),max(v.z for v in points),max(-v.y for v in points)],
                facing='Blender -Y; Godot +Z',fps=30,atlas='silas_vance_atlas_256.png')
