"""Build the five Day 1 hero props as meter-scale, vertex-AO Blender meshes."""
import math as m
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from office_blender_look import bake_vertex_ao

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "assets/models/props/town_interiors"
ATLAS = ROOT / ".dream-loop/goal_de_slop/hero_atlas_256.png"
MATERIALS = {}
PARTS = []


def converted(p):
    x, y, z = p
    return x, -z, y


def materials():
    atlas = bpy.data.images.load(str(ATLAS), check_existing=True)
    atlas.pack()
    for i, (name, rough, metal) in enumerate([
        ("Iron", .74, .55), ("Brass", .48, .60), ("Burlap", .94, 0), ("Oak", .77, 0),
        ("Mahogany", .73, 0), ("Paper", .93, 0), ("Twine", .95, 0), ("Steel", .66, .54),
        ("Copper", .55, .58), ("Glass", .19, 0),
    ]):
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        shader = mat.node_tree.nodes.get("Principled BSDF")
        shader.inputs["Roughness"].default_value = rough
        shader.inputs["Metallic"].default_value = metal
        if name == "Glass":
            shader.inputs["Base Color"].default_value = (.53, .70, .61, .23)
            shader.inputs["Alpha"].default_value = .23
        else:
            tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
            tex.image = atlas
            tex.interpolation = "Closest"
            mat.node_tree.links.new(tex.outputs["Color"], shader.inputs["Base Color"])
        MATERIALS[name] = mat, i


