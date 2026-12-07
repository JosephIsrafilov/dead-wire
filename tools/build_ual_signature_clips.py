"""Build a curated CC0 animation pack (.glb) from Quaternius UAL Godot Standard.

Keeps CC0 upper-body motion from Quaternius UAL in a narrow standing stance.
Character-specific poses are solved against the exported NPC proportions and
baked into the shared Rigify DEF-* animation pack.
"""

import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Quaternion, Vector

ROOT = Path(__file__).resolve().parents[1]
UAL_SOURCE = ROOT / ".dream-loop/anim_sources/ual_cc0/AnimationLibrary_Godot_Standard.gltf"
OUTPUT_GLB = ROOT / ".dream-loop/anim_sources/ual_cc0/ual_curated.glb"
NPC_MODELS = {
    "father_matteo": "father_matteo", "jed": "jed_mercer",
    "hank": "hank_miller", "sterling": "arthur_sterling",
    "flint": "barnaby_flint", "amos": "old_amos", "boone": "sheriff_boone", "ruby": "ruby_delacroix",
}

# Standing clips whose upper-body comes straight from CC0 UAL while lower body is grounded upright
GROUNDED_STANDING_CLIPS = [
    "Idle_Loop",
    "Idle_Talking_Loop",
    "Idle_Torch_Loop",
    "Interact",
    "PickUp_Table",
    "Hit_Chest",
    "Hit_Head",
    "Spell_Simple_Idle_Loop",
    "Spell_Simple_Shoot",
]
# Unmodified locomotion / seated clips kept intact for future milestones
PASSTHROUGH_CLIPS = [
    "Sitting_Idle_Loop",
    "Sitting_Talking_Loop",
    "Walk_Formal_Loop",
    "Walk_Loop",
]

LOWER_BODY_BONES = {
    "DEF-thigh.L", "DEF-shin.L", "DEF-foot.L", "DEF-toe.L",
    "DEF-thigh.R", "DEF-shin.R", "DEF-foot.R", "DEF-toe.R",
}


def _clamp01(v: float) -> float:
    return min(1.0, max(0.0, v))


def _smooth(v: float) -> float:
    t = _clamp01(v)
    return t * t * (3.0 - 2.0 * t)


def _ground_standing_pose(arm: bpy.types.Object) -> None:
    bones = arm.pose.bones
    for name in LOWER_BODY_BONES | {"root", "DEF-hips", "DEF-shoulder.L", "DEF-shoulder.R"}:
        bones[name].location = (0.0, 0.0, 0.0)
        bones[name].rotation_quaternion = Quaternion()

    for side, sign in (("L", 1), ("R", -1)):
        upper = bones[f"DEF-upper_arm.{side}"]
        axis = upper.bone.matrix_local.to_3x3().inverted() @ Vector((0.0, sign, 0.0))
        stand = Quaternion(axis, math.radians(78.0))
        upper.rotation_quaternion = stand.slerp(upper.rotation_quaternion, 0.16)
        for stem, amount in (("forearm", 0.23), ("hand", 0.10)):
            bone = bones[f"DEF-{stem}.{side}"]
            bone.rotation_quaternion = Quaternion().slerp(bone.rotation_quaternion, amount)
    for name in ("DEF-spine.001", "DEF-spine.002", "DEF-spine.003"):
        bones[name].rotation_quaternion = Quaternion().slerp(bones[name].rotation_quaternion, 0.32)
    bpy.context.view_layer.update()


