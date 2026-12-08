class_name OperatorHandDirector
extends Node3D

## Presentation only: the wire, ink, and glyph clock remain owned by the session and WriterRig.
enum HandState { HIDDEN, IDLE_AT_KEY, KEYING, CRAMP_CLAW, WRITING_DELEGATED, UNCONSCIOUS_TAP }
signal finger_tapped(offset: float)

const HAND := preload("res://assets/models/operator/operator_right_hand_v2.glb")
const SHADE := preload("res://materials/shaders/arm_into_dark.gdshader")
const TAP_SAMPLE := preload("res://audio/sfx/foley/clock_tick.wav")
const TAP_OFFSETS := [0.0, 0.22, 0.58]
const TAP_COOLDOWN := 18.0
const IDLE_BEFORE_TAP := 2.0
# Local contact anchors calibrated against the skinned distal phalanges.
const THUMB_PAD := Vector3(0.009117741, 0.014245897, -0.003960717)
const TAP_PAD := Vector3(0.006359, 0.026368, -0.000884)
const INDEX_PAD := Vector3(-0.003587687, 0.026651291, -0.002257207)
const MIDDLE_PAD := Vector3(-0.008096638, 0.013284909, -0.005564628)
# The production 3D ebonite face is 6 mm higher than the hidden Knob proxy.
const KNOB_FACE_Y := 0.034 - 0.018
const KEY_BASIS := Basis(Vector3.UP, 0.13)
const KEY_REST_DELAY := 2.5
# The sculpt's ulnar heel and the underside of the cuff lip.
const PALM_SUPPORT := Vector3(0.0226, -0.0263, 0.0012)
const CUFF_SUPPORT := Vector3(0.0213, -0.0270, -0.006)
const STOW_OFFSET := Vector3(0.16, 0.02, 0.34)

var state := HandState.HIDDEN
var cramp_weight := 0.0
var false_word_active := false
var pen_socket: BoneAttachment3D
var pen_nib: MeshInstance3D
var skeleton: Skeleton3D
var model: Node3D
var _office: M1OfficeController
var _session: TelegraphSessionController
var _station: SeatedStationController
var _campaign: CampaignStateStore
var _cramp: GlassArmCramp
var _tension: TensionDirector
var _amendment: DeskAmendment
var _briefing: Node
var _key: TelegraphKey
var _knob: MeshInstance3D
var _desk_y := 0.75
var _sender: OperatorKeySender
var _rig: WriterRig
var _resting_pen: Node3D
var _pen: Node3D
var _tap_audio: AudioStreamPlayer3D
var _tap_age := 0.0
var _forced_tap := false
var _spasm_age := 0.0
var _spasm_duration := 0.0
var _spasm_strength := 0.0
var _next_beat := 0
var _cooldown := 0.0
var _quiet_input_age := 0.0
var _age := 0.0
var _presence := 0.0
var _key_blend := 0.0
var _idle_at_key_age := 0.0
var _key_rest := 0.0
var _key_ready := 0.0
var _write_blend := 0.0
var _thumb_tip := -1
var _index_tip := -1
var _middle_tip := -1
var _writer_reference := Basis.IDENTITY
var _pen_tilt := 0.0
var _poses: Dictionary[StringName, Array] = {}

