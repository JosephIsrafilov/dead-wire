"""Build the Phase 0 prop bank. No game scenes are opened or edited."""
import math
from pathlib import Path
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_interior_hero_props as meshkit
from build_interior_hero_props import ROOT, OUTPUT, MATERIALS, bake, box, converted, joined, part, rod, turned

CACHE = ROOT / ".dream-loop/goal_overhaul"


def new_material(name, color, roughness, metal=0, tile=0, image=None):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = color
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metal
    if image:
        tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
        tex.image = image
        tex.interpolation = "Closest"
        mat.node_tree.links.new(tex.outputs["Color"], shader.inputs["Base Color"])
    if color[3] < 1:
        shader.inputs["Alpha"].default_value = color[3]
    MATERIALS[name] = mat, tile
    return mat


def materials():
    meshkit.ATLAS = CACHE / "kit_atlas_256.png"
    meshkit.materials()
    atlas = bpy.data.images.load(str(meshkit.ATLAS), check_existing=True)
    for tile, name, rough, metal in ((9, "Milk glass", .39, 0), (10, "Green enamel", .47, 0),
                                    (12, "Leather", .78, 0), (13, "Paper edge", .83, 0)):
        new_material(name, (1, 1, 1, 1), rough, metal, tile, atlas)
    paper = bpy.data.images.load(str(CACHE / "ledger_256.png"), check_existing=True)
    paper.pack()
    new_material("Ruled day book", (1, 1, 1, 1), .86, image=paper)


