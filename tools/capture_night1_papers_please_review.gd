extends SceneTree

## Captures matching 1920x1080 windowed Night 1 frames for before/after review:
##   1. 01_seated_duty_desk_ru.png   - Seated desk HUD + glowing key on Slot 0 CALLING
##   2. 02_slot1_form19_ru.png       - Lifted Form 19 for Slot 1 (BC TRAIN 17 CLEAR EAST) in RU
##   3. 03_slot2_form19_ru.png       - Lifted Form 19 for Slot 2 (BC FREIGHT 71 EAST) in RU
##   4. 04_slot3_form19_ru.png       - Lifted Form 19 for Slot 3 (MJ WATCHER) in RU
##   5. 05_slot3_tape_morse_ru.png   - Lifted Wire Tape on Slot 3 (after MJ WATER) + fully stepped Morse ruler
##   6. 06_slot2_form19_en.png       - Lifted Form 19 for Slot 2 (BC FREIGHT 71 EAST) in EN

const SCENE := preload("res://scenes/office/m1_office.tscn")
var _phase := "after"
var _out_dir := ""
var _office: M1OfficeController = null
var _saved := 0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--phase" and i + 1 < args.size():
			_phase = args[i + 1]
	_out_dir = "res://.dream-loop/goal_night1_papers_please/%s" % _phase
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Windowed mode required for visual evidence capture.")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	root.size = Vector2i(1920, 1080)
	GameLocale.lock_language_for_test("ru")
	await _spawn_office()

	var station := _office.get_node("SeatedStationController") as SeatedStationController
	var session := _office.session_controller
	var director := _office.shift_director
	var paper := session.transcript_paper
	var reg := session.get_tape_register()

	# Sit at the desk
	_office.operator_seat.approach_duration = 0.0
	_office.operator_seat.sit_duration = 0.0
	if not _office.operator_seat.sit():
		printerr("Could not seat the operator for the opening checkpoint")
		quit(1)
		return
	await _settle(8)

	# Open the line and hold the actual CALLING HUD, not a transient arrival frame.
	if not director.open_line():
		printerr("Could not open the line for the opening checkpoint")
		quit(1)
		return
	director.advance(director.wait_seconds_before_call[0] + 0.1)
	await _settle(12)
	var rail := station.find_child("StepRail", true, false) as Label
	if director.get_phase() != ShiftDirector.Phase.CALLING or not rail.is_visible_in_tree() \
			or not rail.text.ends_with("1/3"):
		printerr("Opening checkpoint HUD not ready: phase=", director.get_phase(), " rail=", rail.text)
		quit(1)
		return
	await _shot("01_seated_duty_desk_ru")

	# Slot 0: TRAIN 17 CLEAR EAST -> lifted Form 19
	director.set_process(false)
	session.set_process(false)
	session.scheduler.auto_process = false
	_office.load_scenario_by_index(0)
	paper.set_transcript_text(_office.scenario_1.transmission_data.written_transcript)
	paper.reveal_transcript()
	session._state = TelegraphSessionController.State.VERIFYING
	_office._on_transcript_inspected(paper.get_display_text())
	await _settle(20)
	await _shot("02_slot1_form19_ru")
	_office.document_viewer.close_document()
	_office.document_viewer._finish_put_down()
	await _settle(4)

	# Slot 1: FREIGHT 71 EAST -> lifted Form 19 (RU)
	_office.load_scenario_by_index(1)
	paper.set_transcript_text(_office.get_scenario_list()[1].transmission_data.written_transcript)
	paper.reveal_transcript()
	session._state = TelegraphSessionController.State.VERIFYING
	_office._on_transcript_inspected(paper.get_display_text())
	await _settle(20)
	await _shot("03_slot2_form19_ru")

	# Shot 06: Slot 1 in EN
	_office.document_viewer.close_document()
	_office.document_viewer._finish_put_down()
	GameLocale.lock_language_for_test("en")
	_office.refresh_locale()
	await _settle(4)
	_office._on_transcript_inspected(paper.get_display_text())
	await _settle(20)
	await _shot("06_slot2_form19_en")
	_office.document_viewer.close_document()
	_office.document_viewer._finish_put_down()
	GameLocale.lock_language_for_test("ru")
	_office.refresh_locale()
	await _settle(4)

	# Slot 2: Core hook (MJ WATER received on tape, MJ WATCHER written on Form 19)
	session.scheduler.cancel()
	_office.load_scenario_by_index(_office.get_scenario_list().size() - 1)
	reg.reset()
	if not session.start_transmission():
		printerr("Could not start the hook transmission")
		quit(1)
		return
	var schedule := session.scheduler.get_active_schedule()
	session.scheduler.advance_time(schedule.total_duration_seconds + 0.1)
	for i in 400:
		if not paper.is_copy_in_progress():
			break
		paper.advance_paper(0.25)
	if paper.get_display_text() != "MJ WATCHER":
		printerr("Unexpected Form 19 copy: ", paper.get_display_text())
		quit(1)
		return
	_office._on_transcript_inspected(paper.get_display_text())
	await _settle(20)
	await _shot("04_slot3_form19_ru")
	_office.document_viewer.close_document()
	_office.document_viewer._finish_put_down()
	await _settle(4)

	# Tape Register on Slot 3 (with Morse Card toggled ON if supported)
	if reg.needs_winding():
		reg.wind()
		reg._advance_winding(2.0)
	_office._on_tape_inspected(reg.get_tape_text_for_viewer())
	await _settle(20)
	if _phase == "after":
		var viewer := _office.document_viewer
		for step in range(1, 8):
			if viewer.step_tape_morse_card() != step:
				printerr("Ruler capture failed to reach group ", step)
				quit(1)
				return
		if not viewer.is_tape_morse_card_open():
			printerr("The fed-strip ruler closed before capture")
			quit(1)
			return
		await _settle(6)
	await _shot("05_slot3_tape_morse_ru")

	GameLocale.clear_test_override()
	_office.queue_free()
	await _settle(4)
	print("Captured ", _saved, " frames to ", _out_dir)
	quit(int(_saved != 6))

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
	if _phase == "after" and hank != null:
		hank._finish()
	_office.apply_presentation_mode(1)
	await _settle(4)

func _settle(frames: int) -> void:
	for _i in frames:
		await process_frame

func _shot(name: String) -> void:
	var viewer := _office.document_viewer
	if viewer.is_open() and viewer._motion_tween != null and viewer._motion_tween.is_running():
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
