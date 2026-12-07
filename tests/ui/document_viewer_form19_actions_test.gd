extends SceneTree

const State := TelegraphSessionController.State
var failures := 0
var office: M1OfficeController
var viewer: DocumentViewer
var session: TelegraphSessionController
var pen: DeskAmendment

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	MainMenu.clear_state()
	IntroCard.spare_next_card = true
	office = load("res://scenes/office/m1_office.tscn").instantiate()
	root.add_child(office)
	await process_frame
	await process_frame
	office.apply_presentation_mode(ReadabilityPolicy.Mode.READABLE)
	office.get_node("ShiftArrival").skip_immediately()
	office.get_node("HankPrologueBriefing")._finish()
	office.get_node("IntroCard").skip_immediately()
	office.get_node("LampLife").set_wick_immediate(1.0)
	office.operator_seat.sit_duration = 0.0
	office.operator_seat.approach_duration = 0.0
	office.operator_seat.sit()
	await physics_frame
	await physics_frame
	viewer = office.document_viewer
	viewer.open_duration = 0.0
	viewer.put_down_duration = 0.0
	pen = office.get_node("DeskAmendment") as DeskAmendment
	session = office.session_controller
	office.shift_director.set_process(false)
	session.set_process(false)
	session.scheduler.auto_process = false
	var frame := office.get_viewport() as SubViewport
	for resolution in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = resolution
		await process_frame
		_check(frame.size == resolution and frame.get_visible_rect().size == Vector2(1280, 720),
			"OfficeFrame keeps a native output at %s" % resolution)
		for mode in ReadabilityPolicy.Mode.values():
			office.apply_presentation_mode(mode)
			for magnification in [1.2, 1.5]:
				viewer.set_text_scale(magnification)
				for language in ["ru", "en"]:
					GameLocale.lock_language_for_test(language)
					office.refresh_locale()
					await _exercise_case("%s / %s / %.1f / %s" % [resolution, mode, magnification, language], language == "ru")
	office.queue_free()
	for frame_index in 5:
		await process_frame
	quit(int(failures > 0))

func _exercise_case(context: String, click: bool) -> void:
	var bar := viewer.get_form_action_bar()
	var tape := bar.get_node("FormTapeButton") as Button
	var take_pen := bar.get_node("FormPenButton") as Button
	_receive(0)
	_open_copy()
	await _settle()
	_check(session.get_state() == State.AWAITING_ROUTE and tape.visible and not take_pen.visible,
		"Booked copy offers tape, not pen (%s)" % context)
	_check(tape.text == ("[T] Лента регистра" if click else "[T] Register Tape"), "Tape button is localized (%s)" % context)
	_layout(true, context)
	viewer.close_document()
	_receive(2)
	session.mark_transcript_verified()
	_open_copy()
	await _settle()
	_check(tape.visible and take_pen.visible and session.get_state() == State.AWAITING_COMMIT,
		"Unscheduled copy offers both actions without filing (%s)" % context)
	_check(take_pen.text == ("[P] Взять перо для правки" if click else "[P] Pick Up Pen to Amend"),
		"Pen button is localized (%s)" % context)
	_check(not pen.can_amend() and pen.can_amend(true), "Only form eligibility may ignore its own viewer (%s)" % context)
	_layout(false, context)
	var ink := viewer.get_node("TranscriptSheet/Ink") as Label
	var text := (ink.text + tape.text + take_pen.text).to_upper()
	_check(not text.contains("WATER") and not text.contains("ВОДА"), "Form copy and controls do not spoil the tape (%s)" % context)
	if click:
		await _click(tape)
	else:
		_key(KEY_T)
	_check(viewer.get_current_doc_id() == "tape_register" and not bar.visible,
		"Tape action opens only the native tape (%s)" % context)
	var result := viewer.find_child("RulerResult", true, false) as Label
	_check(viewer.get_tape_morse_revealed_count() == 0 and not result.is_visible_in_tree(),
		"Opened tape does not reveal the ruler (%s)" % context)
	for step in 7:
		_key(KEY_SPACE)
		if step < 6 and not result.text.is_empty():
			_check(false, "Ruler spoiled its word counts on step %d (%s)" % [step + 1, context])
	_check(viewer.get_tape_morse_revealed_count() == 7 and result.text.contains("2 / 5"),
		"Seven Space presses reveal 2 / 5 (%s)" % context)
	viewer.close_document()
	_open_copy()
	await _settle()
	var lamp := office.get_node("LampLife") as LampLife
	lamp.set_wick_immediate(0.30)
	_check(not pen.can_amend(true) and not viewer.trigger_form_pen() and viewer.is_open(),
		"A dark desk blocks the pen without dismissing the copy (%s)" % context)
	lamp.set_wick_immediate(1.0)
	var pause := office.get_node("PauseMenu") as PauseMenu
	pause.is_paused = true
	_check(not pen.can_amend(true) and not viewer.trigger_form_pen(), "Other overlays still block the pen (%s)" % context)
	pause.is_paused = false
	if click:
		await _click(take_pen)
	else:
		_key(KEY_P)
	_check(not viewer.is_open() and pen.writing and not session._commit_resolved,
		"Pen action closes the reader and starts physical writing (%s)" % context)
	pen.cancel()

