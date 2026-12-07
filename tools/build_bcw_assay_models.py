"""BC&W architectural and furnace GLBs, baked in Blender/Cycles without touching shared models."""
import math
from pathlib import Path
import sys

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_interior_hero_props import ROOT, MATERIALS, bake, joined, part, converted, box, rod, turned
from build_miller_mercantile_shell import timber

TOWN = ROOT / 'assets/textures/town_v2'
WINDOW = (1.904, .745, 2.252, .608)


def material(name, stem):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    tree = mat.node_tree
    bsdf = tree.nodes.get('Principled BSDF')
    for suffix in ('albedo','normal','roughness'):
        node = tree.nodes.new('ShaderNodeTexImage')
        node.image = bpy.data.images.load(str(TOWN / f'{stem}_{suffix}.png'), check_existing=True)
        node.image.colorspace_settings.name = 'sRGB' if suffix == 'albedo' else 'Non-Color'
        node.image.pack()
        node.interpolation = 'Closest'
        if suffix == 'albedo':
            tree.links.new(node.outputs['Color'], bsdf.inputs['Base Color'])
        elif suffix == 'normal':
            norm = tree.nodes.new('ShaderNodeNormalMap')
            norm.inputs['Strength'].default_value = .39
            tree.links.new(node.outputs['Color'], norm.inputs[0])
            tree.links.new(norm.outputs['Normal'], bsdf.inputs['Normal'])
        else:
            tree.links.new(node.outputs['Color'], bsdf.inputs['Roughness'])
    MATERIALS[name] = mat,0


