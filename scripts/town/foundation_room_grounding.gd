extends Node3D
## Non-interactive trim, floor wear and the street slice outside the front wall.

const TOWN := "res://assets/textures/town_v2/"
const SKY := preload("res://assets/textures/town_v2/print/saloon_street_sky.png")
const PLANK := preload("res://assets/textures/town_v2/plank_albedo.png")
const ROAD := preload("res://assets/textures/town_v2/road_albedo.png")
const BEAM := preload("res://materials/shaders/chapel_sunbeam.gdshader")
const FLOOR_WEAR := preload("res://materials/shaders/foundation_floor_wear.gdshader")
const INK := Color("282421")

func build(kind: StringName, size: Vector3, trim: StandardMaterial3D, contacts: Array) -> void:
	var near := -size.z * 0.5
	var width := size.x - 0.2
	var depth := size.z - 0.24
	for side in [-1.0, 1.0]:
		var x: float = side * (width * 0.5 - 0.047)
		_block(self, "Skirting Board", Vector3(x, 0.109, 0), Vector3(0.099, 0.215, depth), trim)
		_block(self, "Skirting Cap", Vector3(x - side * 0.024, 0.214, 0), Vector3(0.095, 0.028, depth), trim)
		floor_mark("Wall Floor Seam", Vector3(x - side * 0.052, 0.004, 0), Vector2(0.19, depth + 0.2), INK, 0.36)
	var rear := size.z * 0.5 - 0.136
	_block(self, "Rear Skirting Board", Vector3(0, 0.109, rear), Vector3(width, 0.215, 0.083), trim)
	floor_mark("Rear Wall Seam", Vector3(0, 0.004, rear - 0.066), Vector2(width + 0.2, 0.20), INK, 0.36)
	for side in [-1.0, 1.0]:
		var length := width * 0.5 - 0.64
		var x: float = side * (0.64 + length * 0.5)
		_block(self, "Front Skirting Board", Vector3(x, 0.106, near + 0.15), Vector3(length, 0.21, 0.083), trim)
		floor_mark("Front Wall Seam", Vector3(x, 0.004, near + 0.21), Vector2(length + 0.24, 0.18), INK, 0.36)
	for prop in contacts:
		floor_mark("Contact Shadow", prop[0], prop[1], INK, 0.49)
	var mat := (get_parent().textured_surface("burlap_cloth", "9f957b", Vector3(1.6, 1, 1), 0.95)
		as StandardMaterial3D)
	_block(self, "Woven Door Mat", Vector3(0, 0.018, near + 0.46), Vector3(1.05, 0.017, 0.62), mat).rotation.y = 0.063
	for i in 11:
		var at := Vector3(sin(i * 2.41) * (0.15 + i * 0.013), 0.006, near + 0.80 + i * 0.129)
		if kind == &"assay":
			at.y += 0.016 if i < 7 else 0.0
		floor_mark("Tracked Threshold Mud", at, Vector2(0.14 + 0.074 * absf(sin(i)), 0.29),
			Color("594338"), 0.48 - i * 0.019, 0.31 * cos(i * 1.19), 1.0)
	if kind != &"clinic":
		street(kind, size)

func floor_mark(title: String, at: Vector3, size: Vector2, color: Color,
		opacity: float, turn := 0.0, grit := 0.0) -> void:
	var mesh := QuadMesh.new()
	mesh.size = size
	mesh.orientation = PlaneMesh.FACE_Y
	var decal := MeshInstance3D.new()
	decal.name = title
	decal.mesh = mesh
	decal.position = at
	decal.rotation.y = turn
	var mat := ShaderMaterial.new()
	mat.shader = FLOOR_WEAR
	mat.set_shader_parameter("pigment", Color(color, opacity))
	mat.set_shader_parameter("grit", grit)
	decal.material_override = mat
	decal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(decal, true)

