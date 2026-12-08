extends SceneTree

const OFFICE := preload("res://scenes/office/m1_office.tscn")
const State := TelegraphSessionController.State
const Phase := ShiftDirector.Phase
const View := SeatedStationController.View
var _office: M1OfficeController
var _director: ShiftDirector
var _session: TelegraphSessionController
var _rules: WireDispatchRules
var _coach: KeyRhythmIndicator
var _notice: DispatcherCitationNotice
var _station: SeatedStationController
var _sender: OperatorKeySender
var _world: WorldStateStore
var _campaign: CampaignStateStore
var _failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1920, 1080)
	MainMenu.clear_state()
	_world = root.get_node("WorldState") as WorldStateStore
	_campaign = root.get_node("CampaignState") as CampaignStateStore
	_campaign.day_index = 2
	IntroCard.spare_next_card = true
	_office = OFFICE.instantiate() as M1OfficeController
	root.add_child(_office)
	await process_frame
	_office.apply_presentation_mode(1)
	_check((_office.get_viewport() as SubViewport).size == root.size
		and _office.get_viewport().size_2d_override == ReadabilityPolicy.UI_SIZE, "Production OfficeFrame has native output and a 1280×720 logical canvas")
	_director = _office.shift_director
	_session = _office.session_controller
	_notice = _office.get_node("DispatcherCitationNotice") as DispatcherCitationNotice
	_coach = _office.get_node("KeyRhythmIndicator") as KeyRhythmIndicator
	_rules = _office.get_node("WireDispatchRules") as WireDispatchRules
	_station = _office.get_node("SeatedStationController") as SeatedStationController
	_sender = _office.get_node("OperatorKeySender") as OperatorKeySender
	_check(_office.find_child("Lesson", true, false) == null, "No teacher banner")
	_check(_office.find_child("InstrumentAccent", true, false) == null, "No flashing teaching light")
	_check(_office.find_child("DivisionAlert", true, false) == null, "No citation banner")
	_check(_office.find_child("CitationSlip", true, false) == null, "No duplicate citation on memo board")
	for node in [_director, _session, _coach, _notice, _sender]:
		node.set_process(false)
	_session.scheduler.auto_process = false
	_office.get_node("ShiftArrival").skip_immediately()
	_office.get_node("HankPrologueBriefing")._finish()
	_office.get_node("LampLife").set_wick_immediate(1.0)
	_office.operator_seat.sit_duration = 0.0
	_office.operator_seat.approach_duration = 0.0
	_office.operator_seat.sit()
	await physics_frame
	await physics_frame
	await process_frame
	GameLocale.lock_language_for_test("en")
	_director._advance_to_slot(0)
	_session._set_state(State.VERIFYING)
	_session.mark_transcript_verified()
	_check(_session.submit_routing_decision("CLEAR EAST"), "Train 14 routes after inspection")
	_check(_office.copy_commit_desk.commit_option(&"file_as_copied"), "Filed train copy")
	_check(is_equal_approx(_rules.ack_remaining, 14.0), "Night 2 has a 14-second acknowledgement")
	_tap(0.10, ".", "")
	_tap(0.10, ".", ".")
	_receipt("I")
	var knowledge := root.get_node("KnowledgeState") as KnowledgeStateStore
	_check(knowledge.knows(&"a2_acknowledged_n2_train_14_clear"), "Decoded I reaches dispatch")
	_rules.advance(0.1)
	_session.scheduler.advance_time(60.0)
	_director._advance_to_slot(3)
	_session._set_state(State.VERIFYING)
	_tap(0.30, "-", "")
	_tap(0.10, ".", "-")
	_tap(0.30, "-", "-.")
	_receipt("K")
	_check(knowledge.knows(&"a2_checked_n2_bogus_mj_hold"), "Decoded K queries the MJ order")
	await _test_overlay_layout()
	await _test_citations()
	_office.queue_free()
	await process_frame
	quit(int(_failures > 0))

func _test_citations() -> void:
	_rules.advance(0.1)
	_session.scheduler.advance_time(60.0)
	var target := _notice.get_node("CitationNoticeInteractable") as Interactable
	var pin := _notice.get_node("BillSpikeHardware/SpikePin") as MeshInstance3D
	_check(not target.enabled and _notice._stack.get_child_count() == 0 and pin.is_visible_in_tree(),
		"Empty spike is visible but has no citation target at shift start")
	var count: Array[int] = []
	_notice.citation_spiked.connect(func(total: int) -> void: count.append(total))
	_misroute(2, true)
	_misroute(3, false)
	_check(count == [1, 2], "Exactly one contact event per audit slip")
	_check(_notice.global_position.is_equal_approx(Vector3(-2.12, 0.750, -1.78)), "Form 44-B sits on BillSpike axis")
	var lower := _notice._stack.get_child(0) as Node3D
	var upper := _notice._stack.get_child(1) as Node3D
	_check(is_equal_approx(upper.position.y - lower.position.y, 0.0018), "Second citation stacks 1.8 mm higher")
	var hole := lower.get_node("SpikeHole") as Node3D
	_check(lower.global_position.y <= 0.763 and is_equal_approx(lower.position.y, DispatcherCitationNotice.BASE_SLIP_Y),
		"The first slip rests on the bushing")
	_check(Vector2(hole.global_position.x, hole.global_position.z).is_equal_approx(
		Vector2(pin.global_position.x, pin.global_position.z)), "The steel pin passes through the center of the hole")
	_check(upper.get_node_or_null("SpikeHole") != null and lower.rotation.y != upper.rotation.y, "Punched slips fan out")
	await physics_frame
	await physics_frame
	_office.player._update_camera_pose()
	var cam := _office.player.camera
	var point := cam.unproject_position(target.global_position)
	_station._pointer_inside = true
	_station._hovering_nav = false
	_station._mouse_pos = point * _station.get_viewport().get_visible_rect().size / cam.get_viewport().get_visible_rect().size
	_station._update_mouse_raycast()
	_check(cam.get_viewport().get_visible_rect().has_point(point) and _station._hovered_target == target,
		"Seated DESK cursor reaches BillSpike")
	var viewer := _office.document_viewer
	for language in ["en", "ru"]:
		GameLocale.lock_language_for_test(language)
		_office.refresh_locale()
		target.interact()
		_check(viewer.is_open() and viewer.get_current_doc_id() == DispatcherCitationNotice.DOC_ID,
			"Citation opens as a native document (%s)" % language)
		await create_timer(viewer.open_duration + 0.02).timeout
		_check((viewer.get_node("Backdrop") as ColorRect).color.a <= 0.60, "Citation keeps the desk visible")
		var label := viewer.body_label
		_check(label.text.contains("WORK 14 WEST") and label.text.contains("— · — (K)") and label.text.contains("−50¢"),
			"The audit names both exact errors and charges (%s)" % language)
		var bar := label.get_v_scroll_bar()
		bar.value = bar.max_value
		var scroll := bar.value
		await process_frame
		await process_frame
		_check(scroll > 0.0 and bar.value == scroll, "Multi-entry audit retains its scroll (%s)" % language)
		viewer.close_document()

