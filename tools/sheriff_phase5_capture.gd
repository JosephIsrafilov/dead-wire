extends SceneTree
## Matched, windowed production captures. The BEFORE set is never overwritten.

const OUTPUT := "res://.dream-loop/goal_overhaul/phase5_"
const OFFICE := "res://scenes/town/interiors/sheriff_office.tscn"
const SIZE := Vector2i(1920, 1080)
const SHOTS := [
	["01_sheriff_entry_overview", Vector3(.02,1.69,-4.29), Vector3(.02,1.37,-.22), 83., "ru"],
	["02_sheriff_front_wall_door_windows", Vector3(.22,1.64,-.52), Vector3(0,1.48,-4.59), 70., "ru"],
	["03_sheriff_wanted_and_desk_ru", Vector3(.30,1.74,-2.63), Vector3(-2.03,1.31,-2.04), 66., "ru"],
	["04_sheriff_wanted_en", Vector3(-1.00,1.75,-3.17), Vector3(-2.45,1.73,-3.03), 50., "en"],
	["05_sheriff_stove_and_archive", Vector3(-.83,1.62,-2.28), Vector3(2.30,1.32,-1.80), 70., "ru"],
	["06_sheriff_calaboose_cells", Vector3(.16,1.66,-.10), Vector3(.11,1.36,3.15), 78., "ru"],
]

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless" or args.size() != 1 or args[0] not in ["--before", "--after"]:
		printerr("Use windowed Godot with -- --before or -- --after.")
		quit(2)
		return
	var before := args[0] == "--before"
	var folder := OUTPUT + ("before" if before else "after")
	if before and DirAccess.dir_exists_absolute(folder):
		printerr("Refusing to overwrite the baseline: ", folder)
		quit(2)
		return
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		quit(1)
		return
	root.mode = Window.MODE_WINDOWED
	root.size = SIZE
	GameLocale.lock_language_for_test("ru")
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	campaign.reset_for_new_game()
	campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
	campaign.day_index = 2
	if change_scene_to_file(OFFICE) != OK:
		quit(1)
		return
	await scene_changed
	var office := current_scene
	var player := office.get_node("Player") as PlayerController
	(office.get_node("PSXPresentationHost") as PSXPresentationHost).apply_presentation_mode(1)
	player.set_process(false)
	player.set_physics_process(false)
	player.get_node("InteractionController").set_process(false)
	office.get_node("DawnWalkThoughts").hide()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	var camera := player.camera
	camera.make_current()
	for i in 40:
		await process_frame
	var manifest: Array[Dictionary] = []
	for shot in SHOTS:
		GameLocale.lock_language_for_test(shot[4])
		office.refresh_locale()
		camera.global_position = shot[1]
		camera.look_at(shot[2])
		camera.fov = shot[3]
		camera.reset_physics_interpolation()
		for i in 18:
			await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var path := folder.path_join(shot[0] + ".png")
		if image.get_size() != SIZE or image.save_png(path) != OK:
			printerr("Could not save 1920x1080 shot: ", path)
			quit(1)
			return
		print("  PASS: ", path)
		manifest.append({"frame": shot[0], "eye": str(shot[1]), "look": str(shot[2]), "fov": shot[3],
			"language": shot[4], "day": campaign.day_index, "psx": 1})
	var file := FileAccess.open(folder.path_join("capture.json"), FileAccess.WRITE)
	if file == null:
		quit(1)
		return
	file.store_string(JSON.stringify(manifest, "\t") + "\n")
	quit()
