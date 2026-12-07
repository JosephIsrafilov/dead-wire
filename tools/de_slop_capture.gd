extends SceneTree
## Fixed windowed cameras. Both passes use the same shot data and presentation.

const FOUNDATION := preload("res://tools/world_foundation_capture.gd")
const BASE := "res://.dream-loop/goal_de_slop/"
const INTERIORS := "res://scenes/town/interiors/"
const SIZE := Vector2i(1920, 1080)
const MILLER_EXTRA := [
	["04_miller_front_stove_sacks", Vector3(0.22, 1.66, -1.18), Vector3(2.36, 1.21, -4.69), 71.0],
	["05_miller_scales_and_till", Vector3(-0.93, 1.58, -0.48), Vector3(-2.43, 1.23, 0.36), 57.0],
]
const ASSAY_EXTRA := [
	["04_assay_front_windows", Vector3(-0.43, 1.68, 3.44), Vector3(0.40, 1.75, -4.50), 71.0],
	["07_assay_hall_safe", Vector3(1.00, 1.46, 1.52), Vector3(2.73, 0.72, 2.91), 46.0],
]
const PRINT_EXTRA := [
	["04_chronicle_doorway", Vector3(0.04, 1.65, -4.10), Vector3(-1.02, 1.23, 0.66), 73.0],
	["05_chronicle_front_windows", Vector3(0.37, 1.65, 2.64), Vector3(0.48, 1.75, -4.31), 68.0],
]
const CLINIC_EXTRA := [
	["06_clinic_doorway", Vector3(0.03, 1.66, -3.81), Vector3(-0.50, 1.08, 0.69), 76.0],
]

var _failed := false
var _records: Array[Dictionary] = []

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var before := "--before" in args
	if DisplayServer.get_name() == "headless" or before == ("--after" in args):
		printerr("Use a window and exactly one of -- --before or -- --after.")
		quit(2)
		return
	var pass_name := "before" if before else "after"
	if "--diagnose-matteo" in args:
		pass_name = "matteo-diagnostic"
	var folder := BASE.path_join(pass_name)
	if before and DirAccess.dir_exists_absolute(folder):
		printerr("Refusing to overwrite baseline: ", folder)
		quit(2)
		return
	root.mode = Window.MODE_WINDOWED
	root.size = SIZE
	GameLocale.lock_language_for_test("ru")
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	campaign.reset_for_new_game()
	campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
	campaign.wallet_cents = 150
	var jobs := [
		["miller", "miller_mercantile", FOUNDATION.MERCANTILE + MILLER_EXTRA],
		["assay", "bcw_assay_office", FOUNDATION.ASSAY + ASSAY_EXTRA],
		["chronicle", "chronicle_print_shop", FOUNDATION.CHRONICLE + PRINT_EXTRA],
		["clinic", "crane_clinic", FOUNDATION.CLINIC.slice(0, 2) + CLINIC_EXTRA],
		["matteo_crown", "chapel_interior", []],
		["saloon_detail", "copper_mule_saloon", FOUNDATION.HALL.slice(0, 2)],
	]
	for job in jobs:
		var group: String = job[0]
		if "--only-matteo" in args and group != "matteo_crown":
			continue
		var shot_dir := folder.path_join(group)
		if DirAccess.make_dir_recursive_absolute(shot_dir) != OK or \
				change_scene_to_file(INTERIORS + job[1] + ".tscn") != OK:
			quit(1)
			return
		await scene_changed
		var world := current_scene
		for i in 45:
			await process_frame
		var player := world.get_node("Player") as PlayerController
		var host := world.get_node("PSXPresentationHost") as PSXPresentationHost
		host.apply_presentation_mode(1)
		player.set_process(false)
		player.set_physics_process(false)
		player.get_node("InteractionController").set_process(false)
		for path in ["DawnWalkThoughts", "TransitionLayer/FadeRect"]:
			var overlay := world.get_node_or_null(path)
			if overlay != null:
				overlay.hide()
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
		for shot in job[2]:
			await _shot(player.camera, shot_dir, shot)
		if group == "matteo_crown":
			await _matteo(world, player.camera, shot_dir, "--matteo-metrics" in args and not before)
		if not before and group == "miller":
			GameLocale.lock_language_for_test("en")
			world.refresh_locale()
			var shot: Array = FOUNDATION.MERCANTILE[0].duplicate()
			shot[0] = "06_miller_hud_en"
			await _shot(player.camera, shot_dir, shot)
			await _verify_hud(world)
			GameLocale.lock_language_for_test("ru")
			world.refresh_locale()
		if not before and world.has_node("RoomAudio"):
			await _verify_audio(world, group)
		if not before and group == "assay":
			await _sterling(world, shot_dir)
		if not before and group == "saloon_detail":
			await _shot(player.camera, shot_dir, FOUNDATION.HALL[2])
			await _shot(player.camera, shot_dir, FOUNDATION.HALL[3])
	if not _failed and "--only-matteo" not in args:
		var manifest := FileAccess.open(folder.path_join("capture.json"), FileAccess.WRITE)
		if manifest == null:
			_failed = true
		else:
			manifest.store_string(JSON.stringify(_records, "\t") + "\n")
	quit(int(_failed))

