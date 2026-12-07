extends "res://scripts/town/foundation_interior.gd"

const FITTINGS := preload("res://scripts/town/bcw_assay_furnishings.gd")
const REPORT := preload("res://data/town/assay_water_report_1885.tres")
const WAGES := preload("res://data/town/paymaster_wage_ledger.tres")
const ACTOR := preload("res://scripts/town/foundation_named_actor.gd")
const SURVEY := preload("res://data/town/bcw_survey_1885.tres")

const DISTRACTED := &"sterling_distracted"
const DISTRACTION_SECONDS := 22.0
const SAFE_ROUTE := [Vector3(1.35, 0, 3.59), Vector3(1.55, 0, 2.28), Vector3(2.68, 0, 2.24)]
const DESK_YAW := -2.70

var _dialogue: LivingCinemaDirector
var _auditor: TownNpcActor
var _reprimand: Tween
var _permit_requested := false
var _errand: Tween
var _world: WorldStateStore

func _ready() -> void:
	mount(FITTINGS)
	_world = get_node("/root/WorldState") as WorldStateStore
	_clear_distraction()
	target("WaterReport1885", FITTINGS.REPORT, Vector3(0.54,0.17,0.36), "Прочесть отчёт пробирной 1885 г.",
		"Read the 1885 Assay Report", _read_company_book.bind(REPORT, &"read_bcw_assay_water_report"))
	target("RailSurveyMap", FITTINGS.MAP, Vector3(0.25,0.86,1.20), "Изучить карту ветки MJ", "Study the MJ Spur Survey",
		read_document.bind(SURVEY, &"studied_bcw_survey_1885"))
	target("PaymasterLedger", FITTINGS.LEDGER, Vector3(0.51,0.18,0.36), "Прочесть журнал кассира", "Read the Wages Ledger",
		_read_company_book.bind(WAGES, &"read_bcw_wages_ledger"))
	target("CompanySafe", FITTINGS.SAFE, Vector3(0.99,1.13,0.26), "Осмотреть сейф компании", "Inspect the Company Safe",
		inspect.bind("Сейф Холла. У кассира один ключ — и тот носит при себе.",
			"A Hall safe. One key, and the paymaster keeps it on him.",
			&"inspected_bcw_company_safe"))
	target("AssayExit", FITTINGS.EXIT, Vector3(1.20,2.26,0.20), "Выйти на тротуар", "Step Out to the Boardwalk",
		leave.bind(&"assay_porch"))
	_mount_auditor()
	refresh_locale()

func _mount_auditor() -> void:
	var hud := LivingCinemaHud.new()
	hud.name = "LivingCinemaHud"
	add_child(hud)
	_dialogue = LivingCinemaDirector.new()
	_dialogue.name = "LivingCinemaDirector"
	add_child(_dialogue)
	_dialogue.configure(player, hud, pause_menu)
	_dialogue.set_action_handler(_request_permit_check)
	_dialogue.dialogue_started.connect(func(_actor, _graph):
		thoughts.clear_thought()
		thoughts.hide()
		_hud.hide())
	_dialogue.dialogue_ended.connect(func(_actor, _graph):
		thoughts.show()
		_hud.show()
		if _permit_requested:
			_permit_requested = false
			_begin_permit_check())
	var auditor := ACTOR.new()
	auditor.name = "ArthurSterling"
	auditor.role = &"sterling"
	auditor.position = FITTINGS.AUDITOR
	auditor.rotation.y = DESK_YAW
	auditor.player_camera = player.camera
	auditor.director = _dialogue
	auditor.world_blocked = func() -> bool: return is_world_view_blocked() or _errand != null
	add_child(auditor)
	_auditor = auditor

func _request_permit_check(action: StringName, _choice: DialogueChoiceData) -> StringName:
	if action == &"sterling_check_permit":
		_permit_requested = true
	return &""

func _begin_permit_check() -> void:
	if _reprimand != null:
		_reprimand.kill()
	_auditor.interactable.is_actionable = false
	_auditor.clear_look_target_override()
	_errand = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	var at: Vector3 = FITTINGS.AUDITOR
	for step: Vector3 in SAFE_ROUTE:
		_walk_leg(at, step)
		at = step
	_errand.tween_callback(_check_safe)
	_errand.tween_interval(DISTRACTION_SECONDS)
	_errand.tween_callback(_clear_distraction)
	for i in range(SAFE_ROUTE.size() - 1, 0, -1):
		_walk_leg(SAFE_ROUTE[i], SAFE_ROUTE[i - 1])
	_walk_leg(SAFE_ROUTE[0], FITTINGS.AUDITOR)
	_errand.tween_callback(_finish_permit_check)

func _walk_leg(from: Vector3, to: Vector3) -> void:
	var facing := to - from
	_errand.tween_callback(func() -> void:
		_auditor.rotation.y = atan2(facing.x, facing.z)
		_auditor.play_cue(&"walk"))
	_errand.tween_property(_auditor, "position", to, from.distance_to(to) / 1.65)

func _check_safe() -> void:
	var facing: Vector3 = FITTINGS.SAFE - _auditor.position
	_auditor.rotation.y = atan2(facing.x, facing.z)
	_auditor.play_cue(&"idle_prop")
	_auditor.set_look_target_override(to_global(FITTINGS.SAFE))
	_world.set_fact(DISTRACTED, true)

func _clear_distraction() -> void:
	if _world != null and _world.get_fact(DISTRACTED, false):
		_world.set_fact(DISTRACTED, false)
	if is_instance_valid(_auditor):
		_auditor.clear_look_target_override()

func _finish_permit_check() -> void:
	_auditor.rotation.y = DESK_YAW
	_auditor.play_cue(&"idle_prop")
	_auditor.interactable.is_actionable = true
	_errand = null

func leave(porch: StringName) -> void:
	_cancel_errand()
	super.leave(porch)

func _exit_tree() -> void:
	_cancel_errand()

func _cancel_errand() -> void:
	if _errand != null:
		_errand.kill()
		_errand = null
		_clear_distraction()

func _sterling_distracted() -> bool:
	return bool(_world.get_fact(DISTRACTED, false))

func _read_company_book(document: Resource, fact: StringName) -> void:
	if campaign().day_index >= 3 or knowledge().knows(&"sterling_books_authorized") \
			or _sterling_distracted() or not is_instance_valid(_auditor) or not _auditor.is_visible_in_tree():
		read_document(document, fact)
		return
	if _errand != null:
		thoughts.show_thought(GameLocale.pick("Стерлинг ещё рядом.", "Sterling is still within sight."), 2.0)
		return
	_auditor.play_cue(&"react_tell")
	_auditor.set_look_target_override(player.camera.global_position)
	if _reprimand != null:
		_reprimand.kill()
	_reprimand = create_tween()
	_reprimand.tween_interval(2.8)
	_reprimand.tween_callback(func() -> void:
		if is_instance_valid(_auditor) and not _dialogue.is_active():
			_auditor.clear_look_target_override())
	thoughts.show_thought(GameLocale.pick(
		"Стерлинг: Руки прочь от служебных книг, Крейн. Ваше дело — ночной ключ, не отчёты ревизии.",
		"Sterling: Hands off the company books, Crane. Your concern is the night key, not the audit."), 4.0)

func is_world_view_blocked() -> bool:
	return super.is_world_view_blocked() or (_dialogue != null and _dialogue.is_active())

func refresh_locale() -> void:
	super.refresh_locale()
	if _dialogue != null:
		if is_instance_valid(_auditor):
			_auditor.refresh_locale()
		_dialogue.refresh_locale()
