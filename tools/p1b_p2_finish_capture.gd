extends SceneTree
## Matched windowed evidence for the P1B / Phase 2 checkpoint.

const BASE := "res://.dream-loop/goal_overhaul/p1b_p2_"
const SIZE := Vector2i(1920, 1080)
var _folder: String
var _camera: Camera3D
var _records: Array[Dictionary] = []
var _failed := false

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var sterling := "--sterling" in args
	var sterling_fix := sterling and "--grip-fix" in args
	var before := (sterling and "--before" in args) or args == PackedStringArray(["--before"])
	var assay_only := sterling or args == PackedStringArray(["--after", "--assay"])
	if DisplayServer.get_name() == "headless" or not (before or assay_only or args == PackedStringArray(["--after"])):
		printerr("Use a window and -- --before or -- --after [--assay | --sterling].")
		quit(2)
		return
	_folder = BASE + ("before" if before else "after")
	if sterling:
		var pass_name := "sterling_fix_" if sterling_fix else "sterling_rework_"
		_folder = "res://.dream-loop/goal_overhaul/" + pass_name + ("before" if before else "after")
	if before and not sterling and DirAccess.dir_exists_absolute(_folder):
		printerr("Refusing to overwrite baseline: ", _folder)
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
	campaign.wallet_cents = 150

	var prior: Variant
	if assay_only and not sterling:
		prior = JSON.parse_string(FileAccess.get_file_as_string(_folder.path_join("capture.json")))
		if not prior is Array or prior.size() != 9:
			printerr("Assay-only capture requires the existing nine-shot manifest.")
			quit(1)
			return
	var assay := await _open("interiors/bcw_assay_office")
	if assay == null:
		quit(1)
		return
	var actor := assay.get_node("ArthurSterling") as TownNpcActor
	var ap := actor.animation_player
	ap.speed_scale = 0.0
	_pose(ap, &"idle_prop", 0.35)
	if sterling and before and not sterling_fix:
		_folder = _folder.path_join("matched")
		DirAccess.make_dir_recursive_absolute(_folder)
	await _shot("01_bcw_walls_and_sterling", Vector3(0.12, 1.78, 0.48), Vector3(-0.65, 1.42, 3.64), 76.0)
	var eye := Vector3(-1.37, 1.45, 2.16)
	var chest := Vector3(-1.92, 1.38, 3.59)
	await _shot("02_sterling_front_grip", eye, chest, 46.0)
	await _shot("03_sterling_back_head", Vector3(-1.66, 1.72, 4.18), Vector3(-1.92, 1.72, 3.59), 38.0)
	await _shot("03b_sterling_side_head", Vector3(-1.29, 1.73, 3.33), Vector3(-1.92, 1.72, 3.59), 39.0)
	_pose(ap, &"talk_nod", 0.35)
	await _shot("04_sterling_talk_react", eye, chest, 46.0)
	_pose(ap, &"react_tell", 0.50)
	await _shot("04b_sterling_react", eye, chest, 46.0)

	if sterling:
		await _sterling_details(actor, ap)
	elif assay_only:
		if prior.slice(0, _records.size()) != _records:
			printerr("Assay-only capture requires the existing matched nine-shot manifest.")
			quit(1)
			return
		_records.assign(prior)
	else:
		if await _open("interiors/miller_mercantile") == null:
			quit(1)
			return
		await _shot("05_miller_postal_aisle", Vector3(1.52, 1.64, 0.92), Vector3(1.61, 1.23, 2.86), 73.0)

		var town := await _open("black_creek_exterior")
		if town == null:
			quit(1)
			return
		var wagon := town.find_child("FlintWagon", true, false) as Node3D
		await _shot("06_flint_wagon_front_wheels", wagon.to_global(Vector3(0.20, 1.53, -3.90)),
			wagon.to_global(Vector3(0, 0.91, -0.55)), 54.0)
		await _shot("07_flint_wagon_rear_wheels", wagon.to_global(Vector3(-0.20, 1.44, 3.90)),
			wagon.to_global(Vector3(0, 0.89, 0.47)), 53.0)

	var manifest := FileAccess.open(_folder.path_join("sterling_capture.json" if sterling else "capture.json"), FileAccess.WRITE)
	if manifest != null and not _failed:
		manifest.store_string(JSON.stringify(_records, "\t") + "\n")
	quit(int(_failed or manifest == null))

func _sterling_details(actor: TownNpcActor, ap: AnimationPlayer) -> void:
	_pose(ap, &"idle_prop", .35)
	var head := Vector3(0, 1.735, .015)
	for angle in [0, 45, 90, 180]:
		var radians := deg_to_rad(angle)
		var offset := Vector3(-sin(radians), .035, cos(radians)) * .52
		await _shot("head_%03d" % angle, actor.to_global(head + offset), actor.to_global(head), 36.0)
	for beat in [["idle", &"idle_prop", .35], ["talk", &"talk_nod", .35], ["react", &"react_tell", .50]]:
		_pose(ap, beat[1], beat[2])
		await _shot("stance_" + beat[0], Vector3(-.25, 1.27, 3.51), Vector3(-1.92, .94, 3.59), 66.0)
		for side in ["Left", "Right"]:
			var left: bool = side == "Left"
			var y: float = {"idle": .89, "talk": 1.10, "react": 1.21}[beat[0]] if left else .89
			var hand := Vector3(.275 if left else -.28, y, .10 if left else -.02)
			# Approach the wrists from the aisle and chair side, not through the desktop.
			var offset := Vector3(.64, .15, .10) if left else Vector3(-.63, .16, .17)
			await _shot("hand_%s_%s" % [side.to_lower(), beat[0]],
				actor.to_global(hand + offset), actor.to_global(hand), 44.0)

func _open(path: String) -> Node:
	if change_scene_to_file("res://scenes/town/%s.tscn" % path) != OK:
		return null
	await scene_changed
	for i in 45:
		await process_frame
	var world := current_scene
	var player := world.find_child("Player", true, false) as PlayerController
	if player == null:
		return null
	world = player.get_parent()
	(world.get_node("PSXPresentationHost") as PSXPresentationHost).apply_presentation_mode(1)
	player.set_process(false)
	player.set_physics_process(false)
	player.get_node("InteractionController").set_process(false)
	for path_to_hide in ["DawnWalkThoughts", "TransitionLayer/FadeRect"]:
		var overlay := world.get_node_or_null(path_to_hide)
		if overlay != null:
			overlay.hide()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_camera = player.camera
	return world

func _pose(ap: AnimationPlayer, clip: StringName, fraction: float) -> void:
	ap.play(clip, 0.0)
	ap.seek(ap.get_animation(clip).length * fraction, true)

func _shot(id: String, eye: Vector3, target: Vector3, fov: float) -> void:
	_camera.make_current()
	_camera.global_position = eye
	_camera.look_at(target)
	_camera.fov = fov
	_camera.reset_physics_interpolation()
	for i in 18:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := _folder.path_join(id + ".png")
	var ok := image.get_size() == SIZE and image.save_png(path) == OK
	_failed = _failed or not ok
	print("  %s: %s (%s)" % ["PASS" if ok else "FAIL", path, image.get_size()])
	_records.append({"frame": id, "eye": str(eye), "look": str(target), "fov": fov})
