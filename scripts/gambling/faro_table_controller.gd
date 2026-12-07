class_name FaroTableController
extends Node
## Manages 3D saloon Faro table props, camera framing, Ruby reactions & wallet sync.

signal table_opened
signal table_closed

const Copy := preload("res://scripts/gambling/faro_table_copy.gd")
const SpotVisuals := preload("res://scripts/gambling/faro_spot_visuals.gd")
const SFX_SLIDE := preload("res://audio/sfx/foley/sheet_slide.wav")
const SFX_CARD := preload("res://audio/sfx/foley/paper_turn.wav")
const SFX_BEAD := preload("res://audio/sfx/foley/clock_tick.wav")
const SFX_CHIP := preload("res://audio/sfx/foley/key_click.wav")
const SFX_WIN := preload("res://audio/sfx/foley/cup_clink.wav")
const TABLE_MODEL := preload("res://assets/models/town/faro_table_1890.glb")
const CARD_ATLAS := preload("res://assets/textures/town_v2/print/faro_card_faces.png")

const TABLE_CENTER := Vector3(-3.57, 0.815, 1.56)
const CAM_GOAL_GLOBAL := Vector3(-3.48, 1.48, -0.13)
const CAM_LOOK_GLOBAL := Vector3(-3.57, 0.64, 1.56)
const TABLE_FOV := 82.5
const BOX_MOUTH := Vector3(-0.57, 0.072, 0.198)
const DEAL_SPOTS := [Vector3(0.12, 0.008, 0.282), Vector3(-0.16, 0.008, 0.282)]

var engine := FaroGameEngine.new()
var ui: FaroTableUi
var interactable: Interactable

var _saloon: Node3D
var _player: PlayerController
var _ruby: PSXNpcActor
var _is_open: bool = false
var _deal_finished: bool = false
var _daily_house_paid_cents: int = 0
var _last_turn_result: Dictionary = {}
var _riding_ranks: Array[int] = []
var _show_spot_feedback := false
var _ruby_line_ru: String = ""
var _ruby_line_en: String = ""
var _status_ru: String = ""
var _status_en: String = ""
var _saved_player_pos: Vector3
var _saved_player_yaw: float = 0.0
var _saved_head_pitch: float = 0.0
var _saved_head_height: float = 0.0
var _saved_cam_fov: float = 65.0
var _cam_tween: Tween = null
var _beads_mm: MultiMeshInstance3D
var _chips_mm: MultiMeshInstance3D
var _audio: AudioStreamPlayer
var _dealt_cards: Array[MeshInstance3D] = []
var _card_tween: Tween
var _cash_engine: FaroGameEngine
var _cash_state: Dictionary = {}
var _tutorial_step := 0
var _tutorial_resolved := false
var _tutorial_rank := 0
var _tutorial_example_rank := 0


func configure(saloon: Node3D, player: PlayerController, ruby: PSXNpcActor) -> void:
	_saloon = saloon
	_player = player
	_ruby = ruby
	_audio = AudioStreamPlayer.new()
	_audio.name = "FaroFoley"
	_audio.bus = &"Foley" if AudioServer.get_bus_index(&"Foley") >= 0 else &"Master"
	add_child(_audio)

	ui = FaroTableUi.new()
	ui.name = "FaroTableUi"
	saloon.add_child(ui)
	ui.bet_placed.connect(_on_bet_placed)
	ui.bet_removed.connect(_on_bet_removed)
	ui.copper_toggled.connect(_on_copper_toggled)
	ui.bets_cleared.connect(_on_bets_cleared)
	ui.bets_repeated.connect(_on_bets_repeated)
	ui.deal_requested.connect(_on_deal_requested)
	ui.new_deal_requested.connect(_on_new_deal_requested)
	ui.side_wager_accepted.connect(_on_side_wager_accepted)
	ui.side_wager_declined.connect(_on_side_wager_declined)
	ui.call_turn_submitted.connect(_on_call_turn_submitted)
	ui.tutorial_requested.connect(_start_tutorial)
	ui.tutorial_skipped.connect(_exit_tutorial)
	ui.tutorial_advanced.connect(_advance_tutorial)
	ui.close_requested.connect(close_table)

	_mount_3d_table_props(saloon)
	_mount_interactable(saloon)
	_reset_cash_deal(FaroGameEngine.MODE_SHORT_SHOE, -1)