func _verify_hud(world: Node) -> void:
	var row := world.get_node("TownHudStrip/TopLeftStrip") as HBoxContainer
	var purse := row.get_node("PurseHUD") as Label
	var notebook := row.get_node("NotebookHint") as Label
	for size_to_check in [Vector2i(960, 540), SIZE]:
		root.size = size_to_check
		for language in ["ru", "en"]:
			GameLocale.lock_language_for_test(language)
			world.refresh_locale()
			for i in 8:
				await process_frame
			var viewport := Rect2(Vector2.ZERO, row.get_viewport_rect().size)
			var a := purse.get_global_rect()
			var b := notebook.get_global_rect()
			var ok: bool = root.size == size_to_check and viewport.encloses(a) and viewport.encloses(b) and not a.intersects(b)
			print("  %s: wallet and notebook at %s (%s)" % ["PASS" if ok else "FAIL", size_to_check, language])
			_failed = _failed or not ok

func _verify_audio(world: Node, group: String) -> void:
	var audio := world.get_node("RoomAudio")
	var tone := audio.get_node("RoomTone") as AudioStreamPlayer3D
	var wind := audio.get_node("WindowWind") as AudioStreamPlayer3D
	var from := tone.get_playback_position()
	await create_timer(0.20).timeout
	var to := tone.get_playback_position()
	var ok := tone.playing and wind.playing and not is_equal_approx(from, to)
	print("  AUDIO: ", group, " tone ", from, " -> ", to, " playing ", tone.playing, " wind ", wind.playing)
	if group == "chronicle":
		world.furnishings.cycle_press()
		await process_frame
		ok = ok and (audio.get_node("PressFoley") as AudioStreamPlayer3D).playing
	if group == "miller":
		ok = ok and (audio.get_node("StoveFire") as AudioStreamPlayer3D).playing
	if group == "assay":
		var clock := audio.get_node("AuditorClock") as AudioStreamPlayer3D
		var beat := audio.find_children("*", "Timer", false, false)[0] as Timer
		await beat.timeout
		await process_frame
		ok = ok and clock.playing
	print("  %s: %s: live positional room sources and actions" % ["PASS" if ok else "FAIL", group])
	_failed = _failed or not ok

func _matteo(world: Node, camera: Camera3D, folder: String, measure: bool) -> void:
	var actor := world.get_node("FatherMatteo") as TownNpcActor
	var point := actor.global_position
	var eye := point + Vector3(-0.69, actor.eye_height * 1.05, -0.86)
	actor.set_look_target_override(eye)
	var animation := actor.animation_player
	animation.play(&"idle_prop", 0.0)
	animation.seek(0.24, true)
	animation.speed_scale = 0.0
	var shot := ["01_matteo_crown", eye, point + Vector3.UP * (actor.eye_height - 0.045), 31.0]
	if measure:
		_set_camera(camera, shot)
		await create_timer(1.25).timeout
	await _shot(camera, folder, shot)
	if measure:
		await _capture_matteo_mask(actor, folder)
		if "--diagnose-matteo" in OS.get_cmdline_user_args():
			await _probe_matteo(actor, camera, folder)

