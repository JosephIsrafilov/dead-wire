class_name TownLivingAmbience
extends Node3D
## One scheduler for the town's incidental sounds; continuous water and room
## beds are separate. Never starts two incidental sources over one another.

const BIRD := preload("res://audio/sfx/town/morning_birds_wake.wav")
const CUP := preload("res://audio/sfx/foley/cup_clink_2.wav")
const BOTTLE := preload("res://audio/sfx/foley/bottle_knock_2.wav")
const CREAKS := [preload("res://audio/sfx/foley/floor_creak_1.wav"),
	preload("res://audio/sfx/foley/floor_creak_2.wav"), preload("res://audio/sfx/foley/floor_creak_3.wav")]
const WIRE := preload("res://audio/sfx/ambience/wire_sing.wav")
const DAWN := &"DAWN"
const DUSK := &"DUSK"
const NIGHT := &"NIGHT_APPROACH"

var preset := &"DAY_CLEAR"
var sources: Dictionary[StringName, AudioStreamPlayer3D] = {}
var _gains: Dictionary[StringName, float] = {}
var _rng := RandomNumberGenerator.new()
var _remaining := 0.0
var _occupied := 0.0
var _age := 0.0
var _last := &""
var _bell_due := false
var _bell_rung_for: Array[StringName] = []
var _saloon: AudioStreamPlayer3D
var _creek: AudioStreamPlayer3D
var _bridge: AudioStreamPlayer3D
var _wire_gain := 0.0
var _wire_excerpt := 0.0
var _audible := false

func _ready() -> void:
	_rng.randomize()
	_audible = DisplayServer.get_name() != "headless"
	set_process(_audible)

func mount(cottonwood: AudioStreamPlayer3D, bell: AudioStreamPlayer3D,
		saloon: AudioStreamPlayer3D, creek: AudioStreamPlayer3D, depot: Vector3,
		bridge: AudioStreamPlayer3D = null) -> void:
	_saloon = saloon
	_creek = creek
	_bridge = bridge
	if cottonwood != null:
		_register(&"BirdCottonwood", cottonwood, -23.0)
	else:
		_place(&"BirdCottonwood", BIRD, Vector3(56.5, 5.2, 19.5), -23.0, 62.0)
	_place(&"BirdCreek", BIRD, BlackCreekLayout.BRIDGE + Vector3(2, 4, -5), -25.0, 44.0)
	_place(&"BirdChapel", BIRD, BlackCreekLayout.CHAPEL_ORIGIN + Vector3(3, 5, -7), -26.0, 44.0)
	_place(&"BirdSlope", BIRD, Vector3(-14, 7, 8), -25.0, 48.0)
	var porch := BlackCreekLayout.SALOON + Vector3(1, 0.8, -8.9)
	_place(&"Glass", CUP, porch, -26.0, 17.0)
	_place(&"Bottle", BOTTLE, porch + Vector3(2, 0, 0), -29.0, 17.0)
	_place(&"Boardwalk", CREAKS[0], porch - Vector3(4, 0.5, 1), -25.0, 20.0)
	_place(&"Wire", WIRE, depot + Vector3(-5, 3.6, 4), -23.0, 30.0)
	if bell != null:
		bell.attenuation_filter_cutoff_hz = 2100.0
		bell.attenuation_filter_db = -16.0
		_register(&"Bell", bell, -28.0)
	apply_preset(preset, true)

func apply_preset(value: StringName, force := false) -> void:
	if not force and value == preset:
		return
	preset = value
	_bell_due = value in [&"DAY_CLEAR", DUSK] and not _bell_rung_for.has(value)
	if not choices().has(_last):
		if sources.has(_last):
			sources[_last].stop()
		_occupied = 0.0
		_wire_excerpt = 0.0
	_remaining = _next_delay()
	if _saloon != null and _audible and is_day() and not _saloon.playing:
		_saloon.volume_db = -64.0
		_saloon.play()

func is_day() -> bool:
	return preset in [&"DAY_CLEAR", &"DAY_GOLDEN"]

