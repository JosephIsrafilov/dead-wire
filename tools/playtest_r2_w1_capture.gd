extends SceneTree
## Paired Round 2 Wave 1 evidence. Run windowed with -- --stage=before|after.

const TOWN := preload("res://scenes/town/black_creek_exterior.tscn")
const OUT := "res://.dream-loop/playtest_r2/w1/"
const SIZE := Vector2i(1920, 1080)
const SHOTS := [
	["01_marshal", Vector3(21.6, 2.42, 18.7), Vector3(26, 3.01, 11.1), 65.0, 1],
	["02_smithy", Vector3(-40.9, 2.5, 24.0), Vector3(-46, 3.5, 17.4), 66.0, 1],
	["03_saloon", Vector3(-2.3, 1.8, 24.0), Vector3(-2, 2.9, 34), 65.0, 1],
	["04_mercantile", Vector3(-18.7, 1.85, 24.7), Vector3(-18, 2.7, 34.4), 60.0, 1],
	["05_assay", Vector3(13.5, 1.83, 22.0), Vector3(14, 2.65, 12.65), 62.0, 1],
	["06_clinic", Vector3(18.0, 1.86, 30.0), Vector3(15, 2.18, 35.92), 63.0, 1],
	["07_chronicle", Vector3(-12.2, 1.86, 20.6), Vector3(-13, 2.5, 13.2), 60.0, 1],
	["08_depot", Vector3(-6.0, 2.0, 5), Vector3(4, 2.76, -7), 63.0, 1],
	["09_city_540p", Vector3(-8.5, 2.17, 23.1), Vector3(20, 2.9, 19), 65.0, 1],
	["10_city_classic", Vector3(-8.5, 2.17, 23.1), Vector3(20, 2.9, 19), 65.0, 0],
	["11_chapel", Vector3(-43.6, 2.3, 25.9), Vector3(-46, 3.95, 38), 65.0, 1],
	["12_hillside_west", Vector3(-22, 9.2, 43.1), Vector3(-23, 5.5, 59), 64.0, 1],
	["13_hillside_east", Vector3(23, 10.1, 43.0), Vector3(24, 5.5, 59), 64.0, 1],
]

var _folder: String
var _ok := true

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var stage := args[0].trim_prefix("--stage=") if args.size() == 1 else ""
	if DisplayServer.get_name() == "headless" or stage not in ["before", "after"]:
		quit(2)
		return
	_folder = OUT + stage
	if stage == "before" and FileAccess.file_exists(_folder.path_join("01_marshal.png")):
		printerr("Baseline already exists.")
		quit(2)
		return
	if DirAccess.make_dir_recursive_absolute(_folder) != OK:
		quit(1)
		return
	root.mode = Window.MODE_WINDOWED
	root.size = SIZE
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
	player.set_physics_process(false)
	player.set_process(false)
	player.set_process_input(false)
	player.set_process_unhandled_input(false)
	player.get_node("InteractionController").set_process(false)
	town.get_node("TransitionLayer/FadeRect").hide()
	town.get_node("DawnWalkThoughts").hide()
	var host := town.get_node("PSXPresentationHost") as PSXPresentationHost
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	var camera := player.camera
	camera.make_current()
	for shot in SHOTS:
		host.apply_presentation_mode(shot[4])
		camera.fov = shot[3]
		camera.global_position = shot[1]
		camera.look_at(shot[2], Vector3.UP)
		camera.reset_physics_interpolation()
		await _save(shot[0])
	var wrapper := town.get_parent().get_parent()
	if wrapper is SubViewportContainer:
		wrapper.queue_free()
	else:
		town.queue_free()
	for i in 6:
		await process_frame
	var transition := root.get_node("SceneTransition") as SceneTransitionManager
	transition.set_process(false)
	for frame in [0, 2, 5, 8]:
		transition.preview_for_capture("res://scenes/town/black_creek_exterior.tscn", 0.54, (frame + 0.5) / 14.0)
		await _save("14_loading_%02d" % frame)
	quit(0 if _ok else 1)

func _save(label: String) -> void:
	for i in 9:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var valid := image.get_size() == SIZE and image.save_png(_folder.path_join(label + ".png")) == OK
	_ok = _ok and valid
	print("%s | %s | %s" % [label, image.get_size(), valid])
