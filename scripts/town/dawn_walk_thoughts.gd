class_name DawnWalkThoughts
extends CanvasLayer

## Quiet OldStandardTT bottom-center thought line for Black Creek transitions.
## Reads KnowledgeState / CampaignState only, names the lingering detail or next
## action without ever explaining the plot or reassuring the player.

const FONT_REG := preload("res://assets/fonts/oldstandard/OldStandardTT-Regular.ttf")
const PANEL_WIDTH := 720.0
const PANEL_BOTTOM := -126.0
const FADE_IN_SECONDS := 0.42
const FADE_OUT_SECONDS := 1.10

var _band: Control
var _panel: PanelContainer
var _label: Label
var _tween: Tween
var _queue: Array[String] = []
var _gap := 0.0
var _gap_remaining := 0.0
var _blocked := false

func _ready() -> void:
	layer = 6
	_band = Control.new()
	_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_band)
	_band.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_set_band_offset(PANEL_BOTTOM)

	_panel = PanelContainer.new()
	_panel.name = "ThoughtPanel"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_band.add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.04, 0.03, 0.80)
	style.border_color = Color(PeriodUIStyle.BRASS.darkened(0.11), 0.58)
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	_panel.add_theme_stylebox_override("panel", style)
	_label = Label.new()
	_label.name = "ThoughtLabel"
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_override("font", FONT_REG)
	_label.add_theme_font_size_override("font_size", 22)
	_label.add_theme_color_override("font_color", Color(0.95, 0.90, 0.80, 1.0))
	_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.92))
	_label.add_theme_constant_override("shadow_offset_x", 1)
	_label.add_theme_constant_override("shadow_offset_y", 2)
	_panel.add_child(_label)
	_band.resized.connect(_layout_panel)
	_panel.minimum_size_changed.connect(_layout_panel)
	_layout_panel()
	_panel.hide()

func _layout_panel() -> void:
	var half_width := clampf((_band.size.x - 48.0) * 0.5, 1.0, PANEL_WIDTH * 0.5)
	_panel.offset_left = -half_width
	_panel.offset_right = half_width
	_panel.offset_top = -_panel.get_combined_minimum_size().y
	_panel.offset_bottom = 0.0

func _set_band_offset(value: float) -> void:
	_band.offset_top = value
	_band.offset_bottom = value

func show_thought(text: String, hold_seconds: float = -1.0) -> void:
	var hold := TextPacing.reading_seconds(text)
	if hold_seconds >= 0.0:
		if text.begins_with("[") and text.split(" ", false).size() <= 3:
			hold = maxf(hold_seconds, 4.5)
		else:
			hold = maxf(hold_seconds, TextPacing.reading_seconds(text, 5.5))
	_show_caption(text, hold)

## Spoken lines have a tighter reading cap than internal monologue.
func show_spoken_line(text: String, hold: float) -> void:
	_show_caption(text, hold)

func _show_caption(text: String, hold: float) -> void:
	if _panel == null or text.is_empty():
		return
	clear_thought()
	_label.text = text
	var reveal := TextPacing.reveal_seconds(text)
	_label.visible_characters = 0 if reveal > 0.0 else -1
	_panel.show()
	_panel.modulate.a = 1.0 if reveal == 0.0 else 0.0
	_set_band_offset(PANEL_BOTTOM if reveal == 0.0 else PANEL_BOTTOM + 6.0)
	_tween = create_tween()
	if reveal > 0.0:
		_tween.tween_property(_panel, "modulate:a", 1.0, FADE_IN_SECONDS).set_trans(Tween.TRANS_SINE)
		_tween.parallel().tween_method(_set_band_offset, PANEL_BOTTOM + 6.0, PANEL_BOTTOM, FADE_IN_SECONDS)
		_tween.parallel().tween_property(_label, "visible_characters", text.length(), reveal)
	_tween.tween_interval(hold)
	_tween.tween_property(_panel, "modulate:a", 0.0, FADE_OUT_SECONDS).set_trans(Tween.TRANS_SINE)
	_tween.tween_callback(_panel.hide)
	if _blocked:
		_tween.pause()

func queue_thoughts(lines: Array[String], gap_seconds: float = 1.6) -> void:
	_queue.append_array(lines)
	_gap = maxf(gap_seconds, 0.0)
	_gap_remaining = _gap

func set_pacing_blocked(blocked: bool) -> void:
	if _blocked == blocked:
		return
	_blocked = blocked
	visible = not blocked
	if _tween != null and _tween.is_valid():
		if blocked:
			_tween.pause()
		else:
			_tween.play()

func _process(delta: float) -> void:
	if _blocked or _queue.is_empty() or _panel.visible:
		return
	_gap_remaining -= delta
	if _gap_remaining <= 0.0:
		show_thought(_queue.pop_front())
		_gap_remaining = _gap

func clear_thought() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if _panel != null:
		_panel.hide()

func get_current_text() -> String:
	return _label.text if _panel != null and _panel.visible and not _blocked else ""


static func build_dawn_thoughts(knowledge: KnowledgeStateStore, _campaign: CampaignStateStore) -> Array[String]:
	var lines: Array[String] = []
	var saw_window := knowledge != null and knowledge.knows(&"saw_window_event")
	var filed_water := knowledge != null and knowledge.knows(&"committed_water_core_hook")
	var filed_watcher := knowledge != null and knowledge.knows(&"committed_watcher_core_hook")

	if filed_watcher:
		lines.append(GameLocale.pick(
			"На бланке так и осталось слово «WATCHER». Какого чёрта я его туда вписал... "
			+ "Джед или Сайлас наверняка спросят.",
			"The handover still bears the word WATCHER. What possessed me to ink that... "
			+ "Jed or Silas is bound to ask."
		))
	elif filed_water:
		lines.append(GameLocale.pick(
			"Голова раскалывается... рука выводила одно, а ключ отбил совсем другое. "
			+ "Хорошо хоть по ленте сверил.",
			"My head's splitting... my hand wrote one thing while the key beat out another. "
			+ "Good thing I checked the tape."
		))
	else:
		lines.append(GameLocale.pick(
			"Ветер с ручья пробирает до костей. Тяжёлая выдалась смена... "
			+ "последний лист так и остался на столе.",
			"Wind off the creek cuts right to the bone. Hard shift... "
			+ "that last sheet stayed unfiled on the desk."
		))

	if saw_window:
		lines.append(GameLocale.pick(
			"Кто там ночью без фонаря стоял у забора... а в грязи под окном ни единого следа.",
			"Someone stood out by the fence without a lantern... "
			+ "and left not one boot print in the mud underneath."
		))
	else:
		lines.append(GameLocale.pick(
			"Пусто и тихо, хоть на всю долину кричи. И салун, само собой, до полудня на засове.",
			"Dead quiet along the planks. The saloon's bolted till noon, as ever."
		))

	lines.append(GameLocale.pick(
		"Вон пансион Харгроув в конце настила. Добраться бы до койки, пока ноги держат.",
		"Hargrove's boarding house stands at the far end of the planks. "
		+ "Reach the bunk while my legs still hold."
	))
	return lines

static func build_sunny_morning_thought() -> String:
	return GameLocale.pick(
		"Горное солнце режет глаза. «Медный Мул» уже открыт — "
		+ "самое время выпить кофе и перемолвиться словом с барменом.",
		"Mountain sun hits straight in the eyes. The Copper Mule is open—"
		+ "time for coffee and a word with the bartender."
	)
