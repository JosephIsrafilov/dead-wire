class_name TownArchitectureBuilder
extends Node3D

## Procedurally assembles the 140x75 m 1890 Colorado mining-railroad town of
## Black Creek, with authored street treads and M1's northern rail alignment.

signal interactable_triggered(id: StringName)
signal creek_waded()

# M1's office axes are the west room datum; the main line stays shared with MineYard.
const RAIL_LAYOUT := preload("res://scripts/town/black_creek_rail_layout.gd")
const DEPOT_ORIGIN := RAIL_LAYOUT.DEPOT_ORIGIN
const DEPOT_DOOR := Vector3(-1.6, 1.42, 2.51)
const DEPOT_SOUTH_SPAWN := DEPOT_ORIGIN + Vector3(-1.6, 0.30, 3.70)
const FONT_REG := preload("res://assets/fonts/oldstandard/OldStandardTT-Regular.ttf")

const TELEGRAPH_LINES := preload("res://scripts/town/black_creek_telegraph_lines.gd")
const HILLSIDE := preload("res://scripts/town/black_creek_hillside.gd")
## Low shelf on the southwest edge, inside the playable valley.
const CHAPEL_ORIGIN := BlackCreekLayout.CHAPEL_ORIGIN
const STREET_DRESSING := preload("res://scripts/town/black_creek_street_dressing.gd")
const STREET_SIGNS := preload("res://scripts/town/black_creek_street_signs.gd")
const FACADE_FINISHES := preload("res://scripts/town/town_facade_materials.gd")
const HARGROVE_SCENE := preload("res://assets/models/town/hargrove_boarding_house_psx.glb")
const HARGROVE_SIGN_RU := preload("res://assets/models/town/hargrove_canopy_sign_ru.png")
const HARGROVE_SIGN_EN := preload("res://assets/models/town/hargrove_canopy_sign_en.png")
const INTERIOR_DOORS := preload("res://scripts/town/town_interior_doors.gd")
const PORCH_ROCKER_SCENE := preload("res://assets/models/town/porch_rocking_chair.glb")
const GROUND_SHADER := preload("res://materials/shaders/black_creek_ground.gdshader")
const CREEK := preload("res://scripts/town/black_creek_waterway.gd")
const LOCO_SCENE := preload("res://assets/models/dawn_train/no17.glb")
const COACH_SCENE := preload("res://assets/models/dawn_train/passenger_coach.glb")

var _mats: Dictionary = {}
var _sign_labels: Array[Dictionary] = []
var _interactables: Dictionary = {}
var _night_approach_mode: bool = false
var _yard_locomotive: Node3D
var _yard_coach: Node3D
var _street: Node3D
var _street_signs: Node3D
var _clara_rock_pivot: Node3D = null
var _hargrove_sign_mat: StandardMaterial3D = null

func set_night_approach_mode(enabled: bool) -> void:
	_night_approach_mode = enabled
	refresh_locale()
	if enabled:
		set_approach_train_time(0.0)

func set_approach_train_time(seconds: float) -> void:
	var x := 27.0 - 8.5 * seconds
	_yard_locomotive.position.x = x
	_yard_coach.position.x = x + 13.0
	for car in [_yard_locomotive, _yard_coach]:
		car.rotation.y = PI
		car.visible = x > -92.0

func build_town(night_approach: bool = false) -> void:
	if get_child_count() > 0:
		return
	_street = STREET_DRESSING.new()
	_street.name = "StreetDressing"
	add_child(_street)
	_build_ground_and_road()
	_street.build()
	CREEK.new().build(self, _street)
	_build_rail_yard_and_depot()
	_build_telegraph_poles_and_lamps()
	_build_south_main_street_buildings()
	_build_north_main_street_buildings()
	_build_plaza_landmarks()
	_street_signs = STREET_SIGNS.new()
	_street_signs.name = "StreetSigns"
	add_child(_street_signs)
	_street_signs.build(_street.timber)
	_static_box(_street_signs, "NewspaperStand", BlackCreekLayout.NEWS_STAND + Vector3.UP * 0.35,
		Vector3(0.78, 0.70, 0.43))
	_static_box(_street_signs, "Guidepost", BlackCreekLayout.GUIDEPOST + Vector3.UP * 1.15, Vector3(0.17, 2.30, 0.17))
	var paper := _add_interactable(_street_signs, &"chronicle_paper",
		BlackCreekLayout.NEWS_STAND + Vector3(0, 0.75, 0.2),
		Vector3(0.84, 0.48, 0.44))
	paper.collision_layer = 2
	paper.collision_mask = 0
	_build_south_hillside_backdrop()
	BlackCreekLayout.build_world_bounds(self)
	preload("res://scripts/town/town_exterior_foundation_polish.gd").mount(self)
	var life := preload("res://scripts/town/black_creek_street_life.gd").new()
	life.name = "StreetLife"
	add_child(life)
	life.build(self, _yard_locomotive, DEPOT_ORIGIN, night_approach)
	refresh_locale()

func refresh_locale(watch_confirmation_armed := false) -> void:
	if _street_signs != null:
		_street_signs.refresh_locale()
	for entry in _sign_labels:
		var label := entry["label"] as Label3D
		label.text = GameLocale.pick(String(entry["ru"]), String(entry["en"]))
	if _hargrove_sign_mat != null:
		_hargrove_sign_mat.albedo_texture = HARGROVE_SIGN_RU if GameLocale.is_ru() else HARGROVE_SIGN_EN
	for id_key in _interactables:
		var act := _interactables[id_key] as Interactable
		if act == null:
			continue
		match id_key:
			&"boarding_door":
				act.prompt_text = GameLocale.pick("Войти в пансион Харгроув", "Enter Hargrove Boarding House")
			&"depot_door":
				refresh_depot_prompt(watch_confirmation_armed)
			&"depot_notices":
				act.prompt_text = GameLocale.pick("Прочитать объявления станции", "Read Station Noticeboard")
			&"mj_gate":
				act.prompt_text = GameLocale.pick("Осмотреть ворота ветки MJ", "Inspect MJ Spur Gate")
			&"smithy_door":
				act.prompt_text = GameLocale.pick("Постучать", "Knock")
			&"saloon_door", &"chapel_door", &"calaboose_door", &"mercantile_door", &"assay_door", \
					&"chronicle_door", &"clinic_door":
				var campaign := get_node_or_null("/root/CampaignState") as CampaignStateStore
				var knowledge := get_node_or_null("/root/KnowledgeState") as KnowledgeStateStore
				act.prompt_text = INTERIOR_DOORS.prompt(id_key, campaign, knowledge)
			&"clinic_plaque":
				act.prompt_text = GameLocale.pick("Осмотреть табличку врача", "Read Physician's Shingle")
			&"town_well":
				if _night_approach_mode:
					act.prompt_text = GameLocale.pick("Осмотреть городской колодец", "Inspect the Town Well")
				else:
					act.prompt_text = GameLocale.pick("Выпить воды из колодца", "Drink from the Town Well")
			&"flint_wagon":
				act.prompt_text = GameLocale.pick("Осмотреть повозку Флинта", "Inspect Flint's Elixir Wagon")
			&"horse_trough":
				act.prompt_text = GameLocale.pick("Умыться у конского корыта", "Splash Face at Water Trough")

