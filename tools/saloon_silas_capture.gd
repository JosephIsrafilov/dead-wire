extends SceneTree
## Repeatable windowed Copper Mule frames through the production PSX presentation.
##   godot --path . --script tools/saloon_silas_capture.gd -- --before
##   godot --path . --script tools/saloon_silas_capture.gd -- --after
## Before is an immutable accepted baseline, never replaced by current NPC frames.
## --after --baseline records the current NPC into an immutable phase-specific folder.
## --after captures the NPC, dialogue and bar; --motion adds 12 samples per clip.

const SCENE := preload("res://scenes/town/interiors/copper_mule_saloon.tscn")
const OUTPUT := "res://.dream-loop/saloon_silas"
const SHOTS := [
	["01_saloon_entry_wide", Vector3(0, 1.65, -4.6), Vector3(2.1, 1.45, 4.58), "ru"],
	["02_bar_approach_silas", Vector3(1.85, 1.62, 2.35), Vector3(1.90, 1.38, 4.58), "ru"],
	["03_silas_closeup_bust", Vector3(1.45, 1.56, 3.05), Vector3(1.90, 1.42, 4.58), "ru"],
	["03b_silas_portrait_check", Vector3(0.97, 1.70, 3.88), Vector3(1.90, 1.66, 4.58), "ru"],
	["04_dialogue_living_cinema_ru", Vector3(1.45, 1.56, 3.05), Vector3(1.90, 1.42, 4.58), "ru"],
	["05_dialogue_living_cinema_en", Vector3(1.45, 1.56, 3.05), Vector3(1.90, 1.42, 4.58), "en"],
	["06_bar_drink_served", Vector3(1.55, 1.42, 2.90), Vector3(1.95, 1.15, 3.80), "ru"],
]

