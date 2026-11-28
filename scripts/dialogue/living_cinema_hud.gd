class_name LivingCinemaHud
extends CanvasLayer

const REGULAR := preload("res://assets/fonts/oldstandard/OldStandardTT-Regular.ttf")
const BOLD := preload("res://assets/fonts/oldstandard/OldStandardTT-Bold.ttf")
const BAR_HEIGHT := 22.0

var _layout: Control
var _top: ColorRect
var _bottom: ColorRect
var _subtitle: PanelContainer
var _speaker: Label
var _hint: Label
var _line: Label
var _choices: VBoxContainer
var _purse_badge: Label
var _choice_panels: Array[PanelContainer] = []
var _choice_texts: Array[String] = []
var _bars_active := false
var _bar_tween: Tween
var _bar_progress := 0.0

func _ready() -> void:
	layer = 7
	_layout = Control.new()
	_layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_layout)
	_layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_top = _create_bar("TopBar", 0.0)
	_bottom = _create_bar("BottomBar", 1.0)
	_subtitle = PanelContainer.new()
	_subtitle.name = "SubtitlePanel"
	_subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subtitle.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_subtitle.add_theme_stylebox_override("panel", _subtitle_style())
	_layout.add_child(_subtitle)
	_subtitle.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 1)
	_subtitle.add_child(column)
	var heading := HBoxContainer.new()
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(heading)
	_speaker = _make_label("SpeakerLabel", 13, PeriodUIStyle.BRASS, BOLD)
	_speaker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(_speaker)
	_hint = _make_label("AdvanceHint", 11, PeriodUIStyle.INK_MUTED, REGULAR)
	heading.add_child(_hint)
	_line = _make_label("LineLabel", 19, Color(0.96, 0.91, 0.81), REGULAR)
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_line.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	_line.add_theme_constant_override("shadow_offset_x", 1)
	_line.add_theme_constant_override("shadow_offset_y", 2)
	column.add_child(_line)
	_choices = VBoxContainer.new()
	_choices.name = "ChoicePanel"
	_choices.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_choices.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_choices.add_theme_constant_override("separation", 3)
	_layout.add_child(_choices)
	_choices.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_purse_badge = _make_label("PurseBadge", 13, PeriodUIStyle.BRASS, BOLD)
	var badge_style := _choice_style(true)
	badge_style.bg_color = Color(PeriodUIStyle.FIELD_BG, 0.96)
	_purse_badge.add_theme_stylebox_override("normal", badge_style)
	_choices.add_child(_purse_badge)
	_purse_badge.hide()
	_layout.resized.connect(_place_panels)
	_place_panels()
	clear_and_hide()

func _create_bar(bar_name: String, edge: float) -> ColorRect:
	var bar := ColorRect.new()
	bar.name = bar_name
	bar.color = Color(0.018, 0.014, 0.011, 0.94)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layout.add_child(bar)
	bar.anchor_right = 1.0
	bar.anchor_top = edge
	bar.anchor_bottom = edge
	return bar

func _subtitle_style() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.045, 0.036, 0.028, 0.80)
	box.border_color = PeriodUIStyle.BRASS_DIM
	box.border_width_top = 1
	box.content_margin_left = 14
	box.content_margin_right = 14
	box.content_margin_top = 6
	box.content_margin_bottom = 7
	return box

func _choice_style(selected: bool) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(PeriodUIStyle.LEDGER_BG, 0.82)
	box.border_color = PeriodUIStyle.BRASS if selected else PeriodUIStyle.BRASS_DIM
	box.set_border_width_all(1)
	box.border_width_left = 3 if selected else 1
	box.content_margin_left = 9
	box.content_margin_right = 8
	box.content_margin_top = 4
	box.content_margin_bottom = 4
	return box

