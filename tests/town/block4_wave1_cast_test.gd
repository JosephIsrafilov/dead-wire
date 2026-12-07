extends SceneTree

const EXTERIOR := preload("res://scenes/town/black_creek_exterior.tscn")
const SALOON := preload("res://scenes/town/interiors/copper_mule_saloon.tscn")
const BANNED := ["нахер", "нахрен", "нахера", "сука", "бляд", "херн", "свалил", "по роже", "башка", "башки", "бакс", "впарива", "зажал"]
const GRAPHS := ["amos", "flint", "ruby", "boone", "clara"]
var passed := 0
var failed := 0


func _init() -> void:
	call_deferred("_run")


func check(value: bool, label: String) -> void:
	if value:
		passed += 1
		print("  PASS: " + label)
	else:
		failed += 1
		printerr("  FAIL: " + label)


func _run() -> void:
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	var knowledge := root.get_node("KnowledgeState") as KnowledgeStateStore
	var world := root.get_node("WorldState") as WorldStateStore
	var topics := {}
	for graph_name in GRAPHS + ["silas"]:
		var graph := load("res://data/dialogue/%s_day1.tres" % graph_name) as DialogueGraphData
		check(graph != null, graph_name + " graph loads")
		if graph == null:
			continue
		for rule in graph.entry_rules:
			check(graph.get_node_by_id(rule.target_node_id) != null, graph_name + " entry target exists")
		for node in graph.nodes:
			if graph_name != "silas":
				check(not node.text_ru.is_empty() and not node.text_en.is_empty() and node.text_ru.length() <= 128 and node.text_en.length() <= 128, graph_name + ":" + str(node.node_id) + " bilingual text")
				check(node.actor_cue in [&"", &"idle_prop", &"talk_nod", &"react_tell"], graph_name + " valid cue")
				for banned in BANNED:
					check(not node.text_ru.to_lower().contains(banned) and not node.text_en.to_lower().contains(banned), graph_name + " no banned " + banned)
			if not node.next_node_id.is_empty():
				check(graph.get_node_by_id(node.next_node_id) != null, graph_name + " node target exists")
			for choice in node.choices:
				if not choice.next_node_id.is_empty():
					check(graph.get_node_by_id(choice.next_node_id) != null, graph_name + " choice target exists")
				if not choice.topic_key.is_empty():
					var owner: String = graph_name + ":" + str(choice.choice_id)
					check(not topics.has(choice.topic_key) or topics[choice.topic_key] == owner, "unique topic " + str(choice.topic_key))
					topics[choice.topic_key] = owner
	for phase in [CampaignStateStore.PHASE_NIGHT_APPROACH, CampaignStateStore.PHASE_DAWN_WALK, CampaignStateStore.PHASE_DUSK, CampaignStateStore.PHASE_DAY_TOWN]:
		campaign.reset_for_new_game()
		knowledge.reset_for_new_game()
		campaign.phase = phase
		var scene := EXTERIOR.instantiate()
		root.add_child(scene)
		await process_frame
		var cast := scene.get_node("BlackCreekTownCast") as BlackCreekTownCast
		var expected := 4 if phase == CampaignStateStore.PHASE_DAY_TOWN else 0
		check(cast.get_child_count() == expected, "cast count for " + str(phase))
		if expected == 4:
			await physics_frame
			await physics_frame
			for id in [&"old_amos", &"barnaby_flint", &"sheriff_boone", &"clara_hargrove"]:
				var actor := cast.get_actor(id)
				var expected_bones := 22 if id == &"clara_hargrove" else 23
				check(actor != null and actor.skeleton.get_bone_count() == expected_bones,
					str(id) + " %d bones" % expected_bones)
				check(actor.body_collider.collision_layer == 4 and actor.interactable.collision_layer == 2, str(id) + " collision layers")
				for clip in [&"idle_prop", &"talk_nod", &"react_tell"]:
					check(actor.animation_player.has_animation(clip), str(id) + " animation " + str(clip))
			var views := {
				&"old_amos": Vector3(7.10, 1.56, 19.95),
				&"barnaby_flint": Vector3(9.03, 1.56, 20.25),
				&"sheriff_boone": BlackCreekLayout.MARSHAL + Vector3(-1.60, 1.86, 9.35),
				&"clara_hargrove": BlackCreekLayout.BOARDING + Vector3(-0.25, 2.02, -6.05),
			}
			for id in views:
				var actor := cast.get_actor(id)
				var query := PhysicsRayQueryParameters3D.create(views[id], actor.global_position + Vector3(0, 1.0, 0), 3)
				query.collide_with_areas = true
				var hit := actor.get_world_3d().direct_space_state.intersect_ray(query)
				check(hit.get("collider") == actor.interactable, str(id) + " reachable by interaction ray")
			campaign.wallet_cents = 10
			check(not cast.can_afford(&"buy_flint_tonic") and cast.handle_action(&"buy_flint_tonic", null) == &"tonic_no_credit" and campaign.wallet_cents == 10, "insufficient funds")
			campaign.wallet_cents = 150
			check(cast.handle_action(&"buy_flint_tonic", null) == &"tonic_bought" and campaign.wallet_cents == 125 and campaign.has_pocket_item(&"flint_tonic") and knowledge.knows(&"bought_flint_tonic"), "purchase costs 25 and grants item and clue")
			check(cast.handle_action(&"buy_flint_tonic", null) == &"tonic_already_owned" and campaign.wallet_cents == 125, "repeat purchase costs nothing")
			check(not world.has_fact(&"bought_flint_tonic"), "purchase does not change world state")
			check(not CaseNotebook.is_clue_fact(&"met_amos_day1"), "meeting is not a clue")
			check((scene.get_node("TownHudLayer/TopStripLabel") as Label).text.contains("$1.25"), "wallet HUD updates")
			var director := scene.get_node("LivingCinemaDirector") as LivingCinemaDirector
			var flint := cast.get_actor(&"barnaby_flint")
			knowledge.reset_for_new_game()
			var offer := flint.dialogue_graph.get_node_by_id(&"pitch_offer")
			check(not _has_choice(flint.dialogue_graph.filter_choices(offer, world, knowledge), &"c_flint_press"), "Flint permit question initially hidden")
			knowledge.learn(&"inspected_flint_wagon")
			check(_has_choice(flint.dialogue_graph.filter_choices(offer, world, knowledge), &"c_flint_press"), "Flint permit question unlocks")
			campaign.pocket_items.clear()
			campaign.wallet_cents = 150
			check(director.start_dialogue(flint, flint.dialogue_graph, true), "start Flint dialogue")
			director.jump_to_node_for_capture(&"pitch_offer")
			director.skip_to_ready()
			check(director.select_choice_index(0) and director.get_current_node_id() == &"tonic_bought" and campaign.wallet_cents == 125 and campaign.has_pocket_item(&"flint_tonic"), "buy through dialogue choice")
			director.jump_to_node_for_capture(&"permit_confess_1")
			check(knowledge.knows(&"heard_flint_sterling_permit"), "Flint reveals permit")
			director.end_dialogue(true)
			var amos := cast.get_actor(&"old_amos")
			_check_amos_foley(amos)
			knowledge.reset_for_new_game()
			knowledge.learn(&"drank_well_water")
			check(director.start_dialogue(amos, amos.dialogue_graph, true), "start Amos dialogue")
			check(director.get_current_node_id() == &"greet_drank", "Amos reacts to well water")
			director.jump_to_node_for_capture(&"water_1")
			director.jump_to_node_for_capture(&"knock_1")
			check(knowledge.knows(&"heard_amos_well_warning") and knowledge.knows(&"heard_amos_underground_knock"), "Amos reveals both clues")
			check((scene.get_node("CaseNotebookToast") as CaseNotebookToast).last_notified_fact == &"heard_amos_underground_knock", "clue triggers notebook notification")
			check(not world.has_fact(&"heard_amos_well_warning") and not world.has_fact(&"heard_amos_underground_knock"), "Amos clues stay subjective")
			var key := InputEventKey.new()
			key.keycode = KEY_J
			key.pressed = true
			scene._unhandled_input(key)
			check(not (scene.get_node("DocumentViewer") as DocumentViewer).is_open(), "notebook blocked during dialogue")
			director.end_dialogue(true)
			check(not (scene.get_node("Player") as PlayerController).is_movement_locked, "dialogue unlocks movement")
			check(not (scene.get_node("Player/InteractionController") as InteractionController).cursor_mode, "dialogue restores standing interaction mode")
			var boone := cast.get_actor(&"sheriff_boone")
			world.set_fact(&"freight_cleared_in_error", true)
			check(boone.dialogue_graph.resolve_entry_node_id(world, knowledge) == &"greet_stage_c_freight", "Boone names the freight fault")
			world.reset_for_new_game()
			knowledge.learn(&"committed_watcher_core_hook")
			check(director.start_dialogue(boone, boone.dialogue_graph, true) and director.get_current_node_id() == &"greet_watcher", "Boone reacts to watcher")
			director.jump_to_node_for_capture(&"inquest_1")
			check(knowledge.knows(&"heard_boone_1885_inquest"), "Boone reveals inquest")
			director.end_dialogue(true)
			var clara := cast.get_actor(&"clara_hargrove")
			check(director.start_dialogue(clara, clara.dialogue_graph, true), "start Clara dialogue")
			check(not clara.dialogue_graph.get_node_by_id(&"greet_default").text_en.contains("Crane"), "Clara does not name Elias's surname")
			director.jump_to_node_for_capture(&"clinic_1")
			check(knowledge.knows(&"heard_clara_clinic_key"), "Clara reveals clinic clue")
			director.end_dialogue(true)
			GameLocale.lock_language_for_test("en")
			scene.refresh_locale()
			check(amos.interactable.prompt_text == "Talk to Old Amos", "NPC prompt changes language")
			GameLocale.clear_test_override()
		scene.queue_free()
		await process_frame
	campaign.reset_for_new_game()
	var saloon := SALOON.instantiate()
	root.add_child(saloon)
	await process_frame
	var ruby := saloon.get_node_or_null("RubyDelacroix") as TownNpcActor
	check(ruby != null and ruby.skeleton.get_bone_count() == 23, "Ruby in saloon")
	await physics_frame
	await physics_frame
	var ruby_query := PhysicsRayQueryParameters3D.create(Vector3(-0.95, 1.56, 0.40), ruby.global_position + Vector3(0, 1.0, 0), 3)
	ruby_query.collide_with_areas = true
	var ruby_hit := ruby.get_world_3d().direct_space_state.intersect_ray(ruby_query)
	check(ruby_hit.get("collider") == ruby.interactable, "Ruby reachable by interaction ray")
	check(saloon.has_node("SilasVance") and saloon.has_node("SaloonBarService"), "Silas and bar service remain")
	var ruby_director := saloon.get_node("LivingCinemaDirector") as LivingCinemaDirector
	knowledge.reset_for_new_game()
	var ruby_hub := ruby.dialogue_graph.get_node_by_id(&"hub_prompt")
	check(not _has_choice(ruby.dialogue_graph.filter_choices(ruby_hub, world, knowledge), &"c_ruby_silas"), "Ruby Silas question initially hidden")
	knowledge.learn(&"met_silas_day1")
	check(_has_choice(ruby.dialogue_graph.filter_choices(ruby_hub, world, knowledge), &"c_ruby_silas"), "Ruby Silas question unlocks")
	check(ruby_director.start_dialogue(ruby, ruby.dialogue_graph, true), "start Ruby dialogue")
	ruby_director.jump_to_node_for_capture(&"pike_reply")
	ruby_director.jump_to_node_for_capture(&"silas_grief_1")
	check(knowledge.knows(&"heard_ruby_pike_faro") and knowledge.knows(&"heard_ruby_silas_grief"), "Ruby reveals both clues")
	ruby_director.end_dialogue(true)
	for fact in [&"heard_amos_well_warning", &"heard_amos_underground_knock", &"heard_flint_sterling_permit", &"bought_flint_tonic", &"heard_ruby_pike_faro", &"heard_ruby_silas_grief", &"heard_boone_1885_inquest", &"heard_clara_clinic_key"]:
		knowledge.learn(fact)
		check(CaseNotebook.is_clue_fact(fact) and not world.has_fact(fact), "notebook clue stays out of world " + str(fact))
	campaign.add_pocket_item(&"flint_tonic")
	GameLocale.lock_language_for_test("ru")
	var notebook_ru := CaseNotebook.build_text(knowledge, campaign)
	check(notebook_ru.contains("Эликсир Флинта") and notebook_ru.contains("акт 1885 г.") and notebook_ru.contains("Руби"), "Russian notebook shows new clues and tonic")
	GameLocale.lock_language_for_test("en")
	var notebook_en := CaseNotebook.build_text(knowledge, campaign)
	check(notebook_en.contains("Flint's Tonic") and notebook_en.contains("1885 inquest") and notebook_en.contains("Ruby"), "English notebook shows new clues and tonic")
	GameLocale.clear_test_override()
	saloon.queue_free()
	await process_frame
	print("Block 4 tests: %d PASS, %d FAIL" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _check_amos_foley(amos: TownNpcActor) -> void:
	var audio := amos.get_node_or_null("OnionCrunch") as AudioStreamPlayer3D
	check(audio != null and audio.bus == &"Foley" and is_equal_approx(audio.max_distance, 4.5),
		"Amos crunch is local 3D Foley, not a global or telegraph cue")
	if audio == null:
		return
	check(amos.ambient_glance_enabled and amos.nervous_glances, "Amos uses the fast ambient scan profile")
	var base_volume := audio.volume_db
	amos.set_look_target_override(amos.global_position + Vector3.FORWARD)
	amos._process(1.0)
	check(audio.volume_db < base_volume and amos._ambient_offset == Vector2.ZERO,
		"Dialogue ducks the crunch and suppresses nervous glances")
	amos.clear_look_target_override()
	check(is_equal_approx(audio.volume_db, base_volume), "Amos restores ambient Foley level after dialogue")
	var audio_path := amos.animation_player.get_node(amos.animation_player.root_node).get_path_to(audio)
	for cue in [&"idle_prop", &"talk_nod", &"react_tell"]:
		var clip := amos.animation_player.get_animation(cue)
		var track := clip.find_track(audio_path, Animation.TYPE_AUDIO)
		var contacts: Array = [] if track < 0 else range(clip.track_get_key_count(track)).map(
			func(i: int) -> int: return roundi(clip.track_get_key_time(track, i) / clip.step))
		var expected: Array = {&"idle_prop": [53, 64, 74], &"talk_nod": [], &"react_tell": [48]}[cue]
		check(contacts == expected, "%s has Foley keys only on Amos's bite contacts" % cue)


func _has_choice(choices: Array[DialogueChoiceData], choice_id: StringName) -> bool:
	for choice in choices:
		if choice.choice_id == choice_id:
			return true
	return false
