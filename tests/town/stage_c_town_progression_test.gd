extends SceneTree

const DOORS := preload("res://scripts/town/town_interior_doors.gd")
const STREET := preload("res://scripts/town/street_life_director.gd")
const BOONE := preload("res://data/dialogue/boone_day1.tres")
const STERLING := preload("res://data/dialogue/sterling_day1.tres")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	var knowledge := root.get_node("KnowledgeState") as KnowledgeStateStore
	var world := root.get_node("WorldState") as WorldStateStore
	campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
	GameLocale.lock_language_for_test("en")
	_check(not DOORS.is_open(&"chronicle_door", campaign, knowledge), "Day 1 printing shop is locked")
	_check(not DOORS.is_open(&"mercantile_door", campaign, knowledge), "Day 1 Miller interior is locked")
	var text := _leads(knowledge, campaign)
	_check(not text.contains("inquest") and not text.contains("spur gate") and not text.contains("clinic"),
		"Unknown leads stay out of the notebook")
	world.set_fact(&"heard_boone_1885_inquest", true)
	_check(_leads(knowledge, campaign) == text, "WorldState alone does not reveal a lead")
	world.reset_for_new_game()
	knowledge.learn(&"heard_boone_1885_inquest")
	_check(_leads(knowledge, campaign).contains("1885 inquest"), "Heard rumor reveals the inquest")
	_check(not CaseNotebook.build_text(knowledge, campaign).contains("Cole's signature"),
		"Hearing where the file is does not reveal the second line of Boone's dialogue")
	var sheriff := preload("res://scenes/town/interiors/sheriff_office.tscn").instantiate()
	root.add_child(sheriff)
	await process_frame
	var drawer := sheriff.get_node("InquestDrawer1885") as Interactable
	var viewer := sheriff.get_node("DocumentViewer") as DocumentViewer
	drawer.interact()
	_check(not viewer.is_open() and not _leads(knowledge, campaign).contains("E.C."), "Knowing about the drawer is not access")
	await _hear_mj(knowledge, world)
	_check(_leads(knowledge, campaign).contains("spur gate"), "Hearing the MJ call adds a lead to inspect the gate")
	await _earn_boone_permission(campaign, knowledge, world)
	drawer.interact()
	_check(viewer.is_open() and knowledge.knows(&"inspected_boone_inquest_1885") and world.snapshot().is_empty(),
		"Boone permission works without leaking the clue into WorldState")
	viewer.close_document()
	sheriff.queue_free()
	await process_frame
	knowledge.learn(&"heard_clara_clinic_key")
	text = _leads(knowledge, campaign)
	_check(not text.contains("clinic") and not text.contains("spur gate") and not text.contains("inquest")
		and CaseNotebook.build_text(knowledge, campaign).contains("UNDER SEAL"),
		"Clara’s lead is sealed; inspecting the gate and reading the inquest close theirs")
	await _check_street(campaign, knowledge, world)
	await _check_sterling()
	GameLocale.clear_test_override()
	quit(int(failures > 0))

func _earn_boone_permission(campaign: CampaignStateStore, knowledge: KnowledgeStateStore,
		world: WorldStateStore) -> void:
	campaign.pending_spawn_point = &"boarding_house_porch"
	var town := preload("res://scenes/town/black_creek_exterior.tscn").instantiate() as BlackCreekExteriorController
	town.enable_psx_rendering = false
	root.add_child(town)
	await process_frame
	_check(not town.has_node("BlackCreekDepotCast/HankMiller") and town.has_node("BlackCreekDepotCast/JedMercer"),
		"Jed, not Hank, mans the Depot porch")
	var jed := town.get_node("BlackCreekDepotCast/JedMercer") as TownNpcActor
	jed.interactable.interact()
	var director := town._dialogue
	director.skip_to_ready()
	_check(_select(director, &"jed_freight") and knowledge.knows(&"heard_jed_saloon_71"),
		"Jed's freight clue remains obtainable at his canonical location")
	director.end_dialogue(true)
	var boone := town.find_child("SheriffBoone", true, false) as TownNpcActor
	boone.interactable.interact()
	_continue_to(director, &"hub_prompt")
	_check(_select(director, &"c_boone_1885"), "Ask Boone about the old inquest")
	_continue_to(director, &"hub_prompt")
	_check(knowledge.knows(&"heard_boone_signature_doubt") and not _select(director, &"boone_permission_gate")
		and not _select(director, &"boone_permission_courage"), "A lead alone does not unlock the drawer request")
	director.end_dialogue(true)
	town.builder.get_town_interactable(&"mj_gate").interact()
	_check(town.document_viewer.is_open() and knowledge.knows(&"inspected_mj_gate"), "Inspect the actual MJ gate")
	town.document_viewer.close_document()
	boone.interactable.interact()
	_continue_to(director, &"greet_repeat")
	_check(_select(director, &"boone_permission_gate") and knowledge.knows(&"boone_inquest_authorized")
		and not world.has_fact(&"boone_inquest_authorized"), "The gate and Boone's signature doubt earn permission")
	director.end_dialogue(true)
	town.queue_free()
	await process_frame

