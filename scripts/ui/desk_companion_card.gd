class_name DeskCompanionCard
extends RefCounted

## Manages two diegetic Papers-Please helper surfaces on DocumentViewer:
##   1. Side-by-side Written Copy Reading + Tonight's Rules when viewing Form 19.
##   2. A fed-strip ruler advanced one mark group at a time.

const PAPER_FONT := preload("res://assets/fonts/oldstandard/OldStandardTT-Regular.ttf")
const TIMING_FONT := preload("res://assets/fonts/courierprime/CourierPrime-Regular.ttf")
const ALPHABET := preload("res://data/morse/m1_american_morse_alphabet.tres")
const STEP_CLICK := preload("res://audio/sfx/foley/key_click.wav")
const STAMP_INK := Color("652c36")
const PAPER := Color(0.91, 0.86, 0.75)

var _viewer: CanvasLayer = null
var _copy_panel: PanelContainer = null
var _copy_title: Label = null
var _copy_headline: Label = null
var _copy_meaning: Label = null
var _copy_stats: Label = null
var _copy_amendment: Label = null
var _rules_header: Label = null
var _rules_body: Label = null

var _form_action_bar: HBoxContainer
var _form_timetable: Button
var _form_tape: Button
var _form_pen: Button

var _tape_bar: Button = null
var _tape_drawer: PanelContainer = null
var _tape_drawer_title: Label = null
var _tape_drawer_groups: Label = null
var _tape_drawer_word: Label = null
var _tape_card_open: bool = false
var _revealed_groups := 0
var _decoded: Dictionary = {}
var _tape_click: AudioStreamPlayer
var _tape_snapshot: Dictionary = {}

func attach(viewer: CanvasLayer) -> void:
	_viewer = viewer
	_ensure_copy_panel()
	_ensure_tape_overlay()
	_ensure_form_actions()

func is_tape_card_open() -> bool:
	return _tape_card_open

func get_copy_panel() -> PanelContainer:
	return _copy_panel

func get_tape_drawer() -> PanelContainer:
	return _tape_drawer

func get_tape_button() -> Button:
	return _tape_bar

func get_form_action_bar() -> HBoxContainer:
	return _form_action_bar

func point_inside_companions(pos: Vector2) -> bool:
	if _form_action_bar.visible and _form_action_bar.get_global_rect().has_point(pos):
		return true
	if _copy_panel != null and _copy_panel.visible and _copy_panel.get_global_rect().has_point(pos):
		return true
	if _tape_bar != null and _tape_bar.visible and _tape_bar.get_global_rect().has_point(pos):
		return true
	if _tape_drawer != null and _tape_drawer.visible and _tape_drawer.get_global_rect().has_point(pos):
		return true
	return false

func apply_tint(tint: Color) -> void:
	for button in [_form_timetable, _form_tape, _form_pen]:
		button.self_modulate = tint
	if _copy_panel != null:
		_copy_panel.self_modulate = tint
	if _tape_drawer != null:
		_tape_drawer.self_modulate = tint
	if _tape_bar != null:
		_tape_bar.self_modulate = tint

func hide_all() -> void:
	_form_action_bar.hide()
	_tape_card_open = false
	_revealed_groups = 0
	if _copy_panel != null:
		_copy_panel.visible = false
	if _tape_bar != null:
		_tape_bar.visible = false
	if _tape_drawer != null:
		_tape_drawer.visible = false

func _ensure_form_actions() -> void:
	if _form_action_bar != null:
		return
	_form_action_bar = HBoxContainer.new()
	_form_action_bar.name = "FormActionBar"
	_form_action_bar.hide()
	_form_action_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	_form_action_bar.add_theme_constant_override("separation", 12)
	_viewer.add_child(_form_action_bar)
	_form_timetable = _walnut_button("FormTimetableButton")
	_form_tape = _walnut_button("FormTapeButton")
	_form_pen = _walnut_button("FormPenButton")
	_form_action_bar.add_child(_form_timetable)
	_form_action_bar.add_child(_form_tape)
	_form_action_bar.add_child(_form_pen)
	_form_timetable.pressed.connect(trigger_form_timetable)
	_form_tape.pressed.connect(Callable(_viewer, "trigger_form_tape"))
	_form_pen.pressed.connect(Callable(_viewer, "trigger_form_pen"))

