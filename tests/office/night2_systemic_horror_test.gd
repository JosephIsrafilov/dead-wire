extends SceneTree

const RULER := preload("res://scripts/telegraph/ui/tape_cadence_ruler.gd")
const SAVE := "user://night2_systemic_horror_test.json"
var _failed := false
var _office: M1OfficeController
var _session: TelegraphSessionController
var _director: ShiftDirector
var _profile: NightShiftProfile

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	var world := root.get_node("WorldState") as WorldStateStore
	var knowledge := root.get_node("KnowledgeState") as KnowledgeStateStore
	campaign.reset_for_new_game()
	world.reset_for_new_game()
	knowledge.reset_for_new_game()
	world.set_fact(&"train_17_routed_clear", true)
	knowledge.learn(&"copied_baseline_train_17")
	campaign.wallet_cents = 325
	campaign.complete_sleep_to_day(world, knowledge, "")
	campaign.washed_face_today = true
	campaign.add_pocket_item(&"flint_tonic")
	change_scene_to_file("res://scenes/town/interiors/boarding_house_room.tscn")
	await scene_changed
	var room := current_scene as BoardingHouseRoomController
	GameLocale.lock_language_for_test("en")
	room.refresh_locale()
	_check(room.room_builder.get_room_interactable(&"bed").get_prompt().contains("Night 2"), "Bed offers Night 2 in EN")
	GameLocale.lock_language_for_test("ru")
	room.refresh_locale()
	_check(room.room_builder.get_room_interactable(&"bed").get_prompt().contains("Ночь 2"), "Bed offers Night 2 in RU")
	if not room.begin_next_night_watch(SAVE):
		_check(false, "The bed starts the next watch")
		quit(1)
		return
	await scene_changed
	_office = current_scene as M1OfficeController
	if _office == null or _office.session_controller == null:
		_check(false, "Night 2 loads the production office")
		quit(1)
		return
	await process_frame
	await process_frame
	_session = _office.session_controller
	_director = _office.shift_director
	_profile = _office.get_node("NightShiftProfile") as NightShiftProfile
	_check(campaign.phase == CampaignStateStore.PHASE_NIGHT and campaign.day_index == 2, "The room starts Night 2")
	_check(not campaign.slept_after_shift and not campaign.washed_face_today
		and campaign.pending_spawn_point == &"depot_south", "Night reset clears daily flags only")
	_check(not _office.get_node("IntroCard").is_running(), "Night 1 intro is skipped")
	_check(not _office.get_node("HankPrologueBriefing").owns_arrival_caption(), "Hank has no Night 2 briefing")
	_check(campaign.wallet_cents == 325 and campaign.has_pocket_item(&"flint_tonic"), "Wallet and pocket cross the scene")
	var disk := CampaignStateStore.new()
	var disk_world := WorldStateStore.new()
	var disk_knowledge := KnowledgeStateStore.new()
	_check(disk.load_from_disk(disk_world, disk_knowledge, SAVE) and disk.day_index == 2
		and disk.wallet_cents == 325 and disk.has_pocket_item(&"flint_tonic"), "Night 2 checkpoint reached disk")
	_check(disk_world.get_fact(&"train_17_routed_clear", false) and disk_knowledge.knows(&"copied_baseline_train_17")
		and not disk_knowledge.knows(&"train_17_routed_clear"), "Disk preserves separate objective and learned state")
	disk.free()
	disk_world.free()
	disk_knowledge.free()
	_check_messages()
	_check(TelegraphCodeGloss.tonight_rules_text(true).contains("MJ")
		and not TelegraphCodeGloss.tonight_rules_text(true).contains("17"), "The companion card no longer briefs Train 17")
	var sightings: Array[int] = []
	_office.window_observation.event_started.connect(func() -> void: sightings.append(1))
	_check_cramp(campaign)
	var tension := _office.get_node("TensionDirector") as TensionDirector
	var meter := _office.get_node("StationGalvanometer") as StationGalvanometer
	var drone := _office.get_node("ShepardWireDrone") as ShepardWireDrone
	_check(drone.players.size() == 3, "Shepard drone has three live layers")
	drone.phase = 0.9999
	drone.advance(0.0)
	var before := drone.players[0].volume_db
	drone.advance(0.0058)
	_check(is_equal_approx(before, drone.players[0].volume_db), "The wrapping layer crosses at silence")
	_check(campaign.compute_shift_wage(world) == 175, "Night 2 base: $1.75, ignoring Night 1 facts")
	_office.operator_seat.approach_duration = 0.0
	_office.operator_seat.sit_duration = 0.0
	_check(_office.operator_seat.sit(), "Elias sits to work the production key")
	await process_frame
	_check(_office.operator_seat.is_settled(), "Elias has settled at the desk")
	_press_live_key()
	_check(_director.get_phase() == ShiftDirector.Phase.WAITING, "The production key opens the line")
	_check_meter(tension, meter)
	_check_drift(tension)
	var chatter: Array[String] = []
	_director.foreign_traffic_heard.connect(func(text: String) -> void: chatter.append(text))
	if not _receive_and_file("CLEAR EAST", &"file_as_copied"):
		quit(1)
		return
	if not _receive_and_file("HOLD", &"file_as_copied") or not _receive_and_file("CLEAR EAST", &"file_as_copied"):
		quit(1)
		return
	for tick in 240:
		if _director.get_slot_index() >= 3:
			break
		_advance(0.25)
	_advance(10.0)
	_check(_profile.knock_beats_played == [0.0, 0.24, 0.62], "Before the false call the floor rhythm is short–long–short")
	_check(world.get_fact(&"night2_triple_knock_occurred", false) and knowledge.knows(&"heard_night2_triple_knock")
		and not knowledge.knows(&"night2_triple_knock_occurred")
		and not world.has_fact(&"heard_night2_triple_knock"), "Floor knock stores reality and memory separately")
	meter.potential = 0.21
	meter.advance(0.0)
	var first_mark: Array[float] = []
	_session.scheduler.timing_event_started.connect(func(_event: MorseScheduledEvent) -> void:
		if first_mark.is_empty():
			first_mark.append(_session.sounder.volume_offset_db))
	if not _receive_and_file("HOLD", &"file_as_copied"):
		quit(1)
		return
	_check(first_mark == [0.0], "First critical mark uses unattenuated foley")
	_check(campaign.compute_shift_wage(world) == 200, "Two correctly routed and filed copies: $2.00")
	world.set_fact(&"n2_train_14_copy_unfiled", true)
	world.set_fact(&"n2_bogus_mj_copy_unfiled", true)
	_check(campaign.compute_shift_wage(world) == 125, "Two citations: $1.25 with no clean bonus")
	world.set_fact(&"n2_train_14_copy_unfiled", false)
	world.set_fact(&"n2_bogus_mj_copy_unfiled", false)
	var register := _session.get_tape_register()
	register.wind()
	register._advance_winding(2.0)
	if not _receive():
		quit(1)
		return
	_check(chatter == ["RS DN WORK 14 WEST", "DN RS 14 IN"], "Both booked party-line takes actually play")
	_check(_session.transcript_paper.get_display_text().contains("DN LINE 4 HEARD"), "The pen writes all five HEARD letters")
	var counts := RULER.latest_fed_counts(register)
	_check(not counts.is_empty() and counts[-1] == 4, "The physical tape has four last-word groups, not five")
	_check(_session.submit_amendment("DEAD"), "The hook accepts a DEAD amendment")
	_advance(55.0)
	_check(_profile.knock_beats_played == [0.0, 0.24, 0.62, 0.0, 0.24, 0.62], "Floor knocks return after the hook reply")
	var count_card := _office.get_node("TelegramFlashCard") as TelegramFlashCard
	_check(count_card.queued_count() == 1, "Exactly one Night 2 card is queued by the second triple knock")
	count_card.advance(0.04)
	_check(count_card.last_shown_text == "·  —  ·" and count_card.clicks_played == 1,
		"The quiet wire permits the Night 2 rhythm card and a single relay click")
	_check(sightings.is_empty() and not _office.window_observation.is_active and not world.has_fact(&"stage_a_figure_stood")
		and not world.has_fact(&"silence_three_figure_stood"), "The window stays empty across the full route")
	_check(world.get_fact(&"n2_hook_filed_dead", false) and knowledge.knows(&"committed_dead_n2_hook"),
		"An amendment writes distinct attributed facts")
	_check(_office.dawn_evidence.is_revealed() and _office.dawn_evidence.get_document_text().contains("DEAD"),
		"Dawn handover reports what Elias filed")
	_check(_director.is_shift_over(), "The wire closes after the hook")
	_check(_office.shift_end_card.continue_to_dawn(SAVE), "The end card opens the production dawn scene")
	await scene_changed
	_office = null
	_session = null
	_director = null
	_profile = null
	_check(current_scene.scene_file_path.ends_with("black_creek_exterior.tscn") and campaign.day_index == 2
		and campaign.phase == CampaignStateStore.PHASE_DAWN_WALK, "Dawn is Day 2, not a replay of Day 1")
	_check(campaign.wallet_cents == 525 and campaign.last_shift_wage_cents == 200, "Dawn pays the completed watch once")
	_check(FileAccess.get_file_as_string("res://scripts/office/m1_office_controller.gd").split("\n").size() <= 997,
		"Office controller stays at or below the 996-line budget")
	await _check_night_one(campaign)
	var scene := current_scene
	if is_instance_valid(scene):
		current_scene = null
		scene.get_parent().remove_child(scene)
		scene.free()
	for _frame in 3:
		await process_frame
	GameLocale.clear_test_override()
	quit(int(_failed))

