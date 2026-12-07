extends SceneTree

const TOWN := "res://scenes/town/black_creek_exterior.tscn"
const ROOMS := "res://scenes/town/interiors/"
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	create_timer(20.0).timeout.connect(func(): _check(false, "Scene transition timed out"); quit(1))
	GameLocale.lock_language_for_test("en")
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	var knowledge := root.get_node("KnowledgeState") as KnowledgeStateStore
	var world := root.get_node("WorldState") as WorldStateStore
	campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
	var town := load(TOWN).instantiate() as BlackCreekExteriorController
	town.enable_psx_rendering = false
	root.add_child(town)
	current_scene = town
	await _check_access(town, campaign, knowledge)
	for address in _addresses():
		var path := ROOMS + str(address[1]) + ".tscn"
		if not _check(ResourceLoader.exists(path), "Scene exists: " + path):
			continue
		town.builder.get_town_interactable(address[0]).interact()
		await scene_changed
		var room := current_scene
		if not _check(room.scene_file_path == path, "Daytime street door opens " + str(address[1])):
			break
		await physics_frame
		await physics_frame
		var player := room.get_node("Player") as PlayerController
		var viewer := room.get_node("DocumentViewer") as DocumentViewer
		var targets: Array = room.targets.values()
		_check(targets.size() == 5, "Exactly five furnished-room targets")
		if address[1] == "miller_mercantile":
			_check_miller_circulation(player, room.furnishings.stances)
		if address[1] == "bcw_assay_office":
			_check_assay_circulation(player, room.furnishings.stances)
			var facts := world.snapshot()
			for day in [1, 2]:
				campaign.day_index = day
				for id in ["WaterReport1885", "PaymasterLedger"]:
					room.targets[id].interact()
					_check(not viewer.is_open() and not player.is_movement_locked
						and room.thoughts.get_current_text().contains("Hands off"), "Sterling guards %s on Day %d" % [id, day])
			_check(not knowledge.knows(&"read_bcw_assay_water_report") and not knowledge.knows(&"read_bcw_wages_ledger")
				and facts == world.snapshot(), "No unauthorized reading in either store")
			campaign.day_index = 3
		var index := 0
		for body: Interactable in targets:
			var english := body.prompt_text
			GameLocale.lock_language_for_test("ru")
			room.refresh_locale()
			_check(not body.prompt_text.is_empty() and body.prompt_text != english, "RU prompt: " + str(body.name))
			GameLocale.lock_language_for_test("en")
			room.refresh_locale()
			_check(body.prompt_text == english, "EN prompt restored: " + str(body.name))
			var origin: Vector3 = room.furnishings.stances[index]
			player.global_position = origin
			player.aim_at(body.global_position)
			player.reset_physics_interpolation()
			await physics_frame
			await physics_frame
			await process_frame
			# process_frame is emitted before the top-level camera follows the teleported body.
			await process_frame
			var ray := player.get_node("InteractionController").interaction_ray as RayCast3D
			ray.force_raycast_update()
			_check(ray.get_collider() == body, "Physical player ray reaches %s (hit %s)" % [body.name, ray.get_collider()])
			var wallet := campaign.wallet_cents
			body.interact()
			if body.name == &"CleanOil":
				_check(campaign.wallet_cents == wallet - 35 and knowledge.knows(&"bought_clean_lamp_oil"),
					"Oil uses the shared purchase ledger and learns the fact")
				_check(room.hud_label.text.contains(CampaignStateStore.format_cents(campaign.wallet_cents)),
					"Wallet HUD updates synchronously")
			if viewer.is_open():
				_check(player.is_movement_locked and room.is_world_view_blocked(), "Reading blocks world input")
				viewer.close_document()
				_check(not player.is_movement_locked, "Putting the document away restores movement")
			index += 1
		_check(campaign.pending_spawn_point == address[2], "Exit requests the matching porch")
		await scene_changed
		town = current_scene as BlackCreekExteriorController
		for tick in 35:
			await physics_frame
		_check(town.player.is_on_floor() and town.player.position.y > 0.20, "Return settles on the boardwalk")
		_check(campaign.pending_spawn_point.is_empty() and town._returned_from_interior, "No duplicate morning thought")
	GameLocale.clear_test_override()
	quit(int(failures > 0))

