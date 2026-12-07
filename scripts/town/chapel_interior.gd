extends Node3D

const FITTINGS := preload("res://scripts/town/chapel_furnishings.gd")
const REGISTER := preload("res://data/town/parish_register_1885.tres")
const NOTE := preload("res://data/town/matteo_chapel_note.tres")
const TOWN := "res://scenes/town/black_creek_exterior.tscn"
const BELL_SFX := preload("res://audio/sfx/town/chapel_bell_toll.wav")
const WICK_SFX := preload("res://audio/sfx/foley/wick_turn.wav")
const ROOM_TONE := preload("res://audio/sfx/town/boarding_room_tone.wav")
const WIND := preload("res://audio/sfx/town/saloon_window_wind.wav")
const CANDLE_BED := preload("res://audio/sfx/ambience/stove_fire.wav")
const CREAK := preload("res://audio/sfx/foley/floor_creak_1.wav")
const PAPER := preload("res://audio/sfx/foley/paper_turn.wav")
const LATCH := preload("res://audio/sfx/foley/door_latch.wav")
const LEDGER_FACT := &"inspected_parish_ledger_1885"
const NOTE_FACT := &"read_matteo_note"

@onready var player: PlayerController = $Player
@onready var viewer: DocumentViewer = $DocumentViewer
@onready var pause_menu: PauseMenu = $PauseMenu
@onready var thoughts: DawnWalkThoughts = $DawnWalkThoughts
@onready var toast: CaseNotebookToast = $CaseNotebookToast
@onready var interaction: InteractionController = $Player/InteractionController

var _furnishings: FITTINGS
var _exit: Interactable
var _rope: Interactable
var _ledger: Interactable
var _note: Interactable
var _votive: Interactable
var _bell: AudioStreamPlayer3D
var _wick: AudioStreamPlayer3D
var _paper: AudioStreamPlayer3D
var _latch: AudioStreamPlayer3D
var _bell_ready_msec := 0
var _votive_lit := false
var _departing := false
var _dialogue: LivingCinemaDirector

func _enter_tree() -> void:
	if DisplayServer.get_name() != "headless":
		_enable_listener.call_deferred()

func _enable_listener() -> void:
	var viewport := get_viewport() as SubViewport
	if is_inside_tree() and viewport != null:
		viewport.set_as_audio_listener_3d(true)

func _ready() -> void:
	_furnishings = FITTINGS.new()
	_furnishings.name = "Furnishings"
	add_child(_furnishings)
	_furnishings.build()
	if _campaign().phase == CampaignStateStore.PHASE_DAY_TOWN and _campaign().day_index != 4:
		_mount_dialogue()
		var matteo := preload("res://scripts/town/father_matteo_chapel.gd").new()
		matteo.name = "FatherMatteo"
		matteo.position = Vector3(2.55, 0, 3.15)
		matteo.rotation.y = -2.55
		add_child(matteo)
	_exit = _target("ChapelExit", Vector3(0, 1.25, -6.12), Vector3(1.86, 2.35, 0.26), _leave)
	_rope = _target("ChapelBellRope", FITTINGS.ROPE_POINT, Vector3(0.38, 0.85, 0.34), _pull_rope)
	_ledger = _target("ParishLedger1885", FITTINGS.LEDGER_POINT, Vector3(0.55, 0.26, 0.38), _read_ledger)
	_note = _target("MatteoNote", FITTINGS.NOTE_POINT, Vector3(0.30, 0.23, 0.31), _read_note)
	_votive = _target("VotiveStand", FITTINGS.VOTIVE_POINT, Vector3(0.57, 0.67, 0.48), _light_votive)
	_bell = _audio("ChapelBell", BELL_SFX, Vector3(-2.65, 6.1, -5.15), &"Ambience", -8.0, 8.0)
	_wick = _audio("VotiveWick", WICK_SFX, FITTINGS.VOTIVE_POINT, &"Foley", -8.0, 1.8)
	var tone := _loop("RoomTone", ROOM_TONE, Vector3(0, 1.3, 0), -25.0, 7.0)
	var wind := _loop("WindowWind", WIND, Vector3(3.55, 2.2, 0), -22.0, 3.0)
	var candle := _loop("AltarCandleBed", CANDLE_BED, Vector3(0, 1.45, 5.35), -29.0, 1.8)
	candle.pitch_scale = 1.38
	var creak := _audio("RafterCreak", CREAK, Vector3(0, 4.6, 0.5), &"Ambience", -25.0, 3.7)
	creak.pitch_scale = 0.72
	_paper = _audio("PaperFoley", PAPER, FITTINGS.LEDGER_POINT, &"Foley", -21.0, 2.0)
	_latch = _audio("ExitLatch", LATCH, Vector3(0, 1.15, -6.04), &"Foley", -16.0, 2.0)
	if DisplayServer.get_name() != "headless":
		_start_room_audio.call_deferred([tone, wind, candle], creak)
	viewer.document_opened.connect(_on_document_changed)
	viewer.document_closed.connect(_on_document_changed)
	player.configure_footstep_surface(true, &"wood_saloon")
	player.set_movement_locked(false)
	player.aim_at(Vector3(0, 1.64, 5.2))
	player.reset_physics_interpolation()
	refresh_locale()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _mount_dialogue() -> void:
	var hud := LivingCinemaHud.new()
	hud.name = "LivingCinemaHud"
	add_child(hud)
	_dialogue = LivingCinemaDirector.new()
	_dialogue.name = "LivingCinemaDirector"
	add_child(_dialogue)
	_dialogue.configure(player, hud, pause_menu)
	_dialogue.dialogue_started.connect(func(_actor, _graph): thoughts.clear_thought(); thoughts.hide())
	_dialogue.dialogue_ended.connect(func(_actor, _graph): thoughts.show())