func _check_night_one(campaign: CampaignStateStore) -> void:
	campaign.reset_for_new_game()
	if change_scene_to_file("res://scenes/office/m1_office.tscn") != OK:
		_check(false, "Night 1 office loads after dawn")
		return
	await scene_changed
	var night_one := current_scene as M1OfficeController
	if current_scene is SubViewportContainer:
		night_one = current_scene.get_node_or_null("OfficeFrame/M1Office") as M1OfficeController
	if night_one == null:
		_check(false, "Night 1 office loads after dawn")
		return
	await process_frame
	await process_frame
	var battery := night_one.get_node("StationGalvanometer") as StationGalvanometer
	var tension := night_one.get_node("TensionDirector") as TensionDirector
	var drone := night_one.get_node("ShepardWireDrone") as ShepardWireDrone
	_check(not tension.enabled and drone.players.is_empty() and battery.potential == 1.0
		and not battery.interactable.is_actionable, "Night 1 retains only the passive wall instrument")
	_check(night_one.session_controller.telegraph_key.cramp_delay_seconds == 0.0
		and night_one.get_scenario_list()[0].scenario_id == "baseline_train_17",
		"Night 1 keeps the original key and booked traffic")

func _check_messages() -> void:
	var ids := PackedStringArray()
	var chord := AmericanMorseEncoder.new()
	var texts := PackedStringArray()
	for scenario in _office.get_scenario_list():
		ids.append(scenario.scenario_id)
		_check(scenario.get_validation_errors().is_empty(), "Valid schema and glyph cues: " + scenario.scenario_id)
		var trans := scenario.transmission_data
		texts.append_array([trans.true_message, trans.elias_perception, trans.written_transcript])
		if not scenario.misroute_wire_signal.is_empty():
			texts.append(scenario.misroute_wire_signal)
		for reply in scenario.wire_reply_by_outcome.values():
			texts.append(reply)
	_check(ids == PackedStringArray(["n2_train_14_clear", "a2_n2_work_block", "a2_n2_mail_one", "n2_bogus_mj_hold", "n2_hook_dead_heard"]),
		"Production office loads the five Night 2 slots")
	for text in _director.party_line_by_slot.values():
		texts.append(text)
	for text in texts:
		var seq := chord.encode(text, _director.alphabet)
		var marks := 0
		for symbol in text.replace(" ", ""):
			var letter := _director.alphabet.get_sequence(symbol)
			if letter != null:
				marks += letter.events.size()
		var separators := text.replace(" ", "").length() - 1
		_check(seq != null and seq.events.size() == marks + separators, "Every symbol encodes: " + text)

