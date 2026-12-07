class_name FaroTableUi
extends CanvasLayer
## Diegetic 1890s Faro green-baize table overlay with Casekeeper, side bets & Call the Turn.

signal bet_placed(rank: int, chip_cents: int, copper: bool)
signal bet_removed(rank: int)
signal copper_toggled(rank: int)
signal bets_cleared
signal bets_repeated
signal deal_requested
signal new_deal_requested(deal_mode: int)
signal side_wager_accepted
signal side_wager_declined
signal call_turn_submitted(first_rank: int, second_rank: int, stake_cents: int)
signal close_requested
signal tutorial_requested
signal tutorial_skipped
signal tutorial_advanced

const Copy := preload("res://scripts/gambling/faro_table_copy.gd")
const Visuals := preload("res://scripts/gambling/faro_spot_visuals.gd")
const BoxHotspot := preload("res://scripts/gambling/faro_box_hotspot.gd")
const PAPER_FONT := preload("res://assets/fonts/oldstandard/OldStandardTT-Regular.ttf")
const MONO_FONT := preload("res://assets/fonts/courierprime/CourierPrime-Regular.ttf")
const BAIZE_BG := Color(0.102, 0.145, 0.109, 0.91)
const MAHOGANY_BORDER := Color(0.43, 0.28, 0.15)
const CARD_PAPER := Color(0.937, 0.894, 0.800, 1.0)
const INK_CRIMSON := Color(0.620, 0.165, 0.169, 1.0)
const INK_CHARCOAL := Color(0.102, 0.090, 0.078, 1.0)
const COPPER_TINT := Color(0.76, 0.42, 0.24, 1.0)

var selected_chip_cents: int = 10
var copper_mode: bool = false
var instant_reveal: bool = false

var _root_ctrl: Control
var _board_panel: PanelContainer
var _wallet_lbl: Label
var _bank_lbl: Label
var _box_lbl: Label
var _mode_btn: Button
var _rules_btn: Button
var _tutorial_btn: Button
var _exit_btn: Button
var _rules_panel: PanelContainer
var _rules_body: Label
var _ruby_line_lbl: Label
var _side_panel: PanelContainer
var _side_bar: HBoxContainer
var _side_lbl: Label
var _side_accept_btn: Button
var _side_decline_btn: Button
var _soda_lbl: Label
var _losing_lbl: Label
var _winning_lbl: Label
var _outcome_lbl: Label
var _grid_box: Control
var _legend_lbl: Label
var _spot_buttons: Dictionary = {}
var _spot_meta: Dictionary = {}
var _finale_box: VBoxContainer
var _finale_info_lbl: Label
var _fin_candidates: Array[Button] = []
var _fin_slots: Array[Button] = []
var _fin_edit_slot := 0
var _fin_submit_pulse: Panel
var _fin_stake_btn: Button
var _fin_submit_btn: Button
var _fin_skip_btn: Button
var _fin_first_rank: int = 0
var _fin_second_rank: int = 0
var _fin_stake: int = 10
var _fin_ranks: Array[int] = []
var _bottom_bar: HBoxContainer
var _chip_btns: Dictionary = {}
var _copper_btn: Button
var _repeat_btn: Button
var _clear_btn: Button
var _deal_btn: Button
var _reveal_tween: Tween = null
var _reveal_busy: bool = false
var _last_snapshot: Dictionary = {}
var _last_revealed: Dictionary = {}
var _reveal_phase := 0
var _box_hotspot: BoxHotspot
var _box_bounds := Rect2()
var _deal_pulse: Panel
var _finale_pulse: Array[Panel] = []
var _tutorial_step := 0
var _tutorial_resolved := false


func _ready() -> void:
	layer = 16
	visible = false
	instant_reveal = DisplayServer.get_name() == "headless"
	_build_ui()
	refresh_locale()


func open_ui() -> void:
	visible = true
	_rules_panel.visible = false
	refresh_locale()


func close_ui() -> void:
	if _reveal_tween != null:
		_reveal_tween.kill()
		_reveal_tween = null
	_reveal_busy = false
	_last_revealed.clear()
	_rules_panel.visible = false
	visible = false


func is_revealing() -> bool:
	return _reveal_busy


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _rules_panel.visible:
			_rules_panel.visible = false
		else:
			close_requested.emit()
		return
	if not (event is InputEventKey) or not event.pressed or event.echo or _reveal_busy or _rules_panel.visible:
		return
	var key := (event as InputEventKey).keycode
	match key:
		KEY_1:
			_select_chip(5)
		KEY_2:
			_select_chip(10)
		KEY_3:
			_select_chip(25)
		KEY_C:
			if _copper_btn.visible:
				copper_mode = not copper_mode
				_refresh_bottom_controls()
		KEY_R:
			bets_repeated.emit()
		KEY_X:
			bets_cleared.emit()
		KEY_SPACE:
			if _finale_box.visible:
				_submit_finale(true)
			elif not _deal_btn.disabled:
				_activate_deal()
		_:
			return
	get_viewport().set_input_as_handled()


