extends SceneTree
## Block 4.5 verification: 10-NPC PSX pipeline, props, porch rocker, seated Clara.

const EXTERIOR := preload("res://scenes/town/black_creek_exterior.tscn")
const NPC_ANIM_LIBRARY := preload("res://assets/animations/town_npc_library.res")
const PROP_FLINT_TONIC := preload("res://assets/models/props/npc/prop_flint_tonic.glb")
const PROP_BOONE_REVOLVER := preload("res://assets/models/props/npc/prop_boone_revolver.glb")
const HUMANOID_CLIPS := {
	"father_matteo": {&"idle_prop": &"matteo_idle", &"talk_nod": &"matteo_talk", &"react_tell": &"matteo_prime_count"},
	"jed_mercer": {&"idle_prop": &"jed_idle", &"talk_nod": &"jed_talk", &"react_tell": &"jed_nervous_glance"},
	"hank_miller": {&"idle_prop": &"hank_idle", &"talk_nod": &"hank_talk", &"react_tell": &"hank_lantern_check"},
	"arthur_sterling": {&"idle_prop": &"sterling_idle", &"talk_nod": &"sterling_talk", &"react_tell": &"sterling_austere_tilt"},
	"old_amos": {&"idle_prop": &"amos_idle", &"talk_nod": &"amos_talking", &"react_tell": &"amos_onion_bite"},
	"barnaby_flint": {&"idle_prop": &"flint_tonic_idle", &"talk_nod": &"flint_tonic_talk", &"react_tell": &"flint_tonic_react"},
	"sheriff_boone": {&"idle_prop": &"boone_idle", &"talk_nod": &"boone_talking", &"react_tell": &"boone_holster_warn"},
	"ruby_delacroix": {&"idle_prop": &"ruby_card_idle", &"talk_nod": &"ruby_card_talk", &"react_tell": &"ruby_card_react"},
}
const NPC_STEMS := [
	"silas_vance",
	"old_amos",
	"barnaby_flint",
	"sheriff_boone",
	"ruby_delacroix",
	"clara_hargrove",
	"jed_mercer",
	"hank_miller",
	"father_matteo",
	"arthur_sterling",
]

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("  PASS: " + label)
	else:
		_failed += 1
		printerr("  FAIL: " + label)


