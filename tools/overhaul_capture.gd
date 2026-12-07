extends SceneTree
## Render through the production camera and PSX host; never replace the Phase 0 baseline.

const FOUNDATION := preload("res://tools/world_foundation_capture.gd")
const BASE := "res://.dream-loop/goal_overhaul/"
const SIZE := Vector2i(1920, 1080)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var before := args == PackedStringArray(["--before"])
	if DisplayServer.get_name() == "headless" or not (before or args == PackedStringArray(["--after"]) or
			args == PackedStringArray(["--after","--assay"])):
		printerr("Use a window and -- --before, -- --after, or -- --after --assay.")
		quit(2)
		return
	var output := BASE.path_join("before" if before else "after")
	if before and DirAccess.dir_exists_absolute(output):
		printerr("Refusing to overwrite the Phase 0 baseline: ", output)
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
		["miller", "miller_mercantile", FOUNDATION.MERCANTILE + [
			["04_miller_front_stove_sacks", Vector3(0.22, 1.66, -1.18), Vector3(2.36, 1.21, -4.69), 71.0],
			["05_miller_scales_and_till", Vector3(-0.93, 1.58, -0.48), Vector3(-2.43, 1.23, 0.36), 57.0]]],
		["assay", "bcw_assay_office", FOUNDATION.ASSAY + [
			["04_assay_front_windows", Vector3(-0.43, 1.68, 3.44), Vector3(0.40, 1.75, -4.50), 71.0],
			["07_assay_hall_safe", Vector3(1.00, 1.46, 1.52), Vector3(2.73, 0.72, 2.91), 46.0]]],
		["chronicle", "chronicle_print_shop", FOUNDATION.CHRONICLE + [
			["04_chronicle_doorway", Vector3(0.04, 1.65, -4.10), Vector3(-1.02, 1.23, 0.66), 73.0],
			["05_chronicle_front_windows", Vector3(0.37, 1.65, 2.64), Vector3(0.48, 1.75, -4.31), 68.0]]],
		["clinic", "crane_clinic", FOUNDATION.CLINIC.slice(0, 2) + [
			["06_clinic_doorway", Vector3(0.03, 1.66, -3.81), Vector3(-0.50, 1.08, 0.69), 76.0]]],
	]
	var assay := "--assay" in args
	if not before:
		jobs = jobs.slice(1, 2) if assay else jobs.slice(0, 1)
	var records: Array[Dictionary] = []
	for job in jobs:
		var folder: String = output.path_join(job[0])
		var scene: String = "res://scenes/town/interiors/%s.tscn" % job[1]
		if DirAccess.make_dir_recursive_absolute(folder) != OK or change_scene_to_file(scene) != OK:
			quit(1)
			return
		await scene_changed
		var world := current_scene
		for i in 45:
			await process_frame
		var player := world.get_node("Player") as PlayerController
		(world.get_node("PSXPresentationHost") as PSXPresentationHost).apply_presentation_mode(1)
		player.set_process(false)
		player.set_physics_process(false)
		player.get_node("InteractionController").set_process(false)
		for path in ["DawnWalkThoughts", "TransitionLayer/FadeRect"]:
			var overlay := world.get_node_or_null(path)
			if overlay != null:
				overlay.hide()
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
		for shot in job[2]:
			var camera := player.camera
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
			if image.get_size() != SIZE or image.save_png(path) != OK:
				printerr("Could not save 1920x1080 frame: ", path)
				quit(1)
				return
			print("  PASS: ", path)
			records.append({"group": job[0], "frame": shot[0], "eye": str(shot[1]),
				"look": str(shot[2]), "fov": shot[3]})
		if not before and not await _verify_room_audio(world, "AuditorClock" if assay else "StoveFire"):
			quit(1)
			return
	var manifest := FileAccess.open(output.path_join("capture-assay.json" if assay else "capture.json"), FileAccess.WRITE)
	if manifest == null:
		quit(1)
		return
	manifest.store_string(JSON.stringify(records, "\t") + "\n")
	quit(0)

func _verify_room_audio(world: Node, local_source: String) -> bool:
	var sources := world.get_node("RoomAudio")
	for name in ["RoomTone", "WindowWind", local_source]:
		var source := sources.get_node(name) as AudioStreamPlayer3D
		if name == "AuditorClock":
			var clock_timer := sources.find_children("*", "Timer", false, false)[0] as Timer
			await clock_timer.timeout
		var start := source.get_playback_position()
		await create_timer(.065 if name == "AuditorClock" else .22).timeout
		if not source.playing or is_equal_approx(start, source.get_playback_position()):
			printerr("FAIL: positional stream did not advance: ", name)
			return false
		print("  PASS: live positional audio: ", name)
	return true
