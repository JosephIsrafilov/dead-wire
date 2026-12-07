extends SceneTree
## Windowed fixed-camera evidence for Block 4.5.

const EXTERIOR_SCENE := preload("res://scenes/town/black_creek_exterior.tscn")
const SALOON_SCENE := preload("res://scenes/town/interiors/copper_mule_saloon.tscn")
const OUTPUT_ROOT := "res://.dream-loop/block4_5"
const EXTERIOR_SHOTS := [
	["01_amos_well_wide", Vector3(4.95, 1.48, 20.65), Vector3(6.65, 1.18, 18.20)],
	["02_flint_wagon_wide", Vector3(12.20, 1.58, 22.10), Vector3(14.85, 1.32, 24.85)],
	["03_boone_boardwalk_wide", Vector3(23.55, 1.62, 16.55), Vector3(24.80, 1.25, 13.65)],
	["04_clara_porch_open_bay", Vector3(31.35, 1.86, 32.55), Vector3(31.85, 1.14, 35.35)],
	["05_clara_porch_entry_view", Vector3(29.70, 1.66, 35.25), Vector3(31.85, 1.12, 35.35)],
	["07_amos_closeup", Vector3(6.30, 1.45, 19.55), Vector3(6.65, 1.20, 18.20)],
	["08_flint_closeup", Vector3(14.35, 1.55, 23.35), Vector3(15.27, 1.38, 24.42)],
	["09_boone_holster_closeup", Vector3(24.05, 1.77, 15.00), Vector3(24.80, 1.48, 13.65)],
	["10_clara_rocker_closeup", Vector3(30.10, 1.66, 35.25), Vector3(31.85, 1.20, 35.35)],
]
const SALOON_SHOTS := [
	["06_ruby_saloon_wide", Vector3(-0.35, 1.56, -0.55), Vector3(-2.35, 1.25, 1.56)],
	["11_ruby_closeup", Vector3(-1.05, 1.48, 0.48), Vector3(-2.15, 1.25, 1.56)],
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("block4_5_capture requires a real window.")
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	if args.has("--before") == args.has("--after"):
		printerr("Choose exactly one capture stage: --before or --after.")
		quit(2)
		return
	var stage := "before" if args.has("--before") else "after"
	var out_dir := OUTPUT_ROOT.path_join(stage)
	if stage == "before" and FileAccess.file_exists(out_dir.path_join("capture.json")):
		printerr("Before capture already exists; preserve the original baseline.")
		quit(2)
		return
	if DirAccess.make_dir_recursive_absolute(out_dir) != OK:
		printerr("Cannot create capture directory: " + out_dir)
		quit(1)
		return
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1920, 1080)
	GameLocale.lock_language_for_test("ru")
	var campaign := root.get_node_or_null("CampaignState") as CampaignStateStore
	if campaign != null:
		campaign.reset_for_new_game()
		campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
		campaign.pending_spawn_point = &"boarding_house_porch"
	var records: Array[Dictionary] = []
	var ok := true
	var motion_sheet := Image.create(1920, 1800, false, Image.FORMAT_RGB8)
	if stage == "after" and DirAccess.make_dir_recursive_absolute(OUTPUT_ROOT.path_join("motion")) != OK:
		printerr("Cannot create motion directory.")
		quit(1)
		return
	var scene := await _open_scene(EXTERIOR_SCENE)
	var cam := _prep_scene(scene)
	for shot in EXTERIOR_SHOTS:
		if not await _snap(cam, out_dir, shot, "exterior", records):
			ok = false
	if stage == "after":
		for row in 4:
			if not await _motion(cam, EXTERIOR_SHOTS[5 + row], row, motion_sheet):
				ok = false
	await _close_scene(scene)
	if campaign != null:
		campaign.reset_for_new_game()
		campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
	scene = await _open_scene(SALOON_SCENE)
	cam = _prep_scene(scene)
	for shot in SALOON_SHOTS:
		if not await _snap(cam, out_dir, shot, "saloon", records):
			ok = false
	if stage == "after":
		if not await _motion(cam, SALOON_SHOTS[1], 4, motion_sheet):
			ok = false
		if motion_sheet.save_png(OUTPUT_ROOT.path_join("motion/block4_5_motion_sheet.png")) != OK:
			ok = false
	await _close_scene(scene)
	if campaign != null:
		campaign.reset_for_new_game()
	var knowledge := root.get_node_or_null("KnowledgeState") as KnowledgeStateStore
	if knowledge != null:
		knowledge.reset_for_new_game()
	var meta := FileAccess.open(out_dir.path_join("capture.json"), FileAccess.WRITE)
	if meta == null:
		ok = false
	else:
		meta.store_string(JSON.stringify({"stage": stage, "shots": records}, "\t") + "\n")
	GameLocale.clear_test_override()
	quit(0 if ok else 1)