func _ready() -> void:
	_office = get_parent() as M1OfficeController
	if _office == null:
		return
	_session = _office.session_controller
	_station = _office.get_node("SeatedStationController") as SeatedStationController
	_campaign = get_node_or_null("/root/CampaignState") as CampaignStateStore
	_cramp = _office.get_node("GlassArmCramp") as GlassArmCramp
	_tension = _office.get_node("TensionDirector") as TensionDirector
	_amendment = _office.get_node("DeskAmendment") as DeskAmendment
	_briefing = _office.get_node("HankPrologueBriefing")
	_sender = _office.get_node("OperatorKeySender") as OperatorKeySender
	_key = _session.telegraph_key
	_knob = _key.get_node("Lever/Knob") as MeshInstance3D
	var desk := _office.get_node("DeskSetup/DeskSolid/CollisionShape3D") as CollisionShape3D
	_desk_y = desk.to_global(Vector3.UP * ((desk.shape as BoxShape3D).size.y * 0.5)).y
	_rig = _session.transcript_paper.get_writer_rig()
	_resting_pen = _session.transcript_paper.get_node("RestingPen") as Node3D
	build_visual(_rig)
	_rig.visual_override_active = true
	_rig._apply_visibility(false)
	_session.scheduler.playback_started.connect(_on_playback_started)
	_office.document_viewer.document_opened.connect(func(_doc: String) -> void: _hide_hand())
	(_office.get_node("PauseMenu") as PauseMenu).paused.connect(_hide_hand)
	(_office.get_node("AmendmentEditor") as AmendmentEditor).editor_opened.connect(_hide_hand)
	RenderingServer.frame_pre_draw.connect(_align_pen_to_writer)
	# Run after the production pen, seated pose, and key contact update.
	process_priority = 10
	_tap_audio = AudioStreamPlayer3D.new()
	_tap_audio.name = "FingerOnWood"
	_tap_audio.stream = TAP_SAMPLE
	_tap_audio.pitch_scale = 1.65
	_tap_audio.volume_db = -22.0
	_tap_audio.bus = &"Foley"
	add_child(_tap_audio)
	model.hide()

## Shared by the office and the neutral-light art capture.
func build_visual(rig: WriterRig) -> void:
	model = HAND.instantiate() as Node3D
	add_child(model)
	model.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var overlay := ShaderMaterial.new()
	overlay.shader = SHADE
	for item in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := item as MeshInstance3D
		mesh.layers = 2
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var matte := mesh.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
		matte.roughness = 1.0
		matte.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		matte.vertex_color_use_as_albedo = true
		matte.vertex_color_is_srgb = true
		matte.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		if String(mesh.name).begins_with("Skin"):
			matte.albedo_color = Color(0.88, 0.88, 0.88)
		mesh.material_override = matte
		if String(mesh.name).begins_with("Sleeve"):
			mesh.material_overlay = overlay
	var clips := model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	for clip in [&"idle_at_key", &"key_press", &"pen_grip", &"cramp_claw", &"tap_finger"]:
		clips.play(clip)
		clips.seek(2.0 / 30.0 if clip == &"tap_finger" else 0.0, true)
		var pose: Array[Quaternion] = []
		for bone in skeleton.get_bone_count():
			pose.append(skeleton.get_bone_pose_rotation(bone))
		_poses[clip] = pose
	clips.stop(true)
	_set_pose(&"pen_grip", &"pen_grip", 0.0, 0.0)
	_thumb_tip = skeleton.find_bone("thumb_3")
	_index_tip = skeleton.find_bone("index_3")
	_middle_tip = skeleton.find_bone("middle_3")
	pen_socket = BoneAttachment3D.new()
	pen_socket.name = "PenSocket"
	pen_socket.bone_name = "pen_socket"
	skeleton.add_child(pen_socket)
	_pen = Node3D.new()
	_pen.name = "Pen"
	pen_socket.add_child(_pen)
	# The socket's local +Y is the authored holder axis. Keep the legacy
	# nib centre and tip offsets, without keeping the legacy two-mm break.
	_writer_reference = (rig.global_basis.inverse() * rig.get_pen_nib_world_transform().basis).orthonormalized()
	var old_pen := rig.get_node("%s/Pen" % rig._get_hand_path())
	var shaft := old_pen.get_node("Shaft").duplicate() as MeshInstance3D
	var shaft_mesh := shaft.mesh.duplicate() as CylinderMesh
	shaft_mesh.height = 0.1535
	shaft_mesh.bottom_radius = 0.0042
	shaft_mesh.top_radius = 0.0042
	shaft_mesh.radial_segments = 24
	shaft.mesh = shaft_mesh
	shaft.position.y = 0.02825
	var nib := old_pen.get_node("Nib").duplicate() as MeshInstance3D
	var ferrule := MeshInstance3D.new()
	ferrule.name = "Ferrule"
	ferrule.position.y = -0.042
	var collar := CylinderMesh.new()
	collar.top_radius = 0.0045
	collar.bottom_radius = 0.0044
	collar.height = 0.013
	collar.radial_segments = 20
	collar.material = preload("res://materials/style_tests/metal_brass_aged.tres")
	ferrule.mesh = collar
	for part: MeshInstance3D in [shaft, nib, ferrule]:
		part.layers = 2
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_pen.add_child(part)
	pen_nib = nib

