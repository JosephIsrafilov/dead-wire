extends SceneTree
## Living Cinema dialogue data, rules, HUD, camera framing, localization & invariants.

var _passed := 0
var _failed := 0

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, desc: String) -> bool:
	if ok:
		_passed += 1
		print("  PASS: " + desc)
	else:
		_failed += 1
		print("  FAIL: " + desc)
	return ok

func _fail_and_quit() -> void:
	GameLocale.clear_test_override()
	quit(1)

func _press(viewport: Viewport, key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	viewport.push_input(event)

func _run() -> void:
	GameLocale.lock_language_for_test("ru")
	var graph := load("res://data/dialogue/silas_day1.tres") as Resource
	if not _check(graph != null, "silas_day1.tres loads as a Resource"):
		_fail_and_quit()
		return
	if not _check(graph.get_script() != null and graph.get_script().get_global_name() == &"DialogueGraphData",
		"silas_day1.tres resolves as DialogueGraphData"):
		_fail_and_quit()
		return

	var all_nodes: Array = graph.get("nodes")
	var non_empty_texts := true
	var within_line_limit := true
	var spoken_count := 0
	for n: Resource in all_nodes:
		var is_router := bool(n.call("is_router"))
		if is_router:
			continue
		spoken_count += 1
		var text_ru := str(n.get("text_ru"))
		var text_en := str(n.get("text_en"))
		if text_ru.strip_edges().is_empty() or text_en.strip_edges().is_empty():
			non_empty_texts = false
		if text_ru.length() > 128 or text_en.length() > 128:
			within_line_limit = false
		for ch: Resource in n.get("choices"):
			var cru := str(ch.get("text_ru"))
			var cen := str(ch.get("text_en"))
			if cru.strip_edges().is_empty() or cen.strip_edges().is_empty():
				non_empty_texts = false
	_check(spoken_count >= 20, "silas_day1.tres defines spoken nodes (got %d)" % spoken_count)
	_check(non_empty_texts, "All spoken nodes and choices have non-empty RU and EN text")
	_check(within_line_limit, "All spoken RU and EN lines stay <= 128 characters")

	var world := root.get_node_or_null("WorldState") as WorldStateStore
	var knowledge := root.get_node_or_null("KnowledgeState") as KnowledgeStateStore
	var campaign := root.get_node_or_null("CampaignState") as CampaignStateStore
	if world == null or knowledge == null or campaign == null:
		_check(false, "Autoload stores WorldState, KnowledgeState, CampaignState available")
		_fail_and_quit()
		return

	world.reset_for_new_game()
	knowledge.reset_for_new_game()
	campaign.reset_for_new_game()
	_check(graph.call("resolve_entry_node_id", world, knowledge) == &"greet_default",
		"Empty state resolves entry node greet_default")
	world.set_fact(&"freight_cleared_in_error", false)
	_check(graph.call("resolve_entry_node_id", world, knowledge) == &"greet_default",
		"A stored false freight error does not activate greet_fault")

	world.reset_for_new_game()
	knowledge.reset_for_new_game()
	world.set_fact(&"train_17_routed_clear", true)
	world.set_fact(&"freight_held_correctly", true)
	_check(graph.call("resolve_entry_node_id", world, knowledge) == &"greet_clean",
		"Clean Night 1 shift resolves entry node greet_clean")

	world.reset_for_new_game()
	knowledge.reset_for_new_game()
	world.set_fact(&"freight_cleared_in_error", true)
	_check(graph.call("resolve_entry_node_id", world, knowledge) == &"greet_fault",
		"Freight error resolves entry node greet_fault")

	world.reset_for_new_game()
	knowledge.reset_for_new_game()
	knowledge.learn(&"committed_watcher_core_hook")
	_check(graph.call("resolve_entry_node_id", world, knowledge) == &"greet_watcher",
		"WATCHER commit resolves entry node greet_watcher")

	knowledge.learn(&"met_silas_day1")
	_check(graph.call("resolve_entry_node_id", world, knowledge) == &"greet_repeat",
		"Subsequent visits resolve entry node greet_repeat")

	var saloon := load("res://scenes/town/interiors/copper_mule_saloon.tscn").instantiate() as Node3D
	root.add_child(saloon)
	current_scene = saloon
	await process_frame
	await physics_frame

	var director := saloon.get_node_or_null("LivingCinemaDirector")
	var hud := saloon.get_node_or_null("LivingCinemaHud")
	var silas := saloon.get_node_or_null("SilasVance") as PSXNpcActor
	var player := saloon.get_node_or_null("Player") as PlayerController
	var interaction := player.get_node_or_null("InteractionController") as InteractionController if player != null else null
	if not _check(director != null and hud != null and silas != null and player != null and interaction != null,
		"Saloon mounts LivingCinemaDirector, LivingCinemaHud, SilasVance, Player, InteractionController"):
		saloon.queue_free()
		_fail_and_quit()
		return

	world.reset_for_new_game()
	knowledge.reset_for_new_game()
	campaign.reset_for_new_game()
	campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
	knowledge.learn(&"committed_watcher_core_hook")

	var started := bool(director.call("start_dialogue", silas, silas.get("dialogue_graph"), true))
	await process_frame
	_check(started and bool(director.call("is_active")), "Dialogue starts cleanly with Silas")
	_check(not paused, "Living Cinema dialogue never pauses the SceneTree")
	_check(player.is_movement_locked and not player.is_look_locked and player.restore_walk_mouse_capture(true),
		"Player walking is locked while mouse micro-look and capture recovery stay available")
	_check(interaction.is_ui_blocked and not interaction.cursor_mode,
		"Interaction prompt blocked during dialogue while cursor_mode stays false")
	_check(player.camera.fov < player.base_fov and player.camera.fov <= 58.0,
		"Camera FOV narrows smoothly below base_fov to <= 58.0 (got %.2f)" % player.camera.fov)
	_check(silas.animation_player.current_animation == &"react_tell",
		"WATCHER greeting triggers Silas react_tell animation")

	director.call("advance_time_for_test", 1.0)
	_check(bool(hud.call("is_subtitle_visible")), "Subtitle becomes visible after initial pause_before")
	director.call("skip_to_ready")
	_check(director.call("get_phase_name") == &"READY", "Dialogue reaches READY phase after reveal")

	var world_before := world.snapshot()
	var rapport_before := campaign.bartender_rapport
	var silent_picked := bool(director.call("select_choice_index", 2))
	_check(silent_picked, "Selecting silent opener choice index 2 succeeds")
	_check(campaign.bartender_rapport > rapport_before, "Silent opener choice increments bartender_rapport")
	_check(world.snapshot() == world_before, "Dialogue choices never mutate WorldState")
	_check(director.call("get_current_node_id") == &"opener_silent_reply",
		"Silent opener transitions to opener_silent_reply")

	director.call("jump_to_node_for_capture", &"mj_1")
	_check(bool(hud.call("are_bars_active")), "Dramatic node mj_1 activates thin cinema bars")
	_check(not bool(hud.call("is_subtitle_visible")), "Node mj_1 holds subtitle hidden during pause_before beat")
	_check(silas.animation_player.current_animation == &"react_tell",
		"Dramatic node mj_1 triggers react_tell cue immediately on pause beat")
	director.call("advance_time_for_test", 1.1)
	_check(bool(hud.call("is_subtitle_visible")), "Node mj_1 reveals subtitle after advancing past pause_before")

	var mj2_node: Resource = graph.call("get_node_by_id", &"mj_2")
	world.reset_for_new_game()
	knowledge.reset_for_new_game()
	var filtered_empty: Array = graph.call("filter_choices", mj2_node, world, knowledge)
	var has_keyed_when_empty := false
	for ch: Resource in filtered_empty:
		if ch.get("choice_id") == &"c_mj_keyed":
			has_keyed_when_empty = true
	_check(not has_keyed_when_empty, "c_mj_keyed is hidden when Night 1 hook facts are absent")

	knowledge.learn(&"saw_window_event")
	var filtered_window: Array = graph.call("filter_choices", mj2_node, world, knowledge)
	var has_keyed_when_window := false
	for ch: Resource in filtered_window:
		if ch.get("choice_id") == &"c_mj_keyed":
			has_keyed_when_window = true
	_check(has_keyed_when_window, "c_mj_keyed becomes visible when saw_window_event is known")

	var router_node: Resource = graph.call("get_node_by_id", &"night1_router")
	world.reset_for_new_game()
	knowledge.reset_for_new_game()
	knowledge.learn(&"committed_watcher_core_hook")
	_check(graph.call("resolve_router_target", router_node, world, knowledge) == &"night1_watcher",
		"night1_router branches to night1_watcher when committed_watcher_core_hook is known")
	knowledge.reset_for_new_game()
	world.set_fact(&"freight_cleared_in_error", true)
	_check(graph.call("resolve_router_target", router_node, world, knowledge) == &"night1_fault",
		"night1_router branches to night1_fault when freight_cleared_in_error is true")

	GameLocale.lock_language_for_test("ru")
	knowledge.reset_for_new_game()
	knowledge.learn(&"committed_watcher_core_hook")
	director.call("jump_to_node_for_capture", &"greet_watcher")
	director.call("skip_to_ready")
	var ru_speaker := str(hud.call("get_speaker_text"))
	var ru_line := str(hud.call("get_line_text"))
	var ru_choices: Array = hud.call("get_visible_choice_texts")
	var cue_labels := hud.find_children("ChoiceLabel", "Label", true, false)
	_check(cue_labels.size() == 3 and (cue_labels[2] as Label).text.begins_with("3 · ["),
		"Silent action has a single pair of brackets after the number")
	GameLocale.lock_language_for_test("en")
	saloon.call("refresh_locale")
	var en_speaker := str(hud.call("get_speaker_text"))
	var en_line := str(hud.call("get_line_text"))
	var en_choices: Array = hud.call("get_visible_choice_texts")
	_check(director.call("get_current_node_id") == &"greet_watcher",
		"Live locale switch preserves active node ID")
	_check(ru_speaker != en_speaker and ru_line != en_line and not en_choices.is_empty() and ru_choices[0] != en_choices[0],
		"Live locale switch updates speaker, subtitle line, and choices from RU to EN")

	director.call("jump_to_node_for_capture", &"hub_prompt")
	director.call("skip_to_ready")
	var hub_choices: Array = hud.call("get_visible_choice_texts")
	var left_dialogue := bool(director.call("select_choice_index", hub_choices.size() - 1))
	await process_frame
	_check(left_dialogue and not bool(director.call("is_active")),
		"Selecting step-back hub choice cleanly ends dialogue")
	_check(not player.is_movement_locked and not interaction.is_ui_blocked and not interaction.cursor_mode,
		"Ending dialogue unlocks player movement, unblocks interaction, and keeps cursor_mode false")
	_check(is_equal_approx(player.camera.fov, player.base_fov),
		"Camera FOV restores to player.base_fov after ending dialogue (got %.2f)" % player.camera.fov)
	_check(not bool(hud.call("is_subtitle_visible")),
		"Subtitle HUD hides cleanly after ending dialogue")

	world.reset_for_new_game()
	knowledge.reset_for_new_game()
	campaign.reset_for_new_game()
	player.position = Vector3(1.9, 0, 2.65)
	player.aim_at(Vector3(1.9, 1.4, 3.4))
	player.reset_physics_interpolation()
	await physics_frame
	await physics_frame
	await process_frame
	var viewport := player.get_viewport()
	_press(viewport, KEY_E)
	_press(viewport, KEY_E)
	_check(director.call("get_current_node_id") == &"greet_default" and director.call("get_phase_name") == &"REVEALING",
		"Real standing ray opens dialogue with E and ignores another E on the opening frame")
	await process_frame
	_press(viewport, KEY_ESCAPE)
	_check(paused, "Escape opens the pause menu during dialogue")
	director.call("advance_time_for_test", 10.0)
	_check(director.call("get_phase_name") == &"REVEALING", "Pause freezes the reveal timer")
	_press(viewport, KEY_ESCAPE)
	_check(not paused, "Escape resumes the active dialogue")
	_press(viewport, KEY_E)
	_check(director.call("get_phase_name") == &"READY", "An advance key finishes a partially revealed line")
	_press(viewport, KEY_S)
	_press(viewport, KEY_DOWN)
	_press(viewport, KEY_SPACE)
	_check(director.call("get_current_node_id") == &"opener_silent_reply",
		"S and Down navigate to the silent choice and Space selects it")
	director.call("jump_to_node_for_capture", &"town_2")
	director.call("skip_to_ready")
	_press(viewport, KEY_2)
	_check(director.call("get_current_node_id") == &"town_silent_reply" and director.call("get_phase_name") == &"PAUSE_HOLD",
		"Number keys select immediately and the secret town reply begins with a silent beat")
	_check(knowledge.knows(&"heard_silas_sterling_flint_hint") and not knowledge.knows(&"heard_silas_jed_prank"),
		"The silent town choice unlocks the Sterling clue")
	_check(campaign.bartender_rapport == 2 and int(campaign.npc_trust.get(&"silas_vance", 0)) == 2,
		"Both silent choices update rapport and Silas's saved trust")
	_check(world.snapshot().is_empty(), "The complete silent path leaves objective facts untouched")

	director.call("jump_to_node_for_capture", &"greet_repeat")
	director.call("skip_to_ready")
	var labeled := hud.find_child("ChoiceLabel", true, false) as Label
	_check(labeled != null and labeled.text.begins_with("1 ·"), "Choice labels use a number and separator")
	var destinations := [&"bar_menu", &"town_1", &"mj_1", &"night1_clean", &""]
	var keys := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5]
	for i in keys.size():
		director.call("jump_to_node_for_capture", &"hub_prompt")
		director.call("skip_to_ready")
		var visible: Array = hud.call("get_visible_choice_texts")
		_press(viewport, keys[i])
		_check(visible.size() == 5 and director.call("get_current_node_id") == destinations[i],
			"Hub choice %d is reachable with its number key" % (i + 1))
		if i == 0:
			director.call("skip_to_ready")
			var menu: Array = hud.call("get_visible_choice_texts")
			var purse := hud.find_child("PurseBadge", true, false) as Label
			_check(menu.size() == 6 and menu[5].contains("20¢") and purse.visible and purse.text.begins_with("PURSE:"),
				"Bar menu shows all six choices, the twenty-cent round and localized purse")
			_press(viewport, KEY_5)
			_check(director.call("get_current_node_id") == &"hub_prompt", "Fifth bar option returns to conversation")
		if i == 1:
			director.call("jump_to_node_for_capture", &"hub_prompt")
			director.call("skip_to_ready")
			var hub_labels := hud.find_children("ChoiceLabel", "Label", true, false)
			_check((hub_labels[1] as Label).text.ends_with("✓") and not (hub_labels[0] as Label).text.ends_with("✓"),
				"Visited topic is marked while the drink option stays fresh")
		if i == 2:
			_press(viewport, KEY_SPACE)
			_check(director.call("get_phase_name") == &"PAUSE_HOLD", "An immediate Space keeps the dramatic beat")
			director.call("advance_time_for_test", 0.31)
			_press(viewport, KEY_SPACE)
			_check(director.call("get_phase_name") == &"REVEALING", "Space can skip the beat after the minimum hold")


	saloon.queue_free()
	await process_frame
	GameLocale.clear_test_override()
	world.reset_for_new_game()
	knowledge.reset_for_new_game()
	campaign.reset_for_new_game()
	print("Living Cinema dialogue test summary: %d PASS, %d FAIL" % [_passed, _failed])
	quit(int(_failed > 0))