func _process(_delta: float) -> void:
	if _is_open and DisplayServer.get_name() != "headless" and is_instance_valid(_player):
		ui.position_dealing_box(SpotVisuals.project_box(_player.camera, TABLE_CENTER + BOX_MOUTH))


func is_open() -> bool:
	return _is_open


func get_remaining_bank_cents() -> int:
	return maxi(0, FaroGameEngine.DAILY_BANK_CAP_CENTS - _daily_house_paid_cents)


func open_table() -> void:
	if _is_open or _player == null:
		return
	_is_open = true
	_player.set_movement_locked(true)
	var ic := _player.get_node_or_null("InteractionController") as InteractionController
	if ic != null:
		ic.is_ui_blocked = true
		ic.refresh_prompt()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_frame_camera(true)
	if is_instance_valid(_ruby) and _player.camera != null:
		_ruby.set_look_target_override(CAM_GOAL_GLOBAL)
		_ruby.play_cue(&"talk_nod")
	_learn_knowledge(&"played_ruby_faro")
	if engine.mode != FaroGameEngine.MODE_TUTORIAL:
		_set_ruby_line("«Садись, ключник. Клади фишку на карту или ставь против неё медным коппером».",
			"Take the stool, tapper. Back a card or lay a copper against it.")
	ui.open_ui()
	_sync_ui()
	table_opened.emit()


func close_table() -> void:
	if not _is_open:
		return
	var refund := engine.clear_bets()
	_riding_ranks.clear()
	if engine.mode == FaroGameEngine.MODE_TUTORIAL:
		refund = _cash_engine.clear_bets()
		(_cash_state["riding"] as Array).clear()
		_restore_cash_deal()
	if refund > 0:
		_adjust_wallet(refund)
	_update_3d_table()
	_is_open = false
	ui.close_ui()
	_frame_camera(false)
	if is_instance_valid(_ruby):
		_ruby.clear_look_target_override()
	if _player != null:
		_player.set_movement_locked(false)
		var ic := _player.get_node_or_null("InteractionController") as InteractionController
		if ic != null:
			ic.is_ui_blocked = false
			ic.refresh_prompt()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	table_closed.emit()


func refresh_locale() -> void:
	if interactable != null:
		interactable.prompt_text = GameLocale.pick("Сесть за стол Фаро", "Sit at the Faro Table")
	if ui != null:
		ui.refresh_locale()
		if _is_open:
			_sync_ui()


func _start_deal(deal_mode: int, seed_value: int) -> void:
	if engine.mode == FaroGameEngine.MODE_TUTORIAL:
		_restore_cash_deal()
	_reset_cash_deal(deal_mode, seed_value)


func _reset_cash_deal(deal_mode: int, seed_value: int) -> void:
	var refund := engine.clear_bets()
	if refund > 0:
		_adjust_wallet(refund)
	_riding_ranks.clear()
	engine.start_new_deal(deal_mode, seed_value)
	_deal_finished = false
	_last_turn_result = {}
	_clear_cards()
	_set_status("Клади ставку на зелёное сукно.", "Lay your chips on the green baize.")
	_update_3d_table()
	_sync_ui()


func _on_bet_placed(rank: int, chip_cents: int, copper: bool) -> void:
	_show_spot_feedback = false
	if engine.mode == FaroGameEngine.MODE_TUTORIAL:
		_place_tutorial_bet(rank, chip_cents, copper)
		return
	if _deal_finished or get_remaining_bank_cents() <= 0:
		_set_status("Банк Руби на сегодня закрыт.", "Ruby's bank is tapped out today.")
		_sync_ui()
		return
	var res := engine.place_bet(rank, chip_cents, copper, _wallet())
	if bool(res["ok"]):
		_adjust_wallet(-int(res["delta_cents"]))
		_play_foley(SFX_CHIP, -14.0)
		_set_status("", "")
	else:
		var pair := _reason_pair(StringName(res["reason"]))
		_set_status(pair[0], pair[1])
	_update_3d_table()
	_sync_ui()


func _on_copper_toggled(rank: int) -> void:
	_show_spot_feedback = false
	if engine.mode == FaroGameEngine.MODE_TUTORIAL:
		_place_tutorial_bet(rank, 5, true)
		return
	if _deal_finished:
		return
	if engine.bets.has(rank):
		engine.toggle_copper(rank)
		_play_foley(SFX_CHIP, -16.0)
	else:
		_on_bet_placed(rank, ui.selected_chip_cents, true)
		return
	_update_3d_table()
	_sync_ui()