def _solve_2bone_ik_world(
    arm: bpy.types.Object,
    upper_name: str,
    lower_name: str,
    target_world: Vector,
    pole_world: Vector,
    blend: float,
) -> None:
    """Blend an evaluated arm toward target_world using analytical 2-bone IK."""
    if blend <= 1e-4:
        return
    upper = arm.pose.bones[upper_name]
    lower = arm.pose.bones[lower_name]
    inv_arm = arm.matrix_world.inverted()
    target_arm = inv_arm @ target_world
    pole_arm = inv_arm @ pole_world

    sh = upper.head.copy()
    el_cur = lower.head.copy()
    wr_cur = lower.tail.copy()

    wr_goal = wr_cur.lerp(target_arm, blend)
    l1 = upper.bone.length
    l2 = lower.bone.length
    delta = wr_goal - sh
    dist = max(abs(l1 - l2) + 0.02, min(l1 + l2 - 0.008, delta.length))
    axis = delta.normalized() if delta.length > 1e-5 else Vector((0.0, -1.0, 0.0))

    pole_vec = pole_arm - sh
    bend = pole_vec - axis * pole_vec.dot(axis)
    if bend.length < 1e-4:
        cur_bend = (el_cur - sh) - axis * (el_cur - sh).dot(axis)
        bend = cur_bend if cur_bend.length > 1e-4 else Vector((0.0, 1.0, -0.5))
    bend.normalize()

    along = (l1 * l1 - l2 * l2 + dist * dist) / (2.0 * dist)
    el_goal = sh + axis * along + bend * math.sqrt(max(0.0, l1 * l1 - along * along))

    cur_u_dir = (lower.head - upper.head).normalized()
    goal_u_dir = (el_goal - sh).normalized()
    dq_u = cur_u_dir.rotation_difference(goal_u_dir)
    u_mat = upper.matrix.copy()
    upper.matrix = Matrix.Translation(u_mat.translation) @ (dq_u.to_matrix().to_4x4() @ u_mat.to_3x3().to_4x4())
    bpy.context.view_layer.update()

    cur_l_dir = (lower.tail - lower.head).normalized()
    goal_l_dir = (wr_goal - lower.head).normalized()
    dq_l = cur_l_dir.rotation_difference(goal_l_dir)
    l_mat = lower.matrix.copy()
    lower.matrix = Matrix.Translation(l_mat.translation) @ (dq_l.to_matrix().to_4x4() @ l_mat.to_3x3().to_4x4())
    bpy.context.view_layer.update()


def _bake_grounded_clip(
    arm: bpy.types.Object,
    base_name: str,
    new_name: str,
    total_frames: int | None = None,
    pose_callback=None,
) -> bpy.types.Action:
    """Sample a base CC0 UAL clip, ground the lower body upright, optionally layer IK, and bake."""
    base_act = bpy.data.actions[base_name]
    b0, b1 = int(round(base_act.frame_range[0])), int(round(base_act.frame_range[1]))
    span = max(1, b1 - b0)
    frames = total_frames if total_frames is not None else span

    recorded = []
    arm.animation_data.action = base_act
    for f in range(frames + 1):
        src_f = b0 + f * span / frames
        bpy.context.scene.frame_set(int(src_f), subframe=src_f % 1.0)
        bpy.context.view_layer.update()
        _ground_standing_pose(arm)
        if pose_callback is not None:
            pose_callback(arm, f, frames)
            bpy.context.view_layer.update()
        frame_data = {}
        for pb in arm.pose.bones:
            pb.rotation_mode = "QUATERNION"
            frame_data[pb.name] = (pb.location.copy(), pb.rotation_quaternion.copy())
        recorded.append(frame_data)

    new_act = bpy.data.actions.new(new_name)
    arm.animation_data.action = new_act
    for f, frame_data in enumerate(recorded):
        bpy.context.scene.frame_set(f)
        for pb in arm.pose.bones:
            pb.rotation_mode = "QUATERNION"
            loc, quat = frame_data[pb.name]
            pb.location = loc
            pb.rotation_quaternion = quat
            pb.keyframe_insert(data_path="rotation_quaternion", frame=f)
            if pb.name in ("root", "DEF-hips"):
                pb.keyframe_insert(data_path="location", frame=f)
    return new_act


def _transfer_rotation(source: bpy.types.PoseBone, target: bpy.types.PoseBone) -> None:
    # Map the local pose delta through both bones' armature-space rest bases.
    rest_conversion = (target.bone.matrix_local.to_quaternion().inverted()
                       @ source.bone.matrix_local.to_quaternion())
    target.rotation_mode = "QUATERNION"
    target.rotation_quaternion = rest_conversion @ source.rotation_quaternion @ rest_conversion.inverted()


