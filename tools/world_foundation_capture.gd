extends SceneTree
## Fixed cameras for the foundation baseline and subsequent matched captures.

const BASE := "res://.dream-loop/goal_world_foundation/"
const SIZE := Vector2i(1920, 1080)
const SALOON := "res://scenes/town/interiors/copper_mule_saloon.tscn"
const TOWN := "res://scenes/town/black_creek_exterior.tscn"
const HALL := [
	["01_silver_spur", Vector3(2.62, 1.65, 2.38), Vector3(4.18, 1.40, 3.75), 52.0],
	["02_chuck_a_luck", Vector3(-2.00, 1.64, 0.25), Vector3(-3.58, 1.13, -0.89), 52.0],
	["03_gaming_alcove", Vector3(-1.40, 1.71, 1.81), Vector3(-5.10, 1.78, 1.06), 65.0],
	["04_music_corner", Vector3(-2.02, 1.67, 3.79), Vector3(-2.45, 1.09, 5.65), 60.0],
	["05_batwing_threshold", Vector3(0.0, 1.62, -3.91), Vector3(0.0, 1.24, -6.51), 63.0],
]
const FACADE := [
	["06_saloon_day", Vector3(-4.78, 1.74, 23.9), Vector3(-2.0, 2.40, 33.7), 66.0],
	["07_saloon_dusk", Vector3(-4.78, 1.74, 23.9), Vector3(-2.0, 2.40, 33.7), 66.0],
]
const STREET := [
	["01_main_street", Vector3(-32.8, 2.64, 23.22), Vector3(21.0, 2.0, 21.6), 69.0],
	["02_north_thresholds", Vector3(-0.50, 1.8, 22.65), Vector3(0.0, 2.02, 9.94), 86.0],
	["03_south_thresholds", Vector3(-1.08, 1.82, 17.0), Vector3(-1.63, 2.13, 35.1), 91.0],
	["04_mj_drain_and_creek", Vector3(37.5, 7.24, -17.0), Vector3(32.65, -0.20, -26.2), 77.0],
	["05_main_street_dusk", Vector3(-32.8, 2.64, 23.22), Vector3(21.0, 2.0, 21.6), 69.0],
]
const MERCANTILE := [
	["01_miller_general_store", Vector3(0.05, 1.73, -4.10), Vector3(-1.42, 1.42, 1.0), 74.0],
	["02_miller_us_post_office", Vector3(0.86, 1.68, -1.94), Vector3(2.65, 1.50, 1.45), 63.0],
	["03_miller_oil_and_ledger", Vector3(-0.78, 1.83, -2.52), Vector3(-2.21, 1.05, -0.64), 66.0],
]
const ASSAY := [
	["04_assay_company_office", Vector3(0.03, 1.73, -4.05), Vector3(0.85, 1.38, 1.26), 76.0],
	["05_assay_balance_and_samples", Vector3(-0.62, 1.75, -0.76), Vector3(-2.44, 1.26, 0.49), 68.0],
	["06_assay_paymaster_and_auditor", Vector3(1.03, 1.66, 1.25), Vector3(2.43, 1.02, 3.14), 60.0],
]
const CHRONICLE := [
	["01_chronicle_workroom", Vector3(0.05,1.74,-3.54), Vector3(-0.49,1.46,0.79), 76.0],
	["02_chronicle_press_and_board", Vector3(0.21,1.59,-1.42), Vector3(-1.62,0.91,0.56), 59.0],
	["03_chronicle_type_cases_and_proofs", Vector3(0.77,1.70,1.12), Vector3(-1.70,1.57,2.51), 71.0],
]
const CLINIC := [
	["04_clinic_couch_and_shutters", Vector3(1.55,1.68,1.03), Vector3(-1.47,0.99,-1.64), 77.0],
	["05_clinic_apothecary_and_casebook", Vector3(0.10,1.73,-1.71), Vector3(-0.37,1.17,2.62), 74.0],
	["06_clinic_1885_medical_casebook", Vector3(0.85,1.69,0.74), Vector3(1.57,0.97,2.23), 60.0, "CraneCasebook1885"],
]
const CAST := [
	["matteo", "res://scenes/town/interiors/chapel_interior.tscn", "FatherMatteo", Vector3(-0.59,0,-0.81)],
	["jed", TOWN, "BlackCreekDepotCast/JedMercer", Vector3(0.45,0,0.89)],
	["hank", TOWN, "BlackCreekDepotCast/HankMiller", Vector3(0.85,0,0.48)],
	["sterling", "res://scenes/town/interiors/bcw_assay_office.tscn", "ArthurSterling", Vector3(-0.14,0,-1.0)],
]
var _before := false
var _failed := false

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless" or not ("--before" in args or "--after" in args):
		printerr("Use a window and -- --before|--after [--saloon|--street|--commerce|--archive|--cast].")
		quit(2)
		return
	_before = "--before" in args
	if "--cast" in args and not _before:
		await _capture_cast()
		quit(int(_failed))
		return
	var commerce := "--commerce" in args
	var archive := "--archive" in args
	var saloon := not archive and not commerce and "--street" not in args
	var street := not archive and not commerce and "--saloon" not in args
	var label := "before" if _before else "after"
	for group in ["saloon", "street", "commerce", "archive"]:
		if (group == "saloon" and not saloon) or (group == "street" and not street) \
				or (group == "commerce" and not commerce) \
				or (group == "archive" and not archive):
			continue
		var folder := BASE.path_join(label).path_join(group)
		if _before and FileAccess.file_exists(folder.path_join("capture.json")):
			printerr("Baseline already exists: ", folder)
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
	var jobs := []
	if saloon:
		jobs.append(["saloon", SALOON, HALL])
		jobs.append(["saloon", TOWN, FACADE])
	if street:
		jobs.append(["street", TOWN, STREET])
	if commerce:
		campaign.wallet_cents = 150
		jobs.append(["commerce", "res://scenes/town/interiors/miller_mercantile.tscn", MERCANTILE])
		jobs.append(["commerce", "res://scenes/town/interiors/bcw_assay_office.tscn", ASSAY])
	if archive:
		jobs.append(["archive", "res://scenes/town/interiors/chronicle_print_shop.tscn", CHRONICLE])
		if "--chronicle-only" not in args:
			jobs.append(["archive", "res://scenes/town/interiors/crane_clinic.tscn", CLINIC])
	var records := {"saloon": [], "street": [], "commerce": [], "archive": []}
	for job in jobs:
		if change_scene_to_file(job[1]) != OK:
			quit(1)
			return
		await scene_changed
		var world := current_scene
		for i in 45:
			await process_frame
		if world.get_node_or_null("Player") == null:
			world = current_scene.find_child("Player", true, false).get_parent()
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
			if world is BlackCreekExteriorController and "dusk" in shot[0]:
				world.time_of_day.apply_preset(TownTimeOfDay.PRESET_DUSK, world.builder)
			var folder := BASE.path_join(label).path_join(job[0])
			if shot.size() == 5:
				world.get_node(shot[4]).interact()
				await create_timer(0.65).timeout
			await _shot(player.camera, folder, shot)
			records[job[0]].append({"frame": shot[0], "eye": str(shot[1]), "look": str(shot[2]), "fov": shot[3]})
	for group in records:
		if _failed or records[group].is_empty():
			continue
		var manifest := BASE.path_join(label).path_join(group).path_join("capture.json")
		var file := FileAccess.open(manifest, FileAccess.WRITE)
		if file == null:
			_failed = true
		else:
			file.store_string(JSON.stringify(records[group], "\t") + "\n")
	quit(int(_failed))