func _process(delta: float) -> void:
	if _office == null:
		return
	_age += delta
	_spasm_age = maxf(0.0, _spasm_age - delta)
	_quiet_input_age += delta
	_cooldown = maxf(0.0, _cooldown - delta)
	if _hidden():
		_hide_hand()
		return
	var writing := _rig.is_active()
	var seizing := _cramp.is_cramp_delay_active() or _amendment._cramp_hold > 0.0
	var keying := _key.get_press_amount() > 0.02 or _key.is_held() or _sender._is_keying
	var tapping := state == HandState.UNCONSCIOUS_TAP and _wire_quiet() and (
		_forced_tap or _office.shift_director.get_phase() == ShiftDirector.Phase.WAITING)
	if not tapping and state == HandState.UNCONSCIOUS_TAP:
		_stop_tapping()
	if writing or seizing or keying:
		_stop_tapping()
		state = HandState.CRAMP_CLAW if seizing else (HandState.WRITING_DELEGATED if writing else HandState.KEYING)
	elif not tapping:
		if state == HandState.IDLE_AT_KEY and _can_start_tap():
			state = HandState.UNCONSCIOUS_TAP
			_cooldown = TAP_COOLDOWN
			_tap_age = 0.0
			_next_beat = 0
		else:
			state = HandState.IDLE_AT_KEY
	elif _tap_age >= TAP_OFFSETS.back() + 0.13:
		_forced_tap = false
		state = HandState.IDLE_AT_KEY
	else:
		_tap_age += delta
	false_word_active = writing and _is_false_word()
	var intensity := maxf(0.55, _cramp.get_cramp_visual_intensity()) if seizing else 0.0
	var spasm := _spasm_strength * _spasm_age / maxf(_spasm_duration, 0.001) if writing else 0.0
	cramp_weight = minf(1.0, intensity + (0.35 if false_word_active else 0.0) + spasm)
	_key_blend = move_toward(_key_blend, float(keying and not seizing), delta / 0.06)
	_write_blend = move_toward(_write_blend, float(writing), delta / 0.14)
	if state == HandState.IDLE_AT_KEY:
		_presence = move_toward(_presence, 0.0, delta / 0.22)
		if _presence <= 0.001:
			model.hide()
			_pen.hide()
			return
	else:
		var enter_time := 0.055 if keying or seizing else (0.015 if state == HandState.UNCONSCIOUS_TAP else 0.14)
		_presence = move_toward(_presence, 1.0, delta / enter_time)
	var was_visible := model.visible
	model.show()
	_pen.visible = writing
	if writing:
		_resting_pen.hide()
		_update_writing()
	else:
		_update_at_key(was_visible, delta)

func _hidden() -> bool:
	if not _office.operator_seat.is_settled() or _station.current_view != SeatedStationController.View.DESK:
		return true
	if _briefing.is_active():
		return true
	# The physical correction owns world input but isn't itself an overlay.
	if not _amendment.writing:
		return _office.is_world_view_blocked()
	var editor := _office.amendment_editor
	var arrival := _office.get_node("ShiftArrival") as ShiftArrival
	var pause := _office.get_node("PauseMenu") as PauseMenu
	return _office.document_viewer.is_open() or _office.routing_board.is_open \
		or (editor != null and (editor.is_open() or editor.owns_transition_frame())) \
		or arrival.is_running() or pause.is_paused or _office.get_node("IntroCard").visible \
		or _office.shift_end_card.is_running()

func _set_pose(from: StringName, to: StringName, blend: float, claw: float) -> void:
	var first := _poses[from]
	var last := _poses[to]
	var cramp := _poses[&"cramp_claw"]
	for i in skeleton.get_bone_count():
		var a: Quaternion = first[i]
		var b: Quaternion = last[i]
		skeleton.set_bone_pose_rotation(i, a.slerp(b, blend).slerp(cramp[i], claw))

