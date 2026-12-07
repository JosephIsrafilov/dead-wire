extends SceneTree

const VIEW := SeatedStationController.View
const PHASE := ShiftDirector.Phase
const STATE := TelegraphSessionController.State
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var office := (load("res://scenes/office/m1_office.tscn") as PackedScene).instantiate() as M1OfficeController
	root.add_child(office)
	await process_frame
	var murmur := office.get_node("MurmurCaption") as MurmurCaption
	office.get_node("ShiftArrival").skip_immediately()
	_check(not murmur.is_visible_on_screen() and murmur.get_murmur_top() == -264.0,
		"Arrival leaves the lower caption channel clear")
	var watch := office.shift_director
	var session := office.session_controller
	var lamp := office.get_node("LampLife") as LampLife
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	for lang in ["ru", "en"]:
		GameLocale.lock_language_for_test(lang)
		campaign.day_index = 1
		watch._slot_index = 0
		watch._phase = PHASE.PRE_SHIFT
		lamp.wick = 0.1
		_expect(office, VIEW.DESK, "колесо", "wheel")
		lamp.wick = 1.0
		_expect(office, VIEW.DESK, "ключ", "key")
		watch._phase = PHASE.CALLING
		_expect(office, VIEW.DESK, "[Пробел]", "[Space]")
		watch._phase = PHASE.AWAITING_ROUTE
		for state in [STATE.RECEIVING, STATE.COPYING]:
			session._state = state
			_expect(office, VIEW.DESK, "клопфер", "sounder")
		session._state = STATE.VERIFYING
		_expect(office, VIEW.DESK, "[T]", "[T]")
		session._state = STATE.AWAITING_ROUTE
		_expect(office, VIEW.DESK, "17", "17")
		_expect(office, VIEW.LEFT_SIGNAL, "[1]", "[1]")
		session._state = STATE.AWAITING_COMMIT
		_expect(office, VIEW.LEFT_SIGNAL, "[W]", "[W]")
		_expect(office, VIEW.RIGHT_FILING, "Оригинал", "Original")
		watch._slot_index = 1
		session._state = STATE.VERIFYING
		_expect(office, VIEW.DESK, "Приказ", "Order")
		session._state = STATE.AWAITING_ROUTE
		var route := _text(office, VIEW.LEFT_SIGNAL)
		_check(route.contains("[1]") and route.contains("[2]"), "Freight offers both stops without choosing for the player")
		_expect(office, VIEW.DESK, "Приказ", "Order")
		session._state = STATE.AWAITING_COMMIT
		_expect(office, VIEW.RIGHT_FILING, "Оригинал", "Original")
		watch._slot_index = 2
		session._state = STATE.VERIFYING
		_expect(office, VIEW.DESK, "[T]", "[T]")
		session._state = STATE.AWAITING_COMMIT
		_expect(office, VIEW.DESK, "Перо", "pen")
		_expect(office, VIEW.RIGHT_FILING, "[W]", "[W]")
		office.get_node("DeskAmendment")._pending[session.get_current_scenario().scenario_id] = "FIX"
		_expect(office, VIEW.RIGHT_FILING, "правку", "Correction")
		office.get_node("DeskAmendment")._pending.clear()
		campaign.day_index = 2
		watch._phase = PHASE.PRE_SHIFT
		_expect(office, VIEW.DESK, "I / K", "I / K")
		watch._phase = PHASE.WAITING
		var dispatch := office.get_node("WireDispatchRules") as WireDispatchRules
		var meter := office.get_node("StationGalvanometer") as StationGalvanometer
		dispatch.ack_remaining = 9.0
		meter.potential = 0.4
		_expect(office, VIEW.DESK, "«I»", "I (· ·)")
		_expect(office, VIEW.DESK, "реостат", "rheostat")
		meter.has_trimmed_battery = true
		_check(not _text(office, VIEW.DESK).contains(GameLocale.pick("реостат", "rheostat")),
			"Rheostat instructions do not repeat after the first trim")
		meter.has_trimmed_battery = false
		dispatch.ack_remaining = -1.0
		meter.potential = 1.0
	GameLocale.clear_test_override()
	office.queue_free()
	await process_frame
	quit(int(failures > 0))

func _text(office: M1OfficeController, view: int) -> String:
	var copy := SeatedHudCopy.duty_texts(office, view, VIEW)
	return copy.primary + "\n" + copy.sub

func _expect(office: M1OfficeController, view: int, ru: String, en: String) -> void:
	var expected := GameLocale.pick(ru, en)
	_check(_text(office, view).contains(expected), "Duty strip contains %s" % expected)

func _check(ok: bool, message: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + message)
	failures += int(not ok)