func _check_miller_circulation(player: PlayerController, stances: Array[Vector3]) -> void:
	# Sweep the actual gameplay capsule, not a centre-point ray. It must be possible
	# to circle the island in both aisles and approach all of the original stances.
	var postal_aisle := Vector3(1.65,.045,1.15)
	_check(not player.test_move(Transform3D(Basis.IDENTITY, postal_aisle), Vector3(0,0,1.50)),
		"Miller capsule clears the postal sorting cabinet along the east aisle")
	var fork := Vector3(0,.045,-.93)
	var west := Vector3(-1.25,.045,1.19)
	var east := Vector3(1.13,.045,1.19)
	var northwest := Vector3(-1.25,.045,4.00)
	var northeast := Vector3(1.13,.045,4.00)
	var route := [Vector3(0,.045,-3.64), fork, Vector3(0,.045,1.19), west, northwest, northeast, east,
		Vector3(0,.045,1.19)]
	for i in route.size() - 1:
		var from: Vector3 = route[i]
		var to: Vector3 = route[i+1]
		_check(not player.test_move(Transform3D(Basis.IDENTITY, from), to-from),
			"Miller capsule clears island leg %d: %s -> %s" % [i+1, from, to])
	for i in stances.size():
		var from := fork
		var to := Vector3(stances[i].x,.045,stances[i].z)
		_check(not player.test_move(Transform3D(Basis.IDENTITY, from), to-from),
			"Miller capsule reaches interaction stance %d from the central aisle" % (i+1))

func _check_assay_circulation(player: PlayerController, stances: Array[Vector3]) -> void:
	var entry := Vector3(0,.058,-3.68)
	var aisle := Vector3(0,.058,-1.20)
	var bend := Vector3(0,.058,2.35)
	var cashier := Vector3(1.50,.058,2.35)
	var sterling := Vector3(-.59,.058,3.53)
	for leg in [[entry,aisle],[aisle,bend],[bend,cashier],[bend,sterling]]:
		var origin: Vector3 = leg[0]
		var destination: Vector3 = leg[1]
		_check(not player.test_move(Transform3D(Basis.IDENTITY,origin),destination-origin),
			"BCW gameplay capsule reaches %s from %s" % [destination,origin])
	for i in stances.size():
		var origin := cashier if i == 3 else aisle
		var destination := Vector3(stances[i].x,.058,stances[i].z)
		_check(not player.test_move(Transform3D(Basis.IDENTITY,origin),destination-origin),
			"BCW gameplay capsule clears target approach %d" % (i+1))
	var public_side := Vector3(2.04,.058,-.31)
	_check(player.test_move(Transform3D(Basis.IDENTITY,public_side),Vector3(0,0,1.87)),
		"Cashier cage blocks walking through the wicket, not the side aisle")

func _addresses() -> Array:
	return [[&"mercantile_door", "miller_mercantile", &"mercantile_porch"],
		[&"assay_door", "bcw_assay_office", &"assay_porch"]]

func _check_access(town: BlackCreekExteriorController, campaign: CampaignStateStore,
		knowledge: KnowledgeStateStore) -> void:
	var door := town.builder.get_town_interactable(&"mercantile_door")
	door.interact()
	_check(door.prompt_text == "Knock" and town.door_knock.is_pending() and not town._transitioning,
		"Miller sorts mail behind a locked Day 1 door")
	town.door_knock.cancel()
	var merchant := town.builder.get_node("SouthBuildings/MillerMercantile")
	_check_miller_sightlines(town, merchant)
	for sale in [["MillerOilStand", 35, &"clean_lamp_oil", &"bought_clean_lamp_oil"],
			["MillerTobaccoStand", 15, &"pipe_tobacco", &"bought_pipe_tobacco"]]:
		var target := merchant.get_node(sale[0] + "/SupplyInteraction") as Interactable
		var player := town.player
		player.global_position = Vector3(target.global_position.x, 0.03, target.global_position.z - 1.50)
		player.aim_at(target.global_position)
		player.reset_physics_interpolation()
		await physics_frame
		await physics_frame
		await process_frame
		await process_frame
		var ic := player.get_node("InteractionController") as InteractionController
		ic._update_target(true)
		_check(ic.current_target == target, "Standing ray reaches the Miller porch sale: %s" % sale[2])
		var wallet := campaign.wallet_cents
		target.interact()
		_check(campaign.wallet_cents == wallet - sale[1] and campaign.has_pocket_item(sale[2])
			and knowledge.knows(sale[3]), "Day 1 buys %s outside at the listed price" % sale[2])
		# Retain the independent interior-purchase contract below.
		campaign.pocket_items.erase(sale[2])
	campaign.day_index = 2
	town.refresh_locale()
	_check(door.prompt_text == "Enter Miller & Sons", "Miller reopens on Day 2")