## Updates all HUD readouts, Casekeeper beads, side-wager bar, cards, and Finale selector.
func apply_state(snap: Dictionary) -> void:
	_last_snapshot = snap.duplicate(true)
	var wallet: int = int(snap.get("wallet_cents", 0))
	var bank_left: int = int(snap.get("bank_left_cents", 200))
	var cards_left: int = int(snap.get("cards_remaining", 0))
	var deal_mode: int = int(snap.get("mode", FaroGameEngine.MODE_SHORT_SHOE))
	var counts: Array = snap.get("remaining_counts", [])
	var bets: Dictionary = snap.get("bets", {})
	var turn_result: Dictionary = snap.get("turn_result", {})
	var finale: Dictionary = snap.get("finale_info", {})
	var deal_done: bool = bool(snap.get("deal_finished", false))
	var new_step := int(snap.get("tutorial_step", 0))
	if new_step != _tutorial_step:
		copper_mode = false
		selected_chip_cents = 5 if new_step > 0 else 10
	_tutorial_step = new_step
	_tutorial_resolved = bool(snap.get("tutorial_resolved", false))
	var tutorial := _tutorial_step > 0
	var tutorial_rank := int(snap.get("tutorial_rank", 0))

	_wallet_lbl.text = "%s: %s" % [
		GameLocale.pick("КОШЕЛЁК", "PURSE"), CampaignStateStore.format_cents(wallet)
	]
	if tutorial:
		_wallet_lbl.text = GameLocale.pick("ШАГ %d из 4 · УЧЕБНЫЕ ФИШКИ", "STEP %d of 4 · HOUSE CHIPS") % _tutorial_step
	_bank_lbl.visible = not tutorial
	_mode_btn.visible = not tutorial
	_rules_btn.visible = not tutorial
	_tutorial_btn.text = GameLocale.pick("Пропустить обучение", "Skip Tutorial") if tutorial \
		else GameLocale.pick("[?] Учебная партия", "[?] Practice Deal")
	_tutorial_btn.visible = not tutorial or not deal_done
	_bank_lbl.text = "%s: %s" % [
		GameLocale.pick("БАНК РУБИ", "RUBY BANK"), CampaignStateStore.format_cents(bank_left)
	]
	_box_lbl.text = "%s: %d" % [GameLocale.pick("В КОРОБКЕ", "BOX"), cards_left]
	_mode_btn.text = GameLocale.pick("Короткий (8)", "Short (8)") \
		if deal_mode == FaroGameEngine.MODE_SHORT_SHOE else GameLocale.pick("Полный (24)", "Full (24)")
	_ruby_line_lbl.text = str(snap.get("ruby_line", ""))
	_soda_lbl.text = "%s\n%s" % [GameLocale.pick("СОДА · вскрытие", "SODA · opening"),
		_format_card(snap.get("soda_card", {}))]

	var side: Dictionary = snap.get("side_wager", {})
	_side_panel.visible = not tutorial and not side.is_empty() and not deal_done
	if _side_panel.visible:
		_side_lbl.text = GameLocale.pick(str(side.get("label_ru", "")), str(side.get("label_en", "")))
		_side_accept_btn.disabled = not bool(side.get("affordable", false))
		_side_accept_btn.text = GameLocale.pick("Принять (%s)", "Accept (%s)") % \
			CampaignStateStore.format_cents(int(side.get("stake_cents", 10)))

	if turn_result.is_empty():
		if _reveal_tween != null:
			_reveal_tween.kill()
			_reveal_tween = null
		_reveal_busy = false
		_reveal_phase = 0
		_last_revealed.clear()
		_set_dealt_slots("[ — ]", "[ — ]")
		_outcome_lbl.text = str(snap.get("status_text", ""))
	else:
		_present_turn_result(turn_result, snap)

	var example := int(snap.get("tutorial_example_rank", 0))
	for rank in range(1, 14):
		var count: int = int(counts[rank]) if rank < counts.size() else 0
		var locked := deal_done or bool(finale.get("ready", false)) or _tutorial_resolved or rank == example
		locked = locked or (_tutorial_step == 3 and rank != tutorial_rank)
		_refresh_spot(rank, count, bets.get(rank), locked, count == 1 and (not tutorial or rank == tutorial_rank))
	_refresh_spot_feedback()

	var finale_ready := bool(finale.get("ready", false)) and not deal_done and not _reveal_busy \
		and (not tutorial or _tutorial_step == 4)
	if not finale_ready:
		_fin_first_rank = 0
		_fin_second_rank = 0
		_fin_edit_slot = 0
	_grid_box.visible = not finale_ready
	_finale_box.visible = finale_ready
	_bottom_bar.visible = not finale_ready
	if finale_ready:
		_refresh_finale(finale)

	_deal_btn.text = GameLocale.pick("[Пробел] Сдать пару", "[Space] Deal Turn")
	if deal_done:
		_deal_btn.text = GameLocale.pick("Играть на деньги", "Play for Coin") if tutorial \
			else GameLocale.pick("Новая раздача", "New Deal")
	elif _tutorial_resolved:
		_deal_btn.text = GameLocale.pick("[Пробел] Дальше", "[Space] Continue")
	_deal_btn.disabled = _reveal_busy or (tutorial and not _tutorial_resolved and bets.is_empty())
	_copper_btn.visible = not tutorial or (_tutorial_step == 2 and not _tutorial_resolved)
	_repeat_btn.visible = not tutorial
	_clear_btn.visible = not tutorial
	_legend_lbl.get_parent().visible = not tutorial or _tutorial_step == 3
	for chip: int in _chip_btns:
		(_chip_btns[chip] as Button).visible = not tutorial or (chip == 5 and not _tutorial_resolved)
	_fin_stake_btn.visible = not tutorial
	_refresh_bottom_controls(bets.is_empty() or deal_done or finale_ready)