def _hand_frame(direction: Vector, up_hint: Vector) -> Matrix:
    along = direction.normalized()
    across = along.cross(up_hint).normalized()
    return Matrix((across, along, across.cross(along))).transposed()


def _point_hand(arm: bpy.types.Object, side: str, frame: Matrix, blend: float = 1.0) -> None:
    hand = arm.pose.bones[f"DEF-hand.{side}"]
    rotation = hand.matrix.to_quaternion().slerp(frame.to_quaternion(), blend)
    hand.matrix = Matrix.Translation(hand.head) @ rotation.to_matrix().to_4x4()
    bpy.context.view_layer.update()


def _right_gesture(arm: bpy.types.Object, amount: float, reach: float) -> None:
    if amount <= 1e-4:
        return
    hips_z = arm.pose.bones["DEF-hips"].head.z
    shoulder = arm.pose.bones["DEF-upper_arm.R"].head
    target = Vector((-0.22 - reach * amount, shoulder.y - 0.32, hips_z + 0.13 + 0.10 * amount))
    pole = Vector((shoulder.x - 0.13, shoulder.y + 0.08, hips_z + 0.04))
    _solve_2bone_ik_world(arm, "DEF-upper_arm.R", "DEF-forearm.R", target, pole, amount)
    arm.pose.bones["DEF-hand.R"].rotation_quaternion = Quaternion()


def _pulse(p: float, center: float, half_width: float) -> float:
    return _smooth(1.0 - abs(p - center) / half_width)


def _torso(arm: bpy.types.Object, pitch: float, lean: float, turn: float) -> None:
    # Hips, clavicles and legs remain planted. Distribute the bend over the spine.
    for name, weight in (("DEF-spine.001", 0.52), ("DEF-spine.002", 0.32), ("DEF-spine.003", 0.16)):
        bone = arm.pose.bones[name]
        basis = bone.bone.matrix_local.to_3x3().inverted()
        q = Quaternion(basis @ Vector((1, 0, 0)), math.radians(pitch * weight))
        q = q @ Quaternion(basis @ Vector((0, 1, 0)), math.radians(lean * weight))
        q = q @ Quaternion(basis @ Vector((0, 0, 1)), math.radians(turn * weight))
        bone.rotation_quaternion = q @ bone.rotation_quaternion
    bpy.context.view_layer.update()


def _flint_pose(arm: bpy.types.Object, p: float, style: str) -> None:
    hips_z = arm.pose.bones["DEF-hips"].head.z
    breath = math.sin(math.tau * p)
    offer = _pulse(p, 0.32, 0.30) + 0.64 * _pulse(p, 0.73, 0.24)
    _torso(arm, 2.1 * breath + offer * 2.0, 3.8 * breath, 3.1 * offer)
    lifted = offer * {"idle": 0.035, "talk": 0.060, "react": 0.105}[style]
    wrist = Vector((0.220 + 0.018 * breath, -0.240 - 0.045 * offer, hips_z + 0.115 + lifted))
    pole = Vector((0.315, 0.075, hips_z - 0.05))
    _solve_2bone_ik_world(arm, "DEF-upper_arm.L", "DEF-forearm.L", wrist, pole, 1.0)
    # The bottle's local up is the palmar axis: vary yaw, not pitch or roll.
    yaw = math.radians(8.0 * breath + 9.0 * offer)
    direction = Quaternion((0, 0, 1), yaw) @ Vector((-0.40, -0.92, 0.0))
    _point_hand(arm, "L", _hand_frame(direction, Vector((0, 0, 1))))
    _right_gesture(arm, offer * {"idle": 0.48, "talk": 0.95, "react": 0.70}[style], 0.07)


# Keep these peak frames in sync with the animation events in black_creek_town_cast.gd.
AMOS_BITE_FRAMES = {"idle": (53, 64, 74), "bite": (48,)}