static func can_report_for_night_watch(campaign: CampaignStateStore) -> bool:
	return campaign != null and campaign.phase == CampaignStateStore.PHASE_DAY_TOWN and campaign.day_index >= 1

func refresh_depot_prompt(confirmation_armed: bool) -> void:
	var door := get_town_interactable(&"depot_door")
	if door == null:
		return
	var campaign := get_node_or_null("/root/CampaignState") as CampaignStateStore
	if _night_approach_mode:
		door.prompt_text = GameLocale.pick("Войти на станцию", "Enter the Depot")
	elif not can_report_for_night_watch(campaign):
		door.prompt_text = GameLocale.pick("Дверь депо (Дневная смена)", "Depot Door (Day Watch)")
	elif confirmation_armed:
		door.prompt_text = GameLocale.pick("Подтвердить: начать ночную смену", "Confirm: Begin Night Watch")
	else:
		door.prompt_text = GameLocale.pick(
			"Заступить на ночную смену (дождаться 23:00)", "Report for Night Watch (Wait till 11:00 P.M.)")

func get_town_interactable(id: StringName) -> Interactable:
	return _interactables.get(id, null) as Interactable

func _mat(tex_name: String, uv_scale: Vector3 = Vector3.ONE, albedo_tint: Color = Color.WHITE) -> StandardMaterial3D:
	var key := "%s|%s|%s" % [tex_name, str(uv_scale), albedo_tint.to_html()]
	if _mats.has(key):
		return _mats[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	var tex := load("res://assets/textures/town_v1/" + tex_name) as Texture2D
	mat.albedo_texture = tex
	mat.albedo_color = albedo_tint
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_scale = uv_scale
	mat.roughness = 0.88
	_mats[key] = mat
	return mat

func _solid_mat(col: Color, rough: float = 0.85, metal: float = 0.0) -> StandardMaterial3D:
	var key := "solid|%s|%.2f|%.2f" % [col.to_html(), rough, metal]
	if _mats.has(key):
		return _mats[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = rough
	mat.metallic = metal
	_mats[key] = mat
	return mat

func _box(parent: Node3D, node_name: String, pos: Vector3, sz: Vector3, mat: Material,
		collide: bool = true, rot_deg: Vector3 = Vector3.ZERO) -> CSGBox3D:
	var b := CSGBox3D.new()
	b.name = node_name
	b.position = pos
	b.rotation_degrees = rot_deg
	b.size = sz
	b.material = mat
	b.use_collision = collide
	parent.add_child(b)
	return b

func _tread(parent: Node3D, node_name: String, center: Vector3, size: Vector3,
		mat: Material = null, surface: StringName = &"boardwalk") -> void:
	var body := _static_box(parent, node_name, center, size)
	body.add_to_group(&"street_tread")
	FootstepSurfaceResolver.tag(body, surface)
	if mat != null:
		_box(body, "Timber", Vector3.ZERO, size, mat, false)

func _street_deck(parent: Node3D, node_name: String, center: Vector3, size: Vector3,
		surface: StringName = &"boardwalk") -> void:
	var body := _static_box(parent, node_name, center, size)
	body.add_to_group(&"street_tread")
	FootstepSurfaceResolver.tag(body, surface)
	_street.build_deck(parent, center, size)

func _static_box(parent: Node3D, node_name: String, center: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = center
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)
	return body

## Phase B: a patch of ground that is a different material from the collider
## under it — the cinder and ballast bed the rails are laid in has no separate
## body of its own, so the strip is described here and read by the resolver.
func _surface_zone(parent: Node3D, zone_name: String, center: Vector3, size: Vector3,
		surface: StringName, priority: int = 0) -> FootstepSurfaceZone:
	var zone := FootstepSurfaceZone.new()
	zone.name = zone_name
	zone.surface = surface
	zone.zone_priority = priority
	zone.position = center
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	zone.add_child(shape)
	parent.add_child(zone)
	return zone

func _add_interactable(parent: Node3D, id: StringName, pos: Vector3, sz: Vector3) -> Interactable:
	var area := Interactable.new()
	area.name = String(id) + "_Interactable"
	area.position = pos
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = sz
	shape.shape = box
	area.add_child(shape)
	area.interacted.connect(func() -> void: interactable_triggered.emit(id))
	parent.add_child(area)
	_interactables[id] = area
	return area

func _build_ground_and_road() -> void:
	var g := Node3D.new()
	g.name = "GroundAndStreet"
	add_child(g)
	# The road and shoulder share one surface; old overlay slabs caught the capsule.
	var ground := ShaderMaterial.new()
	ground.shader = GROUND_SHADER
	ground.set_shader_parameter("road_color", preload("res://assets/textures/town_v2/road_albedo.png"))
	ground.set_shader_parameter("road_normal", preload("res://assets/textures/town_v2/road_normal.png"))
	ground.set_shader_parameter("road_rough", preload("res://assets/textures/town_v2/road_roughness.png"))
	ground.set_shader_parameter("clay_albedo", preload("res://assets/textures/town_v2/clay_albedo.png"))
	ground.set_shader_parameter("clay_normal", preload("res://assets/textures/town_v2/clay_normal.png"))
	ground.set_shader_parameter("slag_albedo", preload("res://assets/textures/town_v2/slag_albedo.png"))
	ground.set_shader_parameter("slag_roughness", preload("res://assets/textures/town_v2/slag_roughness.png"))
	ground.set_shader_parameter("rock_albedo", preload("res://assets/textures/town_v2/stone_albedo.png"))
	# Track and street datums the ground shader paints ballast and ruts from.
	ground.set_shader_parameter("main_track_z", RAIL_LAYOUT.MAIN_LINE_Z)
	ground.set_shader_parameter("depot_approach_x", 0.0)
	ground.set_shader_parameter("avenue_z", BlackCreekLayout.AVENUE_Z)
	ground.set_shader_parameter("avenue_half_width", BlackCreekLayout.AVENUE_HALF_WIDTH)
	ground.set_shader_parameter("creek_x", BlackCreekLayout.CREEK_X)
	ground.set_shader_parameter("stable_wear", _street.stable_wear())
	var west_edge := BlackCreekLayout.CREEK_X - BlackCreekLayout.CREEK_HALF_WIDTH
	var east_edge := BlackCreekLayout.CREEK_X + BlackCreekLayout.CREEK_HALF_WIDTH
	_box(g, "ValleyGroundWest", Vector3((west_edge - 114.0) * 0.5, -0.25, 10.0),
		Vector3(west_edge + 114.0, 0.5, 188.0), ground)
	_box(g, "ValleyGroundEast", Vector3((east_edge + 114.0) * 0.5, -0.25, 10.0),
		Vector3(114.0 - east_edge, 0.5, 188.0), ground)
	for band in FootstepSurfacePaint.cinder_bands(RAIL_LAYOUT.MAIN_LINE_Z) \
			+ FootstepSurfacePaint.rail_bands(RAIL_LAYOUT.MAIN_LINE_Z):
		_surface_zone(g, band["name"], band["center"], band["size"], band["surface"], band["priority"])
	_street_deck(g, "SouthBoardwalk", Vector3(-1.7, 0.15, BlackCreekLayout.SOUTH_WALK_Z), Vector3(60, 0.30, 2.8))
	_street_deck(g, "NorthBoardwalkWest",
		Vector3((BlackCreekLayout.DEPOT_LANE.x - 34.0) * 0.5, 0.15, BlackCreekLayout.NORTH_WALK_Z),
		Vector3(BlackCreekLayout.DEPOT_LANE.x + 34.0, 0.30, 2.6))
	_street_deck(g, "NorthBoardwalkEast",
		Vector3((26.0 + BlackCreekLayout.DEPOT_LANE.y) * 0.5, 0.15, BlackCreekLayout.NORTH_WALK_Z),
		Vector3(26.0 - BlackCreekLayout.DEPOT_LANE.y, 0.30, 2.6))
	for rx in [BlackCreekLayout.MERCANTILE.x, BlackCreekLayout.SALOON.x, 8.0, 19.0]:
		_street_deck(g, "SouthStep_%d" % roundi(rx), Vector3(rx, 0.075, BlackCreekLayout.SOUTH_WALK_Z - 1.78),
			Vector3(2.8, 0.15, 0.76), &"stairs")
	for rx in [BlackCreekLayout.SMITHY.x, BlackCreekLayout.CHRONICLE.x, BlackCreekLayout.ASSAY.x,
			BlackCreekLayout.MARSHAL.x]:
		_street_deck(g, "NorthStep_%d" % roundi(rx), Vector3(rx, 0.075, BlackCreekLayout.NORTH_WALK_Z + 1.68),
			Vector3(2.8, 0.15, 0.76), &"stairs")
	_street_deck(g, "EastEndStep", Vector3(28.3, 0.075, BlackCreekLayout.SOUTH_WALK_Z),
		Vector3(0.76, 0.15, 2.8), &"stairs")
	_street_deck(g, "NorthBoardwalkEndStep", Vector3(26.34, 0.075, BlackCreekLayout.NORTH_WALK_Z),
		Vector3(0.68, 0.15, 2.6), &"stairs")

	# Horse trough + hitching posts along South boardwalk edge
	for center: Vector3 in _street.HITCH_CENTERS:
		if center.z > 20.0:
			for side in [-1.1, 1.1]:
				_static_box(g, "HitchPost", center + Vector3(side, 0.48, 0), Vector3(0.14, 0.96, 0.14))
	var trough := Node3D.new()
	trough.name = "HorseTrough"
	trough.position = BlackCreekLayout.TROUGH
	g.add_child(trough)
	_static_box(trough, "TroughCollision", Vector3(0, 0.42, 0), Vector3(2.20, 0.84, 0.85))
	_add_interactable(trough, &"horse_trough", Vector3(0.0, 0.55, 0.0), Vector3(2.3, 1.0, 1.1))

func _build_rail_yard_and_depot() -> void:
	var y := Node3D.new()
	y.name = "RailYardAndDepot"
	add_child(y)
	var steel := _solid_mat(Color(0.24, 0.25, 0.28), 0.45, 0.7)
	var tie_mat := _mat("weathered_pine_128.png", Vector3(1.0, 1.0, 1.0), Color(0.55, 0.48, 0.42))

	var main_z: float = RAIL_LAYOUT.MAIN_LINE_Z
	_box(y, "MainRailSouth", Vector3(0.0, 0.06, main_z + 0.72), Vector3(150.0, 0.08, 0.08), steel, false)
	_box(y, "MainRailNorth", Vector3(0.0, 0.06, main_z - 0.72), Vector3(150.0, 0.08, 0.08), steel, false)
	var sleeper := BoxMesh.new()
	sleeper.size = Vector3(0.24, 0.06, 2.2)
	sleeper.material = tie_mat
	var ties := MultiMesh.new()
	ties.transform_format = MultiMesh.TRANSFORM_3D
	ties.mesh = sleeper
	ties.instance_count = 200
	for i in ties.instance_count:
		ties.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(-69.65 + i * 0.7, 0.025, main_z)))
	var sleepers := MultiMeshInstance3D.new()
	sleepers.multimesh = ties
	y.add_child(sleepers)

	# The same rolling stock parks west of the tower during the day.
	_yard_locomotive = LOCO_SCENE.instantiate() as Node3D
	_yard_locomotive.name = "ParkedTrain17"
	_yard_locomotive.position = Vector3(-34.0, 0.08, main_z)
	y.add_child(_yard_locomotive)
	var headlamp := SpotLight3D.new()
	headlamp.position = Vector3(3.12, 2.35, 0.0)
	headlamp.rotation = Vector3(-0.11, -PI * 0.5, 0.0)
	headlamp.light_color = Color(1.0, 0.83, 0.53)
	headlamp.light_energy = 4.1
	headlamp.spot_range = 23.0
	headlamp.spot_angle = 23.0
	headlamp.add_to_group(&"town_night_only")
	_yard_locomotive.add_child(headlamp)
	_yard_coach = COACH_SCENE.instantiate() as Node3D
	_yard_coach.name = "ParkedCoach17"
	_yard_coach.position = Vector3(-47.0, 0.08, main_z)
	y.add_child(_yard_coach)

	_build_depot(y, tie_mat)

	var tower := _add_model(y, "water_tower", Vector3(-24, 0, -14))
	for x in [-1.5, 1.5]:
		for z in [-1.5, 1.5]:
			_static_box(tower, "TimberLeg", Vector3(x, 2.5, z), Vector3(0.35, 5, 0.35))

	var mj := Node3D.new()
	mj.name = "MJSpurGate"
	mj.position = Vector3(21.0, 0.0, -26.0)
	y.add_child(mj)
	_add_model(mj, "mj_spur_gate")
	for x in [-2.21, 2.21]:
		_static_box(mj, "GatePost", Vector3(x, 1.25, 0), Vector3(0.36, 2.5, 0.36))
	_static_box(mj, "LockedSpan", Vector3(0, 1.14, 0.02), Vector3(4.12, 2.12, 0.17))
	_add_interactable(mj, &"mj_gate", Vector3(0.0, 1.2, 0.6), Vector3(3.4, 2.0, 1.6))

	var switch_lamp := Node3D.new()
	switch_lamp.name = "NightMJSwitchLamp"
	switch_lamp.position = Vector3(1.45, 0.0, -21.5)
	y.add_child(switch_lamp)
	_box(switch_lamp, "SwitchPost", Vector3(0, 0.72, 0), Vector3(0.11, 1.44, 0.11), _solid_mat(Color(0.16, 0.15, 0.14)))
	var red_glass := StandardMaterial3D.new()
	red_glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	red_glass.albedo_color = Color(0.96, 0.24, 0.14)
	red_glass.emission_enabled = true
	red_glass.emission = Color(0.95, 0.22, 0.14)
	red_glass.emission_energy_multiplier = 2.2
	_box(switch_lamp, "SwitchLens", Vector3(0, 1.52, 0), Vector3(0.16, 0.18, 0.16), red_glass, false)
	var switch_omni := OmniLight3D.new()
	switch_omni.position = Vector3(0, 1.55, 0)
	switch_omni.light_color = Color(0.96, 0.24, 0.14)
	switch_omni.light_energy = 0.85
	switch_omni.omni_range = 7.0
	switch_omni.shadow_enabled = false
	switch_omni.add_to_group(&"town_night_only")
	switch_lamp.add_child(switch_omni)

	var spur := PackedVector3Array([
		Vector3(-3.0, 0.065, main_z), Vector3(4.9, 0.065, -20.25),
		Vector3(15.3, 0.065, -23.0), Vector3(21.0, 0.065, -26.0),
		Vector3(24.0, 0.065, -33.0), Vector3(13.0, 0.065, -43.0),
	])
	for i in range(spur.size() - 1):
		var from := spur[i]
		var to := spur[i + 1]
		var yaw := atan2(to.x - from.x, to.z - from.z)
		var across := Vector3.RIGHT.rotated(Vector3.UP, yaw)
		var bed := _surface_zone(y, "SpurBallast%d" % i, (from + to) * 0.5,
			Vector3(3.4, 0.40, from.distance_to(to) + 0.25), &"ballast")
		bed.rotation.y = yaw
		for side in [-1.0, 1.0]:
			_box(y, "SpurRail", (from + to) * 0.5 + across * 0.72 * side,
				Vector3(0.07, 0.06, from.distance_to(to) + 0.22), steel, false,
				Vector3(0, rad_to_deg(yaw), 0))
		for step in range(1, ceili(from.distance_to(to) / 0.72)):
			var at := from.move_toward(to, step * 0.72) - Vector3.UP * 0.042
			_box(y, "SpurSleeper", at, Vector3(2.15, 0.06, 0.22), tie_mat, false,
				Vector3(0, rad_to_deg(yaw), 0))

	_add_model(y, "mine_headframe", Vector3(10, 0, -46))

