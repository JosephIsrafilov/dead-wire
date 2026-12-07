extends SceneTree

const OUT := "res://.dream-loop/goal_overhaul/p4a1_after/"
const WALL_EYE := Vector3(-1.5, 1.24, -0.85)
const WALL_TARGET := Vector3(-2.68, 1.39, -1.72)
const NEAR_EYE := Vector3(-2.29, 1.45, -1.60)
const NEAR_TARGET := Vector3(-2.77, 1.41, -1.72)
var _office: M1OfficeController
var _saved := 0
var _failed := false

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Windowed capture required")
		quit(2)
		return
	root.size = Vector2i(1920, 1080)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	campaign.reset_for_new_game()
	campaign.day_index = 2
	IntroCard.spare_next_card = true
	GameLocale.lock_language_for_test("ru")
	_office = (load("res://scenes/office/m1_office.tscn") as PackedScene).instantiate() as M1OfficeController
	root.add_child(_office)
	await _frames(6)
	_office.get_node("ShiftArrival").skip_immediately()
	_office.get_node("LampLife").set_wick_immediate(1.0)
	_office.apply_presentation_mode(1)
	_office.shift_director.set_process(false)
	var session := _office.session_controller
	session.set_process(false)
	session.scheduler.auto_process = false
	var meter := _office.get_node("StationGalvanometer") as StationGalvanometer
	var tension := _office.get_node("TensionDirector") as TensionDirector
	var drone := _office.get_node("ShepardWireDrone") as ShepardWireDrone
	for voice in drone.players:
		_verified(voice.playing, "Shepard layer remains audible after the OfficeFrame reparent")
	_freeze_camera(_office.player)
	_aim(_office.player, WALL_EYE, WALL_TARGET)
	await _shot("01b_office_after_wall")
	_aim(_office.player, NEAR_EYE, NEAR_TARGET)
	await _shot("02_galvanometer_normal_closeup")
	tension.menace = 0.70
	meter.advance(22.0)
	for i in 20:
		meter.advance(0.035)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var interaction := _office.player.get_node("InteractionController") as InteractionController
	await _frames(12)
	interaction.refresh_prompt(true)
	interaction.set_process(false)
	_verified(interaction.current_target == meter.interactable and meter.interactable.is_actionable
		and interaction.prompt_label.visible,
		"Standing ray finds the actionable rheostat")
	await _shot("03_galvanometer_red_zone")
	GameLocale.lock_language_for_test("en")
	_office.refresh_locale()
	interaction.refresh_prompt(true)
	await _shot("03b_galvanometer_red_zone_en")
	interaction.set_process(true)
	meter.interactable.interact()
	_verified(meter.potential == 1.0, "Rheostat trims via its real Interactable")
	GameLocale.lock_language_for_test("ru")
	_office.refresh_locale()
	# Same player chair and cursor reach as gameplay; target the meter on the left view.
	_office.player.set_process(true)
	_office.player.set_physics_process(true)
	_office.operator_seat.approach_duration = 0.0
	_office.operator_seat.sit_duration = 0.0
	_verified(_office.operator_seat.sit(), "Elias sits in the operator chair")
	await _frames(6)
	var seat := _office.get_node("SeatedStationController") as SeatedStationController
	seat.switch_view(SeatedStationController.View.LEFT_SIGNAL)
	await _frames(35)
	var cam := _office.player.camera
	var point := cam.unproject_position(meter.interactable.global_position + Vector3.RIGHT * 0.075)
	var dim := cam.get_viewport().get_visible_rect().size
	seat._mouse_pos = point * seat.get_viewport().get_visible_rect().size / dim
	seat._pointer_inside = true
	seat._update_mouse_raycast()
	_verified(seat._hovered_target == meter.interactable, "Seated left view can raycast the instrument")
	seat.switch_view(SeatedStationController.View.DESK)
	_office.load_scenario_by_index(_office.get_scenario_list().size() - 1)
	session.transcript_paper.set_process(false)
	_verified(session.start_transmission(), "Actual hook signal starts")
	var remaining := session.scheduler.get_total_duration_seconds() + 4.0
	while remaining > 0.0:
		session.scheduler.advance_time(0.025)
		session.transcript_paper.advance_paper(0.025)
		remaining -= 0.025
	_verified(session.transcript_paper.get_display_text().contains("DN LINE 4 HEARD"), "WriterRig reaches HEARD")
	_verified(not _office.window_observation.is_active, "Window is empty during the hook")
	await _frames(20)
	await _shot("04_night2_desk_dead_heard")
	session.transcript_paper.get_interactable().interact()
	if _office.document_viewer.is_open():
		await _frames(25)
		await _shot("04b_night2_form19_heard")
		_office.document_viewer.close_document()
	else:
		_verified(false, "The finished HEARD copy opens the Form 19 viewer")
	var station := _office.get_parent().get_parent()
	station.queue_free()
	await _frames(8)
	campaign.day_index = 1
	campaign.complete_sleep_to_day(null, null, "")
	var room := (load("res://scenes/town/interiors/boarding_house_room.tscn") as PackedScene) \
		.instantiate() as BoardingHouseRoomController
	root.add_child(room)
	current_scene = room
	await create_timer(0.9).timeout
	var bed := room.room_builder.get_room_interactable(&"bed")
	_freeze_camera(room.player)
	var anchor := room.room_builder.global_position
	_aim(room.player, anchor + Vector3(0.67, 1.56, 0.0), bed.global_position)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await _frames(12)
	interaction = room.player.get_node("InteractionController") as InteractionController
	interaction.refresh_prompt(true)
	interaction.set_process(false)
	_verified(interaction.current_target == bed and interaction.prompt_label.visible,
		"Room 4 bed is in the real standing ray and displays the prompt")
	await _shot("05_boarding_room_night2_prompt")
	# Run the real bed action and watch it enter the office without touching the owner's save.
	_verified(room.begin_next_night_watch(""), "The windowed bedtime fade starts")
	await _frames(75)
	await _shot("06_night2_title_card")
	await scene_changed
	await _frames(8)
	_verified(campaign.day_index == 2 and campaign.phase == CampaignStateStore.PHASE_NIGHT,
		"The windowed transition entered Night 2")
	GameLocale.clear_test_override()
	print("CAPTURE: ", _saved, " frames")
	quit(int(_failed or _saved != 8))

func _freeze_camera(player: PlayerController) -> void:
	player.set_process(false)
	player.set_physics_process(false)
	player.set_process_input(false)

func _aim(player: PlayerController, eye: Vector3, target: Vector3) -> void:
	player.camera.global_position = eye
	player.camera.look_at(target)
	player.camera.reset_physics_interpolation()

func _frames(count: int) -> void:
	for i in count:
		await process_frame

func _shot(name: String) -> void:
	await _frames(10)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img == null or img.get_size() != Vector2i(1920, 1080) or img.save_png(OUT + name + ".png") != OK:
		_verified(false, "Could not save " + name)
		return
	_saved += 1
	print("SHOT: ", name)

func _verified(ok: bool, message: String) -> void:
	_failed = _failed or not ok
	print("%s: %s" % ["PASS" if ok else "FAIL", message])
