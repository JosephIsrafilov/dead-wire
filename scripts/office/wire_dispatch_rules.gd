class_name WireDispatchRules
extends Node3D

## The dispatcher owns block occupancy and the final hand-off, not the desk pins.
const ACK_SECONDS := 14.0
const ALARM_SECONDS := 2.0
const ACK := "GO"
const NO_ACK := "BC SLEEPING"
const MJ_CHECK := "DN SAYS HOLD MJ DEAD"
const WORK_DEPARTS := "RS DN WORK 14 WEST"
const WORK_ARRIVES := "DN RS 14 IN"
const WHISTLE := preload("res://audio/sfx/train/train_whistle.wav")
const BLOCK_FACT := &"a2_work_14_on_single_track"
const SAFE_HOLD := "HOLD"
const CLEAR := "CLEAR EAST"

const RISK_IDS := ["baseline_train_17", "attention_hold_freight", "a2_mail_one", "a2_bogus_mj_ore",
	"n2_train_14_clear", "n2_bogus_mj_hold", "a2_n2_work_block", "a2_n2_mail_one"]

signal service_sent(text: String)
signal service_heard(text: String)
signal block_changed(occupied: bool)
signal block_bulletin_completed(occupied: bool)
signal citation_reported(scenario_id: String)
signal party_line_logged(entry: Dictionary)

var enabled := true
var require_manual_ack := false
var party_log: Array[Dictionary] = []
var block_occupied := false
var ack_remaining := -1.0
var _alarm_remaining := -1.0
var _alarm: TelegraphScenarioData
var _alarm_has_emergency := false
var _citations: Dictionary[String, Dictionary] = {}
var _checks: Dictionary = {}
var _completion_waiting := false
var _service_queue: Array[String] = []
var _query_reply := ""
var clean_query_active := false
var _official_reply := ""
var _caption_text := ""
var _caption_schedule: MorsePlaybackScheduleData
var _party_schedule: MorsePlaybackScheduleData
var _party_text := ""
var _outdoor: AudioStreamPlayer3D

@onready var _office := get_parent() as M1OfficeController
@onready var _director := _office.get_node("ShiftDirector") as ShiftDirector
@onready var _session := _office.session_controller
@onready var _world := get_node("/root/WorldState") as WorldStateStore
@onready var _knowledge := get_node("/root/KnowledgeState") as KnowledgeStateStore
@onready var _sender := _office.get_node("OperatorKeySender") as OperatorKeySender

func _ready() -> void:
	_session.routing_rule = expected_action
	_session.routing_resolved.connect(_on_route)
	_session.commit_recorded.connect(_on_filed)
	_session.scheduler.playback_completed.connect(_on_take_finished)
	_session.scheduler.playback_started.connect(_on_take_started)
	_session.scheduler.playback_cancelled.connect(_on_take_cancelled)
	_director.foreign_traffic_heard.connect(_on_party_line)
	_director.shift_opened.connect(_on_open)
	_outdoor = _player("EmergencyWhistle", Vector3(-3.0, 3.2, -8.0), WHISTLE, &"Events", -9.0)

func is_active() -> bool:
	return enabled and _director.enabled

func _on_open() -> void:
	party_log.clear()
	_set_block(false)

func expected_action(scenario: TelegraphScenarioData) -> String:
	if is_active() and block_occupied and scenario.expected_routing_action == CLEAR:
		return SAFE_HOLD
	return scenario.expected_routing_action

func _on_party_line(text: String) -> void:
	if not is_active():
		return
	_party_schedule = _session.scheduler.get_active_schedule()
	_party_text = text