def _amos_pose(arm: bpy.types.Object, p: float, style: str, frames: int) -> None:
    contacts = AMOS_BITE_FRAMES.get(style, ())
    time = p * frames
    bite = sum(_pulse(time, contact, 4.5) for contact in contacts)
    lift = 0.0
    if contacts:
        lift = _smooth((time - contacts[0] + 15) / 11) * (1.0 - _smooth((time - contacts[-1] - 4) / 14))
    scan = _pulse(p, 0.17, 0.11) - 0.85 * _pulse(p, 0.83, 0.13)
    tremor = math.sin(math.tau * 7 * p) * math.sin(math.pi * p) ** 2
    _torso(arm, 10 + 7 * bite + 2.0 * tremor, -3.0 * scan + 1.6 * tremor, 13 * scan - 4.0 * bite)
    hips_z = arm.pose.bones["DEF-hips"].head.z
    head = arm.pose.bones["DEF-head"].head
    mouth = head + Vector((0.008, -0.164 - 0.035 * (1.0 - bite), 0.101))
    resting_onion = Vector((0.226 + 0.010 * scan, -0.212 - 0.008 * tremor, hips_z + 0.15))
    center = resting_onion.lerp(mouth, lift)
    pole = Vector((0.345 + 0.024 * bite, 0.04 - 0.15 * lift, hips_z - 0.10))
    # Solve the prop center, then align the palm with the resulting forearm.
    # Recompute the grip offset in that frame instead of bending the wrist toward the onion.
    forearm = arm.pose.bones["DEF-forearm.L"]
    up = Vector((0.6, 0.1, -0.8)).lerp(Vector((0.2, 0.95, -0.24)), lift)
    grip_offset = Vector((0.0, 0.059, -0.043))
    for _ in range(4):
        hand_frame = _hand_frame(forearm.tail - forearm.head, up)
        wrist = center - hand_frame @ grip_offset
        _solve_2bone_ik_world(arm, "DEF-upper_arm.L", "DEF-forearm.L", wrist, pole, 1.0)
    _point_hand(arm, "L", _hand_frame(forearm.tail - forearm.head, up))
    if style == "idle":
        scrape = 0.46 * _pulse(p, 0.22, 0.12) + lift * (0.32 + 0.31 * bite) + 0.33 * _pulse(p, 0.77, 0.11)
    else:
        scrape = sum(_pulse(p, center, 0.10) for center in (0.18, 0.37, 0.63, 0.80))
    _right_gesture(arm, scrape, 0.045 if style == "idle" else 0.13)


def _boone_pose(arm: bpy.types.Object, p: float, style: str) -> None:
    breath = math.sin(math.tau * p)
    watch = _pulse(p, 0.44, 0.37)
    _torso(arm, 2.2 * breath, 2.0 * breath, 6.8 * watch - 1.5 * breath)
    hips = arm.pose.bones["DEF-hips"].head
    # Keep the hand above and outboard of the walnut grip, even between speech beats.
    hover = watch * (0.030 if style == "warn" else 0.016)
    wrist = hips + Vector((-0.316 - 0.013 * breath, -0.169 - hover, 0.069 + 0.023 * breath))
    if style == "talk":
        gesture = 0.88 * watch + 0.57 * _pulse(p, 0.81, 0.15)
        wrist += Vector((-0.026, -0.14, 0.11)) * gesture
    pole = hips + Vector((-0.35, 0.20, 0.16))
    _solve_2bone_ik_world(arm, "DEF-upper_arm.R", "DEF-forearm.R", wrist, pole, 1.0)
    forearm = arm.pose.bones["DEF-forearm.R"]
    _point_hand(arm, "R", _hand_frame(forearm.tail - forearm.head, Vector((-1, -0.30, 0))))


