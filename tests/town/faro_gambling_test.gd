extends SceneTree
## Faro 1890 math, Casekeeper invariants, Monte Carlo RTP, and live Copper Mule integration.

const SALOON := preload("res://scenes/town/interiors/copper_mule_saloon.tscn")

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("  PASS: " + label)
	else:
		_failed += 1
		printerr("  FAIL: " + label)


func _run() -> void:
	_test_engine_invariants()
	_test_monte_carlo_rtp()
	await _test_saloon_integration()
	print("Faro gambling tests: %d PASS, %d FAIL" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _sum_counts(counts: Array[int]) -> int:
	var s := 0
	for r in range(1, 14):
		s += counts[r]
	return s


func _test_engine_invariants() -> void:
	var eng := FaroGameEngine.new()
	eng.start_new_deal(FaroGameEngine.MODE_FULL_SHOE, 1890)
	_check(eng.cards_remaining() == 51, "Full shoe starts with 51 live cards after Soda")
	_check(_sum_counts(eng.remaining_counts) == 51, "Full shoe Casekeeper total equals 51")
	var full_turns := 0
	while not eng.is_finale_ready() and full_turns < 30:
		var r := eng.resolve_turn()
		_check(bool(r["ok"]), "Full shoe turn %d resolves cleanly" % (full_turns + 1))
		_check(_sum_counts(eng.remaining_counts) == eng.cards_remaining(),
			"Full shoe Casekeeper matches box count after turn %d" % (full_turns + 1))
		full_turns += 1
	_check(full_turns == 24 and eng.cards_remaining() == 3, "Full shoe runs exact 24 turns to 3-card finale")
	var full_fin := eng.resolve_call_the_turn(1, 2, 0)
	_check(bool(full_fin["ok"]) and _sum_counts(eng.remaining_counts) == 0,
		"Full shoe finale clears box and Casekeeper to 0")

	eng.start_new_deal(FaroGameEngine.MODE_SHORT_SHOE, 42)
	_check(eng.cards_remaining() == 19, "Short shoe starts with 19 live cards after 32 burn + Soda")
	_check(_sum_counts(eng.remaining_counts) == 19, "Short shoe Casekeeper matches 19 live cards")

	var dead_rank := 0
	var live_ranks: Array[int] = []
	for r in range(1, 14):
		if eng.is_dead_card(r):
			dead_rank = r
		else:
			live_ranks.append(r)
	if dead_rank > 0:
		var dead_res := eng.place_bet(dead_rank, 10, false, 150)
		_check(not bool(dead_res["ok"]) and dead_res["reason"] == &"dead_card",
			"Dead rank rejected by place_bet")
	var r1 := live_ranks[0]
	var r2 := live_ranks[1]
	var r3 := live_ranks[2]
	_check(bool(eng.place_bet(r1, 25, false, 150)["ok"]), "Accepts 25c spot 1")
	_check(bool(eng.place_bet(r2, 25, false, 125)["ok"]), "Accepts 25c spot 2")
	var cap_wager := eng.place_bet(r3, 5, false, 100)
	_check(not bool(cap_wager["ok"]) and cap_wager["reason"] == &"max_wager", "Enforces 50c max turn wager")
	_check(eng.clear_bets() == 50, "Clear bets refunds exact 50c")
	for i in 3:
		_check(bool(eng.place_bet(live_ranks[i], 5, false, 150)["ok"]), "Spot %d placed within cap" % (i + 1))
	if live_ranks.size() >= 4:
		var spot_cap := eng.place_bet(live_ranks[3], 5, false, 150)
		_check(not bool(spot_cap["ok"]) and spot_cap["reason"] == &"max_spots", "Enforces 3 max active spots")
	_check(not bool(eng.place_bet(r1, 5, false, 2)["ok"]), "Rejects unaffordable chip")
	eng.clear_bets()

	# Check Win, Copper, Push, Split, Case 0% split, Side Wager EV, and Call the Turn multipliers
	var split_checked := false
	var win_checked := false
	var copper_checked := false
	var case_splits := 0
	var side_ev_checked := false
	var finale_mults: Dictionary = {}

	for seed_v in range(1, 180):
		eng.start_new_deal(FaroGameEngine.MODE_SHORT_SHOE, seed_v)
		while not eng.is_finale_ready():
			var peek_shoe: Array = eng.get("_shoe")
			var l_rank := int((peek_shoe[0] as Dictionary)["rank"])
			var w_rank := int((peek_shoe[1] as Dictionary)["rank"])
			var case_r := 0
			for r in range(1, 14):
				if eng.is_case_card(r):
					case_r = r
					break
			var wallet := 200
			if l_rank == w_rank and not split_checked:
				eng.place_bet(w_rank, 10, false, wallet)
				var res := eng.resolve_turn()
				var out := res["bet_outcomes"][0] as Dictionary
				_check(out["status"] == &"split" and int(out["returned"]) == 5 and int(res["net_cents"]) == -5,
					"Split returns half of 10c stake (5c)")
				split_checked = true
			elif l_rank != w_rank and not win_checked:
				eng.place_bet(w_rank, 10, false, wallet)
				eng.place_bet(l_rank, 10, true, wallet - 10)
				var res := eng.resolve_turn()
				_check(int(res["total_returned_cents"]) == 40 and int(res["net_cents"]) == 20,
					"Regular Win + Copper Lose both pay 1:1 (40c returned on 20c)")
				win_checked = true
				copper_checked = true
			elif case_r > 0:
				eng.place_bet(case_r, 10, false, wallet)
				var res := eng.resolve_turn()
				if bool(res["is_split"]) and int((res["winning_card"] as Dictionary)["rank"]) == case_r:
					case_splits += 1
			else:
				eng.resolve_turn()
			var offer := eng.get_pending_side_wager(200)
			if not offer.is_empty() and not side_ev_checked:
				var kind: StringName = offer["kind"]
				var ev := eng.compute_side_wager_ev(kind)
				_check(absf(ev - float(offer["ev"])) < 0.0001, "Side wager EV matches live Casekeeper math")
				side_ev_checked = true

		var f_info := eng.get_finale_info()
		var f_mult := int(f_info["multiplier"])
		var f_shoe: Array = eng.get("_shoe")
		var fl := int((f_shoe[0] as Dictionary)["rank"])
		var fw := int((f_shoe[1] as Dictionary)["rank"])
		if not finale_mults.has(f_mult):
			var fres := eng.resolve_call_the_turn(fl, fw, 10)
			_check(bool(fres["won"]) and int(fres["returned_cents"]) == 10 * (1 + f_mult),
				"Call the Turn %d:1 pays exact %dc" % [f_mult, 10 * (1 + f_mult)])
			finale_mults[f_mult] = true
		if split_checked and win_checked and copper_checked and side_ev_checked \
				and finale_mults.has(4) and finale_mults.has(2):
			break
	_check(split_checked and win_checked and copper_checked and side_ev_checked,
		"Verified Win, Copper, Split, and Side Wager math across seeded shoes")
	_check(finale_mults.has(4) and finale_mults.has(2), "Verified Finale 4:1 and 2:1 multipliers")
	_check(case_splits == 0, "Case cards have exact 0% split rate")


func _test_monte_carlo_rtp() -> void:
	var eng := FaroGameEngine.new()
	var case_staked := 0
	var case_returned := 0
	var std_staked := 0
	var std_returned := 0
	var case_turns := 0
	var std_turns := 0
	var s := 100
	while case_turns < 2000 or std_turns < 2000:
		s += 1
		eng.start_new_deal(FaroGameEngine.MODE_SHORT_SHOE, s)
		while not eng.is_finale_ready():
			var c_rank := 0
			var m_rank := 0
			for r in range(1, 14):
				if eng.is_case_card(r) and c_rank == 0:
					c_rank = r
				elif eng.remaining_counts[r] >= 2 and m_rank == 0:
					m_rank = r
			if c_rank > 0 and case_turns < 2000:
				eng.place_bet(c_rank, 10, false, 500)
				var res := eng.resolve_turn()
				case_staked += int(res["total_staked_cents"])
				case_returned += int(res["total_returned_cents"])
				case_turns += 1
			elif m_rank > 0 and std_turns < 2000:
				eng.place_bet(m_rank, 10, false, 500)
				var res := eng.resolve_turn()
				std_staked += int(res["total_staked_cents"])
				std_returned += int(res["total_returned_cents"])
				std_turns += 1
			else:
				eng.resolve_turn()

	var case_rtp := float(case_returned) / float(case_staked)
	var std_rtp := float(std_returned) / float(std_staked)
	print("  INFO: Monte Carlo Case RTP=%.4f (%d turns), Standard RTP=%.4f (%d turns)" % [
		case_rtp, case_turns, std_rtp, std_turns
	])
	_check(case_rtp >= 0.96 and case_rtp <= 1.04, "Case-card 2000-turn RTP near 100%% (%.4f)" % case_rtp)
	_check(std_rtp >= 0.93 and std_rtp <= 1.02, "Standard multi-card 2000-turn RTP reflects house split (%.4f)" % std_rtp)


func _test_saloon_integration() -> void:
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	var knowledge := root.get_node("KnowledgeState") as KnowledgeStateStore
	var world := root.get_node("WorldState") as WorldStateStore
	campaign.reset_for_new_game()
	knowledge.reset_for_new_game()
	world.reset_for_new_game()
	campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
	campaign.wallet_cents = 150

	var saloon := SALOON.instantiate() as Node3D
	root.add_child(saloon)
	await process_frame
	await physics_frame
	await physics_frame

	var faro := saloon.get_node_or_null("FaroTableController") as FaroTableController
	_check(faro != null and faro.interactable != null, "Saloon mounts FaroTableController and interactable")
	var mm := saloon.find_children("*", "MultiMeshInstance3D", true, false)
	var mi := saloon.find_children("*", "MeshInstance3D", true, false)
	_check(mm.size() >= 14 and mi.size() < 320,
		"Saloon preserves MultiMesh (%d >= 14) & MeshInstance (%d < 320)" % [mm.size(), mi.size()])
	_check_faro_model(saloon)

	var query := PhysicsRayQueryParameters3D.create(Vector3(-2.80, 1.56, 0.25), Vector3(-3.45, 0.98, 1.56), 3)
	query.collide_with_areas = true
	var hit := saloon.get_world_3d().direct_space_state.intersect_ray(query)
	_check(hit.get("collider") == faro.interactable, "FaroTableInteractable reachable by standing ray")

	var player := saloon.get_node("Player") as PlayerController
	var ic := player.get_node("InteractionController") as InteractionController
	faro.interactable.interact()
	await process_frame
	_check(faro.is_open() and faro.ui.visible, "Faro table opens on table interaction")
	_check(player.is_movement_locked and ic.is_ui_blocked and not ic.cursor_mode,
		"Open table locks player while preserving InteractionController.cursor_mode == false")
	_check(knowledge.knows(&"played_ruby_faro") and not world.has_fact(&"played_ruby_faro"),
		"Playing Faro records KnowledgeState only, never WorldState")

	# Bet wallet sync & Escape closing
	faro.ui.bet_placed.emit(faro.engine.soda_card.get("rank", 1), 10, false)
	await process_frame
	_check(campaign.wallet_cents <= 150, "Bet syncs with CampaignState.wallet_cents")
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	faro.ui._input(esc)
	await process_frame
	_check(not faro.is_open() and not faro.ui.visible and not player.is_movement_locked,
		"Escape closes Faro cleanly and restores player control")
	_check(campaign.wallet_cents == 150, "Closing table refunds unsettled bets to exact 150c")

	# Open via Ruby dialogue option c_ruby_play_faro
	var ruby := saloon.get_node("RubyDelacroix") as TownNpcActor
	var director := saloon.get_node("LivingCinemaDirector") as LivingCinemaDirector
	_check(director.start_dialogue(ruby, ruby.dialogue_graph, true), "Start Ruby dialogue")
	director.jump_to_node_for_capture(&"hub_prompt")
	director.skip_to_ready()
	var choices: Array = director.get("_choices")
	var play_idx := -1
	for i in choices.size():
		if (choices[i] as DialogueChoiceData).choice_id == &"c_ruby_play_faro":
			play_idx = i
			break
	_check(play_idx >= 0 and director.select_choice_index(play_idx), "Select c_ruby_play_faro from Ruby hub")
	await process_frame
	await process_frame
	_check(not director.is_active() and faro.is_open(), "Selecting c_ruby_play_faro opens Faro table cleanly")

	# Daily bank cap check & localization parity
	faro.set("_daily_house_paid_cents", FaroGameEngine.DAILY_BANK_CAP_CENTS)
	_check(faro.get_remaining_bank_cents() == 0, "Daily house bank cap reaches $0.00 cleanly")
	var live_r := 1
	while faro.engine.is_dead_card(live_r):
		live_r += 1
	var before_w := campaign.wallet_cents
	faro.ui.bet_placed.emit(live_r, 10, false)
	_check(campaign.wallet_cents == before_w, "Empty daily bank refuses further cash wagers")
	_test_tutorial(faro, campaign, knowledge)

	GameLocale.lock_language_for_test("en")
	saloon.refresh_locale()
	_check(faro.interactable.prompt_text == "Sit at the Faro Table", "EN table prompt matches parity")
	GameLocale.lock_language_for_test("ru")
	saloon.refresh_locale()
	_check(faro.interactable.prompt_text == "Сесть за стол Фаро", "RU table prompt matches parity")

	faro.set("_daily_house_paid_cents", 0)
	faro._start_deal(FaroGameEngine.MODE_SHORT_SHOE, 1890)
	faro.ui.deal_requested.emit()
	faro.ui.deal_requested.emit()
	await process_frame
	var board := faro.ui.get("_board_panel") as PanelContainer
	var side_panel := faro.ui.get("_side_panel") as PanelContainer
	_check(side_panel != null and side_panel.visible, "Side wager panel visible on RU Turn 3")
	_check(not (faro.ui.get("_side_lbl") as Label).text.contains("[EV"), "RU side offer shows period copy")
	_check(
		board != null and board.get_combined_minimum_size().x <= 1180.0,
		"Faro board fits 1280px logical viewport width (min_x=%.1f)" % (
			board.get_combined_minimum_size().x if board != null else 9999.0
		)
	)
	_check(
		board != null and board.get_combined_minimum_size().y <= 440.0,
		"Faro board fits 720px logical viewport height (min_y=%.1f)" % (
			board.get_combined_minimum_size().y if board != null else 9999.0
		)
	)
	GameLocale.lock_language_for_test("en")
	saloon.refresh_locale()
	var ruby_lbl := faro.ui.get("_ruby_line_lbl") as Label
	var r_txt := ruby_lbl.text if ruby_lbl != null else ""
	_check(not (faro.ui.get("_side_lbl") as Label).text.contains("[EV"), "EN side offer shows period copy")
	_check(
		not r_txt.is_empty() and not ("«" in r_txt) and not ("ключник" in r_txt),
		"Live EN refresh re-translates Ruby banter without leftover Russian"
	)
	var cash_wallet := campaign.wallet_cents
	faro.ui.bet_placed.emit(_live_rank(faro.engine), 10, false)
	_check(campaign.wallet_cents == cash_wallet - 10, "A live cash wager debits exactly its face value")
	GameLocale.clear_test_override()

	faro.close_table()
	_check(campaign.wallet_cents == cash_wallet, "Closing a cash game refunds its live wager")
	_test_riding_bets(faro, campaign)
	saloon.queue_free()
	await process_frame
	campaign.reset_for_new_game()
	knowledge.reset_for_new_game()
	world.reset_for_new_game()


func _test_riding_bets(faro: FaroTableController, campaign: CampaignStateStore) -> void:
	faro.open_table()
	faro._start_deal(FaroGameEngine.MODE_SHORT_SHOE, 1890)
	var ui := faro.ui
	var shoe: Array = faro.engine.get("_shoe")
	var bank: int = shoe[0]["rank"]
	var player: int = shoe[1]["rank"]
	var ride := 1
	while faro.engine.is_dead_card(ride) or ride in [bank, player]:
		ride += 1
	var other := 1
	while faro.engine.is_dead_card(other) or other in [bank, player, ride]:
		other += 1
	var wallet := campaign.wallet_cents
	ui.bet_placed.emit(ride, 5, true)
	ui.bet_placed.emit(ride, 10, true)
	ui.bet_placed.emit(player, 10, false)
	ui.deal_requested.emit()
	var snap: Dictionary = ui.get("_last_snapshot")
	_check(faro.engine.bets.get(ride, {}) == {"amount": 15, "copper": true}
		and ride in snap.get("riding_ranks", []), "A stacked copper push rides with all 15c")
	_check(campaign.wallet_cents == wallet - 5, "Settlement pays the win and leaves only the push on the table")
	var feedback: Dictionary = ui.call("get_spot_feedback", player) if ui.has_method("get_spot_feedback") else {}
	_check(feedback.get("phase") == &"player" and feedback.get("outcome") == &"win"
		and feedback.get("amount") == 10, "Instant reveal shows second-card phase and exact winning amount")
	feedback = ui.call("get_spot_feedback", bank) if ui.has_method("get_spot_feedback") else {}
	_check(feedback.get("phase") == &"bank", "Instant reveal also shows the first-card phase")
	feedback = ui.call("get_spot_feedback", ride) if ui.has_method("get_spot_feedback") else {}
	_check(feedback.get("outcome") == &"riding", "Missed rank shows a riding badge on the layout")
	var board := ui.get("_board_panel") as PanelContainer
	var minimum := board.get_combined_minimum_size()
	_check(minimum.x <= 1180.0 and minimum.y <= 440.0, "Outcome overlays keep the board within 1180x440")
	ui.copper_toggled.emit(ride)
	_check(faro.engine.bets.has(ride) and not faro.engine.bets[ride]["copper"], "RMB toggles a riding copper")
	ui.bet_placed.emit(other, 5, false)
	if ui.has_signal("bet_removed"):
		ui.emit_signal("bet_removed", ride)
	_check(not faro.engine.bets.has(ride) and faro.engine.bets.get(other, {}).get("amount") == 5
		and campaign.wallet_cents == wallet + 5, "Removing one rank refunds the stack and leaves other bets alone")
	var remove := InputEventMouseButton.new()
	remove.button_index = MOUSE_BUTTON_MIDDLE
	remove.pressed = true
	ui._on_spot_gui_input(remove, other)
	_check(faro.engine.bets.is_empty() and campaign.wallet_cents == wallet + 10, "MMB takes back a live stack")
	ui.bet_placed.emit(other, 5, false)
	remove.button_index = MOUSE_BUTTON_LEFT
	remove.shift_pressed = true
	ui._on_spot_gui_input(remove, other)
	_check(faro.engine.bets.is_empty() and campaign.wallet_cents == wallet + 10, "Shift+LMB also takes back a stack")
	ui.bet_placed.emit(other, 5, false)
	ui.bets_cleared.emit()
	_check(faro.engine.bets.is_empty() and campaign.wallet_cents == wallet + 10, "Clear refunds the remaining rank")
	for release in [&"clear", &"close", &"new"]:
		faro._start_deal(FaroGameEngine.MODE_SHORT_SHOE, 1890)
		ui.bet_placed.emit(ride, 10, false)
		if ui.has_method("trigger_dealing_box_click"):
			ui.call("trigger_dealing_box_click")
		_check(faro.engine.turn_index == 1 and faro.engine.bets.has(ride), "Box deals and retains push (%s)" % release)
		match release:
			&"clear": ui.bets_cleared.emit()
			&"close": faro.close_table()
			&"new": faro._start_deal(FaroGameEngine.MODE_SHORT_SHOE, 1890)
		_check(faro.engine.bets.is_empty() and campaign.wallet_cents == wallet + 10,
			"Riding refund is exact on %s" % release)
		faro.open_table()
	faro.close_table()

func _test_tutorial(faro: FaroTableController, campaign: CampaignStateStore, knowledge: KnowledgeStateStore) -> void:
	var wallet := campaign.wallet_cents
	if faro.engine.mode != FaroGameEngine.MODE_SHORT_SHOE:
		faro._start_deal(FaroGameEngine.MODE_SHORT_SHOE, 1890)
	_check(faro.engine.mode == FaroGameEngine.MODE_SHORT_SHOE, "Faro starts with live cash, not practice")
	faro.ui.tutorial_requested.emit()
	_check(faro.engine.mode == 2 and faro.engine.cards_remaining() == 9, "Rules button opens the free tutorial")
	if not faro.ui.has_signal("tutorial_advanced"):
		_check(false, "Faro exposes the tutorial progression controls")
		return
	var rank := _live_rank(faro.engine)
	faro.ui.bet_placed.emit(rank, 5, false)
	faro.ui.deal_requested.emit()
	var turn := faro.engine.history.back() as Dictionary
	_check(turn.get("winning_card", {}).get("rank") == rank and turn.get("net_cents") == 5,
		"Tutorial step 1 pays the selected rank 1:1")
	faro.ui.emit_signal("tutorial_advanced")
	rank = _live_rank(faro.engine)
	faro.ui.bet_placed.emit(rank, 5, false)
	_check(faro.engine.bets.is_empty(), "Tutorial step 2 requires Copper")
	faro.ui.copper_toggled.emit(rank)
	faro.ui.deal_requested.emit()
	turn = faro.engine.history.back() as Dictionary
	var statuses: Array = turn.get("bet_outcomes", []).map(func(outcome: Dictionary) -> StringName:
		return outcome["status"])
	_check(turn.get("losing_card", {}).get("rank") == rank and &"win" in statuses and &"push" in statuses,
		"Tutorial step 2 wins on Copper and returns the missed chip")
	faro.ui.emit_signal("tutorial_advanced")
	rank = int(faro.ui.get("_last_snapshot").get("tutorial_rank", 0))
	_check(faro.engine.is_case_card(rank), "Tutorial step 3 points out a gold case card")
	faro.ui.bet_placed.emit(rank, 5, false)
	faro.ui.deal_requested.emit()
	turn = faro.engine.history.back() as Dictionary
	_check(turn.get("is_split") == false and faro.engine.is_finale_ready(), "Case-card turn leads to the finale")
	faro.ui.emit_signal("tutorial_advanced")
	var finale := faro.engine.get_finale_info()
	var ranks: Array = finale.get("ranks", [])
	_check(ranks.size() == 3 and finale.get("multiplier") == 4, "Tutorial step 4 offers three distinct ranks at 4:1")
	if ranks.size() == 3:
		faro.ui.call_turn_submitted.emit(ranks[0], ranks[1], 5)
	_check(knowledge.knows(&"faro_tutorial_done") and campaign.wallet_cents == wallet,
		"Completing practice records knowledge and preserves the cash wallet")
	faro.ui.emit_signal("tutorial_skipped")
	var cash := faro.engine
	faro.ui.emit_signal("tutorial_requested")
	_check(faro.engine.mode == 2, "The tutorial can be replayed")
	faro.ui.bet_placed.emit(_live_rank(faro.engine), 5, false)
	faro.ui.emit_signal("tutorial_skipped")
	_check(faro.engine == cash and campaign.wallet_cents == wallet, "Skip restores the exact cash deal and wallet")
	knowledge.reset_for_new_game()
	faro.ui.emit_signal("tutorial_requested")
	faro.ui.emit_signal("tutorial_skipped")
	_check(knowledge.knows(&"faro_tutorial_done") and faro.engine == cash,
		"Skipping voluntary practice records that it was dismissed")


func _check_faro_model(saloon: Node3D) -> void:
	var group := saloon.get_node_or_null("FaroTable1890")
	if group == null:
		_check(false, "Authored Faro table is mounted")
		return
	var parts := group.find_children("*", "MeshInstance3D", true, false)
	var triangles := 0
	var vertex_ao := true
	var correct_cloth := false
	for part: MeshInstance3D in parts:
		for i in part.mesh.get_surface_count():
			var arrays := part.mesh.surface_get_arrays(i)
			triangles += int(float(arrays[Mesh.ARRAY_INDEX].size()) / 3.0)
			vertex_ao = vertex_ao and arrays[Mesh.ARRAY_COLOR] is PackedColorArray \
				and not arrays[Mesh.ARRAY_COLOR].is_empty()
			var mat := part.get_active_material(i) as StandardMaterial3D
			if mat.resource_name.begins_with("Painted spade"):
				correct_cloth = mat.albedo_texture.get_size() == Vector2(512, 256) \
					and mat.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	_check(parts.size() in [3, 4, 5] and triangles >= 900 and triangles <= 1400 and vertex_ao,
		"Authored Faro table stays within budget with baked vertex AO (%d tris, %d meshes)" % [triangles, parts.size()])
	_check(correct_cloth, "Faro spade layout uses a 512x256 nearest texture")


func _live_rank(engine: FaroGameEngine) -> int:
	for rank in range(1, 14):
		if not engine.is_dead_card(rank):
			return rank
	return 0
