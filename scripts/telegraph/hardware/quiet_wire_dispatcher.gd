extends Node

const REPLY_DELAY := 1.2
const REPLIES := {"JC": "MJ NOT COLE", "1885": "OCT 14"}
const FACTS := {"JC": &"secret_wire_jc_reply", "1885": &"secret_wire_1885_reply"}

var _used := {}
var _pending := ""
var _active := ""
var _remaining := 0.0
var _take: MorsePlaybackScheduleData
@onready var _office := get_parent() as M1OfficeController
@onready var _sender := _office.get_node("OperatorKeySender") as OperatorKeySender
@onready var _watch := _office.get_node("ShiftDirector") as ShiftDirector
@onready var _scheduler := _office.session_controller.scheduler

func _ready() -> void:
	_sender.quiet_take_decoded.connect(_on_decoded)
	_scheduler.playback_completed.connect(_on_completed)
	_scheduler.playback_cancelled.connect(_on_cancelled)
	process_priority = 12

func _quiet() -> bool:
	return _watch.get_phase() == ShiftDirector.Phase.WAITING and _watch.is_room_quiet() \
		and not TensionDirector.wire_busy(_office) and not _office.is_world_view_blocked() \
		and _office.player.seated_station_mode

func _on_decoded(code: String) -> void:
	if REPLIES.has(code) and not _used.has(code) and _pending.is_empty() and _quiet():
		_pending = code
		_remaining = REPLY_DELAY

func _process(delta: float) -> void:
	if _pending.is_empty():
		return
	if not _quiet() or _sender.has_manual_take():
		_pending = ""
		return
	_remaining -= delta
	if _remaining > 0.0:
		return
	var code := _pending
	_pending = ""
	var sequence := AmericanMorseEncoder.new().encode(REPLIES[code], _watch.alphabet)
	if sequence == null:
		return
	var schedule := MorseScheduleCompiler.new().compile(sequence, _watch.playback_profile)
	# Reject a take that would extend the wait or brush against a booked call.
	if schedule == null or schedule.total_duration_seconds + 0.15 \
			>= _watch.get_current_wait_seconds() - _watch.get_phase_timer():
		return
	if _watch.send_stray_on_wire(REPLIES[code]) > 0.0:
		_used[code] = true
		_active = code
		_take = _scheduler.get_active_schedule()

func _on_completed(schedule: MorsePlaybackScheduleData) -> void:
	if _take == null or schedule != _take:
		return
	var knowledge := get_node("/root/KnowledgeState") as KnowledgeStateStore
	knowledge.learn(FACTS[_active])
	_take = null
	_active = ""

func _on_cancelled(schedule: MorsePlaybackScheduleData, _seconds: float) -> void:
	if _take != null and schedule == _take:
		_take = null
		_active = ""
