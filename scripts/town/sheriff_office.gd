extends Node3D

const FITTINGS := preload("res://scripts/town/sheriff_office_furnishings.gd")
const ROOM_AUDIO := preload("res://scripts/town/foundation_room_audio.gd")
const TOWN := "res://scenes/town/black_creek_exterior.tscn"
const LATCH := preload("res://audio/sfx/foley/door_latch.wav")
const DOCS := {
	"InquestDrawer1885": [&"inspected_boone_inquest_1885", preload("res://data/town/inquest_1885_file.tres")],
	"WantedBoard": [&"read_rourke_wanted_bill", preload("res://data/town/wanted_rourke_bill.tres")],
	"MarshalDeskBlotter": [&"read_boone_desk_log", preload("res://data/town/boone_desk_log.tres")],
}

@onready var player: PlayerController = $Player
@onready var viewer: DocumentViewer = $DocumentViewer
@onready var pause_menu: PauseMenu = $PauseMenu
@onready var thoughts: DawnWalkThoughts = $DawnWalkThoughts
@onready var toast: CaseNotebookToast = $CaseNotebookToast
@onready var interaction: InteractionController = $Player/InteractionController

var _targets: Dictionary[String, Interactable] = {}
var _furnishings: FITTINGS
var _room_audio: ROOM_AUDIO
var _grating: AudioStreamPlayer3D
var _drawer_lock: AudioStreamPlayer3D
var _departing := false

func _ready() -> void:
	_furnishings = FITTINGS.new()
	_furnishings.name = "Furnishings"
	add_child(_furnishings)
	_furnishings.build(_campaign().day_index)
	_room_audio = ROOM_AUDIO.new()
	_room_audio.name = "RoomAudio"
	add_child(_room_audio)
	# Start the loops after PSXPresentationHost moves the room into its own World3D.
	_mount_audio.call_deferred()
	_target("InquestDrawer1885", FITTINGS.DRAWER, Vector3(0.49, 0.49, 0.66), _read.bind("InquestDrawer1885"))
	_target("WantedBoard", FITTINGS.WANTED, Vector3(0.30, 0.94, 0.84), _read.bind("WantedBoard"))
	_target("MarshalDeskBlotter", FITTINGS.LOG, Vector3(0.48, 0.31, 0.40), _read.bind("MarshalDeskBlotter"))
	_target("LockedGunRack", FITTINGS.RACK, Vector3(0.41, 1.42, 0.76), _inspect_rack)
	_target("CalabooseGate", Vector3(0.0, 1.25, 0.33), Vector3(1.55, 2.48, 0.25), _inspect_gate)
	_target("SheriffExit", Vector3(0.0, 1.20, -4.49), Vector3(1.20, 2.32, 0.28), _leave)
	_grating = AudioStreamPlayer3D.new()
	_grating.name = "GratingFoley"
	_grating.stream = LATCH
	_grating.bus = &"Foley"
	_grating.volume_db = -17
	_grating.pitch_scale = 1.24
	_grating.position = Vector3(0.67, 1.22, 0.43)
	add_child(_grating)
	_drawer_lock = _grating.duplicate() as AudioStreamPlayer3D
	_drawer_lock.name = "ArchiveLockFoley"
	_drawer_lock.position = FITTINGS.DRAWER
	_drawer_lock.pitch_scale = 0.79
	add_child(_drawer_lock)
	viewer.document_opened.connect(_on_document_changed)
	viewer.document_closed.connect(_on_document_changed)
	player.configure_footstep_surface(true, &"wood_saloon")
	player.aim_at(Vector3(0.0, 1.58, 0.44))
	player.reset_physics_interpolation()
	refresh_locale()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _mount_audio() -> void:
	# Let the reparented viewport register its camera before starting positional loops.
	await get_tree().process_frame
	_room_audio.mount("SheriffOffice")

func _target(id: String, at: Vector3, size: Vector3, action: Callable) -> void:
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
	item.interacted.connect(action)
	_targets[id] = item

