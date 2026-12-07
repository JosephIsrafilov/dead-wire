class_name KeyRhythmIndicator
extends CanvasLayer

const FONT := preload("res://assets/fonts/oldstandard/OldStandardTT-Regular.ttf")
const BOLD := preload("res://assets/fonts/oldstandard/OldStandardTT-Bold.ttf")
const PILL_WIDTH := 252.0

var _rhythm: PanelContainer
var _marks: Label
var _timing: Label
var _hold_track: Panel
var _hold_fill: ColorRect

@onready var _office := get_parent() as M1OfficeController
@onready var _sender := _office.get_node("OperatorKeySender") as OperatorKeySender

func _ready() -> void:
	layer = 7
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_rhythm_pill()
	_office.document_viewer.document_opened.connect(func(_id: String) -> void: _rhythm.hide())

func _build_rhythm_pill() -> void:
	_rhythm = PanelContainer.new()
	_rhythm.name = "KeyRhythmPill"
	_rhythm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	PeriodUIStyle.style_options_ledger(_rhythm)
	add_child(_rhythm)
	_rhythm.hide()
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rhythm.add_child(box)
	_rhythm.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_rhythm.offset_left = -268.0
	_rhythm.offset_right = -16.0
	_rhythm.offset_top = -116.0
	_rhythm.offset_bottom = -54.0
	_rhythm.clip_contents = true
	var style := _rhythm.get_theme_stylebox("panel") as StyleBoxFlat
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	box.add_theme_constant_override("separation", 3)
	_marks = make_line(box, 15, true)
	_hold_track = Panel.new()
	_hold_track.name = "HoldMeterTrack"
	_hold_track.custom_minimum_size.y = 5.0
	_hold_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var trough := StyleBoxFlat.new()
	trough.bg_color = Color("18120d")
	trough.border_color = Color("6e5638")
	trough.set_border_width_all(1)
	_hold_track.add_theme_stylebox_override("panel", trough)
	box.add_child(_hold_track)
	_hold_fill = ColorRect.new()
	_hold_fill.name = "Fill"
	_hold_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hold_fill.anchor_bottom = 1.0
	_hold_fill.offset_top = 1.0
	_hold_fill.offset_bottom = -1.0
	_hold_track.add_child(_hold_fill)
	var tick := ColorRect.new()
	tick.name = "DashThreshold"
	tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tick.color = Color("b49365")
	tick.anchor_left = 0.5
	tick.anchor_right = 0.5
	tick.anchor_bottom = 1.0
	tick.offset_left = -1.0
	tick.offset_right = 1.0
	_hold_track.add_child(tick)
	_hold_track.hide()
	_timing = make_line(box, 12)
	_timing.max_lines_visible = 1
	_timing.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

func _show_hold(keying: bool, ratio: float) -> void:
	_hold_track.visible = keying
	if keying:
		_hold_fill.anchor_right = clampf(ratio / 2.0, 0.04, 1.0)
		_hold_fill.color = Color("d8c394") if ratio < 1.0 else Color("efb04e")

func _process(delta: float) -> void:
	advance(delta)

func advance(_delta: float) -> void:
	var available := not get_tree().paused and not _office.is_world_view_blocked()
	_refresh_rhythm(available and _office.player.seated_station_mode and _office.operator_seat.is_settled())

func _refresh_rhythm(free: bool) -> void:
	_rhythm.visible = free and _sender.can_show_rhythm()
	if not _rhythm.visible:
		_hold_track.hide()
		return
	_rhythm.offset_left = -minf(PILL_WIDTH, maxf(1.0, _rhythm.get_viewport_rect().size.x - 32.0)) - 16.0
	var rhythm := _sender.rhythm_snapshot()
	_show_hold(rhythm.is_keying, rhythm.hold_ratio)
	var received: String = rhythm.decoded
	if not received.is_empty():
		var meaning := ""
		if received == "K":
			meaning = GameLocale.pick(" (ПРОВЕРКА)", " (QUERY)")
		elif received == "I":
			meaning = GameLocale.pick(" (ОТБОЙ)", " (ACK)")
		_marks.text = GameLocale.pick("✓ ОТПРАВЛЕНО: ", "✓ SENT: ") + received + meaning
		_timing.text = ""
	else:
		var symbols: String = rhythm.symbols
		var live := ""
		if rhythm.is_keying:
			var dash: bool = rhythm.hold_ratio >= 1.0
			symbols += "-" if dash else "."
			live = GameLocale.pick("— тире", "— dash") if dash else GameLocale.pick("· короткий", "· short")
		_marks.text = GameLocale.pick("КЛЮЧ:  ", "KEY:  ") + " ".join(symbols.replace(".", "·").replace("-", "—").split(""))
		_timing.text = live
	_timing.visible = not _timing.text.is_empty()

func refresh_locale() -> void:
	advance(0.0)

static func make_line(box: VBoxContainer, size: int, bold := false) -> Label:
	var line := Label.new()
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.autowrap_mode = TextServer.AUTOWRAP_OFF
	line.add_theme_font_override("font", BOLD if bold else FONT)
	line.add_theme_font_size_override("font_size", size)
	line.add_theme_color_override("font_color", PeriodUIStyle.INK_CREAM)
	box.add_child(line)
	return line
