extends Node
## Scene-persistent music beds. Switching variants never restarts their streams.

const SILENT := -80.0
const FOCUS_SECONDS := 0.45
const TRACKS := {
	&"menu": ["menu_dread_ambient"],
	&"dawn": ["nier_dawn_vocalise"],
	&"town": ["sbr_black_creek_day_quiet", "sbr_black_creek_day_full"],
	&"saloon": ["saloon_parlor_waltz_nier"],
	&"chapel": ["chapel_harmonium_choir"],
	&"wire": ["night2_nier_wire_quiet", "night3_nier_elegy_pressure"],
}
const ZONES := {
	&"MAIN_MENU": [&"menu", 2.8, &""],
	&"DAWN_WALK": [&"dawn", 2.2, &"EXTERIOR_OPEN"],
	&"TOWN_DAY_STREET": [&"town", 1.5, &"EXTERIOR_OPEN"],
	&"TOWN_INTERIOR": [&"town", 1.5, &"INTERIOR_SMALL"],
	&"SALOON": [&"saloon", 2.0, &"SALOON"],
	&"CHAPEL": [&"chapel", 2.2, &"CHAPEL"],
	&"TOWN_DUSK_APPROACH": [&"wire", 2.0, &"EXTERIOR_OPEN"],
	&"OFFICE_NIGHT_1": [&"", 1.4, &"OFFICE"],
	&"OFFICE_NIGHT_2": [&"wire", 2.0, &"OFFICE"],
	&"OFFICE_NIGHT_3": [&"wire", 2.0, &"OFFICE"],
}

var zone: StringName = &""
var _scene: Node
var _documents: Array[DocumentViewer] = []
var _pause: PauseMenu
var _dialogue: LivingCinemaDirector
var _office: M1OfficeController
var _saloon: Node
var _town_time: TownTimeOfDay
var _room: RoomAcoustics
var _focus := 0.0
var _focus_requested := false
var _wire := 0.0
var _wire_requested := false
var _pressure := 0.0
var _symphonion := 0.0
var _symphonion_requested := false
var _family: StringName = &""
var _blend := 1.0
var _duration := 0.0
var _banks: Dictionary[StringName, AudioStreamPlayer] = {}
var _mix: Dictionary[StringName, Vector2] = {}
var _from: Dictionary[StringName, Vector2] = {}
var _position: Dictionary[StringName, float] = {}
var _audible := false
var _played_frontier := false
var _accent: AudioStreamPlayer
var _accent_age := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_audible = DisplayServer.get_name() != "headless"
	_room = RoomAcoustics.new()
	add_child(_room)
	set_process(_audible)

func _process(delta: float) -> void:
	var scene := get_tree().current_scene
	if scene != null:
		refresh_scene(scene)
	elif not is_instance_valid(_scene):
		set_zone(&"")
	advance(delta)

func refresh_scene(scene: Node) -> void:
	# Presentation can replace the current scene with a native UI container.
	var frame := scene.get_node_or_null("OfficeFrame")
	if frame != null and frame.get_child_count() > 0:
		scene = frame.get_child(0)
	if scene != _scene:
		_unbind_wire()
		_scene = scene
		_documents.clear()
		for viewer in scene.find_children("*", "CanvasLayer", true, false):
			if viewer is DocumentViewer:
				_documents.append(viewer as DocumentViewer)
		_pause = scene.find_child("PauseMenu", true, false) as PauseMenu
		_dialogue = scene.find_child("LivingCinemaDirector", true, false) as LivingCinemaDirector
		_town_time = scene.get_node_or_null("TownTimeOfDay") as TownTimeOfDay
		_saloon = scene.find_child("SaloonHallProps", true, false) if scene.name == &"CopperMuleSaloon" else null
		_office = scene as M1OfficeController
		_bind_wire()
	var focus := is_instance_valid(_pause) and _pause.is_paused
	focus = focus or (is_instance_valid(_dialogue) and _dialogue.is_active())
	for viewer in _documents:
		focus = focus or (is_instance_valid(viewer) and (viewer.is_open() or viewer.is_putting_down()))
	set_focus_duck(focus)
	if is_instance_valid(_office):
		var tension := _office.get_node_or_null("TensionDirector") as TensionDirector
		_pressure = smoothstep(0.25, 0.85, tension.menace) if tension != null else 0.0
	else:
		_pressure = 0.0
	_symphonion_requested = is_instance_valid(_saloon) and bool(_saloon.call("is_score_yielding"))
	set_zone(_scene_zone(scene))
	if zone == &"MAIN_MENU":
		_played_frontier = false
	elif zone == &"TOWN_DAY_STREET" and not _played_frontier and is_instance_valid(_town_time):
		_played_frontier = true
		_start_frontier()

