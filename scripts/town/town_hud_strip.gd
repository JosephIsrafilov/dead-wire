extends CanvasLayer
## Quiet, period-styled companion to the world-space interaction prompt.

const FONT := preload("res://assets/fonts/oldstandard/OldStandardTT-Regular.ttf")
var wallet: Label
var notebook: Label

func mount(show_wallet: bool) -> void:
	name = "TownHudStrip"
	layer = 12
	var row := HBoxContainer.new()
	row.name = "TopLeftStrip"
	row.position = Vector2(22, 17)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 7)
	add_child(row)
	if show_wallet:
		wallet = _plate("PurseHUD", 17)
		row.add_child(wallet)
	notebook = _plate("NotebookHint", 16)
	row.add_child(notebook)

func refresh(cents: int) -> void:
	if wallet != null:
		wallet.text = GameLocale.pick("Карман: %s", "Purse: %s") % CampaignStateStore.format_cents(cents)
	notebook.text = GameLocale.pick("[J] Тетрадь", "[J] Notebook")

func _plate(title: String, size: int) -> Label:
	var label := Label.new()
	label.name = title
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", PeriodUIStyle.INK_CREAM)
	var backing := StyleBoxFlat.new()
	backing.bg_color = PeriodUIStyle.LEDGER_BG
	backing.border_color = PeriodUIStyle.BRASS_DIM
	backing.set_border_width_all(1)
	backing.border_width_left = 2
	backing.content_margin_left = 10
	backing.content_margin_right = 10
	backing.content_margin_top = 5
	backing.content_margin_bottom = 4
	label.add_theme_stylebox_override("normal", backing)
	return label
