extends Node3D

const ROOM_AUDIO := preload("res://scripts/town/foundation_room_audio.gd")
const HUD_STRIP := preload("res://scripts/town/town_hud_strip.gd")
const TOWN := "res://scenes/town/black_creek_exterior.tscn"

@onready var player: PlayerController = $Player
@onready var viewer: DocumentViewer = $DocumentViewer
@onready var pause_menu: PauseMenu = $PauseMenu
@onready var thoughts: DawnWalkThoughts = $DawnWalkThoughts
@onready var toast: CaseNotebookToast = $CaseNotebookToast
@onready var interaction: InteractionController = $Player/InteractionController
var targets: Dictionary[String, Interactable] = {}
var furnishings: Node3D
var hud_label: Label
var _hud: CanvasLayer
var room_audio: Node3D
var _copy: Dictionary = {}
var _departing := false

func mount(fitting_script: Script, show_wallet := false) -> void:
	furnishings = fitting_script.new()
	furnishings.name = "Furnishings"
	add_child(furnishings)
	furnishings.build()
	room_audio = ROOM_AUDIO.new()
	room_audio.name = "RoomAudio"
	add_child(room_audio)
	room_audio.mount(String(name))
	mount_wallet(show_wallet)
	viewer.document_opened.connect(_sync_modal)
	viewer.document_closed.connect(_sync_modal)
	player.configure_footstep_surface(true, &"wood_saloon")
	player.aim_at(player.global_position + Vector3(0, 1.60, 4.0))
	player.reset_physics_interpolation()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func target(id: String, at: Vector3, size: Vector3, ru: String, en: String, action: Callable) -> void:
	var item := Interactable.new()
	item.name = id
	item.position = at
	item.collision_layer = 2
	item.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	item.add_child(collision)
	add_child(item)
	item.interacted.connect(_activate.bind(action, item))
	targets[id] = item
	_copy[id] = [ru, en]

func _activate(action: Callable, item: Interactable) -> void:
	if not is_world_view_blocked():
		action.call()
		if viewer.is_open():
			room_audio.page_at(item.global_position)

func refresh_locale() -> void:
	for id in targets:
		targets[id].prompt_text = GameLocale.pick(_copy[id][0], _copy[id][1])
	pause_menu.refresh_locale()
	toast.refresh_locale()
	_refresh_wallet(campaign().wallet_cents)
	interaction.refresh_prompt()

func is_world_view_blocked() -> bool:
	return _departing or viewer.is_open() or pause_menu.is_paused

func _sync_modal(_id := "") -> void:
	var blocked := is_world_view_blocked()
	player.set_movement_locked(blocked)
	interaction.is_ui_blocked = blocked
	_hud.visible = not blocked
	interaction.refresh_prompt()

func _unhandled_input(event: InputEvent) -> void:
	if is_world_view_blocked() or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_J or event.keycode == KEY_J:
		CaseNotebook.open_in(viewer, knowledge(), campaign())
		get_viewport().set_input_as_handled()

func read_document(document: Resource, fact: StringName) -> void:
	document.open_in(viewer, fact)
	knowledge().learn(fact)

func inspect(ru: String, en: String, fact: StringName) -> void:
	thoughts.show_thought(GameLocale.pick(ru, en))
	knowledge().learn(fact)

func leave(porch: StringName) -> void:
	_departing = true
	_sync_modal()
	room_audio.exit_latch()
	campaign().pending_spawn_point = porch
	SceneTransitionManager.go(get_tree(), TOWN)

func mount_wallet(show_wallet: bool) -> void:
	_hud = HUD_STRIP.new()
	add_child(_hud)
	_hud.mount(show_wallet)
	hud_label = _hud.wallet
	if show_wallet:
		campaign().wallet_changed.connect(_refresh_wallet)

func _refresh_wallet(cents: int) -> void:
	_hud.refresh(cents)

func campaign() -> CampaignStateStore:
	return get_node("/root/CampaignState") as CampaignStateStore

func knowledge() -> KnowledgeStateStore:
	return get_node("/root/KnowledgeState") as KnowledgeStateStore
