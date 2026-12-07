"""Build Elias's right hand in Blender 5.2.2 from Miodrag Sejic's CC0 sculpt.

The source keeps its topology and skin weights. Metacarpal and terminal tip
weights are folded into their fixed parent; no replacement finger geometry.
"""
from collections import defaultdict
import math
from pathlib import Path

import bpy
from mathutils import Matrix, Quaternion, Vector

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "assets/models/operator"
EVIDENCE = ROOT / ".dream-loop/phase2_operator_hand"
SOURCE = EVIDENCE / "source_cc0/Hand_Nails_low_R.gltf"
ATLAS = "operator_hand_v2_atlas_256"
GLB = ASSETS / "operator_right_hand_v2.glb"
DIGITS = ("thumb", "index", "middle", "ring", "pinky")
# Blender-space right hand: +Y points up the sheet, +Z above the paper.
PEN_AXIS = Vector((-.085, -.58, .81)).normalized()
PEN_RADIUS = .0042
PEN_BASE = .0205
PEN_END = .174
NIB_TOP = .022
PEN_TIP = Vector((-.043, .116, -.044))
WRIST = Vector((0, 0, 0))
ELBOW = Vector((.102, -.235, .006))
SHOULDER = Vector((.15, -.49, .19))


def import_hand():
    if not SOURCE.is_file():
        raise FileNotFoundError(f"CC0 source required: {SOURCE}; see docs/third_party_assets.md")
    bpy.ops.import_scene.gltf(filepath=str(SOURCE))
    src = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
    skin = next(o for o in src.children if o.type == "MESH")
    skin.name = "Skin"
    skin.data.name = "Skin"
    # Source +X is the back of the hand, +Y the fingers, +Z the thumb.
    # Keep handedness and correct the mild splay of the sculpt to a 19 cm hand.
    length = max(v.co.y for v in skin.data.vertices)
    width = max(v.co.z for v in skin.data.vertices if .038 < v.co.y < .06 and v.co.z < .044) \
        - min(v.co.z for v in skin.data.vertices if .038 < v.co.y < .06)
    transform = Matrix(((0, 0, -.087 / width), (0, .190 / length, 0), (1, 0, 0)))
    print(f"ANATOMY: wrist crease to middle tip {190:.1f} mm, palm width {87:.1f} mm")
    mapping = {"Wrist_R": "wrist", "Palm_R": "palm"}
    joints = {}
    for digit in DIGITS:
        prefix = ("Little" if digit == "pinky" else digit.title()) + "_"
        links = ("Metacarpal", "Proximal", "Distal") if digit == "thumb" else ("Proximal", "Intermediate", "Distal")
        mapping[prefix + "Metacarpal_R"] = "palm"
        for i, link in enumerate(links, 1):
            target = f"{digit}_{i}"
            source = prefix + link + "_R"
            mapping[source] = target
            b = src.data.bones[source]
            joints[target] = (transform @ b.head_local, transform @ b.tail_local)
        mapping[prefix + "Tip_R"] = f"{digit}_3"
    by_index = [g.name for g in skin.vertex_groups]
    weights = []
    for v in skin.data.vertices:
        folded = defaultdict(float)
        for g in v.groups:
            folded[mapping[by_index[g.group]]] += g.weight
        weights.append(dict(folded))
    skin.parent = None
    skin.modifiers.clear()
    skin.vertex_groups.clear()
    skin.data.transform(transform.to_4x4())
    skin["source_normalization"] = [x for row in transform for x in row]
    bpy.data.objects.remove(src, do_unlink=True)
    return skin, joints, weights