func _build_depot(yard: Node3D, timber: Material) -> void:
	var plank := _mat("boardwalk_planks_128.png", Vector3(4.0, 1.5, 1.0), Color(0.72, 0.66, 0.60))
	var ramp_planks := _mat("boardwalk_planks_128.png", Vector3(4.0, 1.5, 1.0), Color(0.66, 0.59, 0.53))
	var depot := Node3D.new()
	depot.name = "BlackCreekDepot"
	depot.position = DEPOT_ORIGIN
	yard.add_child(depot)
	_add_model(depot, "black_creek_depot")
	_static_box(depot, "DepotShell", Vector3(4.4, 1.76, -0.24), Vector3(15.2, 2.92, 5.27))
	_static_box(depot, "TrackBay", Vector3(-1.5, 1.46, -3.33), Vector3(1.6, 2.35, 0.9))
	for side in [-1.0, 1.0]:
		var cheek := _static_box(depot, "BayCheek", Vector3(-1.5 + side * 1.08, 1.46, -3.33),
			Vector3(0.12, 2.35, 1.05))
		cheek.rotation.y = -side * atan2(0.57, 0.9)
		_static_box(depot, "PorchPost", Vector3(-1.595 + side * 1.165, 1.67, 3.08),
			Vector3(0.16, 2.74, 0.16))
	_static_box(depot, "FreightCases", Vector3(11.0, 0.82, -4.18), Vector3(1.02, 1.04, 0.56))
	_static_box(depot, "FreightTruck", Vector3(9.12, 0.56, -4.37), Vector3(0.83, 0.52, 1.19))
	_static_box(depot, "FreightBarrel", Vector3(10.9, 0.70, 3.05), Vector3(0.57, 0.8, 0.57))
	_static_box(depot, "SignalMast", Vector3(-3.48, 3.4, -3.58), Vector3(0.16, 6.2, 0.16))

	_tread(depot, "Platform", Vector3(4.4, 0.15, -0.67), Vector3(17.6, 0.30, 10.34))
	_box(depot, "PlankDeck", Vector3(4.4, 0.255, -0.67), Vector3(17.6, 0.09, 10.34), plank, false)
	for x in range(-4, 14):
		for z in [-5.65, 4.30]:
			_box(depot, "DeckPier", Vector3(x, 0.105, z), Vector3(0.17, 0.22, 0.19), timber, false)
	for z in [-5.71, 4.37]:
		_box(depot, "RimJoist", Vector3(4.4, 0.208, z), Vector3(17.6, 0.095, 0.14), timber, false)
	for x in [-4.35, 13.15]:
		_box(depot, "EndSill", Vector3(x, 0.106, -0.67), Vector3(0.10, 0.216, 10.34), ramp_planks, false)
	_depot_ramp(depot, "EastFreightRamp", Vector3(13.2, 0.30, -3.4), Vector3.RIGHT, 1.78, 3.8, ramp_planks, timber)
	_depot_ramp(depot, "WestFreightRamp", Vector3(-4.4, 0.30, -0.9), Vector3.LEFT, 1.78, 3.8, ramp_planks, timber)
	_depot_ramp(depot, "SouthApron", Vector3(4.4, 0.30, 4.5), Vector3.BACK, 0.78, 17.6, plank, timber)
	_depot_ramp(depot, "NorthApron", Vector3(4.4, 0.30, -5.84), Vector3.FORWARD, 0.65, 17.6, plank, timber)

	_add_interactable(depot, &"depot_door", DEPOT_DOOR, Vector3(1.34, 2.22, 0.26))
	_add_interactable(depot, &"depot_notices", Vector3(2.96, 1.68, 2.54), Vector3(1.29, 1.06, 0.2))
	TownOilLight.mount(depot, Vector3(-1.6, 2.89, 2.61), 180.0, 1.05, 8.0).add_to_group(&"town_oil_flame")

	var beacon := OmniLight3D.new()
	beacon.name = "DepotPorchBeacon"
	beacon.position = Vector3(-1.6, 2.74, 3.15)
	beacon.light_color = Color(1.0, 0.72, 0.36)
	beacon.light_energy = 1.2
	beacon.omni_range = 11.0
	beacon.add_to_group(&"town_night_only")
	depot.add_child(beacon)

	var bay_lamp := OmniLight3D.new()
	bay_lamp.position = Vector3(-1.5, 1.71, -4.01)
	bay_lamp.light_color = Color(1.0, 0.69, 0.38)
	bay_lamp.light_energy = 0.52
	bay_lamp.omni_range = 4.5
	bay_lamp.add_to_group(&"town_night_lamp")
	depot.add_child(bay_lamp)