def polygon(name, vertices, faces, finish):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([converted(p) for p in vertices], [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    uv = mesh.uv_layers.new().data
    part(name,finish)
    for face in mesh.polygons:
        axis = max(range(3),key=lambda i:abs(face.normal[i]))
        for li in face.loop_indices:
            x,y,z = vertices[mesh.loops[li].vertex_index]
            u,v = ((z,y),(x,z),(x,y))[axis]
            uv[li].uv = (u*1.48,v*1.48)


def strip(name, points, backs, finish):
    polygon(name,points+backs,[(0,1,2,3),(7,6,5,4),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)],finish)


def arch(cx):
    _,r,spring,rise = WINDOW
    for i in range(12):
        a,b = math.pi*i/12,math.pi*(i+1)/12
        def point(angle,wide=0,z=-4.99):
            return cx+(r+wide)*math.cos(angle),spring+(rise+wide)*math.sin(angle),z
        p,q=point(a),point(b)
        strip('Shaped plaster spandrel',[p,q,(q[0],3.6,-4.99),(p[0],3.6,-4.99)],
              [(v[0],v[1],-4.70) for v in (p,q,(q[0],3.6,-4.99),(p[0],3.6,-4.99))],'Lime plaster')
        face=[point(a,0,-4.66),point(b,0,-4.66),point(b,.13,-4.66),point(a,.13,-4.66)]
        strip('Brick arch voussoir',face,[(p[0],p[1],-4.98) for p in face], 'Pressed brick')
    for s in (-1,1):
        timber('Recessed window jamb',(cx+s*r,1.846,-4.838),(.105,.812,.367),'Pressed brick',.009)
    timber('Dressed stone sill',(cx,1.414,-4.801),(1.73,.106,.51),'Dressed stone',.018)
    for off in (-.371,0,.371):
        height = spring+rise*math.sqrt(1-(off/r)**2)-1.42
        timber('Walnut mullion',(cx+off,1.42+height/2,-4.93),(.035,height,.046),'Oiled walnut')
    timber('Walnut sash rail',(cx,2.15,-4.91),(1.49,.042,.075),'Oiled walnut')


def shell():
    for i in range(10):
        timber('Wide pine floor course',(0,-.065,-4.23+i*.94),(6.8,.13,.94),'Mill floor',texel=.78)
    for x in (-.94,0,.94):
        for z in (-4.45,-4.0,-3.55):
            timber('Dressed vestibule flag',(x,.009,z),(.933,.032,.443),'Dressed stone',.004)
    for i in range(4):
        timber('Ceiling deck',(0,3.65,-3.525+i*2.35),(6.8,.10,2.35),'Lime plaster',texel=1.95)
        timber('Rear masonry',(i*1.70-2.55,1.8,4.79),(1.70,3.60,.18),'Lime plaster',texel=2.0)
    for s in (-1,1):
        for i in range(5):
            timber('Side masonry',(s*3.49,1.8,-3.76+i*1.88),(.18,3.6,1.88),'Lime plaster',texel=2.0)
        timber('Walnut wainscot',(s*3.358,.48,0),(.078,.96,9.4),'Oiled walnut')
        timber('Wainscot moulding',(s*3.311,1.01,0),(.107,.071,9.4),'Oiled walnut',.014)
        timber('Side skirting',(s*3.32,.094,0),(.113,.188,9.4),'Oiled walnut',.014)
        timber('Side cornice',(s*3.32,3.491,0),(.181,.177,9.4),'Oiled walnut',.021)
        for z in (-3.51,-.41,2.51):
            timber('Pilaster plinth',(s*3.25,.165,z),(.285,.33,.54),'Dressed stone',.018)
            for course in range(16):
                timber('Revealed pilaster brick',(s*3.274,.411+course*.192,z),(.252,.185,.435 if course%2 else .465),
                       'Pressed brick',.003)
            timber('Pilaster corbel',(s*3.251,3.481,z),(.313,.128,.52),'Dressed stone',.016)
    for z in (-3.51,-1.95,-.41,1.10,2.51,3.96):
        timber('Heavy crossbeam',(0,3.464,z),(6.8,.258,.215),'Oiled walnut',.025)
    for x in (-2.05,0,2.05):
        timber('Longitudinal coffer rib',(x,3.512,0),(.143,.164,9.4),'Oiled walnut',.014)
    for z in (-4.61,4.61):
        timber('End cornice',(0,3.49,z),(6.8,.18,.17),'Oiled walnut',.017)
    timber('Rear wainscot',(0,.48,4.656),(6.80,.96,.079),'Oiled walnut')
    timber('Rear moulding',(0,1.01,4.61),(6.80,.074,.104),'Oiled walnut',.013)
    for s in (-1,1):
        for a,b in ((.62,1.159),(2.649,3.4)):
            timber('Brick face pier',(s*(a+b)/2,1.8,-4.845),(b-a,3.6,.29),'Pressed brick')
        cx=s*WINDOW[0]
        timber('Brick window base',(cx,.709,-4.847),(1.49,1.418,.294),'Pressed brick')
        timber('Front walnut panel',(cx,.52,-4.683),(1.69,1.02,.095),'Oiled walnut',.008)
        arch(cx)
        timber('Door casing',(s*.643,1.477,-4.666),(.139,2.955,.105),'Oiled walnut',.013)
    timber('Closed walnut door',(0,1.151,-4.81),(1.24,2.302,.24),'Oiled walnut',.014)
    for y in (.59,1.70):
        timber('Raised door panel',(0,y,-4.673),(.93,.72,.049),'Oiled walnut',.035)
    timber('Transom lintel',(0,2.378,-4.81),(1.26,.12,.27),'Oiled walnut',.017)
    timber('Door masonry head',(0,3.268,-4.83),(1.24,.664,.26),'Pressed brick')
    for x in (-.30,0,.30):
        timber('Transom glazing bar',(x,2.688,-4.83),(.032,.52,.06),'Oiled walnut')


def furnace():
    # Front is local +X. Door, ash draught and hood read as different functions.
    timber('Raised stone hearth',(.06,.068,0),(1.40,.136,1.59),'Dressed stone',.019)
    timber('Masonry core',(-.08,.826,0),(1.015,1.40,1.22),'Pressed brick',.028)
    for level in range(9):
        y=.216+level*.146
        for side in (-1,1):
            span=.39 if level%2 else .318
            timber('Recessed front brickwork',(.45,y,side*(.60-span*.5)),(.092,.135,span),'Pressed brick',.004)
        if level in (0,3,7,8):
            timber('Muffle cross course',(.46,y,0),(.14,.133,1.23),'Pressed brick',.008)
    timber('Top brick cap',(-.02,1.532,0),(1.17,.132,1.36),'Pressed brick',.018)
    timber('Cast ash draught',(.548,.436,0),(.079,.247,.49),'Cast iron',.019)
    for z in [-.18,-.09,0,.09,.18]:
        timber('Ash gate air slot',(.595,.435,z),(.025,.10,.023),'Black inset')
    outline=[(-.35,.69),(.35,.69),(.35,1.035)]
    outline.extend((.35*math.cos(i*math.pi/10),1.035+.31*math.sin(i*math.pi/10)) for i in range(1,11))
    ring=[(.589,y,z) for z,y in outline]
    n=len(ring)
    polygon('Arched cast-iron muffle door',ring+[(.507,y,z) for _,y,z in ring],
            [tuple(range(n)),tuple(range(n,2*n))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)],'Cast iron')
    timber('Warm seam below muffle',(.595,.703,0),(.016,.019,.52),'Furnace seam')
    for z in (-.279,.275):
        for y in (.82,1.075):
            rod('Riveted hinge or latch',(.588,y,z),(.654,y,z),.034,'Cast iron',8)
    rod('Iron door latch',(.645,.916,.04),(.645,.916,.32),.025,'Cast iron',8)
    hood=[(x,1.915,z) for x,z in ((-.62,-.71),(.68,-.71),(.68,.71),(-.62,.71))]
    top=[(x,2.52,z) for x,z in ((-.43,-.19),(-.09,-.19),(-.09,.19),(-.43,.19))]
    strip('Riveted taper exhaust hood',hood,top,'Cast iron')
    timber('Cast hood lip',(.03,1.928,0),(1.35,.071,1.46),'Cast iron',.012)
    for z in (-.62,.62):
        rod('Hood stay',(-.46,1.51,z),(-.47,1.948,z),.020,'Cast iron',8)
    timber('Flue riser',(-.263,3.054,0),(.317,1.10,.352),'Cast iron',.012)
    timber('Flue ceiling collar',(-.263,3.554,0),(.46,.063,.47),'Cast iron',.016)
    for i in range(2):
        z=-.45-i*.112
        for s in (-1,1):
            rod('Long iron tongs',(.58,1.79-i*.09,z+s*.029),(.63,.816-i*.061,z+s*.076),.012,'Cast iron',6)
    for i in range(3):
        turned('Fireclay crucible',(.68,.134,-.44+i*.21),[(0,.045,.045),(.132,.066,.066),(.145,.065,.065),
                (.141,.052,.052),(.038,.037,.037)],'Fireclay',10)
    turned('Coal hod',(.05,.066,.91),[(0,.13,.13),(.269,.18,.18),(.286,.18,.18),(.277,.153,.153),
           (.082,.107,.107)],'Cast iron',12)
    for i in range(6):
        timber('Coal fragment',(.02+math.cos(i*2.4)*.084,.264,.91+math.sin(i*2.4)*.107),(.077,.062,.088),'Black inset',.015)
    for z in (-.29,-.06,.17):
        timber('Ingot mould foot',(.23,1.646,z),(.276,.062,.104),'Cast iron',.011)
        timber('Ingot mould hollow',(.23,1.679,z),(.193,.013,.068),'Black inset',.008)


