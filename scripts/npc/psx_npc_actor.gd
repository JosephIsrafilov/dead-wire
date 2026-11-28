class_name PSXNpcActor
extends Node3D
## Shared imported PSX humanoid animation and axis-aware local skeletal gaze.
## Model-local forward is +Z; a saloon actor faces the room with rotation.y = PI.

signal interaction_requested(actor: PSXNpcActor)

const HEAD_LOOK := preload("res://scripts/npc/psx_npc_head_look.gd")
const CLIPS := [&"idle_prop", &"talk_nod", &"react_tell", &"pour_serve"]

@export var model_scene: PackedScene
@export var focus_offset := Vector3(0.0, 1.40, 0.25)
@export var look_reach := 6.5
@export var look_half_angle := 75.0
@export var player_camera: Camera3D
@export var ambient_glance_enabled := false
@export var prompt_ru := "Поговорить"
@export var prompt_en := "Talk"

var skeleton: Skeleton3D
var animation_player: AnimationPlayer
var interactable: Interactable
var _neck := -1
var _head := -1
var _angles := Vector2.ZERO
var _override: Variant = null
var _rest_rotations: Dictionary = {}
var _glance_timer := 5.5
var _glance_elapsed := 0.65
var _ambient_offset := Vector2.ZERO
var _beat_angles := Vector2.ZERO
var _beat_duration := 0.30
var _beat_left := 0.0

func _ready() -> void:
	if model_scene == null:
		return
	var model := model_scene.instantiate() as Node3D
	model.name = "Model"
	add_child(model)
	skeleton = _find_type(model, "Skeleton3D") as Skeleton3D
	animation_player = _find_type(model, "AnimationPlayer") as AnimationPlayer
	if skeleton == null or animation_player == null:
		push_error("PSXNpcActor requires imported Skeleton3D and AnimationPlayer.")
		return
	_prepare_materials(model)
	_prepare_animations()
	_neck = skeleton.find_bone("neck")
	_head = skeleton.find_bone("head")
	for index in [_neck, _head]:
		if index >= 0:
			_rest_rotations[index] = skeleton.get_bone_rest(index).basis.get_rotation_quaternion()
	var look := SkeletonModifier3D.new()
	look.set_script(HEAD_LOOK)
	look.set("update_look", update_head_look)
	skeleton.add_child(look)
	animation_player.animation_finished.connect(_on_animation_finished)
	animation_player.play(&"idle_prop", 0.15)

func _find_type(root_node: Node, type_name: String) -> Node:
	for child in root_node.get_children():
		if child.is_class(type_name):
			return child
		var found := _find_type(child, type_name)
		if found != null:
			return found
	return null

func _prepare_materials(model: Node) -> void:
	for node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for surface in node.mesh.get_surface_count():
			var arrays := node.mesh.surface_get_arrays(surface)
			if arrays[Mesh.ARRAY_COLOR] == null or (arrays[Mesh.ARRAY_COLOR] as PackedColorArray).is_empty():
				push_error("PSXNpcActor imported mesh is missing baked vertex AO.")
		for index in node.mesh.get_surface_count():
			var source := node.get_active_material(index) as StandardMaterial3D
			if source == null:
				continue
			var material := source.duplicate() as StandardMaterial3D
			material.vertex_color_use_as_albedo = true
			material.vertex_color_is_srgb = true
			material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
			material.emission_enabled = false
			if material.resource_name == "Silas antique brass":
				material.metallic = 0.78
				material.roughness = 0.36
				material.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
			elif material.resource_name == "Silas bar glass":
				material.metallic = 0.05
				material.roughness = 0.16
				material.metallic_specular = 0.58
				material.albedo_color = Color(0.96, 0.98, 0.95, 0.30)
				material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				material.cull_mode = BaseMaterial3D.CULL_BACK
				material.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
			else:
				material.roughness = 0.91
				material.metallic = 0.0
				material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
			node.set_surface_override_material(index, material)

func _prepare_animations() -> void:
	# Keep local copies: normalising a shared imported library would change peers.
	var local := AnimationLibrary.new()
	for clip in CLIPS:
		for imported in animation_player.get_animation_list():
			if str(imported).get_file() != str(clip):
				continue
			var animation := animation_player.get_animation(imported).duplicate() as Animation
			animation.loop_mode = Animation.LOOP_LINEAR if clip == &"idle_prop" else Animation.LOOP_NONE
			local.add_animation(clip, animation)
			break
	for library in animation_player.get_animation_library_list():
		animation_player.remove_animation_library(library)
	animation_player.add_animation_library(&"", local)

