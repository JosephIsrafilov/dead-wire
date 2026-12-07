extends SceneTree

const L := preload("res://scripts/town/black_creek_layout.gd")
const HILLS := preload("res://scripts/town/black_creek_hillside.gd")
const RAIL := preload("res://scripts/town/black_creek_rail_layout.gd")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	campaign.reset_for_new_game()
	campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
	var town := (load("res://scenes/town/black_creek_exterior.tscn") as PackedScene).instantiate() as BlackCreekExteriorController
	root.add_child(town)
	await physics_frame
	await physics_frame
	var builder := town.builder
	check(L.AVENUE_HALF_WIDTH * 2.0 >= 10.0 and L.AVENUE_HALF_WIDTH * 2.0 <= 11.5, "Avenue width is 10.5 m")
	check(RAIL.DEPOT_ORIGIN == Vector3(0, 0, -9.5) and RAIL.MAIN_LINE_Z == -18, "Night 1 rail datum is unchanged")
	var buildings := ["kowalski_blacksmith", "chronicle_print_shop", "bcw_assay_office", "stone_calaboose",
		"copper_mule", "miller_mercantile", "crane_clinic", "HargroveBoardingHouse"]
	var bounds: Array[AABB] = []
	for name in buildings:
		var model := builder.find_child(name, true, false) as Node3D
		var box := AABB()
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			if mesh.visible:
				var part := mesh.global_transform * mesh.get_aabb()
				box = box.merge(part) if box.has_volume() else part
		check(box.has_volume(), "Authored shell present: " + name)
		bounds.append(box)
	for a in bounds.size():
		for b in range(a + 1, bounds.size()):
			check(not bounds[a].intersects(bounds[b]), "Shells clear: %s / %s" % [buildings[a], buildings[b]])
	var entries := {&"saloon_door": &"saloon_porch", &"chapel_door": &"chapel_porch", &"calaboose_door": &"marshal_porch",
		&"mercantile_door": &"mercantile_porch", &"assay_door": &"assay_porch", &"chronicle_door": &"chronicle_porch",
		&"clinic_door": &"clinic_porch", &"boarding_door": &"boarding_house_porch"}
	var space := town.player.get_world_3d().direct_space_state
	for id in entries:
		var target := builder.get_town_interactable(id)
		var porch: Vector3 = L.BOARDING_PORCH if id == &"boarding_door" else L.PORCHES[entries[id]][0]
		var ground := PhysicsRayQueryParameters3D.create(porch + Vector3.UP * 0.22, porch - Vector3.UP * 0.22, 1)
		ground.exclude = [town.player.get_rid()]
		check(not space.intersect_ray(ground).is_empty(), "Porch has real tread: " + id)
		var eye := porch + Vector3.UP * 1.56
		var ray := PhysicsRayQueryParameters3D.create(eye, target.global_position, 3)
		ray.collide_with_areas = true
		ray.exclude = [town.player.get_rid()]
		check(space.intersect_ray(ray).get("collider") == target, "Door is reachable from porch: " + id)
	var rocker := builder.find_child("PorchRockingChair", true, false) as Node3D
	var clara := town.find_child("ClaraHargrove", true, false) as TownNpcActor
	check(rocker.global_position.is_equal_approx(clara.global_position) and clara.rocking_enabled
		and clara.external_rock_pivot == builder.get_clara_rocking_pivot(), "Clara and rocker share the same porch pose")
	var bridge := builder.find_child("TimberCreekBridge", true, false) as Node3D
	check(bridge.global_position == L.BRIDGE and L.CLINIC.x > L.CREEK_X + 6.37 and L.BOARDING.x > L.CREEK_X + 6.37,
		"Bridge on the avenue joins both eastern residences")
	var slope := rad_to_deg(atan((L.CHAPEL_ORIGIN.y - 0.081) / (L.CHAPEL_PATH_END_Z - L.CHAPEL_PATH_START_Z)))
	check(L.CHAPEL_ORIGIN.y >= 2.0 and slope <= 16.0 and builder.find_child("ChapelRisingPath", true, false) != null,
		"Chapel path reaches raised terrace at %.2f degrees" % slope)
	for p in [Vector2(0, -64), Vector2(-72, 16), Vector2(78, 24), Vector2(0, 79)]:
		check(HILLS.mesh_grade(p.x, p.y) > 5.0, "Foothill rises on basin side %s" % p)
	var hillside := builder.get_node("HillsideBackdrop")
	var cottage_count := 0
	for cottage: Node3D in hillside.get_children():
		if cottage.scene_file_path.begins_with("res://assets/models/town/black_creek_cottage_"):
			cottage_count += 1
			var clearance := absf(cottage.global_position.x - L.CREEK_X)
			check(clearance >= 10.0, "Background cottage clears creek by %.2f m" % clearance)
	check(cottage_count == 4, "All four background cottages were checked")
	var bank := hillside.get_node("chapel_steeple/ChurchyardBank") as CSGBox3D
	for x_sign in [-1.0, 1.0]:
		for z_sign in [-1.0, 1.0]:
			var corner := bank.to_global(bank.size * Vector3(0.5 * x_sign, -0.5, 0.5 * z_sign))
			check(corner.y < maxf(0.0, HILLS.mesh_grade(corner.x, corner.z)),
				"Churchyard stone meets the hillside at corner %s" % corner)
	check_wind(builder, check)
	town.queue_free()
	await process_frame
	quit(int(failures > 0))

func check(ok: bool, message: String) -> void:
	print(("  PASS: " if ok else "  FAIL: ") + message)
	failures += int(not ok)

static func check_wind(builder: Node3D, expect: Callable) -> void:
	var life := builder.get_node("StreetLife")
	var boarding := builder.find_child("HargroveBoardingHouse", true, false) as Node3D
	var buildings := [boarding]
	for district in ["SouthBuildings", "NorthBuildings", "RailYardAndDepot"]:
		var group := builder.get_node(district)
		buildings.append(group)
		for child in group.get_children():
			if child is Node3D:
				buildings.append(child)
	var rest: Dictionary = {}
	for building: Node3D in buildings:
		rest[building] = building.rotation
	var moved: Dictionary = {}
	var buildings_still := true
	var lanterns: Array[Node] = builder.get_tree().get_nodes_in_group(&"town_swing_lantern").filter(
		func(node: Node) -> bool: return builder.is_ancestor_of(node) and node in life._lanterns)
	for tick in 10:
		life._process(0.5)
		for building: Node3D in rest:
			buildings_still = buildings_still and building.rotation == rest[building]
		for lantern: Node3D in lanterns:
			var tilt: float = lantern.rotation.distance_to(life._lantern_rest[life._lanterns.find(lantern)])
			if tilt > 0.0001 and tilt < 0.025:
				moved[lantern] = true
	expect.call(boarding.rotation == Vector3.ZERO, "Hargrove stays upright through ten wind ticks")
	expect.call(buildings_still, "Wind leaves every building transform alone")
	expect.call(not lanterns.is_empty() and moved.size() == lanterns.size() and life._lanterns.size() == lanterns.size(),
		"Only tagged lantern fixtures sway, each with a small amplitude")
