class_name RoomMicroFoley
extends Node3D
## Rare, local texture. Existing room beds and interactive sounds are untouched.

const CREAKS := [preload("res://audio/sfx/foley/floor_creak_1.wav"),
	preload("res://audio/sfx/foley/floor_creak_2.wav"), preload("res://audio/sfx/foley/floor_creak_3.wav")]
const BIRD := preload("res://audio/sfx/town/morning_birds_wake.wav")
const STREET := preload("res://audio/sfx/town/saloon_through_wall.wav")
const FIRE := preload("res://audio/sfx/town/saloon_stove_fire.wav")
const PAPER := preload("res://audio/sfx/foley/paper_turn.wav")
const GLASS := [preload("res://audio/sfx/foley/cup_clink.wav"),
	preload("res://audio/sfx/foley/cup_clink_2.wav"), preload("res://audio/sfx/foley/cup_clink_3.wav"),
	preload("res://audio/sfx/foley/bottle_knock.wav"), preload("res://audio/sfx/foley/bottle_knock_2.wav"),
	preload("res://audio/sfx/foley/bottle_knock_3.wav")]

var _window := Vector3.ZERO
var _room := ""
var _source: AudioStreamPlayer3D
var _wait := 0.0

static func mount(room: Node3D, kind: String, window: Vector3) -> void:
	var detail := RoomMicroFoley.new()
	detail.name = "RoomMicroFoley"
	detail._window = window
	detail._room = kind
	room.add_child(detail)

func _ready() -> void:
	_source = AudioStreamPlayer3D.new()
	_source.bus = &"Foley"
	_source.max_distance = 14.0
	_source.unit_size = 3.0
	add_child(_source)
	_wait = randf_range(12.0, 28.0)
	set_process(DisplayServer.get_name() != "headless")

func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or _source.playing:
		return
	_wait = randf_range(12.0, 28.0)
	if get_parent().has_method("is_world_view_blocked") and get_parent().call("is_world_view_blocked"):
		return
	var clip: AudioStreamWAV = CREAKS.pick_random()
	var where := Vector3(0.7, 0.12, 1.0)
	var cutoff := 4200.0
	match randi_range(0, 2):
		1:
			clip = STREET if _room in ["BoardingHouseRoom", "SheriffOffice"] else BIRD
			where = _window
			cutoff = 1300.0
		2:
			match _room:
				"ChroniclePrintShop", "BcwAssayOffice":
					clip = PAPER
					where = Vector3(-1.26, 1.03, 0.61)
				"CopperMuleSaloon":
					clip = FIRE if randf() < 0.30 else GLASS.pick_random()
					where = Vector3(3.0, 1.0, 2.2) if clip != FIRE else Vector3(-2.4, 0.5, 4.9)
	var detail := clip.duplicate() as AudioStreamWAV
	detail.loop_mode = AudioStreamWAV.LOOP_DISABLED
	_source.stream = detail
	_source.position = where
	_source.pitch_scale = randf_range(0.92, 1.08)
	_source.volume_db = randf_range(-32.0, -27.0)
	_source.attenuation_filter_cutoff_hz = cutoff
	_source.attenuation_filter_db = -16.0
	_source.play()
