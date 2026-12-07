extends SceneTree
## Matched, windowed production captures. The BEFORE set is never overwritten.

const OUTPUT := "res://.dream-loop/goal_overhaul/phase6_"
const OFFICE := "res://scenes/town/interiors/chapel_interior.tscn"
const SIZE := Vector2i(1920, 1080)
const SHOTS := [
	["01_chapel_nave_overview", Vector3(0,1.67,-5.16), Vector3(0.15,2.20,4.65), 76., "ru", "", 0.0],
	["02_chapel_altar_and_hymns_ru", Vector3(0.55,1.83,2.85), Vector3(1.16,1.68,5.58), 68., "ru", "", 0.0],
	["03_chapel_hymns_and_votive_en", Vector3(2.01,1.88,4.03), Vector3(2.52,1.72,5.50), 72., "en", "", 0.0],
	["04_chapel_lectern_register_note", Vector3(-1.66,1.85,3.77), Vector3(-1.72,1.08,4.46), 58., "ru", "", 0.0],
	["05_matteo_idle_and_grip", Vector3(1.67,1.42,1.93), Vector3(2.50,1.23,3.16), 47., "ru", "idle_prop", 0.29],
	["06_matteo_talk_and_grip", Vector3(1.43,1.38,2.10), Vector3(2.53,1.22,3.13), 46., "ru", "talk_nod", 0.43],
	["07_matteo_prime_count", Vector3(1.53,1.41,2.06), Vector3(2.50,1.21,3.13), 47., "ru", "react_tell", 0.48],
]

const HANDS := ["08_matteo_hands_closeup", Vector3(1.90,1.15,2.04), Vector3(2.44,1.12,3.03), 37.,
	"ru", "idle_prop", 0.29]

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
	campaign.day_index = 1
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
	var actor := office.get_node("FatherMatteo") as TownNpcActor
	var ap := actor.animation_player
	actor.set_process(false)
	var manifest: Array[Dictionary] = []
	var shots := SHOTS.duplicate()
	if not before:
		shots.append(HANDS)
	for shot in shots:
		GameLocale.lock_language_for_test(shot[4])
		office.refresh_locale()
		if shot[4] == "en":
			(office.get_node("VotiveStand") as Interactable).interact()
			office.get_node("DawnWalkThoughts").hide()
		if not shot[5].is_empty():
			var clip := StringName(shot[5])
			if not ap.has_animation(clip):
				printerr("Missing pose: ", clip)
				quit(1)
				return
			ap.play(clip, 0.0, 0.0)
			ap.seek(ap.get_animation(clip).length * shot[6], true)
			ap.advance(0.0)
		camera.global_position = shot[1]
		camera.look_at(shot[2])
		camera.fov = shot[3]
		camera.reset_physics_interpolation()
		for i in 18:
			await process_frame
		await RenderingServer.frame_post_draw
		var path := folder.path_join(shot[0] + ".png")
		var preserve: bool = not before and shot[0] == SHOTS[0][0] and FileAccess.file_exists(path)
		var image := Image.load_from_file(path) if preserve else root.get_texture().get_image()
		if image.get_size() != SIZE or (not preserve and image.save_png(path) != OK):
			printerr("Could not save 1920x1080 shot: ", path)
			quit(1)
			return
		print("  PASS: ", path, " (approved frame kept byte-for-byte)" if preserve else "")
		manifest.append({"frame": shot[0], "eye": str(shot[1]), "look": str(shot[2]), "fov": shot[3],
			"language": shot[4], "day": campaign.day_index, "psx": 1, "clip": shot[5], "fraction": shot[6]})
	if not before:
		var extra := FileAccess.open(folder.path_join("hands_capture.json"), FileAccess.WRITE)
		if extra == null:
			quit(1)
			return
		extra.store_string(JSON.stringify(manifest.pop_back(), "\t") + "\n")
	var file := FileAccess.open(folder.path_join("capture.json"), FileAccess.WRITE)
	if file == null:
		quit(1)
		return
	file.store_string(JSON.stringify(manifest, "\t") + "\n")
	quit()
