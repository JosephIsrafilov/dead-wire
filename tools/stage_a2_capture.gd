extends SceneTree

var _office: M1OfficeController
var _out: String

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(2)
		return
	_out = "res://.dream-loop/stage_a2/" + ("before" if "--before" in OS.get_cmdline_user_args() else "after")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	root.size = Vector2i(1920, 1080)
	IntroCard.spare_next_card = true
	GameLocale.lock_language_for_test("ru")
	_office = load("res://scenes/office/m1_office.tscn").instantiate() as M1OfficeController
	root.add_child(_office)
	for frame in 8:
		await process_frame
	_office.get_node("ShiftArrival").skip_immediately()
	_office.get_node("HankPrologueBriefing")._finish()
	_office.apply_presentation_mode(1)
	var lamp := _office.get_node("LampLife") as LampLife
	lamp.set_wick_immediate(1.0)
	var player := _office.player
	player.set_process(false)
	player.set_physics_process(false)
	var ok := await _shot("01_operator_desk", Vector3(-1.5, 1.24, -1.11), Vector3(-1.54, 0.84, -1.94), 69.0)
	ok = await _shot("02_instruments", Vector3(-1.68, 1.39, -1.18), Vector3(-1.48, 0.76, -1.88), 55.0) and ok
	if "--before" not in OS.get_cmdline_user_args():
		ok = await _seated_check() and ok
	_office.queue_free()
	for frame in 4:
		await process_frame
	quit(int(not ok))

func _shot(stem: String, eye: Vector3, target: Vector3, fov: float) -> bool:
	var camera := _office.player.camera
	camera.fov = fov
	camera.global_position = eye
	camera.look_at(target)
	camera.reset_physics_interpolation()
	for frame in 24:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var ok := image.get_size() == Vector2i(1920, 1080) and image.save_png(_out.path_join(stem + ".png")) == OK
	print("%s: %s (%s)" % ["SHOT" if ok else "FAIL", stem, image.get_size()])
	return ok

func _seated_check() -> bool:
	var board := _office.get_node("TrackBlockBoard") as TrackBlockBoard
	var station := _office.get_node("SeatedStationController") as SeatedStationController
	var player := _office.player
	_office.operator_seat.sit_duration = 0.0
	_office.operator_seat.approach_duration = 0.0
	_office.operator_seat.sit()
	player.reset_physics_interpolation()
	await physics_frame
	await physics_frame
	await process_frame
	player.head.position = player.head_rest_position
	player._update_camera_pose()
	var camera := player.camera
	var chair := _office.get_node("Chair") as Node3D
	var desk_eye := chair.global_position + Vector3.UP * _office.operator_seat.seat_eye_height
	var pitch := deg_to_rad(float(SeatedStationController.VIEW_PARAMS[SeatedStationController.View.DESK].pitch))
	var desk_target := desk_eye + Vector3(0, sin(pitch), -cos(pitch))
	var desk_fov := float(SeatedStationController.VIEW_PARAMS[SeatedStationController.View.DESK].fov)
	station.set_process(false)
	var ok := await _shot("03_seated_view_ru", desk_eye, desk_target, desk_fov)
	for lane in board.pin_targets.size():
		var pin := board.pin_targets[lane]
		var view_pos := camera.unproject_position(pin.global_position)
		var vp := camera.get_viewport()
		var motion := InputEventMouseMotion.new()
		motion.position = view_pos
		motion.global_position = view_pos
		vp.push_input(motion, true)
		await process_frame
		await process_frame
		var edge := InputEventMouseButton.new()
		edge.button_index = MOUSE_BUTTON_LEFT
		edge.position = view_pos
		edge.global_position = view_pos
		edge.pressed = true
		vp.push_input(edge, true)
		await process_frame
		edge = edge.duplicate() as InputEventMouseButton
		edge.pressed = false
		vp.push_input(edge, true)
		await process_frame
		var toggled := board.is_marked_occupied(lane)
		print("%s: The production DESK cursor moves peg %d at %s (hover: %s)" % [
			"PASS" if toggled else "FAIL", lane + 1, view_pos, station._hovered_target])
		ok = ok and toggled
	await create_timer(0.35).timeout
	GameLocale.lock_language_for_test("en")
	_office.refresh_locale()
	ok = await _shot("04_block_board_en", Vector3(-1.97, 1.26, -1.42), board.global_position, 49.0) and ok
	var plate := board.get_node("KeyCodePlate") as Node3D
	ok = await _shot("05_key_codes_en", Vector3(-1.15, 1.08, -1.36), plate.global_position, 43.0) and ok
	return ok
