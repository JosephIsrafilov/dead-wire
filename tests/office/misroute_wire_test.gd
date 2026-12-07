extends SceneTree
## A bad route is cited on the current slot, but the alarm cannot break a take
## or a hush. Read the actual schedule and make sure no second alarm is sent.
##   godot --headless --audio-driver Dummy --path . --script tests/office/misroute_wire_test.gd

var _assertions: int = 0

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	print("--- Starting Misroute Wire Test Suite ---")
	MainMenu.clear_state()
	var office: M1OfficeController = load("res://scenes/office/m1_office.tscn").instantiate()
	if not _a(office != null, "The office instantiates"): return
	IntroCard.spare_next_card = true
	root.add_child(office)
	await process_frame
	await process_frame
	office.get_node("IntroCard").skip_immediately()
	var director := office.shift_director
	var session := office.session_controller
	var scheduler := session.scheduler
	var unease := office.get_node("UneaseDirector") as UneaseDirector
	var world := root.get_node("WorldState") as WorldStateStore
	director.set_process(false)
	session.set_process(false)
	scheduler.auto_process = false
	office.operator_seat.sit_duration = 0
	office.operator_seat.approach_duration = 0
	office.operator_seat.sit()

	var encoder := AmericanMorseEncoder.new()
	var compiler := MorseScheduleCompiler.new()
	var rules := office.get_node("WireDispatchRules") as WireDispatchRules
	var sent: Array[String] = []
	rules.service_sent.connect(func(text: String) -> void: sent.append(text))

	if not _a(_work_slot(session, director, scheduler, 0, "HOLD"), "The wrong HOLD resolves the first order"): return
	if not _a(director.get_slot_index() == 0 and bool(world.get_fact(&"train_17_held_in_error", false)),
		"Wrong order records the world fact without skipping the hand-off"): return
	director.advance(1.9)
	if not _a(not scheduler.is_playing(), "No alarm before two seconds"): return
	unease.is_hushed = true
	director.advance(0.2)
	if not _a(not scheduler.is_playing(), "A hush defers the alarm"): return
	unease.is_hushed = false
	var other := _compile(director, encoder, compiler, "LINE CLOSED")
	if not _a(scheduler.start(other), "A take already owns the wire"): return
	director.advance(0.1)
	if not _a(scheduler.get_active_schedule() == other and sent.is_empty(), "Alarm never cuts another take"): return
	_play_out(scheduler)
	director.advance(0.1)
	var question := _compile(director, encoder, compiler, "WHERE IS 17")
	if not _a(scheduler.is_playing() and sent == ["WHERE IS 17"] and question != null
			and is_equal_approx(scheduler.get_total_duration_seconds(), question.total_duration_seconds),
		"On the first idle tick the division asks WHERE IS 17"): return
	_play_out(scheduler)
	for step in 800:
		if director.get_phase() == ShiftDirector.Phase.CALLING:
			break
		scheduler.advance_time(0.1)
		director.advance(0.1)
	if not _a(director.get_slot_index() == 1 and director.get_phase() == ShiftDirector.Phase.CALLING,
		"Next call waits for sign-off, the alarm and the party bulletin"): return
	if not _a(sent.count("WHERE IS 17") == 1 and not rules.block_occupied, "One alarm; the Night 1 time audit does not occupy the block"): return
	session.telegraph_key.press()
	director.advance(director.get_answer_total_seconds() + 0.05)
	if not _a(_receive_and_route(session, scheduler, "CLEAR EAST"), "The wrong CLEAR EAST resolves the freight order"): return
	if not _a(bool(world.get_fact(&"freight_cleared_in_error", false))
			and world.has_fact(&"a2_emergency_stop_attention_hold_freight"),
		"The released freight is ordered to stop before the block"): return
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	if not _a(campaign.compute_shift_wage(world) == 125, "Two old-route faults cost two citations, not four"): return
	director.advance(5.1)
	if not _a(not sent.is_empty() and sent.back() == "DN BC HOLD ALL", "Unsafe release gets the dispatcher's HOLD ALL"): return
	_play_out(scheduler)

	# --- The answers are authored data and ride the M1 alphabet ---
	var scen1: TelegraphScenarioData = ResourceLoader.load(
		"res://data/scenarios/m1_scenario_1_baseline.tres")
	var scen2: TelegraphScenarioData = ResourceLoader.load(
		"res://data/scenarios/m1_scenario_2_attention.tres")
	if not _a(scen1.misroute_wire_signal == "WHERE IS 17" \
			and scen2.misroute_wire_signal == "DN BC HOLD ALL",
		"The misroute answers are authored in the scenarios' data"): return
	if not _a(_compile(director, encoder, compiler, scen1.misroute_wire_signal) != null \
			and _compile(director, encoder, compiler, scen2.misroute_wire_signal) != null,
		"Both misroute answers ride the M1 alphabet"): return
	if not _a(scen1.get_validation_errors().is_empty() and scen2.get_validation_errors().is_empty(),
		"The routed scenarios still validate"): return

	office.queue_free()

	# --- Control: a correct route keeps the next waiting stretch silent ---
	await process_frame
	MainMenu.clear_state()
	var quiet_office: M1OfficeController = load("res://scenes/office/m1_office.tscn").instantiate()
	IntroCard.spare_next_card = true
	root.add_child(quiet_office)
	await process_frame
	await process_frame
	quiet_office.get_node("IntroCard").skip_immediately()
	var quiet_director := quiet_office.shift_director
	var quiet_session := quiet_office.session_controller
	var quiet_scheduler := quiet_session.scheduler
	quiet_director.set_process(false)
	quiet_session.set_process(false)
	quiet_scheduler.auto_process = false
	quiet_director.foreign_traffic_text = ""
	quiet_director.party_line_by_slot = {}
	var quiet_sent: Array[String] = []
	var quiet_rules := quiet_office.get_node("WireDispatchRules") as WireDispatchRules
	quiet_rules.service_sent.connect(func(text: String) -> void: quiet_sent.append(text))
	quiet_office.operator_seat.sit_duration = 0
	quiet_office.operator_seat.approach_duration = 0
	quiet_office.operator_seat.sit()
	if not _a(_work_slot(quiet_session, quiet_director, quiet_scheduler, 0, "CLEAR EAST"),
		"The correct CLEAR EAST route resolves slot 0"): return
	quiet_director.advance(6.5)
	if not _a(not quiet_scheduler.is_playing() and quiet_sent.is_empty(),
		"A correct route sends no question before the hand-off expires"): return
	quiet_office.queue_free()
	# The presentation frame is freed a frame after the office; quitting first
	# crashed teardown now and then (godot#117991, 0xC0000005).
	for _frame in 5:
		await process_frame
	await create_timer(0.25).timeout

	print("--- All Misroute Wire Tests PASSED (%d assertions) ---" % _assertions)
	quit(0)

