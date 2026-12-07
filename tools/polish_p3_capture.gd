extends SceneTree
## Windowed evidence for the town polish. Use -- --stage=before (or 3a, 3b, 3c).

const TOWN := preload("res://scenes/town/black_creek_exterior.tscn")
const OUTPUT := "res://.dream-loop/polish_p3"
const FRAME_SIZE := Vector2i(1920, 1080)
const SHOTS := [
	["01_plaza_well_depot", Vector3(-2.5, 1.85, 24.5), Vector3(5.0, 1.65, 14.5)],
	["02_saloon_mercantile", Vector3(-9.0, 1.72, 17.1), Vector3(-9.5, 2.85, 34.2)],
	["03_boone_boardwalk", Vector3(23.55, 1.62, 16.55), Vector3(25.50, 1.18, 13.65)],
	["04_flint_clinic_slope", Vector3(12.2, 1.62, 20.7), Vector3(15.75, 2.20, 33.0)],
	["05_main_street_east", Vector3(-36.0, 1.78, 24.5), Vector3(14.0, 2.55, 22.2)],
	["06_creek_and_bridge", Vector3(51.85, 2.06, 30.9), Vector3(46.8, 0.54, 20.0)],
]
const PHASE_3B_DETAILS := [
	["07_marshal_office", Vector3(21.7, 2.45, 18.6), Vector3(26.0, 2.26, 11.0)],
	["08_stone_calaboose", Vector3(33.0, 3.0, -3.0), Vector3(26.0, 2.2, 3.8)],
	["09_flint_bottles", Vector3(13.6, 1.39, 24.35), Vector3(13.8, 1.23, 25.23)],
]


const PHASE_3C_DETAILS := [
	["10_jail_sign_west", Vector3(24.6, 2.05, 13.52), Vector3(28.14, 2.71, 11.97)],
	["11_jail_sign_east", Vector3(30.9, 2.40, 12.74), Vector3(28.22, 2.71, 11.97)],
	["12_hargrove_boarding", Vector3(27.3, 1.85, 25.8), Vector3(31.1, 2.74, 35.8)],
	["13_creek_corral", Vector3(39.1, 2.2, 20.2), Vector3(34.8, 0.75, 12.6)],
	["14_well_footing", Vector3(3.1, 1.72, 19.65), Vector3(5.25, 0.85, 17.6)],
	["15_horse_trough", Vector3(21.0, 1.76, 27.2), Vector3(23.85, 0.67, 29.4)],
	["16_yellow_boy_outfall", Vector3(47.4, 1.48, 10.2), Vector3(43.0, -0.03, 6.6)],
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var stage := args[0].trim_prefix("--stage=") if args.size() == 1 else ""
	if DisplayServer.get_name() == "headless" or stage not in ["before", "3a", "3b", "3c", "3c-baseline"]:
		printerr("A real window and -- --stage=before|3a|3b|3c|3c-baseline are required.")
		quit(2)
		return
	var folder := OUTPUT.path_join(stage)
	if stage in ["before", "3c-baseline"] and FileAccess.file_exists(folder.path_join("capture.json")):
		printerr("The baseline frames already exist.")
		quit(2)
		return
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		quit(1)
		return
	root.mode = Window.MODE_WINDOWED
	root.size = FRAME_SIZE
	GameLocale.lock_language_for_test("ru")
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	campaign.reset_for_new_game()
	campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
	campaign.pending_spawn_point = &"boarding_house_porch"
	var town := TOWN.instantiate()
	root.add_child(town)
	for i in 36:
		await process_frame
	var player := town.get_node("Player") as PlayerController
	player.set_process(false)
	player.set_physics_process(false)
	player.set_process_input(false)
	player.set_process_unhandled_input(false)
	player.get_node("InteractionController").set_process(false)
	town.get_node("TransitionLayer/FadeRect").hide()
	town.get_node("DawnWalkThoughts").hide()
	var presentation := town.get_node("PSXPresentationHost") as PSXPresentationHost
	presentation.apply_presentation_mode(1)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	var camera := player.camera
	camera.fov = 65.0
	camera.make_current()
	var records: Array[Dictionary] = []
	var ok := true
	var shots := SHOTS.duplicate()
	if stage in ["3b", "3c", "3c-baseline"]:
		shots.append_array(PHASE_3B_DETAILS)
	if stage in ["3c", "3c-baseline"]:
		shots.append_array(PHASE_3C_DETAILS)
	for shot in shots:
		camera.global_position = shot[1]
		camera.look_at(shot[2], Vector3.UP)
		camera.reset_physics_interpolation()
		for i in 18:
			await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var name := String(shot[0]) + ".png"
		var saved := image.get_size() == FRAME_SIZE and image.save_png(folder.path_join(name)) == OK
		ok = ok and saved
		print("TOWN SHOT %s/%s %s saved=%s" % [folder, name, image.get_size(), saved])
		records.append({"file": name, "eye": str(shot[1]), "look_at": str(shot[2]), "fov": camera.fov})
	if ok:
		var meta := FileAccess.open(folder.path_join("capture.json"), FileAccess.WRITE)
		ok = meta != null
		if ok:
			meta.store_string(JSON.stringify({"preset": "DAY_CLEAR", "time": "11:30", "shots": records}, "\t") + "\n")
	var town_parent := town.get_parent()
	var viewport_container := town_parent.get_parent()
	if viewport_container is SubViewportContainer:
		viewport_container.queue_free()
	else:
		town.queue_free()
	for i in 6:
		await process_frame
	GameLocale.clear_test_override()
	quit(0 if ok else 1)
