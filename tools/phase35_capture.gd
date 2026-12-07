extends SceneTree

const SCENE := preload("res://scenes/office/m1_office.tscn")
var _phase := "after"
var _out_dir := ""
var _office: M1OfficeController = null
var _saved := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(2)
		return
	_phase = "before" if "--before" in OS.get_cmdline_user_args() else "after"
	_out_dir = "res://.dream-loop/phase35_psx_fullscreen/" + _phase
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	root.size = Vector2i(1920, 1080)
	GameLocale.lock_language_for_test("ru")
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	campaign.reset_for_new_game()
	await _spawn_office()
	_office.get_node("LampLife").set_wick_immediate(1.0)
	_office.operator_seat.approach_duration = 0.0
	_office.operator_seat.sit_duration = 0.0
	if not _office.operator_seat.sit():
		quit(1)
		return
	await _settle(8)
	var director := _office.shift_director
	director.open_line()
	director.advance(director.wait_seconds_before_call[0] + 0.1)
	director.set_process(false)
	var session := _office.session_controller
	session.set_process(false)
	session.scheduler.auto_process = false
	await _settle(12)
	await _shot("01_office_psx360_crisp_ui")
	director._slot_index = 1
	_office.load_scenario_by_index(1)
	var paper := session.transcript_paper
	paper.set_transcript_text(_office.get_scenario_list()[1].transmission_data.written_transcript)
	paper.reveal_transcript()
	session._state = TelegraphSessionController.State.VERIFYING
	_office._on_transcript_inspected(paper.get_display_text())
	await _settle(20)
	if not _office.document_viewer.get_form_action_bar().get_node("FormTimetableButton").is_visible_in_tree():
		printerr("Cannot capture the timetable action on booked traffic")
		quit(1)
		return
	await _shot("02_office_document_crisp_over_psx360")
	_office.document_viewer.close_document()
	_office.document_viewer._finish_put_down()
	_office.apply_presentation_mode(0)
	await _settle(12)
	await _shot("03_office_psx270_classic")
	_office.get_parent().get_parent().queue_free()
	await _settle(4)
	_office = null

	campaign.reset_for_new_game()
	campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
	var town := (load("res://scenes/town/black_creek_exterior.tscn") as PackedScene).instantiate() as BlackCreekExteriorController
	root.add_child(town)
	await _settle(12)
	town.fade_rect.hide()
	town.player.set_process(false)
	town.player.set_physics_process(false)
	var cam := town.player.camera
	cam.global_position = Vector3(-23, 1.71, 20.1)
	cam.look_at(Vector3(15, 2.4, 22))
	cam.reset_physics_interpolation()
	town.thoughts.show_thought(DawnWalkThoughts.build_sunny_morning_thought())
	await _settle(155)
	await _shot("04_town_main_street_psx360")
	town.thoughts.hide()
	cam.global_position = Vector3(34.5, 2.09, 23.0)
	cam.look_at(Vector3(46, 3.75, 29.5))
	cam.reset_physics_interpolation()
	await _settle(12)
	await _shot("05_town_boarding_still_psx360")
	quit(int(_saved != 5))

func _spawn_office() -> void:
	var ws := root.get_node_or_null("WorldState") as WorldStateStore
	if ws != null:
		ws.reset_for_new_game()
	var ks := root.get_node_or_null("KnowledgeState") as KnowledgeStateStore
	if ks != null:
		ks.reset_for_new_game()
	_office = SCENE.instantiate() as M1OfficeController
	root.add_child(_office)
	await _settle(4)
	var intro := _office.get_node_or_null("IntroCard") as IntroCard
	if intro != null:
		intro.skip_immediately()
	var arrival := _office.get_node_or_null("ShiftArrival")
	if arrival != null and arrival.has_method("skip_immediately"):
		arrival.skip_immediately()
	var hank := _office.get_node_or_null("HankPrologueBriefing")
	if hank != null:
		hank._finish()
	_office.apply_presentation_mode(1)
	await _settle(4)

func _settle(frames: int) -> void:
	for _i in frames:
		await process_frame

func _shot(name: String) -> void:
	var viewer := _office.document_viewer if _office != null else null
	if viewer != null and viewer.is_open() and viewer._motion_tween != null and viewer._motion_tween.is_running():
		await viewer._motion_tween.finished
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img == null or img.get_size() != Vector2i(1920, 1080):
		printerr("Missing or incorrectly sized window image for ", name)
		return
	var path := ProjectSettings.globalize_path("%s/%s.png" % [_out_dir, name])
	if img.save_png(path) != OK:
		printerr("Could not write ", path)
		return
	_saved += 1
	print("Saved ", path)
