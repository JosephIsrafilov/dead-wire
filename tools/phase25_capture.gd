extends SceneTree

const OFFICE := preload("res://scenes/office/m1_office.tscn")
const OUT := "res://.dream-loop/phase25_onboarding_pacing/"
var office: M1OfficeController
var directory: String
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(2)
		return
	directory = OUT + ("before" if "--before" in OS.get_cmdline_user_args() else "after")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	root.size = Vector2i(1920, 1080)
	GameLocale.lock_language_for_test("ru")
	await _spawn(1)
	await _shot("01_night1_clean_desk_preshift")
	office.get_node("LampLife").set_wick_immediate(1.0)
	var seat := office.get_node("SeatedStationController") as SeatedStationController
	var session := office.session_controller
	var director := office.shift_director
	director.open_line()
	director._slot_index = 0
	director._phase = ShiftDirector.Phase.AWAITING_ROUTE
	session._state = TelegraphSessionController.State.AWAITING_ROUTE
	office.routing_board.set_awaiting_route(true)
	seat.switch_view(SeatedStationController.View.LEFT_SIGNAL)
	await _shot("02_night1_slot0_route_hint", office.routing_board.get_node("ClearStopInteractable"))
	director._slot_index = 1
	office.load_scenario_by_index(1)
	session.transcript_paper.set_transcript_text(office.get_scenario_list()[1].transmission_data.written_transcript)
	session.transcript_paper.reveal_transcript()
	session._state = TelegraphSessionController.State.AWAITING_ROUTE
	office.routing_board.set_awaiting_route(true)
	seat.switch_view(SeatedStationController.View.DESK)
	await _shot("03_night1_slot1_freight71")
	office.get_parent().get_parent().queue_free()
	await process_frame
	await _spawn(2)
	office.get_node("LampLife").set_wick_immediate(1.0)
	await _shot("04_night2_full_desk")
	office.get_parent().get_parent().queue_free()
	await process_frame
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	campaign.reset_for_new_game()
	campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
	var town := (load("res://scenes/town/black_creek_exterior.tscn") as PackedScene).instantiate() \
		as BlackCreekExteriorController
	root.add_child(town)
	await process_frame
	town.player.set_process(false)
	town.player.set_physics_process(false)
	town.player.camera.global_position = Vector3(1.2, 1.7, 13.0)
	town.player.camera.look_at(Vector3(5.2, 1.1, 17.6))
	town.player.camera.reset_physics_interpolation()
	town.thoughts.show_thought(DawnWalkThoughts.build_sunny_morning_thought())
	await create_timer(1.35).timeout
	await _shot("05_town_dialogue_pacing")
	var thought := town.thoughts._label
	print("THOUGHT SAMPLE: ", thought.visible_characters, "/", thought.text.length(), " glyphs")
	quit(int(failures > 0))

func _spawn(day: int) -> void:
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	campaign.reset_for_new_game()
	campaign.day_index = day
	IntroCard.spare_next_card = true
	office = OFFICE.instantiate() as M1OfficeController
	root.add_child(office)
	await process_frame
	office.get_node("ShiftArrival").skip_immediately()
	office.get_node("HankPrologueBriefing")._finish()
	office.apply_presentation_mode(1)
	office.shift_director.set_process(false)
	office.session_controller.set_process(false)
	office.session_controller.scheduler.auto_process = false
	office.operator_seat.approach_duration = 0.0
	office.operator_seat.sit_duration = 0.0
	if not office.operator_seat.sit():
		failures += 1

func _shot(name: String, hover: Interactable = null) -> void:
	await create_timer(0.75).timeout
	if hover != null:
		var station := office.get_node("SeatedStationController") as SeatedStationController
		var cam := office.player.camera
		var point := cam.unproject_position(hover.global_position)
		station._mouse_pos = point * station.get_viewport().get_visible_rect().size / cam.get_viewport().get_visible_rect().size
		station._pointer_inside = true
		station._update_mouse_raycast()
		station._refresh_overlay_hud()
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.get_size() != Vector2i(1920, 1080) or image.save_png(directory + "/" + name + ".png") != OK:
		failures += 1
		printerr("Capture failed: ", name, " size ", image.get_size())
	else:
		print("SHOT: ", name)
