class_name NightShiftProfile
extends Node

const HOOK := preload("res://data/scenarios/n2_scenario_3_dead_heard.tres")
const GUIDANCE := preload("res://data/night_guidance/n2_guidance.tres")
const KNOCK := preload("res://audio/sfx/foley/board_door.wav")
const KNOCK_OFFSETS := [0.0, 0.24, 0.62]
const KNOCK_LENGTHS := [0.15, 0.30, 0.15]

var _office: M1OfficeController
var _director: ShiftDirector
var _tension: TensionDirector
var _murmur: MurmurCaption
var _knock: AudioStreamPlayer3D
var _early_knock_due := false
var _early_knock_done := false
var _late_knock_due := false
var _late_stamp_due := false
var _late_stamp_sent := false
var _knock_age := 0.0
var _next_knock := 3
var _knock_release := 0.0
var knock_beats_played: Array[float] = []

func _ready() -> void:
	set_process(false)
	var campaign := get_node_or_null("/root/CampaignState") as CampaignStateStore
	if campaign == null or campaign.day_index <= 1:
		return
	_office = get_parent() as M1OfficeController
	(_office.get_node("WireDispatchRules") as WireDispatchRules).require_manual_ack = true
	_director = _office.get_node("ShiftDirector") as ShiftDirector
	_murmur = _office.get_node("MurmurCaption") as MurmurCaption
	_tension = _office.get_node("TensionDirector") as TensionDirector
	_tension.menace = campaign.starting_watch_menace(get_node("/root/WorldState") as WorldStateStore)
	_tension.activate(_office)
	(_office.get_node("StationGalvanometer") as StationGalvanometer).activate(_tension)
	(_office.get_node("GlassArmCramp") as GlassArmCramp).activate(_office, campaign)
	(_office.get_node("ShepardWireDrone") as ShepardWireDrone).activate(_tension)
	if campaign.day_index == 2:
		_configure_night_two()

func _configure_night_two() -> void:
	_office.watch = preload("res://data/scenarios/a2_night_two.tres")
	_director.closing_sign_trouble = "OS 14"
	(_office.get_node("NightGuidance") as NightGuidanceController).data = GUIDANCE
	for child in ["SilenceThree", "WindowFigureStaging", "ServiceShutterEvent"]:
		_office.get_node(child).process_mode = Node.PROCESS_MODE_DISABLED
	(_office.get_node("TimetableCard") as TimetableCard).night_two = true
	(_office.get_node("DispatchLedger") as DispatchLedger).night_two = true
	(_office.get_node("DutySheet") as DutySheet).night_two = true
	_office.dawn_evidence.night_two = true
	var end_card := _office.get_node("ShiftEndCard") as ShiftEndCard
	end_card.night_two = true
	end_card.again_button.hide()
	end_card._apply_locale()
	(_office.get_node("UneaseDirector") as UneaseDirector).scripted_hush_enabled = false
	var staging := _office.get_node("WindowFigureStaging") as WindowFigureStaging
	# A disabled processing mode alone does not stop signal callbacks.
	var shutter := _office.get_node("ServiceShutterEvent") as ServiceShutterEvent
	shutter.clearance_slip_delivered.disconnect(staging._on_yard_knock)
	staging.figure.event_started.disconnect(staging._on_figure_started)
	staging.figure.event_observed.disconnect(staging._on_figure_observed)
	var ambience := _office.get_node("OfficeAmbience") as OfficeAmbience
	ambience.wire_player.stop()
	_director.session.session_completed.connect(_on_slot_complete)
	_director.session.scheduler.playback_started.connect(_on_wire_start)
	_knock = AudioStreamPlayer3D.new()
	_knock.name = "FloorKnock"
	_knock.stream = KNOCK
	_knock.bus = &"Foley"
	_knock.position = Vector3(-0.6, -0.08, -1.2)
	_knock.pitch_scale = 0.62
	_knock.volume_db = -14.0
	_knock.unit_size = 1.1
	_knock.max_distance = 8.0
	add_child(_knock)
	set_process(true)

func _process(delta: float) -> void:
	advance(delta)

func advance(delta: float) -> void:
	if _knock == null:
		return
	if not _early_knock_done and _director.get_phase() == ShiftDirector.Phase.WAITING \
			and _director.get_slot_index() == 3 and _director.get_phase_timer() >= 9.0:
		_early_knock_due = true
	if (_early_knock_due or _late_knock_due) and not _director.session.scheduler.is_playing() \
			and not _tension.is_critical_protected() and not _director.dispatch._completion_waiting:
		if _early_knock_due:
			_early_knock_done = true
		_late_stamp_due = _late_knock_due
		_early_knock_due = false
		_late_knock_due = false
		_begin_knocks()
		return
	if TensionDirector.wire_busy(_office):
		return
	if _late_stamp_due and not _late_stamp_sent and _next_knock == KNOCK_OFFSETS.size() \
			and _knock_age >= _knock_release:
		_late_stamp_sent = true
		(_office.get_node("TelegramFlashCard") as TelegramFlashCard).request_card("·  —  ·", "·  —  ·", 0.42)
	if _next_knock >= KNOCK_OFFSETS.size() and not _knock.playing and (not _late_stamp_due or _late_stamp_sent):
		return
	_knock_age += delta
	if _knock.playing and _knock_age >= _knock_release:
		_knock.stop()
	while _next_knock < KNOCK_OFFSETS.size() and _knock_age + 0.000001 >= KNOCK_OFFSETS[_next_knock]:
		_play_knock()

func _begin_knocks() -> void:
	_knock_age = 0.0
	_next_knock = 0
	_play_knock()
	var world := get_node("/root/WorldState") as WorldStateStore
	var knowledge := get_node("/root/KnowledgeState") as KnowledgeStateStore
	world.set_fact(&"night2_triple_knock_occurred", true)
	knowledge.learn(&"heard_night2_triple_knock")
	_murmur.show_outside_line(GameLocale.pick(
		"За стеклом пусто. Стучит под половицами.", "Nobody at the glass. It's under the floorboards."))

func _play_knock() -> void:
	knock_beats_played.append(KNOCK_OFFSETS[_next_knock])
	_knock_release = KNOCK_OFFSETS[_next_knock] + KNOCK_LENGTHS[_next_knock]
	_knock.volume_db = -11.0 if _next_knock == 1 else -16.0
	if DisplayServer.get_name() != "headless":
		_knock.play()
	_next_knock += 1

func _on_wire_start(_schedule: MorsePlaybackScheduleData) -> void:
	_knock.stop()
	if _late_stamp_due and not _late_stamp_sent and _knock_age < _knock_release:
		_late_stamp_due = false
		_late_knock_due = true
	_next_knock = KNOCK_OFFSETS.size()

func _on_slot_complete(scenario: TelegraphScenarioData) -> void:
	if scenario == HOOK and not _late_stamp_sent and not _late_stamp_due:
		_late_knock_due = true
		_office.dawn_evidence.reveal()