func _on_bet_removed(rank: int) -> void:
	if not _is_open or engine.mode == FaroGameEngine.MODE_TUTORIAL or ui.is_revealing():
		return
	var refund := engine.remove_bet(rank)
	if refund == 0:
		return
	_riding_ranks.erase(rank)
	_show_spot_feedback = false
	_adjust_wallet(refund)
	_play_foley(SFX_CHIP, -16.0)
	_update_3d_table()
	_sync_ui()


func _on_bets_cleared() -> void:
	if engine.mode == FaroGameEngine.MODE_TUTORIAL:
		return
	var refund := engine.clear_bets()
	_riding_ranks.clear()
	_show_spot_feedback = false
	if refund > 0:
		_adjust_wallet(refund)
		_play_foley(SFX_CHIP, -16.0)
	_update_3d_table()
	_sync_ui()


func _on_bets_repeated() -> void:
	if engine.mode == FaroGameEngine.MODE_TUTORIAL or _deal_finished or get_remaining_bank_cents() <= 0:
		return
	var refund := engine.clear_bets()
	if refund > 0:
		_adjust_wallet(refund)
	_riding_ranks.clear()
	_show_spot_feedback = false
	var rep := engine.repeat_previous_bets(_wallet())
	if bool(rep["ok"]):
		_adjust_wallet(-int(rep["spent_cents"]))
		_play_foley(SFX_CHIP, -14.0)
	_update_3d_table()
	_sync_ui()


func _on_side_wager_accepted() -> void:
	if engine.mode == FaroGameEngine.MODE_TUTORIAL or _deal_finished or get_remaining_bank_cents() <= 0:
		return
	var spent := engine.accept_side_wager(_wallet())
	if spent > 0:
		_adjust_wallet(-spent)
		_play_foley(SFX_CHIP, -12.0)
	_sync_ui()


func _on_side_wager_declined() -> void:
	engine.decline_side_wager()
	_sync_ui()


func _on_deal_requested() -> void:
	if ui.is_revealing():
		return
	if engine.mode == FaroGameEngine.MODE_TUTORIAL:
		_deal_tutorial_pair()
		return
	if _deal_finished or engine.is_finale_ready():
		return
	var res := engine.resolve_turn()
	if not bool(res.get("ok", false)):
		return
	_last_turn_result = res
	var returned := int(res["total_returned_cents"])
	var net := int(res["net_cents"])
	if returned > 0:
		_adjust_wallet(returned)
	_daily_house_paid_cents = maxi(0, _daily_house_paid_cents + net)
	_restore_pushes(res["bet_outcomes"])
	if get_remaining_bank_cents() <= 0:
		_learn_knowledge(&"broke_ruby_bank")
	_present_cards(res)
	if net > 0:
		_play_foley(SFX_WIN, -13.0)
	else:
		_play_foley(SFX_BEAD, -16.0)
	_apply_turn_reaction(net, bool(res["is_split"]))
	_update_3d_table()
	_sync_ui()


func _restore_pushes(outcomes: Array) -> void:
	_riding_ranks.clear()
	if _deal_finished or engine.is_finale_ready() or get_remaining_bank_cents() <= 0:
		return
	for outcome: Dictionary in outcomes:
		var rank := int(outcome["rank"])
		var amt := int(outcome["amount"])
		if outcome["status"] != &"push" or engine.is_dead_card(rank) or _wallet() < amt:
			continue
		if engine.restore_riding_bet(rank, amt, bool(outcome["copper"]), _wallet())["ok"]:
			_adjust_wallet(-amt)
			_riding_ranks.append(rank)


func _on_new_deal_requested(deal_mode: int) -> void:
	_play_foley(SFX_SLIDE, -12.0)
	_start_deal(deal_mode, -1)