func _present_turn_result(res: Dictionary, snap: Dictionary) -> void:
	if res == _last_revealed and _reveal_busy:
		return
	if _reveal_tween != null:
		_reveal_tween.kill()
	var already_shown := res == _last_revealed
	_last_revealed = res.duplicate(true)
	if instant_reveal or not visible or already_shown:
		_set_dealt_slots(_format_card(res["losing_card"]), _format_card(res["winning_card"]))
		_outcome_lbl.text = str(snap.get("status_text", ""))
		_reveal_phase = 2
		_reveal_busy = false
		return

	_reveal_busy = true
	_reveal_phase = 0
	_set_dealt_slots("…", "…")
	_outcome_lbl.text = ""
	var reveal_at := 0.20
	_reveal_tween = create_tween()
	_reveal_tween.tween_interval(reveal_at)
	_reveal_tween.tween_callback(_show_reveal_phase.bind(1))
	_reveal_tween.tween_interval(Visuals.PHASE_SECONDS)
	_reveal_tween.tween_callback(_show_reveal_phase.bind(2))
	_reveal_tween.tween_interval(Visuals.PHASE_SECONDS - reveal_at)
	_reveal_tween.tween_callback(func() -> void:
		_reveal_busy = false
		apply_state(_last_snapshot))


func _show_reveal_phase(phase: int) -> void:
	_reveal_phase = phase
	_set_dealt_slots(_format_card(_last_revealed["losing_card"]),
		_format_card(_last_revealed["winning_card"]) if phase == 2 else "…")
	if phase == 2:
		_outcome_lbl.text = str(_last_snapshot.get("status_text", ""))
	_refresh_spot_feedback()


func _refresh_spot_feedback() -> void:
	var choosing := _tutorial_step > 0 and not _tutorial_resolved and not _reveal_busy \
		and (_last_snapshot.get("bets", {}) as Dictionary).is_empty()
	for rank: int in _spot_buttons:
		var spot := _spot_buttons[rank] as Button
		Visuals.update_spot(_spot_meta[rank], get_spot_feedback(rank), choosing and not spot.disabled)


func get_spot_feedback(rank: int) -> Dictionary:
	return Visuals.spot_feedback(_last_snapshot, _reveal_phase, rank)


func _can_pull_pair() -> bool:
	return visible and not _rules_panel.visible and not _finale_box.visible and not _deal_btn.disabled \
		and not _reveal_busy and not _tutorial_resolved and not bool(_last_snapshot.get("deal_finished", false))


func trigger_dealing_box_click() -> void:
	if _can_pull_pair():
		_activate_deal()


func position_dealing_box(bounds: Rect2) -> void:
	_box_bounds = bounds


func _process(_delta: float) -> void:
	if not visible or DisplayServer.get_name() == "headless" or _last_snapshot.is_empty():
		return
	var gold := Visuals.BAIZE_EDGE.lerp(Visuals.GOLD, 0.62 + 0.35 * sin(Time.get_ticks_msec() * 0.004))
	var cue := _tutorial_step > 0 and not _reveal_busy and not bool(_last_snapshot.get("deal_finished", false))
	_box_hotspot.update_box(_box_bounds, _can_pull_pair(), cue, gold)
	Visuals.pulse(_deal_pulse, gold, cue and not _deal_btn.disabled and not _finale_box.visible)
	var order_picked := _fin_first_rank > 0 and _fin_second_rank > 0
	Visuals.pulse(_fin_submit_pulse, gold, cue and _finale_box.visible and order_picked)
	for i in _finale_pulse.size():
		Visuals.pulse(_finale_pulse[i], gold, cue and _finale_box.visible and not order_picked and i == _fin_edit_slot)
	for meta: Dictionary in _spot_meta.values():
		if meta["pulse"]:
			(meta["edge"] as StyleBoxFlat).border_color = gold