func _depot_ramp(parent: Node3D, ramp_name: String, top: Vector3, outward: Vector3,
		run: float, width: float, material: Material, timber: Material) -> void:
	const THICKNESS := 0.075
	var down := outward * run - Vector3.UP * top.y
	var along := down.normalized()
	var across := Vector3.UP.cross(outward)
	var up := along.cross(across).normalized()
	var body := _static_box(parent, ramp_name, top + down * 0.5 - up * THICKNESS * 0.5,
		Vector3(width, THICKNESS, down.length()))
	body.basis = Basis(across, up, along)
	body.add_to_group(&"street_tread")
	FootstepSurfaceResolver.tag(body, &"stairs")
	_box(body, "RampPlanks", Vector3.ZERO, Vector3(width, THICKNESS, down.length()), material, false)
	for edge in [-1.0, 1.0]:
		var skirt := CSGPolygon3D.new()
		skirt.name = ramp_name + "Skirt"
		skirt.polygon = PackedVector2Array([Vector2.ZERO, Vector2(run, 0), Vector2(0, top.y)])
		skirt.depth = 0.075
		skirt.material = material
		skirt.basis = Basis(outward, Vector3.UP, -across)
		var offset := width * 0.5 - (skirt.depth if edge > 0.0 else 0.0) - 0.008
		skirt.position = top - Vector3.UP * (top.y + 0.02) + across * edge * offset
		parent.add_child(skirt)
		_box(skirt, "SkirtBrace", Vector3(0.09, 0.105, -0.037), Vector3(0.12, 0.23, 0.11), timber, false)