func street(kind: StringName, size: Vector3) -> void:
	var slice := Node3D.new()
	slice.name = "StreetDiorama"
	slice.position.z = -size.z * 0.5
	add_child(slice)
	var deck := _sun(PLANK, Color("a2967e"), Vector3(5, 2, 1))
	var post := _sun(PLANK, Color("847459"), Vector3(1, 3, 1))
	var road := _sun(ROAD, Color("c8b090"), Vector3(7, 4, 1))
	var w := size.x + 1.6
	var marshal := kind == &"marshal"
	_block(slice, "Boardwalk", Vector3(0, -0.11, -1.23), Vector3(w, 0.16, 2.4), deck)
	_block(slice, "Porch Canopy", Vector3(0, size.y - 0.38, -1.235 if marshal else -1.07),
		Vector3(w, 0.14, 2.27 if marshal else 2.6), post)
	_block(slice, "Canopy Fascia", Vector3(0, size.y - 0.44, -2.32), Vector3(w, 0.20, 0.19), post)
	var post_drop := 0.072 if marshal else 0.0
	for i in [-1.0, 1.0]:
		var x: float = i * (size.x * 0.5 - 0.33)
		_block(slice, "Chamfered Porch Post", Vector3(x, (size.y - 0.46) * 0.5 - post_drop * 0.5, -2.12),
			Vector3(0.15, size.y - 0.45 + post_drop, 0.17), post)
		var brace := _block(slice, "Canopy Knee Brace", Vector3(x - i * 0.22, size.y - 0.70, -2.12),
			Vector3(0.13, 0.57, 0.14), post)
		brace.rotation.z = -i * 0.68
	_block(slice, "Sunlit Dirt Road", Vector3(0, -0.36, -12), Vector3(100, 0.14, 19.5), road)
	_block(slice, "Opposite Boardwalk", Vector3(0, -0.24, -22.1), Vector3(100, 0.21, 2.2), deck)
	# The north-facing store sees the north row. The company and the press see the south row.
	match kind:
		&"miller":
			_facade(slice, "chronicle_print_shop", 5.0, -27.0, 0.0)
			_facade(slice, "bcw_assay_office", 32.0, -27.0, 0.0)
			_facade(slice, "kowalski_blacksmith", -28.0, -25.0, 0.0)
		&"assay":
			_facade(slice, "crane_clinic", -1.0, -27.0, PI)
			_facade(slice, "copper_mule", 16.0, -27.0, PI)
			_facade(slice, "hargrove_house_1890", -17.0, -27.0, PI)
		&"marshal":
			_facade(slice, "hargrove_house_1890", -9.8, -27.0, PI)
			_facade(slice, "crane_clinic", 0.0, -27.0, PI)
			_facade(slice, "copper_mule", 12.2, -29.0, PI)
		&"chronicle":
			_facade(slice, "miller_mercantile", 5.0, -27.0, PI)
			_facade(slice, "copper_mule", -11.0, -27.0, PI)
	var mast := _sun(PLANK, Color("625648"), Vector3(1, 3, 1))
	for x in [-13.0, 7.3]:
		_block(slice, "Telegraph Pole", Vector3(x, 2.48, -18.4), Vector3(0.19, 5.56, 0.19), mast)
		_block(slice, "Telegraph Crossarm", Vector3(x, 4.98, -18.4), Vector3(1.28, 0.12, 0.13), mast)
	for off in [-0.45, 0.0, 0.45]:
		_block(slice, "Telegraph Wire", Vector3(0, 4.95, -18.4 + off), Vector3(46, 0.016, 0.016), mast)
	var card := QuadMesh.new()
	card.size = Vector2(104, 29)
	card.material = _sun(SKY, Color("cebda0"), Vector3.ONE)
	var sky := MeshInstance3D.new()
	sky.name = "Mountain Sky"
	sky.mesh = card
	sky.position = Vector3(0, 7.4, -38.9)
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	slice.add_child(sky)

func sunbeams(at: Vector3, width: float) -> void:
	var inward := -signf(at.x)
	var inner_pane := at + Vector3(inward * width * 0.25, -0.17, 0.17)
	for i in 2:
		var origin := inner_pane + Vector3(inward * (i * 0.17 - 0.07), -i * 0.12, 0)
		window_haze(origin, inward * (0.42 + i * 0.06), 1.92 + i * 0.13, 0.20, 0.036)

func window_haze(origin: Vector3, drift: float, depth: float, width: float, density: float) -> void:
	var strip := ImmediateMesh.new()
	var fall := Vector3(drift, 0.03 - origin.y, depth)
	var slit := Vector3.RIGHT * width * 0.5
	strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for entry in [[Vector2(0, 0), -slit], [Vector2(0, 1), slit],
			[Vector2(1, 0), fall - slit * 1.6], [Vector2(1, 1), fall + slit * 1.6]]:
		strip.surface_set_uv(entry[0])
		strip.surface_add_vertex(entry[1])
	strip.surface_end()
	var shaft := MeshInstance3D.new()
	shaft.name = "Dusty Window Sunbeam"
	shaft.mesh = strip
	shaft.position = origin
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = BEAM
	mat.set_shader_parameter("density", density)
	shaft.material_override = mat
	add_child(shaft, true)

func _facade(parent: Node3D, stem: String, x: float, z: float, yaw: float) -> void:
	var scene := load("res://assets/models/town/%s.glb" % stem) as PackedScene
	var model := scene.instantiate() as Node3D
	model.position = Vector3(x, -0.34, z)
	model.rotation.y = yaw
	parent.add_child(model)
	var finishes := {}
	for instance: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in instance.mesh.get_surface_count():
			var source := instance.mesh.surface_get_material(i) as StandardMaterial3D
			if source == null:
				continue
			if not finishes.has(source):
				var mat := source.duplicate() as StandardMaterial3D
				mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
				mat.albedo_color *= Color("b6aa97")
				mat.emission_enabled = false
				finishes[source] = mat
			instance.set_surface_override_material(i, finishes[source])

func _sun(tex: Texture2D, tint: Color, uv: Vector3) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.albedo_color = tint
	mat.uv1_scale = uv
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	return mat

func _block(parent: Node3D, title: String, at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	var piece := MeshInstance3D.new()
	piece.name = title
	piece.mesh = mesh
	piece.position = at
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece, true)
	return piece
