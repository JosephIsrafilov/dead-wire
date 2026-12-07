extends Button

const Visuals := preload("res://scripts/gambling/faro_spot_visuals.gd")

var _edge: StyleBoxFlat
var _hint: Label
var _outline: Panel


func _ready() -> void:
	name = "FaroDealingBox"
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_NONE
	var clear := StyleBoxEmpty.new()
	_edge = Visuals.frame(Color(0.65, 0.43, 0.19, 0.09), Visuals.GOLD, 1)
	for state in ["normal", "hover", "pressed", "focus"]:
		add_theme_stylebox_override(state, clear)
	_outline = Panel.new()
	_outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_outline.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_outline.add_theme_stylebox_override("panel", _edge)
	add_child(_outline)
	_hint = Visuals.make_badge(self, false)
	_hint.add_theme_font_size_override("font_size", 12)
	_hint.add_theme_stylebox_override("normal", Visuals.frame(Color("302215"), Visuals.BAIZE_EDGE, 1))
	hide()


func update_box(bounds: Rect2, available: bool, cue: bool, gold: Color) -> void:
	visible = available and bounds.has_area()
	if not visible:
		return
	position = bounds.position
	size = bounds.size
	var hover := is_hovered()
	_edge.border_color = gold if cue else Visuals.GOLD
	_edge.draw_center = hover
	_outline.visible = hover or cue
	_hint.visible = hover
	if hover:
		_hint.text = GameLocale.pick("[ЛКМ / Пробел] Тянуть пару из коробки", "[LMB / Space] Pull Pair from Box")
		var width := _hint.get_minimum_size().x + 14.0
		var left := clampf(bounds.get_center().x - width * 0.5, 0.0, get_viewport_rect().size.x - width)
		_hint.offset_left = left - bounds.position.x
		_hint.offset_right = _hint.offset_left + width - size.x
		_hint.offset_top = -25
		_hint.offset_bottom = -5
