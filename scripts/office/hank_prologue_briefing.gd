extends Node

const KNOCK := preload("res://audio/sfx/foley/board_door.wav")
const START_DELAY_SECONDS := 2.20
const BEAT_SECONDS := 9.2
const LINES := [
	["Крейн. Хэнк со двора. Расписание справа на стене. На столе — лампа и ключ: подними фитиль, потом открывай линию.",
		"Crane. Hank, in the yard. Timetable on the right wall. " +
		"Raise the desk lamp, then open the wire with the key."],
	["Семнадцатый пропускай. Товарный семьдесят первый — по Приказу сорок четыре. Держи пост до шести.",
		"Clear Seventeen. Freight Seventy-One falls under Order Forty-Four. Hold the desk till six."],
]

var completed := false
var _office: M1OfficeController
var _banner: DawnWalkThoughts
var _light: OmniLight3D
var _foley: AudioStreamPlayer3D
var _running := false
var _elapsed := 0.0
var _next_beat := 0
var _beat_at := START_DELAY_SECONDS
var _second_knock := false

func _ready() -> void:
	_office = get_parent() as M1OfficeController
	_build()
	set_process(false)
	_bind.call_deferred()

func _bind() -> void:
	_office.shift_director.shift_opened.connect(_finish)
	_office.document_viewer.document_opened.connect(func(_id: String) -> void: _banner.set_pacing_blocked(true))
	_office.document_viewer.document_closed.connect(func(_id: String) -> void: _banner.set_pacing_blocked(false))
	_office.session_controller.scheduler.playback_started.connect(_on_wire)
	var arrival := _office.get_node("ShiftArrival") as ShiftArrival
	if arrival.is_finished():
		_on_arrival_finished()
	else:
		arrival.arrival_finished.connect(_on_arrival_finished, CONNECT_ONE_SHOT)

func _build() -> void:
	_banner = DawnWalkThoughts.new()
	_banner.name = "HankBanner"
	add_child(_banner)
	_banner.layer = 8
	var door := _office.get_node("SouthDoor") as Node3D
	_light = OmniLight3D.new()
	_light.position = Vector3(0.26, 1.40, -0.17)
	_light.light_energy = 0.0
	_light.light_color = Color("ffc886")
	_light.omni_range = 1.82
	door.add_child(_light)
	_foley = AudioStreamPlayer3D.new()
	_foley.stream = KNOCK
	_foley.position = Vector3(0.0, 1.18, 0.16)
	_foley.volume_db = -12.0
	_foley.bus = &"Foley"
	_foley.unit_size = 2.2
	door.add_child(_foley)

func _on_arrival_finished() -> void:
	if DisplayServer.get_name() != "headless" and owns_arrival_caption():
		_start()

func owns_arrival_caption() -> bool:
	var campaign := get_node_or_null("/root/CampaignState") as CampaignStateStore
	return not completed and (campaign == null or campaign.day_index <= 1) \
		and _office.shift_director.get_phase() == ShiftDirector.Phase.PRE_SHIFT \
		and not _office.session_controller.scheduler.is_playing() and not _office.document_viewer.is_open()

func trigger_for_test() -> void:
	completed = false
	_start()

func is_active() -> bool:
	return _running

func _start() -> void:
	if _office.shift_director.get_phase() != ShiftDirector.Phase.PRE_SHIFT \
			or _office.session_controller.scheduler.is_playing() or _office.document_viewer.is_open():
		return
	_running = true
	_elapsed = 0.0
	_next_beat = 0
	_beat_at = START_DELAY_SECONDS
	_second_knock = false
	_light.light_energy = 0.55
	_knock()
	set_process(true)

func _process(delta: float) -> void:
	if _office.session_controller.scheduler.is_playing():
		_finish()
		return
	if _office.document_viewer.is_open() or _office.document_viewer.is_putting_down():
		return
	_elapsed += delta
	_light.light_energy = 0.53 + 0.034 * sin(_elapsed * 8.2)
	if not _second_knock and _elapsed >= 0.26:
		_second_knock = true
		_knock()
	if _elapsed < _beat_at:
		return
	if _next_beat >= LINES.size():
		_finish()
		return
	var line: Array = LINES[_next_beat]
	var text := GameLocale.pick(line[0], line[1])
	var hold := TextPacing.reading_seconds(text)
	_banner.show_thought(text, hold)
	_beat_at = _elapsed + maxf(BEAT_SECONDS,
		TextPacing.reveal_seconds(text) + hold + DawnWalkThoughts.FADE_OUT_SECONDS)
	_next_beat += 1

func _knock() -> void:
	if DisplayServer.get_name() != "headless":
		_foley.play()

func _on_wire(_schedule: MorsePlaybackScheduleData) -> void:
	if _running:
		_finish()

func _finish() -> void:
	_running = false
	completed = true
	set_process(false)
	_banner.clear_thought()
	_light.light_energy = 0.0
	_foley.stop()
