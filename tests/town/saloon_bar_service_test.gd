extends SceneTree

var _failed := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, detail: String) -> void:
	if not ok:
		_failed += 1
	print("  %s: %s" % ["PASS" if ok else "FAIL", detail])

func _run() -> void:
	var catalog := load("res://data/town/saloon_drinks.tres") as Resource
	_check(catalog != null, "Drink catalogue loads")
	if catalog == null:
		quit(1)
		return
	var entries: Array = catalog.get("drinks")
	_check(entries.size() == 4, "Four drink recipes")
	for entry: Resource in entries:
		GameLocale.lock_language_for_test("ru")
		var ru: String = entry.call("localized_label")
		GameLocale.lock_language_for_test("en")
		var en: String = entry.call("localized_label")
		_check(not ru.is_empty() and not en.is_empty() and ru != en, "Recipe has RU and EN labels")
	var world := root.get_node("WorldState") as WorldStateStore
	var knowledge := root.get_node("KnowledgeState") as KnowledgeStateStore
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	campaign.reset_for_new_game()
	knowledge.reset_for_new_game()
	world.reset_for_new_game()
	world.set_fact(&"train_17_routed_clear", true)
	var facts := world.snapshot()
	var scene := load("res://scenes/town/interiors/copper_mule_saloon.tscn") as PackedScene
	var saloon := scene.instantiate()
	root.add_child(saloon)
	await process_frame
	var bar := saloon.get_node_or_null("SaloonBarService")
	var director := saloon.get_node("LivingCinemaDirector") as LivingCinemaDirector
	var actor := saloon.get_node("SilasVance") as PSXNpcActor
	var player := saloon.get_node("Player") as PlayerController
	var interaction := player.get_node("InteractionController") as InteractionController
	_check(bar != null, "Saloon mounts its bar service")
	if bar == null:
		quit(1)
		return
	campaign.wallet_cents = 0
	campaign.saloon_tokens = 0
	var refusal: StringName = bar.call("handle_action", &"order_bourbon", null)
	_check(refusal == &"drink_no_credit" and campaign.wallet_cents == 0, "Refusal leaves empty purse alone")
	campaign.saloon_tokens = 1
	var beer: StringName = bar.call("handle_action", &"order_beer", null)
	_check(beer == &"drink_beer_served" and campaign.saloon_tokens == 0, "One token pays for draft beer")
	bar.call("handle_action", &"sip_served_drink", null)
	_check(is_equal_approx(campaign.intoxication_level, 0.15), "Beer dose applies on drinking")
	bar.call("handle_action", &"sip_served_drink", null)
	_check(is_equal_approx(campaign.intoxication_level, 0.15), "An empty drink cannot apply its dose twice")

	campaign.wallet_cents = 100
	campaign.intoxication_level = 0.75
	var cutoff: StringName = bar.call("handle_action", &"order_whiskey", null)
	_check(cutoff == &"drink_cutoff" and campaign.wallet_cents == 100, "Cutoff makes no charge")
	var coffee: StringName = bar.call("handle_action", &"order_coffee", null)
	_check(coffee == &"drink_coffee_served" and campaign.wallet_cents == 95, "Coffee remains available at cutoff")
	var existing: StringName = bar.call("handle_action", &"order_bourbon", null)
	_check(existing == coffee and campaign.wallet_cents == 95, "An untouched paid drink stays available without rebilling")
	bar.call("handle_action", &"sip_served_drink", null)
	_check(is_equal_approx(campaign.intoxication_level, 0.30), "Coffee sobers the player")
	campaign.saloon_tokens = 1
	bar.call("handle_action", &"order_beer", null)
	_check(campaign.wallet_cents == 90 and campaign.saloon_tokens == 1, "Cash is preferred to a beer token")
	bar.call("handle_action", &"sip_served_drink", null)

	_check(director.start_dialogue(actor, actor.get("dialogue_graph") as DialogueGraphData, true),
		"Can order from the live dialogue")
	director.jump_to_node_for_capture(&"bar_menu")
	director.skip_to_ready()
	_check(director.select_choice_index(3) and director.get_current_node_id() == &"drink_bourbon_served",
		"The bourbon choice invokes the service and routes to the serving line")
	_check(campaign.wallet_cents == 65 and campaign.bartender_rapport == 1, "Bourbon costs 25 cents and grants rapport")
	var served: Node3D = bar.call("get_served_drink")
	_check(served != null and is_equal_approx(served.position.y, 1.07), "The 3D tumbler starts on the counter")
	director.skip_to_ready()
	_check(director.select_choice_index(0) and is_equal_approx(campaign.intoxication_level, 0.75),
		"The sip choice drinks and returns to conversation")
	_check(knowledge.knows(&"had_drink_at_copper_mule"), "The drink is recorded in KnowledgeState")
	campaign.intoxication_level = 0.0
	director.jump_to_node_for_capture(&"bar_menu")
	director.skip_to_ready()
	director.select_choice_index(2)
	director.skip_to_ready()
	director.select_choice_index(1)
	director.end_dialogue(true)
	await create_timer(1.30).timeout
	served = bar.call("get_served_drink")
	_check(served != null and is_equal_approx(served.position.z, 3.66), "The drink left behind finishes its slide")
	player.position = Vector3(1.95, 0.0, 2.64)
	player.aim_at(Vector3(1.95, 1.14, 3.66))
	player.reset_physics_interpolation()
	await physics_frame
	await physics_frame
	await process_frame
	var event := InputEventKey.new()
	event.physical_keycode = KEY_E
	event.pressed = true
	player.get_viewport().push_input(event)
	_check(is_equal_approx(campaign.intoxication_level, 0.28), "Standing ray plus E drinks directly from the bar")
	facts[&"saloon_warmth_day"] = campaign.day_index
	_check(world.snapshot() == facts and not interaction.cursor_mode, "WorldState and standing cursor invariant hold")
	campaign.intoxication_level = 1.0
	var peak_roll := 0.0
	for sample in 5:
		await create_timer(0.12).timeout
		peak_roll = maxf(peak_roll, absf(player.camera.global_basis.x.y))
	_check(peak_roll > 0.002 and peak_roll <= sin(deg_to_rad(2.2)) + 0.0001, "Drunk camera roll is present and capped")
	campaign.intoxication_level = 0.0
	await create_timer(1.0).timeout
	_check(is_zero_approx(player.camera.global_basis.x.y), "The sober camera stands level again")

	GameLocale.clear_test_override()
	saloon.queue_free()
	await process_frame
	quit(int(_failed > 0))