def build_rig(joints):
    rig = bpy.data.objects.new("OperatorHand", bpy.data.armatures.new("OperatorHand"))
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")

    def add(name, head, tail, parent=None):
        b = rig.data.edit_bones.new(name)
        b.head, b.tail, b.roll = head, tail, 0
        if parent:
            b.parent = rig.data.edit_bones[parent]

    add("shoulder_root", SHOULDER, SHOULDER + Vector((0, .04, -.03)))
    add("upper_arm", SHOULDER, ELBOW, "shoulder_root")
    add("forearm", ELBOW, WRIST, "upper_arm")
    add("wrist", WRIST, Vector((0, .024, 0)), "forearm")
    add("palm", Vector((0, .024, 0)), Vector((0, .082, 0)), "wrist")
    for digit in DIGITS:
        for i in range(1, 4):
            name = f"{digit}_{i}"
            add(name, *joints[name], "palm" if i == 1 else f"{digit}_{i-1}")
    base = PEN_TIP + PEN_AXIS * .069
    add("pen_socket", base, base + PEN_AXIS * .025, "palm")
    assert all(abs(b.roll) < 1e-6 for b in rig.data.edit_bones)
    bpy.ops.object.mode_set(mode="OBJECT")
    return rig


def bind(obj, rig, weights):
    groups = {b.name: obj.vertex_groups.new(name=b.name) for b in rig.data.bones}
    for idx, row in enumerate(weights):
        for bone, weight in row.items():
            if weight > 0:
                groups[bone].add([idx], weight, "REPLACE")
    mod = obj.modifiers.new("Skeleton", "ARMATURE")
    mod.object = rig
    obj.parent = rig


def tube(name, rings, sides, closed=False, edge_button=False):
    verts, faces = [], []
    for center, width, height in rings:
        for i in range(sides):
            a = math.tau * i / sides
            offset = Vector((width * math.cos(a), 0, height * math.sin(a)))
            if edge_button:
                offset.rotate(Quaternion(Vector((0, 1, 0)), math.radians(79)))
            verts.append(center + offset)
    for r in range(len(rings) if closed else len(rings)-1):
        for i in range(sides):
            a, b = sides * r, sides * ((r+1) % len(rings))
            j = (i+1) % sides
            faces.append((a+i, a+j, b+j, b+i))
    if edge_button:
        faces.extend([tuple(reversed(range(sides))), tuple(range(len(verts)-sides, len(verts)))])
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    for p in mesh.polygons:
        p.use_smooth = True
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    return obj


def clothes(rig):
    cuff = tube("Cuff", [((Vector((0,y,0))),w,h) for y,w,h in [
        (.006,.048,.036), (.002,.049,.037), (-.042,.042,.034), (-.053,.040,.034),
        (-.053,.036,.030), (.006,.044,.032)]], 14, closed=True)
    # The underside is flattened against the wrist rather than flaring
    # below the heel when the operator rests the hand on the desk.
    for vert in cuff.data.vertices:
        if vert.co.z < 0:
            vert.co.z *= .81
    sleeve = tube("Sleeve", [(Vector(c),w,h) for c,w,h in [
        ((0,-.038,0),.044,.036), ((.012,-.067,0),.051,.042), ((.049,-.143,.002),.056,.047),
        (tuple(ELBOW),.067,.054), ((.139,-.349,.069),.074,.065),
        (tuple(SHOULDER),.092,.075)]], 12)
    # Use a separate rounded shell, with its normal nearly horizontal on
    # the ulnar edge. Local button z is the radial direction of the cuff.
    normal = Vector((math.sin(math.radians(79)), 0, math.cos(math.radians(79))))
    button_anchor = Vector((.043,-.021,.008))
    button = tube("PearlButton", [(button_anchor + normal*d, r, 0) for d,r in
        [(0,.0048),(.002,.0056),(.0032,.0048)]], 8, edge_button=True)
    # The button tube's second in-plane axis is longitudinal, rather than
    # the cuff cross-section's vertical axis.
    tangent = Vector((normal.z, 0, -normal.x))
    for i, v in enumerate(button.data.vertices):
        ring, j = divmod(i, 8)
        depth, radius = [(0,.0048),(.002,.0056),(.0032,.0048)][ring]
        a = math.tau * j / 8
        v.co = button_anchor + normal * depth + radius * (tangent*math.cos(a)+Vector((0,1,0))*math.sin(a))
    assert 75 <= math.degrees(normal.angle(Vector((0,0,1)))) <= 90 and button_anchor.x > .035
    for obj in (cuff, button):
        bind(obj, rig, [{"wrist": 1}] * len(obj.data.vertices))
    weights = []
    for v in sleeve.data.vertices:
        wrist = max(0, min(1, (v.co.y + .10) / .062))
        arm = max(0, min(1, (-v.co.y - .17) / .20))
        weights.append({"wrist": wrist, "forearm": 1-wrist-arm, "upper_arm": arm})
    bind(sleeve, rig, weights)
    return cuff, sleeve, button