func _set_dealt_slots(bank: String, player: String) -> void:
	_losing_lbl.text = GameLocale.pick("БАНК · ПРОИГР.\n1-я  %s", "BANK · LOSING\n1st  %s") % bank
	_winning_lbl.text = GameLocale.pick("ИГРОК · ВЫИГР.\n2-я  %s", "PLAYER · WINNING\n2nd  %s") % player
	_losing_lbl.tooltip_text = GameLocale.pick("Проигрыш · коппер выигрывает", "Losing card · copper wins")
	_winning_lbl.tooltip_text = GameLocale.pick("Выигрыш · ставка платит 1 к 1", "Winning card · pays 1 to 1")


func refresh_locale() -> void:
	if _exit_btn == null:
		return
	_exit_btn.text = GameLocale.pick("[Esc] Встать", "[Esc] Leave")
	_rules_btn.text = GameLocale.pick("Правила", "Rules")
	_side_decline_btn.text = GameLocale.pick("Отказаться", "Decline")
	_repeat_btn.text = GameLocale.pick("[R] Повтор", "[R] Repeat")
	_clear_btn.text = GameLocale.pick("[X] Снять", "[X] Clear")
	_fin_submit_btn.text = GameLocale.pick("[Пробел] Назвать финал", "[Space] Call Turn")
	_fin_skip_btn.text = GameLocale.pick("Пропустить", "Pass")
	_clear_btn.tooltip_text = GameLocale.pick("[X] Забрать все ставки. ", "[X] Take back all stakes. ") \
		+ Copy.spot_controls()
	_legend_lbl.text = Copy.spot_controls()
	for btn: Button in _spot_buttons.values():
		btn.tooltip_text = Copy.spot_controls()
	_rules_body.text = GameLocale.pick(
		"ФАРО 1890 («Укротить тигра»):\n"
		+ "• ЛКМ по карте — ставка на ВЫИГРЫШ (2-я карта пары, 1:1).\n"
		+ "• ПКМ или [C] Коппер — ставка на ПРОИГРЫШ банка (1-я карта, 1:1).\n"
		+ "• Сплит (обе карты равного номинала): банк забирает половину ставки.\n"
		+ "• Кейскипер (бусины ●): осталась 1 карта (ПОСЛ.) — риск сплита 0%!\n"
		+ "• Финал (3 карты): назови порядок первых двух карт за 4:1 (пара 2:1).",
		"FARO 1890 (\"Bucking the Tiger\"):\n"
		+ "• LMB on a rank bets WIN (2nd card of turn, 1:1).\n"
		+ "• RMB or [C] Copper bets LOSE on the bank card (1st card, 1:1).\n"
		+ "• Split (both cards same rank): the house takes half the stake.\n"
		+ "• Casekeeper beads (●): 1 card left (CASE) means 0% split risk!\n"
		+ "• Final 3 cards: call the exact 1st & 2nd order for 4:1 (cat-hop 2:1)."
	)
	if not _last_snapshot.is_empty():
		apply_state(_last_snapshot)


