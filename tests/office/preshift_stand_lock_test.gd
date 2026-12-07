extends SceneTree

var _passed := 0
var _failed := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(cond: bool, desc: String) -> void:
	if cond:
		print("  PASS: " + desc)
		_passed += 1
	else:
		print("  FAIL: " + desc)
		_failed += 1

func _run() -> void:
	var scene := load("res://scenes/office/m1_office.tscn") as PackedScene
	var office := scene.instantiate() as M1OfficeController
	office.enable_psx_rendering = false
	root.add_child(office)
	await process_frame
	await process_frame

	var intro := office.get_node_or_null("IntroCard") as IntroCard
	if intro != null:
		intro.skip_immediately()
	await process_frame

	var arrival := office.get_node_or_null("ShiftArrival") as ShiftArrival
	if arrival != null:
		arrival._finished = false
		arrival.begin()
		for i in 22:
			arrival.advance(0.16)

	var station := office.get_node_or_null("SeatedStationController") as SeatedStationController
	var seat := office.operator_seat
	var director := office.shift_director
	var ic := office.player.get_node_or_null("InteractionController") as InteractionController
	var chair_act := office.get_node_or_null("Chair/Interactable") as Interactable
	var key := office.session_controller.telegraph_key
	var key_act := key.get_interactable()

	seat.approach_duration = 0.0
	seat.sit_duration = 0.0
	seat.stand_duration = 0.0

	# 1. Seated in PRE_SHIFT: can stand up freely and both duty strip and key tooltip describe the watch
	_check(seat.sit(), "Player sits down in PRE_SHIFT")
	await process_frame
	_check(station.is_activated() and station.can_stand_up() and station._btn_stand.visible,
		"Stand button is visible and can_stand_up() is true before opening the line")

	GameLocale.lock_language_for_test("ru")
	GameLocale.refresh_office_locale(office)
	var ru_texts := station._duty_texts()
	var ru_key_tip := station._friendly_cursor_label(key_act)
	_check(ru_texts.primary.contains("НАЧАЛО СМЕНЫ") and station._btn_stand.visible,
		"PRE_SHIFT Russian duty strip distinguishes standing from stopping the line")
	_check(ru_key_tip == "Открыть линию",
		"PRE_SHIFT Russian brass key tooltip names its action")

	GameLocale.lock_language_for_test("en")
	GameLocale.refresh_office_locale(office)
	var en_texts := station._duty_texts()
	var en_key_tip := station._friendly_cursor_label(key_act)
	_check(en_texts.primary.contains("SHIFT START") and station._btn_stand.visible,
		"PRE_SHIFT English duty strip distinguishes standing from stopping the line")
	_check(en_key_tip == ShiftDirector.PROMPT_OPEN_LINE,
		"PRE_SHIFT English brass key tooltip names its action")
	_check(key.prompt_message == ShiftDirector.PROMPT_OPEN_LINE,
		"ShiftDirector keeps PROMPT_OPEN_LINE unchanged for contracts")

	# 2. Stand up during PRE_SHIFT
	station._on_stand_pressed()
	await process_frame
	_check(not station.is_activated() and not office.player.seated_station_mode
		and not ic.cursor_mode and not seat.is_seated,
		"Standing up in PRE_SHIFT returns player to free-walk mode cleanly")
	_check(chair_act.can_interact() and chair_act.collision_layer == 2,
		"Chair interactable re-enables when standing up before opening the line")
	_check(not key_act.is_actionable,
		"Telegraph key disables while standing in PRE_SHIFT")

	# 3. Sit back down during PRE_SHIFT
	_check(seat.sit(), "Player can sit back down after standing in PRE_SHIFT")
	await process_frame
	_check(station.is_activated() and office.player.seated_station_mode and ic.cursor_mode,
		"Re-sitting re-activates seated workstation cleanly")
	_check(key_act.is_actionable and station.can_stand_up() and station._btn_stand.visible,
		"Brass key and pre-shift stand button both re-enable upon re-sitting")

	# 4. The button still works once the wire opens, without restarting the watch.
	_check(director.open_line(), "Opening the line starts active watch")
	await process_frame
	_check(station.can_stand_up() and station._btn_stand.visible, "Stand button remains available on the open line")
	director.set_process(false)
	director._phase_timer = 1.25
	station._btn_stand.pressed.emit()
	_check(not station.is_activated() and not ic.cursor_mode, "Stand button returns to walk on the open line")
	_check(director.get_phase() == ShiftDirector.Phase.WAITING and is_equal_approx(director.get_phase_timer(), 1.25),
		"Leaving the chair does not reset the call timer")
	chair_act.interact()
	_check(station.is_activated() and office.player.seated_station_mode and ic.cursor_mode,
		"The in-world chair returns control to the desk")

	# 5. A modal owns both inputs. Tab works again after the reader is put down.
	var tab_ev := InputEventKey.new()
	tab_ev.keycode = KEY_TAB
	tab_ev.pressed = true
	office.document_viewer.open_document("timetable_card", "Test", "Test")
	station._btn_stand.pressed.emit()
	_check(not station.can_stand_up() and seat.is_seated, "Stand button is blocked by the reader")
	station._unhandled_input(tab_ev)
	_check(station.is_activated() and ic.cursor_mode, "Tab cannot stand through the reader")
	office.document_viewer.close_document()
	office.document_viewer._finish_put_down()
	station._unhandled_input(tab_ev)
	_check(not seat.is_seated and not office.player.seated_station_mode and not ic.cursor_mode,
		"Tab stands during the active watch once the modal closes")
	chair_act.interact()

	# 6. At dawn (SHIFT_OVER), standing unlocks again
	director._set_phase(ShiftDirector.Phase.SHIFT_OVER)
	await process_frame
	_check(station.can_stand_up() and station._btn_stand.visible,
		"Stand button becomes available again when shift is over")
	station._on_stand_pressed()
	await process_frame
	_check(not station.is_activated() and not office.player.seated_station_mode and not ic.cursor_mode,
		"Standing up at dawn exits seated workstation cleanly")

	GameLocale.clear_test_override()
	office.queue_free()
	await process_frame
	print("Pre-shift stand/lock assertions: passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
