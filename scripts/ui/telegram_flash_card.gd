class_name TelegramFlashCard
extends CanvasLayer

const FONT := preload("res://assets/fonts/oldstandard/OldStandardTT-Bold.ttf")
const CLICK := preload("res://audio/sfx/foley/key_click.wav")
var auto_free_on_finish := false
var last_shown_text := ""
var clicks_played := 0
var _queue: Array[Dictionary] = []
var _active: Dictionary = {}
var _elapsed := 0.0
var _fade_in := 0.03
var _fade_out := 0.12
var _surface: ColorRect
var _frame: Panel
var _column: VBoxContainer
var _rule: ColorRect
var _labels: Array[Label] = []
var _relay: AudioStreamPlayer
var _office: M1OfficeController

func _ready() -> void:
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 30
	_office = get_parent() as M1OfficeController
	_surface = ColorRect.new()
	_attach(_surface, self)
	_surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame = Panel.new()
	_attach(_frame, _surface)
	_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		_frame.set_offset(side, 32.0 if side in [SIDE_LEFT, SIDE_TOP] else -32.0)
	var inner := Panel.new()
	_attach(inner, _frame)
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		inner.set_offset(side, 6.0 if side in [SIDE_LEFT, SIDE_TOP] else -6.0)
	var center := CenterContainer.new()
	_attach(center, _surface)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_column = VBoxContainer.new()
	_attach(_column, center)
	_column.add_theme_constant_override("separation", 16)
	for i in 2:
		if i == 1:
			_rule = ColorRect.new()
			_rule.custom_minimum_size = Vector2(124, 1)
			_rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			_attach(_rule, _column)
		var label := Label.new()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font", FONT)
		label.add_theme_font_size_override("font_size", 54)
		label.add_theme_color_override("font_color", Color("e6d6b8"))
		var variation := FontVariation.new()
		variation.base_font = FONT
		variation.spacing_glyph = 2
		label.add_theme_font_override("font", variation)
		_attach(label, _column)
		_labels.append(label)
	_relay = AudioStreamPlayer.new()
	_relay.stream = CLICK
	_relay.pitch_scale = 0.82
	_relay.volume_db = -14.0
	_relay.bus = &"Foley"
	add_child(_relay)
	if _office != null:
		_office.session_controller.scheduler.playback_started.connect(_on_wire_start)
	hide()

func _attach(control: Control, parent: Node) -> void:
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(control)

func request_card(ru_text: String, en_text: String, hold_seconds: float,
		style: StringName = &"CHARCOAL", with_relay_click: bool = true) -> void:
	_queue.append({"ru": ru_text, "en": en_text, "hold": maxf(0.0, hold_seconds),
		"style": style, "click": with_relay_click})

func is_showing() -> bool:
	return visible and not _active.is_empty()

func queued_count() -> int:
	return _queue.size()

func _process(delta: float) -> void:
	advance(delta)

func advance(delta: float) -> void:
	if _blocked():
		_interrupt()
		return
	if _active.is_empty():
		if _queue.is_empty():
			return
		_begin(_queue.pop_front())
	_elapsed += maxf(0.0, delta)
	var hold: float = _active.hold
	var alpha := minf(_elapsed / _fade_in, (_fade_in + hold + _fade_out - _elapsed) / _fade_out)
	_surface.modulate.a = clampf(alpha, 0.0, 1.0)
	if _elapsed >= _fade_in + hold + _fade_out:
		_active.clear()
		hide()
		if auto_free_on_finish and _queue.is_empty():
			queue_free()

func _blocked() -> bool:
	return get_tree().paused or (_office != null and (
		TensionDirector.wire_busy(_office) or _office.is_world_view_blocked()))

func _on_wire_start(_schedule: MorsePlaybackScheduleData) -> void:
	_interrupt()

func _interrupt() -> void:
	if not _active.is_empty():
		_active.clear()
		_relay.stop()
		hide()

func _begin(card: Dictionary) -> void:
	_active = card
	_elapsed = 0.0
	var soft: bool = not card.click or GameSettings.load_settings().soft_flash_transitions
	_fade_in = 0.25 if soft else 0.03
	_fade_out = 0.25 if soft else 0.12
	var crimson: bool = card.style == &"WAX_CRIMSON"
	_surface.color = Color("2a0b09") if crimson else Color("090807")
	var ink := Color("7a1f1a") if crimson else Color("7a6345")
	var frame_style := StyleBoxFlat.new()
	frame_style.draw_center = false
	frame_style.border_color = Color(ink, 0.65)
	frame_style.set_border_width_all(1)
	_frame.add_theme_stylebox_override("panel", frame_style)
	(_frame.get_child(0) as Panel).add_theme_stylebox_override("panel", frame_style)
	last_shown_text = GameLocale.pick(card.ru, card.en)
	var lines := last_shown_text.split("\n", true, 1)
	_labels[0].text = lines[0]
	_labels[0].add_theme_font_size_override("font_size", 37 if lines.size() == 1 else 54)
	_labels[1].visible = lines.size() > 1
	_labels[1].text = lines[1] if lines.size() > 1 else ""
	_rule.color = Color(ink, 0.65)
	_rule.visible = lines.size() > 1
	if card.click:
		clicks_played += 1
		if DisplayServer.get_name() != "headless":
			_relay.play()
	show()