func _build_ui() -> void:
	_root_ctrl = Control.new()
	_root_ctrl.name = "FaroUiRoot"
	_root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root_ctrl)

	var stats := _header_bar(Vector2(0.04, 0.025), Vector2(0.42, 0.076))
	var actions := _header_bar(Vector2(0.56, 0.025), Vector2(0.96, 0.076))
	_wallet_lbl = _make_label("", MONO_FONT, 11, PeriodUIStyle.INK_CREAM)
	_bank_lbl = _make_label("", MONO_FONT, 11, PeriodUIStyle.BRASS)
	_box_lbl = _make_label("", MONO_FONT, 11, PeriodUIStyle.INK_WARM)
	_mode_btn = _make_button(func() -> void:
		var next := FaroGameEngine.MODE_FULL_SHOE \
			if int(_last_snapshot.get("mode", 0)) == FaroGameEngine.MODE_SHORT_SHOE \
			else FaroGameEngine.MODE_SHORT_SHOE
		new_deal_requested.emit(next), false)
	_rules_btn = _make_button(func() -> void:
		_rules_panel.visible = not _rules_panel.visible, false)
	_tutorial_btn = _make_button(func() -> void:
		if _tutorial_step > 0:
			tutorial_skipped.emit()
		else:
			tutorial_requested.emit(), false)
	_exit_btn = _make_button(func() -> void:
		close_requested.emit(), false)
	for w in [_wallet_lbl, _bank_lbl, _box_lbl]:
		stats.add_child(w)
	actions.alignment = BoxContainer.ALIGNMENT_END
	for btn: Button in [_mode_btn, _rules_btn, _tutorial_btn, _exit_btn]:
		btn.add_theme_font_size_override("font_size", 11)
		actions.add_child(btn)

	_board_panel = _make_panel(Vector2(0.04, 0.47), Vector2(0.96, 0.965), BAIZE_BG, MAHOGANY_BORDER, 4)
	_root_ctrl.add_child(_board_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	_board_panel.add_child(col)

	var dealer_row := HBoxContainer.new()
	dealer_row.add_theme_constant_override("separation", 12)
	col.add_child(dealer_row)
	var quote_box := VBoxContainer.new()
	quote_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quote_box.add_theme_constant_override("separation", 4)
	dealer_row.add_child(quote_box)
	_ruby_line_lbl = _make_label("", PAPER_FONT, 15, PeriodUIStyle.INK_CREAM)
	_ruby_line_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quote_box.add_child(_ruby_line_lbl)
	_outcome_lbl = _make_label("", MONO_FONT, 13, PeriodUIStyle.BRASS)
	_outcome_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quote_box.add_child(_outcome_lbl)

	var cards_box := HBoxContainer.new()
	cards_box.add_theme_constant_override("separation", 8)
	dealer_row.add_child(cards_box)
	_soda_lbl = _make_card_slot(cards_box, Color("272018"), PeriodUIStyle.INK_MUTED, PeriodUIStyle.BRASS_DIM)
	_losing_lbl = _make_card_slot(cards_box, CARD_PAPER, Color("6e211e"), Color("9e4e39"))
	_winning_lbl = _make_card_slot(cards_box, CARD_PAPER, Color("29483b"), Color("678253"))

	_side_panel = PanelContainer.new()
	var side_sb := StyleBoxFlat.new()
	side_sb.bg_color = Color(0.145, 0.115, 0.082, 0.88)
	side_sb.border_color = PeriodUIStyle.BRASS_DIM
	side_sb.set_border_width_all(1)
	side_sb.set_corner_radius_all(3)
	side_sb.content_margin_left = 10.0
	side_sb.content_margin_right = 10.0
	side_sb.content_margin_top = 4.0
	side_sb.content_margin_bottom = 4.0
	_side_panel.add_theme_stylebox_override("panel", side_sb)
	_side_bar = HBoxContainer.new()
	_side_bar.add_theme_constant_override("separation", 8)
	_side_lbl = _make_label("", PAPER_FONT, 13, PeriodUIStyle.INK_WARM)
	_side_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_side_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_side_accept_btn = _make_button(func() -> void: side_wager_accepted.emit(), true)
	_side_decline_btn = _make_button(func() -> void: side_wager_declined.emit(), false)
	for w in [_side_lbl, _side_accept_btn, _side_decline_btn]:
		_side_bar.add_child(w)
	_side_panel.add_child(_side_bar)
	col.add_child(_side_panel)

	_grid_box = _build_baize_grid()
	col.add_child(_grid_box)
	_finale_box = _build_finale_box()
	col.add_child(_finale_box)
	_bottom_bar = _build_bottom_bar()
	col.add_child(_bottom_bar)

	_rules_panel = _make_panel(Vector2(0.18, 0.14), Vector2(0.82, 0.44), PeriodUIStyle.LEDGER_BG)
	_rules_panel.visible = false
	_rules_body = _make_label("", PAPER_FONT, 16, PeriodUIStyle.INK_CREAM)
	_rules_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rules_panel.add_child(_rules_body)
	_root_ctrl.add_child(_rules_panel)
	_box_hotspot = BoxHotspot.new()
	_box_hotspot.pressed.connect(trigger_dealing_box_click)
	_root_ctrl.add_child(_box_hotspot)


func _header_bar(top_left: Vector2, bottom_right: Vector2) -> HBoxContainer:
	var panel := _make_panel(top_left, bottom_right, Color("261c13"), Color("8a653b"))
	var style := panel.get_theme_stylebox("panel") as StyleBoxFlat
	style.content_margin_left = 6.0
	style.content_margin_right = 6.0
	style.content_margin_top = 2.0
	style.content_margin_bottom = 2.0
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	panel.add_child(row)
	_root_ctrl.add_child(panel)
	return row


func _build_baize_grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 7
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 5)
	for rank in range(1, 14):
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(72, 48)
		PeriodUIStyle.style_menu_button(btn, false)
		var card_bg := StyleBoxFlat.new()
		card_bg.bg_color = CARD_PAPER
		card_bg.border_color = PeriodUIStyle.BRASS_DIM
		card_bg.set_border_width_all(2)
		card_bg.set_corner_radius_all(4)
		btn.add_theme_stylebox_override("normal", card_bg)
		btn.gui_input.connect(_on_spot_gui_input.bind(rank))

		var vb := VBoxContainer.new()
		vb.set_anchors_preset(Control.PRESET_FULL_RECT)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		var rank_lbl := _make_label("", PAPER_FONT, 17, INK_CHARCOAL)
		rank_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var beads_lbl := _make_label("", MONO_FONT, 11, PeriodUIStyle.BRASS)
		beads_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var bet_lbl := _make_label("", MONO_FONT, 11, INK_CRIMSON)
		bet_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var chips := HBoxContainer.new()
		chips.alignment = BoxContainer.ALIGNMENT_CENTER
		chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var token := PanelContainer.new()
		token.custom_minimum_size = Vector2(15, 15)
		token.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var copper := StyleBoxFlat.new()
		copper.bg_color = Color("af6f3f")
		copper.border_color = Color("744227")
		copper.set_border_width_all(1)
		copper.set_corner_radius_all(8)
		token.add_theme_stylebox_override("panel", copper)
		var initial := _make_label("", PAPER_FONT, 11, Color("2e170f"))
		initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		initial.mouse_filter = Control.MOUSE_FILTER_IGNORE
		token.add_child(initial)
		chips.add_child(rank_lbl)
		chips.add_child(bet_lbl)
		chips.add_child(token)
		for l in [rank_lbl, beads_lbl, bet_lbl]:
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(chips)
		vb.add_child(beads_lbl)
		btn.add_child(vb)
		_spot_buttons[rank] = btn
		_spot_meta[rank] = {"rank": rank_lbl, "beads": beads_lbl, "bet": bet_lbl, "bg": card_bg,
			"copper": token, "initial": initial}
		btn.add_theme_stylebox_override("disabled", card_bg)
		var hover := card_bg.duplicate() as StyleBoxFlat
		hover.bg_color = CARD_PAPER.lightened(0.10)
		btn.add_theme_stylebox_override("hover", hover)
		btn.add_theme_stylebox_override("pressed", hover)
		Visuals.add_spot_overlays(btn, _spot_meta[rank])
		grid.add_child(btn)

	var legend_panel := PanelContainer.new()
	legend_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	legend_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	legend_panel.custom_minimum_size = Vector2(72, 48)
	legend_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var leg_sb := StyleBoxFlat.new()
	leg_sb.bg_color = Color(0.068, 0.118, 0.090, 0.85)
	leg_sb.border_color = PeriodUIStyle.BRASS_DIM
	leg_sb.set_border_width_all(1)
	leg_sb.set_corner_radius_all(4)
	leg_sb.content_margin_left = 6.0
	leg_sb.content_margin_right = 6.0
	leg_sb.content_margin_top = 4.0
	leg_sb.content_margin_bottom = 4.0
	legend_panel.add_theme_stylebox_override("panel", leg_sb)
	_legend_lbl = _make_label("", MONO_FONT, 10, PeriodUIStyle.INK_WARM)
	_legend_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_legend_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_legend_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_legend_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_legend_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_legend_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	legend_panel.add_child(_legend_lbl)
	grid.add_child(legend_panel)
	return grid


