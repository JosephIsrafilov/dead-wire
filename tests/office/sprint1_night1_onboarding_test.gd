extends SceneTree

const STATE := TelegraphSessionController.State
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	campaign.reset_for_new_game()
	var office := (load("res://scenes/office/m1_office.tscn") as PackedScene).instantiate() as M1OfficeController
	root.add_child(office)
	await process_frame
	office.get_node("IntroCard").skip_immediately()
	office.get_node("ShiftArrival").skip_immediately()
	office.operator_seat.approach_duration = 0.0
	office.operator_seat.sit_duration = 0.0
	_check(office.operator_seat.sit(), "Operator sits at the Night 1 desk")
	await process_frame
	var watch := office.shift_director
	var session := office.session_controller
	watch.set_process(false)
	session.set_process(false)
	session.scheduler.auto_process = false
	watch.open_line()
	var register := session.get_tape_register()
	office.get_node("OfficeSurvivalPressure").advance(0.0)
	register._clockwork_running = true
	register._process(register.spring_run_down_seconds)
	_check(not register.needs_winding(), "The first slot never spends the spring, even while the line waits")
	_check(not watch.party_line_by_slot.has(0) and watch.party_line_by_slot.has(1),
		"Party-line bulletin starts in Slot 2")
	register.spring_tension = 1.0
	_check(session.start_transmission(), "Slot 1 starts the authored transmission")
	session.scheduler.advance_time(session.scheduler.get_total_duration_seconds() + 0.1)
	var paper := session.transcript_paper
	for i in 400:
		if not paper.is_copy_in_progress():
			break
		paper.advance_paper(0.25)
	_check(session.get_state() == STATE.AWAITING_ROUTE, "After receiving, the lever is available without a document gate")
	var murmur := office.get_node("MurmurCaption") as MurmurCaption
	_check(murmur.is_dismissing(), "Finished training whisper yields to the lever instead of holding for nine seconds")
	_check(session.submit_routing_decision("CLEAR EAST"), "The training order routes clear")
	session.advance_post_signal(31.0)
	_check(session.get_state() == STATE.AWAITING_COMMIT and session.get_deadline_warning_text().is_empty(),
		"Slot 1 neither expires nor warns at 31 seconds after routing")
	_check(session.submit_commit(&"file_as_copied"), "The original still files after 30 seconds")
	var guidance := office.get_node("NightGuidance") as NightGuidanceController
	var station := office.get_node("SeatedStationController") as SeatedStationController
	var duty := station.get_node("DutyStrip") as PanelContainer
	murmur._go_silent()
	guidance._refresh_visible_context()
	guidance.repeat_current()
	station._refresh_overlay_hud()
	_check(duty.is_visible_in_tree() and guidance.current_text.is_empty(), "Seated Night 1 gives procedural text to DutyStrip")
	murmur.show_wire_line("DN RS 17 TIME AUD", true)
	await process_frame
	await process_frame
	_check(murmur.is_visible_on_screen() and not duty.is_visible_in_tree() and guidance.current_text.is_empty(),
		"Audible words use MurmurCaption without competing work text")
	murmur._go_silent()
	await process_frame
	await process_frame
	_check(duty.is_visible_in_tree(), "DutyStrip returns after the murmur")
	watch._advance_to_slot(1)
	office.get_node("OfficeSurvivalPressure").advance(0.0)
	register._clockwork_running = true
	register._process(register.spring_run_down_seconds)
	_check(register.needs_winding() and session.get_commit_deadline_seconds() == 30.0,
		"Slot 2 keeps both winding and its 30-second filing deadline")
	watch._advance_to_slot(2)
	var hook := session.get_current_scenario().transmission_data
	_check(hook.true_message == "MJ WATER" and hook.elias_perception == "MJ WATER"
		and hook.written_transcript == "MJ WATCHER" and session.get_commit_deadline_seconds() > 30.0,
		"Slot 3 keeps its separate signal, perception, copy, and filing limit")
	quit(int(failures > 0))

func _check(ok: bool, message: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + message)
	failures += int(not ok)