def _ruby_pose(arm: bpy.types.Object, p: float, style: str) -> None:
    breath = math.sin(math.tau * p)
    fan = _pulse(p, 0.30, 0.27) - 0.63 * _pulse(p, 0.75, 0.23)
    _torso(arm, 1.6 + 2.2 * breath, 2.8 * breath, -4.7 * fan)
    shoulder_y = arm.pose.bones["DEF-upper_arm.L"].head.y
    hips_z = arm.pose.bones["DEF-hips"].head.z
    raised = fan * {"idle": 0.031, "talk": 0.039, "react": 0.065}[style]
    wrist = Vector((0.193 + 0.025 * breath, shoulder_y - 0.240 - 0.030 * fan, hips_z + 0.20 + raised))
    pole = Vector((0.31, shoulder_y + 0.04, hips_z + 0.03))
    _solve_2bone_ik_world(arm, "DEF-upper_arm.L", "DEF-forearm.L", wrist, pole, 1.0)
    frame = _hand_frame(Vector((-0.50 + 0.13 * fan, -0.85, 0.08 + 0.15 * fan)),
                        Vector((0.07 + 0.22 * breath, 0.0, -1.0)))
    _point_hand(arm, "L", frame)
    if style != "idle":
        _right_gesture(arm, (0.74 if style == "talk" else 0.88) * _pulse(p, 0.38, 0.33), 0.06)


def _sterling_pose(arm: bpy.types.Object, p: float, style: str) -> None:
    breath = math.sin(math.tau * p)
    talk = _pulse(p, .36, .34) if style == "talk" else 0.0
    notice = _pulse(p, .50, .45) if style == "react" else 0.0
    for name in ("DEF-spine.001", "DEF-spine.002", "DEF-spine.003", "DEF-neck", "DEF-head"):
        arm.pose.bones[name].rotation_quaternion = Quaternion()
    _torso(arm, -.75 + .38 * breath, -1.35 * notice, 2.1 * talk - 2.8 * notice)
    for side, sign in (("L", 1), ("R", -1)):
        for stem in ("upper_arm", "forearm", "hand"):
            arm.pose.bones[f"DEF-{stem}.{side}"].rotation_quaternion = Quaternion()
        bpy.context.view_layer.update()
        shoulder = arm.pose.bones[f"DEF-upper_arm.{side}"].head.copy()
        if side == "L":
            target = shoulder + Vector((.122 - .057 * talk - .068 * notice,
                                        .014 - .168 * talk - .236 * notice,
                                        -.604 + .179 * talk + .274 * notice + .002 * breath))
        else:
            right_beat = .18 * talk
            target = shoulder + Vector((-.125 + .12 * right_beat,
                                        .018 - .80 * right_beat, -.582 + .75 * right_beat))
        pole = shoulder + Vector((sign * .020, .12 if side == "L" else .067, -.36))
        _solve_2bone_ik_world(arm, f"DEF-upper_arm.{side}", f"DEF-forearm.{side}", target, pole, 1.0)
        forearm = arm.pose.bones[f"DEF-forearm.{side}"]
        along = (forearm.tail - forearm.head).normalized()
        hand_along = along
        if side == "L":
            # The folio's spine opposes the finger axis; keep it plumb beside the coat.
            hanging = Vector((.052, -.057, -1)).normalized()
            hand_along = hanging.lerp(along, _smooth(4 * (talk + notice))).normalized()
        across = Vector((1, -.09 * sign, -.22 * (talk + notice) if side == "L" else 0))
        frame = _hand_frame(hand_along, across.cross(hand_along))
        before = forearm.matrix.copy()
        desired_x = frame.col[0].copy()
        desired_x = (desired_x - along * desired_x.dot(along)).normalized()
        current_x = before.to_3x3().col[0].normalized()
        twist = math.atan2(along.dot(current_x.cross(desired_x)), current_x.dot(desired_x))
        roll = Quaternion(along, .75 * twist).to_matrix().to_4x4()
        forearm.matrix = Matrix.Translation(before.translation) @ roll @ before.to_3x3().to_4x4()
        bpy.context.view_layer.update()
        if math.degrees(along.angle(hand_along)) > 20:
            raise RuntimeError(f"Sterling {side} {style}: wrist flexion exceeds 20 degrees at {p:.3f}")
        _point_hand(arm, side, frame)


