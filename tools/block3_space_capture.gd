extends SceneTree
## Windowed before/after evidence capture for Block 3 (Town Well, Flint's Wagon,
## and Transparent Copper Mule Saloon).
##   godot --path . --script tools/block3_space_capture.gd -- --before
##   godot --path . --script tools/block3_space_capture.gd -- --after

const EXTERIOR_SCENE := preload("res://scenes/town/black_creek_exterior.tscn")
const SALOON_SCENE := preload("res://scenes/town/interiors/copper_mule_saloon.tscn")
const OUTPUT_ROOT := "res://.dream-loop/block3_space"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("block3_space_capture requires a real window (not --headless).")
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	if args.has("--before") == args.has("--after"):
		printerr("Choose exactly one capture stage: --before or --after.")
		quit(2)
		return
	var stage := "before" if args.has("--before") else "after"
	var out_dir := OUTPUT_ROOT.path_join(stage)
	var dir_err := DirAccess.make_dir_recursive_absolute(out_dir)
	if dir_err != OK:
		printerr("Cannot create capture directory: %s" % error_string(dir_err))
		quit(1)
		return

	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1920, 1080)
	GameLocale.lock_language_for_test("ru")
	var campaign := root.get_node_or_null("CampaignState") as CampaignStateStore
	var knowledge := root.get_node_or_null("KnowledgeState") as KnowledgeStateStore

	var records: Array[Dictionary] = []

	# 1. Exterior DAY_TOWN (shots 01..05)
	if campaign != null:
		campaign.reset_for_new_game()
		campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
		campaign.pending_spawn_point = &"boarding_house_porch"
	var day_town := await _open_scene(EXTERIOR_SCENE)
	var day_cam := _prep_scene(day_town)
	var ok := true
	ok = ok and await _snap(day_cam, out_dir, "01_day_plaza_well_overview", "exterior", "DAY_TOWN",
		Vector3(-2.5, 1.85, 24.5), Vector3(6.8, 1.45, 16.5), records)
	ok = ok and await _snap(day_cam, out_dir, "02_day_well_closeup", "exterior", "DAY_TOWN",
		Vector3(2.4, 1.65, 20.6), Vector3(5.2, 1.25, 17.6), records)
	ok = ok and await _snap(day_cam, out_dir, "03_day_flint_wagon_closeup", "exterior", "DAY_TOWN",
		Vector3(10.8, 1.75, 22.8), Vector3(14.2, 1.45, 26.2), records)
	ok = ok and await _snap(day_cam, out_dir, "04_day_well_to_wagon_axis", "exterior", "DAY_TOWN",
		Vector3(3.2, 1.72, 18.8), Vector3(13.8, 1.40, 26.2), records)
	ok = ok and await _snap(day_cam, out_dir, "05_day_saloon_exterior_front", "exterior", "DAY_TOWN",
		Vector3(1.2, 1.75, 26.5), Vector3(-2.0, 2.05, 34.0), records)
	await _close_scene(day_town)

	# 2. Exterior DAWN_WALK (shot 06)
	if campaign != null:
		campaign.reset_for_new_game()
		campaign.phase = CampaignStateStore.PHASE_DAWN_WALK
		campaign.pending_spawn_point = &"depot_south"
	var dawn_town := await _open_scene(EXTERIOR_SCENE)
	var dawn_cam := _prep_scene(dawn_town)
	ok = ok and await _snap(dawn_cam, out_dir, "06_dawn_saloon_exterior_dark", "exterior", "DAWN_WALK",
		Vector3(1.2, 1.75, 26.5), Vector3(-2.0, 2.05, 34.0), records)
	await _close_scene(dawn_town)

	# 3. Saloon Interior DAY_TOWN (shots 07..08)
	if campaign != null:
		campaign.reset_for_new_game()
		campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
	var saloon := await _open_scene(SALOON_SCENE)
	var saloon_cam := _prep_scene(saloon)
	ok = ok and await _snap(saloon_cam, out_dir, "07_saloon_interior_looking_out", "saloon", "DAY_TOWN",
		Vector3(0.0, 1.66, -1.8), Vector3(0.0, 1.55, -7.0), records)
	ok = ok and await _snap(saloon_cam, out_dir, "08_saloon_interior_entry_wide", "saloon", "DAY_TOWN",
		Vector3(-2.6, 1.66, -3.2), Vector3(1.8, 1.55, 2.5), records)
	await _close_scene(saloon)

	if campaign != null:
		campaign.reset_for_new_game()
	if knowledge != null:
		knowledge.reset_for_new_game()

	var meta_file := FileAccess.open(out_dir.path_join("capture.json"), FileAccess.WRITE)
	if meta_file != null:
		meta_file.store_string(JSON.stringify({"stage": stage, "shots": records}, "\t") + "\n")
		meta_file.close()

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


func _snap(
	cam: Camera3D,
	out_dir: String,
	shot_id: String,
	scene_tag: String,
	phase_tag: String,
	eye: Vector3,
	target: Vector3,
	records: Array[Dictionary]
) -> bool:
	cam.global_position = eye
	cam.look_at(target, Vector3.UP)
	cam.reset_physics_interpolation()
	cam.make_current()
	for _i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var filename := shot_id + ".png"
	var err := image.save_png(out_dir.path_join(filename))
	print("SHOT %s/%s err=%d (%dx%d)" % [out_dir, filename, err, image.get_width(), image.get_height()])
	records.append({
		"file": filename,
		"scene": scene_tag,
		"phase": phase_tag,
		"eye": var_to_str(eye),
		"target": var_to_str(target),
		"width": image.get_width(),
		"height": image.get_height(),
	})
	return err == OK and not image.is_empty()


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