func _check_miller_sightlines(town: BlackCreekExteriorController, shop: Node3D) -> void:
	var oil := shop.get_node("MillerOilStand")
	var tobacco := shop.get_node("MillerTobaccoStand")
	var caption := oil._counter_sign as Label3D
	var rail := oil.get_node("Counter price rail") as MeshInstance3D
	var eye := BlackCreekLayout.MERCANTILE + Vector3(-3.18, 1.56, -9.65)
	var geometry: Array[Dictionary] = []
	for node in town.find_children("*", "GeometryInstance3D", true, false):
		if not node.is_visible_in_tree():
			continue
		if node is MeshInstance3D and node.mesh != null:
			geometry.append({"node": node, "mesh": node.mesh, "poses": [node.global_transform]})
		elif node is MultiMeshInstance3D and node.multimesh != null and node.multimesh.mesh != null:
			var batch: MultiMesh = node.multimesh
			var count := batch.instance_count if batch.visible_instance_count < 0 else batch.visible_instance_count
			var poses: Array[Transform3D] = []
			for i in count:
				poses.append(node.global_transform * batch.get_instance_transform(i))
			geometry.append({"node": node, "mesh": batch.mesh, "poses": poses})
	for locale in ["ru", "en"]:
		GameLocale.lock_language_for_test(locale)
		oil.refresh_locale()
		tobacco.refresh_locale()
		var ink := rail.global_transform.affine_inverse() * caption.global_transform * caption.get_aabb()
		var stock := rail.get_aabb()
		_check(ink.position.x > stock.position.x and ink.end.x < stock.end.x
			and ink.position.y > stock.position.y and ink.end.y < stock.end.y, "Price rail fits in " + locale)
		for label: Label3D in (oil.find_children("*", "Label3D", true, false)
				+ tobacco.find_children("*", "Label3D", true, false)):
			var bounds := label.get_aabb()
			var blockers := PackedStringArray()
			for fraction in [0.07, 0.285, 0.5, 0.715, 0.93]:
				var point := label.to_global(bounds.position + bounds.size * Vector3(fraction, 0.5, 0.5))
				var hit := _first_label_occluder(geometry, eye, point)
				if not hit.is_empty():
					blockers.append(hit)
			_check(blockers.is_empty(), "%s: all five rays clear for %s (%s)" % [locale, label.text, blockers])

func _first_label_occluder(geometry: Array[Dictionary], eye: Vector3, point: Vector3) -> String:
	for item in geometry:
		var mesh: Mesh = item.mesh
		var bounds := mesh.get_aabb().grow(0.0001)
		for pose: Transform3D in item.poses:
			if absf(pose.basis.determinant()) < 0.000001:
				continue
			var inverse := pose.affine_inverse()
			var from := inverse * eye
			var to := inverse * point
			if bounds.intersects_segment(from, to) == null:
				continue
			var faces := mesh.get_faces()
			for i in range(0, faces.size(), 3):
				if Geometry3D.segment_intersects_triangle(from, to, faces[i], faces[i+1], faces[i+2]) != null:
					return str(item.node.get_path())
	return ""

func _check(ok: bool, message: String) -> bool:
	failures += int(not ok)
	print("  %s: %s" % ["PASS" if ok else "FAIL", message])
	return ok
