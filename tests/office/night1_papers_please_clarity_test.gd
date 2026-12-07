extends SceneTree

const SCENE := preload("res://scenes/office/m1_office.tscn")
const ALPHABET := preload("res://data/morse/m1_american_morse_alphabet.tres")
const PHASE := ShiftDirector.Phase
const WORK := TelegraphSessionController.State
var _fails := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var tape := TapeRegisterController.new()
	for text in ["BC TRAIN 17 CLEAR EAST", "BC FREIGHT 71 EAST", "MJ WATER", "COR"]:
		_take(tape, text)
		var decoded := AmericanMorseDecoder.decode_latest_fed_strip(tape, ALPHABET)
		_check(decoded.text == text and decoded.fully_fed, "Mechanical decode: %s (got %s)" % [text, decoded.text])
	tape.reset()
	tape.spring_tension = 0.0
	_take(tape, "MJ WATER")
	_check(tape.get_fed_record().is_empty() and AmericanMorseDecoder.decode_latest_fed_strip(tape, ALPHABET).text == "",
		"Ink under the rollers cannot be decoded")
	tape.spring_tension = 1.0
	_take(tape, "COR")
	_check(AmericanMorseDecoder.decode_latest_fed_strip(tape, ALPHABET).text == "COR",
		"A hidden earlier strip does not consume the exposed next strip's feed count")
	tape.wind()
	tape._advance_winding(2.0)
	_check(tape.get_record().size() == tape.get_fed_record().size(), "Winding exposes the backlog without rewriting ink")
	var interrupted := TapeInkEvent.new()
	interrupted.duration_units = 1.0
	interrupted.interrupted = true
	var events: Array[TapeInkEvent] = [interrupted]
	_check(AmericanMorseDecoder.decode_events(events, ALPHABET).text == "?", "A broken dot is not guessed as E")
	tape.free()
	var source := FileAccess.get_file_as_string("res://scripts/telegraph/hardware/tape_register_controller.gd")
	for forbidden in ["true_message", "written_transcript", "AmericanMorseDecoder", "WATER", "WATCHER"]:
		_check(not source.contains(forbidden), "Physical tape does not depend on %s" % forbidden)

	var office := SCENE.instantiate() as M1OfficeController
	root.add_child(office)
	await process_frame
	office.apply_presentation_mode(1)
	var frame := office.get_viewport() as SubViewport
	frame.size = Vector2i(960, 540)
	office.shift_director.set_process(false)
	office.session_controller.set_process(false)
	_check(frame.name == "OfficeFrame", "Checks run in the production presentation viewport")
	_check_hank(office)
	_check_pace(office)
	await _check_layout_and_ink(office, frame.get_visible_rect())
	GameLocale.clear_test_override()
	office.queue_free()
	await process_frame
	quit(int(_fails > 0))

func _check_hank(office: M1OfficeController) -> void:
	var hank := office.get_node("HankPrologueBriefing")
	var lines: Array = hank.LINES
	_check(lines.size() == 2 and hank.BEAT_SECONDS == 9.2 and lines[0].size() == 2 and lines[1].size() == 2,
		"Hank speaks two measured bilingual beats")
	var banner := hank.get_node("HankBanner") as DawnWalkThoughts
	hank.trigger_for_test()
	hank._process(2.19)
	_check(banner.get_current_text().is_empty(), "The knock precedes the first line by 2.20 seconds")
	hank._process(0.02)
	_check(banner.get_current_text() == GameLocale.pick(lines[0][0], lines[0][1]), "Hank speaks after the entry pause")
	office.document_viewer.open_document("timetable_card", "Timetable", "Test timetable")
	_check(hank.is_active() and not hank.completed, "Reading a document does not cut off Hank")
	var paused_at: float = hank._elapsed
	hank._process(1.0)
	_check(is_equal_approx(hank._elapsed, paused_at), "Reading holds Hank’s place in the first beat")
	office.document_viewer.close_document()
	office.document_viewer._finish_put_down()
	hank._process(hank._beat_at - hank._elapsed + 0.01)
	_check(banner.get_current_text() == GameLocale.pick(lines[1][0], lines[1][1]), "Hank gives the second order its own beat")
	hank._finish()