func _scene_zone(scene: Node) -> StringName:
	if _office != null:
		var campaign := get_node_or_null("/root/CampaignState") as CampaignStateStore
		return StringName("OFFICE_NIGHT_%d" % clampi(campaign.day_index if campaign != null else 1, 1, 3))
	if _town_time != null:
		match _town_time.current_preset:
			&"DAWN": return &"DAWN_WALK"
			&"DUSK", &"NIGHT_APPROACH": return &"TOWN_DUSK_APPROACH"
		return &"TOWN_DAY_STREET"
	match scene.name:
		&"MainMenu": return &"MAIN_MENU"
		&"CopperMuleSaloon": return &"SALOON"
		&"ChapelInterior": return &"CHAPEL"
	if scene.scene_file_path.begins_with("res://scenes/town/interiors/"):
		return &"TOWN_INTERIOR"
	return &""

func set_zone(zone_id: StringName, fade_sec: float = -1.0) -> void:
	if zone == zone_id:
		return
	zone = zone_id
	var profile: Array = ZONES.get(zone, [&"", 1.4, &""])
	_family = profile[0]
	_duration = profile[1] if fade_sec < 0.0 else fade_sec
	_blend = 0.0 if _duration > 0.0 else 1.0
	_from = _mix.duplicate()
	_room.apply(profile[2])
	if _family != &"" and not _banks.has(_family):
		_start_bank(_family)
	advance(0.0)

func set_focus_duck(active: bool) -> void:
	_focus_requested = active

func set_wire_duck(busy: bool) -> void:
	_wire_requested = busy
	# First MARK is emitted in the same scheduler call as playback_started.
	if busy:
		_wire = 1.0
		_apply_levels()

func _target() -> Vector2:
	match zone:
		&"MAIN_MENU": return Vector2(2.5, SILENT)
		&"DAWN_WALK": return Vector2(-5.0, SILENT)
		&"TOWN_DAY_STREET": return Vector2(-14.0, -3.5)
		&"TOWN_INTERIOR": return Vector2(-3.5, -48.0)
		&"SALOON": return Vector2(-4.5, SILENT)
		&"CHAPEL": return Vector2(-4.5, SILENT)
		&"TOWN_DUSK_APPROACH": return Vector2(-9.0, SILENT)
		&"OFFICE_NIGHT_2": return Vector2(-7.5, lerpf(SILENT, -10.5, _pressure))
		&"OFFICE_NIGHT_3": return Vector2(SILENT, -8.0)
	return Vector2(-5.0, SILENT)

func _start_bank(family: StringName) -> void:
	var selection: Array = TRACKS[family]
	var sync := AudioStreamSynchronized.new()
	sync.stream_count = selection.size()
	for i in selection.size():
		var wav := load("res://audio/music/%s.wav" % selection[i]) as AudioStreamWAV
		sync.set_sync_stream(i, OfficeAmbience.as_looping(wav))
		sync.set_sync_stream_volume(i, SILENT)
	var player := AudioStreamPlayer.new()
	player.name = String(family).capitalize() + "Score"
	player.bus = &"Music" if AudioServer.get_bus_index(&"Music") >= 0 else &"Master"
	player.stream = sync
	add_child(player)
	_banks[family] = player
	_mix[family] = Vector2(SILENT, SILENT)
	if _audible:
		var length := sync.get_length()
		player.play(fposmod(_position.get(family, 0.0), length) if length > 0.0 else 0.0)

func _start_frontier() -> void:
	if not _audible:
		return
	_accent = AudioStreamPlayer.new()
	_accent.name = "FrontierAccent"
	_accent.stream = load("res://audio/music/sbr_frontier_ride_theme.wav") as AudioStream
	_accent.bus = &"Music" if AudioServer.get_bus_index(&"Music") >= 0 else &"Master"
	_accent.volume_db = SILENT
	add_child(_accent)
	_accent_age = 0.0
	_accent.play()