def part(name, kind):
    obj = bpy.context.object
    obj.name = name
    mat, tile = MATERIALS[kind]
    obj.data.materials.append(mat)
    mesh = obj.data
    if not mesh.uv_layers:
        mesh.uv_layers.new()
    uvs = mesh.uv_layers.active.data
    for poly in mesh.polygons:
        for li in poly.loop_indices:
            u, v = uvs[li].uv
            uvs[li].uv = ((tile % 4 + .045 + .91 * u) / 4, (3 - tile // 4 + .045 + .91 * v) / 4)
    PARTS.append(obj)
    return obj


def box(name, at, size, kind="Iron", chamfer=0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=converted(at))
    obj = bpy.context.object
    obj.scale = size[0], size[2], size[1]
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if chamfer:
        mod = obj.modifiers.new("Hand-filed edges", "BEVEL")
        mod.width = chamfer
        mod.segments = 1
        bpy.ops.object.modifier_apply(modifier=mod.name)
    return part(name, kind)


def rod(name, start, end, radius, kind="Brass", sides=8, top=None):
    a, b = Vector(converted(start)), Vector(converted(end))
    bpy.ops.mesh.primitive_cone_add(vertices=sides, radius1=radius, radius2=radius if top is None else top,
                                    depth=(b-a).length, location=(a+b)*.5)
    obj = bpy.context.object
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = (b-a).to_track_quat("Z", "Y")
    return part(name, kind)


def turned(name, at, profile, kind, sides=12, ripple=0):
    vertices, faces = [], []
    for k, (y, rx, rz) in enumerate(profile):
        for i in range(sides):
            a = i * m.tau / sides
            r = 1 + ripple * (m.cos(3*a + .55*k) + .45*m.sin(5*a - .42*k))
            vertices.append(converted((rx*m.cos(a)*r, y, rz*m.sin(a)*r)))
    faces.append(tuple(range(sides)))
    for k in range(len(profile)-1):
        for i in range(sides):
            j = (i+1) % sides
            faces.append((k*sides+i, (k+1)*sides+i, (k+1)*sides+j, k*sides+j))
    faces.append(tuple(range(len(vertices)-1,len(vertices)-sides-1,-1)))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = converted(at)
    bpy.context.view_layer.objects.active = obj
    uv = mesh.uv_layers.new().data
    for face in mesh.polygons:
        ids = [mesh.loops[i].vertex_index for i in face.loop_indices]
        wrap = 0 in [i % sides for i in ids] and sides-1 in [i % sides for i in ids]
        for li, idx in zip(face.loop_indices, ids):
            u = (sides if wrap and idx % sides == 0 else idx % sides) / sides
            uv[li].uv = u, idx // sides / (len(profile)-1)
    return part(name, kind)


def silhouette(name, x, outline, thick, kind="Iron"):
    """Extrude a hand-drawn profile in Godot Y/Z."""
    n = len(outline)
    mesh = bpy.data.meshes.new(name)
    verts = [converted((x + dx, y, z)) for dx in (-thick/2, thick/2) for y, z in outline]
    faces = [tuple(range(n-1,-1,-1)), tuple(range(n,2*n))]
    faces.extend((i,j,j+n,i+n) for i in range(n) for j in [(i+1)%n])
    mesh.from_pydata(verts, [], faces)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    uv = mesh.uv_layers.new().data
    for loop in mesh.loops:
        co = mesh.vertices[loop.vertex_index].co
        uv[loop.index].uv = (co.y * .52 + .49, co.z * .54)
    return part(name, kind)


def sack():
    turned("Slumped stitched burlap", (0,0,0), [(.008,.195,.165),(.065,.265,.213),(.16,.274,.225),
        (.31,.235,.195),(.46,.166,.138),(.55,.102,.081),(.59,.064,.061),(.66,.083,.069)], "Burlap", 12, .10)
    turned("Two turns of hemp", (0,0,0), [(.571,.071,.066),(.585,.078,.070),(.599,.071,.066)], "Twine", 10)
    rod("Whipping tail", (.047,.586,-.047), (.105,.511,-.104), .008, "Twine", 5)


def scale(at, analytic=False):
    x,y,z = at
    def pt(dx, dy, dz=0):
        return x+dx,y+dy,z+dz
    span = .205 if analytic else .219
    box("Shaped cast foot", pt(0,.024), (.43,.048,.26), "Mahogany" if analytic else "Iron", .010)
    turned("Turned pillar", at, [(0.049,.068,.049),(.076,.064,.046),(.107,.035,.030),
        (.292,.023,.023),(.337,.040,.041),(.362,.028,.029)], "Brass", 8)
    for side in [-1,1]:
        s = span*side
        rod("Tapered beam", pt(0,.338),pt(s,.345),.014,"Brass",6,.007)
        rod("Beam tension web",pt(0,.380),pt(s,.345),.008,"Brass",6)
        rod("Pan wire",pt(s,.345),pt(s,.147),.004,"Steel",5)
        turned("Spun copper pan",pt(s,0),[(.120,.039,.039),(.141,.091,.091),(.159,.107,.107),
            (.161,.094,.094),(.143,.063,.063)],"Brass" if analytic else "Copper",10)
    rod("Knife-edge pointer",pt(0,.111,-.028),pt(0,.338,-.028),.004,"Steel",6)


def scales_till():
    scale((.27,0,0))
    x = -.27
    box("Oak till foot", (x,.037,0),(.44,.074,.40),"Oak",.013)
    box("Stepped oak register", (x,.131,.047),(.403,.118,.31),"Oak",.014)
    box("Sloped brass key deck", (x,.128,-.079),(.344,.031,.191),"Brass",.006).rotation_euler.x = .32
    box("Till drawer", (x,.056,-.207),(.37,.053,.025),"Oak",.006)
    rod("Drawer pull", (x-.06,.059,-.228),(x+.06,.059,-.228),.013,"Brass",8)
    for row in range(2):
        for i in range(5):
            box("Register key",(x-.125+i*.063,.154+row*.023,-.135+row*.062),(.036,.013,.028),"Brass")


def safe():
    for x in [-.43,.43]:
        for z in [-.27,.27]:
            box("Cast foot",(x,.066,z),(.18,.13,.16),"Iron",.021)
    box("Safe body",(0,.65,.017),(1.10,1.06,.745),"Iron",.045)
    box("Chamfered crown",(0,1.181,.013),(1.15,.086,.785),"Iron",.026)
    box("Sill moulding",(0,.175,.008),(1.12,.078,.77),"Steel",.016)
    box("Rebated door lip",(0,.668,-.364),(.98,.924,.041),"Steel",.023)
    box("Recessed door",(0,.668,-.388),(.903,.847,.044),"Iron",.028)
    for y in [.34,.91]:
        box("Hinge strap",(.41,y,-.423),(.17,.073,.027),"Brass",.010)
        rod("Hinge barrel",(.493,y-.075,-.429),(.493,y+.076,-.429),.030,"Brass",10)
    rod("Dial bezel",(-.04,.70,-.41),(-.04,.70,-.478),.100,"Brass",16)
    rod("Combination dial",(-.04,.70,-.474),(-.04,.70,-.503),.069,"Steel",14)
    for i in range(12):
        a = i*m.tau/12
        box("Engraved dial graduation",(-.04+.080*m.cos(a),.70+.080*m.sin(a),-.480),
            (.010,.009,.004),"Iron")
    rod("Handle shank",(.232,.68,-.405),(.232,.68,-.50),.024,"Brass")
    rod("T-handle",(.145,.674,-.50),(.319,.687,-.50),.019,"Steel",8)


def balance():
    scale((0,.013,0), analytic=True)
    for x in [-.261,.261]:
        for z in [-.17,.17]:
            rod("Leveling foot",(x,.002,z),(x,.038,z),.027,"Brass",8,.019)
            box("Glazed cabinet post",(x,.254,z),(.022,.447,.024),"Mahogany")
    box("Cabinet base",(0,.041,0),(.567,.055,.406),"Mahogany",.012)
    for y in [.084,.469]:
        for z in [-.174,.174]:
            box("Case transverse rail",(0,y,z),(.55,.019,.028),"Mahogany")
        for x in [-.261,.261]:
            box("Case end rail",(x,y,0),(.028,.019,.34),"Mahogany")
    box("Case crown",(0,.486,0),(.569,.038,.397),"Mahogany",.010)
    for z in [-.177,.177]:
        box("Glass front or back",(0,.275,z),(.513,.371,.003),"Glass")
    for x in [-.262,.262]:
        box("Glass end",(x,.275,0),(.003,.371,.336),"Glass")


def press():
    left = [(.10,-.40),(.22,-.39),(.34,-.30),(.77,-.22),(1.19,-.19),
            (1.41,-.06),(1.51,.15),(1.46,.22),(1.27,-.015),(1.15,-.073),(.36,-.15),(.13,-.20)]
    for x in [-.54,.54]:
        box("Wide foundry shoe",(x,.077,.10),(.236,.155,1.02),"Iron",.022)
        silhouette("Scrolled front pillar",x,left,.116)
        silhouette("Scrolled back pillar",x,[(y,.32-z) for y,z in reversed(left)],.116)
        box("Arched-frame heel brace",(x,.327,.16),(.087,.124,.77),"Iron",.014)
        box("Machined slide rail",(x,.777,-.18),(.103,.089,1.37),"Steel",.012)
    box("Ribbed crosshead",(0,1.514,.158),(1.23,.17,.27),"Iron",.026)
    box("Movable bed",(0,.827,-.187),(.95,.093,1.40),"Iron",.017)
    box("Type chase",(0,.876,-.483),(.66,.028,.56),"Steel",.006)
    box("Ram platen",(0,1.145,.19),(.81,.10,.58),"Iron",.018)
    rod("Central lead screw",(0,1.19,.19),(0,1.63,.19),.050,"Steel",10)
    for i in range(6):
        rod("Machined thread",(0,1.215+i*.051,.19),(0,1.236+i*.051,.19),.061,"Iron",8)
    rod("Wheel arbor",(.39,1.06,.45),(.678,1.06,.45),.041,"Steel",10)


def flywheel():
    bpy.ops.mesh.primitive_torus_add(major_segments=24, minor_segments=5, major_radius=.373, minor_radius=.034,
                                     rotation=(0,m.pi/2,0))
    part("Cast wheel rim", "Iron")
    rod("Wheel hub",(-.046,0,0),(.045,0,0),.070,"Steel",10)
    for i in range(6):
        a=i*m.tau/6
        silhouette("Swept spoke",0,[(r*m.cos(a+t),r*m.sin(a+t)) for r,t in
            [(.041,-.34),(.20,-.10),(.37,.10),(.37,.22),(.19,.09),(.04,.31)]],.035)
    rod("Turned grip",(.022,.344,.133),(.179,.344,.133),.036,"Oak",8,.029)


def joined(name):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in PARTS:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = PARTS[0]
    bpy.ops.object.join()
    obj = bpy.context.object
    obj.name = name
    bpy.context.scene.cursor.location = (0,0,0)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    mesh = bmesh.new()
    mesh.from_mesh(obj.data)
    bmesh.ops.recalc_face_normals(mesh, faces=list(mesh.faces))
    bmesh.ops.triangulate(mesh, faces=list(mesh.faces))
    mesh.to_mesh(obj.data)
    mesh.free()
    obj.data.update()
    PARTS.clear()
    return obj


def bake(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    # Keep the established near-field corner bake as a local floor for the Cycles AO result.
    bake_vertex_ao(obj)
    mesh = obj.data
    local = mesh.color_attributes.active_color
    cycles = mesh.color_attributes.new(name="Baked AO", type="FLOAT_COLOR", domain="CORNER")
    mesh.color_attributes.active_color = cycles
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 24
    scene.world.light_settings.distance = .23
    bpy.ops.object.bake(type="AO", target="VERTEX_COLORS", use_clear=True)
    local = mesh.color_attributes["AmbientOcclusion"]
    for a, b in zip(local.data, cycles.data):
        shade = max(.39, min(a.color[0], .26 + .74*b.color[0]))
        a.color = shade, shade, shade, 1
    mesh.color_attributes.remove(cycles)
    mesh.color_attributes.active_color = mesh.color_attributes["AmbientOcclusion"]


def build(name, shape, budget, moving=False):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    shape()
    body = joined("Press Frame" if moving else name)
    meshes = [body]
    glass = None
    if name == "hero_assay_balance_1890":
        bpy.context.view_layer.objects.active = body
        body.select_set(True)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="DESELECT")
        bm = bmesh.from_edit_mesh(body.data)
        glass_slot = body.data.materials.find("Glass")
        for face in bm.faces:
            face.select_set(face.material_index == glass_slot)
        bmesh.update_edit_mesh(body.data)
        bpy.ops.mesh.separate(type="SELECTED")
        bpy.ops.object.mode_set(mode="OBJECT")
        glass = next(o for o in bpy.context.selected_objects if o != body)
        glass.name = "Glazing"
    if moving:
        flywheel()
        wheel = joined("Flywheel")
        meshes.append(wheel)
    for obj in meshes:
        bake(obj)
    if moving:
        wheel.parent = body
        wheel.location = converted((.67,1.06,.45))
    if glass:
        glass.parent = body
        meshes.append(glass)
    tris = sum(len(o.data.polygons) for o in meshes)
    if tris > budget:
        raise RuntimeError(f"{name}: {tris} triangles > {budget}")
    for obj in meshes:
        obj.select_set(True)
    result = bpy.ops.export_scene.gltf(filepath=str(OUTPUT / (name + ".glb")), use_selection=True,
        export_animations=False, export_format="GLB", export_vertex_color="ACTIVE")
    if "FINISHED" not in result:
        raise RuntimeError(name)
    print(f"PASS: {name}: {tris}/{budget} triangles; Cycles corner AO")


def main():
    OUTPUT.mkdir(parents=True, exist_ok=True)
    materials()
    build("hero_burlap_sack_1890", sack, 420)
    build("hero_mercantile_scales_till", scales_till, 900)
    build("hero_halls_safe_1890", safe, 900)
    build("hero_assay_balance_1890", balance, 950)
    build("hero_printing_press_1890", press, 1350, moving=True)


if __name__ == "__main__":
    main()