var _output_dir := ""

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("saloon_silas_capture requires a real window (not --headless).")
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	if args.has("--before") == args.has("--after"):
		printerr("Choose exactly one capture stage: --before or --after.")
		quit(2)
		return
	var stage := "before" if args.has("--before") else "after"
	if stage == "before" and FileAccess.file_exists(OUTPUT.path_join("before/capture.json")):
		printerr("Accepted BEFORE evidence is immutable; use --after for the current scene.")
		quit(2)
		return
	_output_dir = OUTPUT.path_join(stage)
	if args.has("--baseline"):
		if stage != "after" or args.has("--motion"):
			printerr("Use --after --baseline without --motion for the Phase 1.6 baseline.")
			quit(2)
			return
		_output_dir = OUTPUT.path_join("phase1_6_before")
		if FileAccess.file_exists(_output_dir.path_join("capture.json")):
			printerr("The Phase 1.6 baseline is immutable.")
			quit(2)
			return
		stage = "phase1_6_before"
	var directory_error := DirAccess.make_dir_recursive_absolute(_output_dir)
	if directory_error != OK:
		printerr("Cannot create capture directory: %s" % error_string(directory_error))
		quit(1)
		return
	# Do not change saved settings or write/reset the owner's campaign save.
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1920, 1080)
	GameLocale.lock_language_for_test("ru")
	var campaign := root.get_node_or_null("CampaignState") as CampaignStateStore
	if campaign != null:
		campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
		campaign.wallet_cents = 450
	var saloon := SCENE.instantiate() as Node3D
	root.add_child(saloon)
	for _i in 12:
		await process_frame
	var player := saloon.get_node("Player") as PlayerController
	player.set_process(false)
	player.set_physics_process(false)
	player.set_process_input(false)
	player.set_process_unhandled_input(false)
	var interaction := player.get_node_or_null("InteractionController")
	if interaction != null:
		interaction.set_process(false)
	# Focus loss must not freeze this unattended evidence tool or show a pause UI.
	# This is capture-only; the production focus/cursor contract is not modified.
	for child in saloon.get_children():
		if child is PauseMenu:
			saloon.set("_pause_menu", null)
			child.free()
	paused = false
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	var presentation := saloon.get_node("PSXPresentationHost") as PSXPresentationHost
	presentation.apply_presentation_mode(1)
	var records: Array[Dictionary] = []
	var camera := Camera3D.new()
	camera.name = "SilasEvidenceCamera"
	camera.fov = 65.0
	saloon.add_child(camera)
	var actor := saloon.get_node_or_null("SilasVance") as PSXNpcActor
	var dialogue := saloon.get_node("LivingCinemaDirector") as LivingCinemaDirector
	var fx := saloon.get_node("SaloonIntoxicationFx") as SaloonIntoxicationFx
	fx.set_capture_mode()
	dialogue.set_process(false)
	dialogue.set_process_unhandled_input(false)
	var knowledge := root.get_node("KnowledgeState") as KnowledgeStateStore
	var shots := SHOTS.duplicate()
	if stage == "after":
		shots.insert(5, ["04b_dialogue_dramatic_ru", SHOTS[4][1], SHOTS[4][2], "ru"])
		shots.insert(7, ["06b_bar_menu_ru", SHOTS[4][1], SHOTS[4][2], "ru"])
	for shot: Array in shots:
		var shot_id := str(shot[0])
		var is_dialogue_shot := int(shot_id.substr(0, 2)) >= 4
		if stage == "phase1_6_before" and is_dialogue_shot:
			continue
		GameLocale.lock_language_for_test(str(shot[3]))
		saloon.call("refresh_locale")
		camera.global_position = shot[1]
		var target: Vector3 = shot[2]
		if stage == "after" and is_dialogue_shot and shot_id != "06_bar_drink_served":
			target = actor.get_dialogue_focus_point()
		camera.look_at(target, Vector3.UP)
		if actor != null:
			actor.animation_player.speed_scale = 1.0
			actor.player_camera = camera
			if shot_id == "03b_silas_portrait_check":
				actor.set_look_target_override(actor.to_global(Vector3(0, 1.72, 2)))
				camera.fov = 45.0
			else:
				actor.clear_look_target_override()
				camera.fov = 65.0
			actor.play_cue(&"idle_prop")
		if stage == "after" and is_dialogue_shot:
			camera.fov = 57.0
			match shot_id:
				"04_dialogue_living_cinema_ru":
					knowledge.learn(&"committed_watcher_core_hook")
					if not dialogue.start_dialogue(actor, actor.get("dialogue_graph") as DialogueGraphData, true):
						printerr("Unable to stage the WATCHER dialogue.")
						quit(1)
						return
				"04b_dialogue_dramatic_ru":
					dialogue.jump_to_node_for_capture(&"mj_1")
				"05_dialogue_living_cinema_en":
					dialogue.jump_to_node_for_capture(&"greet_watcher")
				"06b_bar_menu_ru":
					dialogue.jump_to_node_for_capture(&"bar_menu")
				"06_bar_drink_served":
					camera.fov = 65.0
					if not dialogue.select_choice_index(3) or dialogue.get_current_node_id() != &"drink_bourbon_served":
						printerr("Bourbon was not served by the live menu.")
						quit(1)
						return
			dialogue.skip_to_ready()
			actor.set_look_target_override(camera.global_position)
			if shot_id == "04b_dialogue_dramatic_ru":
				var animation := actor.animation_player
				animation.stop()
				animation.play(&"react_tell", 0.0)
				animation.advance(0.0)
				animation.seek(0.75, true)
				animation.speed_scale = 0.0
		camera.make_current()
		if stage == "after" and shot_id == "06_bar_drink_served":
			await create_timer(1.27).timeout
		elif stage == "after" and is_dialogue_shot:
			await create_timer(0.27).timeout
		else:
			for _i in 12:
				await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var filename := shot_id + ".png"
		var error := image.save_png(_output_dir.path_join(filename))
		if error != OK or image.is_empty():
			printerr("Capture failed: %s (%s)" % [filename, error_string(error)])
			GameLocale.clear_test_override()
			quit(1)
			return
		records.append({
			"file": filename,
			"eye": var_to_str(camera.global_position),
			"target": var_to_str(target),
			"fov": camera.fov,
			"locale": GameLocale.current(),
			"width": image.get_width(),
			"height": image.get_height(),
		})
		print("SHOT %s/%s err=%d" % [_output_dir, filename, error])
	dialogue.end_dialogue(true)
	knowledge.reset_for_new_game()
	if args.has("--motion") and actor != null:
		var bar := saloon.get_node("SaloonBarService") as SaloonBarService
		if bar.get_served_drink() != null:
			bar.handle_action(&"sip_served_drink", null)
			bar.get_served_drink().hide()
		var motion_dir := OUTPUT.path_join("motion")
		DirAccess.make_dir_recursive_absolute(motion_dir)
		camera.global_position = SHOTS[2][1]
		camera.look_at(SHOTS[2][2], Vector3.UP)
		camera.fov = 65.0
		actor.clear_look_target_override()
		for cue in PSXNpcActor.CLIPS:
			var animation := actor.animation_player
			animation.stop()
			animation.play(cue, 0.0)
			animation.advance(0.0)
			var duration := animation.get_animation(cue).length
			if cue == &"pour_serve":
				if bar.handle_action(&"order_bourbon", null) != &"drink_bourbon_served":
					printerr("Unable to stage the animated drink handoff.")
					quit(1)
					return
			for frame in 12:
				if cue == &"pour_serve":
					await create_timer(duration / 12.0).timeout
				else:
					animation.seek(duration * float(frame) / 12.0, true)
				await RenderingServer.frame_post_draw
				var motion_error := root.get_texture().get_image().save_png(
					motion_dir.path_join("%s_%02d.png" % [cue, frame]))
				if motion_error != OK:
					printerr("Motion frame save failed.")
					quit(1)
					return
	var manifest := FileAccess.open(_output_dir.path_join("capture.json"), FileAccess.WRITE)
	if manifest == null:
		printerr("Cannot write capture manifest.")
		quit(1)
		return
	manifest.store_string(JSON.stringify({
		"stage": stage,
		"presentation_mode": 1,
		"preset": "SALOON_WARM",
		"staging": "Day 1 dialogue and bar service" if stage == "after" else "Phase 1 NPC idle",
		"shots": records,
	}, "\t") + "\n")
	manifest.close()
	GameLocale.clear_test_override()
	print("CAPTURE PASS: %d windowed frames (%s)" % [records.size(), stage])
	quit(0)