func _on_call_turn_submitted(first_rank: int, second_rank: int, stake_cents: int) -> void:
	if not engine.is_finale_ready():
		return
	if engine.mode == FaroGameEngine.MODE_TUTORIAL:
		_finish_tutorial(first_rank, second_rank, stake_cents)
		return
	if stake_cents > 0 and not _valid_finale_order(first_rank, second_rank):
		return
	if stake_cents > 0 and _wallet() >= stake_cents and get_remaining_bank_cents() > 0:
		_adjust_wallet(-stake_cents)
	else:
		stake_cents = 0
	var res := engine.resolve_call_the_turn(first_rank, second_rank, stake_cents)
	if not bool(res.get("ok", false)):
		return
	_deal_finished = true
	var ret := int(res["returned_cents"])
	if ret > 0:
		_adjust_wallet(ret)
	var net := int(res["net_cents"])
	_daily_house_paid_cents = maxi(0, _daily_house_paid_cents + net)
	if get_remaining_bank_cents() <= 0:
		_learn_knowledge(&"broke_ruby_bank")
	_last_turn_result = {
		"ok": true,
		"losing_card": res["losing_card"],
		"winning_card": res["winning_card"],
		"is_split": false,
		"net_cents": net,
	}
	_present_cards(res)
	if bool(res["won"]):
		_play_foley(SFX_WIN, -10.0)
		_set_ruby_line(
			"«Ух! Считаешь быстрее некоторых шулеров из Денвера».",
			"\"Well played! You count faster than half the sharps off the Denver train.\""
		)
		_set_status("ФИНАЛ УГАДАН: +%d¢" % net, "CALL THE TURN WON: +%d¢" % net)
	elif stake_cents == 0:
		_play_foley(SFX_CARD, -12.0)
		_set_status(
			"Финал пропущен. Хок-карта закрыла коробку.",
			"Passed the finale. Hock closes the box."
		)
	else:
		_play_foley(SFX_CARD, -12.0)
		_set_ruby_line(
			"«Порядок в коробке коварен. Хочешь свежий шуз?»",
			"\"The box keeps its own order. Ready for a fresh deal?\""
		)
		_set_status("ФИНАЛ МИМО: -%d¢" % stake_cents, "FINALE MISSED: -%d¢" % stake_cents)
	_update_3d_table()
	_sync_ui()


func _valid_finale_order(first: int, second: int) -> bool:
	var counts: Dictionary = engine.get_finale_info().get("counts", {})
	return counts.has(first) and int(counts.get(second, 0)) > int(first == second)


func _start_tutorial() -> void:
	if engine.mode == FaroGameEngine.MODE_TUTORIAL:
		return
	_cash_engine = engine
	_cash_state = {"finished": _deal_finished, "result": _last_turn_result,
		"riding": _riding_ranks.duplicate(), "feedback": _show_spot_feedback,
		"ruby_ru": _ruby_line_ru, "ruby_en": _ruby_line_en, "status_ru": _status_ru, "status_en": _status_en}
	_riding_ranks.clear()
	engine = FaroGameEngine.new()
	engine.start_tutorial_deal()
	_tutorial_step = 1
	_tutorial_rank = 0
	_tutorial_resolved = false
	_deal_finished = false
	_last_turn_result = {}
	_clear_cards()
	_set_tutorial_prompt()
	_update_3d_table()
	_sync_ui()


func _restore_cash_deal() -> void:
	engine = _cash_engine
	_cash_engine = null
	_deal_finished = bool(_cash_state["finished"])
	_last_turn_result = _cash_state["result"]
	_riding_ranks.assign(_cash_state["riding"])
	_show_spot_feedback = bool(_cash_state["feedback"])
	_set_ruby_line(_cash_state["ruby_ru"], _cash_state["ruby_en"])
	_set_status(_cash_state["status_ru"], _cash_state["status_en"])
	_cash_state.clear()
	_tutorial_step = 0
	_tutorial_rank = 0
	_tutorial_example_rank = 0
	_tutorial_resolved = false
	_clear_cards()
	if not _last_turn_result.is_empty():
		for i in _dealt_cards.size():
			_set_3d_card(i, _last_turn_result["losing_card" if i == 0 else "winning_card"])
			_dealt_cards[i].position = TABLE_CENTER + DEAL_SPOTS[i]


func _exit_tutorial() -> void:
	if engine.mode != FaroGameEngine.MODE_TUTORIAL:
		return
	_learn_knowledge(&"faro_tutorial_done")
	_restore_cash_deal()
	_update_3d_table()
	_sync_ui()


func _set_tutorial_prompt() -> void:
	_set_status("", "")
	var line := Copy.tutorial_prompt(_tutorial_step)
	_set_ruby_line(line[0], line[1])