func _on_take_finished(schedule: MorsePlaybackScheduleData) -> void:
	_director.refresh_key_state()
	if schedule == _caption_schedule:
		service_heard.emit(_caption_text)
		_caption_text = ""
		_caption_schedule = null
		clean_query_active = false
	if schedule != _party_schedule:
		return
	if _party_text == WORK_DEPARTS:
		_set_block(true)
		block_bulletin_completed.emit(true)
	elif _party_text == WORK_ARRIVES:
		_set_block(false)
		block_bulletin_completed.emit(false)
	var minutes := posmod(floori(_director.get_station_hours() * 60.0), 1440)
	var summary := ["Сверка времени", "Time audit"]
	if _party_text == WORK_DEPARTS:
		summary = ["Рабочий № 14 вышел на запад", "Work Extra 14 departed westbound"]
	elif _party_text == WORK_ARRIVES:
		summary = ["Рабочий № 14 прибыл в Данмор", "Work Extra 14 arrived at Dunmore"]
	var entry := {"time_str": "%02d:%02d" % [floori(minutes / 60.0), minutes % 60],
		"raw_text": _party_text, "summary_ru": summary[0], "summary_en": summary[1]}
	party_log.append(entry)
	party_line_logged.emit(entry.duplicate())
	_party_schedule = null

func _set_block(occupied: bool) -> void:
	_world.set_fact(BLOCK_FACT, occupied)
	if block_occupied != occupied:
		block_occupied = occupied
		block_changed.emit(occupied)

func _on_route(action: String, outcome: TelegraphSessionController.RoutingOutcome) -> void:
	if not is_active() or outcome != TelegraphSessionController.RoutingOutcome.INCORRECT:
		return
	var scenario := _session.get_current_scenario()
	if scenario == null or scenario.scenario_id not in RISK_IDS or _citations.has(scenario.scenario_id):
		return
	# The old train/freight wage facts already charge these faults. New faults add one citation each.
	if scenario.scenario_id.begins_with("a2_"):
		_world.set_fact(citation_fact(scenario.scenario_id), true)
	_citations[scenario.scenario_id] = {
		"id": scenario.scenario_id, "action": action, "required": expected_action(scenario),
		"occupied": block_occupied, "block_hold": block_occupied and scenario.expected_routing_action == CLEAR,
	}
	_alarm = scenario
	_alarm_remaining = ALARM_SECONDS
	_alarm_has_emergency = action == CLEAR and (
		block_occupied or scenario.scenario_id == "attention_hold_freight"
		or scenario.transmission_data.true_message.begins_with("MJ "))
	if _alarm_has_emergency:
		_world.set_fact(StringName("a2_emergency_stop_" + scenario.scenario_id), true)

static func citation_fact(scenario_id: String) -> StringName:
	return StringName("a2_route_citation_" + scenario_id)

func citation_snapshot(scenario_id: String) -> Dictionary:
	return _citations.get(scenario_id, {}).duplicate()

func _on_filed(_id: String, _action: StringName, _word: String) -> void:
	if is_active() and require_manual_ack:
		ack_remaining = ACK_SECONDS
		_director.refresh_key_state()

func hold_completed_slot(reply: String) -> bool:
	if not is_active():
		return false
	var service_playing := _caption_schedule != null and _session.scheduler.is_playing()
	if ack_remaining < 0.0 and _alarm == null and _service_queue.is_empty() and not service_playing:
		return false
	_completion_waiting = true
	_official_reply = reply
	return true

## Called from the director's deterministic clock (before its phase tick).
func advance(delta: float) -> bool:
	if not is_active():
		return false
	_flush_clocks(delta)
	if not _sender.has_manual_take():
		if _alarm != null and _alarm_remaining <= 0.0:
			_send_alarm()
		elif not _service_queue.is_empty() and _send(_service_queue.front()):
			_service_queue.pop_front()
	if not _completion_waiting:
		return false
	var service_playing := _caption_schedule != null and _session.scheduler.is_playing()
	if ack_remaining >= 0.0 or _alarm != null or not _service_queue.is_empty() or service_playing:
		return true
	var reply := _official_reply
	_official_reply = ""
	_completion_waiting = false
	_director.finish_booked_slot(reply)
	return true