func _check_cramp(campaign: CampaignStateStore) -> void:
	var cramp := _office.get_node("GlassArmCramp") as GlassArmCramp
	var key := _session.telegraph_key
	_check(GlassArmCramp.delay_for(1, 0, 1.0) == 0.0, "Night 1 keeps an immediate key")
	_check(is_equal_approx(key.cramp_delay_seconds, 0.18), "Tonic reduces the delay to 0.18 seconds")
	campaign.add_pocket_item(&"pipe_tobacco")
	cramp.refresh_delay()
	_check(is_equal_approx(key.cramp_delay_seconds, 0.06), "Two remedies reduce the delay to 0.06 seconds")
	campaign.pocket_items.clear()
	cramp.refresh_delay()
	_check(is_equal_approx(key.cramp_delay_seconds, 0.42), "Without remedies the delay is 0.42 seconds")
	var detached := TelegraphKey.new()
	var presses: Array[int] = []
	detached.key_pressed.connect(func() -> void: presses.append(1))
	detached.cramp_delay_seconds = key.cramp_delay_seconds
	detached.press()
	detached.advance_cramp(0.14)
	detached.press()
	detached.advance_cramp(0.27)
	_check(presses.is_empty(), "Neither press contacts the key early")
	detached.advance_cramp(0.01)
	_check(presses.size() == 1, "First queued press makes one honest contact")
	detached.advance_cramp(0.14)
	detached.advance_cramp(1.0)
	_check(presses.size() == 2, "Second queued press is not dropped or duplicated")
	detached.free()

