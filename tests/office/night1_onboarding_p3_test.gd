extends SceneTree

const SCENE := preload("res://scenes/office/m1_office.tscn")
var _fails := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	GameLocale.lock_language_for_test("ru")
	root.size = Vector2i(1920, 1080)
	var office := SCENE.instantiate() as M1OfficeController
	root.add_child(office)
	current_scene = office
	await process_frame
	var hank := office.get_node_or_null("HankPrologueBriefing")
	_check(hank != null, "Night One mounts a separate Hank briefing")
	var ruler := load("res://scripts/telegraph/ui/tape_cadence_ruler.gd") as Script \
		if ResourceLoader.exists("res://scripts/telegraph/ui/tape_cadence_ruler.gd") else null
	_check(ruler != null, "Tape cadence ruler exists")
	if hank == null or ruler == null:
		quit(1)
		return
	var interaction := office.player.get_node("InteractionController") as InteractionController
	var before_lock := office.player.is_movement_locked
	var before_ui := interaction.is_ui_blocked
	hank.trigger_for_test()
	_check(hank.is_active() and office.player.is_movement_locked == before_lock
		and interaction.is_ui_blocked == before_ui and not interaction.cursor_mode, "Briefing never locks walking or raycast")
	var guidance := office.get_node("NightGuidance") as NightGuidanceController
	guidance.enabled = true
	guidance._refresh_visible_context()
	guidance.advance_guidance(10.0)
	_check(guidance.current_text.is_empty(), "Hank's active briefing silences procedural guidance")
	office.document_viewer.open_document("briefing_check", "Note", "")
	_check(hank.is_active() and not hank._banner.visible, "A document hides Hank without cancelling the briefing")
	office.document_viewer.close_document()
	hank.trigger_for_test()
	var scheduler := office.session_controller.scheduler
	var schedule := _schedule()
	_check(scheduler.start(schedule) and not hank.is_active(), "Playback start silences Hank immediately")
	scheduler.advance_time(schedule.total_duration_seconds + 1.0)
	var reg := office.session_controller.get_tape_register()
	var counts: PackedInt32Array = ruler.call("latest_fed_counts", reg)
	_check(counts == PackedInt32Array([2, 5]), "Raw MARK/GAP confirms [2][5] without accessing message text")
	var cadence: String = ruler.call("format_groups", counts)
	_check(cadence.contains("[ 2 ]   [ 5 ]") and not cadence.contains("WATER"), "Visible mechanical groups only")
	hank.trigger_for_test()
	office.shift_director.shift_opened.emit()
	_check(not hank.is_active() and hank.completed, "Shift opening stops the briefing")
	office.document_viewer.open_document("tape_register", "ТЕЛЕГРАФНАЯ ЛЕНТА", reg.get_tape_text_for_viewer())
	var tape_font := office.document_viewer.body_label.get_theme_font("normal_font") as FontFile
	_check(tape_font == DocumentViewer.tape_timing_font() and tape_font.data == DocumentViewer.MORSE_FONT.data,
		"RU tape timing columns use the original mono face")
	var strip_line := TextLine.new()
	strip_line.add_string("ПОЛОСА · —", tape_font, 22)
	var glyphs := TextServerManager.get_primary_interface().shaped_text_get_glyphs(strip_line.get_rid())
	_check(not tape_font.allow_system_fallback and tape_font.fallbacks.has(DocumentViewer.PAPER_FONT)
		and glyphs.size() > 0 and glyphs[0].font_rid == DocumentViewer.PAPER_FONT.get_rids()[0],
		"Tape headings shape from bundled Cyrillic with the system fallback off")
	var cadence_label := office.document_viewer.find_child("TapeCadenceRuler", true, false) as Label
	_check(cadence_label != null and cadence_label.text.contains("[ 2 ]   [ 5 ]"),
		"The raised tape shows its 2 + 5 groups")
	var body_snapshot := office.document_viewer.body_label.text
	var later_schedule := _schedule("HI")
	scheduler.start(later_schedule)
	scheduler.advance_time(later_schedule.total_duration_seconds + 1.0)
	_check(ruler.call("latest_fed_counts", reg) == PackedInt32Array([2]), "The live recorder has a newer strip")
	office.document_viewer.set_text_scale(1.5)
	_check(cadence_label != null and cadence_label.text.contains("[ 2 ]   [ 5 ]")
		and office.document_viewer.body_label.text == body_snapshot, "Text scaling keeps the counter and ink on the same snapshot")
	office.document_viewer.close_document()
	office.document_viewer.open_document("tape_register", "ТЕЛЕГРАФНАЯ ЛЕНТА", reg.get_tape_text_for_viewer())
	_check(cadence_label != null and cadence_label.text.contains("[ 2 ]") and not cadence_label.text.contains("[ 5 ]"),
		"Lifting the tape again shows the newer strip")
	scheduler.start(schedule)
	scheduler.advance_time(schedule.total_duration_seconds + 1.0)
	await _check_printed_documents(office, reg)
	await _check_seated_hud(office)
	_check_late_guidance(office, guidance)
	var staging := FileAccess.get_file_as_string("res://scripts/office/window_figure_staging.gd")
	_check(not staging.contains("Блять") and staging.contains("Господи Боже"), "Figure speaks without the modern expletive")
	GameLocale.clear_test_override()
	office.queue_free()
	await process_frame
	quit(int(_fails > 0))

