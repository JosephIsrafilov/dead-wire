class_name CaseNotebookToast
extends CanvasLayer

## Quiet non-blocking corner badge shown when a new clue is logged in KnowledgeState.
## Subscribes in _enter_tree() / unbinds in _exit_tree() to survive SubViewport reparenting.

const FONT_REG := preload("res://assets/fonts/oldstandard/OldStandardTT-Regular.ttf")

var last_notified_fact: StringName = &""

var _panel: PanelContainer = null
var _label: Label = null
var _tween: Tween = null
var _knowledge: KnowledgeStateStore = null


func _enter_tree() -> void:
	_bind_knowledge()


func _exit_tree() -> void:
	_unbind_knowledge()


func _ready() -> void:
	layer = 7
	_build_ui()
	_bind_knowledge()
	refresh_locale()


func _build_ui() -> void:
	if _panel != null:
		return
	var anchor := Control.new()
	anchor.name = "ToastRoot"
	anchor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(anchor)

	_panel = PanelContainer.new()
	_panel.name = "ToastPanel"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 0.0
	_panel.offset_left = -330.0
	_panel.offset_right = -18.0
	_panel.offset_top = 18.0
	_panel.offset_bottom = 52.0
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN

	var box := StyleBoxFlat.new()
	box.bg_color = Color(PeriodUIStyle.LEDGER_BG, 0.90)
	box.border_color = Color(PeriodUIStyle.BRASS, 0.72)
	box.border_width_left = 2
	box.border_width_bottom = 1
	box.content_margin_left = 12.0
	box.content_margin_right = 12.0
	box.content_margin_top = 5.0
	box.content_margin_bottom = 5.0
	_panel.add_theme_stylebox_override("panel", box)
	anchor.add_child(_panel)

	_label = Label.new()
	_label.name = "ToastLabel"
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_override("font", FONT_REG)
	_label.add_theme_font_size_override("font_size", 15)
	_label.add_theme_color_override("font_color", PeriodUIStyle.INK_CREAM)
	_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.92))
	_label.add_theme_constant_override("shadow_offset_x", 1)
	_label.add_theme_constant_override("shadow_offset_y", 2)
	_panel.add_child(_label)
	_panel.hide()


func _bind_knowledge() -> void:
	if not is_inside_tree():
		return
	var store := get_tree().root.get_node_or_null("KnowledgeState") as KnowledgeStateStore
	if store == null:
		return
	if _knowledge != store:
		_unbind_knowledge()
		_knowledge = store
	if not _knowledge.knowledge_learned.is_connected(_on_knowledge_learned):
		_knowledge.knowledge_learned.connect(_on_knowledge_learned)


func _unbind_knowledge() -> void:
	if _knowledge != null and is_instance_valid(_knowledge):
		if _knowledge.knowledge_learned.is_connected(_on_knowledge_learned):
			_knowledge.knowledge_learned.disconnect(_on_knowledge_learned)
	_knowledge = null


func refresh_locale() -> void:
	if _label != null:
		_label.text = GameLocale.pick(
			"Занесено в тетрадь  [J]",
			"Noted in Case Notebook  [J]"
		)


func _on_knowledge_learned(fact_id: StringName) -> void:
	if not CaseNotebook.is_clue_fact(fact_id):
		return
	last_notified_fact = fact_id
	refresh_locale()
	if _panel == null or DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_panel.show()
	_panel.modulate.a = 0.0
	_tween = create_tween().set_trans(Tween.TRANS_SINE)
	_tween.tween_property(_panel, "modulate:a", 1.0, 0.22)
	_tween.tween_interval(2.6)
	_tween.tween_property(_panel, "modulate:a", 0.0, 0.55)
	_tween.tween_callback(_panel.hide)
