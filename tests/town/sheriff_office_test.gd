extends SceneTree

const TOWN := "res://scenes/town/black_creek_exterior.tscn"
const OFFICE := "res://scenes/town/interiors/sheriff_office.tscn"
const DOCS := {
	"InquestDrawer1885": &"inspected_boone_inquest_1885",
	"WantedBoard": &"read_rourke_wanted_bill",
	"MarshalDeskBlotter": &"read_boone_desk_log",
}
var _fails := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	var knowledge := root.get_node("KnowledgeState") as KnowledgeStateStore
	var world := root.get_node("WorldState") as WorldStateStore
	var before := world.snapshot()
	GameLocale.lock_language_for_test("ru")
	campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
	change_scene_to_file(TOWN)
	await scene_changed
	var town := current_scene as BlackCreekExteriorController
	var door := town.builder.get_town_interactable(&"calaboose_door")
	_check(door.get_prompt() == "Войти в контору маршала", "Daytime marshal prompt")
	_check(ResourceLoader.exists(OFFICE), "Marshal interior is a production scene")
	door.interact()
	for i in 6:
		await process_frame
	_check(current_scene != null and current_scene.scene_file_path == OFFICE, "Daytime marshal door changes scene")
	if current_scene == null or current_scene.scene_file_path != OFFICE:
		quit(1)
		return
	var office := current_scene
	var player := office.get_node("Player") as PlayerController
	var viewer := office.get_node("DocumentViewer") as DocumentViewer
	_check(office.has_node("Furnishings/FrontOffice") and office.has_node("Furnishings/StoneCalaboose"),
		"Wooden office and stone calaboose are distinct zones")
	for path in ["PSXPresentationHost", "PauseMenu", "DawnWalkThoughts", "CaseNotebookToast"]:
		_check(office.has_node(path), "%s mounts" % path)
	var furnishings := office.get_node("Furnishings")
	_check(furnishings.find_children("*", "Label3D", true, false).is_empty(), "All room labels are printed surfaces")
	for name_hint in ["Stovepipe", "ExitGlassStop", "StreetFront", "CoffeePot", "CoffeePotLid", "CoffeePotFinial", "CoffeePotHandle"]:
		_check(furnishings.find_child(name_hint, true, false) == null, "No obsolete %s geometry" % name_hint)
	var ledger := furnishings.find_child("BooneOpenLedger", true, false)
	_check(ledger != null and ledger.scene_file_path ==
		"res://assets/models/props/town_interiors/kit_open_ledger_1890.glb", "Boone's log uses the authored open ledger")
	_check(furnishings.find_child("StreetDiorama", true, false) != null, "Main Street sits beyond the windows")
	var shadow_lights := 0
	for light: Light3D in office.find_children("*", "Light3D", true, false):
		shadow_lights += int(light.shadow_enabled)
	_check(shadow_lights <= 2, "Marshal interior uses at most two shadow lights")
	_check(_wanted_texture(furnishings) == "sheriff_wanted_ru.png", "Wanted broadside starts on the Russian lithograph")
	_check_phase5b(office, furnishings)
	await _check_targets_and_door(office, player)
	await _walk(player, Vector3(0, 0, 0.06), 265)
	_check(player.is_on_floor() and player.position.z > -0.16, "Center aisle reaches the locked grating")
	var drawer := office.get_node("InquestDrawer1885") as Interactable
	for locked_day in [1, 2, 3]:
		campaign.day_index = locked_day
		office.refresh_locale()
		drawer.interact()
		_check(not viewer.is_open() and not knowledge.knows(DOCS["InquestDrawer1885"]),
			"Archive gives no document or clue on Day %d" % locked_day)
		_check((office.get_node("DawnWalkThoughts") as DawnWalkThoughts).get_current_text().contains("ключ"),
			"Locked archive gives a diegetic refusal")
	campaign.day_index = 4
	office.refresh_locale()
	var prompts: Dictionary[String, String] = {}
	for id in DOCS:
		var target := office.get_node(id) as Interactable
		prompts[id] = target.get_prompt()
		target.interact()
		_check(viewer.is_open() and viewer.get_current_doc_id() == String(DOCS[id]), "%s opens the right document" % id)
		_check(knowledge.knows(DOCS[id]) and player.is_movement_locked and office.is_world_view_blocked(),
			"Document records %s and owns movement" % DOCS[id])
		viewer.close_document()
		_check(not player.is_movement_locked, "Closing restores the world")
	var rack := office.get_node("LockedGunRack") as Interactable
	var gate := office.get_node("CalabooseGate") as Interactable
	var exit := office.get_node("SheriffExit") as Interactable
	for item in [rack, gate, exit]:
		prompts[String(item.name)] = item.get_prompt()
	rack.interact()
	_check(knowledge.knows(&"inspected_boone_gun_rack"), "Rack is observed without a weapon pickup")
	var thoughts := office.get_node("DawnWalkThoughts") as DawnWalkThoughts
	campaign.day_index = 1
	gate.interact()
	_check(thoughts.get_current_text().contains("сталь"), "Day 1 grating observation")
	campaign.day_index = 2
	gate.interact()
	_check(thoughts.get_current_text().contains("суп"), "Day 2 grating observation")
	campaign.day_index = 5
	gate.interact()
	_check(thoughts.get_current_text().contains("одиннадцать"), "Day 5 grating observation")
	GameLocale.lock_language_for_test("en")
	office.refresh_locale()
	_check(_wanted_texture(furnishings) == "sheriff_wanted_en.png", "Wanted broadside switches to the English lithograph")
	for id in prompts:
		_check(office.get_node(id).get_prompt() != prompts[id], "%s changes language" % id)
	GameLocale.lock_language_for_test("ru")
	office.refresh_locale()
	_check(_wanted_texture(furnishings) == "sheriff_wanted_ru.png", "Wanted broadside switches back to Russian")
	_check(world.snapshot() == before, "Marshal's documents never write WorldState")
	exit.interact()
	_check(campaign.pending_spawn_point == &"marshal_porch", "Exit requests marshal porch")
	await scene_changed
	town = current_scene as BlackCreekExteriorController
	for i in 12:
		await physics_frame
	player = town.player
	_check(player.is_on_floor() and player.position.distance_to(BlackCreekLayout.PORCHES[&"marshal_porch"][0]) < 0.13,
		"Player settles on the marshal porch without hitting Boone or the facade")
	_check(campaign.pending_spawn_point == &"" and -player.camera.global_basis.z.z > 0.98,
		"Return consumes its marker and faces Main Street")
	_check(town._dawn_thought_timer == null, "Return does not replay the morning arrival thought")
	GameLocale.clear_test_override()
	quit(int(_fails > 0))