def rotation_local(b, angles, tuck=False):
    # Wrist-space flexion (X), radial deviation (Z), and pad roll (Y).
    bend = Quaternion((1,0,0), float(angles[0]))
    spread = Quaternion((0,0,1), float(angles[1]))
    roll = Quaternion((0,1,0), float(angles[2]))
    # In the deep writing curl, oppose in the flexed frame rather than splaying out at the knuckle.
    q = roll @ bend @ spread if tuck else spread @ bend @ roll
    frame = b.bone.matrix_local.to_quaternion()
    return frame.inverted() @ q @ frame


def set_digit(rig, digit, angles, tuck=False):
    for i in range(3):
        b = rig.pose.bones[f"{digit}_{i+1}"]
        b.rotation_mode = "QUATERNION"
        b.rotation_quaternion = rotation_local(b, angles[i*3:i*3+3], tuck)


def degrees(rows):
    return {key: np.radians(value) for key,value in rows.items()}


IDLE = degrees({"thumb": (6,-3,-5,-2,-7,0,-3,0,0), "index": (-10,0,0,-14,0,0,-10,0,0),
                "middle": (-5,0,0,-9,0,0,-5,0,0), "ring": (0,-5,-14,-12,0,0,-8,0,0),
                "pinky": (5,-12,-18,-12,0,0,-8,0,0)})
KEY = {**IDLE, **degrees({"ring": (-15,-5,-14,-22,0,0,-14,0,0),
                           "pinky": (-11,-12,-18,-21,0,0,-12,0,0), "index": (-20,1,0,-21,0,0,-13,0,0), "middle": (-11,1,0,-21,0,0,-10,0,0)})}
CLAW = degrees({"thumb": (-13,5,-12,-16,-18,0,-18,0,0), "index": (-24,0,0,-54,0,0,-21,0,0),
                "middle": (-29,0,0,-54,0,0,-18,0,0), "ring": (-36,0,0,-52,0,0,-16,0,0),
                "pinky": (-37,0,0,-47,0,0,-16,0,0)})
TAP = {**IDLE, **degrees({"index": (-18,0,0,-17,0,0,-10,0,0),
                           "middle": (3,0,0,-8,0,0,-4,0,0),
                           "ring": (14,-5,-14,-11,0,0,-6,0,0),
                           "pinky": (27,-12,-18,-11,0,0,-7,0,0)})}


