extends SceneTree

const CARD := preload("res://scenes/ui/shift_end_card.tscn")
const TOWN := preload("res://scenes/town/black_creek_exterior.tscn")
const ROOM := preload("res://scenes/town/interiors/boarding_house_room.tscn")
const SALOON := preload("res://scenes/town/interiors/copper_mule_saloon.tscn")
const PORCHES := preload("res://scripts/town/town_interior_doors.gd").PORCHES

var _failures := 0
var _campaign: CampaignStateStore
var _world: WorldStateStore
var _knowledge: KnowledgeStateStore

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	# Real door/bed presses use the default save path. Isolate it from player saves.
	ProjectSettings.set_setting("application/config/use_custom_user_dir", true)
	ProjectSettings.set_setting("application/config/custom_user_dir_name", "dead-wire-stage-d1-test")
	DirAccess.make_dir_recursive_absolute(OS.get_user_data_dir())
	_campaign = root.get_node("CampaignState")
	_world = root.get_node("WorldState")
	_knowledge = root.get_node("KnowledgeState")
	GameLocale.lock_language_for_test("en")
	await _check_rest_to_day()
	for day in [1, 2]:
		await _check_depot(day)
		await _check_bed(day)
	var saloon := SALOON.instantiate()
	_check_indoor(saloon.get_node("Player"), "Copper Mule")
	saloon.free()
	GameLocale.clear_test_override()
	quit(int(_failures > 0))

func _check_rest_to_day() -> void:
	_campaign.reset_for_new_game()
	_campaign.intoxication_level = 0.65
	_world.set_fact(&"train_17_held_in_error", true)
	_knowledge.learn(&"filed_day_one_order")
	var card := CARD.instantiate() as ShiftEndCard
	root.add_child(card)
	card.fade_duration = 0.0
	card.card_delay = 0.0
	card.play("", "")
	await card.fade_completed
	var rest := card.get("rest_to_day_button") as Button
	_check(card.dawn_button.is_visible_in_tree() and not card.dawn_button.disabled,
		"End of watch still offers Dawn Walk")
	_check(rest != null and rest.is_visible_in_tree() and not rest.disabled,
		"End of watch offers Sleep Till Noon beside Dawn Walk")
	if rest == null:
		card.queue_free()
		return
	rest.pressed.emit()
	_check(not card.continue_to_dawn(), "A second exit cannot pay the same watch again")
	_check(_campaign.wallet_cents == 300 and _campaign.last_shift_wage_cents == 150
		and _campaign.shift_wages_history == [150], "Sleep Till Noon pays exactly one cited shift wage ($1.50)")
	_check(_campaign.phase == CampaignStateStore.PHASE_DAY_TOWN and _campaign.slept_after_shift
		and is_zero_approx(_campaign.intoxication_level), "Sleep advances to Day Town and clears intoxication")
	card.queue_free()
	await process_frame
	await process_frame
	var town := current_scene as BlackCreekExteriorController
	var porch: Vector3 = PORCHES[&"saloon_porch"][0]
	_check(town != null and town.player.global_position.distance_to(porch) < 0.25
		and town.time_of_day.current_preset == TownTimeOfDay.PRESET_DAY_CLEAR,
		"Sleep opens sunny Main Street at the Saloon porch")
	if town != null:
		await _clear_scene()
	var saved := CampaignStateStore.new()
	var saved_world := WorldStateStore.new()
	var saved_knowledge := KnowledgeStateStore.new()
	_check(saved.load_from_disk(saved_world, saved_knowledge) and saved.wallet_cents == 300
		and saved.shift_wages_history == [150] and saved.phase == CampaignStateStore.PHASE_DAY_TOWN
		and saved.pending_spawn_point == &"saloon_porch" and is_zero_approx(saved.intoxication_level)
		and saved_world.get_fact(&"train_17_held_in_error") and saved_knowledge.knows(&"filed_day_one_order"),
		"Saved daytime state retains central spawn, wages, sobriety, and separate facts")
	saved.free()
	saved_world.free()
	saved_knowledge.free()

func _check_depot(day: int) -> void:
	_campaign.day_index = day
	_campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
	var town := TOWN.instantiate() as BlackCreekExteriorController
	town.enable_psx_rendering = false
	root.add_child(town)
	current_scene = town
	var door := town.builder.get_town_interactable(&"depot_door")
	_check(door.get_prompt().begins_with("Report for Night Watch"), "Day %d: depot offers next watch" % day)
	_check(town.player.outdoor_mode and is_equal_approx(town.player.outdoor_walk_speed, 3.35)
		and is_equal_approx(town.player.outdoor_brisk_speed, 4.60), "Day %d: live street has both faster strides" % day)
	door.interact()
	_check(current_scene == town and _campaign.day_index == day and _campaign.phase == CampaignStateStore.PHASE_DAY_TOWN
		and door.get_prompt().begins_with("Confirm:") and town.thoughts.get_current_text().contains("Press [E] again"),
		"Day %d: first press asks for confirmation without advancing" % day)
	if day == 1 and door.get_prompt().begins_with("Confirm:"):
		await create_timer(6.1).timeout
		_check(door.get_prompt().begins_with("Report for Night Watch"), "Depot confirmation expires after six seconds")
		door.interact()
		_check(current_scene == town and _campaign.day_index == day, "Expired confirmation requires a fresh first press")
	door.interact()
	_check(ShiftArrival.arrived_from_town, "Day %d: depot sets the office doorway arrival" % day)
	await _check_night(day, "Depot door")
	ShiftArrival.arrived_from_town = false

func _check_bed(day: int) -> void:
	_campaign.day_index = day
	_campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
	var room := ROOM.instantiate() as BoardingHouseRoomController
	room.enable_psx_rendering = false
	root.add_child(room)
	current_scene = room
	_check_indoor(room.player, "Room #4")
	room.room_builder.get_room_interactable(&"bed").interact()
	await _check_night(day, "Room #4 bed")

func _check_night(day: int, route: String) -> void:
	await process_frame
	await process_frame
	var office := root.find_child("M1Office", true, false) as M1OfficeController
	_check(office != null and _campaign.day_index == day + 1 and _campaign.phase == CampaignStateStore.PHASE_NIGHT,
		"Day %d: %s opens the next night in the production office" % [day, route])
	if office != null:
		_check_indoor(office.get_node("Player"), "Live office")
	await _clear_scene()

func _check_indoor(player: PlayerController, label: String) -> void:
	_check(not player.outdoor_mode and is_equal_approx(player.move_speed, 1.78), "%s has the faster indoor stride" % label)

func _clear_scene() -> void:
	if current_scene != null:
		current_scene.queue_free()
	await process_frame
	await process_frame

func _check(ok: bool, label: String) -> void:
	_failures += int(not ok)
	print("  %s: %s" % ["PASS" if ok else "FAIL", label])
