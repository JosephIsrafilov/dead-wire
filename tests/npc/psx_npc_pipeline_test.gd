extends SceneTree
## Imported NPC rig, local head-look axes and saloon placement contract.

var _passed := 0

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> bool:
	print(("  PASS: " if ok else "  FAIL: ") + message)
	if not ok:
		quit(1)
		return false
	_passed += 1
	return true

func _run() -> void:
	if not _check(FileAccess.file_exists("res://assets/models/npc/silas_vance.glb"), "Authored Silas GLB exists"):
		return
	var scene := load("res://scenes/town/interiors/copper_mule_saloon.tscn") as PackedScene
	var saloon := scene.instantiate()
	root.add_child(saloon)
	await process_frame
	await physics_frame
	var actor := saloon.get_node_or_null("SilasVance") as Node3D
	if not _check(saloon.get_node_or_null("SilasCaptureCameras") == null,
		"Production saloon contains no evidence cameras"): return
	if not _check(actor != null, "Saloon mounts Silas actor behind the bar"): return
	var skeleton: Skeleton3D = actor.get("skeleton")
	var animation: AnimationPlayer = actor.get("animation_player")
	if not _check(skeleton != null and animation != null, "Actor resolves imported skeleton and animation player"): return
	for bone in ["root", "hips", "spine", "chest", "neck", "head"]:
		if not _check(skeleton.find_bone(bone) >= 0, "Rig contains " + bone): return
	for side in ["L", "R"]:
		for bone in ["shoulder", "upper_arm", "forearm", "hand", "prop", "thigh", "shin", "foot"]:
			if not _check(skeleton.find_bone(bone + "_" + side) >= 0, "Rig contains " + bone + "_" + side): return
	if not _check(skeleton.get_bone_count() == 22, "Imported standard rig has exactly 22 bones"): return
	var parents := {"hips": "root", "spine": "hips", "chest": "spine", "neck": "chest", "head": "neck"}
	for side in ["L", "R"]:
		parents["shoulder_" + side] = "chest"
		parents["upper_arm_" + side] = "shoulder_" + side
		parents["forearm_" + side] = "upper_arm_" + side
		parents["hand_" + side] = "forearm_" + side
		parents["prop_" + side] = "hand_" + side
		parents["thigh_" + side] = "hips"
		parents["shin_" + side] = "thigh_" + side
		parents["foot_" + side] = "shin_" + side
	for bone_name in parents:
		if not _check(skeleton.get_bone_parent(skeleton.find_bone(bone_name)) == skeleton.find_bone(parents[bone_name]),
			"Imported hierarchy: " + bone_name + " -> " + parents[bone_name]): return
	if not _check((actor.global_basis * Vector3.BACK).dot(Vector3.FORWARD) > 0.999,
		"Model +Z faces the hall -Z after actor rotation"): return
	for clip in [&"idle_prop", &"talk_nod", &"react_tell", &"pour_serve"]:
		if not _check(animation.has_animation(clip), "Imported clip: " + str(clip)): return
	if not _check(animation.get_animation(&"idle_prop").loop_mode == Animation.LOOP_LINEAR,
		"Idle clip loops"): return
	var triangles := 0
	var bounds := AABB()
	var first := true
	var material_names: Array[String] = []
	for mesh: MeshInstance3D in actor.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var arrays := mesh.mesh.surface_get_arrays(surface)
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			triangles += indices.size() / 3 if not indices.is_empty() else arrays[Mesh.ARRAY_VERTEX].size() / 3
			var material := mesh.get_active_material(surface) as StandardMaterial3D
			if not _check(material != null and material.albedo_texture != null,
				"NPC surface has atlas material"): return
			if not _check(material.albedo_texture.get_size() == Vector2(256, 256)
				and material.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS,
				"Graphic PSX surface uses the 256px nearest-filtered atlas"): return
			material_names.append(material.resource_name)
			if not _check(material.vertex_color_use_as_albedo and material.vertex_color_is_srgb,
				"Imported vertex AO uses sRGB albedo multiplication"): return
			if not _check(not material.emission_enabled, "NPC materials never emit light"): return
			if material.resource_name == "Silas bar glass":
				if not _check(is_equal_approx(material.roughness, 0.16) and is_equal_approx(material.metallic, 0.05),
					"Bar glass retains a restrained glass specular finish"): return
			elif material.resource_name == "Silas antique brass":
				if not _check(is_equal_approx(material.roughness, 0.36) and is_equal_approx(material.metallic, 0.78),
					"Antique brass retains warm metallic highlights"): return
			else:
				if not _check(material.roughness >= 0.85 and material.roughness <= 0.94
					and material.specular_mode == BaseMaterial3D.SPECULAR_DISABLED,
					"Skin hair and fabrics remain strictly matte"): return
		var local_bounds: AABB = (actor.global_transform.affine_inverse() * mesh.global_transform) * mesh.get_aabb()
		bounds = local_bounds if first else bounds.merge(local_bounds)
		first = false
	if not _check("Silas bar glass" in material_names and "Silas antique brass" in material_names,
		"Glass and brass exist as separate mandatory surfaces"): return
	if not _check(triangles >= 850 and triangles <= 2200, "Mouthwashing PSX triangle budget 850..2200 (got %d)" % triangles): return
	if not _check(bounds.size.y >= 1.79 and bounds.size.y <= 1.85, "Authored height is approximately 1.82 m"): return
	if not _check(actor.position.is_equal_approx(Vector3(1.90, 0.0, 4.58)), "Silas uses canonical bar placement"): return
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(
		"res://assets/models/npc/silas_vance_manifest.json"))
	if not _check(manifest["triangles"] == triangles, "Manifest matches actual imported triangle count"): return
	if not _check(manifest["bone_roll"]["neck"] == 0.0 and manifest["bone_roll"]["head"] == 0.0,
		"Neck and head have zero authored roll"): return
	var focus: Vector3 = actor.call("get_dialogue_focus_point")
	if not _check(focus.y >= 1.30 and focus.y <= 1.50, "Dialogue focus is chest/hands, not forehead"): return
	animation.stop()
	actor.set_process(false)
	var rest_head := skeleton.get_bone_global_rest(skeleton.find_bone("head")).basis
	for direction in [Vector3(-1.4, 0.0, 2.0), Vector3(1.4, 0.0, 2.0), Vector3(0, 0, 2.0)]:
		var target: Vector3 = actor.to_global(Vector3(0, 1.72, 0) + direction)
		actor.call("set_look_target_override", target)
		for _i in 90: actor.call("update_head_look", 1.0 / 60.0)
		var angles: Vector2 = actor.call("get_head_look_angles")
		var bone_basis := skeleton.get_bone_global_pose(skeleton.find_bone("head")).basis
		var actual := (bone_basis * rest_head.inverse() * Vector3.BACK).normalized()
		if not _check(absf(angles.x) <= deg_to_rad(42.01) and absf(angles.y) <= deg_to_rad(18.01),
			"Head yaw/pitch remain limited"): return
		if not _check(signf(actual.x) == signf(direction.x) or absf(direction.x) < 0.01,
			"Actual imported head turns toward lateral target, not away"): return
		if not _check(actual.z > 0.7 and absf(actual.y) < 0.05, "Head remains upright on horizontal targets"): return
	for height in [-3.0, 3.0]:
		actor.call("set_look_target_override", actor.to_global(Vector3(0, 1.72 + height, 2)))
		for _i in 90: actor.call("update_head_look", 1.0 / 60.0)
		var pitched := skeleton.get_bone_global_pose(skeleton.find_bone("head")).basis
		var facing := (pitched * rest_head.inverse() * Vector3.BACK).normalized()
		if not _check(signf(facing.y) == signf(height) and facing.z > 0.8,
			"Actual imported head pitches toward target without flipping"): return
		var up := (pitched * rest_head.inverse() * Vector3.UP).normalized()
		if not _check(up.y > 0.9 and absf(up.x) < 0.02, "Vertical gaze has no ear-to-shoulder roll"): return
	actor.call("set_look_target_override", actor.to_global(Vector3(5, 5, 0.1)))
	for _i in 90: actor.call("update_head_look", 1.0 / 60.0)
	var limited: Vector2 = actor.call("get_head_look_angles")
	if not _check(absf(limited.x) <= deg_to_rad(42.01) and absf(limited.y) <= deg_to_rad(18.01),
		"Extreme override obeys hard head limits"): return
	actor.call("clear_look_target_override")
	var gaze_camera := Camera3D.new()
	actor.add_child(gaze_camera)
	actor.set("player_camera", gaze_camera)
	for scenario in [[74.0, 2.0, true], [76.0, 2.0, false], [30.0, 6.3, true], [30.0, 6.7, false]]:
		var angle := deg_to_rad(float(scenario[0]))
		var reach := float(scenario[1])
		gaze_camera.position = Vector3(sin(angle) * reach, 1.72, cos(angle) * reach)
		for _i in 120: actor.call("update_head_look", 1.0 / 60.0)
		var actual_angles: Vector2 = actor.call("get_head_look_angles")
		if not _check((actual_angles.x > 0.1) == bool(scenario[2]),
			"Production camera gaze gate angle=%s reach=%s" % [scenario[0], scenario[1]]): return
	gaze_camera.position = Vector3(1.3, 1.72, 2)
	for _i in 120: actor.call("update_head_look", 1.0 / 60.0)
	var neck_basis := skeleton.get_bone_global_pose(skeleton.find_bone("neck")).basis
	var neck_rest := skeleton.get_bone_global_rest(skeleton.find_bone("neck")).basis
	var neck_forward := (neck_basis * neck_rest.inverse() * Vector3.BACK).normalized()
	var head_basis := skeleton.get_bone_global_pose(skeleton.find_bone("head")).basis
	var head_forward := (head_basis * rest_head.inverse() * Vector3.BACK).normalized()
	var yaw := atan2(1.3, 2.0)
	if not _check(absf(atan2(neck_forward.x, neck_forward.z) - yaw * 0.35) < 0.02,
		"Actual neck carries 35 percent yaw"): return
	if not _check(absf(atan2(head_forward.x, head_forward.z) - yaw) < 0.02,
		"Actual head adds remaining 65 percent yaw"): return
	gaze_camera.position = Vector3(0, 1.72, -2)
	for _i in 120: actor.call("update_head_look", 1.0 / 60.0)
	var neutral := skeleton.get_bone_global_pose(skeleton.find_bone("head")).basis * rest_head.inverse()
	if not _check((neutral * Vector3.BACK).distance_to(Vector3.BACK) < 0.01,
		"Gaze behind actor returns actual head to neutral without accumulation"): return
	gaze_camera.queue_free()
	actor.set("player_camera", null)
	var player: PlayerController = saloon.get_node("Player")
	player.position = Vector3(1.9, 0, 2.65)
	player.aim_at(Vector3(1.9, 1.4, 3.4))
	player.reset_physics_interpolation()
	await physics_frame
	await physics_frame
	await process_frame
	var interaction: InteractionController = player.get_node("InteractionController")
	interaction.call("_update_target", true)
	if not _check(interaction.current_target == actor.get("interactable"),
		"Standing at foot rail reaches counter interaction with real ray"): return
	if not _check(not interaction.cursor_mode, "Standing saloon interaction never enables seated cursor"): return
	actor.call("play_cue", &"talk_nod")
	if not _check(animation.current_animation == &"talk_nod", "Talk cue starts imported clip"): return
	await create_timer(1.7).timeout
	if not _check(animation.current_animation == &"idle_prop", "One-shot returns automatically to idle"): return
	# Check posed mesh vertices, not only object bounds: hands may reach over the cap,
	# but never enter its solid volume or the back-bar moulding.
	actor.call("set_look_target_override", actor.to_global(Vector3(0, 1.72, 2)))
	for clip in [&"idle_prop", &"talk_nod", &"react_tell", &"pour_serve"]:
		animation.play(clip)
		if clip == &"talk_nod":
			if not _check(animation.get_animation(clip).length <= 1.50, "Talk cue remains under 1.50 seconds"): return
		for step in 13:
			animation.seek(animation.get_animation(clip).length * step / 12.0, true)
			skeleton.force_update_all_bone_transforms()
			if clip == &"react_tell" and step >= 6 and step <= 9:
				for data in [["prop_L", Vector3(-0.052, 1.170, 0.415)],
					["hand_L", Vector3(-0.110, 1.175, 0.388)], ["hand_R", Vector3(0.105, 1.175, 0.388)]]:
					var bone := skeleton.find_bone(data[0])
					var posed := skeleton.get_bone_global_pose(bone) * skeleton.get_bone_global_rest(bone).affine_inverse()
					var contact := skeleton.to_global(posed * (data[1] as Vector3))
					if not _check(absf(contact.y - 1.07) <= 0.006 and contact.z < 4.255,
						"Reaction rests %s on the actual cap (y=%.4f z=%.4f)" % [data[0], contact.y, contact.z]): return
			if clip == &"pour_serve" and step >= 6 and step <= 9:
				var hand := skeleton.find_bone("hand_R")
				var palm := skeleton.to_global(skeleton.get_bone_global_pose(hand).origin)
				if not _check(palm.y >= 1.12 and palm.z <= 5.38, "Serving palm clears the bar at sample %d" % step):
					return
				var forearm := skeleton.find_bone("forearm_R")
				var rest_inverse := skeleton.get_bone_global_rest(forearm).affine_inverse()
				var wrist_local := rest_inverse * skeleton.get_bone_global_rest(hand).origin
				var wrist := skeleton.to_global(skeleton.get_bone_global_pose(forearm) * wrist_local)
				if not _check(wrist.distance_to(palm) < 0.002, "Serving hand stays seated at the wrist at sample %d" % step):
					return
			if not _check(_bar_clearance(actor, skeleton, 4.255, 5.38, 1.07),
				"Posed skin clears counter/backbar: %s sample %d" % [clip, step]): return
	saloon.queue_free()
	await process_frame
	print("NPC pipeline: %d PASS; triangles=%d bones=%d" % [_passed, triangles, manifest["bones"].size()])
	quit(0)