func _misroute(slot: int, occupied: bool) -> void:
	_director._advance_to_slot(slot)
	_rules._set_block(occupied)
	_session._set_state(State.VERIFYING)
	_session.mark_transcript_verified()
	_check(_session.submit_routing_decision("CLEAR EAST"), "Sent wrong route on slot %d" % slot)
	var count := _notice._entries.size()
	_rules.advance(1.99)
	_check(_notice._entries.size() == count, "No citation before the two-second alarm")
	_rules._set_block(false)
	_rules.advance(0.02)
	_check(_notice._entries.size() == count + 1, "Alarm delivers one audit entry")
	_session.scheduler.advance_time(60.0)
func _tap(length: float, glyph: String, buffered: String) -> void:
	_sender._unhandled_input(_space(true))
	_sender._process(length)
	_coach.advance(0.0)
	var snapshot := _sender.rhythm_snapshot()
	var printed := glyph.replace(".", "·").replace("-", "—")
	_check(snapshot.is_keying and snapshot.symbols == buffered and (snapshot.hold_ratio >= 1.0) == (glyph == "-")
		and _coach._rhythm.visible and _coach._marks.text.ends_with(printed), "Live key renders %s before release" % printed)
	_sender._unhandled_input(_space(false))
	_sender._process(0.10)
	_check(_sender.rhythm_snapshot().symbols == buffered + glyph, "Released %s remains in the buffer" % printed)

func _receipt(code: String) -> void:
	_sender._process(0.73)
	_coach.advance(0.0)
	_check(_sender.rhythm_snapshot().decoded == code and _coach._rhythm.visible and _coach._marks.text.contains("SENT: " + code),
		"Decoded %s gets a live receipt" % code)
	_sender._process(1.21)
	_coach.advance(0.0)
	_check(_sender.rhythm_snapshot().decoded.is_empty() and not _coach._rhythm.visible, "Receipt clears after 1.2 seconds")

func _space(down: bool) -> InputEventKey:
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = down
	return key

func _test_overlay_layout() -> void:
	var murmur := (_office.get_node("MurmurCaption") as MurmurCaption)._label
	_rules._checks.erase("n2_bogus_mj_hold")
	var viewport := _office.get_viewport().get_visible_rect()
	_rules.advance(0.1)
	_session.scheduler.advance_time(60.0)
	for language in ["ru", "en"]:
		GameLocale.lock_language_for_test(language)
		_office.refresh_locale()
		for length in [0.10, 0.30]:
			_sender._unhandled_input(_space(true))
			_sender._process(length)
			_coach.advance(0.0)
			await process_frame
			await process_frame
			var pill := _coach._rhythm.get_global_rect()
			var clear := _coach._rhythm.visible and viewport.encloses(pill) and pill.position.x >= 640
			for item: Control in [murmur, _station._btn_stand, _station._btn_down, _station._controls_label]:
				clear = clear and not pill.intersects(item.get_global_rect())
			_check(clear, "Bottom-right rhythm pill is clear of live controls (%s): %s" % [language, pill])
			var track := _coach._rhythm.find_child("HoldMeterTrack", true, false) as Control
			var fill := track.get_node_or_null("Fill") as ColorRect if track != null else null
			var tick := track.get_node_or_null("DashThreshold") as ColorRect if track != null else null
			var dash: bool = length > 0.2
			var expected := Color("efb04e") if dash else Color("d8c394")
			_check(track != null and track.visible and fill != null and tick != null
				and is_equal_approx(tick.position.x + tick.size.x * 0.5, track.size.x * 0.5)
				and (fill.size.x >= track.size.x * 0.5) == dash and fill.color == expected,
				"Meter crosses its midpoint and changes ink at the dash threshold (%.2fs, %s)" % [length, language])
			_sender._unhandled_input(_space(false))
			_sender._process(0.83)
			_coach.advance(0.0)
			_check(track != null and not track.visible, "A released key hides the hold track (%s)" % language)

func _check(ok: bool, message: String) -> void:
	_failures += int(not ok)
	print("  %s: %s" % ["PASS" if ok else "FAIL", message])