func _advance_frontier(delta: float) -> void:
	if not is_instance_valid(_accent):
		return
	_accent_age += delta
	# A short opening phrase, not a third competing town bed. Let the day
	# pair run underneath and bring it out as the one-shot hands over.
	var gain := smoothstep(0.0, 2.0, _accent_age) * (1.0 - smoothstep(12.0, 17.0, _accent_age))
	var target := maxf(SILENT, -6.5 + linear_to_db(maxf(gain, 0.0001)) - 6.0 * _focus)
	if zone != &"TOWN_DAY_STREET" or _wire_requested:
		target = SILENT
	_accent.volume_db = move_toward(_accent.volume_db, target, delta * 34.0)
	if (zone != &"TOWN_DAY_STREET" or _accent_age >= 17.0) and _accent.volume_db <= -78.0:
		_accent.queue_free()
		_accent = null

func advance(delta: float) -> void:
	_symphonion = move_toward(_symphonion, float(_symphonion_requested), delta / 0.8)
	_focus = move_toward(_focus, float(_focus_requested), delta / FOCUS_SECONDS)
	_wire = move_toward(_wire, float(_wire_requested), delta / 0.7)
	_blend = move_toward(_blend, 1.0, delta / _duration) if _duration > 0.0 else 1.0
	for key in _banks.keys():
		_position[key] = _position.get(key, 0.0) + delta
		var from: Vector2 = _from.get(key, Vector2(SILENT, SILENT))
		var target := _target() if key == _family else Vector2(SILENT, SILENT)
		_mix[key] = Vector2(_blend_db(from.x, target.x), _blend_db(from.y, target.y))
		if _blend >= 1.0 and key != _family:
			var player := _banks[key]
			if player.playing:
				_position[key] = player.get_playback_position()
			player.stop()
			player.queue_free()
			_banks.erase(key)
			_mix.erase(key)
	_advance_frontier(delta)
	_apply_levels()

func _blend_db(from: float, to: float) -> float:
	return linear_to_db(lerpf(db_to_linear(from), db_to_linear(to), _blend))

func _apply_levels() -> void:
	for key in _banks:
		var player := _banks[key]
		var sync := player.stream as AudioStreamSynchronized
		var pair := _mix[key]
		var yield_db := -36.0 * _symphonion if key == &"saloon" else 0.0
		var shared_duck := -10.0 * _wire + yield_db
		if key == &"town" and is_instance_valid(_accent):
			shared_duck -= 15.0 * smoothstep(-60.0, -16.0, _accent.volume_db)
		sync.set_sync_stream_volume(0, maxf(SILENT, pair.x + shared_duck - 6.0 * _focus))
		if sync.stream_count > 1:
			sync.set_sync_stream_volume(1, maxf(SILENT, pair.y + shared_duck - 6.0 * _focus))

func _bind_wire() -> void:
	if _office == null or _office.session_controller == null:
		return
	var scheduler := _office.session_controller.scheduler
	if scheduler == null:
		return
	scheduler.playback_started.connect(_on_wire_start)
	scheduler.playback_completed.connect(_on_wire_end)
	scheduler.playback_cancelled.connect(_on_wire_cancel)
	set_wire_duck(scheduler.is_playing())

func _unbind_wire() -> void:
	if is_instance_valid(_office) and is_instance_valid(_office.session_controller):
		var scheduler := _office.session_controller.scheduler
		if is_instance_valid(scheduler) and scheduler.playback_started.is_connected(_on_wire_start):
			scheduler.playback_started.disconnect(_on_wire_start)
			scheduler.playback_completed.disconnect(_on_wire_end)
			scheduler.playback_cancelled.disconnect(_on_wire_cancel)
	set_wire_duck(false)

func _on_wire_start(_schedule: MorsePlaybackScheduleData) -> void:
	set_wire_duck(true)

func _on_wire_end(_schedule: MorsePlaybackScheduleData) -> void:
	set_wire_duck(false)

func _on_wire_cancel(_schedule: MorsePlaybackScheduleData, _elapsed: float) -> void:
	set_wire_duck(false)