func _check_sterling() -> void:
	var assay := preload("res://scenes/town/interiors/bcw_assay_office.tscn").instantiate()
	root.add_child(assay)
	await process_frame
	var director := assay.get_node("LivingCinemaDirector") as LivingCinemaDirector
	var auditor := assay.get_node("ArthurSterling") as TownNpcActor
	var water := assay.get_node("WaterReport1885") as Interactable
	water.interact()
	_check(not assay.viewer.is_open(), "Sterling stops the player before the errand")
	auditor.interactable.interact()
	_continue_to(director, &"greet")
	_check(_select(director, &"sterling_check_permit"), "The gate lead unlocks the real permit question")
	director.skip_to_ready()
	director._accept_input()
	_check(not director.is_active() and not assay._sterling_distracted(), "Sterling must walk out of sight before access")
	if assay._errand != null:
		assay._errand.pause()
		assay._errand.custom_step(3.6)
		_check(assay._sterling_distracted() and auditor.position.distance_to(Vector3(2.68, 0, 2.24)) < 0.05,
			"Sterling has walked to the front of the safe and is distracted")
		var dial := Vector3(2.69, 0.89, 2.89) - auditor.position
		dial.y = 0.0
		_check(auditor.global_basis.z.dot(dial.normalized()) > cos(deg_to_rad(20.0)), "Sterling faces the front dial")
		water.interact()
		_check(assay.viewer.is_open() and assay.knowledge().knows(&"read_bcw_assay_water_report"),
			"The errand unlocks the water report")
		assay.viewer.close_document()
		assay.get_node("PaymasterLedger").interact()
		_check(assay.viewer.is_open() and assay.knowledge().knows(&"read_bcw_wages_ledger")
			and not assay.knowledge().knows(&"sterling_books_authorized"), "The wages ledger is readable without permanent permission")
		assay.viewer.close_document()
		assay._errand.custom_step(21.3)
		_check(assay._sterling_distracted(), "Distraction is still active just before 22 seconds at the safe")
		assay._errand.custom_step(0.75)
		water.interact()
		_check(not assay._sterling_distracted() and not assay.viewer.is_open(), "Access expires as Sterling turns back")
		assay._errand.custom_step(3.6)
		_check(auditor.interactable.is_actionable, "Sterling returns to his normal interaction")
	assay.queue_free()
	await process_frame

func _continue_to(director: LivingCinemaDirector, node: StringName) -> void:
	for i in 5:
		director.skip_to_ready()
		if director.get_current_node_id() == node or not director.is_active():
			return
		director._accept_input()

func _select(director: LivingCinemaDirector, choice_id: StringName) -> bool:
	for i in director._choices.size():
		if director._choices[i].choice_id == choice_id:
			return director.select_choice_index(i)
	return false

func _hear_mj(knowledge: KnowledgeStateStore, world: WorldStateStore) -> void:
	var session := TelegraphSessionController.new()
	var scheduler := MorseRuntimeScheduler.new()
	scheduler.auto_process = false
	session.scheduler = scheduler
	root.add_child(scheduler)
	root.add_child(session)
	var scenario := preload("res://data/scenarios/a2_n1_bogus.tres")
	session.load_scenario(scenario)
	_check(session.start_transmission(), "MJ call starts on the real scheduler")
	scheduler.cancel()
	_check(not knowledge.knows(&"heard_mj_wire_call"), "A cancelled unread call does not reveal the MJ lead")
	session.load_scenario(scenario)
	_check(session.start_transmission(), "A fresh MJ call can be heard")
	scheduler.advance_time(60.0)
	_check(knowledge.knows(&"heard_mj_wire_call") and not world.has_fact(&"heard_mj_wire_call"),
		"Complete MJ perception teaches only KnowledgeState")
	session.queue_free()
	scheduler.queue_free()
	await process_frame