def fit_tripod(rig, skin, weights, joints):
    """Solve three pads against one period pen using source skin deformation."""
    side = PEN_AXIS.cross(Vector((0,0,1))).normalized()
    if side.x < 0: side.negate()
    upper = side.cross(PEN_AXIS).normalized()
    if upper.z < 0: upper.negate()
    radials = {"thumb": (-side*.99-upper*.20).normalized(), "index": (side*.2+upper*.98).normalized(),
               "middle": (side*.62-upper*.78).normalized()}
    seeds = degrees({"thumb": (20,25,-35,-5,-25,-25,-30,10,-10),
                     "index": (-28,6,0,-43,0,0,-20,0,0), "middle": (-32,10,0,-54,0,0,-17,0,0),
                     "ring": (-62,4,5,-68,4,5,-32,3,2), "pinky": (-60,7,10,-63,4,5,-28,3,2)})
    for d, angle in seeds.items(): set_digit(rig, d, angle, d in ("ring", "pinky"))
    pad_indices, pad_local = {}, {}
    for d in ("thumb", "index", "middle"):
        name = f"{d}_3"
        b = rig.data.bones[name]
        v = [i for i,w in enumerate(weights) if w.get(name,0) > .72]
        pad_indices[d] = v
        centre = joints[name][0].lerp(joints[name][1], .64)
        # Volar pad on thumb and index, radial edge of middle pad.
        outward = Vector((0,0,-1)) if d != "middle" else Vector((-.85,0,-.53)).normalized()
        pad_local[d] = b.matrix_local.inverted() @ min((skin.data.vertices[i].co for i in v),
            key=lambda p: (p-centre-outward*.010).length_squared)
        # Soft lower joints stay regularized, while MCP may oppose the grip.
        prior = seeds[d]
        digit_verts = [i for i, row in enumerate(weights) if any(row.get(f"{d}_{j}", 0) > .05 for j in (1, 2, 3))]
        # Include edge probes in the pose fit. The exact final
        # convex clipping check below is independent of these samples.
        owned = set(digit_verts)
        skin.data.calc_loop_triangles()
        probes = {tuple(sorted((a, b))) for tri in skin.data.loop_triangles
                  if any(i in owned for i in tri.vertices)
                  for a, b in zip(tri.vertices, (*tri.vertices[1:], tri.vertices[0]))}
        eval_ids = sorted(owned.union(i for pair in probes for i in pair))
        probe_ids = sorted(probes)
        idx = {i: k for k, i in enumerate(eval_ids)}
        edges = np.array([[idx[i] for i in pair] for pair in probe_ids])
        verts = np.array([tuple(skin.data.vertices[i].co) + (1,) for i in eval_ids])
        keys = sorted({k for i in eval_ids for k in weights[i]})
        rest = [rig.data.bones[k].matrix_local.inverted() for k in keys]
        influence = np.array([[weights[i].get(k, 0) for i in eval_ids] for k in keys])
        axis, tip = np.array(PEN_AXIS), np.array(PEN_TIP)
        distance = {"thumb": .029, "index": .027, "middle": .032}[d]
        target = PEN_TIP + PEN_AXIS * distance + radials[d] * (PEN_RADIUS+.0011)
        desired = -radials[d]
        phalanx = b.matrix_local.to_quaternion().inverted() @ outward

        def loss(a):
            set_digit(rig, d, a)
            bpy.context.view_layer.update()
            bone = rig.pose.bones[name]
            p = bone.matrix @ pad_local[d]
            n = bone.matrix.to_quaternion() @ phalanx
            xf = np.array([rig.pose.bones[k].matrix @ inv for k, inv in zip(keys, rest)])
            points = np.einsum('bvc,bv->vc', np.einsum('bij,vj->bvi', xf[:, :3], verts), influence)
            delta = np.vstack((points, points[edges].mean(axis=1))) - tip
            along = delta @ axis
            radius = np.linalg.norm(delta - along[:, None] * axis, axis=1)
            zone = np.clip(np.minimum((along-PEN_BASE+.006)/.006, (PEN_END-along+.006)/.006), 0, 1)
            clearance = np.maximum(0, PEN_RADIUS+.0009-radius) * zone * strength
            if d == "thumb":
                side_gap = delta @ np.array(radials[d])
                distal = np.clip((.049-along)/.009, 0, 1)
                clearance = np.concatenate((clearance,
                    np.maximum(0, PEN_RADIUS+.0002-side_gap) * zone * distal * strength))
            floor = np.maximum(0, -.001-delta[:, 2])
            return np.array([*(p-target), *((n-desired)*.0015), *((a-prior)*.0045), *clearance, *floor])

        a = prior.copy()
        for strength in (0.0, .4, 1.5, 5.0):
            for _ in range(32):
                r = loss(a)
                j = np.stack([(loss(a + np.eye(9)[i]*.003)-r)/.003 for i in range(9)], axis=1)
                step = np.linalg.solve(j.T @ j + np.eye(9)*.00001, -j.T @ r)
                step = np.clip(step, -.35, .35)
                for k in (1, .5, .25, .125):
                    trial = a+step*k
                    if np.linalg.norm(loss(trial)) < np.linalg.norm(r):
                        a = trial
                        break
                else:
                    break
        seeds[d] = a
        set_digit(rig,d,a)
        bpy.context.view_layer.update()
        b = rig.pose.bones[name]
        print("TRIPOD SOLVE", d, "misfit", round((b.matrix@pad_local[d]-target).length*1000,3), "mm", np.round(np.degrees(a),1), 'target', list(target))
    # Fit the low wrist pose to the actual 42 mm face and left skirt.
    # Coordinates are authored in the rig's hand space, not key-node space.
    for digit, target in {"index": (-.027, .115, .002), "middle": (-.007, .117, .003),
                          "thumb": (-.033, .112, -.009)}.items():
        x = KEY[digit].copy() if digit != "thumb" else np.radians((20,-10,-20,-6,-12,-12,-8,0,0))
        pad = pad_local[digit]
        if digit == "thumb":
            name = "thumb_3"
            centre = joints[name][0].lerp(joints[name][1], .64)
            pad = rig.data.bones[name].matrix_local.inverted() @ min(
                (skin.data.vertices[i].co for i in pad_indices[digit]),
                key=lambda p: (p-centre-Vector((.010,0,-.003))).length_squared)
        target = Vector(target)
        def key_error(a):
            set_digit(rig,digit,a)
            bpy.context.view_layer.update()
            point = rig.pose.bones[digit+"_3"].matrix @ pad
            return np.array([*(point-target), *((a-x)*.005)])
        a = x.copy()
        for _ in range(25):
            r = key_error(a)
            j = np.stack([(key_error(a + np.eye(9)[i]*.003)-r)/.003 for i in range(9)], axis=1)
            a += np.linalg.solve(j.T @ j + np.eye(9)*.0001, -j.T @ r)*.6
        KEY[digit] = a
        print("KEY PAD", digit, "local", list(pad), "fit", np.linalg.norm(key_error(a)[:3])*1000, "mm", np.round(np.degrees(a), 1))
    return seeds, pad_indices, pad_local