func _build_telegraph_poles_and_lamps() -> void:
	var infra := Node3D.new()
	infra.name = "TelegraphAndLamps"
	add_child(infra)
	var wood := _mat("weathered_pine_128.png")
	TELEGRAPH_LINES.build(infra, DEPOT_ORIGIN)
	var poles := TELEGRAPH_LINES.pole_positions()
	for i in poles.size():
		var height := 7.2 + TELEGRAPH_LINES.pole_lift(i)
		_static_box(infra, "PoleCollision_%d" % i, poles[i] + Vector3.UP * height * 0.5, Vector3(0.22, height, 0.22))

	# Only the commercial frontage and depot have pole lamps. No residential poles.
	for at: Vector3 in BlackCreekLayout.STREET_LAMPS:
		_box(infra, "OilLampPost", at + Vector3(0, 1.23, 0), Vector3(0.095, 2.46, 0.095), wood)
		TownOilLight.cage(infra, at + Vector3(0, 2.46, 0), 0.83, 7.0).add_to_group(&"town_oil_flame")

func _add_model(parent: Node3D, stem: String, at := Vector3.ZERO) -> Node3D:
	var data := load("res://assets/models/town/%s.glb" % stem) as PackedScene
	var model := data.instantiate() as Node3D
	model.position = at
	parent.add_child(model)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var source := mesh.mesh.surface_get_material(0) as StandardMaterial3D
		if source == null:
			continue
		var mat := source.duplicate() as StandardMaterial3D
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		mat.vertex_color_use_as_albedo = (mesh.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR) != 0
		var material_name := mat.resource_name.to_lower()
		if material_name == "drawn storefront pane":
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			mesh.material_override = mat
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif stem == "black_creek_depot" and material_name in ["operator bay glazing", "depot recessed window shadow"]:
			mesh.material_override = mat
			mesh.add_to_group(&"town_operator_bay")
		elif stem == "copper_mule" and material_name == "saloon display glass":
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			mat.albedo_color = Color(0.28, 0.31, 0.30, 0.24)
			mat.roughness = 0.14
			mesh.material_override = mat
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mesh.add_to_group(&"town_saloon_glass")
		elif stem == "copper_mule" and material_name == "saloon upper glass":
			mesh.material_override = mat
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mesh.add_to_group(&"town_saloon_upper_window")
		elif stem == "copper_mule" and material_name == "saloon interior glimpse":
			mesh.material_override = mat
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mesh.add_to_group(&"town_saloon_interior")
		elif "glass" in material_name and stem in ["copper_mule", "black_creek_depot"] \
			and "insulator" not in material_name:
			mesh.material_override = mat
			mesh.add_to_group(&"town_saloon_window" if stem == "copper_mule" else &"town_porch_window")
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			mesh.set_surface_override_material(0, mat)
	return model