func _open_scene(packed: PackedScene) -> Node3D:
	var scene := packed.instantiate() as Node3D
	root.add_child(scene)
	for _i in 12:
		await process_frame
	return scene


func _prep_scene(scene: Node3D) -> Camera3D:
	var player := scene.get_node("Player") as PlayerController
	player.set_process(false)
	player.set_physics_process(false)
	player.set_process_input(false)
	player.set_process_unhandled_input(false)
	var interaction := player.get_node_or_null("InteractionController")
	if interaction != null:
		interaction.set_process(false)
	for child in scene.get_children():
		if child is PauseMenu:
			if "pause_menu" in scene:
				scene.set("pause_menu", null)
			if "_pause_menu" in scene:
				scene.set("_pause_menu", null)
			child.free()
	var fade := scene.get_node_or_null("TransitionLayer/FadeRect") as Control
	if fade != null:
		fade.visible = false
	var thoughts := scene.get_node_or_null("DawnWalkThoughts")
	if thoughts != null and thoughts.has_method("clear_thought"):
		thoughts.call("clear_thought")
		thoughts.hide()
	var fx := scene.get_node_or_null("SaloonIntoxicationFx") as SaloonIntoxicationFx
	if fx != null:
		fx.set_capture_mode()
	paused = false
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	var presentation := scene.get_node_or_null("PSXPresentationHost") as PSXPresentationHost
	if presentation != null:
		presentation.apply_presentation_mode(1)
	var cam := player.get_node("Head/Camera3D") as Camera3D
	cam.fov = 65.0
	cam.make_current()
	return cam


func _snap(cam: Camera3D, out_dir: String, shot: Array, scene_tag: String,
		records: Array[Dictionary]) -> bool:
	cam.global_position = shot[1]
	cam.look_at(shot[2], Vector3.UP)
	cam.reset_physics_interpolation()
	cam.make_current()
	for _i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var filename: String = shot[0] + ".png"
	var err := image.save_png(out_dir.path_join(filename))
	print("SHOT %s/%s err=%d (%dx%d)" % [out_dir, filename, err, image.get_width(), image.get_height()])
	records.append({"file": filename, "scene": scene_tag, "phase": "DAY_TOWN",
		"eye": var_to_str(shot[1]), "target": var_to_str(shot[2]),
		"width": image.get_width(), "height": image.get_height()})
	return err == OK and not image.is_empty() and image.get_size() == Vector2i(1920, 1080)


func _motion(cam: Camera3D, shot: Array, row: int, sheet: Image) -> bool:
	cam.global_position = shot[1]
	cam.look_at(shot[2], Vector3.UP)
	cam.reset_physics_interpolation()
	cam.make_current()
	for _i in 12:
		await process_frame
	for frame in 3:
		if frame > 0:
			await create_timer(1.2).timeout
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var path: String = OUTPUT_ROOT.path_join("motion/%s_%d.png" % [shot[0], frame + 1])
		if image.is_empty() or image.save_png(path) != OK:
			return false
		image.resize(640, 360, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(image, Rect2i(0, 0, 640, 360), Vector2i(frame * 640, row * 360))
	return true


func _close_scene(scene: Node3D) -> void:
	if not is_instance_valid(scene):
		return
	var parent := scene.get_parent()
	var host := parent.get_parent() if parent != null else null
	if host is SubViewportContainer:
		host.queue_free()
	else:
		scene.queue_free()
	for _i in 6:
		await process_frame