def skin_mesh(skin):
    bpy.context.view_layer.update()
    obj = skin.evaluated_get(bpy.context.evaluated_depsgraph_get())
    return [v.co.copy() for v in obj.data.vertices]


def shaft_crossings(skin, posed):
    """Clip each skinned triangle against the full capped shaft cylinder.

    Use a circumscribed prism (the rendered 24-sided shaft fits inside it).
    Clipping, unlike sampling vertices, also detects mid-face penetration.
    """
    u = PEN_AXIS.cross(Vector((0, 0, 1))).normalized()
    v = PEN_AXIS.cross(u)
    planes = [(PEN_AXIS, PEN_END), (-PEN_AXIS, -PEN_BASE)]
    planes += [(u * math.cos(a) + v * math.sin(a), PEN_RADIUS)
               for a in (i * math.tau / 24 for i in range(24))]
    skin.data.calc_loop_triangles()
    crossings = []
    for tri in skin.data.loop_triangles:
        poly = [posed[i] - PEN_TIP for i in tri.vertices]
        for normal, offset in planes:
            clipped = []
            prev = poly[-1]
            dp = normal.dot(prev) - offset
            for cur in poly:
                dc = normal.dot(cur) - offset
                if (dp <= 0) != (dc <= 0):
                    clipped.append(prev.lerp(cur, dp / (dp - dc)))
                if dc <= 0:
                    clipped.append(cur)
                prev, dp = cur, dc
            poly = clipped
            if not poly:
                break
        if poly:
            crossings.append((tuple(tri.vertices), (sum(poly, Vector()) / len(poly)).dot(PEN_AXIS)))
    return crossings