func _check_pace(office: M1OfficeController) -> void:
	var director := office.shift_director
	_check(director.wait_seconds_before_call == PackedFloat32Array([6, 18, 22]), "Shorter waits precede three calls")
	_check(director.foreign_traffic_after_by_slot == {1: 0.25},
		"Party-line traffic breaks the long waits early")
	_check(director.route_deadline_seconds == 28 and director.route_nag_interval_seconds == 14,
		"The tactical route deadline includes one halfway reminder")
	for slot in director.party_line_by_slot:
		var line: String = director.party_line_by_slot[slot]
		var events := AmericanMorseEncoder.new().encode(line, ALPHABET)
		var schedule := MorseScheduleCompiler.new().compile(events, director.playback_profile)
		var authored_wait: float = director.wait_seconds_before_call[slot]
		var start: float = director.foreign_traffic_after_by_slot[slot]
		_check(schedule != null and start + schedule.total_duration_seconds <= authored_wait + 0.6,
			"Party-line bulletin %d leaves the next call on time or less than 0.6 s late" % slot)
	var two := office.get_node("SilenceTwo")
	var three := office.get_node("SilenceThree")
	_check(two.cloud_after_seconds == 15 and three.slot_index == 2 and three.gutter_after_seconds == 8.5
		and three.gutter_seconds == 6.5 and three.figure_after_seconds == 14, "Cloud, gutter and figure arrive earlier")
	_check(office.scenario_1.commit_deadline_seconds == 0 and office.get_scenario_list()[1].commit_deadline_seconds == 30
		and office.scenario_3.commit_deadline_seconds == 105,
		"Training filing is untimed; freight keeps 30 seconds and the anomaly keeps 105")