func _build_south_main_street_buildings() -> void:
	var sb := Node3D.new()
	sb.name = "SouthBuildings"
	add_child(sb)
	var plank := _mat("boardwalk_planks_128.png", Vector3(3.0, 1.5, 1.0))

	# The Copper Mule faces the depot lane.
	var saloon := Node3D.new()
	saloon.name = "CopperMuleSaloon"
	saloon.position = BlackCreekLayout.SALOON
	sb.add_child(saloon)
	_add_model(saloon, "copper_mule")
	_static_box(saloon, "SaloonShell", Vector3(0, 3.3, 0.48), Vector3(12, 6.6, 14.04))
	_tread(saloon, "SaloonPorch", Vector3(0, 0.15, -9.03), Vector3(12.27, 0.30, 3.30))
	TownOilLight.cage(saloon, Vector3(1.13, 2.68, -7.75), 0.63, 7.0).add_to_group(&"town_oil_flame")
	_add_interactable(saloon, &"saloon_door", Vector3(0.0, 1.4, -7.94), Vector3(1.8, 2.22, 0.25))

	var merc := Node3D.new()
	merc.name = "MillerMercantile"
	merc.position = BlackCreekLayout.MERCANTILE
	sb.add_child(merc)
	_add_model(merc, "miller_mercantile")
	_static_box(merc, "StoreShell", Vector3(0, 2.6, 0.48), Vector3(10, 5.2, 12.64))
	_add_interactable(merc, &"mercantile_door", Vector3(0, 1.40, -6.01), Vector3(1.32, 2.2, 0.25))
	_storefront_wings(merc, 10.0, -6.8, -1.0)
	_tread(merc, "StorePorch", Vector3(0, 0.15, -7.15), Vector3(10.27, 0.30, 0.96))

	var clinic := Node3D.new()
	clinic.name = "CraneClinic"
	clinic.position = BlackCreekLayout.CLINIC
	clinic.rotation.y = BlackCreekLayout.CLINIC_YAW
	sb.add_child(clinic)
	_add_model(clinic, "crane_clinic")
	_static_box(clinic, "ClinicShell", Vector3(0, 2, 0.61), Vector3(8, 4, 8.76))
	_tread(clinic, "PorchFloor", Vector3(0, 0.15, -5.79), Vector3(8, 0.30, 1.85))
	_tread(clinic, "PorchStep", Vector3(0, 0.075, -7.02), Vector3(4.2, 0.15, 0.58), null, &"stairs")
	_add_interactable(clinic, &"clinic_door", Vector3(0, 1.40, -4.20), Vector3(1.32, 2.2, 0.25))
	_add_interactable(clinic, &"clinic_plaque", Vector3(0.0, 3.13, -6.74), Vector3(3.4, 0.8, 0.24))
	_static_box(clinic, "ClinicWingsLeft", Vector3(-2.34, 1.55, -4.54), Vector3(3.32, 2.9, 0.92))
	_static_box(clinic, "ClinicWingsRight", Vector3(2.34, 1.55, -4.54), Vector3(3.32, 2.9, 0.92))

	var bh := Node3D.new()
	bh.name = "HargroveBoardingHouse"
	bh.position = BlackCreekLayout.BOARDING
	sb.add_child(bh)
	var house := HARGROVE_SCENE.instantiate() as Node3D
	bh.add_child(house)
	FACADE_FINISHES.finish_hargrove(house)
	_hargrove_sign_mat = _find_surface_material(house, "CanopySign")
	_tread(bh, "PorchFloor", Vector3(0.0, 0.25, -4.74), Vector3(7.50, 0.50, 1.92))
	_tread(bh, "PorchStep", Vector3(0.0, 0.17, -5.88), Vector3(2.10, 0.34, 0.48), null, &"stairs")
	_tread(bh, "PorchLowerStep", Vector3(0.0, 0.085, -6.34), Vector3(2.10, 0.17, 0.48), null, &"stairs")
	_tread(bh, "PorchSideUpperStep", Vector3(-3.84, 0.17, -4.55), Vector3(0.44, 0.34, 1.40), null, &"stairs")
	_tread(bh, "PorchSideLowerStep", Vector3(-4.24, 0.085, -4.55), Vector3(0.44, 0.17, 1.40), null, &"stairs")
	_static_box(bh, "MainHouse", Vector3(0.0, 2.95, 0.0), Vector3(7.90, 5.90, 7.60))
	_static_box(bh, "KitchenWing", Vector3(0.0, 1.45, 5.10), Vector3(7.60, 2.90, 2.55))
	for rail in [Vector2(-2.42, 2.50), Vector2(2.42, 2.50)]:
		_static_box(bh, "PorchRail_%d" % int(rail.x), Vector3(rail.x, 0.96, -5.66),
			Vector3(rail.y, 0.86, 0.16))
	TownOilLight.mount(bh, Vector3(0.95, 2.52, -3.82), 0.0, 1.68, 7.4).add_to_group(&"town_oil_flame")
	var glass_mat := StandardMaterial3D.new()
	glass_mat.resource_name = "DarkGlass"
	glass_mat.albedo_color = Color("222b29")
	glass_mat.roughness = 0.22
	glass_mat.metallic_specular = 0.50
	for pane in [Vector3(-2.35, 1.85, -3.76), Vector3(0.0, 4.75, -3.82)]:
		var backlight := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(0.76, 1.24)
		quad.material = glass_mat
		backlight.mesh = quad
		backlight.position = pane
		backlight.rotation_degrees.y = 180.0
		backlight.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		backlight.add_to_group(&"town_oil_flame")
		bh.add_child(backlight)
	_add_interactable(bh, &"boarding_door", Vector3(0.0, 1.60, -3.82), Vector3(1.50, 2.25, 0.30))
	_mount_porch_rocker(bh)