func _build_finale_box() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.visible = false
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 6)
	_finale_info_lbl = _make_label("", PAPER_FONT, 17, PeriodUIStyle.INK_CREAM)
	box.add_child(_finale_info_lbl)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for i in 3:
		var pick := _make_button(func() -> void: _on_finale_pick(_fin_edit_slot, i), false)
		pick.custom_minimum_size = Vector2(68, 66)
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick.add_theme_font_size_override("font_size", 21)
		_set_finale_finish(pick, CARD_PAPER, PeriodUIStyle.BRASS_DIM, INK_CHARCOAL)
		_fin_candidates.append(pick)
		row.add_child(pick)
	var gap := Control.new()
	gap.custom_minimum_size.x = 12.0
	row.add_child(gap)
	for slot in 2:
		var target := _make_button(func() -> void:
			_fin_edit_slot = slot
			_refresh_finale_buttons(), false)
		target.custom_minimum_size = Vector2(140, 66)
		target.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_fin_slots.append(target)
		row.add_child(target)
		_finale_pulse.append(Visuals.pulse_panel(target))
	box.add_child(row)
	var act := HBoxContainer.new()
	act.add_theme_constant_override("separation", 10)
	_fin_stake_btn = _make_button(func() -> void:
		_fin_stake = 25 if _fin_stake == 10 else 10
		_refresh_finale_buttons(), false)
	_fin_submit_btn = _make_button(func() -> void: _submit_finale(true), true)
	_fin_submit_pulse = Visuals.pulse_panel(_fin_submit_btn)
	_fin_skip_btn = _make_button(func() -> void: _submit_finale(false), false)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for w in [_fin_stake_btn, spacer, _fin_skip_btn, _fin_submit_btn]:
		act.add_child(w)
	box.add_child(act)
	return box


func _set_finale_finish(button: Button, paper: Color, edge: Color, ink: Color) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = paper
	style.border_color = edge
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	button.add_theme_stylebox_override("normal", style)
	var hover := style.duplicate() as StyleBoxFlat
	hover.bg_color = paper.lightened(0.11)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_stylebox_override("disabled", style)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		button.add_theme_color_override(state, ink if state != "font_disabled_color" else ink.lightened(0.5))


func _build_bottom_bar() -> HBoxContainer:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	for idx_i in 3:
		var chip: int = FaroGameEngine.CHIP_VALUES[idx_i]
		var btn := _make_button(func() -> void: _select_chip(chip), false)
		btn.text = "[%d] %d¢" % [idx_i + 1, chip]
		_chip_btns[chip] = btn
		bar.add_child(btn)
	_copper_btn = _make_button(func() -> void:
		copper_mode = not copper_mode
		_refresh_bottom_controls(), false)
	_repeat_btn = _make_button(func() -> void: bets_repeated.emit(), false)
	_clear_btn = _make_button(func() -> void: bets_cleared.emit(), false)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deal_btn = _make_button(_activate_deal, true)
	_deal_pulse = Visuals.pulse_panel(_deal_btn)
	for w in [_copper_btn, _repeat_btn, _clear_btn, sp, _deal_btn]:
		bar.add_child(w)
	return bar


