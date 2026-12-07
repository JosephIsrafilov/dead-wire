class_name OfficeSurvivalPressure
extends Node

const READABLE_WICK := 0.42
const COLD_HEAT := 0.50
const STOKE_BELOW := 0.78

@onready var _office := get_parent() as M1OfficeController
@onready var _lamp := _office.get_node("LampLife") as LampLife
@onready var _tension := _office.get_node("TensionDirector") as TensionDirector
@onready var _ambience := _office.get_node("OfficeAmbience") as OfficeAmbience
@onready var _glass := _office.get_node("WindowGlassMirror") as WindowGlassMirror
@onready var _campaign := get_node_or_null("/root/CampaignState") as CampaignStateStore

var _cold_noted := false

static func teaches_copy(office: M1OfficeController) -> bool:
	if office == null or not office.is_shift_directed() or office.shift_director.get_slot_index() != 0:
		return false
	var campaign := office.get_node_or_null("/root/CampaignState") as CampaignStateStore
	return campaign == null or campaign.day_index <= 1

static func dark_copy() -> String:
	return GameLocale.pick(
		"Слишком темно над столом — прибавьте фитиль лампы",
		"Too dark at the desk — turn up the lamp wick"
	)

func can_read() -> bool:
	return _lamp.wick >= READABLE_WICK

func try_read() -> bool:
	if can_read():
		return true
	if not _office.session_controller.scheduler.is_playing():
		(_office.get_node("MurmurCaption") as MurmurCaption).show_outside_line(dark_copy(), 2.8)
	return false

func _ready() -> void:
	# The office writes its ordinary status first; the light gate follows it.
	process_priority = 1
	_bind_paper.call_deferred()

func _bind_paper() -> void:
	_office.session_controller.transcript_paper.read_guard = try_read

func _process(delta: float) -> void:
	advance(delta)

func advance(delta: float) -> void:
	var register := _office.session_controller.get_tape_register()
	if register != null:
		register.spring_run_down_enabled = not teaches_copy(_office)
	_update_paper_light()
	refresh_heat()
	_update_window_pressure(delta)

func _update_paper_light() -> void:
	var paper := _office.session_controller.transcript_paper
	var previous := paper.get_node("PreviousSheet/Interactable") as Interactable
	var light := can_read()
	previous.prompt_text = GameLocale.pick("Прочитать предыдущую копию", "Read Previous Copy") if light else dark_copy()
	var current := paper.get_interactable()
	if not light and current.is_actionable:
		current.prompt_text = dark_copy()
	paper.get_label_3d().visible = light
	(paper.get_node("PreviousSheet/PreviousSheetText") as Label3D).visible = light
	paper.get_amendment().visible = light

func refresh_heat() -> void:
	var cold := clampf((COLD_HEAT - _lamp.stove_heat) / 0.18, 0.0, 1.0)
	var mitigation := 0.5 if _campaign != null and _campaign.get_hand_steadiness_bonus() > 0 else 1.0
	var session := _office.session_controller
	session.telegraph_key.cold_delay_seconds = 0.28 * cold * mitigation
	var rig := session.transcript_paper.get_writer_rig()
	if rig != null:
		rig.cold_tremor_intensity = 0.32 * cold * mitigation
	_ambience.stove_cooling_db = -18.0 * (1.0 - clampf((_lamp.stove_heat - 0.32) / 0.68, 0.0, 1.0))
	if cold > 0.0 and not _cold_noted and not _office.is_world_view_blocked() \
			and not NightGuidanceController.wire_busy(session):
		_cold_noted = true
		(_office.get_node("MurmurCaption") as MurmurCaption).show_outside_line(GameLocale.pick(
			"У печки остыла зола. Пальцы на ключе одеревенели.",
			"The ash in the stove's gone cold. My fingers are stiff on the key."
		), 3.5)

func pen_resistance() -> float:
	var cold := _office.session_controller.telegraph_key.cold_delay_seconds / 0.28
	return maxf(cold, _tension.menace * 0.7)

func _update_window_pressure(delta: float) -> void:
	var director := _office.shift_director
	if (_campaign == null or _campaign.day_index <= 1) and director.get_slot_index() >= 1 \
			and not director.is_shift_over() and not _tension.enabled:
		_tension.activate(_office, false)
		_ambience.wire_player.stop()
		(_office.get_node("ShepardWireDrone") as ShepardWireDrone).activate(_tension)
	var figure := _office.window_observation
	var close_figure := figure != null and figure.is_active \
		and figure.get_stage() == AttentionObservationTarget.Stage.CLOSE_WINDOW
	var looking_out := _glass.is_looking_at_pane()
	_tension.window_pressure_rate = 0.0
	if _office.is_world_view_blocked() or director.is_shift_over():
		return
	if close_figure and _glass.yard_visibility_now < 0.35 and not looking_out:
		_tension.window_pressure_rate = 0.105
	elif _lamp.wick < READABLE_WICK and looking_out:
		_tension.relieve(delta * 0.13)