## Opens the line (slot 0) or answers the call (later slots), receives the
## telegram, drains the sheet, verifies it, sends the given route and files the copy.
func _work_slot(
		session: TelegraphSessionController,
		director: ShiftDirector,
		scheduler: MorseRuntimeScheduler,
		slot_index: int,
		route: String) -> bool:
	if slot_index == 0:
		session.telegraph_key.press()
		director.advance(director.wait_seconds_before_call[0] + 1.0)
		session.telegraph_key.press()
		director.advance(director.get_answer_total_seconds() + 0.05)
	return _receive_and_route(session, scheduler, route)

func _receive_and_route(
		session: TelegraphSessionController,
		scheduler: MorseRuntimeScheduler,
		route: String) -> bool:
	scheduler.advance_time(20.0)
	var paper := session.transcript_paper
	var guard := 0
	while paper.is_copy_in_progress() and guard < 400:
		paper.advance_paper(0.25)
		guard += 1
	if session.get_state() != TelegraphSessionController.State.VERIFYING:
		return false
	if not session.mark_transcript_verified():
		return false
	if not session.submit_routing_decision(route):
		return false
	# Plan 4.4: the routed copy is filed as copied before the slot ends.
	if not session.submit_commit(&"file_as_copied"):
		return false
	session.advance_consequence(5.0)
	return true

func _compile(
		director: ShiftDirector,
		encoder: AmericanMorseEncoder,
		compiler: MorseScheduleCompiler,
		text: String) -> MorsePlaybackScheduleData:
	var sequence := encoder.encode(text, director.alphabet)
	if sequence == null:
		return null
	return compiler.compile(sequence, director.playback_profile)

func _play_out(scheduler: MorseRuntimeScheduler) -> void:
	var active := scheduler.get_active_schedule()
	if active != null and scheduler.is_playing():
		scheduler.advance_time(active.total_duration_seconds + 0.1)

func _a(condition: bool, description: String) -> bool:
	if condition:
		_assertions += 1
		print("  PASS: ", description)
		return true
	printerr("  FAIL: ", description)
	quit(1)
	return false
