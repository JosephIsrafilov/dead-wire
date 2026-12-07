extends Node3D

const PRINT := preload("res://scripts/town/period_print_surface.gd")
const TEXTURES := "res://assets/textures/town_v2/"
const SURFACES := "res://assets/textures/town_v2/surfaces/"
const GROUNDING := preload("res://scripts/town/foundation_room_grounding.gd")
const OIL_LAMP := preload("res://scenes/style_tests/props/oil_lamp_lowpoly.tscn")
const WORK_CHAIR := preload("res://assets/models/office_props_v1/chair_static.res")
const BEAM := preload("res://materials/shaders/chapel_sunbeam.gdshader")
var pine := pbr("plank", "c4a57e", Vector3(2.8, 1.8, 1))
var oak := pbr("mahogany", "aa8b74", Vector3(1.6, 1.0, 1))
var iron := textured_surface("cast_iron", "d0cbc0", Vector3.ONE, 0.74, 0.62)
var brass := textured_surface("aged_brass", "e2d0a5", Vector3.ONE, 0.51, 0.62)
var paper := textured_surface("aged_paper", "fff0cf", Vector3.ONE, 0.93)
var glass := paint("b8c8b4", 0.24)
var grounding: Node3D
var stances: Array[Vector3] = []
var _batches: Dictionary = {}

func shell(w: float, d: float, h: float, wall: StandardMaterial3D, window_width: float,
		trim: StandardMaterial3D, kind: StringName, panel: StandardMaterial3D, window_y := 1.85) -> void:
	grounding = GROUNDING.new()
	grounding.name = "RoomGrounding"
	add_child(grounding)
	var near := -d * 0.5
	var far := d * 0.5
	box("Floor", Vector3(0,-0.10,0), Vector3(w,0.20,d), pine, true)
	box("Ceiling", Vector3(0,h,0), Vector3(w,0.18,d), pine, true)
	box("RearWall", Vector3(0,h * 0.5,far), Vector3(w,h,0.20), wall, true)
	var wx := w * 0.28
	var pane_height := 1.44 if kind == &"assay" else 1.18
	var panel_h := 1.02 if kind != &"clinic" else 0.82
	box("Rear Wainscot", Vector3(0, panel_h * 0.5, far - 0.10), Vector3(w - 0.20, panel_h, 0.07), panel)
	box("Rear Chair Rail", Vector3(0, panel_h, far - 0.14), Vector3(w - 0.20, 0.061, 0.077), trim)
	for side in [-1.0, 1.0]:
		var x: float = side * w * 0.5
		box("SideWall", Vector3(x,h * 0.5,0), Vector3(0.18,h,d), wall, true)
		box("Wainscot", Vector3(x - side * 0.10, panel_h * 0.5, 0), Vector3(0.07, panel_h, d - 0.15), panel)
		box("ChairRail", Vector3(x - side * 0.14, panel_h, 0), Vector3(0.10, 0.066, d - 0.15), trim)
		var inner: float = wx - window_width * 0.5
		var outer: float = wx + window_width * 0.5
		box("FrontPier", Vector3(side * (inner + 0.61) * 0.5,h * 0.5,near),
			Vector3(inner - 0.61,h,0.22), wall, true)
		box("OuterPier", Vector3(side * (outer + w * 0.5) * 0.5,h * 0.5,near),
			Vector3(w * 0.5 - outer,h,0.22), wall, true)
		var sill := window_y - pane_height * 0.5
		var head := window_y + pane_height * 0.5
		var inset := Vector3(side * (w * 0.5 + 0.61) * 0.5, panel_h * 0.5, near + 0.11)
		box("Front Wainscot", inset, Vector3(w * 0.5 - 0.66, panel_h, 0.066), panel)
		box("SillWall", Vector3(side * wx,sill * 0.5,near), Vector3(window_width,sill,0.22), wall, true)
		box("WindowHead", Vector3(side * wx,(h + head) * 0.5,near),
			Vector3(window_width,h - head,0.22), wall, true)
		var opening := Vector3(wx * side, window_y, near)
		window(opening, Vector2(window_width, pane_height), trim, kind == &"assay")
		if kind != &"clinic":
			grounding.sunbeams(opening, window_width)
	box("DoorHeader", Vector3(0,(h + 2.37) * 0.5,near), Vector3(1.22,h - 2.37,0.24), wall, true)
	box("Door", Vector3(0,1.16,near), Vector3(1.22,2.32,0.21), oak, true)
	for x in [-0.62, 0.62]:
		box("DoorJamb", Vector3(x,1.17,near + 0.1), Vector3(0.10,2.35,0.19), trim)
	for y in [0.52, 1.65]:
		box("DoorPanel", Vector3(0,y,near + 0.12), Vector3(0.94,0.72,0.05), pine)
	cylinder("Latch", Vector3(0.43,1.01,near + 0.16), 0.045, 0.08, brass).rotation.x = PI * 0.5
	for z in [near + 0.68, -1.6, 0.95, far - 0.6]:
		box("CeilingJoist", Vector3(0,h - 0.18,z), Vector3(w - 0.14,0.16,0.19), oak)