func _check_printed_documents(office: M1OfficeController, reg: TapeRegisterController) -> void:
	office.apply_presentation_mode(1)
	var vp := office.get_viewport()
	# Headless caps the root Window at 64 px; set the existing production frame.
	if vp is SubViewport:
		_check(vp.name == "OfficeFrame" and vp.get_visible_rect().size == Vector2(1280, 720),
			"Windowed documents use the logical 1280 × 720 OfficeFrame")
	else:
		_check(DisplayServer.get_name() == "headless" and vp == root, "Headless documents use the root canvas")
	var viewer := office.document_viewer
	var centre := viewer.get_node("CenterContainer") as CenterContainer
	viewer.close_document()
	for id in ["wall_notices", "dispatch_ledger", "transcript_paper", "tape_register", "dawn_evidence"]:
		var body := reg.get_tape_text_for_viewer() if id == "tape_register" else (
			"При передаче смены сверяйте запись и держите ленту рядом с ключом.\n".repeat(24))
		viewer.open_document(id, "ДОКУМЕНТ", body)
		await viewer._motion_tween.finished
		await process_frame
		if id != "transcript_paper":
			var area := vp.get_visible_rect()
			var panel := viewer.panel_container.get_global_rect()
			print("DOC ", id, " center=", centre.position, " size=", centre.size,
				" offsets=", Vector2(centre.offset_top, centre.offset_bottom), " panel=", panel)
			_check(area.grow(-12).encloses(panel) and panel.get_center().distance_to(area.get_center()) <= 1,
				"%s is centered and wholly within the viewport" % id)
			var scroll := viewer.body_label.get_parent() as ScrollContainer
			_check(viewer.body_label.is_visible_in_tree() and panel.encloses(scroll.get_global_rect())
				and viewer.footer_label.is_visible_in_tree() and panel.encloses(viewer.footer_label.get_global_rect()),
				"%s shows the body and footer" % id)
			if id == "tape_register":
				var ruler := viewer.find_child("TapeCadenceRuler", true, false) as Label
				_check(ruler != null and ruler.is_visible_in_tree() and panel.encloses(ruler.get_global_rect())
					and ruler.text.contains("[ 2 ]   [ 5 ]"),
					"Raised tape shows the cadence ruler inside the card")
		viewer.close_document()
		await viewer._motion_tween.finished
		await process_frame

func _check_seated_hud(office: M1OfficeController) -> void:
	var station := office.get_node("SeatedStationController") as SeatedStationController
	var intro := office.get_node_or_null("IntroCard") as IntroCard
	if intro != null:
		intro.skip_immediately()
	station.activate_station()
	station.set_process(false)
	var area := office.get_viewport().get_visible_rect()
	var door := station._btn_down
	var strip := station.get_node("ControlsStrip") as Label
	var tooltip := station.get_node("CursorTooltip") as PanelContainer
	var target := Interactable.new()
	target.name = "AmendInteractable"
	office.add_child(target)
	for locale in ["ru", "en"]:
		GameLocale.lock_language_for_test(locale)
		station.refresh_locale()
		station._pointer_inside = true
		station._mouse_pos = Vector2(area.get_center().x, area.end.y - 1)
		station._hovered_target = target
		station._update_tooltip_visual()
		await process_frame
		var door_rect := door.get_global_rect()
		var strip_rect := strip.get_global_rect()
		var tip_rect := tooltip.get_global_rect()
		print("HUD ", locale, " door=", door_rect, " controls=", strip_rect, " tip=", tip_rect)
		_check(door.visible and strip.visible and tooltip.visible and area.encloses(tip_rect) and area.encloses(strip_rect)
			and not door_rect.intersects(strip_rect) and not tip_rect.intersects(strip_rect)
			and not tip_rect.intersects(door_rect), "Seated door, controls and cursor tooltip do not overlap (%s)" % locale)

	station._clear_cursor_target()
	target.queue_free()

func _check_late_guidance(office: M1OfficeController, guidance: NightGuidanceController) -> void:
	var director := office.shift_director
	var session := office.session_controller
	director._slot_index = 1
	director._phase = ShiftDirector.Phase.CALLING
	_check(guidance._work_context(session, director).is_empty(), "Second call gives no late tutorial nudge")
	director._slot_index = 2
	director._phase = ShiftDirector.Phase.AWAITING_ROUTE
	session._state = TelegraphSessionController.State.AWAITING_COMMIT
	_check(guidance._work_context(session, director).is_empty(), "The hook does not explain comparison or filing")
	guidance._drop_reaction()
	guidance._on_document_opened(TapeRegisterController.TAPE_DOC_ID)
	office.document_viewer.document_closed.emit(TapeRegisterController.TAPE_DOC_ID)
	_check(guidance._pending_reaction.is_empty(), "Folding the ruler does not prompt a pencil correction")

func _schedule(message := "MJ WATER") -> MorsePlaybackScheduleData:
	var alphabet := preload("res://data/morse/m1_american_morse_alphabet.tres")
	var profile := preload("res://data/morse/m1_morse_playback_profile.tres")
	var sequence := AmericanMorseEncoder.new().encode(message, alphabet)
	return MorseScheduleCompiler.new().compile(sequence, profile)

func _check(ok: bool, title: String) -> void:
	_fails += int(not ok)
	print("  %s: %s" % ["PASS" if ok else "FAIL", title])
