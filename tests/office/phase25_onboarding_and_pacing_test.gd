extends SceneTree

const OFFICE := preload("res://scenes/office/m1_office.tscn")
const STAGE_A2 := preload("res://tests/office/stage_a2_tactical_shift_test.gd")
const STREET := preload("res://scripts/town/street_life_director.gd")
const V := SeatedStationController.View
const PHASE := ShiftDirector.Phase
const STATE := TelegraphSessionController.State
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	campaign.reset_for_new_game()
	var office := await spawn_office()
	var board := office.get_node("TrackBlockBoard") as TrackBlockBoard
	check(not board.visible and not board.get_node("KeyCodePlate").is_visible_in_tree(), "Night 1 hides both props")
	for pin in board.pin_targets:
		check(not pin.enabled and pin.collision_layer == 0 and not ray_hits(pin), "Hidden peg cannot intercept a click")
	var lamp := office.get_node("LampLife") as LampLife
	var station := office.get_node("SeatedStationController") as SeatedStationController
	var director := office.shift_director
	var session := office.session_controller
	for language in ["ru", "en"]:
		GameLocale.lock_language_for_test(language)
		office.refresh_locale()
		lamp.set_wick_immediate(0.3)
		check(duty_has(office, V.DESK, "Зажгите лампу на столе", "oil lamp on the desk"), "Lamp teaches the first step " + language)
		lamp.set_wick_immediate(1.0)
		check(duty_has(office, V.DESK, "Откройте линию ключом справа", "key on the right"), "Key teaches the next step " + language)
		check(office.routing_board.get_interactable().get_prompt().contains(
			GameLocale.pick("ждёт принятую телеграмму", "awaits a received telegram")), "Lever explains idle state " + language)
		office.routing_board.set_awaiting_route(true)
		for stop in ["Clear", "Hold"]:
			var target := office.routing_board.get_node(stop + "StopInteractable") as Interactable
			check(target.enabled and target.get_prompt().ends_with("1]" if stop == "Clear" else "2]"),
				"Pending lever labels " + stop + " " + language)
		office.routing_board.set_awaiting_route(false)
		director._slot_index = 0
		director._phase = PHASE.CALLING
		check(duty_has(office, V.DESK, "ВЫЗОВ НА ЛИНИИ", "INCOMING CALL"), "Slot 0 call " + language)
		director._phase = PHASE.RECEIVING
		for state in [STATE.RECEIVING, STATE.COPYING]:
			session._state = state
			check(duty_has(office, V.DESK, "Слушайте клопфер", "Listen to the sounder"), "Copying keeps its step " + language)
		session._state = STATE.VERIFYING
		check(duty_has(office, V.DESK, "в центре стола", "middle of the desk"), "Slot 0 verification " + language)
		session._state = STATE.AWAITING_ROUTE
		check(duty_has(office, V.DESK, "№ 17", "NO. 17") and duty_has(office, V.LEFT_SIGNAL, "правый паз «ПРОПУСТИТЬ»", "right stop: CLEAR EAST"),
			"Slot 0 takes the player from desk to clear notch " + language)
		session._state = STATE.AWAITING_COMMIT
		check(duty_has(office, V.RIGHT_FILING, "Оригинал", "Original"), "Filing explains the actual plate " + language)
		director._slot_index = 1
		session._state = STATE.VERIFYING
		office.document_viewer.open_document("transcript_paper", "Form 19", "BC FREIGHT 71 EAST")
		var timetable_button := office.document_viewer.get_form_action_bar().get_node("FormTimetableButton") as Button
		check(timetable_button.is_visible_in_tree() and timetable_button.text == GameLocale.pick("[T] Расписание", "[T] Timetable"),
			"Freight copy offers the real timetable " + language)
		timetable_button.pressed.emit()
		check(office.document_viewer.get_current_doc_id() == "timetable_card", "Freight copy opens the wall timetable " + language)
		office.document_viewer.close_document()
		office.document_viewer._finish_put_down()
		check(duty_has(office, V.DESK, "№ 71 по Приказу 44", "No. 71 under Order 44"), "Slot 1 teaches verification " + language)
		session._state = STATE.AWAITING_ROUTE
		check(duty_has(office, V.DESK, "Приказ 44", "Order 44") and duty_has(office, V.LEFT_SIGNAL, "[1] ПРОПУСТИТЬ · [2]", "[1] CLEAR · [2]"),
			"Slot 1 teaches how to choose " + language)
		director._slot_index = 2
		session._state = STATE.AWAITING_COMMIT
		var copy := SeatedHudCopy.duty_texts(office, V.DESK, V)
		var hud := str(copy).to_upper()
		check(copy.primary.contains("[D]") and copy.sub.contains(GameLocale.pick("Перо", "pen"))
			and copy.rail.ends_with(GameLocale.pick("ВНЕПЛАНОВАЯ", "UNSCHEDULED")), "Unscheduled filing and rail " + language)
		for forbidden in ["WATER", "WATCHER", "ПЕРЕГОН (ПАМЯТКА)", "BLOCK MEMO"]:
			check(not hud.contains(forbidden), "No unscheduled spoiler: %s (%s)" % [forbidden, language])
		director._phase = PHASE.PRE_SHIFT
		director._slot_index = -1
		session._state = STATE.IDLE
	station._refresh_overlay_hud()
	var controls := station._controls_label
	var rhythm := office.get_node("KeyRhythmIndicator")._rhythm as Control
	check(controls.visible and controls.anchor_top == 0.0 and controls.anchor_right == 1.0
		and controls.offset_top == 14.0 and controls.offset_right == -16.0
		and not controls.get_global_rect().intersects(rhythm.get_global_rect()), "Controls live top-right, clear of key rhythm")
	station.switch_view(V.LEFT_SIGNAL)
	station._refresh_overlay_hud()
	check(not controls.visible and station._btn_up.visible, "Return-to-desk button owns top-right off DESK")
	var guide := office.get_node("NightGuidance") as NightGuidanceController
	guide.set_context(&"open_line", false)
	guide.advance_guidance(10.0)
	check(guide.current_text.is_empty(), "Night 1 seated guidance does not double the DutyStrip")
	guide.repeat_current()
	check(guide.current_text.is_empty(), "F1 does not repeat a seated procedure already shown on DutyStrip")
	var murmur := office.get_node("MurmurCaption") as MurmurCaption
	murmur.show_outside_line("Тест / Test")
	guide._refresh_visible_context()
	guide.repeat_current()
	check(murmur.is_visible_on_screen() and guide.current_text.is_empty(),
		"A visible murmur clears guidance and blocks F1 from stacking a second caption")
	var hank := office.get_node("HankPrologueBriefing")
	hank.trigger_for_test()
	hank._process(2.21)
	office.document_viewer.open_document("timetable_card", "Timetable", "Order 44")
	check(hank.is_active() and not hank.completed, "Reading does not interrupt Hank")
	office.shift_director.shift_opened.emit()
	check(not hank.is_active(), "Opening the wire interrupts Hank")
	await clear_office(office)

	campaign.day_index = 2
	office = await spawn_office()
	guide = office.get_node("NightGuidance") as NightGuidanceController
	guide._refresh_visible_context()
	guide.advance_guidance(10.0)
	guide.repeat_current()
	check(office.shift_director.get_phase() == PHASE.PRE_SHIFT and guide._context == &""
		and guide.current_text.is_empty(), "Night 2 seated PRE_SHIFT offers no open_line lesson")
	board = office.get_node("TrackBlockBoard") as TrackBlockBoard
	var plate := board.get_node("KeyCodePlate") as Node3D
	check(board.visible and plate.is_visible_in_tree() and office.get_node("TrainSheetLog").visible,
		"Night 2 shows memo, key plate and train sheet")
	for pin in board.pin_targets:
		check(pin.enabled and ray_hits(pin), "Night 2 peg has an active ray target")
	pin_toggle(board)
	office.shift_director._phase = PHASE.WAITING
	var night_two := SeatedHudCopy.duty_texts(office, V.DESK, V)
	check(night_two.primary.begins_with("BLACK CREEK · WATCH 2") and night_two.rail.is_empty()
		and night_two.sub == "Block memo: OCCUPIED", "Night 2 HUD stays procedural")
	var hand := office.get_node("OperatorHandDirector") as OperatorHandDirector
	check(hand.state == OperatorHandDirector.HandState.IDLE_AT_KEY and not hand.model.visible,
		"Night 2 quiet idle stows the hand off-screen")
	var sight := STAGE_A2.key_code_plate_sight(office, plate, hand)
	check(sight.clear == 5, "Night 2 seated DESK sees the plate center and all four corners: %s" % [sight])
	office.session_controller.telegraph_key.begin_manual_hold()
	hand._process(0.1)
	var posed := STAGE_A2.posed_hand_bounds(hand)
	var bounds := mesh_bounds(plate)
	check(hand.state == OperatorHandDirector.HandState.KEYING and hand.model.visible and posed.has_volume()
		and not posed.intersects(bounds), "Night 2 plate does not touch the posed keying hand: %s / %s" % [bounds, posed])
	office.session_controller.telegraph_key.end_manual_hold()
	office.session_controller.telegraph_key.set_press_amount(0.0)
	hand._key_blend = 0.0
	hand._process(0.3)
	for path in ["TelegraphStation/TelegraphKey", "TelegraphStation/Sounder", "LooseProps/InkBottle"]:
		check(not bounds.intersects(mesh_bounds(office.get_node(path))), "Night 2 plate clears " + path)
	await clear_office(office)
	await check_pacing()
	GameLocale.clear_test_override()
	quit(int(failures > 0))

