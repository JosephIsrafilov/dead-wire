extends RefCounted

const CREEK_SHADER := preload("res://materials/shaders/creek_water.gdshader")
const CREEK_AUDIO := preload("res://audio/sfx/town/creek_rush_loop.wav")

func build(builder: Node3D, street: Node3D) -> void:
	var c := Node3D.new()
	c.name = "CreekAndBridge"
	builder.add_child(c)
	var stone: Material = builder._mat("stone_foundation_128.png", Vector3(12.0, 2.0, 1.0))
	var water_mat := ShaderMaterial.new()
	water_mat.shader = CREEK_SHADER
	water_mat.set_shader_parameter("creek_x", BlackCreekLayout.CREEK_X)
	water_mat.set_shader_parameter("outfall_z", BlackCreekLayout.OUTFALL.z)
	water_mat.set_shader_parameter("water_tex", load("res://assets/textures/town_v1/creek_water_128.png"))
	builder._box(c, "CreekBed", Vector3(BlackCreekLayout.CREEK_X, -0.55, 12.0), Vector3(8.5, 0.25, 160.0), stone, true)
	var water := PlaneMesh.new()
	water.size = Vector2(8.4, 160.0)
	var creek := MeshInstance3D.new()
	creek.name = "BlackCreekStream"
	creek.position = Vector3(BlackCreekLayout.CREEK_X, -0.10, 12.0)
	creek.mesh = water
	creek.material_override = water_mat
	creek.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.add_child(creek)
	street.build_creek_banks(c)
	_build_creek_bank_ramps(c, builder)
	_build_creek_water_trigger(c, builder)

	var bridge := Node3D.new()
	bridge.name = "TimberCreekBridge"
	bridge.position = BlackCreekLayout.BRIDGE
	c.add_child(bridge)
	var model: Node3D = builder._add_model(bridge, "creek_bridge_trough")
	# The source GLB packs both props in one scene. Its trough was baked at
	# (-23, 0, 6.4) relative to the old bridge; move the instance, not the file.
	var trough: Node3D = builder.get_node("GroundAndStreet/HorseTrough")
	var delta := trough.global_position - (bridge.global_position + Vector3(-23, 0, 6.4))
	for piece: Node3D in model.find_children("Trough*", "MeshInstance3D", true, false):
		piece.global_position += delta
	_mount_rail_crossing(c, builder)
	_build_bridge_treads(bridge)
	for side in [-1.0, 1.0]:
		builder._static_box(bridge, "BridgeRail", Vector3(0, 0.78, side * 2.16), Vector3(9.7, 0.87, 0.14))
	var audio := AudioStreamPlayer3D.new()
	audio.name = "CreekAudio"
	audio.stream = CREEK_AUDIO
	audio.bus = &"Ambience"
	audio.volume_db = -15.0
	audio.max_distance = 36.0
	audio.unit_size = 6.0
	audio.autoplay = DisplayServer.get_name() != "headless"
	bridge.add_child(audio)

func _mount_rail_crossing(parent: Node3D, builder: Node3D) -> void:
	# Existing rail and sleepers retain their exact alignment above the creek.
	var line_z := preload("res://scripts/town/black_creek_rail_layout.gd").MAIN_LINE_Z
	var timber: Material = builder._mat("weathered_pine_128.png")
	var stone: Material = builder._mat("stone_foundation_128.png")
	for side: float in [-1.0, 1.0]:
		builder._box(parent, "RailBridgeStringer", Vector3(BlackCreekLayout.CREEK_X, -0.10, line_z + side * 0.70),
			Vector3(9.0, 0.22, 0.23), timber, false)
		builder._box(parent, "RailBridgeAbutment", Vector3(BlackCreekLayout.CREEK_X + side * 4.2, -0.27, line_z),
			Vector3(0.88, 0.56, 2.35), stone, true)

