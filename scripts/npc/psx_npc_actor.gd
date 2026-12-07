class_name PSXNpcActor
extends Node3D
## Shared imported PSX humanoid animation and axis-aware local skeletal gaze.
## Model-local forward is +Z; a saloon actor faces the room with rotation.y = PI.

signal interaction_requested(actor: PSXNpcActor)

const HEAD_LOOK := preload("res://scripts/npc/psx_npc_head_look.gd")
const CLIPS := [&"idle_prop", &"talk_nod", &"react_tell", &"pour_serve", &"walk"]

@export var model_scene: PackedScene
@export var shared_animation_library: AnimationLibrary
@export var clip_map: Dictionary = {}
@export var focus_offset := Vector3(0.0, 1.40, 0.25)
@export var eye_height := 1.72
@export var look_reach := 6.5
@export var look_half_angle := 75.0
@export var player_camera: Camera3D
@export var ambient_glance_enabled := false
@export var nervous_glances := false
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
var _glance_direction := -1.0
var _bite_frames: Dictionary = {}
var _bite_audio: AudioStreamPlayer3D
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
	if animation_player == null and shared_animation_library != null:
		animation_player = AnimationPlayer.new()
		model.add_child(animation_player)
	if skeleton == null or animation_player == null:
		push_error("PSXNpcActor requires imported Skeleton3D and AnimationPlayer.")
		return
	_prepare_materials(model)
	_prepare_animations()
	if nervous_glances:
		_glance_timer = 0.40
	_neck = _find_bone(&"Neck")
	_head = _find_bone(&"Head")
	for index in [_neck, _head]:
		if index >= 0:
			_rest_rotations[index] = skeleton.get_bone_rest(index).basis.get_rotation_quaternion()
	var look := SkeletonModifier3D.new()
	look.set_script(HEAD_LOOK)
	look.set("update_look", update_head_look)
	skeleton.add_child(look)
	animation_player.animation_finished.connect(_on_animation_finished)
	if animation_player.has_animation(&"idle_prop"):
		animation_player.play(&"idle_prop", 0.15)

func _find_bone(bone_name: StringName) -> int:
	var index := skeleton.find_bone(bone_name)
	return index if index >= 0 else skeleton.find_bone(str(bone_name).to_lower())

func attach_prop(bone_name: StringName, prop_scene: PackedScene, offset_pos := Vector3.ZERO,
		offset_rot_deg := Vector3.ZERO) -> BoneAttachment3D:
	if skeleton == null or prop_scene == null:
		return null
	var index := _find_bone(bone_name)
	if index < 0:
		return null
	var instance := prop_scene.instantiate()
	if not instance is Node3D:
		instance.free()
		return null
	var attachment := BoneAttachment3D.new()
	attachment.bone_name = skeleton.get_bone_name(index)
	var offset := Node3D.new()
	offset.position = offset_pos
	offset.rotation_degrees = offset_rot_deg
	attachment.add_child(offset)
	offset.add_child(instance)
	# Publish a fully materialized prop; Dummy can query empty surface overrides on live attachments.
	_prepare_materials(offset, true)
	skeleton.add_child(attachment)
	return attachment

func _find_type(root_node: Node, type_name: String) -> Node:
	for child in root_node.get_children():
		if child.is_class(type_name):
			return child
		var found := _find_type(child, type_name)
		if found != null:
			return found
	return null

func _prepare_materials(model: Node, bake_surfaces := false) -> void:
	for node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for surface in node.mesh.get_surface_count():
			var arrays := node.mesh.surface_get_arrays(surface)
			if arrays[Mesh.ARRAY_COLOR] == null or (arrays[Mesh.ARRAY_COLOR] as PackedColorArray).is_empty():
				push_error("PSXNpcActor imported mesh is missing baked vertex AO.")
		if bake_surfaces:
			node.mesh = node.mesh.duplicate() as Mesh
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
			elif material.resource_name == "PSX prop metal":
				material.metallic = 0.72
				material.roughness = 0.36
				material.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
			elif material.resource_name == "PSX prop glass":
				material.metallic = 0.06
				material.roughness = 0.20
				material.metallic_specular = 0.54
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
			if bake_surfaces:
				node.mesh.surface_set_material(index, material)
			else:
				node.set_surface_override_material(index, material)

func _prepare_animations() -> void:
	# Keep local copies: normalising a shared imported library would change peers.
	var local := AnimationLibrary.new()
	for clip in CLIPS:
		if clip == &"walk" and not clip_map.has(clip):
			continue
		if shared_animation_library != null:
			var mapped := StringName(clip_map.get(clip, clip))
			if shared_animation_library.has_animation(mapped):
				var shared_clip := shared_animation_library.get_animation(mapped).duplicate() as Animation
				var animation_root := animation_player.get_node(animation_player.root_node)
				var skeleton_path := animation_root.get_path_to(skeleton)
				for track in range(shared_clip.get_track_count() - 1, -1, -1):
					var path := shared_clip.track_get_path(track)
					if path.get_subname_count() != 1 or skeleton.find_bone(path.get_subname(0)) < 0:
						shared_clip.remove_track(track)
						continue
					shared_clip.track_set_path(track, NodePath("%s:%s" % [skeleton_path, path.get_subname(0)]))
				if shared_clip.get_track_count() > 0:
					shared_clip.loop_mode = Animation.LOOP_LINEAR if clip in [&"idle_prop", &"walk"] else Animation.LOOP_NONE
					local.add_animation(clip, shared_clip)
					continue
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