func _activate_deal() -> void:
	if bool(_last_snapshot.get("deal_finished", false)):
		if _tutorial_step > 0:
			tutorial_skipped.emit()
		else:
			new_deal_requested.emit(int(_last_snapshot.get("mode", 0)))
	elif _tutorial_resolved:
		tutorial_advanced.emit()
	else:
		deal_requested.emit()


func _on_spot_gui_input(event: InputEvent, rank: int) -> void:
	if _reveal_busy or _rules_panel.visible or (_spot_buttons[rank] as Button).disabled \
			or not (event is InputEventMouseButton) or not event.pressed:
		return
	var mb := event as InputEventMouseButton
	if mb.button_index == MOUSE_BUTTON_MIDDLE or (mb.button_index == MOUSE_BUTTON_LEFT and mb.shift_pressed):
		if _tutorial_step == 0 and (_last_snapshot.get("bets", {}) as Dictionary).has(rank):
			bet_removed.emit(rank)
	elif mb.button_index == MOUSE_BUTTON_LEFT:
		bet_placed.emit(rank, selected_chip_cents, copper_mode)
	elif mb.button_index == MOUSE_BUTTON_RIGHT and (_tutorial_step == 0 or _tutorial_step == 2):
		copper_toggled.emit(rank)


func _select_chip(chip: int) -> void:
	if _tutorial_step > 0 and chip != 5:
		return
	selected_chip_cents = chip
	_refresh_bottom_controls()


func _refresh_spot(rank: int, count: int, bet: Variant, locked: bool, gold: bool) -> void:
	var btn := _spot_buttons[rank] as Button
	var meta := _spot_meta[rank] as Dictionary
	var rank_lbl := meta["rank"] as Label
	var beads_lbl := meta["beads"] as Label
	var bet_lbl := meta["bet"] as Label
	var bg := meta["bg"] as StyleBoxFlat
	var token := meta["copper"] as PanelContainer
	btn.disabled = locked or count <= 0
	var tag := ""
	if count == 0:
		tag = GameLocale.pick(" ВЫШЛА", " OUT")
		bg.bg_color = Color(0.24, 0.22, 0.19, 0.45)
	elif gold:
		tag = GameLocale.pick(" ПОСЛ.", " CASE")
		bg.bg_color = Color(0.95, 0.87, 0.65, 1.0)
	else:
		bg.bg_color = CARD_PAPER
	rank_lbl.text = "%s ♠" % _rank_name(rank)
	rank_lbl.add_theme_color_override("font_color", INK_CHARCOAL if count > 0 else PeriodUIStyle.INK_MUTED)
	var beads := "●".repeat(count) + "○".repeat(4 - count) + tag
	beads_lbl.text = beads
	beads_lbl.add_theme_color_override(
		"font_color", Color("784b1a") if gold else Color("624f3a")
	)
	token.visible = false
	if bet is Dictionary:
		var cop := bool(bet.get("copper", false))
		var coin_mark := "↶" if bet.get("returned", false) else "●"
		bet_lbl.text = "%s %d¢" % [coin_mark, int(bet.get("amount", 0))]
		token.visible = cop
		(meta["initial"] as Label).text = GameLocale.pick("К", "C")
		bet_lbl.add_theme_color_override("font_color", COPPER_TINT if cop else INK_CRIMSON)
		bg.border_color = PeriodUIStyle.BRASS if bet.get("returned", false) else (COPPER_TINT if cop else INK_CRIMSON)
	else:
		bet_lbl.text = ""
		bg.border_color = PeriodUIStyle.BRASS if gold else PeriodUIStyle.BRASS_DIM


func _refresh_bottom_controls(no_bets: bool = false) -> void:
	for chip: int in _chip_btns:
		var btn := _chip_btns[chip] as Button
		PeriodUIStyle.style_tab_button(btn, chip == selected_chip_cents)
	_copper_btn.text = GameLocale.pick("[C] Коппер: ", "[C] Copper: ") \
		+ (GameLocale.pick("ВКЛ", "ON") if copper_mode else GameLocale.pick("ВЫКЛ", "OFF"))
	PeriodUIStyle.style_tab_button(_copper_btn, copper_mode)
	_clear_btn.disabled = no_bets or _reveal_busy
	_repeat_btn.disabled = _last_snapshot.get("can_repeat", false) == false or _reveal_busy


func _refresh_finale(finale: Dictionary) -> void:
	var ranks_raw: Array = finale.get("ranks", [])
	_fin_ranks.clear()
	for r in ranks_raw:
		_fin_ranks.append(int(r))
	_fin_ranks.sort()
	if _fin_ranks.size() < 3:
		return
	var mult := int(finale.get("multiplier", 4))
	_finale_info_lbl.text = GameLocale.pick(
		"ФИНАЛ · Разложи первую и вторую карту · %d к 1",
		"CALL THE TURN · Place the first and second card · %d to 1"
	) % mult
	_fin_stake = 5 if _tutorial_step > 0 else maxi(10, _fin_stake)
	_refresh_finale_buttons()