func _build_bridge_treads(bridge: Node3D) -> void:
	# Match the authored GLB deck at y=.39; weld both ramps to that plane.
	const DECK_END := 4.85
	const APPROACH_END := 6.37
	const DECK_Y := 0.39
	const HALF_WIDTH := 2.30
	var profile := [Vector2(-APPROACH_END, 0), Vector2(-DECK_END, DECK_Y),
		Vector2(DECK_END, DECK_Y), Vector2(APPROACH_END, 0)]
	var faces := PackedVector3Array()
	for i in range(profile.size() - 1):
		var a := Vector3(profile[i].x, profile[i].y, -HALF_WIDTH)
		var b := Vector3(profile[i + 1].x, profile[i + 1].y, -HALF_WIDTH)
		var c := Vector3(profile[i].x, profile[i].y, HALF_WIDTH)
		var d := Vector3(profile[i + 1].x, profile[i + 1].y, HALF_WIDTH)
		faces.append_array(PackedVector3Array([a, b, c, b, d, c]))
	var body := StaticBody3D.new()
	body.name = "ContinuousBridgeTread"
	FootstepSurfaceResolver.tag(body, &"wood_bridge")
	var collider := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	collider.shape = shape
	body.add_child(collider)
	bridge.add_child(body)

func _build_creek_bank_ramps(parent: Node3D, builder: Node3D) -> void:
	const Z_MIN := -30.0
	const Z_MAX := 48.0
	const BED_Y := -0.44
	const GROUND_Y := 0.02
	var mud_mat: Material = builder._mat("stone_foundation_128.png", Vector3(14.0, 2.0, 1.0), Color(0.68, 0.62, 0.55))
	for side_spec in [
		["WestCreekBankRamp", BlackCreekLayout.CREEK_X - 4.40, GROUND_Y, BlackCreekLayout.CREEK_X - 1.60, BED_Y],
		["EastCreekBankRamp", BlackCreekLayout.CREEK_X + 1.60, BED_Y, BlackCreekLayout.CREEK_X + 4.40, GROUND_Y],
	]:
		var x0: float = side_spec[1]
		var y0: float = side_spec[2]
		var x1: float = side_spec[3]
		var y1: float = side_spec[4]
		var faces := PackedVector3Array([
			Vector3(x0, y0, Z_MIN), Vector3(x1, y1, Z_MIN), Vector3(x0, y0, Z_MAX),
			Vector3(x1, y1, Z_MIN), Vector3(x1, y1, Z_MAX), Vector3(x0, y0, Z_MAX),
		])
		var body := StaticBody3D.new()
		body.name = String(side_spec[0])
		body.add_to_group(&"street_tread")
		FootstepSurfaceResolver.tag(body, &"wet_mud")
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(faces)
		var col := CollisionShape3D.new()
		col.shape = shape
		body.add_child(col)
		parent.add_child(body)
	for stone_spec in [
		[BlackCreekLayout.CREEK_X - 1.00, -0.35, BlackCreekLayout.AVENUE_Z - 5.5, Vector3(0.85, 0.22, 0.90)],
		[BlackCreekLayout.CREEK_X + 0.40, -0.34, BlackCreekLayout.AVENUE_Z - 3.8, Vector3(0.75, 0.24, 0.80)],
		[BlackCreekLayout.CREEK_X - 0.80, -0.35, BlackCreekLayout.AVENUE_Z + 3.8, Vector3(0.90, 0.22, 0.78)],
		[BlackCreekLayout.CREEK_X + 0.80, -0.34, BlackCreekLayout.AVENUE_Z + 5.4, Vector3(0.82, 0.24, 0.88)],
	]:
		var cobble: Node3D = builder._box(parent, "SteppingStone", Vector3(stone_spec[0], stone_spec[1], stone_spec[2]),
			stone_spec[3], mud_mat, true)
		cobble.add_to_group(&"street_tread")
		FootstepSurfaceResolver.tag(cobble, &"stone")

func _build_creek_water_trigger(parent: Node3D, builder: Node3D) -> void:
	var trigger := Area3D.new()
	trigger.name = "CreekWaterTrigger"
	trigger.position = Vector3(BlackCreekLayout.CREEK_X, -0.18, 9.0)
	trigger.monitoring = true
	trigger.monitorable = false
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.6, 0.85, 76.0)
	cs.shape = box
	trigger.add_child(cs)
	trigger.body_entered.connect(func(body: Node3D) -> void:
		if body is PlayerController:
			builder.creek_waded.emit())
	parent.add_child(trigger)