func _bar_clearance(actor: Node3D, skeleton: Skeleton3D, front: float, back: float, top: float) -> bool:
	for mesh: MeshInstance3D in actor.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin == null: return false
		for surface in mesh.mesh.get_surface_count():
			var arrays := mesh.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var slots := weights.size() / vertices.size()
			for i in vertices.size():
				var point := Vector3.ZERO
				var left_hand_weight := 0.0
				for slot in slots:
					var offset: int = i * slots + slot
					if weights[offset] < 0.00001: continue
					var bind := bones[offset]
					var index := mesh.skin.get_bind_bone(bind)
					if index < 0: index = skeleton.find_bone(mesh.skin.get_bind_name(bind))
					if skeleton.get_bone_name(index) == "hand_L": left_hand_weight += weights[offset]
					var transform := skeleton.get_bone_global_pose(index) * mesh.skin.get_bind_pose(bind)
					point += (transform * vertices[i]) * weights[offset]
				if left_hand_weight > 0.99:
					var prop := skeleton.find_bone("prop_L")
					var unpose := skeleton.get_bone_global_rest(prop) * skeleton.get_bone_global_pose(prop).affine_inverse()
					var grip := unpose * point
					var radius := Vector2(grip.x + 0.052, grip.z - 0.415).length()
					if grip.y > 1.186 and grip.y < 1.272 and radius < 0.041:
						print("GRIP CLIP: ", grip)
						return false
				point = skeleton.to_global(point)
				if point.z > back or (point.z < front and point.y < top - 0.006):
					print("SKIN CLIP: ", point)
					return false
	return true