func _make_label(label_name: String, font_size: int, color: Color, font: Font) -> Label:
	var label := Label.new()
	label.name = label_name
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func _place_panels() -> void:
	var width := _layout.size.x
	var subtitle_width := clampf(width - 48.0, 280.0, 700.0)
	var choice_width := minf(318.0, width * 0.38)
	var bottom := 34.0 if _bars_active else 24.0
	_subtitle.offset_left = -subtitle_width * 0.5
	_subtitle.offset_right = subtitle_width * 0.5
	_subtitle.offset_top = -bottom
	_subtitle.offset_bottom = -bottom
	_choices.offset_left = -28.0 - choice_width
	_choices.offset_right = -28.0
	_choices.offset_top = -126.0
	_choices.offset_bottom = -126.0

func _set_bar_progress(progress: float) -> void:
	_bar_progress = progress
	var height := minf(BAR_HEIGHT, _layout.size.y * 0.04)
	var exposed := height * progress
	_top.offset_top = exposed - height
	_top.offset_bottom = exposed
	_bottom.offset_top = -exposed
	_bottom.offset_bottom = height - exposed
	_top.visible = progress > 0.0
	_bottom.visible = progress > 0.0

func _set_bars(active: bool) -> void:
	if active == _bars_active:
		return
	_bars_active = active
	if _bar_tween != null:
		_bar_tween.kill()
	_bar_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_bar_tween.tween_method(_set_bar_progress, _bar_progress, float(active), 0.22)

func show_pause_beat(cinematic: bool) -> void:
	show()
	_set_bars(cinematic)
	_subtitle.hide()
	show_choices([], 0)

func show_line(speaker: String, text: String, reveal_instant: bool, cinematic: bool) -> void:
	show()
	_set_bars(cinematic)
	_speaker.text = speaker
	_hint.text = GameLocale.pick("[E / Пробел]", "[E / Space]")
	_hint.hide()
	_line.text = text
	_line.visible_characters = -1 if reveal_instant else 0
	_subtitle.show()
	_place_panels()

func set_visible_chars(count: int) -> void:
	_line.visible_characters = count

func set_advance_hint_visible(hint_visible: bool) -> void:
	_hint.visible = hint_visible

func show_choices(items: Array[Dictionary], selected_index: int) -> void:
	for panel in _choice_panels:
		_choices.remove_child(panel)
		panel.queue_free()
	_choice_panels.clear()
	_choice_texts.clear()
	for i in items.size():
		var item := items[i]
		var copy: String = item["text"]
		var visited: bool = item.get("visited", false)
		var unaffordable: bool = item.get("unaffordable", false)
		var color := PeriodUIStyle.INK_WARM if item["silent"] else PeriodUIStyle.INK_CREAM
		if visited or unaffordable:
			color = PeriodUIStyle.INK_MUTED
		var panel := PanelContainer.new()
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var label := _make_label("ChoiceLabel", 14, color, REGULAR)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.text = "%d · %s%s" % [i + 1, copy, "  ✓" if visited else ""]
		panel.add_child(label)
		_choices.add_child(panel)
		_choice_panels.append(panel)
		_choice_texts.append(copy)
	set_selected_choice(selected_index)
	_choices.visible = not items.is_empty()
	_place_panels()

func set_purse_badge(value: String) -> void:
	_purse_badge.text = value
	_purse_badge.visible = not value.is_empty()

func set_selected_choice(index: int) -> void:
	for i in _choice_panels.size():
		_choice_panels[i].add_theme_stylebox_override("panel", _choice_style(i == index))

func clear_and_hide() -> void:
	if _bar_tween != null:
		_bar_tween.kill()
	_bars_active = false
	_set_bar_progress(0.0)
	_subtitle.hide()
	set_purse_badge("")
	show_choices([], 0)
	hide()

func get_speaker_text() -> String:
	return _speaker.text

func get_line_text() -> String:
	return _line.text

func get_visible_choice_texts() -> Array[String]:
	return _choice_texts.duplicate()

func is_subtitle_visible() -> bool:
	return visible and _subtitle.visible

func are_bars_active() -> bool:
	return _bars_active
