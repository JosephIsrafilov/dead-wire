extends SceneTree
## Invoked by convert_mixamo_pack.py in an isolated Godot import project.

const MIXAMO_BONE_MAP := preload("res://data/npc/mixamo_bone_map.tres")
const UAL_BONE_MAP := preload("res://data/npc/ual_rigify_bone_map.tres")
const FPS := 30.0
const TRANSFORM_TRACKS := [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D]
const ANIM_EXTS := ["fbx", "glb", "gltf"]
const ACCURIG_BONES := {
	&"Hips": "Hip", &"Spine": "Spine01", &"Chest": "Spine02", &"UpperChest": "Spine03",
	&"Neck": "NeckTwist01", &"Head": "Head", &"UpperLeg": "Thigh", &"LowerLeg": "Calf",
	&"Shoulder": "Clavicle", &"UpperArm": "Upperarm", &"LowerArm": "Forearm", &"Hand": "Hand",
	&"Foot": "Foot", &"Toes": "ToeBase", &"Eye": "Eye",
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] not in ["prepare", "build"]:
		printerr("Expected prepare|build and the destination resource path.")
		quit(2)
		return
	var library := AnimationLibrary.new()
	for file in DirAccess.get_files_at("res://clips"):
		if file.get_extension().to_lower() not in ANIM_EXTS:
			continue
		var path := "res://clips/" + file
		var error := _prepare_import(path) if args[0] == "prepare" else _add_clips(path, library)
		if error != OK:
			printerr("%s: %s" % [file, error_string(error)])
			quit(1)
			return
	if args[0] == "build":
		if library.get_animation_list().is_empty() or ResourceSaver.save(library, args[1]) != OK:
			printerr("Failed to save a non-empty animation library.")
			quit(1)
			return
		print("Saved %d clips at %.0f fps INTERPOLATION_LINEAR: %s" % [library.get_animation_list().size(), FPS, args[1]])
	quit()


func _load_source_scene(path: String) -> Node:
	var ext := path.get_extension().to_lower()
	if ext == "fbx":
		var fbx := FBXDocument.new()
		var state := FBXState.new()
		if fbx.append_from_file(path, state) != OK:
			return null
		return fbx.generate_scene(state)
	var gltf := GLTFDocument.new()
	var gstate := GLTFState.new()
	if gltf.append_from_file(path, gstate) != OK:
		return null
	return gltf.generate_scene(gstate)


func _prepare_import(path: String) -> Error:
	var scene := _load_source_scene(path)
	if scene == null:
		return ERR_INVALID_DATA
	var bones: Array[Node] = scene.find_children("*", "Skeleton3D", true, false)
	if bones.size() != 1:
		scene.free()
		return ERR_INVALID_DATA
	var skeleton := bones[0] as Skeleton3D
	var bone_map := _map_for_skeleton(skeleton)
	var node_key := "PATH:" + str(scene.get_path_to(skeleton))
	scene.free()
	if bone_map.get_skeleton_bone_name(&"Hips").is_empty():
		printerr("The source skeleton has no mapped Hips bone: " + path)
		return ERR_INVALID_DATA
	var map_path := path.get_basename() + "_bone_map.tres"
	var error := ResourceSaver.save(bone_map, map_path)
	if error != OK:
		return error

	var config := ConfigFile.new()
	var target := "res://.godot/imported/%s-%s.scn" % [path.get_file(), path.md5_text()]
	config.set_value("remap", "importer", "scene")
	config.set_value("remap", "type", "PackedScene")
	config.set_value("remap", "path", target)
	config.set_value("deps", "source_file", path)
	config.set_value("deps", "dest_files", [target])
	if path.get_extension().to_lower() == "fbx":
		config.set_value("params", "fbx/importer", 0)
	config.set_value("params", "animation/import", true)
	# Import at the source rate first. Resample the retargeted poses when building the library.
	config.set_value("params", "animation/fps", 30)
	config.set_value("params", "animation/trimming", false)
	config.set_value("params", "_subresources", {"nodes": {node_key: {
		"retarget/bone_map": load(map_path),
		"retarget/bone_renamer/rename_bones": true,
		"retarget/bone_renamer/unique_node/make_unique": false,
		"retarget/rest_fixer/retarget_method": 1,
		"retarget/rest_fixer/normalize_position_tracks": true,
	}}})
	return config.save(path + ".import")