func window(at: Vector3, size: Vector2, trim: StandardMaterial3D, arched: bool) -> void:
	var pane := paint("b3c4b8", 0.22)
	pane.albedo_color.a = 0.24
	pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pane.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var mesh := QuadMesh.new()
	mesh.size = size
	mesh.material = pane
	var glazing := MeshInstance3D.new()
	glazing.name = "Front Window Glass"
	glazing.mesh = mesh
	glazing.position = at
	glazing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glazing, true)
	box("Deep Sill", at + Vector3(0, -size.y * 0.5, 0.12), Vector3(size.x + 0.15, 0.072, 0.36), trim)
	for side in [-1.0, 1.0]:
		batch(at + Vector3(side * size.x * 0.5,0,0.11), Vector3(0.086,size.y,0.14), trim)
		batch(at + Vector3(0,side * size.y * 0.5,0.10), Vector3(size.x + 0.10,0.085,0.18), trim)
	for f in [-0.25, 0.0, 0.25]:
		batch(at + Vector3(size.x * f,0,0.09), Vector3(0.027,size.y,0.08), oak)
	batch(at + Vector3(0,0,0.09), Vector3(size.x,0.041,0.085), oak)
	if arched:
		var fan := SurfaceTool.new()
		fan.begin(Mesh.PRIMITIVE_TRIANGLES)
		for side in [-1.0, 1.0]:
			for i in 6:
				var a := i * PI / 12.0
				var b := (i + 1) * PI / 12.0
				for p in [Vector3(side * size.x * 0.5 * cos(a), 0.19 + 0.51 * sin(a), 0.04),
						Vector3(side * size.x * 0.5, 0.72, 0.04),
						Vector3(side * size.x * 0.5 * cos(b), 0.19 + 0.51 * sin(b), 0.04)]:
					fan.set_uv(Vector2(p.x / size.x + 0.5, p.y))
					fan.add_vertex(p)
		fan.generate_normals()
		var spandrel := MeshInstance3D.new()
		spandrel.name = "Arch Spandrels"
		spandrel.mesh = fan.commit()
		var stone_face := trim.duplicate() as StandardMaterial3D
		stone_face.cull_mode = BaseMaterial3D.CULL_DISABLED
		spandrel.material_override = stone_face
		spandrel.position = at
		spandrel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(spandrel, true)
		for i in 10:
			var angle := PI * (0.05 + i * 0.10)
			var block := at + Vector3(cos(angle) * size.x * 0.49, 0.19 + 0.51 * sin(angle), 0.14)
			batch(block, Vector3(0.19,0.11,0.11), trim, Basis(Vector3.BACK, angle + PI * 0.5))

func daylight(w: float, depth: float, color: Color, energy: float, angle: float, focus: Vector3) -> void:
	var spot := SpotLight3D.new()
	spot.name = "FrontDaylight"
	spot.position = Vector3(-w * 0.28,2.18,-depth * 0.5 + 0.32)
	spot.light_color = color
	spot.light_energy = energy
	spot.spot_range = depth + 1.5
	spot.spot_angle = angle
	spot.shadow_enabled = true
	add_child(spot)
	spot.look_at(focus)

func lamp(at: Vector3, tint := Color("ffb875"), energy := 0.85, shadow := false) -> void:
	var fixture := OIL_LAMP.instantiate() as Node3D
	fixture.name = "Authored Kerosene Lamp"
	fixture.position = at
	add_child(fixture, true)
	for mesh: MeshInstance3D in fixture.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var light := OmniLight3D.new()
	light.name = "KeroseneLight"
	light.position = at + Vector3.UP * 0.24
	light.light_color = tint
	light.light_energy = energy
	light.omni_range = 3.6
	light.shadow_enabled = shadow
	add_child(light)