func _check_phase5b(office: Node, furnishings: Node) -> void:
	var stove := furnishings.find_child("CastIronStove", true, false) as MeshInstance3D
	var sheet_iron: StandardMaterial3D
	for i in stove.mesh.get_surface_count():
		if stove.mesh.surface_get_material(i).resource_name == "dw_stove_sheet_iron":
			sheet_iron = stove.get_surface_override_material(i) as StandardMaterial3D
	_check(sheet_iron != null and sheet_iron.albedo_texture != null and
		sheet_iron.albedo_texture.resource_path.ends_with("/surfaces/cast_iron_albedo.png"),
		"The heat shield and pipe use the separate fine iron finish")
	var grounds := furnishings.get_node("FrontOffice/FrontOfficeGrounding")
	var beams := grounds.find_children("Dusty Window Sunbeam*", "MeshInstance3D", false, false)
	var stove_bounds := stove.global_transform * stove.mesh.get_aabb()
	var clear := beams.size() == 2
	for beam: MeshInstance3D in beams:
		var bounds := beam.global_transform * beam.mesh.get_aabb()
		clear = clear and not bounds.intersects(stove_bounds) and is_equal_approx(bounds.end.z, -2.85)
	_check(clear, "Both short window shafts land before the stove without clipping its bounds")
	var long_shaft := false
	for piece: MeshInstance3D in furnishings.find_children("*", "MeshInstance3D", true, false):
		if piece.mesh is QuadMesh and is_equal_approx(piece.mesh.size.x, 4.2):
			long_shaft = true
	_check(not long_shaft, "No legacy 4.2 metre shafts")
	var environment := office.get_node("WorldEnvironment") as WorldEnvironment
	_check(environment.environment.ambient_light_energy <= 0.27, "Room ambient preserves deep corners")
	var sources := {"RoomTone": &"Ambience", "WindowWind": &"Ambience", "StoveFire": &"Ambience",
		"PaperFoley": &"Foley", "ExitLatch": &"Foley"}
	for source in sources:
		var sound := office.get_node_or_null("RoomAudio/" + source) as AudioStreamPlayer3D
		_check(sound != null and sound.stream != null and sound.bus == sources[source] and not sound.playing,
			"%s uses the %s bus without playing in headless" % [source, sources[source]])

func _check_targets_and_door(office: Node, player: PlayerController) -> void:
	var ray := player.get_node("Head/Camera3D/InteractionRay") as RayCast3D
	var spawn := player.transform
	var views := {
		"InquestDrawer1885": Vector3(0.57, 0.03, -0.58),
		"WantedBoard": Vector3(-0.95, 0.03, -3.03),
		"MarshalDeskBlotter": Vector3(-0.66, 0.03, -2.02),
		"LockedGunRack": Vector3(-1.31, 0.03, -2.23),
		"CalabooseGate": Vector3(0.0, 0.03, -0.93),
		"SheriffExit": Vector3(0.0, 0.03, -3.45),
	}
	for target_name in views:
		var target := office.get_node(target_name) as Interactable
		player.position = views[target_name]
		player.reset_physics_interpolation()
		await physics_frame
		await physics_frame
		await process_frame
		player.aim_at(target.global_position)
		ray.force_raycast_update()
		_check(ray.get_collider() == target, "%s is reachable by the standing ray" % target_name)
	var query := PhysicsRayQueryParameters3D.create(Vector3(0, 1.7, -4.13), Vector3(0, 1.7, -5.2), 1)
	var jamb := player.get_world_3d().direct_space_state.intersect_ray(query).get("collider") as StaticBody3D
	_check(jamb != null and jamb.name == "EntryDoorCollision", "The glazed doorway blocks physical passage before E")
	player.transform = spawn
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	await physics_frame
	await physics_frame
	await process_frame

func _wanted_texture(furnishings: Node) -> String:
	var sheet := furnishings.find_child("WantedBroadside", true, false) as MeshInstance3D
	if sheet == null:
		return ""
	var mat := sheet.get_active_material(0) as StandardMaterial3D
	return mat.albedo_texture.resource_path.get_file() if mat != null and mat.albedo_texture != null else ""

func _walk(player: PlayerController, point: Vector3, ticks: int) -> void:
	player.aim_at(Vector3(point.x, 1.56, point.z))
	Input.action_press("move_forward")
	for i in ticks:
		await physics_frame
		if player.position.z >= point.z - 0.12:
			break
	Input.action_release("move_forward")
	player.velocity = Vector3.ZERO

func _check(ok: bool, label: String) -> void:
	_fails += int(not ok)
	print("  %s: %s" % ["PASS" if ok else "FAIL", label])