func _target(title: String, at: Vector3, size: Vector3, action: Callable) -> Interactable:
	var item := Interactable.new()
	item.name = title
	item.position = at
	item.collision_layer = 2
	item.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	item.add_child(collision)
	add_child(item)
	item.interacted.connect(action)
	return item

func _audio(title: String, stream: AudioStream, at: Vector3, bus: StringName,
		gain: float, reach: float) -> AudioStreamPlayer3D:
	var emitter := AudioStreamPlayer3D.new()
	emitter.name = title
	emitter.stream = stream
	emitter.position = at
	emitter.bus = bus
	emitter.volume_db = gain
	emitter.unit_size = reach
	add_child(emitter)
	return emitter

func _loop(title: String, clip: AudioStreamWAV, at: Vector3, gain: float, reach: float) -> AudioStreamPlayer3D:
	var repeat := clip.duplicate() as AudioStreamWAV
	repeat.loop_mode = AudioStreamWAV.LOOP_FORWARD
	repeat.loop_end = roundi(clip.get_length() * clip.mix_rate)
	return _audio(title, repeat, at, &"Ambience", gain, reach)

func _start_room_audio(emitters: Array, creak: AudioStreamPlayer3D) -> void:
	await get_tree().process_frame
	for emitter: AudioStreamPlayer3D in emitters:
		emitter.play()
	var timer := Timer.new()
	timer.one_shot = true
	add_child(timer)
	timer.timeout.connect(func() -> void:
		creak.play()
		timer.start(randf_range(16.0, 24.0)))
	timer.start(randf_range(16.0, 24.0))

func _page_at(item: Interactable) -> void:
	if DisplayServer.get_name() != "headless" and viewer.is_open():
		_paper.global_position = item.global_position
		_paper.play()

func refresh_locale() -> void:
	_exit.prompt_text = GameLocale.pick("Выйти во двор часовни", "Step Out to the Churchyard")
	_rope.prompt_text = GameLocale.pick("Потянуть за верёвку колокола", "Pull the Bell Rope")
	_ledger.prompt_text = GameLocale.pick("Открыть приходскую книгу 1885 г.", "Read 1885 Parish Register")
	_note.prompt_text = GameLocale.pick("Прочесть записку Отца Маттео", "Read Father Matteo's Note")
	_votive.prompt_text = GameLocale.pick("Свеча уже горит", "Your candle is already lit") if _votive_lit \
		else GameLocale.pick("Зажечь свечу", "Light a Votive Candle")
	pause_menu.refresh_locale()
	toast.refresh_locale()
	_furnishings.refresh_locale()
	if has_node("FatherMatteo"):
		$FatherMatteo.refresh_locale()
		_dialogue.refresh_locale()
	interaction.refresh_prompt()

func is_world_view_blocked() -> bool:
	return _departing or viewer.is_open() or pause_menu.is_paused or (_dialogue != null and _dialogue.is_active())

func _on_document_changed(_doc_id: String) -> void:
	var blocked := is_world_view_blocked()
	player.set_movement_locked(blocked)
	interaction.is_ui_blocked = blocked
	interaction.refresh_prompt()

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or is_world_view_blocked():
		return
	if event.physical_keycode == KEY_J or event.keycode == KEY_J:
		CaseNotebook.open_in(viewer, _knowledge(), _campaign())
		get_viewport().set_input_as_handled()

func _read_ledger() -> void:
	if not is_world_view_blocked():
		REGISTER.open_in(viewer, LEDGER_FACT)
		_knowledge().learn(LEDGER_FACT)
		_page_at(_ledger)

func _read_note() -> void:
	if not is_world_view_blocked():
		NOTE.open_in(viewer, NOTE_FACT)
		_knowledge().learn(NOTE_FACT)
		_page_at(_note)

func _pull_rope() -> void:
	var now := Time.get_ticks_msec()
	if is_world_view_blocked() or now < _bell_ready_msec:
		return
	_bell_ready_msec = now + 3500
	var rope := _furnishings.rope
	var pull := create_tween().set_trans(Tween.TRANS_SINE)
	pull.tween_property(rope, "position:y", -0.24, 0.15).set_ease(Tween.EASE_OUT)
	if DisplayServer.get_name() != "headless":
		pull.tween_callback(_bell.play)
	pull.tween_property(rope, "position:y", 0.0, 0.43).set_ease(Tween.EASE_IN_OUT)
	thoughts.show_thought(GameLocale.pick(
		"Эхо ещё держится. Тогда по четвёртому штреку ударили одиннадцать раз.",
		"The echo's still in the rafters. Eleven strokes for No. 4 that time."))

func _light_votive() -> void:
	if _votive_lit or is_world_view_blocked():
		return
	_votive_lit = true
	_furnishings.light_votive()
	_votive.is_actionable = false
	_knowledge().learn(&"lit_chapel_candle")
	if DisplayServer.get_name() != "headless":
		_wick.play()
	refresh_locale()
	thoughts.show_thought(GameLocale.pick("Теперь их двенадцать.", "Twelve now."))

func _leave() -> void:
	if is_world_view_blocked():
		return
	_departing = true
	_on_document_changed("")
	_campaign().pending_spawn_point = &"chapel_porch"
	if DisplayServer.get_name() != "headless":
		_latch.play()
	SceneTransitionManager.go(get_tree(), TOWN)

func _knowledge() -> KnowledgeStateStore:
	return get_node("/root/KnowledgeState") as KnowledgeStateStore

func _campaign() -> CampaignStateStore:
	return get_node("/root/CampaignState") as CampaignStateStore