def patch(name, points, kind, uvs=None):
    mesh = bpy.data.meshes.new(name)
    n = len(points)
    mesh.from_pydata([converted(p) for p in points], [], [(i, i+1, i+3, i+2) for i in range(0, n-2, 2)])
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    layer = mesh.uv_layers.new()
    for loop in mesh.loops:
        i = loop.vertex_index
        layer.data[loop.index].uv = uvs[i] if uvs else (i // 2 / (n // 2 - 1), i % 2)
    part(name, kind)
    return obj


def ledger():
    box("Tooled leather cover", (0,.012,0), (.56,.024,.354), "Leather", .007)
    box("Gilt lower cover line", (0,.023,.176), (.52,.004,.005), "Brass")
    for sign in (-1, 1):
        box("Sewn signatures", (sign*.132,.031,0), (.253,.020,.329), "Paper edge", .004)
    x = [-.262,-.215,-.160,-.108,-.054,0,.054,.108,.160,.215,.262]
    y = [.044,.049,.054,.062,.067,.047,.065,.060,.054,.048,.043]
    points = [(a,h+tilt,b) for a,h in zip(x,y) for b,tilt in ((-.165,.002),(.165,0))]
    uvs = [((a-x[0])/(x[-1]-x[0]), 1-i%2) for i,(a,_,_) in enumerate(points)]
    obj = patch("Two curved ruled pages", points, "Ruled day book", uvs)
    # Full-spread print, not quarter-tile UVs like the mixed material atlas.
    for loop in obj.data.loops:
        obj.data.uv_layers.active.data[loop.index].uv = uvs[loop.vertex_index]
    box("Ribbon marker", (.087,.038,-.178), (.015,.004,.042), "Leather")


def chain(top, bottom, x=0):
    for i in range(6):
        y = top - (top-bottom)*i/5
        bpy.ops.mesh.primitive_torus_add(major_segments=8, minor_segments=4, major_radius=.020,
                                         minor_radius=.004, location=converted((x,y,0)),
                                         rotation=(math.pi/2,0,0) if i%2 else (0,math.pi/2,0))
        obj = bpy.context.object
        obj.scale = (.72,1.33,1) if i%2 else (1,1.33,.72)
        part("Oval link", "Brass")


def milkglass():
    chain(.93,.71)
    turned("Cast ceiling rose", (0,0,0), [(.940,.018,.018),(.961,.059,.059),(.980,.067,.067)], "Brass", 10)
    turned("Oil fount", (0,0,0), [(.20,.043,.043),(.22,.106,.106),(.30,.123,.123),(.36,.075,.075),
                                     (.39,.054,.054)], "Brass", 14)
    turned("Milk glass dome", (0,0,0), [(.378,.194,.194),(.395,.205,.205),(.454,.183,.183),
                                           (.513,.130,.130),(.533,.070,.070)], "Milk glass", 16)
    turned("Dome bead", (0,0,0), [(.371,.193,.193),(.384,.199,.199)], "Brass", 16)
    for s in (-1,1):
        arch = [(s*x,y,0) for x,y in ((.065,.244),(.223,.305),(.242,.456),(.157,.629),(.035,.698),(0,.702))]
        for a,b in zip(arch,arch[1:]):
            rod("Brass harp",a,b,.009,"Brass",6)
    rod("Harp coupler",(0,.687,0),(0,.734,0),.029,"Brass",8)


def green_pendant():
    turned("Escutcheon", (0,0,0), [(.820,.012,.012),(.83,.066,.066),(.85,.072,.072)], "Brass",14)
    rod("Cloth-wrapped flex", (0,.39,0),(0,.834,0),.006,"Twine")
    turned("Brass shade collar", (0,0,0),[(.288,.055,.055),(.334,.043,.043),(.394,.026,.026)],"Brass",12)
    # Turn the shade lip back inward; leave the underside open around the lamp bulb.
    turned("Spun green shade", (0,0,0),[(.335,.056,.056),(.297,.077,.077),(.209,.238,.238),(.192,.247,.247),
                                         (.183,.237,.237),(.199,.224,.224),(.285,.071,.071)],"Green enamel",20)
    turned("Ivory lamp globe", (0,0,0),[(.096,.025,.025),(.113,.067,.067),(.174,.079,.079),
                                         (.228,.056,.056),(.257,.024,.024)],"Milk glass",12)


def beam(name, a, b, width, depth, material):
    va,vb = Vector(converted(a)),Vector(converted(b))
    center = tuple((x+y)/2 for x,y in zip(a,b))
    obj = box(name, center, (width,(va-vb).length,depth), material)
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = (vb-va).to_track_quat("Z","Y")
    return obj


def display_case():
    box("Stepped oak plinth", (0,.033,0),(1.09,.066,.60),"Oak",.015)
    box("Felt display bed", (0,.080,0),(.99,.035,.51),"Twine")
    for x in (-.52,.52):
        for z,y in ((-.275,.304),(.275,.185)):
            box("Finger-jointed stile",(x,y/2,z),(.048,y,.047),"Oak",.005)
        beam("Raked cap rail",(x,.306,-.277),(x,.185,.277),.043,.040,"Oak")
        patch("Side glazing",[(x,.064,-.262),(x,.306,-.262),(x,.064,.262),(x,.185,.262)],"Glass")
    for z,y in ((-.275,.305),(.275,.186)):
        box("Oak cross rail",(0,y,z),(1.066,.035,.036),"Oak",.004)
        patch("Vertical glazing",[(-.50,.066,z),(-.50,y,z),(.50,.066,z),(.50,y,z)],"Glass")
    patch("Sloping display lid",[(-.512,.305,-.27),(-.512,.186,.27),(.512,.305,-.27),(.512,.186,.27)],"Glass")
    for x in (-.28,.28):
        box("Felt tray",(x,.106,0),(.43,.025,.37),"Twine",.009)
        for z in (-.173,.173):
            box("Removable tray lip",(x,.122,z),(.433,.025,.020),"Oak")
        for dx in (-.210,.210):
            box("Tray end",(x+dx,.122,0),(.018,.025,.36),"Oak")
    for x in (-.32,.32):
        box("Lid hinge plate",(x,.311,-.269),(.082,.013,.064),"Brass")


def desk():
    box("Old walnut top",(0,.767,0),(1.47,.063,.724),"Mahogany",.017)
    box("Leather blotter",(0,.804,.035),(.53,.014,.37),"Leather",.006)
    box("Kneehole back",(0,.497,-.293),(.66,.39,.05),"Mahogany")
    for x in (-.507,.507):
        box("Drawer pedestal",(x,.40,0),(.391,.65,.59),"Mahogany",.009)
        box("Moulded foot plinth",(x,.076,0),(.43,.081,.646),"Mahogany",.012)
        box("Flanking fielded panel",(x*1.398,.41,0),(.028,.49,.43),"Oak",.011)
        for y in (.214,.397,.575):
            box("Raised drawer front",(x,y,.302),(.321,.145,.042),"Oak",.012)
            box("Brass backplate",(x,y,.327),(.091,.045,.012),"Brass")
            rod("Drop pull",(x-.026,y,.340),(x+.026,y,.340),.010,"Brass",6)
    box("Raised writing gallery",(0,.932,-.286),(1.411,.086,.123),"Mahogany",.012)
    for x in (-.663,0,.663):
        box("Gallery divider",(x,.873,-.282),(.042,.125,.138),"Mahogany")
    box("Gallery bead",(0,.980,-.286),(1.43,.026,.129),"Oak")


def cabinet():
    box("Stepped cupboard base",(0,.061,0),(1.04,.122,.514),"Mahogany",.013)
    box("Boarded back",(0,.89,-.222),(.913,1.59,.037),"Mahogany")
    for x in (-.471,.471):
        box("Case side",(x,.875,0),(.055,1.59,.45),"Mahogany",.006)
    for y in (.178,.531,.899,1.241,1.581):
        box("Shelf and nosing",(0,y,-.007),(.893,.039,.421),"Oak",.004)
    for y in (1.648,1.693,1.721):
        box("Built-up crown",(0,y,0),(1.001+(y-1.65),.045,.49+(y-1.65)),"Mahogany",.008)
    for x in (-.221,.221):
        for y in (.246,.423):
            box("Lower labelled drawer",(x,y,.231),(.406,.126,.037),"Oak",.011)
            box("Drawer bail plate",(x,y,.253),(.082,.045,.013),"Brass")
            rod("Drawer bail",(x-.023,y,.264),(x+.023,y,.264),.009,"Brass",6)
        patch("Glazed door",[(x-.201,.535,.229),(x-.201,1.62,.229),(x+.201,.535,.229),(x+.201,1.62,.229)],"Glass")
        for xx in (x-.201,x,x+.201):
            box("Door stile",(xx,1.075,.235),(.027,1.11,.042),"Mahogany")
        for y in (.538,.899,1.241,1.611):
            box("Glazing bar",(x,y,.234),(.422,.026,.04),"Mahogany")
    for x in (-.060,.060):
        rod("Door turn",(x,.777,.249),(x,.777,.275),.014,"Brass",8)


def barrel_crate():
    x,z = -.345,-.065
    turned("Oak staves",(x,0,z),[(.03,.243,.243),(.128,.273,.273),(.387,.299,.299),(.635,.271,.271),
                                  (.717,.242,.242)],"Oak",16)
    for y,r in ((.105,.270),(.219,.287),(.541,.287),(.657,.265)):
        turned("Shrunk iron hoop",(x,0,z),[(y-.018,r,r),(y+.018,r+.003,r+.003)],"Iron",16)
    turned("Inset coopered lid",(x,0,z),[(.708,.228,.228),(.720,.228,.228)],"Oak",16)
    for dx in (-.13,-.045,.045,.13):
        length = math.sqrt(.224**2-dx**2)*2
        box("Lid plank seam",(x+dx,.721,z),(.003,.002,length),"Mahogany")
    for i in range(4):
        y=.053+i*.104
        for zz in (-.277,.277):
            box("Crate face board",(.345,y,zz),(.52,.100,.026),"Oak")
        for xx in (.09,.60):
            box("Crate end board",(xx,y,0),(.027,.100,.527),"Oak")
        box("Top crate slat",(.345,.422,-.205+i*.137),(.52,.024,.134),"Oak")
    for xx in (.103,.586):
        for zz in (-.297,.297):
            box("Nailed crate cleat",(xx,.213,zz),(.054,.429,.028),"Mahogany")
    beam("Diagonal shipping brace",(.128,.051,.299),(.556,.374,.299),.063,.031,"Mahogany")
    box("Paper shipping ticket",(.395,.308,.296),(.122,.074,.008),"Paper edge")


def screen_panel(i, center, angle):
    def point(x,y,z):
        return (center[0]+x*math.cos(angle)+z*math.sin(angle), y, center[1]-x*math.sin(angle)+z*math.cos(angle))
    for x in (-.251,.251):
        beam("Walnut upright",point(x,.021,0),point(x,1.631,0),.045,.046,"Mahogany")
        turned("Small finial",point(x,0,0),[(1.615,.024,.024),(1.66,.034,.034),(1.695,.011,.011)],"Oak",8)
    for y in (.212,.745,1.573):
        beam("Screen cross rail",point(-.253,y,0),point(.253,y,0),.049,.047,"Oak")
    for cols in ((-.224,-.148,-.074,0,.073,.147,.222),):
        points = [point(x,y,(.007 if j%2 else -.006)*(1 if y==.218 else .65))
                  for j,x in enumerate(cols) for y in (.218,1.558)]
        patch("Folded woven privacy cloth",points,"Twine")
    x = .249 if i != 2 else -.249
    for y in (.442,1.355):
        a,b = point(x,y-.040,.030),point(x,y+.040,.030)
        rod("Screen hinge pin",a,b,.013,"Brass",8)


def screen():
    screen_panel(0,(-.46,-.095),.44)
    screen_panel(1,(0,0),-.35)
    screen_panel(2,(.46,-.095),.44)


def stool():
    turned("Round dished oak seat",(0,0,0),[(.452,.169,.169),(.463,.192,.192),(.491,.197,.197),
                                           (.509,.183,.183),(.513,.16,.16)],"Oak",20)
    for x in (-1,1):
        for z in (-1,1):
            foot=(x*.157,.016,z*.157)
            obj = turned("Splayed turned leg", foot, [(0,.020,.020),(.07,.024,.024),(.16,.017,.017),
                          (.245,.024,.024),(.289,.032,.032),(.342,.024,.024),(.465,.036,.036)],"Oak",10)
            axis=Vector(converted((-x*.057,.465,-z*.057)))
            obj.rotation_mode="QUATERNION"
            obj.rotation_quaternion=axis.to_track_quat("Z","Y")
    for x in (-.135,.135):
        rod("Stretcher",(x,.187,-.135),(x,.187,.135),.017,"Mahogany",8)
    for z in (-.136,.136):
        rod("Cross stretcher",(-.135,.205,z),(.135,.205,z),.017,"Mahogany",8)


KIT = {"kit_open_ledger_1890": ledger, "kit_hanging_lamp_milkglass": milkglass,
       "kit_pendant_green_shade": green_pendant, "kit_glass_display_case": display_case,
       "kit_victorian_desk": desk, "kit_glazed_cabinet": cabinet, "kit_barrel_and_crate": barrel_crate,
       "kit_privacy_screen": screen, "kit_wooden_stool": stool}


def build(name, shape):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    shape()
    glass = [obj for obj in meshkit.PARTS if obj.data.materials[0].name == "Glass"]
    meshkit.PARTS[:] = [obj for obj in meshkit.PARTS if obj not in glass]
    for obj in glass:
        obj.hide_render = True
    body = joined(name)
    bake(body)
    pieces = [body]
    if glass:
        meshkit.PARTS.extend(glass)
        panes = joined("Glazing")
        panes.hide_render = False
        # Glazing must not cast false solid occlusion onto the interior shelves.
        ao = panes.data.color_attributes.new(name="AmbientOcclusion", type="BYTE_COLOR", domain="CORNER")
        for corner in ao.data:
            corner.color = (1,1,1,1)
        panes.data.color_attributes.active_color = ao
        pieces.append(panes)
    tris = sum(len(obj.data.polygons) for obj in pieces)
    if tris > 1200:
        raise RuntimeError(f"{name}: {tris} triangles exceeds the 1200 cap")
    for obj in pieces:
        obj.select_set(True)
    result = bpy.ops.export_scene.gltf(filepath=str(OUTPUT / f"{name}.glb"), use_selection=True,
        export_animations=False, export_format="GLB", export_vertex_color="ACTIVE")
    if "FINISHED" not in result:
        raise RuntimeError(name)
    print(f"PASS: {name}: {tris}/1200 triangles; Cycles corner AO", flush=True)


def main():
    OUTPUT.mkdir(parents=True, exist_ok=True)
    materials()
    names = sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
    for name in names or KIT:
        build(name, KIT[name])


if __name__ == "__main__":
    main()