func _check_street(campaign: CampaignStateStore, knowledge: KnowledgeStateStore, world: WorldStateStore) -> void:
	campaign.pending_spawn_point = &"boarding_house_porch"
	var town := preload("res://scenes/town/black_creek_exterior.tscn").instantiate() as BlackCreekExteriorController
	town.enable_psx_rendering = false
	root.add_child(town)
	await process_frame
	var life := town.get_node("StreetLifeDirector")
	life.set_process(false)
	_check(life._caption == town.thoughts, "Street chatter uses the shared town caption")
	_check(town.find_children("*", "CanvasLayer", true, false).filter(func(n): return n is DawnWalkThoughts).size() == 1,
		"Town Exterior mounts exactly one thought layer")
	life.advance(0.1)
	_check(life._line < 0, "Banter stays quiet outside earshot")
	town.player.global_position = STREET.WELL + Vector3(2, 0, 3)
	town.player.reset_physics_interpolation()
	life.advance(0.1)
	_check(life._line == 0 and life._caption.get_current_text().contains("rust") and not town.player.is_movement_locked,
		"At the well Amos calls out without taking movement")
	town.thoughts.show_thought("Player interaction")
	life.advance(life._timer)
	_check(life._line == 0 and town.thoughts.get_current_text() == "Player interaction",
		"An interaction thought takes priority over an ambient beat")
	town.thoughts.clear_thought()
	for i in range(1, 4):
		life.advance(life._timer + 0.001)
		_check(life._line == i and life._caption.get_current_text().begins_with("Flint:" if i % 2 else "Amos:")
			and not town.is_world_view_blocked(), "Overheard beat %d advances in free movement" % (i + 1))
	life.advance(life._timer + 0.001)
	_check(life._line < 0 and knowledge.knows(STREET.BANTER_HEARD) and not world.has_fact(STREET.BANTER_HEARD),
		"Only the completed overheard exchange is remembered")
	var jed := town.get_node("BlackCreekDepotCast/JedMercer") as Node3D
	town.player.global_position = jed.global_position + Vector3(1, 0, 2)
	world.set_fact(&"train_17_held_in_error", true)
	life.advance(0.1)
	_check(life._caption.get_current_text().contains("Seventeen") and life._caption.get_current_text().contains("mail")
		and knowledge.knows(STREET.NIGHT_REPORT) and not town.player.is_movement_locked,
		"On the boardwalk Jed names the specific mail delay without taking movement")
	for graph in [BOONE, STERLING]:
		_check(graph.resolve_entry_node_id(world, null) == &"greet_stage_c_passenger", "Held 17: " + str(graph.npc_id))
	world.set_fact(&"train_17_held_in_error", false)
	world.set_fact(&"freight_cleared_in_error", true)
	_check(STREET.depot_report(world).contains("Seventy-one"), "Depot reacts differently to the freight error")
	for graph in [BOONE, STERLING]:
		_check(graph.resolve_entry_node_id(world, null) == &"greet_stage_c_freight", "Wrong route 71: " + str(graph.npc_id))
	world.set_fact(&"freight_cleared_in_error", false)
	world.set_fact(&"train_17_routed_clear", true)
	world.set_fact(&"freight_held_correctly", true)
	_check(STREET.depot_report(world).contains("Clean watch"), "Depot acknowledges the clean watch")
	for graph in [BOONE, STERLING]:
		_check(graph.resolve_entry_node_id(world, null) == &"greet_stage_c_clean", "Clean watch: " + str(graph.npc_id))
	town.queue_free()
	await process_frame

func _leads(knowledge: KnowledgeStateStore, campaign: CampaignStateStore) -> String:
	return CaseNotebook.build_text(knowledge, campaign).get_slice("OPEN LEADS IN BLACK CREEK:", 1)

func _check(ok: bool, description: String) -> void:
	failures += int(not ok)
	print("  %s: %s" % ["PASS" if ok else "FAIL", description])