func present_form_actions(available: bool, area: Vector2) -> void:
	var office := _viewer.get_parent() as M1OfficeController
	_form_timetable.visible = available and office != null and SeatedHudCopy.teaches_booked_traffic(office) \
		and office.shift_director.get_slot_index() == 1
	_form_timetable.text = GameLocale.pick("[T] Расписание", "[T] Timetable")
	_form_tape.text = GameLocale.pick("Лента регистра", "Register Tape") if _form_timetable.visible \
		else GameLocale.pick("[T] Лента регистра", "[T] Register Tape")
	_form_pen.text = GameLocale.pick("[P] Взять перо для правки", "[P] Pick Up Pen to Amend")
	var pen := _amendment()
	_form_tape.visible = available and _has_fed_marks()
	_form_pen.visible = available and pen != null and pen.can_amend(true)
	_form_action_bar.visible = _form_timetable.visible or _form_tape.visible or _form_pen.visible
	if _form_action_bar.visible:
		var bar_size := _form_action_bar.get_combined_minimum_size()
		_form_action_bar.size = bar_size
		_form_action_bar.position = Vector2((area.x - bar_size.x) * 0.5, area.y - 60.0 - bar_size.y)

func copy_bottom(area: Vector2) -> float:
	return _form_action_bar.position.y - 8.0 if _form_action_bar.visible else area.y - 60.0

func trigger_form_timetable() -> bool:
	if not _form_timetable.is_visible_in_tree():
		return false
	var office := _viewer.get_parent() as M1OfficeController
	var timetable := office.get_node_or_null("TimetableCard") as TimetableCard
	if timetable == null or office.is_world_view_blocked(true):
		return false
	_viewer.call("close_document")
	timetable._on_interacted()
	return true

func trigger_form_tape() -> bool:
	var office := _viewer.get_parent() as M1OfficeController
	if not _form_tape.is_visible_in_tree() or office == null or office.is_world_view_blocked(true):
		return false
	if not _has_fed_marks():
		return false
	_viewer.call("close_document")
	office._on_tape_inspected(_register().get_tape_text_for_viewer())
	return true

func trigger_form_pen() -> bool:
	var pen := _amendment()
	if not _form_pen.is_visible_in_tree() or pen == null or not pen.can_amend(true):
		return false
	_viewer.call("close_document")
	return pen.begin()

func _amendment() -> DeskAmendment:
	if _viewer == null or _viewer.get_parent() == null:
		return null
	return _viewer.get_parent().get_node_or_null("DeskAmendment") as DeskAmendment

func _has_fed_marks() -> bool:
	var register := _register()
	if register != null:
		for event in register.get_fed_record():
			if event.kind == MorseTimingEvent.Kind.MARK:
				return true
	return false

