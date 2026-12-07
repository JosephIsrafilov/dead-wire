extends SceneTree
## Protects Block 2 contracts: $1.50/$1.75 economy rebalance toward Wednesday $4.00
## board, non-repeating Copper Mule morning thought, 4-question KnowledgeState-only
## CaseNotebook, [J] toggle across town/boarding/saloon, clue logging, and toast.
##   godot --headless --audio-driver Dummy --path . --script tests/town/block2_notebook_and_economy_test.gd

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, desc: String) -> bool:
	if ok:
		_passed += 1
		print("  PASS: " + desc)
	else:
		_failed += 1
		printerr("  FAIL: " + desc)
	return ok


func _send_key(vp: Viewport, code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	vp.push_input(ev)


func _run() -> void:
	print("--- Starting Block 2 Notebook & Economy Test Suite ---")
	var world := root.get_node_or_null("WorldState") as WorldStateStore
	var knowledge := root.get_node_or_null("KnowledgeState") as KnowledgeStateStore
	var campaign := root.get_node_or_null("CampaignState") as CampaignStateStore
	if not _check(world != null and knowledge != null and campaign != null, "Autoload stores available"):
		quit(1)
		return

	# 1. Economy rebalance
	_check(CampaignStateStore.STARTING_WALLET_CENTS == 150, "Starting wallet is $1.50 (150 cents)")
	_check(CampaignStateStore.BASE_SHIFT_WAGE_CENTS == 175, "Base shift wage is $1.75 (175 cents)")
	_check(CampaignStateStore.CLEAN_SHIFT_BONUS_CENTS == 25, "Clean shift bonus is $0.25 (25 cents)")
	_check(CampaignStateStore.MAX_SHIFT_WAGE_CENTS == 200, "Max shift wage is $2.00 (200 cents)")
	_check(CampaignStateStore.RENT_DUE_CENTS == 400, "Wednesday rent anchor is $4.00 (400 cents)")

	world.reset_for_new_game()
	world.set_fact(&"train_17_routed_clear", true)
	world.set_fact(&"freight_held_correctly", true)
	_check(campaign.compute_shift_wage(world) == 200, "Clean shift yields $2.00 (200 cents)")

	world.reset_for_new_game()
	_check(campaign.compute_shift_wage(world) == 175, "Standard incomplete shift yields $1.75 (175 cents)")
	world.set_fact(&"train_17_held_in_error", true)
	world.set_fact(&"freight_copy_unfiled", true)
	_check(campaign.compute_shift_wage(world) == 125, "Two citations deduct $0.50 from $1.75 -> 125 cents")
	world.set_fact(&"train_17_copy_unfiled", true)
	world.set_fact(&"freight_cleared_in_error", true)
	_check(campaign.compute_shift_wage(world) == 100, "Four citations clamp at $1.00 floor (100 cents)")

	world.reset_for_new_game()
	knowledge.reset_for_new_game()
	campaign.reset_for_new_game()
	var test_save := "user://block2_test_save.json"
	var earned_std := campaign.begin_dawn_from_shift(world, knowledge, test_save)
	_check(earned_std == 175 and campaign.wallet_cents == 325,
		"Standard shift adds $1.75 to starting $1.50 -> 325 cents")

	world.reset_for_new_game()
	knowledge.reset_for_new_game()
	campaign.reset_for_new_game()
	world.set_fact(&"train_17_routed_clear", true)
	world.set_fact(&"freight_held_correctly", true)
	var earned_clean := campaign.begin_dawn_from_shift(world, knowledge, test_save)
	_check(earned_clean == 200 and campaign.wallet_cents == 350,
		"Clean shift adds $2.00 to starting $1.50 -> 350 cents")
	if FileAccess.file_exists(test_save):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_save))

	# 2. Non-repeating daytime Copper Mule morning thought
	campaign.reset_for_new_game()
	knowledge.reset_for_new_game()
	campaign.day_index = 1
	campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
	campaign.pending_spawn_point = &"boarding_house_porch"
	_check(BlackCreekExteriorController.should_show_sunny_morning_thought(knowledge, campaign),
		"Fresh Day 1 from boarding_house_porch permits sunny morning thought")
	var day1_fact := BlackCreekExteriorController.morning_thought_fact_id(1)
	var day2_fact := BlackCreekExteriorController.morning_thought_fact_id(2)
	_check(day1_fact != day2_fact, "Morning thought fact IDs differ across days")
	knowledge.learn(day1_fact)
	_check(not BlackCreekExteriorController.should_show_sunny_morning_thought(knowledge, campaign),
		"Already-seen morning thought suppresses repeats")

	knowledge.reset_for_new_game()
	campaign.pending_spawn_point = &"saloon_porch"
	_check(not BlackCreekExteriorController.should_show_sunny_morning_thought(knowledge, campaign),
		"Exiting from saloon_porch suppresses sunny morning thought")

	campaign.pending_spawn_point = &"boarding_house_porch"
	knowledge.learn(&"met_silas_day1")
	_check(not BlackCreekExteriorController.should_show_sunny_morning_thought(knowledge, campaign),
		"Day 1 met_silas_day1 suppresses sunny morning thought")
	knowledge.reset_for_new_game()
	knowledge.learn(&"had_drink_at_copper_mule")
	_check(not BlackCreekExteriorController.should_show_sunny_morning_thought(knowledge, campaign),
		"Day 1 had_drink_at_copper_mule suppresses sunny morning thought")

	# 3. 4-Question CaseNotebook content, clue filtering & WorldState isolation
	world.reset_for_new_game()
	knowledge.reset_for_new_game()
	campaign.reset_for_new_game()
	campaign.day_index = 1
	world.set_fact(&"world_only_secret", "NEVER_LEAK_THIS")
	GameLocale.lock_language_for_test("en")
	var unknown := CaseNotebook.build_text(knowledge, campaign).get_slice("OPEN LEADS IN BLACK CREEK:", 1)
	_check(unknown.count("•") == 3 and not unknown.contains("inquest") and not unknown.contains("clinic")
		and not unknown.contains("spur"), "Fresh notebook gives only the three natural bearings")
	knowledge.learn(&"heard_boone_1885_inquest")
	var heard := CaseNotebook.build_text(knowledge, campaign).get_slice("OPEN LEADS IN BLACK CREEK:", 1)
	_check(heard.contains("1885 inquest") and not unknown.contains("1885 inquest"), "Hearing Boone reveals the inquest lead")
	for fact in [
		&"committed_water_core_hook", &"inspected_mj_gate", &"heard_silas_amos_flint_rumor",
		&"heard_silas_sterling_flint_hint", &"read_chronicle_apr14", &"inspected_clinic_plaque",
		&"read_boarding_register", &"inspected_depot_notices", &"heard_silas_mj_1885",
		&"heard_silas_cole_vanished", &"saw_window_event", &"heard_hidebehind_folktale",
		&"heard_silas_pike_hint",
	]:
		knowledge.learn(fact)
	knowledge.remember_value(&"filed_word_core_hook", "WATER")

	for locale in ["ru", "en"]:
		GameLocale.lock_language_for_test(locale)
		var text := CaseNotebook.build_text(knowledge, campaign)
		_check(text.contains("I.") and text.contains("II.") and text.contains("III.") and text.contains("IV."),
			"CaseNotebook includes all 4 question sections (%s)" % locale)
		var seal := GameLocale.pick("ПОД ПЕЧАТЬЮ", "UNDER SEAL")
		_check(text.contains(seal) and not text.contains("P01/W") and text.contains("WATER") and text.contains("$4.00"),
			"Known clinic plaque is sealed without disclosing P01/W; WATER and rent stay visible (%s)" % locale)
		var casebook_reader := KnowledgeStateStore.new()
		casebook_reader.learn(&"read_crane_casebook_1885")
		var deep := CaseNotebook.build_text(casebook_reader, campaign)
		_check(deep.find(seal) >= 0 and deep.find("P01/W") > deep.find(seal),
			"P01/W appears only in sealed notes after reading the medical casebook (%s)" % locale)
		casebook_reader.free()
		_check(not text.contains("NEVER_LEAK_THIS"),
			"CaseNotebook never leaks WorldState-only facts (%s)" % locale)
		_check(BoardingHouseRoomController.build_case_notebook_text(knowledge, campaign) == text,
			"BoardingHouseRoomController delegates notebook text to CaseNotebook (%s)" % locale)

	_check(CaseNotebook.is_clue_fact(&"inspected_mj_gate") and CaseNotebook.is_clue_fact(&"heard_silas_mj_1885"),
		"CaseNotebook.is_clue_fact accepts real clue facts")
	_check(not CaseNotebook.is_clue_fact(&"seen_day1_morning_thought") and not CaseNotebook.is_clue_fact(&"met_silas_day1"),
		"CaseNotebook.is_clue_fact rejects morning-thought and greeting housekeeping facts")

	# 3b. Independent routes: additional street evidence cannot replace a person or archive.
	knowledge.reset_for_new_game()
	var progress := CaseNotebook.get_question_progress(knowledge)
	_check(progress.size() == 4 and progress[0]["pillars_found"] == 0, "Notebook exposes four empty progress rows")
	for f in [&"drank_well_water", &"inspected_flint_wagon"]:
		knowledge.learn(f)
	if not progress.is_empty():
		progress = CaseNotebook.get_question_progress(knowledge)
		_check(progress[0]["pillars_found"] == 1 and progress[0]["clues_found"] == 2,
			"Two streetside clues still count as one independent route")
		knowledge.learn(&"heard_amos_well_warning")
		knowledge.learn(&"committed_water_core_hook")
		progress = CaseNotebook.get_question_progress(knowledge)
		_check(progress[0]["pillars_found"] == 3 and progress[0]["complete"], "Street, people and archive complete Q I")
	for fact in [&"inspected_boone_inquest_1885", &"read_rourke_wanted_bill", &"read_boone_desk_log",
			&"read_brakeman_clearance_slip", &"paid_clara_rent", &"took_sterling_advance",
			&"bought_pipe_tobacco", &"bought_clean_lamp_oil"]:
		_check(CaseNotebook.is_clue_fact(fact), "CaseNotebook records %s" % fact)
		knowledge.learn(fact)
		_check(not world.has_fact(fact), "%s is not inferred into WorldState by the notebook" % fact)
	GameLocale.lock_language_for_test("en")
	var progress_copy := CaseNotebook.build_text(knowledge, campaign)
	_check(progress_copy.contains("E.C.") and progress_copy.contains("mile 4") and not progress_copy.contains("[3/3"),
		"Notebook presents both clues without a solved verdict")

	# 4a. Live [J] toggle & street clue logging in BlackCreekExterior
	GameLocale.lock_language_for_test("ru")
	world.reset_for_new_game()
	knowledge.reset_for_new_game()
	campaign.reset_for_new_game()
	campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
	campaign.pending_spawn_point = &"boarding_house_porch"
	var town := load("res://scenes/town/black_creek_exterior.tscn").instantiate() as BlackCreekExteriorController
	town.enable_psx_rendering = false
	root.add_child(town)
	current_scene = town
	await process_frame
	await process_frame

	var toast := town.get_node_or_null("CaseNotebookToast") as CaseNotebookToast
	_check(toast != null, "BlackCreekExterior mounts CaseNotebookToast")
	if toast != null:
		var panel := toast.find_child("ToastPanel", true, false) as Control
		var label := toast.find_child("ToastLabel", true, false) as Control
		_check(panel != null and label != null
			and panel.mouse_filter == Control.MOUSE_FILTER_IGNORE
			and label.mouse_filter == Control.MOUSE_FILTER_IGNORE,
			"CaseNotebookToast ignores mouse input")

	for pair in [
		[&"mj_gate", &"inspected_mj_gate"],
		[&"clinic_plaque", &"inspected_clinic_plaque"],
		[&"depot_notices", &"inspected_depot_notices"],
		[&"chronicle_paper", &"read_chronicle_apr14"],
	]:
		town.builder.interactable_triggered.emit(pair[0])
		_check(knowledge.knows(pair[1]), "Town interactable %s learns %s" % [pair[0], pair[1]])
		if toast != null:
			_check(toast.last_notified_fact == pair[1], "Toast records %s" % pair[1])
		town.document_viewer.close_document()
		await process_frame

	_send_key(town.get_viewport(), KEY_J)
	_check(town.document_viewer.is_open() and town.document_viewer.get_current_doc_id() == CaseNotebook.DOC_ID
		and town.player.is_movement_locked, "KEY_J opens CaseNotebook in BlackCreekExterior and locks movement")
	await process_frame
	_send_key(town.get_viewport(), KEY_J)
	_check(not town.document_viewer.is_open() and not town.player.is_movement_locked,
		"Second KEY_J closes CaseNotebook in BlackCreekExterior and restores movement")
	town.queue_free()
	await process_frame

	# 4b. BoardingHouseRoom [J] toggle & guest register clue
	var room := load("res://scenes/town/interiors/boarding_house_room.tscn").instantiate() as BoardingHouseRoomController
	room.enable_psx_rendering = false
	root.add_child(room)
	current_scene = room
	await process_frame
	await process_frame

	var pinboard := room.room_builder.get_node_or_null("CasePinBoard")
	_check(pinboard != null, "Room 4 mounts the physical CasePinBoard")
	if pinboard != null:
		var before_mark: String = pinboard.get_node("Card1/Progress").text
		knowledge.learn(&"heard_amos_well_warning")
		_check(pinboard.get_node("Card1/Progress").text != before_mark, "New independent clue updates the board")
		room.room_builder.get_room_interactable(&"case_pinboard").interact()
		_check(room.document_viewer.get_current_doc_id() == CaseNotebook.DOC_ID, "Physical board opens the notebook")
		room.document_viewer.close_document()

	room.get_node("HargroveCommon/guest_register_Interactable").interact()
	_check(knowledge.knows(&"read_boarding_register"), "Boarding house guest_register learns read_boarding_register")
	room.document_viewer.close_document()
	await process_frame

	_send_key(room.get_viewport(), KEY_J)
	_check(room.document_viewer.is_open() and room.document_viewer.get_current_doc_id() == CaseNotebook.DOC_ID,
		"KEY_J opens CaseNotebook in BoardingHouseRoom")
	await process_frame
	_send_key(room.get_viewport(), KEY_J)
	_check(not room.document_viewer.is_open(), "Second KEY_J closes CaseNotebook in BoardingHouseRoom")
	room.queue_free()
	await process_frame

	# 4c. CopperMuleSaloon [J] toggle, Esc precedence, cursor_mode invariant & dialogue guard
	var saloon := (load("res://scenes/town/interiors/copper_mule_saloon.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(saloon)
	current_scene = saloon
	await process_frame
	await process_frame

	var saloon_viewer := saloon.get_node_or_null("DocumentViewer") as DocumentViewer
	var saloon_player := saloon.get_node_or_null("Player") as PlayerController
	var saloon_ic := saloon_player.get_node("InteractionController") as InteractionController if saloon_player else null
	var director := saloon.get_node_or_null("LivingCinemaDirector") as LivingCinemaDirector
	var silas := saloon.get_node_or_null("SilasVance") as PSXNpcActor
	_check(saloon_viewer != null and saloon.get_node_or_null("CaseNotebookToast") != null,
		"CopperMuleSaloon mounts DocumentViewer and CaseNotebookToast")
	if saloon_viewer != null and saloon_player != null and saloon_ic != null:
		_send_key(saloon.get_viewport(), KEY_J)
		_check(saloon_viewer.is_open() and saloon_viewer.get_current_doc_id() == CaseNotebook.DOC_ID
			and saloon.is_world_view_blocked() and saloon_player.is_movement_locked
			and not saloon_ic.cursor_mode,
			"KEY_J opens CaseNotebook in Saloon, blocks world, locks movement, keeps cursor_mode false")
		await process_frame
		_send_key(saloon.get_viewport(), KEY_ESCAPE)
		_check(not saloon_viewer.is_open() and not paused,
			"KEY_ESCAPE closes Saloon CaseNotebook without pausing PauseMenu")
		await process_frame
		_send_key(saloon.get_viewport(), KEY_J)
		_check(saloon_viewer.is_open(), "KEY_J reopens CaseNotebook in Saloon")
		await process_frame
		_send_key(saloon.get_viewport(), KEY_J)
		_check(not saloon_viewer.is_open() and not saloon_player.is_movement_locked,
			"Second KEY_J closes Saloon CaseNotebook and restores movement")

		if director != null and silas != null:
			var started := director.start_dialogue(silas, silas.get("dialogue_graph") as DialogueGraphData, true)
			_check(started, "Silas dialogue starts for KEY_J suppression check")
			await process_frame
			_send_key(saloon.get_viewport(), KEY_J)
			_check(not saloon_viewer.is_open(), "KEY_J does not open CaseNotebook during Living Cinema dialogue")
			director.end_dialogue(true)

	saloon.queue_free()
	await process_frame

	var marshal := (load("res://scenes/town/interiors/sheriff_office.tscn") as PackedScene).instantiate()
	root.add_child(marshal)
	current_scene = marshal
	await process_frame
	var marshal_viewer := marshal.get_node("DocumentViewer") as DocumentViewer
	_send_key(marshal.get_viewport(), KEY_J)
	_check(marshal_viewer.get_current_doc_id() == CaseNotebook.DOC_ID, "KEY_J opens CaseNotebook in the Marshal's Office")
	marshal_viewer.close_document()
	marshal.queue_free()
	await process_frame

	GameLocale.clear_test_override()
	world.reset_for_new_game()
	knowledge.reset_for_new_game()
	campaign.reset_for_new_game()
	print("Block 2 tests: %d PASS, %d FAIL" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