func _map_for_skeleton(skeleton: Skeleton3D) -> BoneMap:
	var result := BoneMap.new()
	result.profile = MIXAMO_BONE_MAP.profile
	for index in result.profile.bone_size:
		var canonical := result.profile.get_bone_name(index)
		var mixamo := str(MIXAMO_BONE_MAP.get_skeleton_bone_name(canonical))
		var ual := str(UAL_BONE_MAP.get_skeleton_bone_name(canonical))
		var alternatives := [str(canonical)]
		if not ual.is_empty():
			alternatives.append(ual)
		if not mixamo.is_empty():
			alternatives.append_array([mixamo, mixamo.replace(":", "_"), mixamo.get_slice(":", 1)])
		var side := "L_" if str(canonical).begins_with("Left") else "R_"
		var stem := str(canonical).trim_prefix("Left").trim_prefix("Right")
		var accu_name: String = ACCURIG_BONES.get(StringName(stem), "")
		if not accu_name.is_empty():
			alternatives.append("CC_Base_" + (side if stem != str(canonical) else "") + accu_name)
		for i in skeleton.get_bone_count():
			var actual := skeleton.get_bone_name(i)
			if str(actual) in alternatives:
				result.set_skeleton_bone_name(canonical, actual)
				break
	return result


func _add_clips(path: String, library: AnimationLibrary) -> Error:
	var packed := load(path) as PackedScene
	if packed == null:
		return ERR_CANT_OPEN
	var scene := packed.instantiate()
	var players := scene.find_children("*", "AnimationPlayer", true, false)
	var count := 0
	for player: AnimationPlayer in players:
		var anim_list := player.get_animation_list()
		var non_reset := 0
		for n in anim_list:
			if n != &"RESET":
				non_reset += 1
		for source_name in anim_list:
			if source_name == &"RESET":
				continue
			var clip_name := path.get_file().get_basename().to_snake_case().replace(" ", "_").validate_filename()
			if non_reset > 1:
				clip_name = str(source_name).get_file().to_snake_case().replace(" ", "_").validate_filename()
			# Standing UAL poses are baked at zero root and hip offsets on the target model.
			var use_rest_positions := path.get_file() in ["ual_curated.glb", "ual_foundation.glb"] \
				and not clip_name.begins_with("walk") and not clip_name.begins_with("sitting")
			var looping := clip_name == "idle" or clip_name.ends_with("_loop") or clip_name.ends_with("_idle")
			var clip := _resample(player.get_animation(source_name), use_rest_positions, looping)
			if clip.get_track_count() == 0 or library.add_animation(StringName(clip_name), clip) != OK:
				scene.free()
				return ERR_INVALID_DATA
			count += 1
	scene.free()
	return OK if count > 0 else ERR_INVALID_DATA


func _resample(source: Animation, use_rest_positions: bool, looping: bool) -> Animation:
	var clip := Animation.new()
	clip.length = source.length
	clip.step = 1.0 / FPS
	clip.loop_mode = Animation.LOOP_LINEAR if looping else Animation.LOOP_NONE
	for track in source.get_track_count():
		var path := source.track_get_path(track)
		var type := source.track_get_type(track)
		if type not in TRANSFORM_TRACKS or path.get_subname_count() != 1:
			continue
		var bone := path.get_subname(0)
		if bone in [&"Neck", &"Head"] or MIXAMO_BONE_MAP.profile.find_bone(bone) < 0:
			continue
		if type == Animation.TYPE_POSITION_3D and (use_rest_positions or bone not in [&"Root", &"Hips"]):
			continue
		if source.track_get_key_count(track) == 0:
			continue
		var target := clip.add_track(type)
		clip.track_set_path(target, NodePath("Skeleton3D:" + str(bone)))
		clip.track_set_interpolation_type(target, Animation.INTERPOLATION_LINEAR)
		clip.track_set_interpolation_loop_wrap(target, looping)
		for frame in ceili(source.length * FPS - 0.0001):
			_sample_key(source, track, clip, target, type, frame / FPS, frame / FPS)
		_sample_key(source, track, clip, target, type, source.length, 0.0 if looping else source.length)
	return clip


func _sample_key(source: Animation, track: int, clip: Animation, target: int, type: int,
		time: float, source_time: float) -> void:
	if type == Animation.TYPE_ROTATION_3D:
		clip.rotation_track_insert_key(target, time, source.rotation_track_interpolate(track, source_time))
	else:
		clip.position_track_insert_key(target, time, source.position_track_interpolate(track, source_time))