def verify(skin, weights, pads):
    posed = skin_mesh(skin)
    inside = 0
    for i, w in enumerate(weights):
        d = posed[i]-PEN_TIP
        along = d.dot(PEN_AXIS)
        if w.get("palm",0) >= .5 and PEN_BASE <= along <= PEN_END and (d-PEN_AXIS*along).length < PEN_RADIUS:
            inside += 1
    gaps = {}
    for name,p in pads.items():
        def distance(index):
            d = posed[index] - PEN_TIP
            along = d.dot(PEN_AXIS)
            r = (d - PEN_AXIS * along).length
            if name in ("thumb", "index") and not .023 <= along <= .032:
                return math.inf
            return math.hypot(abs(r-PEN_RADIUS), max(0, PEN_BASE-along, along-PEN_END))
        closest = min(p, key=distance)
        gaps[name] = distance(closest) * 1000
        dd = posed[closest]-PEN_TIP
        along = dd.dot(PEN_AXIS)
        print("PAD", name, "nearest", list(posed[closest]), "axial", round(along*1000,2),
              "radius", round((dd-PEN_AXIS*along).length*1000,2), "min Y/Z", min(posed[i].y for i in p), min(posed[i].z for i in p))
    angle = math.degrees(math.asin(PEN_AXIS.z))
    print("GEOMETRY", gaps, "palm interior", inside, "nib overlap", (NIB_TOP-PEN_BASE)*1000, "angle", angle)
    crossings = shaft_crossings(skin, posed)
    print("SHAFT triangle crossings", len(crossings), crossings[:20])
    palm_x = max((posed[i].x for i, row in enumerate(weights) if row.get("palm", 0.0) >= 0.2))
    free_x = max((posed[i].x for i, row in enumerate(weights)
                  if any(row.get(f"{digit}_{joint}", 0.0) >= 0.2
                         for digit in ("ring", "pinky") for joint in (1, 2, 3))))
    print("FREE FINGER X", palm_x, free_x, "margin", (palm_x + 0.008 - free_x) * 1000, "mm")
    assert free_x <= palm_x + 0.008, (palm_x, free_x)
    assert max(gaps.values()) <= 2.5, gaps
    assert not crossings, crossings
    assert inside == 0, inside
    assert NIB_TOP >= PEN_BASE-.0005
    assert 35 <= angle <= 60
    low = min((i for i in range(len(posed)) if weights[i].get("wrist",0) < .5), key=lambda i: posed[i].z)
    floor = posed[low].z - PEN_TIP.z
    print("LOWEST", list(posed[low]), weights[low])
    print("PAPER clearance", floor * 1000, "mm")
    assert floor >= -.002, floor
    return gaps