func _receive(slot: int) -> void:
	session.reset_session()
	office.shift_director._advance_to_slot(slot)
	_check(session.start_transmission(), "Start real transmission for slot %d" % slot)
	session.scheduler.advance_time(session.scheduler.get_total_duration_seconds() + 0.5)
	for step in 400:
		if not session.transcript_paper.is_copy_in_progress():
			break
		session.transcript_paper.advance_paper(0.25)
	session.tape_register.wind()
	session.tape_register._advance_winding(2.0)

func _open_copy() -> void:
	office._on_transcript_inspected(session.transcript_paper.get_display_text())
	var station := office.get_node("SeatedStationController") as SeatedStationController
	_check(not station._btn_left.visible and not station._btn_right.visible and not station._btn_stand.visible,
		"Opening the document hides seated controls before the next frame")

func _layout(split: bool, context: String) -> void:
	var copy := viewer.get_node("TranscriptSheet") as Control
	var companion := viewer.get_node("CopyCompanionPanel") as Control
	var backing := viewer.get_node("CopyReadingFooterBacking") as Control
	var footer := viewer.get_node("CopyReadingFooter") as Label
	var area := viewer.get_viewport().get_visible_rect()
	var rect := copy.get_global_rect()
	var actions := viewer.get_form_action_bar().get_global_rect()
	_check(area.encloses(rect) and area.encloses(actions) and area.encloses(backing.get_global_rect())
		and backing.get_global_rect().encloses(footer.get_global_rect()) and actions.end.y + 7.9 <= backing.position.y
		and rect.end.y + 7.9 <= actions.position.y
		and rect.encloses((copy.get_node("Ink") as Control).get_global_rect())
		and is_equal_approx(rect.size.x / rect.size.y, 0.23 / 0.3), "Sheet, ink, controls and footer fit (%s)" % context)
	if split:
		_check(viewer._companion._copy_title.get_line_count() == 1, "Order 44 heading fits one line (%s)" % context)
	var card := companion.get_global_rect()
	_check(companion.visible == split and (area.encloses(card) and rect.end.x < card.position.x
		and card.end.y + 7.9 <= actions.position.y if split else absf(rect.get_center().x - area.get_center().x) <= 2.0),
		"Rule card is beside the booked copy only; other copy is centered (%s)" % context)

func _settle() -> void:
	for i in 3:
		await process_frame

func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	office.get_viewport().push_input(event, true)

func _click(button: Button) -> void:
	var container := office.get_viewport().get_parent() as SubViewportContainer
	var local_point := office.get_viewport().get_final_transform() * button.get_global_rect().get_center()
	var point := container.get_global_transform_with_canvas() * local_point
	var viewport := container.get_viewport()
	var move := InputEventMouseMotion.new()
	move.position = point
	move.global_position = point
	viewport.push_input(move, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.position = point
		event.global_position = point
		viewport.push_input(event, true)
		await process_frame

func _check(ok: bool, message: String) -> void:
	failures += int(not ok)
	print("%s: %s" % ["PASS" if ok else "FAIL", message])