func choices() -> Array[StringName]:
	if preset in [DUSK, NIGHT]:
		var evening: Array[StringName] = [&"Wire", &"Boardwalk"]
		if _bell_due and sources.has(&"Bell"):
			evening.append(&"Bell")
		return evening
	var pool: Array[StringName] = [&"BirdCottonwood", &"BirdChapel", &"BirdCreek", &"BirdSlope", &"Wire"]
	if is_day():
		pool.append_array([&"Glass", &"Bottle", &"Boardwalk"])
		if _bell_due and sources.has(&"Bell"):
			pool.append(&"Bell")
	return pool

func advance(delta: float) -> void:
	_age += delta
	if _creek != null:
		var drift := 1.7 * sin(_age * 0.26) + 0.8 * sin(_age * 0.61)
		var dusk := preset in [DUSK, NIGHT]
		_creek.volume_db = move_toward(_creek.volume_db, -64.0 if dusk else -19.0 + drift, delta * 9.0)
		if _bridge != null:
			_bridge.volume_db = move_toward(_bridge.volume_db, -64.0 if dusk else -15.0 + drift, delta * 9.0)
	if _wire_excerpt > 0.0:
		_wire_excerpt = maxf(0.0, _wire_excerpt - delta)
		var envelope := smoothstep(0.0, 0.75, minf(4.2 - _wire_excerpt, _wire_excerpt))
		sources[&"Wire"].volume_db = maxf(-70.0, _wire_gain + linear_to_db(maxf(envelope, 0.0001)))
		if _wire_excerpt <= 0.0:
			sources[&"Wire"].stop()
	if _saloon != null and _saloon.playing:
		_saloon.volume_db = move_toward(_saloon.volume_db, -22.5 if is_day() else -64.0, delta * 12.0)
		if not is_day() and _saloon.volume_db <= -63.0:
			_saloon.stop()
	_occupied = maxf(0.0, _occupied - delta)
	_remaining = maxf(0.0, _remaining - delta)
	if _remaining > 0.0 or _occupied > 0.0:
		return
	if sources.has(_last) and sources[_last].playing:
		return
	var pool := choices()
	if pool.has(_last) and pool.size() > 1 and not (_last == &"Bell" and _bell_due):
		pool.erase(_last)
	var key := &"Bell" if _bell_due and pool.has(&"Bell") else pool[_rng.randi_range(0, pool.size() - 1)]
	_trigger(key)

func _process(delta: float) -> void:
	advance(delta)

func _trigger(key: StringName) -> void:
	_remaining = _next_delay()
	if not sources.has(key):
		return
	var source := sources[key]
	if key == &"Boardwalk":
		source.stream = CREAKS[_rng.randi_range(0, CREAKS.size() - 1)]
	if key == &"Bell":
		_bell_due = false
		_bell_rung_for.append(preset)
	_last = key
	source.pitch_scale = _rng.randf_range(0.90, 1.10)
	source.volume_db = _gains[key] + _rng.randf_range(-3.0, 3.0)
	_occupied = source.stream.get_length() / source.pitch_scale
	if key == &"Wire":
		# The source is a 37 s bed. Excerpt it with soft edges so a pole
		# singing once does not occupy the entire incidental schedule.
		_wire_gain = source.volume_db
		_wire_excerpt = 4.2
		_occupied = _wire_excerpt
		if _audible:
			source.volume_db = -70.0
			source.play(_rng.randf_range(1.0, 28.0))
	elif _audible:
		source.play()

func _next_delay() -> float:
	if preset == DAWN:
		return _rng.randf_range(12.0, 16.0)
	if preset in [DUSK, NIGHT]:
		return _rng.randf_range(13.0, 16.0)
	return _rng.randf_range(5.0, 16.0)

func _place(key: StringName, clip: AudioStreamWAV, where: Vector3, gain: float, distance: float) -> void:
	var source := AudioStreamPlayer3D.new()
	source.name = key
	source.position = where
	var shot := clip.duplicate() as AudioStreamWAV
	shot.loop_mode = AudioStreamWAV.LOOP_DISABLED
	source.stream = shot
	source.bus = &"Ambience"
	source.unit_size = 7.0
	source.max_distance = distance
	add_child(source)
	_register(key, source, gain)

func _register(key: StringName, source: AudioStreamPlayer3D, gain: float) -> void:
	sources[key] = source
	_gains[key] = gain
	source.volume_db = gain
	source.max_db = gain + 3.0