def _matteo_pose(arm: bpy.types.Object, p: float, style: str) -> None:
    breath = math.sin(math.tau * p)
    talk = _pulse(p, .43, .39) if style == "talk" else 0.0
    count = _pulse(p, .52, .45) if style == "react" else 0.0
    beat = max(_pulse(p, .20 + i * .112, .050) for i in range(6)) if style == "react" else 0.0
    for name in ("DEF-spine.001", "DEF-spine.002", "DEF-spine.003", "DEF-neck", "DEF-head"):
        arm.pose.bones[name].rotation_quaternion = Quaternion()
    _torso(arm, .65 + .30 * breath + 2.2 * talk + 1.6 * count, .45 * talk, -1.45 * talk)
    head = arm.pose.bones["DEF-head"]
    nod_axis = head.bone.matrix_local.to_3x3().inverted() @ Vector((1, 0, 0))
    head.rotation_quaternion = Quaternion(nod_axis, math.radians(3.5 * talk + 6 * count + .8 * beat))
    for side in ("L", "R"):
        for stem in ("upper_arm", "forearm", "hand"):
            arm.pose.bones[f"DEF-{stem}.{side}"].rotation_quaternion = Quaternion()
        bpy.context.view_layer.update()
        shoulder = arm.pose.bones[f"DEF-upper_arm.{side}"].head.copy()
        if side == "L":
            wrist = Vector((.135 - .022 * talk - .018 * count, -.205 - .026 * talk - .052 * count,
                            shoulder.z - .305 + .074 * talk + .035 * count + .002 * breath))
            pole = shoulder + Vector((.30, -.16, -.44))
            up = Vector((.08, -.81, .58)).normalized()
        else:
            lift = .45 * talk + .77 * count
            wrist = shoulder + Vector((-.095 - .045 * lift, .015 - .34 * lift - .019 * beat,
                                       -.557 + .27 * lift + .036 * beat))
            pole = shoulder + Vector((-.16, .07, -.40))
        _solve_2bone_ik_world(arm, f"DEF-upper_arm.{side}", f"DEF-forearm.{side}", wrist, pole, 1.0)
        forearm = arm.pose.bones[f"DEF-forearm.{side}"]
        along = (forearm.tail - forearm.head).normalized()
        if side == "R":
            # The right hand's Blender X is reversed by Humanoid retargeting.
            # Aim the imported edge outboard so the palm faces the cassock.
            edge = Vector((1, 0, 0))
            across = (edge - along * edge.dot(along)).normalized()
            frame = Matrix((across, along, across.cross(along))).transposed()
        else:
            # Let the palm face forward and up without hinging it away from the sleeve.
            tangent = (along - up * along.dot(up)).normalized()
            correction = along.rotation_difference(tangent)
            fraction = min(1.0, math.radians(16.0) / max(correction.angle, 1e-6))
            hand_along = Quaternion().slerp(correction, fraction) @ along
            frame = _hand_frame(hand_along, up)
        before = forearm.matrix.copy()
        across = before.to_3x3().col[0].normalized()
        desired = frame.col[0]
        if side == "L":
            desired = (desired - along * desired.dot(along)).normalized()
        twist = math.atan2(along.dot(across.cross(desired)), across.dot(desired))
        roll = Quaternion(along, (.75 if side == "L" else 1.0) * twist).to_matrix().to_4x4()
        forearm.matrix = Matrix.Translation(before.translation) @ roll @ before.to_3x3().to_4x4()
        bpy.context.view_layer.update()
        _point_hand(arm, side, frame)