func _place_tutorial_bet(rank: int, chip: int, copper: bool) -> void:
	if _tutorial_resolved or _tutorial_step >= 4 or chip != 5 or engine.is_dead_card(rank):
		return
	if (_tutorial_step == 2) != copper or rank == _tutorial_example_rank \
			or (_tutorial_step == 3 and rank != _tutorial_rank):
		_set_status("Выбери ставку из подсказки Руби.", "Follow Ruby's cue for this wager.")
		_sync_ui()
		return
	engine.clear_bets()
	engine.place_bet(rank, 5, copper, 5)
	_play_foley(SFX_CHIP, -14.0)
	_set_status("", "")
	_update_3d_table()
	_sync_ui()


func _deal_tutorial_pair() -> void:
	if _tutorial_resolved or _tutorial_step >= 4 or engine.bets.is_empty():
		return
	var rank: int = engine.bets.keys()[0]
	var others: Array[int] = []
	for candidate in range(1, 14):
		if candidate != rank and candidate != _tutorial_example_rank and not engine.is_dead_card(candidate):
			others.append(candidate)
	if _tutorial_step == 2:
		engine.place_bet(_tutorial_example_rank, 5, false, 5)
		engine.set_tutorial_next_pair(rank, others[0])
	else:
		engine.set_tutorial_next_pair(others[0], rank)
	_last_turn_result = engine.resolve_turn()
	_tutorial_resolved = true
	match _tutorial_step:
		1:
			_set_status("Вторая карта совпала. Выигрыш 1 к 1.", "The second card matched. Paid 1 to 1.")
		2:
			_set_status("Коппер выиграл. Карта Руби не вышла: её фишка остаётся в игре.",
				"Copper wins. Ruby's rank missed both cards, so her chip stays in play.")
		3:
			_set_status("Одна бусина — второй такой карты в коробке нет. Сплит невозможен.",
				"One bead means there can't be a second card of that rank. No split.")
	_present_cards(_last_turn_result)
	_update_3d_table()
	_sync_ui()


func _advance_tutorial() -> void:
	if engine.mode != FaroGameEngine.MODE_TUTORIAL or not _tutorial_resolved or _tutorial_step >= 4:
		return
	_tutorial_step += 1
	_tutorial_resolved = false
	_last_turn_result = {}
	_tutorial_example_rank = 0
	if _tutorial_step == 2:
		for rank in range(13, 0, -1):
			if not engine.is_dead_card(rank):
				_tutorial_example_rank = rank
				break
	if _tutorial_step == 3:
		for rank in range(1, 14):
			if engine.is_case_card(rank):
				_tutorial_rank = rank
				break
	_set_tutorial_prompt()
	_clear_cards()
	_update_3d_table()
	_sync_ui()


func _finish_tutorial(first: int, second: int, stake: int) -> void:
	if _tutorial_step != 4 or (stake > 0 and not _valid_finale_order(first, second)):
		return
	var result := engine.resolve_call_the_turn(first, second, 5 if stake > 0 else 0)
	_last_turn_result = result
	_deal_finished = true
	_tutorial_resolved = true
	_learn_knowledge(&"faro_tutorial_done")
	_set_ruby_line("«Вот и весь расклад. Теперь можешь сыграть на деньги».",
		"That's the lay of it. We can play for coin now.")
	_set_status("Порядок угадан. Выигрыш 4 к 1." if result["won"] else "Руби вскрыла последние три карты.",
		"Right order. Paid 4 to 1." if result["won"] else "Ruby turned over the last three cards.")
	_present_cards(result)
	_update_3d_table()
	_sync_ui()


func _apply_turn_reaction(net: int, is_split: bool) -> void:
	if is_split:
		_set_status("СПЛИТ! (%+d¢)" % net, "SPLIT! (%+d¢)" % net)
		_set_ruby_line(
			"«Пополам, ключник. Парная карта кормит дом».",
			"\"Split pot, tapper. Two of a kind always pays the house.\""
		)
		if is_instance_valid(_ruby):
			_ruby.play_cue(&"react_tell")
	elif net > 0:
		_set_status("ВЫИГРЫШ: +%d¢" % net, "WON: +%d¢" % net)
		_set_ruby_line(
			"«Недурной глаз на бусины Кейскипера».",
			"\"Sharp eye on those Casekeeper beads.\""
		)
		if is_instance_valid(_ruby):
			_ruby.play_cue(&"talk_nod")
	elif net < 0:
		_set_status("ПРОИГРЫШ: %d¢" % net, "LOST: %d¢" % net)
		_set_ruby_line(
			"«Тигр кусается, когда забывают про медный коппер».",
			"\"The tiger bites when a man forgets to copper his bet.\""
		)
	else:
		if _riding_ranks.is_empty():
			_set_status("БЕЗ ПОПАДАНИЯ — ставки возвращены.", "NO HIT — stakes returned.")
		else:
			_set_status("БЕЗ ПОПАДАНИЯ — ставки остаются на сукне.", "NO HIT — stakes stay on the baize.")