func check_pacing() -> void:
	check(LivingCinemaDirector.REVEAL_RATE == 36.0 and TextPacing.THOUGHT_CHARS_PER_SEC == 38.0, "Reveal rates are 36/38")
	check(TextPacing.reading_seconds("A") == 6.5 and TextPacing.reading_seconds("x".repeat(300)) == 13.0
		and is_equal_approx(TextPacing.reading_seconds("x".repeat(75)), 8.6), "Reading time scales and clamps")
	check(TextPacing.reveal_seconds("test") == 0.0, "Headless reveal has no letter animation")
	var caption := DawnWalkThoughts.new()
	root.add_child(caption)
	caption.set_process(false)
	caption.queue_thoughts(["First thought", "Second thought"], 1.8)
	caption.set_pacing_blocked(true)
	caption._process(20.0)
	check(caption.get_current_text().is_empty(), "A modal pauses the queued gap")
	caption.set_pacing_blocked(false)
	caption._process(1.81)
	check(caption.get_current_text() == "First thought" and caption._label.visible_characters == -1,
		"The first thought is immediately readable in headless")
	caption._process(20.0)
	check(caption.get_current_text() == "First thought", "The next thought cannot stack over the current one")
	caption._tween.custom_step(TextPacing.reading_seconds("First thought") + DawnWalkThoughts.FADE_OUT_SECONDS + 0.01)
	caption._process(1.79)
	check(caption.get_current_text().is_empty(), "The queue leaves a quiet gap after the fade")
	caption._process(0.02)
	check(caption.get_current_text() == "Second thought", "The queue advances only after hold, fade and gap")
	caption.queue_free()
	for line in STREET.BANTER:
		for translation in line:
			check(STREET.beat_seconds(translation) >= 7.0, "Street banter gives the line at least 6 s plus a beat")
	var intro := NightApproachIntro.new()
	root.add_child(intro)
	var full := true
	for i in range(66):
		intro._apply_state(7.0 + i * 0.1)
		full = full and is_equal_approx(intro._order_panel.modulate.a, 1.0)
	check(full and intro.duration_seconds == 20.5 and NightApproachIntro.SKIP_UNLOCK_SECONDS == 1.8,
		"Order 41 stays fully opaque for 6.5 s; skip unlocks at 1.8 s")
	intro.queue_free()
	var card := IntroCard.new()
	check(card.hold_seconds == 15.0, "Static intro card holds for 15 s")
	card.free()
	await process_frame