func _update_writing() -> void:
	_set_pose(&"idle_at_key", &"pen_grip", _write_blend, cramp_weight)
	# Keep the three contact fingers planted on the holder during a spasm;
	# the free fingers, wrist and sleeve carry the visible tension.
	for name in [&"index", &"middle", &"thumb"]:
		for joint in range(1, 4):
			var bone := skeleton.find_bone("%s_%d" % [name, joint])
			var rest: Quaternion = _poses[&"pen_grip"][bone]
			skeleton.set_bone_pose_rotation(bone, rest)
	_pen_tilt = deg_to_rad(7.0) if false_word_active else 0.0
	_pen_tilt += sin(_age * TAU * 17.0) * (0.022 * cramp_weight)
	skeleton.force_update_all_bone_transforms()
	_align_pen_to_writer()

func _align_pen_to_writer() -> void:
	# The dip/withdrawal Tween runs after node processing; sample that final
	# frame pose again just before drawing so the nib cannot lag the ink.
	if not is_inside_tree() or not model.visible or not _pen.visible:
		return
	var reference := _rig.get_pen_nib_world_transform().orthonormalized()
	var basis := Basis(reference.basis.x, _pen_tilt) * reference.basis * _writer_reference.inverse()
	var tip := _pen_point_in_model(pen_nib.position + Vector3.DOWN * 0.011)
	model.global_transform = Transform3D(basis, reference * (Vector3.DOWN * 0.011) - basis * tip)

func _pen_point_in_model(point: Vector3) -> Vector3:
	return skeleton.transform * skeleton.get_bone_global_pose(pen_socket.bone_idx) * _pen.transform * point

func _update_at_key(was_visible: bool, delta: float) -> void:
	var tap := state == HandState.UNCONSCIOUS_TAP
	var calling := _office.shift_director.get_phase() == ShiftDirector.Phase.CALLING
	_idle_at_key_age = _idle_at_key_age + delta if state == HandState.IDLE_AT_KEY and not calling else 0.0
	_key_rest = move_toward(_key_rest, float(_idle_at_key_age >= KEY_REST_DELAY), delta / 0.65)
	_key_ready = move_toward(_key_ready, 0.0, delta / 0.20)
	var work := _key_blend if cramp_weight == 0.0 else 0.0
	var beat := _tap_weight() if tap else 0.0
	_set_pose(&"idle_at_key", &"tap_finger" if tap else &"key_press", beat if tap else work, cramp_weight)
	var tremor := sin(_age * TAU * 19.0) * cramp_weight
	var pitch := -0.115 if tap else lerpf(-0.055, -0.19, work)
	var roll := lerpf(0.32 if tap else 0.115, 0.045, work) + tremor * 0.038
	var key_yaw := Basis(Vector3.UP, lerpf(0.22, 0.13, work)) if not tap else KEY_BASIS
	var basis := key_yaw * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.FORWARD, roll)
	var knob_top := _knob.to_global(Vector3(0, KNOB_FACE_Y, 0))
	skeleton.force_update_all_bone_transforms()
	var pad := _index_model_position()
	var anchor := (pad + _middle_model_position()) * 0.5
	var touch := knob_top + _knob.global_basis * Vector3(-0.002, 0.0007, 0.0)
	var idle := knob_top + Vector3(0.176, 0.0, -0.012 + 0.004 * _key_rest)
	var support_gap := 0.0014 - 0.0007 * _key_rest if tap else 0.00145 - 0.00030 * _key_rest
	idle.y = _desk_y - minf((basis * PALM_SUPPORT).y, (basis * CUFF_SUPPORT).y) + support_gap
	var wanted := idle.lerp(touch - basis * anchor, work)
	if cramp_weight > 0.0:
		var seized := touch + Vector3(tremor * 0.0016, 0.015 * cramp_weight, 0.005)
		wanted = seized - basis * anchor
	elif tap:
		# Beside the key rather than on the lever; the wrist stays planted.
		var wood := _key.global_position + Vector3(0.054, 0.0, -0.044)
		wood.y = _desk_y + 0.0007 + (1.0 - beat) * 0.010
		var tap_target := wood - basis * pad
		wanted = Vector3(tap_target.x, maxf(tap_target.y, idle.y - 0.002), tap_target.z)
	wanted += STOW_OFFSET * (1.0 - _presence)
	var follow := 1.0 if tap or state == HandState.KEYING or state == HandState.CRAMP_CLAW else 1.0 - exp(-delta * 27.0)
	model.global_transform = Transform3D(basis, model.global_position.lerp(wanted, follow) if was_visible else wanted)
	if tap:
		while _next_beat < TAP_OFFSETS.size() and _tap_age >= TAP_OFFSETS[_next_beat]:
			_tap_audio.global_position = model.to_global(pad)
			_tap_audio.play()
			finger_tapped.emit(TAP_OFFSETS[_next_beat])
			_next_beat += 1