func _set_ruby_line(ru: String, en: String) -> void:
	_ruby_line_ru = ru
	_ruby_line_en = en


func _set_status(ru: String, en: String) -> void:
	_status_ru = ru
	_status_en = en


func _reason_pair(reason: StringName) -> Array[String]:
	match reason:
		&"dead_card":
			return ["Все 4 карты этого номинала уже вышли.", "All 4 cards of that rank are out."]
		&"max_spots":
			return ["Максимум 3 активные карты за сдачу.", "Maximum 3 active spots per turn."]
		&"max_wager":
			return ["Лимит стола — 50¢ на сдачу.", "Table limit is 50¢ per turn."]
		&"no_funds":
			return ["Недостаточно монет в кошельке.", "Not enough coin in your purse."]
	return ["", ""]


func _sync_ui() -> void:
	if ui == null:
		return
	ui.apply_state({
		"wallet_cents": _wallet(),
		"bank_left_cents": get_remaining_bank_cents(),
		"cards_remaining": engine.cards_remaining(),
		"mode": engine.mode,
		"remaining_counts": engine.remaining_counts,
		"bets": engine.bets,
		"riding_ranks": _riding_ranks,
		"show_spot_feedback": _show_spot_feedback,
		"soda_card": engine.soda_card,
		"turn_result": _last_turn_result,
		"side_wager": engine.get_pending_side_wager(_wallet()),
		"finale_info": engine.get_finale_info(),
		"deal_finished": _deal_finished,
		"can_repeat": not engine.last_bets.is_empty(),
		"ruby_line": GameLocale.pick(_ruby_line_ru, _ruby_line_en),
		"status_text": GameLocale.pick(_status_ru, _status_en),
		"tutorial_step": _tutorial_step,
		"tutorial_rank": _tutorial_rank,
		"tutorial_example_rank": _tutorial_example_rank,
		"tutorial_resolved": _tutorial_resolved,
	})


func _mount_3d_table_props(saloon: Node3D) -> void:
	var table := TABLE_MODEL.instantiate() as Node3D
	table.name = "FaroTable1890"
	table.position = Vector3(TABLE_CENTER.x, 0.0, TABLE_CENTER.z)
	for mesh: MeshInstance3D in table.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var mat := mesh.mesh.surface_get_material(surface).duplicate() as StandardMaterial3D
			mat.vertex_color_use_as_albedo = true
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
			mesh.set_surface_override_material(surface, mat)
	saloon.add_child(table)
	var body := StaticBody3D.new()
	body.name = "FaroTableCollision"
	body.position = Vector3(TABLE_CENTER.x, 0.40, TABLE_CENTER.z)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.91, 0.80, 0.94)
	col.shape = box
	body.add_child(col)
	saloon.add_child(body)
	_mount_dealt_cards(saloon)

	var bead_mm := MultiMesh.new()
	bead_mm.transform_format = MultiMesh.TRANSFORM_3D
	var bead := SphereMesh.new()
	bead.radius = 0.010
	bead.height = 0.019
	bead.radial_segments = 6
	bead.rings = 2
	bead_mm.mesh = bead
	bead_mm.instance_count = 52
	_beads_mm = MultiMeshInstance3D.new()
	_beads_mm.name = "FaroCasekeeperBeads"
	_beads_mm.multimesh = bead_mm
	_beads_mm.material_override = _flat_mat(Color("e6d8b8"), 0.65, 0.0)
	saloon.add_child(_beads_mm)

	var chip_mm := MultiMesh.new()
	chip_mm.transform_format = MultiMesh.TRANSFORM_3D
	var c_cyl := CylinderMesh.new()
	c_cyl.top_radius = 0.020
	c_cyl.bottom_radius = 0.020
	c_cyl.height = 0.006
	c_cyl.radial_segments = 10
	chip_mm.mesh = c_cyl
	chip_mm.instance_count = 8
	_chips_mm = MultiMeshInstance3D.new()
	_chips_mm.name = "FaroTableChips"
	_chips_mm.multimesh = chip_mm
	_chips_mm.material_override = _flat_mat(Color("b68a4e"), 0.45, 0.60)
	saloon.add_child(_chips_mm)


