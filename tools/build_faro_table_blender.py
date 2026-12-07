"""Build the Copper Mule Faro table with a sewn rail, permanent props and baked AO.

Run build_faro_table_textures.py first. Blender's ground plane uses -Y as Godot's +Z.
"""
from pathlib import Path
import math
import sys

import bmesh
import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from office_blender_look import bake_vertex_ao

ROOT = Path(__file__).resolve().parents[1]
TEXTURES = ROOT / "assets/textures/town_v2"
OUTPUT = ROOT / "assets/models/town/faro_table_1890.glb"


class TableMesh:
    def __init__(self):
        self.points = []
        self.faces = []
        self.materials = []

    def part(self, vertices, faces, finish):
        first = len(self.points)
        self.points.extend((x, -depth, height) for x, depth, height in vertices)
        self.faces.extend(tuple(first + v for v in reversed(face)) for face in faces)
        self.materials.extend([finish] * len(faces))

    def box(self, center, size, finish):
        x, d, z = center
        a, b, c = (v * .5 for v in size)
        self.part([(x+xx, d+dd, z+zz) for zz in (-c,c) for xx,dd in
                   ((-a,-b),(a,-b),(a,b),(-a,b))],
                  [(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)], finish)

    def rings(self, center, profile, finish, sides=8, power=1.0, cap=False):
        x, d = center
        vertices = []
        for level, rx, rd in profile:
            for spoke in range(sides):
                angle = math.tau * spoke / sides
                a, b = math.cos(angle), math.sin(angle)
                vertices.append((x + rx*math.copysign(abs(a)**power,a),
                                 d + rd*math.copysign(abs(b)**power,b), level))
        faces = []
        for ring in range(len(profile)-1):
            for i in range(sides):
                j = (i+1) % sides
                base = ring*sides
                faces.append((base+i,base+j,base+j+sides,base+i+sides))
        if cap:
            if len(profile) > 1:
                faces.append(tuple(reversed(range(sides))))
            faces.append(tuple(range(len(vertices)-sides,len(vertices))))
        self.part(vertices, faces, finish)


def build(table):
    # Roughed mahogany trestle and turned shoulders under the shaped top.
    table.rings((0,0), [(.704,.95,.510),(.749,1.02,.552),(.787,1.03,.566)], 0, 24, .56, True)
    for x in (-.53,.53):
        table.rings((x,0), [(.025,.17,.32),(.090,.18,.34),(.16,.105,.113),
                            (.26,.069,.078),(.315,.128,.137),(.405,.099,.107),(.55,.057,.068),
                            (.59,.120,.14),(.706,.150,.185)], 0, 8, .73, True)
    table.box((0,0,.191),(1.19,.118,.13),0)
    table.box((0,-.292,.078),(1.22,.043,.035),2)
    table.rings((0,0),[(.785,1.03,.565),(.811,1.036,.571),
                      (.842,1.001,.542),(.837,.941,.489),(.813,.910,.463)],1,24,.56)
    table.rings((0,0),[(.793,1.035,.57),(.802,1.037,.569)],2,24,.56)
    table.rings((0,0),[(.813,.923,.482)],3,24,.56,True)
    # The inlaid plan has its own UV island, laid over the plain apron of baize.
    table.part([(-.57,-.430,.815),(.65,-.430,.815),(.65,.160,.815),(-.57,.160,.815)],[(0,1,2,3)],3)

    # Brass spring box, top loading card and open mouth.
    table.box((-.57,.282,.843),(.153,.204,.054),2)
    for dx in (-.075,.075):
        table.box((-.57+dx,.282,.875),(.015,.194,.056),2)
    table.box((-.57,.365,.877),(.14,.040,.05),2)
    table.box((-.57,.274,.870),(.134,.131,.010),1)
    table.box((-.57,.274,.880),(.106,.131,.006),4)

    # Thirteen brass rods across the casekeeper frame.
    table.box((.565,.318,.831),(.642,.213,.034),0)
    for d in (.215,.421):
        table.box((.565,d,.854),(.642,.020,.035),0)
    for x in (.248,.882):
        table.box((x,.318,.854),(.019,.209,.035),0)
    for rank in range(13):
        x = .277 + rank*.047
        table.part([(x-.002,.23,.861),(x+.002,.23,.861),(x+.002,.406,.861),(x-.002,.406,.861)],
                   [(0,1,2,3)],2)
    for x,d,levels in [(-.81,-.053,3),(-.74,-.059,2),(.835,-.10,3),(.744,-.108,2)]:
        table.rings((x,d),[(.814,.033,.033),(.814+levels*.008,.033,.033)],4,8,1.0,True)
    table.rings((.80,-.186),[(.813,.031,.031),(.824,.031,.031)],2,8,1.0,True)

    for x,d in ((-.37,-.84),(.52,-.77)):
        table.rings((x,d),[(.030,.19,.19),(.068,.20,.20),(.112,.105,.105),(.17,.052,.052),
                          (.29,.042,.042),(.35,.080,.080),(.442,.094,.094)],0,6,1.0,True)
        table.rings((x,d),[(.420,.204,.204),(.457,.216,.216),(.473,.208,.208)],0,10,1.0,True)


