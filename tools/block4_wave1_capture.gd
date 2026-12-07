extends SceneTree
## Windowed before/after evidence capture for Block 4 town cast.
##   godot --path . --script tools/block4_wave1_capture.gd -- --before
##   godot --path . --script tools/block4_wave1_capture.gd -- --after

const EXTERIOR_SCENE := preload("res://scenes/town/black_creek_exterior.tscn")
const SALOON_SCENE := preload("res://scenes/town/interiors/copper_mule_saloon.tscn")
const OUTPUT_ROOT := "res://.dream-loop/block4_wave1"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("block4_wave1_capture requires a real window (not --headless).")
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

	if campaign != null:
		campaign.reset_for_new_game()
		campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
		campaign.pending_spawn_point = &"boarding_house_porch"
	var day_town := await _open_scene(EXTERIOR_SCENE)
	var day_cam := _prep_scene(day_town)
	var ok := true
	ok = ok and await _snap(day_cam, out_dir, "01_plaza_well_amos_wide", "exterior", "DAY_TOWN",
		Vector3(2.6, 1.65, 22.8), Vector3(6.2, 1.25, 18.0), records)
	ok = ok and await _snap(day_cam, out_dir, "02_flint_wagon_wide", "exterior", "DAY_TOWN",
		Vector3(11.8, 1.68, 21.4), Vector3(14.8, 1.35, 25.0), records)
	ok = ok and await _snap(day_cam, out_dir, "03_boone_boardwalk_wide", "exterior", "DAY_TOWN",
		Vector3(23.2, 1.68, 17.8), Vector3(24.8, 1.35, 13.6), records)
	ok = ok and await _snap(day_cam, out_dir, "04_clara_porch_wide", "exterior", "DAY_TOWN",
		Vector3(29.5, 1.98, 33.4), Vector3(32.1, 1.65, 35.3), records)
	if stage == "after":
		var cast := day_town.get_node("BlackCreekTownCast") as BlackCreekTownCast
		ok = ok and await _dialogue_shot(day_town, cast.get_actor(&"old_amos"), out_dir,
			"07_dialogue_amos_closeup", Vector3(7.10, 0.0, 19.95), records)
		ok = ok and await _dialogue_shot(day_town, cast.get_actor(&"barnaby_flint"), out_dir,
			"08_dialogue_flint_offer_closeup", Vector3(13.95, 0.0, 23.25), records, &"pitch_offer")
		ok = ok and await _dialogue_shot(day_town, cast.get_actor(&"sheriff_boone"), out_dir,
			"09_dialogue_boone_closeup", Vector3(24.40, 0.30, 15.35), records)
		ok = ok and await _dialogue_shot(day_town, cast.get_actor(&"clara_hargrove"), out_dir,
			"10_dialogue_clara_closeup", Vector3(30.75, 0.46, 34.45), records)
	await _close_scene(day_town)
	if campaign != null:
		campaign.reset_for_new_game()
		campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
	var saloon := await _open_scene(SALOON_SCENE)
	var saloon_cam := _prep_scene(saloon)
	ok = ok and await _snap(saloon_cam, out_dir, "05_saloon_faro_ruby_wide", "saloon", "DAY_TOWN",
		Vector3(0.4, 1.62, -1.2), Vector3(-2.4, 1.30, 1.56), records)
	if stage == "after":
		ok = ok and await _dialogue_shot(saloon, saloon.get_node("RubyDelacroix") as TownNpcActor,
			out_dir, "11_dialogue_ruby_closeup", Vector3(-0.95, 0.0, 0.40), records)
	await _close_scene(saloon)
	if campaign != null:
		campaign.reset_for_new_game()
		campaign.phase = CampaignStateStore.PHASE_DAWN_WALK
		campaign.pending_spawn_point = &"depot_south"
	var dawn_town := await _open_scene(EXTERIOR_SCENE)
	var dawn_cam := _prep_scene(dawn_town)
	ok = ok and await _snap(dawn_cam, out_dir, "06_dawn_empty_street_check", "exterior", "DAWN_WALK",
		Vector3(2.6, 1.65, 22.8), Vector3(6.2, 1.25, 18.0), records)
	await _close_scene(dawn_town)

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


func _dialogue_shot(scene: Node3D, actor: TownNpcActor, out_dir: String, shot_id: String,
		point: Vector3, records: Array[Dictionary], node_id: StringName = &"") -> bool:
	var player := scene.get_node("Player") as PlayerController
	var director := scene.get_node("LivingCinemaDirector") as LivingCinemaDirector
	player.camera.transform = Transform3D.IDENTITY
	player.global_position = point
	player.rotation = Vector3.ZERO
	player.head.rotation = Vector3.ZERO
	player.reset_physics_interpolation()
	player.camera.reset_physics_interpolation()
	for _i in 4:
		await process_frame
	if not director.start_dialogue(actor, actor.dialogue_graph, true):
		printerr("Could not start dialogue: " + shot_id)
		return false
	if not node_id.is_empty():
		director.jump_to_node_for_capture(node_id)
	director.skip_to_ready()
	for _i in 24:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var filename := shot_id + ".png"
	var err := image.save_png(out_dir.path_join(filename))
	print("SHOT %s/%s err=%d (%dx%d)" % [out_dir, filename, err, image.get_width(), image.get_height()])
	records.append({"file": filename, "scene": scene.name, "phase": "DAY_TOWN",
		"player_position": var_to_str(point), "width": image.get_width(), "height": image.get_height()})
	var motion_dir := OUTPUT_ROOT.path_join("motion")
	DirAccess.make_dir_recursive_absolute(motion_dir)
	await create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	var motion_image := root.get_texture().get_image()
	if motion_image.save_png(motion_dir.path_join(filename)) != OK:
		err = FAILED
	director.end_dialogue(true)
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