func _check_meter(tension: TensionDirector, meter: StationGalvanometer) -> void:
	tension.menace = 0.71
	meter.advance(19.0)
	_check(meter.potential < 0.35 and meter.interactable.is_actionable and _session.sounder.volume_offset_db < 0,
		"Pressure drains the meter and attenuates noncritical sound")
	meter.interactable.interact()
	_check(meter.potential == 1.0 and is_equal_approx(tension.menace, 0.45)
		and not meter.interactable.is_actionable, "Rheostat restores the battery and relieves menace")

func _check_drift(tension: TensionDirector) -> void:
	var player := _office.player
	var camera := player.camera
	var original_pose := camera.global_transform
	_office.get_node("ShiftArrival").skip_immediately()
	camera.look_at(camera.global_position + Vector3(0, -0.4, 1))
	tension._restore_fov()
	var before := camera.fov
	var time := _director.get_station_hours()
	player.seated_station_mode = true
	_director._station_display_hours = 27.25
	tension.menace = 0.65
	tension.advance(2.0)
	_check(camera.fov < before and camera.fov >= before - 3.2, "After 03:00 the settled seated lens narrows within bounds")
	camera.look_at(tension.window.global_position)
	tension.advance(0.1)
	_check(is_equal_approx(camera.fov, before), "Looking at the window restores the exact base field of view")
	camera.look_at(camera.global_position + Vector3(0, -0.4, 1))
	tension.advance(2.0)
	player.seated_station_mode = false
	tension.advance(0.1)
	_check(is_equal_approx(camera.fov, before), "Standing restores the exact base field of view")
	camera.global_transform = original_pose
	_director._station_display_hours = time

func _receive() -> bool:
	for tick in 240:
		if _director.get_phase() == ShiftDirector.Phase.CALLING:
			break
		_advance(0.25)
	if _director.get_phase() != ShiftDirector.Phase.CALLING:
		return _check(false, "The next slot reaches CALLING")
	var drone := _office.get_node("ShepardWireDrone") as ShepardWireDrone
	_check(drone.players[1].volume_db <= ShepardWireDrone.DUCK_DB - 21.0, "Live Morse immediately ducks Shepard")
	_press_live_key()
	_advance(_director.get_answer_total_seconds() + 0.25)
	if not _session.scheduler.is_playing():
		return _check(false, "Production scheduler receives the telegram")
	_advance(_session.scheduler.get_total_duration_seconds() + 0.5)
	var guard := 0
	while _session.transcript_paper.is_copy_in_progress() and guard < 120:
		_advance(0.25)
		guard += 1
	return _check(_session.mark_transcript_verified(), "Verify the completed written copy")

func _receive_and_file(route: String, action: StringName) -> bool:
	if not _receive():
		return false
	if not _check(_session.submit_routing_decision(route), "Send order: " + route):
		return false
	if not _check(_session.submit_commit(action), "File the verified copy"):
		return false
	while _session.get_state() == TelegraphSessionController.State.CONSEQUENCE:
		_advance(0.25)
	return true

func _press_live_key() -> void:
	var key := _session.telegraph_key
	key.press()
	key.advance_cramp(key.cramp_delay_seconds)

func _advance(seconds: float) -> void:
	var left := seconds
	while left > 0.000001:
		var delta := minf(left, 0.05)
		_session.scheduler.advance_time(delta)
		_session._process(delta)
		_session.transcript_paper.advance_paper(delta)
		_director.advance(delta)
		_profile.advance(delta)
		left -= delta

func _check(ok: bool, message: String) -> bool:
	print("  %s: %s" % ["PASS" if ok else "FAIL", message])
	_failed = _failed or not ok
	return ok