func present_copy_companion(
	doc_id: String,
	written_text: String,
	amendment_word: String,
	copy_ctrl: Control,
	area: Vector2,
	text_scale: float
) -> void:
	_ensure_copy_panel()
	if _tape_bar != null:
		_tape_bar.visible = false
	if _tape_drawer != null:
		_tape_drawer.visible = false
	if _copy_panel == null or copy_ctrl == null:
		return

	var office := _viewer.get_parent() as M1OfficeController
	var is_copy := doc_id == "transcript_paper" and office != null and SeatedHudCopy.teaches_booked_traffic(office)
	if not is_copy or area.x < 680.0:
		_copy_panel.visible = false
		return

	var info := TelegraphCodeGloss.explain_written_copy(written_text, amendment_word)
	_copy_title.text = GameLocale.pick(
		"ВСЖД · УЧАСТОК «ВОСТОК» · ПРИКАЗ 44", "B.C. & W. RY. · EAST DIVISION · ORDER 44"
	)
	_copy_headline.text = String(info["headline"])
	_copy_meaning.text = String(info["meaning"])
	var stats := String(info["word_stats"])
	_copy_stats.text = stats
	_copy_stats.visible = not stats.is_empty()
	var am := String(info["amendment_note"])
	_copy_amendment.text = am
	_copy_amendment.visible = not am.is_empty()
	_rules_header.text = GameLocale.pick("СУТОЧНАЯ ВЕДОМОСТЬ · АПРЕЛЬ 1890", "DAILY SHEET · APRIL 1890")
	_rules_body.text = TelegraphCodeGloss.tonight_rules_text(false)

	var base := lerpf(0.86, 1.12, clampf((area.x - 680.0) / 560.0, 0.0, 1.0))
	var f_scale := clampf(base * clampf(text_scale * 0.88, 0.95, 1.18), 0.85, 1.2)
	_copy_title.add_theme_font_size_override("font_size", int(round(15.0 * f_scale)))
	_copy_headline.add_theme_font_size_override("font_size", int(round(15.0 * f_scale)))
	_copy_meaning.add_theme_font_size_override("font_size", int(round(13.5 * f_scale)))
	_copy_stats.add_theme_font_size_override("font_size", int(round(13.5 * f_scale)))
	_copy_amendment.add_theme_font_size_override("font_size", int(round(13.5 * f_scale)))
	_rules_header.add_theme_font_size_override("font_size", int(round(14.5 * f_scale)))
	_rules_body.add_theme_font_size_override("font_size", int(round(12.0 * f_scale)))

	# Side-by-side Papers, Please split: Form 19 left + Reference/Rules right, both inside viewport & above footer.
	var margin_x := clampf(area.x * 0.03, 18.0, 48.0)
	var gap := clampf(area.x * 0.02, 12.0, 24.0)
	var bottom_y := copy_bottom(area)
	var top_y := 16.0 if _form_action_bar.visible else 22.0
	var max_h := maxf(220.0, bottom_y - top_y)
	if copy_ctrl.size.y > max_h:
		var ratio := copy_ctrl.size.x / maxf(copy_ctrl.size.y, 1.0)
		copy_ctrl.size = Vector2(max_h * ratio, max_h)
	var comp_w := clampf(area.x * 0.46, 270.0, 550.0)
	var total_w := copy_ctrl.size.x + gap + comp_w
	if total_w > area.x - margin_x * 2.0:
		comp_w = area.x - margin_x * 2.0 - gap - copy_ctrl.size.x
	if comp_w < 235.0:
		_copy_panel.visible = false
		return

	var start_x := (area.x - (copy_ctrl.size.x + gap + comp_w)) * 0.5
	copy_ctrl.position.x = start_x
	copy_ctrl.position.y = clampf(top_y + (max_h - copy_ctrl.size.y) * 0.5, top_y, bottom_y - copy_ctrl.size.y)
	_copy_panel.position = Vector2(start_x + copy_ctrl.size.x + gap, copy_ctrl.position.y)
	_copy_panel.size = Vector2(comp_w, copy_ctrl.size.y)
	_copy_panel.custom_minimum_size = Vector2(comp_w, minf(copy_ctrl.size.y, 380.0))
	_copy_panel.visible = true

func setup_tape_view() -> void:
	var session := _session()
	var strip := session.telegram_strip_number if session != null else 0
	_tape_snapshot = AmericanMorseDecoder.snapshot_latest_fed_strip(_register(), strip)
	_decoded.clear()
	_tape_card_open = false
	_revealed_groups = 0
	_tape_bar.show()
	_tape_drawer.hide()
	_refresh_tape_button_label()

func revealed_count() -> int:
	return _revealed_groups

func step_tape_card() -> int:
	if not _tape_card_open:
		_decoded = AmericanMorseDecoder.decode_fed_snapshot(_tape_snapshot, ALPHABET)
	elif _revealed_groups >= _decoded.groups.size():
		_tape_card_open = false
		_revealed_groups = 0
		_tape_drawer.hide()
		_refresh_tape_button_label()
		return 0
	_tape_card_open = true
	_revealed_groups = mini(_revealed_groups + 1, _decoded.groups.size())
	_populate_tape_ruler()
	_refresh_tape_button_label()
	_tape_drawer.show()
	if _revealed_groups > 0 and _tape_click != null:
		_tape_click.play()
	return _revealed_groups

