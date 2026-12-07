extends SceneTree

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("--- Starting Block 3 Spatial Polish Test Suite ---")
	var campaign := root.get_node_or_null("CampaignState") as CampaignStateStore
	var world := root.get_node_or_null("WorldState") as WorldStateStore
	var knowledge := root.get_node_or_null("KnowledgeState") as KnowledgeStateStore
	_check(campaign != null and world != null and knowledge != null, "Autoload stores available")
	if campaign == null or world == null or knowledge == null:
		quit(1)
		return

	# 1. Night Approach: well must NOT drink/mutate WorldState; saloon must stay dark
	GameLocale.lock_language_for_test("ru")
	campaign.reset_for_new_game()
	world.reset_for_new_game()
	knowledge.reset_for_new_game()
	campaign.phase = CampaignStateStore.PHASE_NIGHT_APPROACH
	campaign.pending_spawn_point = &"night_arrival"

	var night_town := load("res://scenes/town/black_creek_exterior.tscn").instantiate() as BlackCreekExteriorController
	night_town.enable_psx_rendering = false
	root.add_child(night_town)
	current_scene = night_town
	await process_frame

	var night_well_act := night_town.builder.get_town_interactable(&"town_well")
	_check(night_well_act != null, "Night Approach keeps TownWell interactable mounted")
	if night_well_act != null:
		_check("Осмотреть" in night_well_act.prompt_text, "Night Well prompt offers inspection (ru)")
		GameLocale.lock_language_for_test("en")
		night_town.refresh_locale()
		_check("Inspect" in night_well_act.prompt_text, "Night Well prompt offers inspection (en)")
		GameLocale.lock_language_for_test("ru")
		night_town.refresh_locale()
	if night_town.get_node_or_null("NightApproachIntro") != null:
		night_town.get_node("NightApproachIntro").queue_free()
		await process_frame
	night_town.builder.interactable_triggered.emit(&"town_well")
	await process_frame
	_check(not world.has_fact(&"drank_well_water") and not knowledge.knows(&"drank_well_water"),
		"Night Approach does not drink from TownWell or mutate WorldState")

	var night_interior_meshes := _group_meshes_in(night_town.builder, &"town_saloon_interior")
	_check(not night_interior_meshes.is_empty() and not _any_emissive(night_interior_meshes),
		"Saloon exterior interior glimpse stays unlit in NIGHT_APPROACH")
	night_town.queue_free()
	await process_frame

	# 2. Dawn Walk: saloon glass dark, interior unlit
	campaign.phase = CampaignStateStore.PHASE_DAWN_WALK
	campaign.pending_spawn_point = &"depot_south"
	var dawn_town := load("res://scenes/town/black_creek_exterior.tscn").instantiate() as BlackCreekExteriorController
	dawn_town.enable_psx_rendering = false
	root.add_child(dawn_town)
	current_scene = dawn_town
	await process_frame
	var dawn_interior_meshes := _group_meshes_in(dawn_town.builder, &"town_saloon_interior")
	var dawn_glass_meshes := _group_meshes_in(dawn_town.builder, &"town_saloon_glass")
	_check(not dawn_interior_meshes.is_empty() and not _any_emissive(dawn_interior_meshes),
		"Saloon exterior interior glimpse stays unlit in DAWN")
	_check(not dawn_glass_meshes.is_empty(), "Saloon exterior mounts town_saloon_glass")
	dawn_town.queue_free()
	await process_frame

	# 3. Daytime BlackCreekExterior: TownWell, FlintWagon, Saloon exterior glazing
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

	var well_node := town.find_child("TownWell", true, false) as Node3D
	_check(well_node != null, "TownWell is mounted in BlackCreekExterior")
	if well_node != null:
		_check(well_node.position.distance_to(BlackCreekLayout.WELL) < 0.05,
			"TownWell sits on north crossroads plaza at (5.2, 0.0, 17.6)")
		var well_min_y := _min_world_y(well_node)
		_check(absf(well_min_y) < 0.05, "TownWell mesh base is grounded near y=0 (min_y=%.3f)" % well_min_y)
		_check(well_node.get_node_or_null("WellCribCollision") is StaticBody3D,
			"TownWell carries WellCribCollision StaticBody3D")

	var well_act := town.builder.get_town_interactable(&"town_well")
	_check(well_act != null, "TownWell exposes town_well Interactable")
	if well_act != null:
		_check("Выпить" in well_act.prompt_text, "Daytime TownWell prompt localized to RU")
		GameLocale.lock_language_for_test("en")
		town.refresh_locale()
		_check("Drink" in well_act.prompt_text, "Daytime TownWell prompt localized to EN")
		GameLocale.lock_language_for_test("ru")
		town.refresh_locale()

	var toast := town.get_node_or_null("CaseNotebookToast") as CaseNotebookToast
	_check(toast != null, "BlackCreekExterior mounts CaseNotebookToast")
	campaign.intoxication_level = 0.50
	town.builder.interactable_triggered.emit(&"town_well")
	await process_frame
	_check(world.has_fact(&"drank_well_water") and knowledge.knows(&"drank_well_water"),
		"Drinking from TownWell sets drank_well_water in WorldState and KnowledgeState")
	_check(campaign.intoxication_level < 0.40, "Drinking from TownWell slightly steadies intoxication")
	_check(toast != null and toast.last_notified_fact == &"drank_well_water",
		"Drinking from TownWell triggers CaseNotebookToast")

	var trough := town.builder.get_town_interactable(&"horse_trough")
	await physics_frame
	var ray := PhysicsRayQueryParameters3D.create(BlackCreekLayout.TROUGH + Vector3(0, 1.48, -1.8),
		BlackCreekLayout.TROUGH + Vector3.UP * 0.63, 3)
	ray.collide_with_areas = true
	var hit := town.get_world_3d().direct_space_state.intersect_ray(ray)
	_check(trough != null and hit.get("collider") == trough, "Street-side interaction ray reaches the horse trough")
	if trough != null:
		campaign.intoxication_level = 0.50
		trough.interact()
		await process_frame
		_check(campaign.intoxication_level < 0.40, "Splashing at the horse trough steadies intoxication")

	var wagon_node := town.find_child("FlintWagon", true, false) as Node3D
	_check(wagon_node != null, "FlintWagon is mounted in BlackCreekExterior")
	if wagon_node != null:
		_check(wagon_node.position.distance_to(BlackCreekLayout.WAGON) < 0.05,
			"FlintWagon sits on south street side at (14.2, 0.0, 26.2)")
		var wagon_min_y := _min_world_y(wagon_node)
		_check(absf(wagon_min_y) < 0.04, "FlintWagon wheels/props sit flush at y=0 (min_y=%.3f)" % wagon_min_y)
		_check(wagon_node.get_node_or_null("WagonBodyCollision") is StaticBody3D
			and wagon_node.get_node_or_null("WagonCounterCollision") is StaticBody3D,
			"FlintWagon carries body and counter colliders")

	var wagon_act := town.builder.get_town_interactable(&"flint_wagon")
	_check(wagon_act != null, "FlintWagon exposes flint_wagon Interactable")
	if wagon_act != null:
		_check("Флинта" in wagon_act.prompt_text, "FlintWagon prompt localized to RU")
		GameLocale.lock_language_for_test("en")
		town.refresh_locale()
		_check("Flint" in wagon_act.prompt_text, "FlintWagon prompt localized to EN")
		GameLocale.lock_language_for_test("ru")
		town.refresh_locale()

	town.builder.interactable_triggered.emit(&"flint_wagon")
	await process_frame
	_check(town.document_viewer.is_open() and town.document_viewer.get_current_doc_id() == "town_flint_wagon",
		"Inspecting FlintWagon opens town_flint_wagon DocumentViewer")
	_check(knowledge.knows(&"inspected_flint_wagon") and not world.has_fact(&"inspected_flint_wagon"),
		"Inspecting FlintWagon learns inspected_flint_wagon in KnowledgeState only")
	_check(toast != null and toast.last_notified_fact == &"inspected_flint_wagon",
		"Inspecting FlintWagon triggers CaseNotebookToast")
	town.document_viewer.close_document()
	await process_frame
	_check(not town.player.is_movement_locked, "Closing FlintWagon placard unlocks player movement")

	GameLocale.lock_language_for_test("ru")
	var nb_ru := CaseNotebook.build_text(knowledge, campaign)
	_check("Привкус меди" in nb_ru and "Флинта" in nb_ru,
		"CaseNotebook surfaces TownWell and FlintWagon clues (ru)")
	GameLocale.lock_language_for_test("en")
	var nb_en := CaseNotebook.build_text(knowledge, campaign)
	_check("Taste of copper" in nb_en and "Flint's wagon" in nb_en,
		"CaseNotebook surfaces TownWell and FlintWagon clues (en)")
	GameLocale.lock_language_for_test("ru")

	# Verify exterior saloon material groups & Print_saloon continuity
	var day_glass := _group_meshes_in(town.builder, &"town_saloon_glass")
	var day_upper := _group_meshes_in(town.builder, &"town_saloon_upper_window")
	var day_interior := _group_meshes_in(town.builder, &"town_saloon_interior")
	_check(not day_glass.is_empty() and _all_transparent_glass(day_glass),
		"Saloon exterior lower panes keep TRANSPARENCY_ALPHA with alpha < 0.6 in DAY_CLEAR")
	_check(not day_upper.is_empty() and not _any_emissive(day_upper),
		"Saloon exterior upper windows remain cool non-emissive glass in DAY_CLEAR")
	_check(not day_interior.is_empty() and _any_emissive(day_interior),
		"Saloon exterior interior glimpse glows warmly in DAY_CLEAR")
	var saloon_ext := town.builder.find_child("CopperMuleSaloon", true, false)
	var blade_prints := saloon_ext.find_children("Print_saloon*", "MeshInstance3D", true, false) if saloon_ext != null else []
	_check(blade_prints.size() >= 1,
		"CopperMuleSaloon keeps Print_saloon* nodes intact for StreetLife blade sway (got %d)" % blade_prints.size())

	town.queue_free()
	await process_frame

	# 4. Saloon Interior: open vestibule, translucent glazing, sunlit diorama, bounded budgets
	var saloon := load("res://scenes/town/interiors/copper_mule_saloon.tscn").instantiate() as Node3D
	root.add_child(saloon)
	current_scene = saloon
	await process_frame

	_check(saloon.find_child("Vestibule backing", true, false) == null,
		"Saloon interior removed opaque Vestibule backing slab")
	_check(saloon.get_node_or_null("DoorwayBarrier") is StaticBody3D
		and saloon.get_node_or_null("SaloonExit") is Interactable,
		"Saloon interior preserves DoorwayBarrier collider and SaloonExit")

	var glass_nodes := saloon.find_children("Drawn cylinder glass*", "MeshInstance3D", true, false)
	_check(glass_nodes.size() >= 2 and _all_transparent_glass(glass_nodes, 0.5),
		"Saloon interior front shop windows use translucent glass (count=%d)" % glass_nodes.size())

	var diorama := saloon.get_node_or_null("SaloonStreetDiorama") as Node3D
	_check(diorama != null, "Saloon interior mounts SaloonStreetDiorama")
	if diorama != null:
		_check(diorama.get_node_or_null("DioramaSkyMountains") != null
			and diorama.get_node_or_null("DioramaWellRoof") != null
			and diorama.get_node_or_null("DioramaAssayOffice") != null,
			"SaloonStreetDiorama shows sky/mountains, TownWell silhouette, and Brick Assay Office")
		_check(saloon.find_children("SaloonSunbeam*", "MeshInstance3D", true, false).size() >= 3,
			"Saloon interior mounts 3 slanted window/door sunbeam shafts")

	var mm_count := saloon.find_children("*", "MultiMeshInstance3D", true, false).size()
	var mesh_count := saloon.find_children("*", "MeshInstance3D", true, false).size()
	_check(mm_count >= 14 and mesh_count < 320,
		"Saloon interior preserves MultiMesh (%d >= 14) and MeshInstance3D (%d < 320) budgets" % [mm_count, mesh_count])

	saloon.queue_free()
	var host := saloon.get_parent().get_parent() if saloon.get_parent() != null else null
	if host is SubViewportContainer:
		host.queue_free()
	await process_frame
	campaign.reset_for_new_game()
	world.reset_for_new_game()
	knowledge.reset_for_new_game()
	GameLocale.clear_test_override()
	print("Block 3 tests: %d PASS, %d FAIL" % [_total_checks - _failures, _failures])
	quit(int(_failures > 0))