func _mount_interactable(saloon: Node3D) -> void:
	interactable = Interactable.new()
	interactable.name = "FaroTableInteractable"
	interactable.collision_layer = 2
	interactable.collision_mask = 0
	interactable.position = Vector3(-3.45, 0.98, 1.56)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.48, 0.31, 0.60)
	col.shape = box
	interactable.add_child(col)
	saloon.add_child(interactable)
	interactable.interacted.connect(open_table)


func _update_3d_table() -> void:
	if _beads_mm != null and _beads_mm.multimesh != null:
		var idx := 0
		for rank in range(1, 14):
			var live := int(engine.remaining_counts[rank]) if rank < engine.remaining_counts.size() else 0
			var x := TABLE_CENTER.x + 0.277 + float(rank - 1) * 0.047
			for b in 4:
				var z_off := 0.245 + float(b) * 0.024 if b < live else 0.326 + float(b) * 0.019
				_beads_mm.multimesh.set_instance_transform(
					idx, Transform3D(Basis.IDENTITY, Vector3(x, TABLE_CENTER.y + 0.055, TABLE_CENTER.z + z_off))
				)
				idx += 1
	if _chips_mm != null and _chips_mm.multimesh != null:
		var ranks := engine.bets.keys()
		if _tutorial_example_rank > 0:
			ranks.append(_tutorial_example_rank)
		for i in 8:
			if i < ranks.size():
				var r := int(ranks[i]) - 1
				var col_idx := r % 7
				var row_idx := int(r / 7.0)
				var px := TABLE_CENTER.x + 0.65 - (52.5 + float(col_idx) * 67.0) * 1.22 / 512.0
				var pz := TABLE_CENTER.z + 0.16 - (74.5 + float(row_idx) * 100.0) * 0.59 / 256.0
				_chips_mm.multimesh.set_instance_transform(
					i, Transform3D(Basis.IDENTITY, Vector3(px, TABLE_CENTER.y + 0.008, pz))
				)
			else:
				_chips_mm.multimesh.set_instance_transform(
					i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0.0, -5.0, 0.0))
				)


func _frame_camera(enter: bool) -> void:
	if _player == null or _player.head == null or _player.camera == null:
		return
	var cam := _player.camera
	var head := _player.head
	if _cam_tween != null:
		_cam_tween.kill()
	if enter:
		_saved_player_pos = _player.global_position
		_saved_player_yaw = _player.rotation.y
		_saved_head_pitch = head.rotation.x
		_saved_head_height = _player.head_rest_position.y
		_saved_cam_fov = _player.base_fov
		var target_pos := Vector3(CAM_GOAL_GLOBAL.x, _player.global_position.y, CAM_GOAL_GLOBAL.z)
		var height := CAM_GOAL_GLOBAL.y - target_pos.y
		var dir := CAM_LOOK_GLOBAL - CAM_GOAL_GLOBAL
		var raw_yaw := atan2(-dir.x, -dir.z)
		var target_yaw := _saved_player_yaw + wrapf(raw_yaw - _saved_player_yaw, -PI, PI)
		var target_pitch := -atan2(-dir.y, Vector2(dir.x, dir.z).length())
		if DisplayServer.get_name() == "headless":
			_player.global_position = target_pos
			_player.rotation.y = target_yaw
			head.rotation.x = target_pitch
			_set_eye_height(height)
			_player.set_dialogue_fov(TABLE_FOV)
			_player.reset_physics_interpolation()
			return
		_cam_tween = create_tween().set_parallel(true)
		_cam_tween.tween_property(_player, "global_position", target_pos, 0.35).set_trans(Tween.TRANS_SINE)
		_cam_tween.tween_property(_player, "rotation:y", target_yaw, 0.35).set_trans(Tween.TRANS_SINE)
		_cam_tween.tween_property(head, "rotation:x", target_pitch, 0.35).set_trans(Tween.TRANS_SINE)
		_cam_tween.tween_method(_set_eye_height, _saved_head_height, height, 0.35).set_trans(Tween.TRANS_SINE)
		_cam_tween.tween_method(_player.set_dialogue_fov, cam.fov, TABLE_FOV, 0.35).set_trans(Tween.TRANS_SINE)
	else:
		if DisplayServer.get_name() == "headless":
			_player.global_position = _saved_player_pos
			_player.rotation.y = _saved_player_yaw
			head.rotation.x = _saved_head_pitch
			_set_eye_height(_saved_head_height)
			_player.clear_dialogue_fov()
			_player.reset_physics_interpolation()
			return
		_cam_tween = create_tween().set_parallel(true)
		_cam_tween.tween_property(_player, "global_position", _saved_player_pos, 0.28).set_trans(Tween.TRANS_SINE)
		_cam_tween.tween_property(_player, "rotation:y", _saved_player_yaw, 0.28).set_trans(Tween.TRANS_SINE)
		_cam_tween.tween_property(head, "rotation:x", _saved_head_pitch, 0.28).set_trans(Tween.TRANS_SINE)
		_cam_tween.tween_method(_set_eye_height, _player.head_rest_position.y, _saved_head_height, 0.28)
		_cam_tween.tween_method(_player.set_dialogue_fov, cam.fov, _saved_cam_fov, 0.28).set_trans(Tween.TRANS_SINE)
		_cam_tween.chain().tween_callback(_player.clear_dialogue_fov)


