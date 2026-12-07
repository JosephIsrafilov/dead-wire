extends SceneTree

const SAVE := "res://.dream-loop/stage_b/test_campaign.json"
const WAGERS := preload("res://scripts/town/saloon_wager_games.gd")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
	var room: Node = load("res://scenes/town/interiors/copper_mule_saloon.tscn").instantiate()
	root.add_child(room)
	await process_frame
	_check(not room.get_node("SaloonHallProps").music_enabled,
		"Symphonion waits un-wound so the saloon parlor piano plays from the threshold")
	_check(room.has_node("SaloonLivelyHall"), "Interior has its own live hall mix and patrons")
	_check(room.has_node("SaloonHallProps/SaloonWagerGames"), "Both tabletop wagers are mounted")
	var lively := room.get_node("SaloonLivelyHall")
	var games := room.get_node("SaloonHallProps/SaloonWagerGames")
	var world := root.get_node("WorldState") as WorldStateStore
	var knowledge := root.get_node("KnowledgeState") as KnowledgeStateStore
	var props := games.get_parent()
	_check(room.find_children("*", "CanvasLayer", true, false).filter(func(n): return n is DawnWalkThoughts).size() == 1, "Saloon has a single caption layer")
	_check(props.has_node("ChuckALuck/Bet4"), "Printed four has its own wager target")
	var wallet_events: Array[int] = []
	campaign.wallet_changed.connect(func(cents: int) -> void: wallet_events.append(cents))
	campaign.wallet_cents = 4
	props._spinner.interact()
	props._chuck.interact()
	_check(campaign.wallet_cents == 4 and not games.busy and wallet_events.is_empty(), "No wagers below five cents")
	campaign.wallet_cents = 100
	for sector in 6:
		var before := campaign.wallet_cents
		games.rng.seed = _seed_for_sector(sector)
		var tokens := campaign.saloon_tokens
		props._spinner.interact()
		props._spinner.interact()
		props._chuck.interact()
		_check(campaign.wallet_cents == before - 5 and games.busy and games.last_sector == sector,
			"One nickel buys exactly one spin: sector %d" % sector)
		await create_timer(WAGERS.SPIN_TIME + 0.13).timeout
		var expected: int = before - 5 + [10, 0, 0, 0, 20, 0][sector]
		var index: int = posmod(roundi(props._wheel.rotation.z * 6.0 / TAU), 6)
		_check(campaign.wallet_cents == expected and index == sector and not games.busy
			and campaign.saloon_tokens == tokens + int(sector == 2), "Physical wheel and payout agree: %d" % sector)
		_check(wallet_events.back() == expected and games._hud.wallet.text.contains(CampaignStateStore.format_cents(expected)),
			"Wallet HUD tracks the transaction")
	var player := room.get_node("Player") as PlayerController
	player.set_physics_process(false)
	player.set_process(false)
	room.thoughts.clear_thought()
	var interaction := player.get_node("InteractionController") as InteractionController
	var ray := interaction.interaction_ray
	for number in range(1, 7):
		var spot := props.get_node("ChuckALuck/Bet%d" % number) as Interactable
		player.camera.global_position = Vector3(spot.global_position.x, 1.65, 0.19)
		player.camera.look_at(spot.global_position)
		player.camera.reset_physics_interpolation()
		await physics_frame
		await physics_frame
		await process_frame
		ray.force_raycast_update()
		_check(ray.get_collider() == spot and spot.get_prompt().contains(str(number)),
			"Standing ray reaches the printed %d cell (hit %s)" % [number, ray.get_collider()])
		var before := campaign.wallet_cents
		games.rng.seed = _seed_for_matches(number, 1)
		spot.interact()
		props._chuck.interact()
		_check(campaign.wallet_cents == before - 5 and games.selected_number == number
			and is_equal_approx(games._coin.position.x, spot.position.x) and games.last_dice.count(number) == 1,
			"Direct wager %d marks its own cell, draws dice and debits once" % number)
		await create_timer(WAGERS.DICE_TIME + 0.13).timeout
		_check(campaign.wallet_cents == before + 5 and games._receipt.visible
			and room.thoughts.get_current_text().is_empty(), "Pay this wager into the purse and report above the felt")
	for matches in 4:
		var before := campaign.wallet_cents
		games.rng.seed = _seed_for_matches(6, matches)
		props._chuck.interact()
		games._number_targets[1].interact()
		_check(campaign.wallet_cents == before - 5 and games.selected_number == 6
			and games.last_dice.count(6) == matches, "Cage bets on the marked number: %d matches" % matches)
		await create_timer(WAGERS.DICE_TIME + 0.13).timeout
		var top_faces_match := true
		for i in 3:
			var normal: Vector3 = WAGERS.FACES[games.last_dice[i] - 1]
			var die: Node3D = games._dice[i]
			top_faces_match = top_faces_match and (die.global_basis * normal).is_equal_approx(Vector3.UP)
		_check(top_faces_match and campaign.wallet_cents == before - 5 + [0, 10, 15, 20][matches],
			"Displayed faces agree with gross payout: %d matches" % matches)
	world.set_fact(&"train_17_held_in_error", true)
	var dialogue := room.get_node("LivingCinemaDirector") as LivingCinemaDirector
	lively.get_node("HallHank/NpcInteraction").interact()
	_check(not lively.has_node("HallJed") and dialogue.get_current_node_id() == &"train_held"
		and knowledge.knows(&"heard_hank_saloon_17") and not world.has_fact(&"heard_hank_saloon_17"),
		"Only Hank sits in the saloon and reacts to a held Seventeen")
	dialogue.end_dialogue(true)
	room.thoughts.show_thought("Test caption")
	var faro := room.get_node("FaroTableController") as FaroTableController
	faro.open_table()
	_check(faro.engine.mode == FaroGameEngine.MODE_SHORT_SHOE, "First Faro visit starts a cash shoe")
	_check(not room.thoughts.visible and room.thoughts.get_current_text().is_empty(),
		"Faro immediately clears and hides the shared caption")
	faro.ui.tutorial_requested.emit()
	_check(faro.engine.mode == FaroGameEngine.MODE_TUTORIAL, "Optional rules still enter practice")
	faro.close_table()
	faro.open_table()
	_check(faro.engine.mode == FaroGameEngine.MODE_SHORT_SHOE, "Returning after closing practice reopens the cash shoe")
	faro.close_table()
	_check(room.thoughts.visible, "Closing Faro restores the caption layer")
	room.thoughts.show_thought("Test caption")
	room._document_viewer.open_document("test", "Test", "Test", "Close")
	_check(not room.thoughts.visible and room.thoughts.get_current_text().is_empty(),
		"The document viewer also clears and hides the caption")
	room._document_viewer.close_document()
	_check(room.thoughts.visible, "Closing the document restores captions")
	var bar := room.get_node("SaloonBarService") as SaloonBarService
	var silas := room.get_node("SilasVance") as PSXNpcActor
	var graph := silas.get("dialogue_graph") as DialogueGraphData
	var price := campaign.wallet_cents
	dialogue.start_dialogue(silas, graph, true)
	dialogue.jump_to_node_for_capture(&"bar_menu")
	dialogue.skip_to_ready()
	_check(dialogue.select_choice_index(5) and dialogue.get_current_node_id() == &"hall_round_rumor"
		and campaign.wallet_cents == price - 20 and campaign.npc_trust.get(&"hank_miller", 0) == 1,
		"Buying a round through dialogue costs twenty cents and earns trust plus a rumor")
	_check(knowledge.knows(&"heard_saloon_block_rumor") and bar.handle_action(&"buy_hall_round", null) == &"hall_round_already"
		and campaign.wallet_cents == price - 20, "The round cannot debit twice on the same day")
	dialogue.end_dialogue(true)
	lively.get_node("HallHank/NpcInteraction").interact()
	dialogue.skip_to_ready()
	dialogue._accept_input()
	dialogue.skip_to_ready()
	_check(dialogue.select_choice_index(2) and dialogue.get_current_node_id() == &"hank_round",
		"Buying the hall round unlocks a follow-up with Hank")
	dialogue.end_dialogue(true)
	bar.handle_action(&"order_whiskey", null)
	_check(not world.has_fact(&"saloon_warmth_day"), "Ordering without drinking does not grant warmth")
	bar.handle_action(&"sip_served_drink", null)
	bar.handle_action(&"order_whiskey", null)
	bar.handle_action(&"sip_served_drink", null)
	_check(is_equal_approx(campaign.intoxication_level, 0.56) and world.get_fact(&"saloon_warmth_day") == 1
		and knowledge.knows(&"saloon_found_courage"), "Whiskey applied on sip separates warmth and courage")
	dialogue.start_dialogue(silas, graph, true)
	dialogue.jump_to_node_for_capture(&"hub_prompt")
	dialogue.skip_to_ready()
	_check(dialogue.select_choice_index(5) and dialogue.get_current_node_id() == &"saloon_direct",
		"Courage opens Silas's direct question through dialogue")
	dialogue.end_dialogue(true)
	var ruby := room.get_node("RubyDelacroix") as TownNpcActor
	dialogue.start_dialogue(ruby, ruby.dialogue_graph, true)
	dialogue.jump_to_node_for_capture(&"hub_prompt")
	dialogue.skip_to_ready()
	_check(dialogue.select_choice_index(5) and dialogue.get_current_node_id() == &"ruby_direct",
		"Courage opens Ruby's direct question through dialogue")
	dialogue.end_dialogue(true)
	var loaded := CampaignStateStore.new()
	var loaded_world := WorldStateStore.new()
	var loaded_knowledge := KnowledgeStateStore.new()
	DirAccess.make_dir_recursive_absolute(SAVE.get_base_dir())
	_check(campaign.save_to_disk(world, knowledge, SAVE) == OK
		and loaded.load_from_disk(loaded_world, loaded_knowledge, SAVE), "Temporary campaign save round-trips")
	_check(loaded_world.get_fact(&"saloon_warmth_day") == 1 and loaded_knowledge.knows(&"saloon_found_courage")
		and is_equal_approx(loaded.intoxication_level, 0.56), "Dose, day of warmth, and courage survive a save")
	loaded.free()
	loaded_world.free()
	loaded_knowledge.free()
	var exit_wallet := campaign.wallet_cents
	games.rng.seed = _seed_for_sector(4)
	props._spinner.interact()
	room.queue_free()
	await process_frame
	_check(campaign.wallet_cents == exit_wallet + 15, "Leaving mid-spin settles the one paid outcome")
	campaign.start_next_night_shift(world, knowledge, "")
	var office := preload("res://scenes/office/m1_office.tscn").instantiate() as M1OfficeController
	root.add_child(office)
	var tension := office.get_node("TensionDirector") as TensionDirector
	var arm := office.get_node("GlassArmCramp") as GlassArmCramp
	_check(is_equal_approx(tension.menace, 0.06) and is_equal_approx(arm._key.cramp_delay_seconds, 0.56),
		"Night 2 actually starts 0.18 calmer but the physical key is 0.14 s slower above the threshold")
	office.queue_free()
	await process_frame
	campaign.day_index = 1
	campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
	var revisit: Node = load("res://scenes/town/interiors/copper_mule_saloon.tscn").instantiate()
	root.add_child(revisit)
	bar = revisit.get_node("SaloonBarService") as SaloonBarService
	price = campaign.wallet_cents
	bar.handle_action(&"order_coffee", null)
	bar.handle_action(&"sip_served_drink", null)
	_check(campaign.wallet_cents == price - 5 and is_equal_approx(campaign.intoxication_level, 0.11),
		"A nickel coffee clears the impairment without erasing courage")
	revisit.queue_free()
	await process_frame
	campaign.day_index = 2
	_check(is_zero_approx(campaign.alcohol_key_delay()) and is_equal_approx(campaign.starting_watch_menace(world), 0.06),
		"Sober hands keep the calm opening")
	campaign.day_index = 3
	_check(is_equal_approx(campaign.starting_watch_menace(world), 0.24), "Warmth does not carry into later watches")
	await process_frame
	quit(int(failures > 0))

func _seed_for_sector(sector: int) -> int:
	var rng := RandomNumberGenerator.new()
	for seed_value in 100:
		rng.seed = seed_value
		if rng.randi_range(0, 5) == sector:
			return seed_value
	return -1

func _seed_for_matches(guess: int, matches: int) -> int:
	var rng := RandomNumberGenerator.new()
	for seed_value in 5000:
		rng.seed = seed_value
		var faces := PackedInt32Array([rng.randi_range(1, 6), rng.randi_range(1, 6), rng.randi_range(1, 6)])
		if faces.count(guess) == matches:
			return seed_value
	return -1

func _check(ok: bool, description: String) -> void:
	failures += int(not ok)
	print("  %s: %s" % ["PASS" if ok else "FAIL", description])
