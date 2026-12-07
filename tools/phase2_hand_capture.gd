extends SceneTree

## Windowed evidence from the production office and hand director.
const OUT := "res://.dream-loop/phase2_operator_hand/after"
const OFFICE := preload("res://scenes/office/m1_office.tscn")
const Hand := OperatorHandDirector.HandState
var _office: M1OfficeController
var _hand: OperatorHandDirector
var _failed := false

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(2)
		return
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1920, 1080)
	root.grab_focus()
	DirAccess.make_dir_recursive_absolute(OUT)
	GameLocale.lock_language_for_test("ru")
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	campaign.reset_for_new_game()
	MainMenu.clear_state()
	await _open_office()
	# File an intentionally stopped Train 17 to leave a real Form 44-B on its spike.
	# The capture tool controls the shift clock; the citation itself is unmodified.
	var session := _office.session_controller
	var director := _office.shift_director
	director.set_process(false)
	session.allow_key_start = true
	_check(_office.load_scenario_by_index(0), "Load BC TRAIN 17")
	_check(session.start_transmission(), "Start baseline wire")
	director._slot_index = 0
	director._phase = ShiftDirector.Phase.RECEIVING
	await _wait_until(func() -> bool:
		var rig := session.transcript_paper.get_writer_rig()
		return rig.is_motion_pending() and session.transcript_paper.get_written_glyph_count() >= 4, 25.0)
	await _shot("03_desk_writing_form19", Hand.WRITING_DELEGATED)
	await _wait_until(func() -> bool: return session.get_state() == TelegraphSessionController.State.VERIFYING, 15.0)
	session.mark_transcript_verified()
	_check(session.submit_routing_decision("HOLD"), "Stop Train 17 to issue the citation")
	var rules := _office.get_node("WireDispatchRules") as WireDispatchRules
	rules.advance(2.01)
	session.scheduler.advance_time(60.0)
	_check(_office.get_node("DispatcherCitationNotice")._entries.size() == 1, "A real citation is on the spike")
	_check(_office.copy_commit_desk.commit_option(&"file_as_copied"), "File baseline copy")
	await _wait_until(func() -> bool: return _hand.state == Hand.IDLE_AT_KEY and _hand._key_rest >= 0.99, 5.0)
	(_office.get_node("MurmurCaption") as MurmurCaption)._go_silent()
	await _shot("01_desk_idle_at_key", Hand.IDLE_AT_KEY)
	var key := session.telegraph_key
	key.begin_manual_hold()
	await create_timer(0.11).timeout
	await _shot("02_desk_key_press", Hand.KEYING)
	key.end_manual_hold()
	await create_timer(0.25).timeout
	# Third-slot silence before SilenceThree. The stutter starts from real idle
	# gating and poses the index on its first contact; no forced hand state.
	director._advance_to_slot(2)
	session.scheduler.cancel()
	await _wait_until(func() -> bool: return _hand.state == Hand.UNCONSCIOUS_TAP, 6.0)
	await _shot("05_desk_unconscious_tap", Hand.UNCONSCIOUS_TAP)
	await _close_office()
	campaign.day_index = 2
	await _open_office()
	_office.shift_director.set_process(false)
	key = _office.session_controller.telegraph_key
	key.set_enabled(true)
	key.press()
	await create_timer(0.10).timeout
	await _shot("04_desk_cramp_claw_night2", Hand.CRAMP_CLAW)
	await _close_office()
	quit(int(_failed))

func _open_office() -> void:
	_office = OFFICE.instantiate()
	root.add_child(_office)
	for frame in 14:
		await process_frame
	_office.apply_presentation_mode(ReadabilityPolicy.Mode.READABLE)
	_office.get_node("IntroCard").skip_immediately()
	_office.get_node("ShiftArrival").skip_immediately()
	_office.get_node("HankPrologueBriefing")._finish()
	_office.get_node("LampLife").set_wick_immediate(1.0)
	_office.operator_seat.sit_duration = 0.0
	_office.operator_seat.approach_duration = 0.0
	_office.operator_seat.sit()
	await physics_frame
	await physics_frame
	await process_frame
	_hand = _office.get_node("OperatorHandDirector")

func _close_office() -> void:
	_office._presentation_container.queue_free()
	_office = null
	_hand = null
	await process_frame
	await process_frame

func _wait_until(predicate: Callable, timeout: float) -> void:
	var timer := create_timer(timeout)
	while not predicate.call() and timer.time_left > 0.0:
		await process_frame
	_check(predicate.call(), "Reached live evidence beat within %.1f s" % timeout)

func _shot(stem: String, expected: OperatorHandDirector.HandState) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var contact := _hand.pen_nib.global_position if expected == Hand.WRITING_DELEGATED \
		else _hand.model.to_global(_hand._index_model_position())
	var camera := _office.player.camera
	_check(camera.is_position_in_frustum(contact), stem + ": contact is inside the camera frustum")
	if expected != Hand.WRITING_DELEGATED:
		var skel := _hand.skeleton
		var palm := skel.to_global(skel.get_bone_global_pose(skel.find_bone("palm")).origin)
		var scale := Vector2(image.get_size()) / camera.get_viewport().get_visible_rect().size
		var cuff_lip := skel.to_global(skel.get_bone_global_pose(skel.find_bone("wrist")).origin)
		var cuff_px := camera.unproject_position(cuff_lip) * scale
		var palm_px := camera.unproject_position(palm) * scale
		var index_px := camera.unproject_position(contact) * scale
		var safe := Rect2(0, 0, 1920, 995)
		_check(safe.has_point(palm_px) and safe.has_point(index_px) and safe.has_point(cuff_px),
			"%s palm %s, index %s, cuff %s (1920×1080)" % [stem, palm_px, index_px, cuff_px])
	_check(root.has_focus() and _hand.state == expected and image.get_size() == Vector2i(1920, 1080) \
		and image.save_png(OUT.path_join(stem + ".png")) == OK,
		"%s (%s, state %s)" % [stem, image.get_size(), OperatorHandDirector.HandState.keys()[_hand.state]])

func _check(condition: bool, label: String) -> void:
	_failed = _failed or not condition
	print("%s: %s" % ["PASS" if condition else "FAIL", label])