func _index_model_position() -> Vector3:
	var pad := TAP_PAD if state == HandState.UNCONSCIOUS_TAP else INDEX_PAD
	return skeleton.transform * skeleton.get_bone_global_pose(_index_tip) * pad

func _thumb_model_position() -> Vector3:
	return skeleton.transform * skeleton.get_bone_global_pose(_thumb_tip) * THUMB_PAD

func _middle_model_position() -> Vector3:
	return skeleton.transform * skeleton.get_bone_global_pose(_middle_tip) * MIDDLE_PAD

func _tap_weight() -> float:
	var weight := 0.0
	for i in TAP_OFFSETS.size():
		var since: float = _tap_age - TAP_OFFSETS[i]
		var release := 0.11 if i == 1 else 0.065
		if since >= -0.045 and since < release:
			var contact := 1.0 + since / 0.045 if since < 0.0 else 1.0 - since / release
			weight = maxf(weight, contact)
	return weight

func pulse_false_word_spasm(strength: float = 0.45, duration: float = 0.35) -> void:
	_spasm_strength = clampf(strength, 0.0, 1.0)
	_spasm_duration = maxf(0.0, duration)
	_spasm_age = _spasm_duration

func trigger_one_shot_tap() -> bool:
	if _office == null or not _wire_quiet() or _hidden() or _rig.is_active() \
			or state != HandState.IDLE_AT_KEY or _key.is_held() or _sender._is_keying:
		return false
	_forced_tap = true
	state = HandState.UNCONSCIOUS_TAP
	_cooldown = TAP_COOLDOWN
	_tap_age = 0.0
	_next_beat = 0
	return true

func _wire_quiet() -> bool:
	return not TensionDirector.wire_busy(_office)

func _can_start_tap() -> bool:
	if _cooldown > 0.0 or _quiet_input_age < IDLE_BEFORE_TAP or not _wire_quiet() \
			or _office.shift_director.get_phase() != ShiftDirector.Phase.WAITING:
		return false
	var director := _office.shift_director
	var silence := _office.get_node("SilenceThree") as SilenceThree
	var before_hook := (_campaign == null or _campaign.day_index <= 1) \
		and director.get_slot_index() == silence.slot_index and director.get_phase_timer() < silence.gutter_after_seconds
	return _tension.menace >= 0.45 or before_hook

func _is_false_word() -> bool:
	if _amendment.writing or not _rig.is_motion_pending():
		return false
	var scenario := _session.get_current_scenario()
	var transmission := scenario.transmission_data if scenario != null else null
	if transmission == null or transmission.true_message == transmission.written_transcript:
		return false
	var glyph := _rig.get_last_glyph_index()
	var truth := transmission.true_message.split(" ", false)
	var copy := transmission.written_transcript.split(" ", false)
	for i in copy.size():
		if glyph < copy[i].length():
			return glyph >= 0 and (i >= truth.size() or copy[i] != truth[i])
		glyph -= copy[i].length()
	return false

func _input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null:
		if not motion.relative.is_zero_approx() or not motion.screen_relative.is_zero_approx():
			_quiet_input_age = 0.0
		if motion.screen_relative.length() > 18.0 or motion.relative.length() > 18.0:
			_stop_tapping()
	elif (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
		_quiet_input_age = 0.0
		_stop_tapping()

func _on_playback_started(_schedule: MorsePlaybackScheduleData) -> void:
	_stop_tapping()

func _hide_hand() -> void:
	_stop_tapping()
	model.hide()
	_pen.hide()
	state = HandState.HIDDEN
	_presence = 0.0
	_idle_at_key_age = 0.0
	_key_rest = 0.0
	_key_ready = 0.0

func _stop_tapping() -> void:
	if state != HandState.UNCONSCIOUS_TAP:
		return
	state = HandState.IDLE_AT_KEY
	_forced_tap = false
	_tap_audio.stop()
	_set_pose(&"idle_at_key", &"idle_at_key", 0.0, 0.0)