def material(name, rgba, rough, texture=None, metal=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    principled = nodes.get("Principled BSDF")
    principled.inputs["Base Color"].default_value = rgba
    principled.inputs["Roughness"].default_value = rough
    principled.inputs["Metallic"].default_value = metal
    if texture:
        node = nodes.new("ShaderNodeTexImage")
        node.image = bpy.data.images.load(str(TEXTURES / texture), check_existing=True)
        node.interpolation = "Closest"
        mat.node_tree.links.new(node.outputs["Color"], principled.inputs["Base Color"])
    return mat


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    table = TableMesh()
    build(table)
    mesh = bpy.data.meshes.new("Faro table")
    mesh.from_pydata(table.points, [], table.faces)
    mesh.update()
    obj = bpy.data.objects.new("Faro_Table_1890", mesh)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    for finish in (
        material("Mahogany", (.32,.17,.085,1), .62, "mahogany_albedo.png"),
        material("Morocco leather", (.075,.033,.020,1), .69),
        material("Tarnished brass", (.36,.206,.083,1), .48, metal=.63),
        material("Painted spade layout", (1,1,1,1), .94, "print/faro_layout_512.png"),
        material("Ivory checks", (.59,.42,.23,1), .69),
    ):
        mesh.materials.append(finish)
    for poly, finish in zip(mesh.polygons, table.materials):
        poly.material_index = finish

    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bmesh.ops.triangulate(bm, faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    triangles = len(mesh.polygons)
    if not 900 <= triangles <= 1400:
        raise ValueError(f"Table triangle budget exceeded: {triangles}")

    uv = mesh.uv_layers.new(name="Faro UV").data
    for poly in mesh.polygons:
        for idx in poly.loop_indices:
            p = mesh.vertices[mesh.loops[idx].vertex_index].co
            if poly.material_index == 3 and poly.center.z > .814:
                uv[idx].uv = ((.65-p.x)/1.22, (-p.y+.43)/.59)
            elif poly.material_index == 3:
                uv[idx].uv = (.5 + p.x*.08, .015 + p.y*.004)
            else:
                uv[idx].uv = (p.x*.66 + -p.y*.33, p.z*1.32 + -p.y*.38)
    bake_vertex_ao(obj)
    ao = mesh.color_attributes.active_color
    for face in mesh.polygons:
        if face.material_index in (0,4):
            tint = (.51,.38,.32) if face.material_index == 0 else (.75,.81,.88)
            if face.material_index == 4 and face.center.x > .65:
                tint = (.28,.44,.66)
            elif face.material_index == 4 and face.center.x < -.70:
                tint = (.68,.31,.27)
            for loop in face.loop_indices:
                value = ao.data[loop].color[0]
                ao.data[loop].color = (*[value * channel for channel in tint],1)

    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.separate(type="MATERIAL")
    bpy.ops.object.mode_set(mode="OBJECT")
    for part in bpy.context.selected_objects:
        part.name = "Faro " + part.data.materials[part.data.polygons[0].material_index].name
    bpy.ops.export_scene.gltf(filepath=str(OUTPUT), export_format="GLB", use_selection=True,
                             export_animations=False, export_vertex_color="ACTIVE")
    print(f"EXPORTED {OUTPUT} · {triangles} triangles · {len(bpy.context.selected_objects)} meshes")


if __name__ == "__main__":
    main()