def appearance(skin, clothing, weights):
    # Compact atlas: each source skin triangle occupies a 5px swatch. Baking
    # the material gradient into the swatches avoids projected nail triangles
    # and preserves the imported sculpt's native nail boundaries.
    image = bpy.data.images.new(ATLAS, 256, 256, alpha=False)
    palette = np.zeros((256,256,4), dtype=np.float32)
    palette[:,:,3] = 1
    skin_uv = skin.data.uv_layers.new(name="HandAtlas")
    skin.data.uv_layers.active = skin_uv
    # Separate the authored nail beds using the corresponding no-nails mesh.
    # The companion mesh is only a comparison source; it is not exported.
    objects = set(bpy.context.scene.objects)
    bpy.ops.import_scene.gltf(filepath=str(SOURCE.with_name("Hand_low_R.gltf")))
    temporary = set(bpy.context.scene.objects) - objects
    bare = next(o for o in temporary if o.type == "MESH" and o.parent and o.parent.type == "ARMATURE")
    def face_key(poly, vertices, transform):
        return tuple(sorted(tuple(round(x, 5) for x in transform @ vertices[i].co) for i in poly.vertices))
    transform = skin["source_normalization"]
    transform = Matrix([transform[i:i+3] for i in (0,3,6)])
    bare_faces = {face_key(p,bare.data.vertices,transform) for p in bare.data.polygons}
    for obj in temporary: bpy.data.objects.remove(obj,do_unlink=True)
    identity = Matrix.Identity(3)
    nail_faces = {p.index for p in skin.data.polygons
                  if face_key(p,skin.data.vertices,identity) not in bare_faces
                  and all(any(weights[i].get(d+"_3",0) >= .5 for d in DIGITS) for i in p.vertices)
                  and p.normal.z > .05}
    print("BEIGE NAIL FACETS", len(nail_faces))
    for p in skin.data.polygons:
        px, py = 2+(p.index%42)*6, 2+(p.index//42)*6
        v = [skin.data.vertices[i].co for i in p.vertices]
        nail = p.index in nail_faces
        colors = []
        for i,point in zip(p.vertices,v):
            tint = .024 * max(-1, min(1, point.z/.032)) + .014*math.cos(point.y*45)
            base = np.array((.62,.45,.35) if not nail else (.645,.505,.415)) + tint
            pigment = 0.0
            if not nail:
                for name, origin, spread in (("index_3",(-.045,.179,-.006),.022),
                                              ("middle_3",(-.010,.171,-.012),.023)):
                    w = weights[i].get(name,0)
                    pigment = max(pigment, w*.98*math.exp(-((point-Vector(origin)).length/spread)**2))
            colors.append(base*(1-pigment)+np.array((.102,.106,.141))*pigment)
        for y in range(6):
            for x in range(6):
                b,c = np.clip((x-.5)/4,0,1),np.clip((y-.5)/4,0,1)
                norm = max(1,b+c)
                palette[py+y,px+x,:3] = colors[0]*(1-(b+c)/norm)+colors[1]*b/norm+colors[2]*c/norm
        for k,loop in enumerate(p.loop_indices):
            skin_uv.data[loop].uv = ((px+(5 if k==1 else 1))/256,(py+(5 if k==2 else 1))/256)
        p.use_smooth = True
    for obj, x0, base in zip(clothing,(0,88,176),((.847,.800,.706),(.148,.145,.139),(.66,.62,.55))):
        uv = obj.data.uv_layers.new(name="HandAtlas")
        obj.data.uv_layers.active = uv
        for y in range(153,256):
            for x in range(x0,min(x0+80,256)):
                weave = .008*((x+y) % 4 == 0)-.007*((x-y)%5==0) if x0 < 176 else .024*math.sin(x*.31+y*.12)
                seam = .043 if x0 == 0 and y in (159,160,243,244) else 0
                palette[y,x,:3] = np.array(base)+weave-seam
        low, high = min(v.co.y for v in obj.data.vertices), max(v.co.y for v in obj.data.vertices)
        for p in obj.data.polygons:
            for loop in p.loop_indices:
                v = obj.data.vertices[obj.data.loops[loop].vertex_index].co
                u = (v.x+.1)/.28
                uv.data[loop].uv = ((x0+2+min(1,max(0,u))*74)/256,
                                    (155+97*(v.y-low)/max(.001,high-low))/256)
    image.colorspace_settings.name = "sRGB"
    image.pixels.foreach_set(palette.reshape(-1))
    image.filepath_raw = str(ASSETS / (ATLAS + ".png"))
    image.file_format = "PNG"
    image.save()
    image.pack()
    for obj in [skin,*clothing]:
        for layer in list(obj.data.uv_layers):
            if layer.name != "HandAtlas": obj.data.uv_layers.remove(layer)
        mat = bpy.data.materials.new(obj.name+"Matte")
        mat.use_nodes = True
        nodes = mat.node_tree.nodes
        bsdf = nodes.get("Principled BSDF")
        bsdf.inputs["Roughness"].default_value = 1
        bsdf.inputs["Specular IOR Level"].default_value = 0
        tex = nodes.new("ShaderNodeTexImage")
        tex.image, tex.interpolation = image,"Closest"
        mat.node_tree.links.new(tex.outputs["Color"],bsdf.inputs["Base Color"])
        obj.data.materials.clear()
        obj.data.materials.append(mat)


def bake_ao(objects, rig):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 32
    scene.cycles.seed = 19
    scene.render.bake.target = "VERTEX_COLORS"
    scene.world.light_settings.distance = .045
    # Bake crease occlusion in the source's neutral pose, not in a fist.
    rig.data.pose_position = "REST"
    for obj in objects:
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        color = obj.data.color_attributes.new(name="CyclesAO", domain="CORNER", type="BYTE_COLOR")
        obj.data.color_attributes.active_color = color
        bpy.ops.object.bake(type="AO")
        for item in color.data:
            v = .42 + .58 * item.color[0]
            item.color = (v,v,v,1)
    rig.data.pose_position = "POSE"


def actions(rig, grip):
    poses = {"idle_at_key": [(1,IDLE),(2,IDLE),(3,IDLE)], "key_press": [(1,KEY),(2,KEY),(3,KEY)],
             "pen_grip": [(1,grip),(2,grip),(3,grip)], "cramp_claw": [(1,CLAW),(2,CLAW),(3,CLAW)],
             "tap_finger": [(1,IDLE),(3,TAP),(6,IDLE)]}
    for name, frames in poses.items():
        action = bpy.data.actions.new(name)
        rig.animation_data_create()
        rig.animation_data.action = action
        for frame, pose in frames:
            for digit, angles in pose.items():
                set_digit(rig, digit, angles, name == "pen_grip" and digit in ("ring", "pinky"))
            for b in rig.pose.bones:
                for prop in ("location","rotation_quaternion","scale"):
                    b.keyframe_insert(prop, frame=frame, group=b.name)
        for slot in action.slots:
            for layer in action.layers:
                for strip in layer.strips:
                    for curve in strip.channelbag(slot).fcurves:
                        for k in curve.keyframe_points: k.interpolation = "LINEAR"
        rig.animation_data.action = None
        track = rig.animation_data.nla_tracks.new()
        track.name = name
        track.strips.new(name,1,action)
    bpy.context.scene.frame_set(1)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.world = bpy.data.worlds.new("HandBakeWorld")
    scene.render.fps = 30
    scene.frame_start, scene.frame_end = 1, 6
    bpy.context.preferences.filepaths.save_version = 0
    skin,joints,weights = import_hand()
    rig = build_rig(joints)
    bind(skin,rig,weights)
    garments = clothes(rig)
    tris = sum(len(p.vertices)-2 for obj in (skin,*garments) for p in obj.data.polygons)
    assert 700 <= tris <= 1350, tris
    grip,pads,anchors = fit_tripod(rig,skin,weights,joints)
    for digit, angle in grip.items(): set_digit(rig, digit, angle, digit in ("ring", "pinky"))
    verify(skin,weights,pads)
    print("PAD ANCHORS local", {name:list(v) for name,v in anchors.items()})
    appearance(skin,garments,weights)
    bake_ao((skin,*garments),rig)
    actions(rig,grip)
    bpy.ops.wm.save_as_mainfile(filepath=str(EVIDENCE / "operator_right_hand_v2.blend"))
    bpy.ops.export_scene.gltf(filepath=str(GLB),export_format="GLB",export_animation_mode="NLA_TRACKS",
        export_force_sampling=True,export_optimize_animation_size=False,export_all_vertex_colors=True,
        export_vertex_color="ACTIVE",export_leaf_bone=False)
    print(f"OPERATOR HAND: {tris} triangles; {len(rig.data.bones)} bones; {len(bpy.data.actions)} clips")


if __name__ == "__main__":
    main()