func _capture_matteo_mask(actor: TownNpcActor, folder: String) -> void:
	var mask_file := BASE.path_join("matteo-hair-mask.png")
	var img := Image.load_from_file(mask_file)
	if img == null or img.is_empty():
		_failed = true
		return
	var mark := Shader.new()
	mark.code = """shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
uniform sampler2D hair_mask : filter_nearest;
void fragment() {
	ALBEDO = texture(hair_mask, UV).r > 0.88 ? vec3(0.98, 0.0, 0.98) : vec3(0.0);
}"""
	var material := ShaderMaterial.new()
	material.shader = mark
	material.set_shader_parameter("hair_mask", ImageTexture.create_from_image(img))
	var body := actor.get_node("Model").find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var saved := body.material_override
	body.material_override = material
	await _save_matteo_diagnostic(folder, "matteo-projected-mask.png")
	body.material_override = saved
	var old_atlas := Image.load_from_file(BASE.path_join("matteo-before-owner-fix-atlas.png"))
	if old_atlas == null or old_atlas.is_empty():
		_failed = true
		return
	old_atlas.generate_mipmaps()
	var old_materials: Array[Material] = []
	for i in body.mesh.get_surface_count():
		old_materials.append(body.get_surface_override_material(i))
		var old := body.get_active_material(i).duplicate() as StandardMaterial3D
		old.albedo_texture = ImageTexture.create_from_image(old_atlas)
		body.set_surface_override_material(i, old)
	await _save_matteo_diagnostic(folder, "matteo-prior-same-pose.png")
	for i in old_materials.size():
		body.set_surface_override_material(i, old_materials[i])

func _probe_matteo(actor: TownNpcActor, camera: Camera3D, folder: String) -> void:
	var body := actor.get_node("Model").find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var source := body.get_active_material(0) as StandardMaterial3D
	print("MATTEO material: ", source.resource_name, " / ", source.albedo_texture.resource_path,
		" / color ", source.albedo_color, " / vertex ", source.vertex_color_use_as_albedo)
	var black := source.duplicate() as StandardMaterial3D
	black.albedo_texture = null
	black.albedo_color = Color.BLACK
	body.material_override = black
	await _save_matteo_diagnostic(folder, "matteo-black-probe.png")
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	await _save_matteo_diagnostic(folder, "matteo-black-unshaded.png")
	var shafts: Array[MeshInstance3D] = []
	for node: MeshInstance3D in actor.get_parent().find_children("*", "MeshInstance3D", true, false):
		var mat := node.get_active_material(0) as ShaderMaterial
		if mat != null and mat.shader.resource_path.ends_with("chapel_sunbeam.gdshader"):
			shafts.append(node)
			node.hide()
	print("MATTEO hidden shafts: ", shafts.size())
	await _save_matteo_diagnostic(folder, "matteo-black-no-shafts.png")
	for pair in range(0, shafts.size(), 2):
		shafts[pair].show()
		shafts[pair + 1].show()
		await _save_matteo_diagnostic(folder, "matteo-shaft-%02d.png" % (pair / 2))
		shafts[pair].hide()
		shafts[pair + 1].hide()
	body.material_override = null
	await _save_matteo_diagnostic(folder, "matteo-no-shafts.png")
	for node in shafts:
		node.show()
	body.hide()
	await _save_matteo_diagnostic(folder, "matteo-hidden-probe.png")
	body.show()
	var host := actor.get_parent().get_node("PSXPresentationHost") as PSXPresentationHost
	host.get_node("PSXDither").hide()
	var uv_shader := Shader.new()
	uv_shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