func refresh_locale() -> void:
	_targets["InquestDrawer1885"].prompt_text = GameLocale.pick(
		"Осмотреть окружной акт дознания 1885 г.", "Inspect 1885 County Inquest File") if _archive_allowed() else \
		GameLocale.pick("Проверить замок архивного ящика", "Try the Archive Drawer Lock")
	_targets["WantedBoard"].prompt_text = GameLocale.pick("Прочесть объявление о розыске", "Read Wanted Circular")
	_targets["MarshalDeskBlotter"].prompt_text = GameLocale.pick(
		"Пролистать дежурный журнал маршала", "Read Marshal's Desk Log")
	_targets["LockedGunRack"].prompt_text = GameLocale.pick("Осмотреть запертую стойку", "Inspect Locked Gun Rack")
	_targets["CalabooseGate"].prompt_text = GameLocale.pick("Осмотреть решётку каземата", "Inspect Calaboose Grating")
	_targets["SheriffExit"].prompt_text = GameLocale.pick("Выйти на Главную улицу", "Step Out to Main Street")
	_furnishings.refresh_locale()
	pause_menu.refresh_locale()
	toast.refresh_locale()
	interaction.refresh_prompt()

func is_world_view_blocked() -> bool:
	return _departing or viewer.is_open() or pause_menu.is_paused

func _on_document_changed(_id: String) -> void:
	var blocked := is_world_view_blocked()
	player.set_movement_locked(blocked)
	interaction.is_ui_blocked = blocked
	interaction.refresh_prompt()

func _unhandled_input(event: InputEvent) -> void:
	if is_world_view_blocked() or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_J or event.keycode == KEY_J:
		CaseNotebook.open_in(viewer, _knowledge(), _campaign())
		get_viewport().set_input_as_handled()

func _archive_allowed() -> bool:
	return _campaign().day_index >= 4 or _knowledge().knows(&"boone_inquest_authorized")

func _read(id: String) -> void:
	if is_world_view_blocked():
		return
	if id == "InquestDrawer1885" and not _archive_allowed():
		if DisplayServer.get_name() != "headless":
			_drawer_lock.play()
		thoughts.show_thought(GameLocale.pick(
			"Ящик дознаний 1885 года заперт. Нужен тяжёлый ключ маршала. Без Буна не открыть.",
			"The 1885 inquest drawer is locked. It takes the marshal's heavy key. Not without Boone."))
		return
	var fact: StringName = DOCS[id][0]
	DOCS[id][1].open_in(viewer, fact)
	_knowledge().learn(fact)
	if viewer.is_open():
		_room_audio.page_at(_targets[id].global_position)

func _inspect_rack() -> void:
	if is_world_view_blocked():
		return
	_knowledge().learn(&"inspected_boone_gun_rack")
	thoughts.show_thought(GameLocale.pick(
		"Два винчестера под стальной полосой и висячим замком. Ключ Бун держит при себе.",
		"Two Winchesters under a steel strap and padlock. Boone keeps the key on him."))

func _inspect_gate() -> void:
	if is_world_view_blocked():
		return
	if DisplayServer.get_name() != "headless" and not _grating.playing:
		_grating.play()
	var day := _campaign().day_index
	if day >= 5:
		thoughts.show_thought(GameLocale.pick("На камне одиннадцать чёрточек. Мел ещё не стёрся.",
			"Eleven strokes on the stone. The chalk hasn't rubbed away."))
	elif day >= 2:
		thoughts.show_thought(GameLocale.pick("Клара принесла Амосу суп. Ложка ещё в миске.",
			"Clara brought Amos his soup. Spoon's still in the bowl."))
	else:
		thoughts.show_thought(GameLocale.pick("Камеры пусты. Клёпаная сталь холодит пальцы.",
			"Empty cells. Riveted steel, cold to the touch."))

func _leave() -> void:
	if is_world_view_blocked():
		return
	_departing = true
	_on_document_changed("")
	_campaign().pending_spawn_point = &"marshal_porch"
	_room_audio.exit_latch()
	SceneTransitionManager.go(get_tree(), TOWN)

func _campaign() -> CampaignStateStore:
	return get_node("/root/CampaignState") as CampaignStateStore

func _knowledge() -> KnowledgeStateStore:
	return get_node("/root/KnowledgeState") as KnowledgeStateStore