def _foundation_pose(role: str, arm: bpy.types.Object, p: float, style: str) -> None:
    """Physical left-hand contact targets; the feet and clavicles never travel."""
    if role == "sterling":
        _sterling_pose(arm, p, style)
        return
    if role == "father_matteo":
        _matteo_pose(arm, p, style)
        return
    breath = math.sin(math.tau * p)
    talk = _pulse(p, .36, .29) if style == "talk" else 0.0
    notice = _pulse(p, .50, .42) if style == "react" else 0.0
    shoulder = arm.pose.bones["DEF-upper_arm.L"].head.copy()
    hips = arm.pose.bones["DEF-hips"].head.z
    travel = {
        "jed": (.17, -.27, .18, 5.0),
        "hank": (.20, -.15, .05, 1.5),
    }[role]
    side, forward, lift, bend = travel
    turn = 12 * notice if role == "jed" else -2.1 * talk
    _torso(arm, bend + .95 * breath + 2.6 * talk, .7 * breath, turn)
    if role == "hank":
        lift += .23 * notice
        forward -= .12 * notice
    elif role == "jed":
        lift += .023 * notice
        forward -= .018 * notice
    wrist = Vector((side + .007 * breath, shoulder.y + forward, hips + lift + .008 * breath))
    pole = Vector((shoulder.x + .076, shoulder.y + .09, hips + .14))
    _solve_2bone_ik_world(arm, "DEF-upper_arm.L", "DEF-forearm.L", wrist, pole, 1.0)
    if role == "hank":
        frame = _hand_frame(Vector((-.04, -.13, -.98)), Vector((-.61, -.76, .18)))
    else:
        frame = _hand_frame(Vector((-.40, -.86, .17)), Vector((-.19, .05, -.98)))
    _point_hand(arm, "L", frame)
    right_beat = .22 * talk
    if role == "jed":
        right_beat += .12 * notice
    _right_gesture(arm, right_beat, .040)


def _signature_pose(source: bpy.types.Object, target: bpy.types.Object, pose, style: str, frame: int, total: int, edit_head: bool = False) -> None:
    edited = [
        f"DEF-{stem}.{side}"
        for side in ("L", "R")
        for stem in ("upper_arm", "forearm", "hand")
    ] + ["DEF-spine.001", "DEF-spine.002", "DEF-spine.003"]
    if edit_head:
        edited += ["DEF-neck", "DEF-head"]
    for name in edited:
        _transfer_rotation(source.pose.bones[name], target.pose.bones[name])
    bpy.context.view_layer.update()
    if pose is _amos_pose:
        pose(target, frame / total, style, total)
    else:
        pose(target, frame / total, style)
    for name in edited:
        _transfer_rotation(target.pose.bones[name], source.pose.bones[name])


def _load_target_rig(stem: str) -> bpy.types.Object:
    old_objects = set(bpy.data.objects)
    path = ROOT / "assets/models/npc" / f"{stem}.glb"
    bpy.ops.import_scene.gltf(filepath=str(path), bone_heuristic="TEMPERANCE")
    imported = set(bpy.data.objects) - old_objects
    target = next(obj for obj in imported if obj.type == "ARMATURE")
    inverse_world = target.matrix_world.inverted()
    if any(abs(inverse_world[i][j] - float(i == j)) > 1e-4 for i in range(4) for j in range(4)):
        raise RuntimeError(f"{stem} armature must be in model space")
    for obj in imported:
        if obj != target:
            bpy.data.objects.remove(obj, do_unlink=True)
    return target