func _refresh_tape_button_label() -> void:
	if not _tape_card_open:
		_tape_bar.text = GameLocale.pick("[Пробел] Сверить по линейке Морзе", "[Space] Step Morse Ruler")
	elif _revealed_groups < _decoded.groups.size():
		_tape_bar.text = GameLocale.pick("[Пробел] Следующая группа", "[Space] Next Group")
	else:
		_tape_bar.text = GameLocale.pick("[Пробел] Убрать линейку", "[Space] Put Away Ruler")

## Budget the actual ruler, not an arbitrary drawer height. Center the combined
## stack when open, leaving the full-width tape free to retain its ink lines.
func tape_extension_height() -> float:
	var button_height := _tape_bar.get_combined_minimum_size().y
	return button_height + 8.0 + (6.0 + _tape_drawer.get_combined_minimum_size().y if _tape_card_open else 0.0)

func update_tape_layout(panel_rect: Rect2, area: Vector2) -> void:
	var button_width := maxf(_tape_bar.get_combined_minimum_size().x, 280.0)
	_tape_bar.size = Vector2(button_width, _tape_bar.get_combined_minimum_size().y)
	_tape_bar.position = Vector2((area.x - button_width) * 0.5, panel_rect.end.y + 8.0).round()
	if _tape_card_open:
		var drawer_width := maxf(panel_rect.size.x, _tape_drawer.get_combined_minimum_size().x)
		_tape_drawer.size = Vector2(drawer_width, _tape_drawer.get_combined_minimum_size().y)
		_tape_drawer.position = Vector2((area.x - drawer_width) * 0.5, _tape_bar.get_global_rect().end.y + 6).round()

func _session() -> TelegraphSessionController:
	var office := _viewer.get_parent() if _viewer != null else null
	return office.get_node_or_null("TelegraphSessionController") as TelegraphSessionController \
		if office != null else null

func _register() -> TapeRegisterController:
	var session := _session()
	return session.get_tape_register() if session != null else null

func _populate_tape_ruler() -> void:
	var words: PackedStringArray = _decoded.words
	var groups: Array = _decoded.groups
	_tape_drawer_title.text = GameLocale.pick("ЛИНЕЙКА МОРЗЕ · %02d / %02d", "MORSE RULER · %02d / %02d") \
		% [_revealed_groups, groups.size()]
	var rows := PackedStringArray()
	var i := 0
	for word in words:
		var row := PackedStringArray()
		for j in word.length():
			var group: Dictionary = groups[i]
			row.append("%s = %s" % [group.marks, group.letter] if i < _revealed_groups else "· · ·")
			i += 1
		rows.append("    ".join(row))
	_tape_drawer_groups.text = "\n".join(rows) if not rows.is_empty() else GameLocale.pick(
		"Доступных знаков нет", "No fed marks"
	)
	_tape_drawer_word.text = ""
	if groups.is_empty() or _revealed_groups < groups.size():
		return
	var counts := PackedStringArray()
	for word in words:
		counts.append(str(word.length()))
	_tape_drawer_word.text = GameLocale.pick("Групп по словам: %s", "Groups per word: %s") % " / ".join(counts)

func _ensure_copy_panel() -> void:
	if _copy_panel != null or _viewer == null:
		return
	_copy_panel = PanelContainer.new()
	_copy_panel.name = "CopyCompanionPanel"
	_copy_panel.visible = false
	_copy_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_copy_panel.add_theme_stylebox_override("panel", _parchment_style(PAPER))
	_viewer.add_child(_copy_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 15)
	margin.add_theme_constant_override("margin_right", 15)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	_copy_panel.add_child(margin)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 4)
	scroll.add_child(vbox)

	_copy_title = _make_label(Color(0.16, 0.11, 0.07, 1.0), 16, HORIZONTAL_ALIGNMENT_CENTER)
	vbox.add_child(_copy_title)
	vbox.add_child(_make_sep())

	_copy_headline = _make_label(Color(0.32, 0.16, 0.08, 1.0), 15)
	vbox.add_child(_copy_headline)

	_copy_meaning = _make_label(Color(0.12, 0.09, 0.06, 1.0), 15)
	vbox.add_child(_copy_meaning)

	_copy_stats = _make_label(Color(0.35, 0.25, 0.14, 1.0), 14)
	vbox.add_child(_copy_stats)

	_copy_amendment = _make_label(STAMP_INK, 14)
	vbox.add_child(_copy_amendment)

	vbox.add_child(_make_sep())
	_rules_header = _make_label(Color(0.18, 0.12, 0.08, 1.0), 15)
	vbox.add_child(_rules_header)

	_rules_body = _make_label(Color(0.17, 0.13, 0.09, 1.0), 13)
	vbox.add_child(_rules_body)

