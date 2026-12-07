extends SceneTree

const FOLDER := "res://.dream-loop/phase1_desk_rework/after_native"
const OFFICE := preload("res://scenes/office/m1_office.tscn")
const State := TelegraphSessionController.State
const Phase := ShiftDirector.Phase
var _office: M1OfficeController
var _director: ShiftDirector
var _session: TelegraphSessionController
var _coach: KeyRhythmIndicator
var _rules: WireDispatchRules
var _notice: DispatcherCitationNotice
var _sender: OperatorKeySender
var _ok := true

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(FOLDER)
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1920, 1080)
	GameLocale.lock_language_for_test("ru")
	MainMenu.clear_state()
	IntroCard.spare_next_card = true
	_office = OFFICE.instantiate() as M1OfficeController
	root.add_child(_office)
	for frame in 14:
		await process_frame
	_office.apply_presentation_mode(ReadabilityPolicy.Mode.READABLE)
	_check((_office.get_viewport() as SubViewport).size == root.size
		and _office.get_viewport().size_2d_override == ReadabilityPolicy.UI_SIZE, "Production OfficeFrame has native output and a 1280×720 logical canvas")
	_office.document_viewer.text_scale = 1.2
	_office.get_node("ShiftArrival").skip_immediately()
	_office.get_node("HankPrologueBriefing")._finish()
	_office.get_node("LampLife").set_wick_immediate(1.0)
	var station := _office.get_node("SeatedStationController") as SeatedStationController
	_office.operator_seat.sit_duration = 0.0
	_office.operator_seat.approach_duration = 0.0
	_office.operator_seat.sit()
	await physics_frame
	await physics_frame
	await process_frame
	station.set_process(false)
	var eye: Vector3 = _office.get_node("Chair").global_position + Vector3.UP * _office.operator_seat.seat_eye_height
	var desk: Dictionary = SeatedStationController.VIEW_PARAMS[SeatedStationController.View.DESK]
	var pitch := deg_to_rad(desk.pitch)
	_office.player.camera.global_position = eye
	_office.player.camera.look_at(eye + Vector3(0, sin(pitch), -cos(pitch)))
	_office.player.camera.fov = desk.fov
	_office.player.camera.reset_physics_interpolation()
	_office.player.set_process(false)
	_office.player.set_physics_process(false)
	_director = _office.shift_director
	_session = _office.session_controller
	_coach = _office.get_node("KeyRhythmIndicator") as KeyRhythmIndicator
	_rules = _office.get_node("WireDispatchRules") as WireDispatchRules
	_notice = _office.get_node("DispatcherCitationNotice") as DispatcherCitationNotice
	_sender = _office.get_node("OperatorKeySender") as OperatorKeySender
	for node in [_director, _session, _coach, _sender]:
		node.set_process(false)
	_session.scheduler.auto_process = false
	await _capture_watch()
	_office.queue_free()
	await process_frame
	quit(int(not _ok))

func _capture_watch() -> void:
	var viewer := _office.document_viewer
	var paper := _session.transcript_paper
	var register := _session.tape_register
	_reveal(0)
	register.wind()
	register._advance_winding(2.0)
	paper.get_interactable().interact()
	_check(viewer.is_open() and viewer.get_current_doc_id() == "transcript_paper", "Slot 0 opens Form 19")
	await _shot("02_form19_order44_slot0_ru")
	viewer.close_document()
	_session.mark_transcript_verified()
	_check(_session.submit_routing_decision("HOLD"), "Train 17 citation requested after inspection")
	_rules.advance(2.01)
	_session.scheduler.advance_time(60.0)
	_check(_notice.visible and _notice._entries.size() == 1, "One physical citation issued")
	_check(_office.copy_commit_desk.commit_option(&"file_as_copied"), "Previous copy filed")
	_reveal(2)
	_check(paper.get_previous_sheet_node().visible, "Previous copy retained next to BillSpike")
	var rig := paper.get_writer_rig()
	for frame in 240:
		if not rig.is_active():
			break
		await process_frame
	_check(not rig.is_active(), "The pen has withdrawn from the desk")
	(_office.get_node("MurmurCaption") as MurmurCaption)._go_silent()
	await _shot("01_desk_clean_spike_and_blockboard_ru")
	register.wind()
	register._advance_winding(2.0)
	paper.get_interactable().interact()
	_check(viewer.is_open() and _session.get_state() == State.AWAITING_COMMIT, "Slot 2 opens the copy for filing")
	await _shot("03_form19_watcher_actions_ru")
	_key(KEY_T)
	_check(viewer.get_current_doc_id() == "tape_register", "[T] opened the native tape view")
	for group in 7:
		_key(KEY_SPACE)
	var result := viewer.find_child("RulerResult", true, false) as Label
	_check(viewer.get_tape_morse_revealed_count() == 7 and result.text.contains("2 / 5"), "Fully revealed register groups 2 / 5")
	await _shot("04_tape_morse_ruler_ru")
	viewer.close_document()
	GameLocale.lock_language_for_test("en")
	_office.refresh_locale()
	(_notice.get_node("CitationNoticeInteractable") as Interactable).interact()
	_check(viewer.get_current_doc_id() == DispatcherCitationNotice.DOC_ID, "Native English citation opened")
	await _shot("05_citation_form44b_en")
	viewer.close_document()
	await create_timer(viewer.put_down_duration + 0.02).timeout
	GameLocale.lock_language_for_test("ru")
	_office.refresh_locale()
	var station := _office.get_node("SeatedStationController") as SeatedStationController
	_key(KEY_D)
	station._pointer_inside = false
	station.set_process(true)
	_office.player.set_process(true)
	_check(station.current_view == SeatedStationController.View.RIGHT_FILING
		and station._duty_texts().primary == "КОПИЯ НЕ ПОДШИТА — Поставьте печать", "Right filing view shows the unfiled copy")
	await _shot("06_filing_desk_right_ru")

func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.physical_keycode = code
	_office.get_viewport().push_input(event, true)

func _reveal(slot: int) -> void:
	_director._advance_to_slot(slot)
	_director._begin_call_cycle()
	_session.telegraph_key.press()
	for step in 850:
		if _session.get_state() == State.VERIFYING:
			break
		_session.scheduler.advance_time(0.1)
		_session.transcript_paper.advance_paper(0.1)
		_session.advance_post_signal(0.1)
		_director.advance(0.1)
	_check(_session.get_state() == State.VERIFYING, "Received and wrote the slot %d copy" % slot)

func _shot(stem: String) -> void:
	var station := _office.get_node("SeatedStationController") as SeatedStationController
	station._refresh_nav_buttons()
	station._refresh_overlay_hud()
	await create_timer(0.48).timeout
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.get_size() == Vector2i(1920, 1080) and image.save_png(FOLDER.path_join(stem + ".png")) == OK,
		"%s (%s)" % [stem, image.get_size()])

func _check(condition: bool, label: String) -> void:
	_ok = _ok and condition
	print("%s: %s" % ["SHOT" if condition else "FAIL", label])
