extends Node3D
## Place the room bed and the small sounds at their physical sources.

const TONE := preload("res://audio/sfx/town/boarding_room_tone.wav")
const WIND := preload("res://audio/sfx/town/saloon_window_wind.wav")
const FIRE := preload("res://audio/sfx/town/saloon_stove_fire.wav")
const CLOCK := preload("res://audio/sfx/foley/clock_tick.wav")
const LATCH := preload("res://audio/sfx/foley/door_latch.wav")
const PAPER := preload("res://audio/sfx/foley/paper_turn.wav")

var _paper: AudioStreamPlayer3D
var _latch: AudioStreamPlayer3D
var _press: AudioStreamPlayer3D

func _enter_tree() -> void:
	if _audible():
		_enable_listener.call_deferred()

func _enable_listener() -> void:
	# The presentation host reparents the room into its own 3D viewport.
	var viewport := get_viewport()
	if is_inside_tree() and viewport is SubViewport:
		viewport.set_as_audio_listener_3d(true)

func mount(room: String) -> void:
	var window := Vector3(1.84, 1.84, -4.3)
	var exit_at := Vector3(0, 1.04, -4.5)
	var tone_db := -25.0
	var wind_db := -26.0
	match room:
		"MillerMercantile":
			window = Vector3(2.21, 1.73, -4.74)
			exit_at.z = -4.80
			_source("StoveFire", FIRE, Vector3(2.78, 0.50, -3.44), -21, 2.2, &"Ambience", true)
		"BcwAssayOffice":
			tone_db = -27
			wind_db = -27
			var clock := _source("AuditorClock", CLOCK, Vector3(-2.81, 1.56, 3.49), -24, 1.9, &"Ambience")
			if _audible():
				var beat := Timer.new()
				beat.wait_time = 2.3
				beat.timeout.connect(clock.play)
				add_child(beat)
				beat.start()
		"ChroniclePrintShop":
			wind_db = -23
			exit_at.z = -4.20
			_press = _source("PressFoley", LATCH, Vector3(-1.26, 1.03, 0.61), -12, 2.2, &"Foley")
			_press.pitch_scale = 0.58
		"SheriffOffice":
			tone_db = -26
			wind_db = -25
			window = Vector3(-1.71, 1.78, -4.35)
			_source("StoveFire", FIRE, Vector3(1.90, 0.55, -2.96), -22, 2.2, &"Ambience", true)
		"CraneClinic":
			tone_db = -28
			wind_db = -19
			window = Vector3(-1.79, 1.74, -3.90)
			exit_at.z = -3.90
	_source("RoomTone", TONE, Vector3(0, 1.7, 0.1), tone_db, 5.0, &"Ambience", true)
	_source("WindowWind", WIND, window, wind_db, 2.3, &"Ambience", true)
	_paper = _source("PaperFoley", PAPER, Vector3.ZERO, -21, 2.0, &"Foley")
	_latch = _source("ExitLatch", LATCH, exit_at, -16, 2.0, &"Foley")
	RoomMicroFoley.mount(self, room, window)

func page_at(point: Vector3) -> void:
	if _audible():
		_paper.global_position = point
		_paper.play()

func exit_latch() -> void:
	if _audible():
		_latch.play()

func press_cycle() -> void:
	if _audible() and _press != null:
		_press.play()

func _audible() -> bool:
	return DisplayServer.get_name() != "headless"

func _source(title: String, clip: AudioStreamWAV, at: Vector3, db: float,
		unit: float, bus: StringName, looping := false) -> AudioStreamPlayer3D:
	var sound := AudioStreamPlayer3D.new()
	sound.name = title
	sound.position = at
	sound.volume_db = db
	sound.bus = bus
	sound.unit_size = unit
	sound.max_distance = 19.0
	sound.panning_strength = 0.78
	if looping:
		var loop := clip.duplicate() as AudioStreamWAV
		loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
		loop.loop_end = roundi(loop.get_length() * loop.mix_rate)
		sound.stream = loop
	else:
		sound.stream = clip
	add_child(sound)
	if looping and _audible():
		sound.play()
	return sound