func _check_layout_and_ink(office: M1OfficeController, area: Rect2) -> void:
	var viewer := office.document_viewer
	viewer.set_text_scale(1.2)
	var frame := office.get_viewport() as SubViewport
	var session := office.session_controller
	var paper := session.transcript_paper
	var tape := session.get_tape_register()
	office.load_scenario_by_index(office.get_scenario_list().size() - 1)
	paper.set_transcript_text("MJ WATCHER")
	paper.reveal_transcript()
	var split := viewer.get_node("CopyCompanionPanel") as PanelContainer
	var source := FileAccess.get_file_as_string("res://scripts/telegraph/ui/telegraph_code_gloss.gd")
	_check(not source.contains("Дословный перевод") and not source.contains("Если рука сбилась") and not source.contains("!"),
		"Period paperwork contains no teaching copy or exclamation")
	var print_style := split.get_theme_stylebox("panel") as StyleBoxFlat
	_check(print_style.bg_color == Color(0.91, 0.86, 0.75) and print_style.border_width_left == 1
		and print_style.corner_radius_top_left == 0, "Division sheet uses square-cut 1px paper chrome")
	var sheet := viewer.get_node("TranscriptSheet") as Control
	var button := viewer.get_node("MorseCardToggleButton") as Button
	var drawer := viewer.get_node("TapeMorseCardPanel") as Control
	for language in ["ru", "en"]:
		GameLocale.lock_language_for_test(language)
		var gloss := str(TelegraphCodeGloss.explain_written_copy("MJ WATCHER"))
		_check(not gloss.contains("WATER") and not gloss.contains("ВОДА"), "Written-copy gloss never leaks the wire (%s)" % language)
		_check(not GameLocale.wire_gloss("BC FREIGHT 71 EAST").is_empty(), "The wire subtitle has a gloss (%s)" % language)
		var rail := SeatedHudCopy.step_rail(4, PHASE.CALLING, 5).to_upper()
		var clean := true
		for spoiler in ["WATER", "WATCHER", "DIFFERENT", "ВОДА", "СМОТРЯЩИЙ", "НАБЛЮДАТЕЛЬ", "ДРУГОЕ", "[A]"]:
			clean = clean and not rail.contains(spoiler)
		_check(clean and rail.ends_with(GameLocale.pick("ВНЕПЛАНОВАЯ", "UNSCHEDULED")),
			"Unscheduled station ID omits routing and spoilers (%s)" % language)
		var regular := SeatedHudCopy.step_rail(1, PHASE.AWAITING_ROUTE, 5)
		_check(regular == GameLocale.pick("ПОСТ БЛЭК-КРИК · СМЕНА I · 2/5", "BLACK CREEK DEPOT · WATCH I · 2/5"),
			"Station ID is industrial, with no numbered quest chain (%s)" % language)
		office.shift_director._slot_index = 2
		office.shift_director._phase = PHASE.RECEIVING
		session._state = WORK.AWAITING_COMMIT
		var hud := str(SeatedHudCopy.duty_texts(office, 0, SeatedStationController.View)).to_upper()
		var hud_clean := true
		for spoiler in ["WATER", "WATCHER", "DIFFERENT", "ВОДА", "СМОТРЯЩИЙ", "НАБЛЮДАТЕЛЬ", "ДРУГОЕ", "▸", "✓", "[A]", "[W]"]:
			hud_clean = hud_clean and not hud.contains(spoiler)
		_check(hud_clean and hud.contains("[D]") and hud.contains(GameLocale.pick("ПЕРО", "PEN")), "Unscheduled filing names the desk tools without spoilers (%s)" % language)
		var rules := TelegraphCodeGloss.tonight_rules_text()
		_check(rules.contains("01:15") and rules.contains("02:00") and rules.contains("§7")
			and not rules.contains("[") and not gloss.contains("["), "Paper lists standing orders, not game controls (%s)" % language)
		viewer.open_document("transcript_paper", "Form 19", paper.get_display_text())
		await viewer._motion_tween.finished
		await process_frame
		var footer := viewer.get_node("CopyReadingFooterBacking") as Control
		var a := sheet.get_global_rect()
		_check(not split.visible and area.has_point(a.position) and a.end.x < area.end.x
			and is_equal_approx(a.get_center().x, area.get_center().x)
			and not (sheet.get_node("Ink") as Control).get_global_rect().intersects(footer.get_global_rect()),
			"Later Form 19 centers its ink above the fixed footer without a companion (%s)" % language)
		office.shift_director._slot_index = 0
		viewer._present_copy("transcript_paper", paper.get_display_text())
		await process_frame
		a = sheet.get_global_rect()
		var b := split.get_global_rect()
		_check(split.visible and area.encloses(a) and area.encloses(b) and not a.intersects(b)
			and not a.intersects(footer.get_global_rect()) and not b.intersects(footer.get_global_rect()),
			"The teaching copy and companion still fit side by side (%s)" % language)
		office.shift_director._slot_index = 2

		tape.reset()
		_take(tape, "BC TRAIN 17 CLEAR EAST")
		_take(tape, "MJ WATER")
		office._on_tape_inspected(tape.get_tape_text_for_viewer())
		await viewer._motion_tween.finished
		await process_frame
		var closed_panel := viewer.panel_container.get_global_rect()
		var ink_body := viewer.body_label.text
		_check(button.visible and not drawer.visible and viewer.get_tape_morse_revealed_count() == 0
			and closed_panel.get_center().distance_to(area.get_center()) <= 1.0,
			"Closed ruler leaves the raw strip centered and does not decode (%s)" % language)
		_take(tape, "COR")
		var space := InputEventKey.new()
		space.keycode = KEY_SPACE
		space.pressed = true
		var groups := drawer.find_child("RulerGroups", true, false) as Label
		var result := drawer.find_child("RulerResult", true, false) as Label
		for step in range(1, 8):
			if step == 1:
				viewer._input(space)
				space.echo = true
				viewer._input(space)
			elif step == 2:
				button.pressed.emit()
			else:
				_check(viewer.step_tape_morse_card() == step, "Step API returns %d (%s)" % [step, language])
			_check(viewer.get_tape_morse_revealed_count() == step and groups.text.count("=") == step
				and (result.text.is_empty() if step < 7 else result.text.ends_with("2 / 5"))
				and not result.text.contains("WATER") and drawer.find_child("RulerAmendment", true, false) == null,
				"Ruler reveals exactly %d of 7, with only group counts at 7 (%s)" % [step, language])
		_check(groups.text.get_slice_count("\n") == 2 and groups.text.contains("= E") and groups.text.contains("= R"),
			"Lifted snapshot renders two word rows, including E and R, not the newer strip (%s)" % language)
		for settings in [Vector3(960, 540, 1.2), Vector3(960, 540, 1.5), Vector3(1920, 1080, 1.5)]:
			frame.size = Vector2i(int(settings.x), int(settings.y))
			var view_rect := frame.get_visible_rect()
			viewer.set_text_scale(settings.z)
			for i in 4:
				await process_frame
			var panel := viewer.panel_container.get_global_rect()
			var ruler := viewer.find_child("TapeCadenceRuler", true, false) as Label
			var scroll := viewer.body_label.get_parent() as ScrollContainer
			var last_line := viewer.body_label.get_line_count() - 1
			var inkline := float(viewer.body_label.get_line_height(last_line))
			var drawer_rect := drawer.get_global_rect()
			var content := groups.get_parent() as Control
			var fits := true
			for label in [groups, result]:
				fits = fits and drawer_rect.encloses(label.get_global_rect())
				fits = fits and label.size.x >= label.get_minimum_size().x and label.size.y >= label.get_minimum_size().y
			print("MORSE ", view_rect, " panel ", panel, " ink viewport ", scroll.size, " line ", inkline,
				" drawer ", drawer_rect, " content ", content.get_global_rect())
			_check(view_rect.grow(-12).encloses(panel) and panel.encloses(ruler.get_global_rect())
				and panel.encloses(viewer.footer_label.get_global_rect()) and panel.encloses(scroll.get_global_rect())
				and viewer.body_label.text == ink_body and viewer.body_label.get_visible_line_count() >= 4
				and inkline > 0 and viewer.body_label.size.y >= inkline * 4.0
				and view_rect.grow(-12).encloses(drawer_rect) and not panel.intersects(button.get_global_rect())
				and not button.get_global_rect().intersects(drawer_rect) and fits
				and drawer.find_children("*", "ScrollContainer", true, false).is_empty()
				and drawer_rect.end.y - result.get_global_rect().end.y >= 10.0,
				"Tape has four ink rows of capacity and ruler shows all contents without clipping (%s, %dx%d, %.1f)" % [language, settings.x, settings.y, settings.z])
		frame.size = Vector2i(960, 540)
		_check(not viewer.toggle_tape_morse_card() and viewer.get_tape_morse_revealed_count() == 0,
			"The next press folds the ruler and resets its counter (%s)" % language)
		for i in 4:
			await process_frame
		_check(viewer.panel_container.get_global_rect().get_center().distance_to(area.get_center()) <= 1.0,
			"Folding restores the centered tape (%s)" % language)
		viewer.close_document()
		await viewer._motion_tween.finished
		viewer.set_text_scale(1.2)
		if language == "ru":
			office.shift_director.shift_opened.emit()
			_check(not viewer.is_tape_morse_card_open(), "Opening the line does not restore a folded ruler")
	await _check_pen(office)