func _refresh_finale_buttons() -> void:
	if _fin_ranks.size() < 3:
		return
	var other := _fin_second_rank if _fin_edit_slot == 0 else _fin_first_rank
	for i in 3:
		var rank := _fin_ranks[i]
		_fin_candidates[i].text = "%s\n♠" % _rank_name(rank)
		_fin_candidates[i].disabled = rank == other and _fin_ranks.count(rank) == 1
	var bank_card := "%s ♠" % _rank_name(_fin_first_rank) if _fin_first_rank > 0 else "—"
	var player_card := "%s ♠" % _rank_name(_fin_second_rank) if _fin_second_rank > 0 else "—"
	if _tutorial_step == 4:
		_finale_info_lbl.text = GameLocale.pick("Порядок выбран · Назови финал · 4 к 1",
			"Order set · Call the turn · 4 to 1") if _fin_first_rank > 0 and _fin_second_rank > 0 \
			else Copy.finale_cue(_fin_edit_slot)
	_fin_slots[0].text = GameLocale.pick("1-я · БАНК\n%s", "1st · BANK\n%s") % bank_card
	_fin_slots[1].text = GameLocale.pick("2-я · ИГРОК\n%s", "2nd · PLAYER\n%s") % player_card
	_set_finale_finish(_fin_slots[0], Color("46261f"), PeriodUIStyle.BRASS if _fin_edit_slot == 0 else Color("9e4e39"),
		PeriodUIStyle.INK_CREAM)
	_set_finale_finish(_fin_slots[1], Color("243c2d"), PeriodUIStyle.BRASS if _fin_edit_slot == 1 else Color("678253"),
		PeriodUIStyle.INK_CREAM)
	_fin_stake_btn.text = GameLocale.pick("Ставка: %d¢", "Stake: %d¢") % _fin_stake
	var wallet := int(_last_snapshot.get("wallet_cents", 0))
	var picked := _fin_first_rank > 0 and _fin_second_rank > 0
	var valid_pair := _fin_first_rank != _fin_second_rank or _fin_ranks.count(_fin_first_rank) > 1
	_fin_submit_btn.disabled = _reveal_busy or not picked or not valid_pair \
		or (_tutorial_step == 0 and wallet < _fin_stake)


func _on_finale_pick(slot: int, idx: int) -> void:
	if idx < 0 or idx >= _fin_ranks.size():
		return
	if slot == 0:
		_fin_first_rank = _fin_ranks[idx]
		_fin_edit_slot = 1
	else:
		_fin_second_rank = _fin_ranks[idx]
		_fin_edit_slot = 0 if _fin_first_rank <= 0 else 1
	_refresh_finale_buttons()


func _submit_finale(wager: bool) -> void:
	if not _finale_box.visible or _fin_ranks.size() < 3 or (wager and _fin_submit_btn.disabled):
		return
	var stake := _fin_stake if wager else 0
	call_turn_submitted.emit(_fin_first_rank, _fin_second_rank, stake)


func _make_panel(
		a_min: Vector2, a_max: Vector2, bg: Color, border := PeriodUIStyle.BRASS_DIM, bw := 1
) -> PanelContainer:
	var p := PanelContainer.new()
	p.anchor_left = a_min.x
	p.anchor_top = a_min.y
	p.anchor_right = a_max.x
	p.anchor_bottom = a_max.y
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	p.add_theme_stylebox_override("panel", sb)
	return p


func _make_card_slot(parent: Node, bg: Color, fg: Color, border: Color) -> Label:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(112, 43)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 6.0
	sb.content_margin_right = 6.0
	p.add_theme_stylebox_override("panel", sb)
	var lbl := _make_label("", PAPER_FONT, 13, fg)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(lbl)
	parent.add_child(p)
	return lbl


func _make_label(txt: String, font: Font, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _make_button(cb: Callable, primary: bool) -> Button:
	var b := Button.new()
	b.add_theme_font_override("font", PAPER_FONT)
	b.add_theme_font_size_override("font_size", 13)
	PeriodUIStyle.style_menu_button(b, primary)
	b.pressed.connect(cb)
	return b


func _rank_name(rank: int) -> String:
	match rank:
		1:
			return GameLocale.pick("Т", "A")
		11:
			return GameLocale.pick("В", "J")
		12:
			return GameLocale.pick("Д", "Q")
		13:
			return GameLocale.pick("К", "K")
		_:
			return str(rank)


func _format_card(card: Dictionary) -> String:
	if card.is_empty():
		return "[ — ]"
	var suits := ["♠", "♥", "♦", "♣"]
	var s_idx := clampi(int(card.get("suit", 0)), 0, 3)
	return "%s%s" % [_rank_name(int(card.get("rank", 1))), suits[s_idx]]