func _flush_clocks(delta: float) -> void:
	if _alarm != null:
		_alarm_remaining -= delta
	if ack_remaining < 0.0:
		return
	ack_remaining -= delta
	if ack_remaining <= 0.0:
		ack_remaining = -1.0
		_service_queue.append(NO_ACK)
		_director.refresh_key_state()

func is_keying() -> bool:
	return _sender.has_manual_take()

func can_check() -> bool:
	return is_active() and _session.get_state() in [TelegraphSessionController.State.VERIFYING,
		TelegraphSessionController.State.AWAITING_ROUTE,
		TelegraphSessionController.State.AWAITING_COMMIT]

func has_checked(scenario_id: String) -> bool:
	return _checks.has(scenario_id)

func manual_prompt() -> String:
	if not is_active() or not _director.is_operator_seated() or _session.scheduler.is_playing():
		return ""
	if ack_remaining >= 0.0:
		return GameLocale.pick("Дать отбой · ·", "Acknowledge · ·")
	var scenario := _session.get_current_scenario()
	if can_check() and scenario != null and not _checks.has(scenario.scenario_id):
		return GameLocale.pick("Проверить передачу — · —", "Query the order — · —")
	return ""

## Only accepts physically decoded takes. The raw timing has already reached the register.
func accept_manual_signal(code: String) -> void:
	if not is_active():
		return
	var scenario := _session.get_current_scenario()
	if scenario == null:
		return
	if code == "I" and ack_remaining >= 0.0:
		ack_remaining = -1.0
		_knowledge.learn(StringName("a2_acknowledged_" + scenario.scenario_id))
		_service_queue.append(ACK)
		_director.refresh_key_state()
	elif code == "K" and can_check() and not _checks.has(scenario.scenario_id):
		_checks[scenario.scenario_id] = true
		_knowledge.learn(StringName("a2_checked_" + scenario.scenario_id))
		var original := scenario.transmission_data.true_message
		_query_reply = MJ_CHECK if scenario.requires_routing and original.begins_with("MJ ") else original
		_service_queue.append(_query_reply)
		_director.refresh_key_state()

func _send(text: String) -> bool:
	if _session.scheduler.is_playing():
		return false
	clean_query_active = text == _query_reply
	if _director.send_stray_on_wire(text) <= 0.0:
		clean_query_active = false
		return false
	if clean_query_active:
		_query_reply = ""
	_caption_schedule = _session.scheduler.get_active_schedule()
	_caption_text = text
	service_sent.emit(text)
	return true

func _send_alarm() -> void:
	if not _send(_alarm.misroute_wire_signal if not _alarm.misroute_wire_signal.is_empty() else "DN BC HOLD ALL"):
		return
	var id := _alarm.scenario_id
	_alarm = null
	_knowledge.learn(citation_fact(id))
	citation_reported.emit(id)
	if DisplayServer.get_name() != "headless":
		if _alarm_has_emergency:
			_outdoor.play()

func _on_take_cancelled(schedule: MorsePlaybackScheduleData, _elapsed: float) -> void:
	if schedule == _caption_schedule:
		_caption_schedule = null
		_caption_text = ""
		clean_query_active = false
	if schedule == _party_schedule:
		_party_schedule = null
		_director._party_line_played_slots.erase(_director.get_slot_index())

func _on_take_started(_schedule: MorsePlaybackScheduleData) -> void:
	_director.refresh_key_state()
	if _outdoor != null:
		_outdoor.stop()

func _player(node_name: String, at: Vector3, stream: AudioStream, bus: StringName, db: float) -> AudioStreamPlayer3D:
	var voice := AudioStreamPlayer3D.new()
	voice.name = node_name
	voice.position = at
	voice.stream = stream
	voice.bus = bus
	voice.volume_db = db
	voice.unit_size = 3.5
	voice.max_distance = 30.0
	voice.attenuation_filter_cutoff_hz = 1550.0
	add_child(voice)
	return voice