func _capture_cast() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = SIZE
	GameLocale.lock_language_for_test("ru")
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	campaign.reset_for_new_game()
	campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
	var portraits := BASE + "after/cast_portraits"
	var motion := BASE + "after/cast_motion"
	if DirAccess.make_dir_recursive_absolute(portraits) != OK or DirAccess.make_dir_recursive_absolute(motion) != OK:
		_failed = true
		return
	var n := 0
	for job in CAST:
		if change_scene_to_file(job[1]) != OK:
			_failed = true
			return
		await scene_changed
		var world := current_scene
		for i in 42:
			await process_frame
		if world.get_node_or_null("Player") == null:
			world = current_scene.find_child("Player", true, false).get_parent()
		var actor := world.get_node_or_null(job[2]) as TownNpcActor
		if actor == null or actor.animation_player == null:
			_failed = true
			return
		var player := world.get_node("Player") as PlayerController
		player.set_process(false)
		player.set_physics_process(false)
		player.get_node("InteractionController").set_process(false)
		(world.get_node("PSXPresentationHost") as PSXPresentationHost).apply_presentation_mode(1)
		for path in ["DawnWalkThoughts", "TransitionLayer/FadeRect"]:
			var node := world.get_node_or_null(path)
			if node != null:
				node.hide()
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
		var p := actor.global_position
		var dir: Vector3 = job[3]
		var portrait_eye := p + dir * 1.21 + Vector3.UP * actor.eye_height * 0.98
		var wide_eye := p + dir * (2.07 if job[0] == "sterling" else 2.56) + Vector3.UP * 1.25
		var portrait_look := p + Vector3.UP * (actor.eye_height - 0.15)
		var wide_look := p + Vector3.UP * (0.99 if job[0] == "sterling" else 0.93)
		actor.set_look_target_override(portrait_eye)
		var ap := actor.animation_player
		ap.play(&"idle_prop", 0.0)
		ap.seek(0.24, true)
		ap.speed_scale = 0.0
		await _shot(player.camera, portraits, ["%02d_%s_full_figure" % [n * 2 + 1,job[0]],wide_eye,wide_look,59.0])
		await _shot(player.camera, portraits, ["%02d_%s_face" % [n * 2 + 2,job[0]],portrait_eye,portrait_look,38.0])
		var i := 0
		for state in [&"idle_prop", &"talk_nod", &"react_tell"]:
			if not ap.has_animation(state):
				_failed = true
				return
			ap.play(state, 0.0)
			var time := ap.get_animation(state).length * (0.50 if state == &"react_tell" else 0.35)
			ap.seek(time, true)
			await _shot(player.camera, motion, ["%02d_%s_%s" % [n * 3 + i + 1,job[0],state],
				p + dir * 1.72 + Vector3.UP * 1.25, p + Vector3.UP * 1.18, 51.0])
			i += 1
		n += 1

func _shot(camera: Camera3D, folder: String, shot: Array) -> void:
	camera.make_current()
	camera.global_position = shot[1]
	camera.look_at(shot[2])
	camera.fov = shot[3]
	camera.reset_physics_interpolation()
	for i in 18:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := folder.path_join(shot[0] + ".png")
	var ok := image.get_size() == SIZE and image.save_png(path) == OK
	_failed = _failed or not ok
	print("  %s: %s (%s)" % ["PASS" if ok else "FAIL", path, image.get_size()])
