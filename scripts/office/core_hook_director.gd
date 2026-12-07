class_name CoreHookDirector
extends Node

const HOOK := "core_hook_water_watcher"
const SCRATCH := preload("res://audio/sfx/foley/pen_scratch_3.wav")
var hook_vignette_boost := 0.0
var scratches_played := 0
var tap_started := false
var _tap_due := false
var _stroke_hold := 0.0
var _scratch_due := false
var _scratch_done := false
var _resolved := false
var _outcome: StringName = &""
var _clock_left := 0.0
var _previous_clock_mute := false
var _scratch: AudioStreamPlayer3D
@onready var _office := get_parent() as M1OfficeController
@onready var _hand := _office.get_node("OperatorHandDirector") as OperatorHandDirector
@onready var _card := _office.get_node("TelegramFlashCard") as TelegramFlashCard
@onready var _lamp := _office.get_node("LampLife") as LampLife
@onready var _ambience := _office.get_node("OfficeAmbience") as OfficeAmbience

func _ready() -> void:
	process_priority = 21
	var session := _office.session_controller
	var paper := session.transcript_paper
	paper.get_writer_rig().glyph_contact.connect(_on_glyph_contact)
	session.transmission_finished.connect(_on_transmission_finished)
	session.session_completed.connect(_on_completed)
	session.scheduler.playback_started.connect(_on_wire_start)
	_scratch = AudioStreamPlayer3D.new()
	_scratch.stream = SCRATCH
	_scratch.bus = &"Foley"
	_scratch.pitch_scale = 0.78
	_scratch.volume_db = -16.0
	add_child(_scratch)
	_scratch.global_position = paper.global_position

func _on_glyph_contact(index: int) -> void:
	var scenario := _office.session_controller.get_current_scenario()
	if index < 5 or scenario == null or scenario.scenario_id != HOOK:
		return
	_hand.pulse_false_word_spasm(0.42, 0.35)
	_stroke_hold = 0.35

func _on_transmission_finished(scenario: TelegraphScenarioData) -> void:
	if scenario.scenario_id == HOOK and not _scratch_done:
		_scratch_due = true

func _on_completed(scenario: TelegraphScenarioData) -> void:
	if scenario.scenario_id != HOOK or _resolved:
		return
	_resolved = true
	_outcome = _office.session_controller.get_resolved_outcome()

func _on_wire_start(_schedule: MorsePlaybackScheduleData) -> void:
	_scratch.stop()

func _process(delta: float) -> void:
	advance(delta)

func advance(delta: float) -> void:
	_stroke_hold = maxf(0.0, _stroke_hold - delta)
	var copying := _office.session_controller.transcript_paper.get_writer_rig().is_active()
	var goal := 0.55 if _stroke_hold > 0.0 or (copying and hook_vignette_boost > 0.0) else 0.0
	hook_vignette_boost = move_toward(hook_vignette_boost, goal, delta * (3.5 if goal > 0.0 else 0.85))
	if _clock_left > 0.0:
		_clock_left = maxf(0.0, _clock_left - delta)
		if _clock_left == 0.0:
			_ambience.clock_muted = _previous_clock_mute
	if TensionDirector.wire_busy(_office) or _office.is_world_view_blocked() or get_tree().paused:
		return
	if _tap_due and not _office.shift_director.is_shift_over() and _hand.trigger_one_shot_tap():
		tap_started = true
		_tap_due = false
	if _scratch_due:
		_scratch_due = false
		_scratch_done = true
		scratches_played += 1
		if DisplayServer.get_name() != "headless":
			_scratch.play()
	if _outcome == &"" or _office.shift_director.dispatch._completion_waiting:
		return
	if _outcome == TelegraphScenarioData.OUTCOME_FILED_AS_COPIED:
		_lamp.gust(0.70)
		tap_started = _hand.trigger_one_shot_tap()
		_tap_due = not tap_started
	elif _outcome == TelegraphScenarioData.OUTCOME_AMENDED_TRUE:
		_previous_clock_mute = _ambience.clock_muted
		_ambience.clock_muted = true
		_clock_left = 2.4
	_outcome = &""
	_card.request_card("5 ЗНАКОВ НА ЛЕНТЕ.\n7 НА БУМАГЕ.", "5 MARKS ON THE TAPE.\n7 ON THE PAGE.", 0.60)