func add_bite_foley(stream: AudioStream, cue_frames: Dictionary) -> void:
	_bite_frames = cue_frames
	_bite_audio = AudioStreamPlayer3D.new()
	_bite_audio.name = "OnionCrunch"
	_bite_audio.position = Vector3(0.0, eye_height - 0.13, 0.18)
	_bite_audio.bus = &"Foley"
	_bite_audio.max_distance = 4.5
	_bite_audio.unit_size = 1.0
	_bite_audio.volume_db = -21.0
	add_child(_bite_audio)
	var animation_root := animation_player.get_node(animation_player.root_node)
	for cue: StringName in cue_frames:
		var clip := animation_player.get_animation(cue)
		var track := clip.add_track(Animation.TYPE_AUDIO)
		clip.track_set_path(track, animation_root.get_path_to(_bite_audio))
		clip.audio_track_set_use_blend(track, false)
		for frame: int in cue_frames[cue]:
			clip.audio_track_insert_key(track, frame * clip.step, stream)

func play_cue(cue: StringName) -> void:
	if animation_player != null and cue in CLIPS and animation_player.has_animation(cue):
		animation_player.play(cue, 0.12)

func _on_animation_finished(clip: StringName) -> void:
	if clip != &"idle_prop" and animation_player.has_animation(&"idle_prop"):
		animation_player.play(&"idle_prop", 0.18)

func get_dialogue_focus_point() -> Vector3:
	return to_global(focus_offset)

func set_look_target_override(point: Vector3) -> void:
	if _override == null and _bite_audio != null:
		_bite_audio.volume_db = -28.0
	_override = point

func clear_look_target_override() -> void:
	_override = null
	if _bite_audio != null:
		_bite_audio.volume_db = -21.0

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
		_glance_timer = randf_range(0.85, 1.60) if nervous_glances else randf_range(5.0, 8.5)
		if nervous_glances:
			_glance_direction *= -1.0
	var duration := 0.31 if nervous_glances else 0.65
	if _glance_elapsed < duration:
		_glance_elapsed = minf(duration, _glance_elapsed + delta)
		var amplitude := Vector2(23.0 * _glance_direction, -4.0) if nervous_glances else Vector2(-6.0, -9.0)
		_ambient_offset = amplitude * sin(PI * _glance_elapsed / duration)

func update_head_look(delta: float) -> void:
	if skeleton == null or _neck < 0 or _head < 0:
		return
	var desired := Vector2.ZERO
	var target: Variant = _override
	if target == null and is_instance_valid(player_camera):
		var eye := to_local(player_camera.global_position) - Vector3(0, eye_height, 0)
		if eye.length() <= look_reach and absf(rad_to_deg(atan2(eye.x, eye.z))) <= look_half_angle:
			target = player_camera.global_position
	if target != null:
		var direction := to_local(target as Vector3) - Vector3(0, eye_height, 0)
		desired.x = clampf(atan2(direction.x, direction.z), -deg_to_rad(42), deg_to_rad(42))
		desired.y = clampf(atan2(direction.y, Vector2(direction.x, direction.z).length()),
			-deg_to_rad(18), deg_to_rad(18))
	_angles = _angles.lerp(desired, 1.0 - exp(-7.0 * maxf(delta, 0.0)))
	var bite := _bite_nod()
	# Conjugate semantic NPC axes by global rest rather than assuming bone Euler axes.
	_apply_bone_look(_neck, 0.35, bite)
	_apply_bone_look(_head, 0.65, bite)

func _bite_nod() -> float:
	if _bite_frames.is_empty():
		return 0.0
	var cue := animation_player.current_animation
	if not _bite_frames.has(cue):
		return 0.0
	var frame_now := animation_player.current_animation_position / animation_player.get_animation(cue).step
	for contact: int in _bite_frames[cue]:
		var weight := 1.0 - smoothstep(0.0, 4.5, absf(frame_now - contact))
		if weight > 0.0:
			return weight
	return 0.0

func _apply_bone_look(index: int, share: float, bite: float) -> void:
	var npc_to_skeleton := skeleton.global_basis.inverse() * global_basis
	var global_rest := skeleton.get_bone_global_rest(index).basis.orthonormalized()
	var yaw_axis := (global_rest.inverse() * npc_to_skeleton * Vector3.UP).normalized()
	var pitch_axis := (global_rest.inverse() * npc_to_skeleton * Vector3.RIGHT).normalized()
	var beat := _beat_angles * sin(PI * _beat_left / _beat_duration)
	var motion := _ambient_offset if is_processing() and _override == null else Vector2.ZERO
	var yaw := clampf((_angles.x + deg_to_rad(beat.x + motion.x)) * (1.0 - 0.86 * bite),
		-deg_to_rad(42), deg_to_rad(42))
	var pitch := clampf(lerpf(_angles.y + deg_to_rad(beat.y + motion.y), -deg_to_rad(19.0), bite),
		-deg_to_rad(19), deg_to_rad(18))
	var extra := Quaternion(yaw_axis, yaw * share) * Quaternion(pitch_axis, -pitch * share)
	skeleton.set_bone_pose_rotation(index, (_rest_rotations[index] as Quaternion) * extra)

func refresh_locale() -> void:
	if interactable != null:
		interactable.prompt_text = GameLocale.pick(prompt_ru, prompt_en)