func counter(title: String, at: Vector3, size: Vector3) -> void:
	box(title, at, size, oak, true)
	var top := at.y + size.y * 0.5
	box("CounterSlab", Vector3(at.x,top,at.z), Vector3(size.x + 0.12,0.07,size.z + 0.11), pine)
	for offset in [-0.33, 0.0, 0.33]:
		box("InsetPanel", at + Vector3(size.x * offset,0,-size.z * 0.5),
			Vector3(size.x * 0.26,size.y * 0.60,0.048), pine)

func book(at: Vector3, color: StandardMaterial3D) -> void:
	box("Binding", at, Vector3(0.49,0.044,0.35), color)
	box("Leaves", at + Vector3.UP * 0.03, Vector3(0.46,0.036,0.31), paper)
	for i in 7:
		for x in [-0.12, 0.12]:
			batch(at + Vector3(x,0.050,-0.119 + i * 0.036), Vector3(0.18 - i % 3 * 0.015,0.003,0.006), iron)

func print_at(title: String, pos: Vector3, size: Vector2, texture: Texture2D, rot := Vector3.ZERO) -> void:
	PRINT.place(self, title, pos, size, texture, rot, 0.006).cast_shadow = 0

func box(title: String, at: Vector3, size: Vector3, mat: Material, solid := false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.name = title
	node.position = at
	node.mesh = mesh
	node.material_override = mat
	add_child(node, true)
	if solid:
		block_collision(node, Vector3.ZERO, size)
	return node

func cylinder(title: String, at: Vector3, radius: float, height: float, mat: Material,
		bottom := -1.0) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = title
	node.position = at
	node.mesh = cylinder_mesh(radius, height, mat, bottom)
	add_child(node, true)
	return node

func cylinder_mesh(radius: float, height: float, mat: Material, bottom := -1.0) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius if bottom < 0.0 else bottom
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 1
	mesh.material = mat
	return mesh

func paint(hex: String, roughness: float, metal := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(hex)
	mat.roughness = roughness
	mat.metallic = metal
	return mat

func pbr(stem: String, tint: String, uv: Vector3) -> StandardMaterial3D:
	return textured_surface(TEXTURES + stem, tint, uv, 0.93)

func textured_surface(stem: String, tint: String, uv: Vector3, roughness: float, metal := 0.0) -> StandardMaterial3D:
	var path := stem if stem.begins_with("res://") else SURFACES + stem
	var mat := paint(tint, roughness, metal)
	mat.albedo_texture = load(path + "_albedo.png")
	mat.normal_enabled = true
	mat.normal_texture = load(path + "_normal.png")
	mat.normal_scale = 0.43
	mat.roughness_texture = load(path + "_roughness.png")
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	mat.uv1_scale = uv
	return mat

func hero(scene: PackedScene, title: String, at: Vector3) -> Node3D:
	var prop := scene.instantiate() as Node3D
	prop.name = title
	prop.position = at
	add_child(prop, true)
	return prop

func work_chair(at: Vector3, angle: float) -> void:
	var chair := MeshInstance3D.new()
	chair.name = "Oak Work Chair"
	chair.mesh = WORK_CHAIR
	chair.position = at
	chair.rotation.y = angle
	add_child(chair)
	block_collision(chair, Vector3(0, 0.38, 0), Vector3(0.42, 0.76, 0.43))

func block_collision(parent: Node3D, at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = at
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)

func enable_glass() -> void:
	glass.albedo_color.a = 0.22
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

func batch(at: Vector3, size: Vector3, mat: Material, rotation := Basis.IDENTITY) -> void:
	if not _batches.has(mat):
		_batches[mat] = []
	_batches[mat].append(Transform3D(rotation.scaled_local(size), at))

func flush() -> void:
	for mat: Material in _batches:
		var mesh := BoxMesh.new()
		mesh.size = Vector3.ONE
		mesh.material = mat
		instances("TrimBatch", mesh, _batches[mat])
	_batches.clear()

func instances(title: String, mesh: Mesh, parts: Array) -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = parts.size()
	for i in parts.size():
		multi.set_instance_transform(i, parts[i])
	var node := MultiMeshInstance3D.new()
	node.name = title
	node.multimesh = multi
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node, true)