func spawn_office() -> M1OfficeController:
	IntroCard.spare_next_card = true
	var office := OFFICE.instantiate() as M1OfficeController
	root.add_child(office)
	await process_frame
	office.apply_presentation_mode(1)
	(office.get_viewport() as SubViewport).size = Vector2i(1920, 1080)
	office.get_node("ShiftArrival").skip_immediately()
	office.get_node("HankPrologueBriefing")._finish()
	office.shift_director.set_process(false)
	office.session_controller.set_process(false)
	office.operator_seat.approach_duration = 0.0
	office.operator_seat.sit_duration = 0.0
	check(office.operator_seat.sit(), "Seat enters the real workstation")
	await physics_frame
	await physics_frame
	await process_frame
	return office

func clear_office(office: M1OfficeController) -> void:
	office.get_parent().get_parent().queue_free()
	await process_frame
	await process_frame

func ray_hits(peg: Interactable) -> bool:
	var point := peg.global_position
	var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.13, point, 2)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	return peg.get_world_3d().direct_space_state.intersect_ray(query).get("collider") == peg

func pin_toggle(board: TrackBlockBoard) -> void:
	board.pin_targets[0].interact()
	check(board.is_marked_occupied(0) and not board.is_marked_occupied(1), "Night 2 memo peg toggles independently")

func mesh_bounds(node: Node3D) -> AABB:
	var result := AABB()
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if mesh.is_visible_in_tree():
			var bounds := mesh.global_transform * mesh.get_aabb()
			result = result.merge(bounds) if result.has_volume() else bounds
	return result

func duty_has(office: M1OfficeController, view: int, ru: String, en: String) -> bool:
	var text := str(SeatedHudCopy.duty_texts(office, view, V))
	return text.contains(GameLocale.pick(ru, en)) and not text.contains("Block memo") and not text.contains("Перегон (памятка)")

func check(ok: bool, text: String) -> void:
	print(("  PASS: " if ok else "  FAIL: ") + text)
	failures += int(not ok)