func _run() -> void:
	_audit_shared_playback()
	await _audit_all_npcs()
	await _audit_porch_rocker_and_clara()
	print("Block 4.5 living cast tests: %d PASS, %d FAIL" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _audit_shared_playback() -> void:
	var linear := true
	var closed := true
	for name in NPC_ANIM_LIBRARY.get_animation_list():
		var clip := NPC_ANIM_LIBRARY.get_animation(name)
		linear = linear and is_equal_approx(clip.step, 1.0 / 30.0)
		for track in clip.get_track_count():
			linear = linear and clip.track_get_interpolation_type(track) == Animation.INTERPOLATION_LINEAR
			var count := clip.track_get_key_count(track)
			for key in range(1, count):
				var spacing := clip.track_get_key_time(track, key) - clip.track_get_key_time(track, key - 1)
				linear = linear and spacing <= 1.0 / 30.0 + 0.00001
			if clip.loop_mode == Animation.LOOP_LINEAR:
				var first: Variant = clip.track_get_key_value(track, 0)
				var last: Variant = clip.track_get_key_value(track, count - 1)
				var matches: bool = absf(first.dot(last)) > 0.99999 if first is Quaternion \
					else first.is_equal_approx(last)
				closed = closed and matches and clip.track_get_interpolation_loop_wrap(track)
	_check(linear, "shared town library has dense 30 fps linear transform tracks")
	var boone := NPC_ANIM_LIBRARY.get_animation(&"boone_idle") if NPC_ANIM_LIBRARY.has_animation(&"boone_idle") else null
	_check(boone != null and boone.loop_mode == Animation.LOOP_LINEAR and closed,
		"Boone has a signature idle and the shared loops have identical endpoints and wrap")


func _audit_all_npcs() -> void:
	for stem in NPC_STEMS:
		var packed := load("res://assets/models/npc/%s.glb" % stem) as PackedScene
		_check(packed != null, stem + " GLB loads")
		var raw_manifest := FileAccess.get_file_as_string("res://assets/models/npc/%s_manifest.json" % stem)
		var parsed: Variant = JSON.parse_string(raw_manifest)
		_check(parsed is Dictionary, stem + " manifest parses")
		if packed == null or not (parsed is Dictionary):
			continue
		var manifest: Dictionary = parsed
		var is_humanoid := HUMANOID_CLIPS.has(stem)
		var actor := PSXNpcActor.new()
		actor.model_scene = packed
		if is_humanoid:
			actor.shared_animation_library = NPC_ANIM_LIBRARY
			actor.clip_map = HUMANOID_CLIPS[stem]
		root.add_child(actor)
		await process_frame

		var expected_bones := 23 if is_humanoid else 22
		_check(actor.skeleton != null and actor.skeleton.get_bone_count() == expected_bones,
			stem + " has %d bones" % expected_bones)
		if is_humanoid:
			_check(actor.skeleton.find_bone("Hips") >= 0 and actor.skeleton.find_bone("Neck") >= 0
				and actor.skeleton.find_bone("Head") >= 0 and actor.skeleton.find_bone("LeftHand") >= 0,
				stem + " uses SkeletonProfileHumanoid bone names")
			_check(_shoulders_stay_at_rest(actor), stem + " standing clips leave both clavicles at rest")
			_check(_has_planted_standing_clips(actor), stem + " standing clips preserve root, hips and planted legs")
		var roll_dict: Dictionary = manifest.get("bone_roll", {})
		_check(is_zero_approx(float(roll_dict.get("neck", 1.0))) and is_zero_approx(float(roll_dict.get("head", 1.0))),
			stem + " has zero neck/head bone_roll")

		if actor.animation_player != null:
			for clip in [&"idle_prop", &"talk_nod", &"react_tell"]:
				var has_clip := actor.animation_player.has_animation(clip)
				_check(has_clip, stem + " has clip " + str(clip))
				if not has_clip:
					continue
				var anim := actor.animation_player.get_animation(clip)
				if clip == &"idle_prop":
					_check(anim.loop_mode == Animation.LOOP_LINEAR, stem + " idle_prop loops linear")
				var clean_head := true
				for t in anim.get_track_count():
					var ttype := anim.track_get_type(t)
					var sub := anim.track_get_path(t).get_concatenated_subnames().to_lower()
					if (sub == "neck" or sub == "head") and (
						ttype == Animation.TYPE_ROTATION_3D or ttype == Animation.TYPE_VALUE
					):
						clean_head = false
						break
				_check(clean_head, stem + " " + str(clip) + " leaves neck/head unkeyed")

		var triangles := 0
		var surface_ok := true
		var materials_by_name: Dictionary = {}
		var shared_seam_weights := true
		var meshes := actor.find_children("*", "MeshInstance3D", true, false)
		_check(not meshes.is_empty(), stem + " has MeshInstance3D")
		for mesh: MeshInstance3D in meshes:
			for surface in mesh.mesh.get_surface_count():
				var arrays := mesh.mesh.surface_get_arrays(surface)
				if is_humanoid:
					shared_seam_weights = shared_seam_weights and _seams_share_skin_weights(arrays)
				var colors: Variant = arrays[Mesh.ARRAY_COLOR]
				if not (colors is PackedColorArray) or (colors as PackedColorArray).is_empty():
					surface_ok = false
				var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				triangles += indices.size() / 3 if not indices.is_empty() else arrays[Mesh.ARRAY_VERTEX].size() / 3
				var mat := mesh.get_active_material(surface) as StandardMaterial3D
				if mat == null or mat.albedo_texture == null or mat.albedo_texture.get_size() != Vector2(256, 256):
					surface_ok = false
				elif mat.texture_filter != BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS \
						or not mat.vertex_color_use_as_albedo or not mat.vertex_color_is_srgb \
						or mat.emission_enabled:
					surface_ok = false
				if mat != null:
					materials_by_name[mat.resource_name] = mat

		_check(surface_ok, stem + " surfaces have AO, 256x256 nearest atlas, and no emission")
		if is_humanoid:
			_check(shared_seam_weights, stem + " coincident render vertices have identical skin weights")
		_check(triangles == int(manifest.get("triangles", -1)), stem + " triangle count matches manifest (%d)" % triangles)
		_check(triangles >= 1200 and triangles <= 2250, stem + " triangle budget 1200..2250 (got %d)" % triangles)
		var aabb_arr: Array = manifest.get("aabb_godot", [])
		_check(aabb_arr.size() >= 6 and float(aabb_arr[1]) >= -0.01 and float(aabb_arr[1]) <= 0.01,
			stem + " grounded y_min")

		if stem == "barnaby_flint":
			var bottle_att := actor.attach_prop(&"LeftHand", PROP_FLINT_TONIC)
			_check(bottle_att != null, "Flint bottle attaches via BoneAttachment3D")
			var prop_mats := _collect_materials(bottle_att)
			var glass := prop_mats.get("PSX prop glass") as StandardMaterial3D
			_check(glass != null and is_equal_approx(glass.roughness, 0.20)
				and is_equal_approx(glass.metallic, 0.06)
				and glass.specular_mode == BaseMaterial3D.SPECULAR_SCHLICK_GGX
				and glass.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED,
				"Flint bottle uses opaque specular PSX prop glass")
		elif stem == "sheriff_boone":
			var gun_att := actor.attach_prop(&"Hips", PROP_BOONE_REVOLVER)
			_check(gun_att != null, "Boone revolver attaches via BoneAttachment3D")
			var prop_mats := _collect_materials(gun_att)
			var metal := prop_mats.get("PSX prop metal") as StandardMaterial3D
			_check(metal != null and is_equal_approx(metal.roughness, 0.36)
				and is_equal_approx(metal.metallic, 0.72)
				and metal.specular_mode == BaseMaterial3D.SPECULAR_SCHLICK_GGX,
				"Boone revolver uses metallic PSX prop metal")
		elif stem == "silas_vance":
			_check(materials_by_name.has("Silas antique brass") and materials_by_name.has("Silas bar glass"),
				"Silas brass and bar glass remain intact")

		actor.queue_free()
		await process_frame


func _shoulders_stay_at_rest(actor: PSXNpcActor) -> bool:
	for slot in [&"idle_prop", &"talk_nod", &"react_tell"]:
		if not actor.animation_player.has_animation(slot):
			return false
		var clip := actor.animation_player.get_animation(slot)
		for track in clip.get_track_count():
			var bone := clip.track_get_path(track).get_subname(0)
			if bone not in [&"LeftShoulder", &"RightShoulder"] \
					or clip.track_get_type(track) != Animation.TYPE_ROTATION_3D:
				continue
			var rest := actor.skeleton.get_bone_rest(actor.skeleton.find_bone(bone)).basis.get_rotation_quaternion()
			for key in clip.track_get_key_count(track):
				var rotation: Quaternion = clip.track_get_key_value(track, key)
				if absf(rest.dot(rotation)) < 0.99999:
					return false
	return true


func _has_planted_standing_clips(actor: PSXNpcActor) -> bool:
	var planted := [&"Root", &"Hips", &"LeftUpperLeg", &"LeftLowerLeg", &"LeftFoot", &"LeftToes",
		&"RightUpperLeg", &"RightLowerLeg", &"RightFoot", &"RightToes"]
	for slot in [&"idle_prop", &"talk_nod", &"react_tell"]:
		if not actor.animation_player.has_animation(slot):
			return false
		var clip := actor.animation_player.get_animation(slot)
		for track in clip.get_track_count():
			var bone := clip.track_get_path(track).get_subname(0)
			if bone not in planted:
				continue
			if clip.track_get_type(track) == Animation.TYPE_POSITION_3D:
				return false
			if clip.track_get_type(track) == Animation.TYPE_ROTATION_3D:
				var rest := actor.skeleton.get_bone_rest(actor.skeleton.find_bone(bone)).basis
				for key in clip.track_get_key_count(track):
					var rotation: Quaternion = clip.track_get_key_value(track, key)
					if absf(rest.get_rotation_quaternion().dot(rotation)) < 0.99999:
						return false
	return true


func _seams_share_skin_weights(arrays: Array) -> bool:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var stride := int(float(weights.size()) / vertices.size())
	var by_position: Dictionary = {}
	var seam_count := 0
	for index in vertices.size():
		var by_bone: Dictionary = {}
		for influence in range(index * stride, (index + 1) * stride):
			if weights[influence] > 0.0001:
				by_bone[indices[influence]] = weights[influence]
		var position := vertices[index].snapped(Vector3.ONE * 0.00001)
		if by_position.has(position):
			seam_count += 1
			if by_position[position] != by_bone:
				return false
		by_position[position] = by_bone
	return seam_count > 0


func _collect_materials(node: Node) -> Dictionary:
	var result: Dictionary = {}
	if node == null:
		return result
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var mat := mesh.get_active_material(surface) as StandardMaterial3D
			if mat != null:
				result[mat.resource_name] = mat
	return result


func _audit_porch_rocker_and_clara() -> void:
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	var knowledge := root.get_node("KnowledgeState") as KnowledgeStateStore
	var world := root.get_node("WorldState") as WorldStateStore
	var phases := [
		CampaignStateStore.PHASE_NIGHT_APPROACH,
		CampaignStateStore.PHASE_DAWN_WALK,
		CampaignStateStore.PHASE_DUSK,
		CampaignStateStore.PHASE_DAY_TOWN,
	]
	for phase in phases:
		campaign.reset_for_new_game()
		knowledge.reset_for_new_game()
		world.reset_for_new_game()
		campaign.phase = phase
		var scene := EXTERIOR.instantiate()
		root.add_child(scene)
		await process_frame

		var bh := scene.find_child("HargroveBoardingHouse", true, false) as Node3D
		var chair := bh.get_node_or_null("PorchRockingChair") as Node3D if bh != null else null
		var chair_pivot := chair.get_node_or_null("RockPivot") as Node3D if chair != null else null
		var chair_model := chair_pivot.get_node_or_null("ChairModel") as Node3D if chair_pivot != null else null
		var chair_body := chair.get_node_or_null("ChairBodyCollision") as StaticBody3D if chair != null else null
		_check(chair != null and chair_pivot != null and chair_model != null,
			"PorchRockingChair mounted in " + str(phase))
		_check(chair_body != null and chair_body.collision_layer == 4 and chair_body.collision_mask == 0,
			"PorchRockingChair uses layer-4 collider in " + str(phase))
		if chair_model != null:
			var chair_meshes := chair_model.find_children("*", "MeshInstance3D", true, false)
			var chair_mat_ok := not chair_meshes.is_empty()
			for mesh: MeshInstance3D in chair_meshes:
				for surface in mesh.mesh.get_surface_count():
					var mat := mesh.get_active_material(surface) as StandardMaterial3D
					if mat == null or mat.texture_filter != BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS \
							or not mat.vertex_color_use_as_albedo or not mat.vertex_color_is_srgb:
						chair_mat_ok = false
			_check(chair_mat_ok, "ChairModel uses nearest filter and sRGB vertex AO in " + str(phase))

		if phase == CampaignStateStore.PHASE_DAY_TOWN:
			var cast := scene.get_node("BlackCreekTownCast") as BlackCreekTownCast
			_check(cast.get_child_count() == 4, "Day town cast keeps exact count 4")
			var clara := cast.get_actor(&"clara_hargrove")
			_check(clara != null and clara.position.is_equal_approx(BlackCreekLayout.BOARDING + Vector3(2.55, 0.53, -4.65))
				and is_equal_approx(clara.rotation.y, -2.65) and is_equal_approx(clara.eye_height, 1.18),
				"Clara spawns seated in Bay 1 porch rocker")
			var clara_pivot := clara.get_rock_pivot()
			_check(clara.rocking_enabled and clara_pivot != null and clara.external_rock_pivot == chair_pivot,
				"Clara rock pivot links to chair RockPivot")
			_check(clara.animation_player != null and clara.animation_player.is_playing(),
				"Clara idle animation stays active after pivot reparenting")

			clara._process(1.1)
			_check(absf(clara_pivot.rotation.x) > 0.02, "Clara rocks measurably after quarter period")
			_check(is_equal_approx(clara_pivot.rotation.x, chair_pivot.rotation.x),
				"Clara and chair pivots share exact rock angle")
			_check(is_equal_approx(clara_pivot.position.z, 0.85 * clara_pivot.rotation.x)
				and is_equal_approx(chair_pivot.position.z, 0.85 * chair_pivot.rotation.x),
				"Clara and chair obey tangent-roll position.z == 0.85 * rotation.x")

			var director := scene.get_node("LivingCinemaDirector") as LivingCinemaDirector
			_check(director.start_dialogue(clara, clara.dialogue_graph, true), "Start Clara dialogue for damping")
			for _i in 15:
				clara._process(0.1)
			var damped_peak := 0.0
			for _i in 44:
				clara._process(0.1)
				damped_peak = maxf(damped_peak, absf(clara_pivot.rotation.x))
			_check(damped_peak <= deg_to_rad(1.4) and damped_peak >= deg_to_rad(0.6),
				"Dialogue damps rocking toward 1.0 deg (peak=%.2f deg)" % rad_to_deg(damped_peak))
			director.end_dialogue(true)
			for _i in 15:
				clara._process(0.1)
			var full_peak := 0.0
			for _i in 44:
				clara._process(0.1)
				full_peak = maxf(full_peak, absf(clara_pivot.rotation.x))
			_check(full_peak >= deg_to_rad(2.2),
				"Ending dialogue restores rocking amplitude (peak=%.2f deg)" % rad_to_deg(full_peak))

			await physics_frame
			await physics_frame
			await process_frame
			var rays := {
				"porch_entry": BlackCreekLayout.BOARDING + Vector3(-1.30, 1.66, -5.25),
				"boardwalk": BlackCreekLayout.BOARDING + Vector3(0.35, 1.86, -7.95),
			}
			for ray_name in rays:
				var query := PhysicsRayQueryParameters3D.create(
					rays[ray_name], clara.global_position + Vector3(0.0, 0.86, 0.0), 3
				)
				query.collide_with_areas = true
				var hit := clara.get_world_3d().direct_space_state.intersect_ray(query)
				_check(hit.get("collider") == clara.interactable,
					"Clara interactable reachable from " + ray_name)

		scene.queue_free()
		await process_frame

	campaign.reset_for_new_game()
	knowledge.reset_for_new_game()
	world.reset_for_new_game()