func _ensure_tape_overlay() -> void:
	if _viewer == null or _tape_bar != null:
		return
	_tape_bar = _walnut_button("MorseCardToggleButton")
	_tape_bar.hide()
	_tape_bar.pressed.connect(Callable(_viewer, "toggle_tape_morse_card"))
	_viewer.add_child(_tape_bar)
	if DisplayServer.get_name() != "headless":
		_tape_click = AudioStreamPlayer.new()
		_tape_click.stream = STEP_CLICK
		_tape_click.bus = &"Foley"
		_tape_click.volume_db = -20.0
		_viewer.add_child(_tape_click)

	_tape_drawer = PanelContainer.new()
	_tape_drawer.name = "TapeMorseCardPanel"
	_tape_drawer.visible = false
	_tape_drawer.mouse_filter = Control.MOUSE_FILTER_STOP
	_tape_drawer.add_theme_stylebox_override("panel", _parchment_style(PAPER))
	_viewer.add_child(_tape_drawer)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 10)
	_tape_drawer.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	margin.add_child(vbox)

	_tape_drawer_title = _make_label(Color("382d24"), 14, HORIZONTAL_ALIGNMENT_CENTER)
	_tape_drawer_groups = _make_label(Color("382d24"), 14, HORIZONTAL_ALIGNMENT_CENTER)
	_tape_drawer_groups.add_theme_font_override("font", TIMING_FONT)
	_tape_drawer_word = _make_label(STAMP_INK, 16, HORIZONTAL_ALIGNMENT_CENTER)
	_tape_drawer_title.name = "RulerTitle"
	_tape_drawer_groups.name = "RulerGroups"
	_tape_drawer_word.name = "RulerResult"
	for label in [_tape_drawer_title, _tape_drawer_groups, _tape_drawer_word]:
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		vbox.add_child(label)
	vbox.add_child(_make_sep())
	vbox.move_child(vbox.get_child(-1), 1)

static func _walnut_button(node_name: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", PAPER_FONT)
	button.add_theme_font_size_override("font_size", 15)
	button.add_theme_color_override("font_color", Color(0.95, 0.89, 0.74, 0.98))
	button.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.84, 1.0))
	var btn_style := StyleBoxFlat.new()
	btn_style.bg_color = Color(0.08, 0.06, 0.04, 0.94)
	btn_style.border_color = Color(0.84, 0.69, 0.42, 0.86)
	btn_style.set_border_width_all(1)
	btn_style.content_margin_left = 14.0
	btn_style.content_margin_right = 14.0
	btn_style.content_margin_top = 5.0
	btn_style.content_margin_bottom = 5.0
	var btn_hover := btn_style.duplicate() as StyleBoxFlat
	btn_hover.bg_color = Color(0.15, 0.11, 0.07, 0.96)
	btn_hover.border_color = Color(0.96, 0.82, 0.50, 0.98)
	button.add_theme_stylebox_override("normal", btn_style)
	button.add_theme_stylebox_override("hover", btn_hover)
	button.add_theme_stylebox_override("pressed", btn_hover)
	return button

static func _make_label(col: Color, sz: int, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = align
	l.add_theme_font_override("font", PAPER_FONT)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	return l

static func _make_sep() -> HSeparator:
	var sep := HSeparator.new()
	var line := StyleBoxLine.new()
	line.color = Color(0.32, 0.23, 0.14, 0.45)
	line.thickness = 1
	sep.add_theme_stylebox_override("separator", line)
	return sep

static func _parchment_style(tint: Color) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = tint
	st.border_color = Color(0.34, 0.24, 0.14, 0.92)
	st.set_border_width_all(1)
	return st