func _build_north_main_street_buildings() -> void:
	var nb := Node3D.new()
	nb.name = "NorthBuildings"
	add_child(nb)

	var comp := Node3D.new()
	comp.name = "CompanyAssayOffice"
	comp.position = BlackCreekLayout.ASSAY
	nb.add_child(comp)
	_add_model(comp, "bcw_assay_office")
	_static_box(comp, "OfficeShell", Vector3(0, 2.8, -0.48), Vector3(9, 5.6, 9.04))
	_add_interactable(comp, &"assay_door", Vector3(0, 1.40, 4.2), Vector3(1.32, 2.2, 0.25))
	_storefront_wings(comp, 9.0, 5.0, 1.0)
	TownOilLight.cage(comp, Vector3(1.21, 2.71, 5.17), 0.55, 6.0).add_to_group(&"town_oil_flame")

	var print_shop := Node3D.new()
	print_shop.name = "ChroniclePrintShop"
	print_shop.position = BlackCreekLayout.CHRONICLE
	nb.add_child(print_shop)
	_add_model(print_shop, "chronicle_print_shop")
	_static_box(print_shop, "PressShell", Vector3(0, 2.5, -0.48), Vector3(6, 5, 8.54))
	_add_interactable(print_shop, &"chronicle_door", Vector3(0, 1.40, 3.95), Vector3(1.32, 2.2, 0.25))
	_storefront_wings(print_shop, 6.0, 4.75, 1.0)

	var smithy := _add_model(nb, "kowalski_blacksmith", BlackCreekLayout.SMITHY)
	_static_box(smithy, "SmithyShell", Vector3(0, 2.75, 0), Vector3(10.4, 5.05, 8.45))
	var jail := _add_model(nb, "stone_calaboose", BlackCreekLayout.MARSHAL)
	_static_box(jail, "CalabooseShell", Vector3(0, 1.64, -2.0), Vector3(4.88, 3.28, 4.46))
	_static_box(jail, "MarshalOfficeShell", Vector3(0, 1.72, 2.55), Vector3(5.6, 3.44, 5.22))
	_tread(jail, "MarshalPorch", Vector3(0, 0.15, 5.89), Vector3(5.62, 0.30, 1.62))
	_tread(jail, "MarshalLowerStep", Vector3(0, 0.047, 6.79), Vector3(2.28, 0.094, 0.37))
	_tread(jail, "MarshalUpperStep", Vector3(0, 0.10, 6.61), Vector3(2.22, 0.20, 0.35))
	for x in [-2.48, 1.14, 2.48]:
		_static_box(jail, "MarshalPorchPost", Vector3(x, 1.65, 6.51), Vector3(0.19, 2.70, 0.19))
	_add_interactable(smithy, &"smithy_door", Vector3(2.0, 1.85, 4.43), Vector3(3.25, 3.30, 0.26))
	_add_interactable(jail, &"calaboose_door", Vector3(0, 1.51, 5.25), Vector3(1.22, 2.24, 0.23))
	_add_model(self, "roadside_props")
	_static_box(self, "WagonCollision", Vector3(-9, 1.15, 27), Vector3(4.8, 1.8, 2.2))

func _build_plaza_landmarks() -> void:
	var plaza := Node3D.new()
	plaza.name = "PlazaLandmarks"
	add_child(plaza)

	var well := Node3D.new()
	well.name = "TownWell"
	well.position = BlackCreekLayout.WELL
	plaza.add_child(well)
	_add_model(well, "town_well")
	_static_box(well, "WellCribCollision", Vector3(0.0, 0.95, 0.0), Vector3(1.62, 1.90, 1.62))
	_add_interactable(well, &"town_well", Vector3(0.0, 1.10, 0.78), Vector3(1.85, 1.65, 1.20))

	var wagon := Node3D.new()
	wagon.name = "FlintWagon"
	wagon.position = BlackCreekLayout.WAGON
	wagon.rotation.y = 0.28
	plaza.add_child(wagon)
	_add_model(wagon, "flint_wagon")
	_static_box(wagon, "WagonBodyCollision", Vector3(0.0, 1.25, 0.0), Vector3(3.30, 2.50, 1.95))
	_static_box(wagon, "WagonCounterCollision", Vector3(0.0, 0.62, -1.02), Vector3(2.20, 1.24, 0.52))
	TownOilLight.cage(wagon, Vector3(1.36, 2.02, -0.92), 0.55, 6.0).add_to_group(&"town_oil_flame")
	_add_interactable(wagon, &"flint_wagon", Vector3(0.0, 1.20, -1.28), Vector3(2.30, 1.75, 1.15))

func _storefront_wings(parent: Node3D, width: float, facade_z: float, facing: float) -> void:
	const VESTIBULE := 1.34
	for side in [-1.0, 1.0]:
		_static_box(parent, "WindowWing", Vector3(side * (width + VESTIBULE) / 4, 1.49,
			facade_z - facing * 0.45), Vector3((width - VESTIBULE) * 0.5, 2.98, 0.91))
	_tread(parent, "DoorLanding", Vector3(0, 0.15, facade_z - facing * 0.30), Vector3(VESTIBULE, 0.30, 1.37))