func _check_pen(office: M1OfficeController) -> void:
	var session := office.session_controller
	office.load_scenario_by_index(office.get_scenario_list().size() - 1)
	office.get_node("IntroCard").skip_immediately()
	session._state = WORK.AWAITING_COMMIT
	office.operator_seat.is_seated = true
	(office.get_node("LampLife") as LampLife).set_wick_immediate(1.0)
	var pen := office.get_node("DeskAmendment") as DeskAmendment
	_check(pen.begin(), "Finished anomaly copy accepts a correction")
	if not pen.writing:
		return
	pen.set_process(false)
	var paper := session.transcript_paper
	var ink := paper.get_amendment()
	var contacts := []
	paper.get_writer_rig().glyph_contact.connect(func(i: int) -> void: contacts.append(i))
	var key := InputEventKey.new()
	key.keycode = 0x424
	key.physical_keycode = KEY_A
	key.pressed = true
	pen._input(key)
	_check(ink.word == "A" and ink.get_written_text().is_empty(), "Russian keyboard falls back to physical Latin key")
	var tab := InputEventKey.new()
	tab.keycode = KEY_TAB
	tab.pressed = true
	pen._input(tab)
	_check(ink.word == "A" and ink.get_written_text().is_empty(), "Tab neither replaces the draft nor writes ink")
	key.keycode = KEY_BACKSPACE
	pen._input(key)
	for letter in "WATER":
		key.keycode = 0
		key.physical_keycode = letter.unicode_at(0) as Key
		pen._input(key)
		if ink.word.length() == 4:
			_check(is_equal_approx(pen._cramp_hold, 0.28), "The fourth physical key stalls the hand")
	_check(ink.word == "WATER" and ink.get_written_text().is_empty(), "Physical keys queue the draft without instant ink")
	for i in range(120):
		pen.advance(0.09)
		if ink.get_written_text() == "WATER":
			break
	_check(contacts == [0, 1, 2, 3, 4] and ink.get_written_text() == "WATER",
		"Manual correction inks all five glyphs on physical contact")
	pen.cancel()

func _take(tape: TapeRegisterController, text: String) -> void:
	tape.record_manual_take(AmericanMorseEncoder.new().encode(text, ALPHABET).events, 0.04)

func _check(ok: bool, label: String) -> void:
	_fails += int(not ok)
	print("  %s: %s" % ["PASS" if ok else "FAIL", label])