var _total_checks := 0


func _check(ok: bool, desc: String) -> void:
	_total_checks += 1
	_failures += int(not ok)
	print("  %s: %s" % ["PASS" if ok else "FAIL", desc])


func _group_meshes_in(root_node: Node, group_name: StringName) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for mi in root_node.find_children("*", "MeshInstance3D", true, false):
		if mi.is_in_group(group_name):
			out.append(mi as MeshInstance3D)
	return out


func _any_emissive(meshes: Array) -> bool:
	for mi in meshes:
		if mi is MeshInstance3D and (mi as MeshInstance3D).material_override is StandardMaterial3D:
			if ((mi as MeshInstance3D).material_override as StandardMaterial3D).emission_enabled:
				return true
	return false


func _all_transparent_glass(meshes: Array, max_alpha: float = 0.6) -> bool:
	if meshes.is_empty():
		return false
	for mi in meshes:
		if not (mi is MeshInstance3D):
			return false
		var mat := (mi as MeshInstance3D).material_override as StandardMaterial3D
		if mat == null or mat.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA or mat.albedo_color.a >= max_alpha:
			return false
	return true


func _min_world_y(root_node: Node3D) -> float:
	var min_y := INF
	for node in root_node.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		var aabb: AABB = mi.global_transform * mi.get_aabb()
		min_y = minf(min_y, aabb.position.y)
	return min_y