func _build_south_hillside_backdrop() -> void:
	var bg := Node3D.new()
	bg.name = "HillsideBackdrop"
	add_child(bg)
	HILLSIDE.build(bg)
	var chapel := _add_model(bg, "chapel_steeple", CHAPEL_ORIGIN)
	FACADE_FINISHES.finish_hillside(chapel)
	preload("res://scripts/town/black_creek_chapel_grade.gd").build(bg, chapel)
	var lot := FACADE_FINISHES.churchyard_bank()
	# Keep the yard surface at -0.065 and bury the visible base under the slope.
	_box(chapel, "ChurchyardBank", Vector3(0.0, -1.28, -1.0), Vector3(15.6, 2.43, 14.0), lot, false)
	_static_box(chapel, "ChurchyardGround", Vector3(0.0, -0.34, -1.0), Vector3(15.6, 0.55, 14.0))
	# The two front stone courses project past the bank on either side of the gate.
	for side in [-1.0, 1.0]:
		_box(chapel, "RevetmentFooting", Vector3(side * 4.35, -1.55, -8.21), Vector3(6.78, 1.92, 0.66), lot, false)
	preload("res://scripts/town/chapel_entry_fit.gd").lower_to_porch(chapel)
	_build_chapel_collision(chapel)
	_add_interactable(chapel, &"chapel_door", Vector3(0.0, 1.25, -4.98), Vector3(1.45, 2.35, 0.35))
	_build_chapel_bell(chapel)

func _build_chapel_collision(chapel: Node3D) -> void:
	_static_box(chapel, "ChapelNave", Vector3(0, 2.75, 0), Vector3(7.33, 5.5, 9.82))
	for mesh: MeshInstance3D in chapel.find_children("*", "MeshInstance3D", true, false):
		var label := String(mesh.name)
		var bounds: AABB = chapel.global_transform.affine_inverse() * (mesh.global_transform * mesh.get_aabb())
		if bounds.end.z < -8.0 and (label.begins_with("Path ") or label.begins_with("Landing ")):
			mesh.hide()
			continue
		if label.begins_with("Path tread") or label.begins_with("Entry plinth") \
				or label.begins_with("Threshold") or label.begins_with("Gate threshold") \
				or label.begins_with("Churchyard "):
			_tread(chapel, "ChapelTread", bounds.get_center(), bounds.size, null, &"stone")
		elif label.begins_with("Fence rail") or label.begins_with("Revetment capstone"):
			_static_box(chapel, "ChurchyardEdge", bounds.get_center(), bounds.size)

## A cast-bell toll at noon and again at dusk, spatialised to the open belfry bay.
## The bell hangs in the lantern's south bay (local z = -3.10) facing the street, so
## the emitter is placed inside the bell throat and left unattenuated enough to
## carry 100 m to the boardwalk — it is the town's one distant landmark sound, not
## a stinger, and `_ring_chapel_bell` only fires it twice a day.
func _build_chapel_bell(chapel: Node3D) -> void:
	var bell := AudioStreamPlayer3D.new()
	bell.name = "ChapelBell"
	bell.stream = preload("res://audio/sfx/town/chapel_bell_toll.wav")
	# Inside the bell: the bronze body spans local y 7.30..8.52 at z -3.54..-2.66.
	bell.position = BlackCreekLayout.CHAPEL_BELL
	bell.bus = &"Ambience"
	bell.unit_size = 22.0
	bell.max_distance = 190.0
	bell.volume_db = -9.0
	bell.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	bell.panning_strength = 0.85
	bell.add_to_group(&"town_chapel_bell")
	chapel.add_child(bell)

## Returns the rocking pivot for Clara's porch rocker in Bay 1 of Hargrove Boarding House.
func get_clara_rocking_pivot() -> Node3D:
	return _clara_rock_pivot


func _find_surface_material(root_node: Node3D, mat_name: String) -> StandardMaterial3D:
	for part: MeshInstance3D in root_node.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null:
			continue
		for s in part.mesh.get_surface_count():
			var mat := part.get_active_material(s) as StandardMaterial3D
			if mat != null and mat.resource_name == mat_name:
				return mat
	return null


func _mount_porch_rocker(bh: Node3D) -> void:
	var chair_root := Node3D.new()
	chair_root.name = "PorchRockingChair"
	chair_root.position = Vector3(2.55, 0.53, -4.65)
	chair_root.rotation.y = -2.65
	bh.add_child(chair_root)

	var rock_pivot := Node3D.new()
	rock_pivot.name = "RockPivot"
	rock_pivot.position = Vector3(0.0, 0.85, 0.0)
	chair_root.add_child(rock_pivot)
	_clara_rock_pivot = rock_pivot

	var chair_model := PORCH_ROCKER_SCENE.instantiate() as Node3D
	if chair_model != null:
		chair_model.name = "ChairModel"
		chair_model.position = Vector3(0.0, -0.85, 0.0)
		rock_pivot.add_child(chair_model)
		_prepare_porch_prop_materials(chair_model)

	# Keep chair collision on layer 4 so interaction raycasts (mask = 3) reach seated Clara.
	var body := StaticBody3D.new()
	body.name = "ChairBodyCollision"
	body.position = Vector3(0.0, 0.46, 0.0)
	body.collision_layer = 4
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.68, 0.92, 0.78)
	cs.shape = box
	body.add_child(cs)
	chair_root.add_child(body)


func _prepare_porch_prop_materials(root: Node) -> void:
	for node: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if node.mesh == null:
			continue
		for index in node.mesh.get_surface_count():
			var source := node.get_active_material(index) as StandardMaterial3D
			if source == null:
				continue
			var material := source.duplicate() as StandardMaterial3D
			material.vertex_color_use_as_albedo = true
			material.vertex_color_is_srgb = true
			material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
			material.emission_enabled = false
			material.metallic = 0.0
			material.roughness = 0.88
			material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
			node.set_surface_override_material(index, material)
