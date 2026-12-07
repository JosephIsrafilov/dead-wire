class_name PeripheralGazeCue
extends Node3D

const BAND_MIN := 32.0
const BAND_MAX := 58.0
const DIRECT := 22.0
const PEAK := 0.45
const FADE_SECONDS := 0.06
var current_alpha := 0.0
var active_anchor_index := -1
var cooldown_remaining := 0.0
var _fade_left := 0.0
var _fade_start_alpha := 0.0
var _forced := -1
var _rng := RandomNumberGenerator.new()
var _eyes: Node3D
var _ink: StandardMaterial3D
@onready var _office := get_parent() as M1OfficeController
@onready var _campaign := get_node("/root/CampaignState") as CampaignStateStore
@onready var _tension := _office.get_node("TensionDirector") as TensionDirector
@onready var _anchors := get_children()

func _ready() -> void:
	process_priority = 24
	process_mode = Node.PROCESS_MODE_ALWAYS
	_eyes = Node3D.new()
	add_child(_eyes)
	_ink = AirParticleVisual.material_for(AirParticleVisual.radial(Color(0.76, 0.82, 0.88)))
	_ink.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.017
	quad.material = _ink
	for x in [-0.032, 0.032]:
		var eye := MeshInstance3D.new()
		eye.mesh = quad
		eye.position.x = x
		eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_eyes.add_child(eye)
	_eyes.hide()
	_office.session_controller.scheduler.playback_started.connect(_on_wire_started)

func _process(delta: float) -> void:
	advance(delta)

func is_cue_visible() -> bool:
	return _eyes.visible and current_alpha > 0.0

func force_anchor_for_test(index: int) -> void:
	_forced = index if index >= 0 and index < _anchors.size() else -1
	cooldown_remaining = 0.0
	_fade_left = 0.0
	active_anchor_index = -1
	current_alpha = 0.0
	_eyes.hide()

func advance(delta: float) -> void:
	cooldown_remaining = maxf(0.0, cooldown_remaining - delta)
	if not _eligible():
		_clear()
		return
	if _fade_left > 0.0:
		_fade_left = maxf(0.0, _fade_left - delta)
		current_alpha = _fade_start_alpha * _fade_left / FADE_SECONDS
		_ink.albedo_color.a = current_alpha
		if _fade_left <= 0.0:
			_eyes.hide()
		return
	var camera := _office.player.camera
	if active_anchor_index < 0:
		if cooldown_remaining > 0.0:
			return
		for index in _anchors.size():
			if _forced != -1 and index != _forced:
				continue
			var candidate := _angle(camera, index)
			if candidate >= BAND_MIN and candidate <= BAND_MAX:
				active_anchor_index = index
				break
	if active_anchor_index < 0:
		return
	var angle := _angle(camera, active_anchor_index)
	if angle < DIRECT:
		active_anchor_index = -1
		_forced = -1
		cooldown_remaining = _rng.randf_range(35.0, 55.0)
		_fade_left = FADE_SECONDS
		_fade_start_alpha = current_alpha
		return
	if angle < BAND_MIN or angle > BAND_MAX:
		_eyes.hide()
		return
	var anchor := _anchors[active_anchor_index] as Node3D
	_eyes.global_position = anchor.global_position
	_eyes.look_at(Vector3(camera.global_position.x, anchor.global_position.y, camera.global_position.z))
	current_alpha = move_toward(current_alpha, PEAK, delta * 4.0)
	_ink.albedo_color.a = current_alpha
	_eyes.show()

func _eligible() -> bool:
	return not get_tree().paused and _campaign.day_index >= 2 and _tension.menace >= 0.55 \
		and not _office.shift_director.is_shift_over() and not _office.is_world_view_blocked() \
		and not TensionDirector.wire_busy(_office)

func _angle(camera: Camera3D, index: int) -> float:
	var anchor := _anchors[index] as Node3D
	return rad_to_deg((-camera.global_basis.z).angle_to(camera.global_position.direction_to(anchor.global_position)))

func _on_wire_started(_schedule: MorsePlaybackScheduleData) -> void:
	_clear()

func _clear() -> void:
	_eyes.hide()
	active_anchor_index = -1
	current_alpha = 0.0
	_fade_left = 0.0
