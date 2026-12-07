class_name ShepardWireDrone
extends Node3D

const WIRE := preload("res://audio/sfx/ambience/wire_sing.wav")
const DUCK_DB := -24.0
const CYCLE_SECONDS := 29.0

var players: Array[AudioStreamPlayer3D] = []
var phase := 0.0
var _tension: TensionDirector
var _scheduler: MorseRuntimeScheduler

func _ready() -> void:
	set_process(false)

func activate(tension: TensionDirector) -> void:
	_tension = tension
	_scheduler = tension.session.scheduler
	var loop := OfficeAmbience.as_looping(WIRE)
	for i in 3:
		var voice := AudioStreamPlayer3D.new()
		voice.name = "WireLayer%d" % i
		voice.stream = loop
		voice.volume_db = -80.0
		voice.unit_size = 0.85
		voice.max_distance = 10.0
		voice.attenuation_filter_cutoff_hz = 760.0
		voice.attenuation_filter_db = -30.0
		voice.bus = &"Ambience"
		add_child(voice)
		players.append(voice)
		if DisplayServer.get_name() != "headless":
			voice.play(loop.get_length() * i / 3.0)
	_scheduler.playback_started.connect(func(_schedule: MorsePlaybackScheduleData) -> void: advance(0.0))
	advance(0.0)
	set_process(true)

func _process(delta: float) -> void:
	advance(delta)

func advance(delta: float) -> void:
	phase = fposmod(phase + maxf(delta, 0.0) / CYCLE_SECONDS, 1.0)
	var level := lerpf(-48.0, -21.0, _tension.menace)
	if _scheduler.is_playing():
		level += DUCK_DB
	for i in players.size():
		var p := fposmod(phase + i / 3.0, 1.0)
		var weight := pow(sin(PI * p), 2.0)
		players[i].pitch_scale = 0.52 * pow(2.0, p * 1.35)
		players[i].volume_db = maxf(-80.0, level + linear_to_db(maxf(weight, 0.0001)))