func _set_eye_height(height: float) -> void:
	var rest := _player.head_rest_position
	_player.head.position.y += height - rest.y
	rest.y = height
	_player.set_head_rest_position(rest)


func _mount_dealt_cards(parent: Node3D) -> void:
	var face := QuadMesh.new()
	face.size = Vector2(0.092, 0.135)
	for i in 2:
		var card := MeshInstance3D.new()
		card.name = "FaroBankCard" if i == 0 else "FaroPlayerCard"
		card.mesh = face
		card.rotation_degrees = Vector3(-90.0, 0.0, -8.0 if i == 0 else 8.0)
		var ink := _flat_mat(Color.WHITE, 0.91, 0.0)
		ink.albedo_texture = CARD_ATLAS
		ink.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		ink.uv1_scale = Vector3(1.0 / 13.0, 0.25, 1.0)
		card.material_override = ink
		card.hide()
		parent.add_child(card)
		_dealt_cards.append(card)


func _set_3d_card(index: int, face: Dictionary) -> void:
	var card := _dealt_cards[index]
	var ink := card.material_override as StandardMaterial3D
	ink.uv1_offset = Vector3(float(int(face["rank"]) - 1) / 13.0, float(face["suit"]) * 0.25, 0.0)
	card.show()


func _clear_cards() -> void:
	if _card_tween != null:
		_card_tween.kill()
	for card in _dealt_cards:
		card.hide()


func _present_cards(result: Dictionary) -> void:
	_show_spot_feedback = true
	_clear_cards()
	if DisplayServer.get_name() == "headless" or ui.instant_reveal:
		for i in _dealt_cards.size():
			_set_3d_card(i, result["losing_card" if i == 0 else "winning_card"])
			_dealt_cards[i].position = TABLE_CENTER + DEAL_SPOTS[i]
		return
	_card_tween = create_tween()
	for i in _dealt_cards.size():
		var card := _dealt_cards[i]
		var face: Dictionary = result["losing_card" if i == 0 else "winning_card"]
		card.position = TABLE_CENTER + BOX_MOUTH
		_card_tween.tween_callback(func() -> void:
			_set_3d_card(i, face)
			_play_foley(SFX_CARD, -12.0))
		_card_tween.tween_property(card, "position", TABLE_CENTER + DEAL_SPOTS[i],
			SpotVisuals.CARD_SLIDE_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		if i == 0:
			_card_tween.tween_interval(SpotVisuals.PHASE_SECONDS - SpotVisuals.CARD_SLIDE_SECONDS)


func _flat_mat(c: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _play_foley(stream: AudioStream, db: float) -> void:
	if _audio == null or DisplayServer.get_name() == "headless":
		return
	_audio.stream = stream
	_audio.volume_db = db
	_audio.play()


func _wallet() -> int:
	var c := get_tree().root.get_node_or_null("CampaignState") as CampaignStateStore
	return c.wallet_cents if c != null else 0


func _adjust_wallet(delta: int) -> void:
	var c := get_tree().root.get_node_or_null("CampaignState") as CampaignStateStore
	if c != null and delta != 0:
		c.adjust_wallet(delta)


func _learn_knowledge(fact: StringName) -> void:
	var k := get_tree().root.get_node_or_null("KnowledgeState") as KnowledgeStateStore
	if k != null:
		k.learn(fact)