def build(name, fn, dest):
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)
    fn()
    mesh = joined(name)
    bake(mesh)
    dest.parent.mkdir(parents=True, exist_ok=True)
    result=bpy.ops.export_scene.gltf(filepath=str(dest),use_selection=True,export_format='GLB',
                                    export_animations=False,export_vertex_color='ACTIVE')
    assert 'FINISHED' in result
    print(f'PASS: {name}; {len(mesh.data.polygons)} triangles; baked Cycles corner AO',flush=True)


def main():
    for name,stem in (('Mill floor','plank'),('Oiled walnut','mahogany'),('Lime plaster','surfaces/lime_plaster'),
                      ('Pressed brick','brick'),('Dressed stone','stone'),('Cast iron','surfaces/cast_iron'),
                      ('Fireclay','surfaces/worn_enamel')):
        material(name,stem)
    for name,color in (('Furnace seam',(.27,.046,.011,1)),('Black inset',(.027,.020,.016,1))):
        mat=bpy.data.materials.new(name)
        mat.diffuse_color=color
        MATERIALS[name]=mat,0
    build('BCW Assay Shell',shell,ROOT/'assets/models/town/interiors/bcw_assay_shell.glb')
    if '--shell-only' not in sys.argv:
        build('BCW Brick Muffle Furnace',furnace,ROOT/'assets/models/props/town_interiors/hero_assay_furnace_1890.glb')


if __name__ == '__main__':
    main()