vec2 linearize(vec2 c) { return mix(c / 12.92, pow((c + 0.055) / 1.055, vec2(2.4)), step(0.04045, c)); }
void fragment() { ALBEDO = vec3(linearize(UV), 1.0); }"""
	var uv_mat := ShaderMaterial.new()
	uv_mat.shader = uv_shader
	body.material_override = uv_mat
	await _save_matteo_diagnostic(folder, "matteo-uv-probe.png")
	body.material_override = null
	host.get_node("PSXDither").show()
	_project_matteo(body, camera)

func _project_matteo(body: MeshInstance3D, camera: Camera3D) -> void:
	var skeleton := body.get_node(body.skeleton) as Skeleton3D
	skeleton.force_update_all_bone_transforms()
	var viewport_size := camera.get_viewport().get_visible_rect().size
	var projected := []
	for surface in body.mesh.get_surface_count():
		var arrays := body.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var stride := bones.size() / vertices.size()
		var result := []
		for index in vertices.size():
			var skinned := Vector3.ZERO
			for slot in range(index * stride, (index + 1) * stride):
				if weights[slot] == 0.0:
					continue
				var bind := bones[slot]
				var named := body.skin.get_bind_name(bind)
				var bone := skeleton.find_bone(named) if named != &"" else body.skin.get_bind_bone(bind)
				var transform := skeleton.get_bone_global_pose(bone) * body.skin.get_bind_pose(bind)
				skinned += (transform * vertices[index]) * weights[slot]
			var world := skeleton.to_global(skinned)
			var xy := camera.unproject_position(world) * Vector2(SIZE) / viewport_size
			var v := vertices[index]
			result.append([v.x, v.y, v.z, uvs[index].x, uvs[index].y, xy.x, xy.y, camera.to_local(world).z])
		projected.append(result)
	var file := FileAccess.open(BASE.path_join("matteo-posed-projection.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(projected))

func _save_matteo_diagnostic(folder: String, filename: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := folder.get_base_dir().get_base_dir().path_join(filename)
	_failed = root.get_texture().get_image().save_png(path) != OK or _failed

func _sterling(world: Node, folder: String) -> void:
	var actor := world.get_node("ArthurSterling") as TownNpcActor
	var director := world.get_node("LivingCinemaDirector") as LivingCinemaDirector
	var player := world.get_node("Player") as PlayerController
	player.global_position = actor.global_position + Vector3(-0.22, 0.02, -1.78)
	player.reset_physics_interpolation()
	await physics_frame
	await physics_frame
	player.aim_at(actor.get_dialogue_focus_point())
	var graph := load("res://data/dialogue/sterling_day1.tres") as DialogueGraphData
	if not director.start_dialogue(actor, graph, true):
		_failed = true
		return
	director.skip_to_ready()
	# The extra shot uses live dialogue and gameplay camera framing, not a pasted caption.
	assert(director.get_current_node_id() == &"greet")
	await _save_frame(folder, "08_sterling_dialogue")
	director.end_dialogue(true)

func _set_camera(camera: Camera3D, shot: Array) -> void:
	camera.make_current()
	camera.global_position = shot[1]
	camera.look_at(shot[2])
	camera.fov = shot[3]
	camera.reset_physics_interpolation()

func _shot(camera: Camera3D, folder: String, shot: Array) -> void:
	_set_camera(camera, shot)
	await _save_frame(folder, shot[0])
	_records.append({"group": folder.get_file(), "frame": shot[0], "eye": str(shot[1]),
		"look": str(shot[2]), "fov": shot[3]})

func _save_frame(folder: String, frame: String) -> void:
	for i in 18:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := folder.path_join(frame + ".png")
	var ok := image.get_size() == SIZE and image.save_png(path) == OK
	_failed = _failed or not ok
	print("  %s: %s (%s)" % ["PASS" if ok else "FAIL", path, image.get_size()])