def main() -> None:
    foundation = "--foundation" in sys.argv
    sterling_only = "--sterling-only" in sys.argv
    matteo_only = "--matteo-only" in sys.argv
    if matteo_only and sterling_only:
        raise ValueError("Choose only one actor")
    foundation = foundation or matteo_only
    if sterling_only and not foundation:
        raise ValueError("--sterling-only requires --foundation")
    output = OUTPUT_GLB.with_name("ual_foundation.glb") if foundation else OUTPUT_GLB
    if sterling_only:
        output = output.with_name("ual_sterling.glb")
    if matteo_only:
        output = output.with_name("ual_matteo.glb")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(UAL_SOURCE))
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    bpy.context.scene.render.fps = 30

    if arm.animation_data is None:
        arm.animation_data_create()
    for tr in list(arm.animation_data.nla_tracks):
        arm.animation_data.nla_tracks.remove(tr)

    exported_actions: list[tuple[str, bpy.types.Action]] = []
    # Bake grounded versions of every standing UAL clip (preserving original clip names!)
    for cname in ([] if foundation else GROUNDED_STANDING_CLIPS):
        baked = _bake_grounded_clip(arm, cname, cname + "_Grounded")
        exported_actions.append((cname, baked))

    signatures = {
        "flint": (_flint_pose, [("flint_tonic_idle", "idle", 126), ("flint_tonic_talk", "talk", 108),
                                ("flint_tonic_react", "react", 93)]),
        "amos": (_amos_pose, [("amos_idle", "idle", 132), ("amos_talking", "talk", 105),
                              ("amos_onion_bite", "bite", 96)]),
        "boone": (_boone_pose, [("boone_idle", "idle", 135), ("boone_talking", "talk", 108),
                                ("boone_holster_warn", "warn", 93)]),
        "ruby": (_ruby_pose, [("ruby_card_idle", "idle", 120), ("ruby_card_talk", "talk", 102),
                              ("ruby_card_react", "react", 93)]),
    }
    if foundation:
        beats_by_role = {
            "father_matteo": ("matteo", "prime_count", 112), "jed": ("jed", "nervous_glance", 92),
            "hank": ("hank", "lantern_check", 95), "sterling": ("sterling", "austere_tilt", 91),
        }
        signatures = {
            role: (lambda arm, p, style, role=role: _foundation_pose(role, arm, p, style),
                   [(f"{prefix}_idle", "idle", 126), (f"{prefix}_talk", "talk", 105),
                    (f"{prefix}_{tell}", "react", frames)])
            for role, (prefix, tell, frames) in beats_by_role.items()
        }
    if sterling_only:
        signatures = {"sterling": signatures["sterling"]}
    if matteo_only:
        signatures = {"father_matteo": signatures["father_matteo"]}
    for npc_id, (pose, beats) in signatures.items():
        target = _load_target_rig(NPC_MODELS[npc_id])
        for name, style, frames in beats:
            def callback(source, frame, total):
                _signature_pose(source, target, pose, style, frame, total, npc_id in ("sterling", "father_matteo"))

            # Both ends of the base are the same standing pose, simplifying dialogue transitions.
            action = _bake_grounded_clip(arm, "Idle_Loop", name + "_Baked", frames, callback)
            exported_actions.append((name, action))
        bpy.data.objects.remove(target, do_unlink=True)

    for cname in ([] if foundation else PASSTHROUGH_CLIPS):
        exported_actions.append((cname, bpy.data.actions[cname]))

    keep_actions = {act for _, act in exported_actions}
    for act in list(bpy.data.actions):
        if act not in keep_actions:
            bpy.data.actions.remove(act, do_unlink=True)

    # Rename actions cleanly to their final NLA names
    arm.animation_data.action = None
    for final_name, act in exported_actions:
        act.name = final_name
        tr = arm.animation_data.nla_tracks.new()
        tr.name = final_name
        strip = tr.strips.new(final_name, int(round(act.frame_range[0])), act)
        strip.name = final_name

    # Reset armature to clean T-pose rest before export
    for pb in arm.pose.bones:
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_quaternion = (1.0, 0.0, 0.0, 0.0)
        pb.rotation_euler = (0.0, 0.0, 0.0)
        pb.scale = (1.0, 1.0, 1.0)
    bpy.context.view_layer.update()

    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    output.parent.mkdir(parents=True, exist_ok=True)
    res = bpy.ops.export_scene.gltf(
        filepath=str(output),
        use_selection=True,
        export_format="GLB",
        export_yup=True,
        export_animations=True,
        export_nla_strips=True,
        export_animation_mode="NLA_TRACKS",
        export_cameras=False,
        export_lights=False,
    )
    if "FINISHED" not in res:
        raise RuntimeError("Failed to export curated UAL GLB")
    print(f"EXPORTED {output} ({output.stat().st_size} bytes) with {len(exported_actions)} clips")


if __name__ == "__main__":
    main()
