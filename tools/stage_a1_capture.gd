extends SceneTree

const OUT := "res://.dream-loop/stage_a1/"
var _office: M1OfficeController
var _folder: String
var _saved := 0
var _verified := true

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(2)
		return
	_folder = OUT + ("before" if "--before" in OS.get_cmdline_user_args() else "after")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_folder))
	root.size = Vector2i(1920, 1080)
	GameLocale.lock_language_for_test("ru")
	IntroCard.spare_next_card = true
	_office = load("res://scenes/office/m1_office.tscn").instantiate() as M1OfficeController
	root.add_child(_office)
	for i in 8:
		await process_frame
	_office.get_node("ShiftArrival").skip_immediately()
	_office.get_node("HankPrologueBriefing")._finish()
	_office.apply_presentation_mode(1)
	_office.shift_director.set_process(false)
	_office.shift_director._slot_index = _office.get_scenario_list().size() - 1
	_office.shift_director._phase = ShiftDirector.Phase.AWAITING_ROUTE
	var session := _office.session_controller
	_office.load_scenario_by_index(_office.get_scenario_list().size() - 1)
	session.transcript_paper.set_transcript_text(_office.scenario_3.transmission_data.written_transcript)
	session.transcript_paper.reveal_transcript()
	session._state = TelegraphSessionController.State.VERIFYING
	var lamp := _office.get_node("LampLife") as LampLife
	var player := _office.player
	player.set_process(false)
	player.set_physics_process(false)
	player.set_process_input(false)
	var camera := player.camera
	camera.fov = 67.0
	lamp.set_wick_immediate(1.0)
	_aim(camera, Vector3(-1.49, 1.24, -0.90), Vector3(-1.52, 1.13, -2.36))
	await _shot("01_desk_wick_high")
	lamp.set_wick_immediate(0.29)
	await _shot("02_desk_and_window_wick_low")
	if _folder.ends_with("after"):
		var paper := session.transcript_paper.get_interactable()
		_aim(camera, Vector3(-1.12, 1.58, -1.19), paper.global_position)
		await _probe(camera, paper, OfficeSurvivalPressure.dark_copy(), "qa_dark_copy")
	lamp.set_stove_heat_for_test(0.45)
	if _folder.ends_with("after"):
		lamp.advance(0.0)
		lamp.set_process(false)
	_aim(camera, Vector3(1.03, 1.60, 0.55), Vector3(2.12, 0.90, 1.50))
	await _shot("03_stove_approach")
	if _folder.ends_with("after"):
		var stove := _office.get_node("CornerStove/StoveInteractable") as Interactable
		var coal := GameLocale.pick("Подбросить угля в печь", "Stoke the Coal Stove")
		_aim(camera, Vector3(1.1, 1.6, 1.55), Vector3(2.1, 1.1, 1.55))
		await _probe(camera, stove, coal, "qa_stove_prompt")
		await _verify_seat_route()
	quit(int(_saved != 3 or not _verified))

func _probe(camera: Camera3D, target: Interactable, expected: String, stem: String) -> void:
	var interaction := _office.player.get_node("InteractionController") as InteractionController
	var shape := target.find_children("*", "CollisionShape3D", false, false)[0] as CollisionShape3D
	var centre := shape.global_position
	var found := false
	for offset in [0.0, -0.06, 0.06, -0.11, 0.11]:
		camera.look_at(centre + Vector3(0.0, 0.02, offset))
		camera.reset_physics_interpolation()
		await physics_frame
		await physics_frame
		await process_frame
		interaction._update_target(true)
		if interaction.current_target == target:
			found = true
			break
	var ok := found and target.get_prompt() == expected
	_verified = _verified and ok
	var hit := interaction.current_target
	print("%s: Standing ray resolves %s → %s (hit %s)" % [
		"PASS" if ok else "FAIL", target.get_path(), target.get_prompt(), hit.get_path() if hit != null else "none",
	])
	if not ok:
		return
	interaction.refresh_prompt(true)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_folder.path_join(stem + ".png"))

func _verify_seat_route() -> void:
	var player := _office.player
	player.set_process(true)
	player.set_physics_process(true)
	player.set_process_input(true)
	var station := _office.get_node("SeatedStationController") as SeatedStationController
	var interaction := player.get_node("InteractionController") as InteractionController
	var sheet := _office.session_controller.transcript_paper
	var session := _office.session_controller
	var seat := _office.operator_seat
	station.activate_station()
	# A live take starts while Elias is seated, then Tab goes through Godot input.
	session._state = TelegraphSessionController.State.READY
	session.scheduler.auto_process = false
	var started := session.start_transmission()
	await _tap(KEY_TAB)
	_report(started and not interaction.cursor_mode and not player.seated_station_mode
		and sheet.is_copy_paused() and session.scheduler.is_playing(), "Tab stands; ink pauses while Morse stays live")
	await create_timer(seat.stand_duration + 0.2).timeout
	player.global_position = Vector3(-1.5, 0.0, -0.30)
	player.reset_physics_interpolation()
	player.aim_at(Vector3(-1.5, 0.84, -1.11))
	await physics_frame
	await physics_frame
	await process_frame
	interaction._update_target()
	_report(interaction.current_target == _office.get_node("Chair/Interactable"), "Standing aim hits the pushed-out chair")
	await _tap(KEY_E)
	await create_timer(seat.approach_duration + seat.sit_duration + 0.25).timeout
	_report(interaction.cursor_mode and player.seated_station_mode and not sheet.is_copy_paused(),
		"E takes the chair and the seated cursor and pen return")

func _tap(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	await process_frame

func _report(ok: bool, description: String) -> void:
	_verified = _verified and ok
	print("%s: %s" % ["PASS" if ok else "FAIL", description])

func _aim(camera: Camera3D, eye: Vector3, target: Vector3) -> void:
	camera.global_position = eye
	camera.look_at(target)
	camera.reset_physics_interpolation()

func _shot(stem: String) -> void:
	for i in 25:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image != null and image.get_size() == Vector2i(1920, 1080) \
			and image.save_png(_folder.path_join(stem + ".png")) == OK:
		_saved += 1
		print("SHOT: ", stem, " ", image.get_size())
