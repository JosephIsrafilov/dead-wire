extends SceneTree

## Uses production scenes, raycasts and InputMap events. Rendering can be
## recorded with -- --capture; otherwise timers are advanced explicitly.
## -- --walk records the live night and walks between interaction points.
const AISLE := Vector3(0.35, 0.0, 0.25)
const ARRIVAL_RADIUS := 0.14

var office: M1OfficeController
var failures := 0
var capture := false
var walk := false
var checkpoint := false
var branch := "water"
var screenshots := 0
var audio_recording: AudioEffectRecord
var output_folder := "res://.dream-loop/playthrough"
## Listening marks for the recording (plan 7.6): seconds from its start.
var audio_marks: PackedStringArray = []
var audio_started_msec := 0

func _initialize() -> void:
	walk = "--walk" in OS.get_cmdline_user_args()
	capture = walk or "--capture" in OS.get_cmdline_user_args()
	checkpoint = "--checkpoint" in OS.get_cmdline_user_args()
	if "--watcher" in OS.get_cmdline_user_args():
		branch = "watcher"
	elif "--lapsed" in OS.get_cmdline_user_args():
		branch = "lapsed"
	elif "--wrong" in OS.get_cmdline_user_args():
		branch = "wrong"
	output_folder += "_" + branch
	if walk:
		output_folder += "_walk"
	if checkpoint:
		output_folder = "res://.dream-loop/goal_p23_p3/m4_night1/" + branch
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Interactive playthrough needs a window. Run night_recovery_test.gd for headless branch coverage.")
		quit(1)
		return
	if capture:
		root.focus_exited.connect(func() -> void: print("WINDOW FOCUS LOST"))
		root.focus_entered.connect(func() -> void: print("WINDOW FOCUS RESTORED"))
		DisplayServer.screen_set_keep_on(true)
		root.size = Vector2i(1920, 1080)
		await _ensure_stereo_output()
		audio_recording = AudioEffectRecord.new()
		AudioServer.add_bus_effect(0, audio_recording)
		audio_recording.set_recording_active(true)
		audio_started_msec = Time.get_ticks_msec()
	var menu = load("res://scenes/ui/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	await process_frame
	# First launch: take the brightness screen the way a player does.
	var calibration := menu.get_node_or_null("BrightnessCalibration") as BrightnessCalibration
	if calibration != null:
		calibration.confirm()
		await process_frame
	menu.begin_button.pressed.emit()
	if not await _enter_depot_from_town():
		quit(1)
		return
	office = await _await_office()
	check(office != null, "Depot door enters the production office")
	if office == null:
		quit(1)
		return
	var arrival := office.get_node("ShiftArrival") as ShiftArrival
	for step in 120:
		if arrival.is_finished():
			break
		await create_timer(0.05).timeout
	if not check(arrival.is_finished(), "Arrival releases the walking controls"):
		quit(1)
		return
	if capture:
		var yard := office.get_node_or_null("OutsideThroughWindow")
		if yard != null:
			yard.yard_sounded.connect(func(stream: AudioStream): _mark("the yard: " + stream.resource_path.get_file()))
		var boards := office.get_node_or_null("CreakyBoards")
		if boards != null:
			boards.board_creaked.connect(func(index: int): _mark("board creaks: " + ["door", "window"][index]))
			var clock := office.get_node_or_null("OfficeStorytellingProps/StationClock") as StationClock
			if clock != null:
				clock.clock_struck.connect(func(hour: int): _mark("the clock strikes %d" % hour))
	if not capture:
		office.shift_director.set_process(false)
		office.session_controller.scheduler.auto_process = false
		office.session_controller.set_process(false)
	if checkpoint:
		await _aim(office.get_node("SouthDoor/Interactable"))
		await create_timer(0.6).timeout
		var hank := office.get_node("HankPrologueBriefing")
		check(hank.is_active(), "Hank greets Elias from the south door")
		var hank_banner := hank.get_node("HankBanner") as DawnWalkThoughts
		var entry_guidance := office.get_node("NightGuidance") as NightGuidanceController
		var arrival_murmur := office.get_node("MurmurCaption") as MurmurCaption
		check(not hank_banner.get_current_text().is_empty() and entry_guidance.current_text.is_empty()
			and arrival_murmur.get_display_text().is_empty(), "Hank owns the caption band during the briefing")
		await _shot("01_hank_at_south_door")
	await _shot("01_entry")
	# Read standing orders and ledger through the same ray and E action as play.
	await _interact_at(Vector3(1.2, 0, 1.1), office.get_node("OfficeStorytellingProps/WallNoticesInteractable"))
	check(office.document_viewer.get_current_doc_id() == "wall_notices", "The standing orders open through E")
	await _check_printed_panel("02_orders")
	await _shot("02_orders")
	await _press("interact")
	await create_timer(0.35).timeout
	await _interact_at(Vector3(-1.66, 0, -0.42), office.get_node("DispatchLedger/Interactable"), Vector3(-0.12, 0, -0.04))
	check(office.document_viewer.get_current_doc_id() == "dispatch_ledger", "Ledger is reachable and readable")
	await _check_printed_panel("dispatch_ledger")
	await _press("ui_cancel")
	await create_timer(0.35).timeout
	# Plan 9.3: sign on at the foot of tonight's page, through the same ray.
	var ledger := office.get_node("DispatchLedger") as DispatchLedger
	ledger.signed_on.connect(func(time_text: String): _mark("signs on at " + time_text))
	await _interact_at(Vector3(-1.66, 0, -0.42), ledger.get_node("SignInteractable"), Vector3(0, 0.018, 0.035))
	check(ledger.is_signed(), "The pen signs on in the ledger through E")
	if not capture:
		ledger.advance_signature(10.0)
	for _i in 150:
		await process_frame
	await _shot("02b_signed")
	await _interact_at(Vector3(-1.05, 0, 0.4), office.get_node("Chair/Interactable"))
	# The approach glide (0.34 s) precedes the seated state: wait for the
	# chair to actually take the operator.
	var seat_guard := 0
	while not office.operator_seat.is_seated and seat_guard < 100:
		await create_timer(0.05).timeout
		seat_guard += 1
	check(office.operator_seat.is_seated, "Chair is reachable through production ray")
	var settle_guard := 0
	while not office.operator_seat.is_settled() and settle_guard < 300:
		await create_timer(0.01).timeout
		settle_guard += 1
	check(office.operator_seat.is_settled(), "Chair transition actually settled before first key activation")
	var lamp := office.get_node("LampLife") as LampLife
	if lamp.wick < 0.72:
		await _aim_and_interact(office.get_node("DeskSetup/OilLamp/WickInteractable"))
		await create_timer(lamp.wick_turn_seconds + 0.05).timeout
		check(is_equal_approx(lamp.wick, 1.0), "E raises the wick before opening the line")
		await _shot("02c_lamp_ready")
	await _aim_and_interact(office.session_controller.telegraph_key.get_interactable())
	if not check(office.shift_director.get_phase() == ShiftDirector.Phase.WAITING, "Seated key opens the watch"):
		quit(1)
		return
	for slot in 3:
		if capture:
			if not check(await _until_call(), "Live watch calls for slot %d" % slot):
				quit(1)
				return
			_mark("wire calls, slot %d" % slot)
		else:
			office.shift_director.advance(office.shift_director.wait_seconds_before_call[slot] + 0.1)
		check(office.shift_director.get_phase() == ShiftDirector.Phase.CALLING, "Wire calls for slot %d" % slot)
		if not office.operator_seat.is_seated:
			await _interact_at(Vector3(-1.05, 0, 0.4), office.get_node("Chair/Interactable"))
			await create_timer(1.6).timeout
		await _raw_key(KEY_W)
		await _aim_and_interact(office.session_controller.telegraph_key.get_interactable())
		_mark("key answers, slot %d" % slot)
		# The answer rides the wire, then the sender's etiquette beat. Capture
		# runs the director in real time, so wait for it; otherwise drive it.
		if capture:
			var answer_wait := 0.0
			while office.session_controller.get_state() != TelegraphSessionController.State.RECEIVING \
					and answer_wait < office.shift_director.get_answer_total_seconds() + 3.0:
				await create_timer(0.1).timeout
				answer_wait += 0.1
		else:
			office.shift_director.advance(office.shift_director.get_answer_total_seconds() + 0.05)
		await process_frame
		if not check(office.session_controller.get_state() == TelegraphSessionController.State.RECEIVING,
			"Seated click answers traffic %d" % slot):
			var director := office.shift_director
			printerr("ANSWER TIMEOUT: _phase=", director._phase, " _slot_index=", director._slot_index,
				" _wire_idle()=", director._wire_idle(), " focused=", root.has_focus(), " paused=", paused)
			quit(1)
			return
		var critical := office.session_controller.get_current_scenario().critical_copy
		_mark("telegram begins, slot %d%s" % [slot, " (critical: the room should step back)" if critical else ""])
		if slot == 0:
			await _press("ui_cancel")
			var before := office.session_controller.scheduler.get_elapsed_seconds()
			await create_timer(0.2, true).timeout
			check(paused and is_equal_approx(before, office.session_controller.scheduler.get_elapsed_seconds()), "Pause holds objective Morse clock")
			await _press("ui_cancel")
			check(not paused, "Escape resumes the same transmission")
		if capture:
			await create_timer(office.session_controller.scheduler.get_total_duration_seconds() * 0.5).timeout
			await _aim(office.session_controller.transcript_paper.get_interactable())
			await _shot("03_writing_%d" % slot)
			var timeout := 0.0
			while office.session_controller.get_state() == TelegraphSessionController.State.RECEIVING and timeout < 70:
				await create_timer(0.1).timeout
				timeout += 0.1
		else:
			office.session_controller.scheduler.advance_time(30.0)
		# The sheet may still be draining its backlog after t0 (COPYING): the
		# hand finishes at its own bounded pace before inspection opens.
		var copy_timeout := 0.0
		while office.session_controller.get_state() == TelegraphSessionController.State.COPYING and copy_timeout < 18.0:
			await create_timer(0.25).timeout
			copy_timeout += 0.25
		var expected_state := TelegraphSessionController.State.AWAITING_ROUTE if slot == 0 \
			else TelegraphSessionController.State.VERIFYING
		if not check(office.session_controller.get_state() == expected_state,
			"Traffic reached its authored post-copy state (%s)" % expected_state):
			quit(1)
			return
		await _aim_and_interact(office.session_controller.transcript_paper.get_interactable())
		var viewer := office.document_viewer
		check(viewer.is_open() and viewer.get_current_doc_id() == "transcript_paper", "Transcript opens the native DocumentViewer")
		if slot == 2:
			await _press("commit_option_1")
			check(not office.copy_commit_desk.has_committed(), "Number keys cannot file behind an open document")
		await _wait_doc_settled()
		await _shot("04_transcript_%d" % slot)
		await _raw_key(KEY_ESCAPE)
		await _wait_doc_settled()
		check(not viewer.is_open() and not viewer.is_putting_down(), "Escape puts the transcript down")
		if slot < 2:
			await _raw_key(KEY_A)
			# Plan 6.5: the order is given with the hand on the lever's notch.
			var notch := "ClearStopInteractable" if slot == 0 else "HoldStopInteractable"
			await _aim_and_interact(office.routing_board.get_node(notch))
			check(office.routing_board.has_submitted_this_session and not office.routing_board.is_open,
				"The lever is thrown from the seated signal view, no modal")
			await create_timer(0.5).timeout
			await _shot("05_routing_%d" % slot)
			# Plan 4.4: every copy is filed by the same ritual, routed ones too.
			check(office.shift_director.get_slot_index() == slot \
				and office.copy_commit_desk.is_enabled(), "The routed copy waits on the filing desk")
			await _file_at_right(&"file_as_copied")
			# The night moves on at once and resets the desk; the world keeps the record.
			var filed_fact := &"train_17_copy_filed" if slot == 0 else &"freight_copy_filed"
			check(bool(root.get_node("WorldState").get_fact(filed_fact, false)), "The routed copy is filed as copied")
			await create_timer(0.6).timeout
			if capture:
				await _shot("05_filed_%d" % slot)
			# The stamp stays a breath on the desk, then the night moves on.
			var filed_wait := 0.0
			while office.shift_director.get_slot_index() == slot and filed_wait < 25.0:
				await create_timer(0.1).timeout
				filed_wait += 0.1
			check(office.shift_director.get_slot_index() == slot + 1, "Filing advances night exactly once")
		else:
			await _press("commit_option_2")
			check(not office.copy_commit_desk.has_committed(), "Unseen filing desk rejects remote shortcut")
			var register := office.session_controller.get_tape_register()
			var ruler := preload("res://scripts/telegraph/ui/tape_cadence_ruler.gd")
			if ruler.latest_fed_counts(register) != PackedInt32Array([2, 5]):
				await _aim_and_interact(register.get_node("WindInteractable"))
				await create_timer(1.5).timeout
			await _aim_and_interact(register.get_interactable())
			check(viewer.is_open() and viewer.get_current_doc_id() == "tape_register", "The register opens its native tape view")
			await _wait_doc_settled()
			check(ruler.latest_fed_counts(register) == PackedInt32Array([2, 5]), "The fed telegram strip reads 2 and 5 groups")
			for group in 7:
				await _raw_key(KEY_SPACE)
			var result := viewer.find_child("RulerResult", true, false) as Label
			check(viewer.get_tape_morse_revealed_count() == 7 and result.text.contains("2 / 5"),
				"Completed ruler exposes 2 / 5 groups")
			if checkpoint:
				await _shot("02_tape_cadence")
			await _raw_key(KEY_ESCAPE)
			await _wait_doc_settled()
			check(not viewer.is_open(), "Escape puts down the tape without pausing")
			if branch != "watcher" and branch != "lapsed":
				var pen := office.get_node("DeskAmendment") as DeskAmendment
				await _aim_and_interact(office.session_controller.transcript_paper.get_interactable())
				await _wait_doc_settled()
				await _raw_key(KEY_P)
				check(not viewer.is_open() and pen.writing and not office.copy_commit_desk.has_committed(), "Pick up the pen without filing")
				await _shot("06_amendment_blank")
				var word := "WAITER" if branch == "wrong" else "WATER"
				for character in word:
					await _raw_key(character.unicode_at(0), character.to_lower().unicode_at(0))
				check(office.operator_seat.is_seated and office.session_controller.transcript_paper.get_amendment().word == word,
					"Real typing keeps the intended word and the operator in the chair")
				await _raw_key(KEY_ENTER)
				for step in 200:
					if not pen.writing:
						break
					await create_timer(0.05).timeout
				check(office.get_pending_correction() == word and not office.copy_commit_desk.has_committed(),
					"Enter leaves the correction on the unfiled sheet")
				await _shot("06_amendment_typed")
			if branch == "lapsed":
				if capture:
					await create_timer(office.session_controller.get_commit_deadline_seconds() + 0.1).timeout
				else:
					office.session_controller._process(office.session_controller.get_commit_deadline_seconds() + 0.1)
				check(office.copy_commit_desk.get_result_text() == "UNFILED", "Unfiled deadline resolves without a selected copy")
			else:
				if viewer.is_open():
					await _raw_key(KEY_ESCAPE)
				await _wait_doc_settled()
				var expected_action := &"file_watcher" if branch == "watcher" else &"amend_copy"
				await _file_at_right(expected_action)
				check(office.copy_commit_desk.get_selected_action_id() == expected_action, "Physical %s choice resolves only after explicit action" % branch)
			await _shot("06_filed")
	if capture:
		await create_timer(0.8).timeout
		if branch != "water":
			# Keep the pane out of view until the real consequence is allowed to appear.
			var figure := office.window_observation
			for i in 160:
				if figure.get_visual_indicator().visible and figure.get_stage() == 0:
					break
				await create_timer(0.1).timeout
			check(figure.get_visual_indicator().visible and figure.get_stage() == 0,
				"The figure takes its place at the glass while Elias is turned away")
		await _raw_key(KEY_W)
		if branch != "water":
			var figure := office.window_observation
			var murmur := office.get_node("MurmurCaption") as MurmurCaption
			var reveal := GameLocale.pick("Господи Боже", "Merciful God")
			for i in 40:
				if figure.is_observed and murmur.get_display_text().begins_with(reveal):
					break
				await create_timer(0.1).timeout
			check(figure.is_observed and figure.get_visual_indicator().is_visible_in_tree(),
				"Elias sees the close figure through the window before capture")
			var reveal_guidance := office.get_node("NightGuidance") as NightGuidanceController
			var staging := office.get_node("WindowFigureStaging") as WindowFigureStaging
			print("FIGURE caption=", murmur.get_display_text(), " voice=", murmur._state,
				" fired=", staging._reaction_stage_b_done, " pending=", staging._pending_reveal_stage,
				" guidance=", reveal_guidance.current_text, " critical=", staging._is_critical_wire_busy())
			check(murmur.is_visible_on_screen() and murmur.get_display_text().begins_with(reveal)
				and reveal_guidance._visible_reaction != &"tape_cadence_read"
				and reveal_guidance._pending_reaction.get(&"kind") != &"tape_cadence_read",
				"The window reveal shows Elias's reaction without stale tape guidance")
		else:
			await create_timer(0.8).timeout
		await _shot("07_window")
		# Wait for the consequence to actually finish, with a ceiling. A fixed
		# sleep here was a magic number that happened to be shorter than the
		# cloud branch's real duration, so the exit checks ran while the night
		# was still in its consequence and reported five failures that were
		# really one too-eager wait.
		var finished := await _until_consequence_complete(CONSEQUENCE_WAIT_SECONDS)
		check(finished, "The final consequence reaches its own end within %.0f s" % CONSEQUENCE_WAIT_SECONDS)
		# The closing lasts while the wire says good night (plan 4.13).
		var closing_left := 30.0
		while not office.shift_director.is_shift_over() and closing_left > 0.0:
			await create_timer(0.25).timeout
			closing_left -= 0.25
	else:
		office.session_controller.advance_consequence(1.0)
		await process_frame
		office.session_controller.advance_consequence(15.0)
		office.shift_director.advance(office.shift_director.get_closing_seconds() + 1.0)
	check(office.shift_director.is_shift_over(), "Final consequence reaches shift end")
	check(not office.office_door.is_locked(), "Dawn unlocks exit")
	if office.operator_seat.is_seated:
		await _raw_key(KEY_TAB)
		await create_timer(0.7).timeout
	check(not office.operator_seat.is_seated, "The operator can stand at dawn")
	await _interact_at(Vector3(-0.4, 0, 1.05), office.dawn_evidence.get_interactable())
	check(office.dawn_evidence.is_inspected(), "Handover can be inspected")
	await _check_printed_panel("08_handover")
	await _shot("08_handover")
	await _press("interact")
	# Plan 9.6: the watch is closed in the ledger, by the same ray and E.
	ledger.stamped.connect(func(): _mark("the watch is stamped OFF DUTY"))
	await _interact_at(Vector3(-1.66, 0, -0.42), ledger.get_node("SignInteractable"), Vector3(0, 0.018, 0.035))
	check(ledger.is_closed(), "The pen closes the watch in the ledger through E")
	if not capture:
		ledger.advance_signature(30.0)
	for _i in 420:
		await process_frame
	await _aim(ledger.get_node("RightPage") as Node3D)
	await _shot("08b_closed")
	await _interact_at(Vector3(-1.6, 0, 1.35), office.office_door.get_interactable())
	check(office.office_door.is_open, "Door opens after night")
	await create_timer(1.3).timeout
	# Walk across the actual trigger with collision enabled.
	office.player.rotation.y = PI
	office.player.head.rotation = Vector3.ZERO
	Input.action_press("move_forward")
	# Wait for the physical threshold, not a duration tied to the old speed.
	var exit_timeout := 0.0
	while not office.shift_end_card.is_running() and exit_timeout < 3.0:
		await create_timer(0.05).timeout
		exit_timeout += 0.05
	Input.action_release("move_forward")
	check(office.shift_end_card.is_running(), "Walking through threshold starts ending")
	await create_timer(3.1).timeout
	await _shot("09_ending")
	await _press("ui_cancel")
	check(not paused, "Ending cannot be covered by pause menu")
	if capture:
		audio_recording.set_recording_active(false)
		var sample := audio_recording.get_recording()
		check(sample != null and sample.save_to_wav(output_folder.path_join("watch_audio.wav")) == OK,
			"Recorded actual master audio")
		var marks := FileAccess.open(output_folder.path_join("watch_audio_marks.txt"), FileAccess.WRITE)
		check(marks != null, "Wrote listening marks")
		if marks != null:
			marks.store_string("\n".join(audio_marks) + "\n")
			marks.close()
	if "--dawn-town" in OS.get_cmdline_user_args():
		check(office.shift_end_card.continue_to_dawn(""), "Ending opens the dawn town without writing a save")
		var dawn_town: BlackCreekExteriorController
		var transition := root.get_node("SceneTransition") as SceneTransitionManager
		for i in 240:
			await create_timer(0.05).timeout
			var scene := current_scene
			if scene is SubViewportContainer:
				var frame := scene.get_node_or_null("OfficeFrame")
				scene = frame.get_child(0) if frame != null and frame.get_child_count() > 0 else null
			dawn_town = scene as BlackCreekExteriorController
			if dawn_town != null and not transition.visible:
				break
		var campaign := root.get_node("CampaignState") as CampaignStateStore
		if check(dawn_town != null and campaign.phase == CampaignStateStore.PHASE_DAWN_WALK,
				"Night 1 ends in the production dawn Black Creek scene"):
			var bridge := dawn_town.builder.find_child("TimberCreekBridge", true, false) as Node3D
			check(bridge != null and bridge.global_position == BlackCreekLayout.BRIDGE,
				"Dawn loads the new bridge on the avenue axis")
			await create_timer(0.9).timeout
			await _shot("10_dawn_black_creek")
	else:
		office.shift_end_card.again_button.pressed.emit()
		office = await _await_office()
		if not check(office != null and office.shift_director.get_phase() == ShiftDirector.Phase.PRE_SHIFT, "Restart button creates a fresh watch"):
			quit(1)
			return
		check(root.get_node("WorldState").snapshot().is_empty() and root.get_node("KnowledgeState").snapshot().is_empty(), "Restart clears both independent state stores")
		check(not office.window_observation.is_active and not office.copy_commit_desk.has_committed(), "Restart clears figure and filing presentation")
	current_scene.queue_free()
	await process_frame
	print("PLAYTHROUGH: %d failures; %d screenshots" % [failures, screenshots])
	quit(1 if failures else 0)

func _enter_depot_from_town() -> bool:
	var transition := root.get_node("SceneTransition") as SceneTransitionManager
	var town: BlackCreekExteriorController
	for i in 240:
		await create_timer(0.05).timeout
		var scene := current_scene
		if scene is SubViewportContainer:
			var frame := scene.get_node_or_null("OfficeFrame")
			scene = frame.get_child(0) if frame != null and frame.get_child_count() > 0 else null
		town = scene as BlackCreekExteriorController
		if town != null and not transition.visible:
			break
	if not check(town != null and not transition.visible, "New game enters the night approach"):
		return false
	var intro := town.get_node("NightApproachIntro") as NightApproachIntro
	await create_timer(2.1).timeout
	if not intro.is_finished():
		await _raw_key(KEY_E)
	if not check(intro.is_finished(), "E ends the town introduction and releases the player"):
		return false
	var door := town.builder.get_town_interactable(&"depot_door")
	var player := town.player
	var target := door.global_position
	# Set the route mark just outside the depot, as for the other capture stations.
	player.global_position = Vector3(target.x, TownArchitectureBuilder.DEPOT_ORIGIN.y + 0.08, target.z + 1.55)
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	player.aim_at(target)
	await physics_frame
	await physics_frame
	await process_frame
	player.restore_walk_mouse_capture(true)
	var interaction := player.get_node("InteractionController") as InteractionController
	interaction.refresh_prompt()
	if not check(interaction.current_target == door, "Standing ray reaches the depot door"):
		return false
	await _raw_key(KEY_E)
	return true

func _await_office() -> M1OfficeController:
	var transition := root.get_node("SceneTransition") as SceneTransitionManager
	for i in 240:
		await create_timer(0.05).timeout
		var candidate := _office_of(current_scene)
		if candidate != null and not transition.visible:
			return candidate
	return null

## The office lives inside the presentation container's frame once it is up.
func _office_of(scene: Node) -> M1OfficeController:
	if scene is SubViewportContainer:
		var source := scene.get_node_or_null("OfficeFrame")
		return source.get_child(0) as M1OfficeController if source != null and source.get_child_count() > 0 else null
	return scene as M1OfficeController

## Generous ceiling for one consequence beat. The cloud branch's own authored
## timing is delay + hold + fade, all of it data; this only has to be larger
## than the largest authored night, and it is checked rather than slept through.
const CONSEQUENCE_WAIT_SECONDS: float = 40.0

## Polls the session for the observable end of the consequence: the session has
## left CONSEQUENCE and the director is closing or done. Returns false on
## timeout so the caller can FAIL honestly instead of continuing past a night
## that never finished.
func _until_consequence_complete(limit_seconds: float) -> bool:
	var elapsed := 0.0
	while elapsed < limit_seconds:
		var state := office.session_controller.get_state()
		if state != TelegraphSessionController.State.CONSEQUENCE \
				and office.shift_director.get_phase() in [ShiftDirector.Phase.CLOSING, ShiftDirector.Phase.SHIFT_OVER]:
			return true
		await create_timer(0.1).timeout
		elapsed += 0.1
	return false

func _until_call() -> bool:
	var deadline := Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < deadline:
		if office.shift_director.get_phase() == ShiftDirector.Phase.CALLING:
			return true
		await process_frame
	var director := office.shift_director
	printerr("CALL TIMEOUT: _phase=", director._phase, " _slot_index=", director._slot_index,
		" _wire_idle()=", director._wire_idle(), " focused=", root.has_focus(), " paused=", paused)
	return false

func _interact_at(position: Vector3, target: Node3D, aim_offset := Vector3.ZERO) -> void:
	if walk:
		# The ledger is reachable just south of the chair's collision envelope.
		if target.get_parent().name == &"DispatchLedger":
			position = Vector3(-1.18, 0.0, 0.10)
		if _horizontal_to(position).length() > ARRIVAL_RADIUS:
			if not await _walk_leg(AISLE) or not await _walk_leg(position):
				check(false, "Could not reach %s on movement input" % target.name)
				quit(1)
				return
		check(_horizontal_to(position).length() <= ARRIVAL_RADIUS, "Walked to %s within reach" % target.name)
	else:
		office.player.global_position = position
		office.player.velocity = Vector3.ZERO
		office.player.reset_physics_interpolation()
		await physics_frame
		await physics_frame
		await process_frame
	await _aim_and_interact(target, aim_offset)

func _walk_leg(target: Vector3) -> bool:
	if _horizontal_to(target).length() <= ARRIVAL_RADIUS:
		return true
	var player := office.player
	var previous := player.global_position
	var longest_step := 0.0
	var stop_radius := 0.08 + player.move_speed * player.move_speed / (2.0 * player.deceleration)
	var deadline := Time.get_ticks_msec() + 9000
	Input.action_press("move_forward")
	while _horizontal_to(target).length() > stop_radius and Time.get_ticks_msec() < deadline:
		player.aim_at(Vector3(target.x, player.camera.global_position.y, target.z))
		await physics_frame
		longest_step = maxf(longest_step, player.global_position.distance_to(previous))
		previous = player.global_position
	Input.action_release("move_forward")
	for frame in 14:
		await physics_frame
		longest_step = maxf(longest_step, player.global_position.distance_to(previous))
		previous = player.global_position
	var distance := _horizontal_to(target).length()
	print("WALK ", target, " arrival ", snappedf(distance, 0.001), " max physics step ", snappedf(longest_step, 0.001))
	return distance <= ARRIVAL_RADIUS and longest_step < 0.12

func _horizontal_to(target: Vector3) -> Vector2:
	var offset := target - office.player.global_position
	return Vector2(offset.x, offset.z)

func _aim(target: Node3D, offset := Vector3.ZERO) -> void:
	var point := target.global_position
	var shape := target.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape != null:
		point = shape.global_position
	point += offset
	if office.player.seated_station_mode:
		var camera := office.player.camera
		var vp := camera.get_viewport()
		for i in 45:
			await physics_frame
			await process_frame
			if camera.is_position_behind(point):
				continue
			var motion := InputEventMouseMotion.new()
			motion.position = camera.unproject_position(point)
			motion.global_position = motion.position
			vp.push_input(motion, true)
			var interaction := office.player.get_node("InteractionController") as InteractionController
			if interaction.current_target == target:
				return
		return
	# The camera follows the body on its own frame (and the first frames after
	# entering the office are slow), so re-aim until it actually looks there.
	# Within a degree: a looser cone let the ray land on the chair's own solid
	# beside its seat trigger whenever frame timing shifted.
	for attempt in 60:
		var direction := point - office.player.camera.global_position
		office.player.rotation.y = atan2(-direction.x, -direction.z)
		office.player.head.rotation.x = atan2(direction.y, Vector2(direction.x, direction.z).length())
		await physics_frame
		await process_frame
		var forward := -office.player.camera.global_basis.z
		if forward.dot((point - office.player.camera.global_position).normalized()) > 0.9999:
			return

func _file_at_right(action: StringName) -> void:
	await _raw_key(KEY_W)
	await _raw_key(KEY_D)
	var station := office.get_node("SeatedStationController") as SeatedStationController
	if not check(station.current_view == SeatedStationController.View.RIGHT_FILING, "D turns to the filing desk"):
		return
	var filing := office.copy_commit_desk
	var options := filing.get_options()
	for index in mini(options.size(), 2):
		if options[index].action_id == action:
			await _aim_and_interact(filing.get_node("Option%dInteractable" % (index + 1)))
			return
	check(false, "Missing authored filing plate for %s" % action)

func _aim_and_interact(target: Node3D, offset := Vector3.ZERO) -> void:
	if office.player.seated_station_mode and target is Interactable:
		await create_timer(0.65).timeout
		var shape := target.find_children("*", "CollisionShape3D", false, false).front() as CollisionShape3D
		var cam := office.player.camera
		var viewport := office.get_viewport()
		var point := cam.unproject_position(shape.global_position + offset)
		point *= viewport.get_visible_rect().size / cam.get_viewport().get_visible_rect().size
		var frame := viewport.get_parent() as SubViewportContainer
		if frame != null:
			point = frame.get_global_transform_with_canvas() * (viewport.get_final_transform() * point)
			viewport = frame.get_viewport()
		var move := InputEventMouseMotion.new()
		move.position = point
		move.global_position = point
		viewport.push_input(move, true)
		await process_frame
		for down in [true, false]:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
			click.position = point
			click.global_position = point
			click.pressed = down
			viewport.push_input(click, true)
			await process_frame
		return
	office.player.restore_walk_mouse_capture()
	await _aim(target, offset)
	var interaction := office.player.get_node("InteractionController") as InteractionController
	interaction.refresh_prompt()
	if interaction.current_target == null:
		interaction.interaction_ray.force_raycast_update()
		print("RAY DIAGNOSTIC: mode=", Input.mouse_mode, " blocked=", interaction.is_ui_blocked, " from=", office.player.camera.global_position, " forward=", -office.player.camera.global_basis.z, " target=", target.global_position, " hit=", interaction.interaction_ray.get_collider())
	if check(interaction.current_target == target, "Ray reaches %s (got %s)" % [target.name, interaction.current_target]):
		await _press("interact")

func _raw_key(code: int, unicode: int = 0) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.unicode = unicode
	event.pressed = true
	var viewport := office.get_viewport() if office != null and office.player.seated_station_mode else null
	if viewport != null:
		viewport.push_input(event, true)
	else:
		Input.parse_input_event(event)
	await process_frame
	event = event.duplicate()
	event.pressed = false
	if viewport != null:
		viewport.push_input(event, true)
	else:
		Input.parse_input_event(event)
	await process_frame

func _press(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	event = InputEventAction.new()
	event.action = action
	event.pressed = false
	Input.parse_input_event(event)
	await process_frame

## AudioEffectRecord keeps only the last channel pair of a surround Master,
## so on a 5.1/7.1 output (a gaming headset) it records the silent rear pair.
## Record through the first stereo device instead and say which one.
func _ensure_stereo_output() -> void:
	if AudioServer.get_speaker_mode() == AudioServer.SPEAKER_MODE_STEREO:
		return
	for device in AudioServer.get_output_device_list():
		AudioServer.output_device = device
		await create_timer(0.3).timeout
		if AudioServer.get_speaker_mode() == AudioServer.SPEAKER_MODE_STEREO:
			print("AUDIO: surround output; recording through stereo device '%s'" % device)
			return
	check(false, "A stereo output exists for the audio recording")

func _mark(label: String) -> void:
	if not capture:
		return
	var seconds := (Time.get_ticks_msec() - audio_started_msec) / 1000.0
	audio_marks.append("%02d:%05.2f  %s" % [int(seconds) / 60, fmod(seconds, 60.0), label])

func _check_printed_panel(label: String, tape := false) -> void:
	var viewer := office.document_viewer
	if viewer._motion_tween != null and viewer._motion_tween.is_running():
		await viewer._motion_tween.finished
	await process_frame
	var centre := viewer.get_node("CenterContainer") as CenterContainer
	var panel := viewer.panel_container.get_global_rect()
	var viewport_rect := viewer.get_viewport().get_visible_rect()
	print("DOC ", label, " viewport=", viewport_rect, " center=", centre.position, " size=", centre.size,
		" offsets=", Vector2(centre.offset_top, centre.offset_bottom), " panel=", panel)
	check(viewport_rect.grow(-12).encloses(panel) and panel.get_center().distance_to(viewport_rect.get_center()) <= 1,
		label + " printed card is centered inside the viewport")
	var scroll := viewer.body_label.get_parent() as ScrollContainer
	check(viewer.body_label.is_visible_in_tree() and panel.encloses(scroll.get_global_rect())
		and viewer.footer_label.is_visible_in_tree() and panel.encloses(viewer.footer_label.get_global_rect()),
		label + " shows the body and footer")
	if tape:
		var ruler := viewer.find_child("TapeCadenceRuler", true, false) as Label
		check(ruler != null and ruler.is_visible_in_tree() and panel.encloses(ruler.get_global_rect())
			and ruler.text.contains("[ 2 ]   [ 5 ]"),
			label + " shows the cadence ruler inside the card")

func _shot(label: String) -> void:
	if not capture:
		return
	_mark(label)
	await create_timer(0.2).timeout
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(output_folder)
	var image := root.get_texture().get_image()
	check(image.save_png(output_folder.path_join(label + ".png")) == OK, "Captured " + label)
	screenshots += 1
	print("RENDER FPS: ", Engine.get_frames_per_second())

func check(condition: bool, message: String) -> bool:
	if condition:
		print("PASS: ", message)
	else:
		failures += 1
		printerr("FAIL: ", message)
	return condition

func _wait_doc_settled() -> void:
	var tween := office.document_viewer._motion_tween
	if tween != null and tween.is_running():
		await tween.finished
	await process_frame