func play_cue(cue: StringName) -> void:
	if animation_player != null and cue in CLIPS and animation_player.has_animation(cue):
		animation_player.play(cue, 0.12)

func _on_animation_finished(clip: StringName) -> void:
	if clip != &"idle_prop":
		animation_player.play(&"idle_prop", 0.18)

func get_dialogue_focus_point() -> Vector3:
	return to_global(focus_offset)

func set_look_target_override(point: Vector3) -> void:
	_override = point

func clear_look_target_override() -> void:
	_override = null

func get_head_look_angles() -> Vector2:
	return _angles

func pulse_speaking_beat(style: StringName = &"clause") -> void:
	match style:
		&"dry_scoff":
			_beat_angles = Vector2(2.3, 1.1)
			_beat_duration = 0.22
		&"heavy":
			_beat_angles = Vector2(0.45, -2.4)
			_beat_duration = 0.38
		_:
			_beat_angles = Vector2(1.1, -1.8)
			_beat_duration = 0.28
	_beat_left = _beat_duration

func clear_speaking_beat() -> void:
	_beat_left = 0.0

func _process(delta: float) -> void:
	_beat_left = maxf(0.0, _beat_left - delta)
	_ambient_offset = Vector2.ZERO
	if not ambient_glance_enabled or _override != null:
		return
	_glance_timer -= delta
	if _glance_timer <= 0.0:
		_glance_elapsed = 0.0
		_glance_timer = randf_range(5.0, 8.5)
	if _glance_elapsed < 0.65:
		_glance_elapsed = minf(0.65, _glance_elapsed + delta)
		_ambient_offset = Vector2(-6.0, -9.0) * sin(PI * _glance_elapsed / 0.65)

func update_head_look(delta: float) -> void:
	if skeleton == null or _neck < 0 or _head < 0:
		return
	var desired := Vector2.ZERO
	var target: Variant = _override
	if target == null and is_instance_valid(player_camera):
		var eye := to_local(player_camera.global_position) - Vector3(0, 1.72, 0)
		if eye.length() <= look_reach and absf(rad_to_deg(atan2(eye.x, eye.z))) <= look_half_angle:
			target = player_camera.global_position
	if target != null:
		var direction := to_local(target as Vector3) - Vector3(0, 1.72, 0)
		desired.x = clampf(atan2(direction.x, direction.z), -deg_to_rad(42), deg_to_rad(42))
		desired.y = clampf(atan2(direction.y, Vector2(direction.x, direction.z).length()),
			-deg_to_rad(18), deg_to_rad(18))
	_angles = _angles.lerp(desired, 1.0 - exp(-7.0 * maxf(delta, 0.0)))
	# Neck/head have no authored rotation tracks. Start from rest on every pass;
	# conjugate semantic NPC axes by global rest, rather than assuming bone Euler axes.
	_apply_bone_look(_neck, 0.35)
	_apply_bone_look(_head, 0.65)

func _apply_bone_look(index: int, share: float) -> void:
	var npc_to_skeleton := skeleton.global_basis.inverse() * global_basis
	var global_rest := skeleton.get_bone_global_rest(index).basis.orthonormalized()
	var yaw_axis := (global_rest.inverse() * npc_to_skeleton * Vector3.UP).normalized()
	var pitch_axis := (global_rest.inverse() * npc_to_skeleton * Vector3.RIGHT).normalized()
	var beat := _beat_angles * sin(PI * _beat_left / _beat_duration)
	var motion := _ambient_offset if is_processing() and _override == null else Vector2.ZERO
	var yaw := clampf(_angles.x + deg_to_rad(beat.x + motion.x), -deg_to_rad(42), deg_to_rad(42))
	var pitch := clampf(_angles.y + deg_to_rad(beat.y + motion.y), -deg_to_rad(18), deg_to_rad(18))
	var extra := Quaternion(yaw_axis, yaw * share) * Quaternion(pitch_axis, -pitch * share)
	skeleton.set_bone_pose_rotation(index, (_rest_rotations[index] as Quaternion) * extra)

func refresh_locale() -> void:
	if interactable != null:
		interactable.prompt_text = GameLocale.pick(prompt_ru, prompt_en)
