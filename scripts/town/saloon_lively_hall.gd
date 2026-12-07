extends Node3D
## The street keeps its separate through-wall stem.

const WALLA := preload("res://audio/sfx/town/saloon_hall_walla.wav")
const GLASS := [preload("res://audio/sfx/foley/cup_clink.wav"),
	preload("res://audio/sfx/foley/cup_clink_3.wav")]
const ACTOR := preload("res://scripts/town/foundation_named_actor.gd")

var _hall: Node3D
var _bed: AudioStreamPlayer
var _glass: AudioStreamPlayer3D
var _time_to_glass := 3.8
var _hank: TownNpcActor
var _glass_index := 0

static func mount(hall: Node3D) -> void:
	var lively := new()
	lively.name = "SaloonLivelyHall"
	lively._hall = hall
	hall.add_child(lively)

func _ready() -> void:
	_add_hank()
	_bed = AudioStreamPlayer.new()
	_bed.name = "HallConversationBed"
	var loop := WALLA.duplicate() as AudioStreamWAV
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = roundi(loop.get_length() * loop.mix_rate)
	_bed.stream = loop
	_bed.bus = &"Ambience"
	_bed.volume_db = -8.0
	add_child(_bed)
	_glass = AudioStreamPlayer3D.new()
	_glass.name = "TableGlass"
	_glass.bus = &"Ambience"
	_glass.max_distance = 15.0
	_glass.unit_size = 3.0
	add_child(_glass)
	if DisplayServer.get_name() != "headless":
		_bed.play()

func refresh_locale() -> void:
	_hank.refresh_locale()

func _process(delta: float) -> void:
	var blocked: bool = _hall.is_world_view_blocked() or _hall._dialogue.is_active()
	_bed.volume_db = move_toward(_bed.volume_db, -40.0 if blocked else -8.0, delta * 49.0)
	_glass.volume_db = _bed.volume_db - 8.0
	if blocked or DisplayServer.get_name() == "headless":
		return
	_time_to_glass -= delta
	if _time_to_glass <= 0.0:
		_time_to_glass = randf_range(5.5, 11.0)
		_glass.position = Vector3(3.20, 0.84, -0.30)
		_glass.stream = GLASS[_glass_index]
		_glass.pitch_scale = randf_range(0.91, 1.07)
		_glass.play()
		_glass_index = 1 - _glass_index

func _add_hank() -> void:
	var hank := ACTOR.new()
	hank.name = "HallHank"
	hank.role = &"hank"
	hank.position = Vector3(-2.15, 0.0, 4.45)
	hank.rotation.y = -2.85
	hank.director = _hall._dialogue
	hank.world_blocked = func() -> bool: return _hall.is_world_view_blocked() or _hall._dialogue.is_active()
	hank.player_camera = (_hall.get_node("Player") as PlayerController).camera
	add_child(hank)
	_hank = hank
