extends Node3D

const PRINT := preload("res://scripts/town/period_print_surface.gd")
const L := preload("res://scripts/town/black_creek_layout.gd")
const DRAIN_POINTS: PackedVector3Array = [Vector3(24.3, 0.063, -26.3), Vector3(27.1, 0.048, -25.6),
	Vector3(28.55, 0.037, -24.3), Vector3(L.CREEK_X - 4.55, 0.026, -23.5),
	Vector3(L.CREEK_X - 3.28, -0.107, -22.65)]
const FACADES := {
	"Miller": ["SouthBuildings/MillerMercantile", "recessed window shadow", "ffb265", 0.36],
	"Assay": ["NorthBuildings/CompanyAssayOffice", "recessed window shadow", "e2a56f", 0.25],
	"Chronicle": ["NorthBuildings/ChroniclePrintShop", "recessed window shadow", "ffc078", 0.42],
	"Marshal": ["NorthBuildings/stone_calaboose", "dark_glass", "eab878", 0.23],
	"Hargrove": ["SouthBuildings/HargroveBoardingHouse", "darkglass", "ffc280", 0.34],
}
const PORCH_TIMBER := preload("res://assets/textures/town_v1/boardwalk_planks_128.png")
const WOOD_GRAIN := preload("res://assets/textures/town_v2/plank_albedo.png")
const CLAY := preload("res://assets/textures/town_v2/clay_albedo.png")
var window_materials: Dictionary = {}
var clinic_glass: Array[StandardMaterial3D] = []
var _boards := _mat("a38a68", PORCH_TIMBER)
var _dark := _mat("584737", WOOD_GRAIN)
var _iron := _mat("383835", null, 0.64)
var _brass := _mat("af8955", null, 0.48)
var _stone := _mat("7e7765", preload("res://assets/textures/town_v2/stone_albedo.png"))

static func mount(builder: Node3D) -> void:
	var polish := new()
	polish.name = "FoundationPolish"
	builder.add_child(polish)
	polish._thresholds()
	polish._drain()
	polish._prepare_glazing(builder)

func _thresholds() -> void:
	var mil := _zone("MillerThreshold", L.PORCHES[&"mercantile_porch"][0] - Vector3.UP * 0.31)
	_tread(mil,"Lower Store Threshold",Vector3(0,0.225,-0.30),Vector3(1.64,0.15,0.49), _boards)
	_tread(mil,"Upper Store Threshold",Vector3(0,0.152,0.56),Vector3(1.31,0.30,1.19), _boards)
	_box(mil,"Post Box Mount",Vector3(1.93,0.79,0.14),Vector3(0.18,0.96,0.18),_dark,true)
	_box(mil,"MillerPostBox",Vector3(1.93,1.24,0.09),Vector3(0.45,0.35,0.30),_iron,true)
	_box(mil,"Mail Slot",Vector3(1.93,1.30,-0.073),Vector3(0.29,0.031,0.027),_brass)
	_box(mil,"Mail Roof",Vector3(1.93,1.43,0.08),Vector3(0.51,0.04,0.35),_dark).rotation.x = 0.13
	PRINT.place(mil,"Mail Marker",Vector3(1.93,1.18,-0.071),Vector2(0.24,0.11),
		preload("res://assets/textures/town_v2/print/foundation_mail.png"),Vector3(0,180,0))
	_box(mil,"Store Scale Pedestal",Vector3(-2.46,0.58,0.19),Vector3(0.43,0.55,0.40),_dark,true)
	_box(mil,"Platform Scale",Vector3(-2.46,0.878,0.19),Vector3(0.36,0.075,0.34),_iron)
	_box(mil,"Scale Column",Vector3(-2.46,1.08,0.31),Vector3(0.050,0.34,0.048),_iron)
	_box(mil,"Brass Steelyard",Vector3(-2.46,1.23,0.31),Vector3(0.40,0.035,0.047),_brass)
	var assay := _zone("AssayThreshold",L.PORCHES[&"assay_porch"][0] - Vector3.UP * 0.31)
	_tread(assay,"Stone Sill",Vector3(0,0.152,-0.88),Vector3(1.32,0.30,1.20),_stone)
	for x in [-0.29,0.29]:
		_box(assay,"Scraper Foot",Vector3(0.99 + x,0.334,-0.19),Vector3(0.092,0.085,0.13),_iron)
	_box(assay,"AssayStepScraper",Vector3(0.99,0.402,-0.19),Vector3(0.70,0.056,0.069),_iron)
	_box(assay,"Tariff Plate Backing",Vector3(1.04,1.45,-0.80),Vector3(0.55,0.28,0.045),_brass)
	PRINT.place(assay,"Division Plate",Vector3(1.04,1.45,-0.772),Vector2(0.46,0.22),
		preload("res://assets/textures/town_v2/print/assay.png"))
	var print_shop := _zone("ChronicleThreshold",L.PORCHES[&"chronicle_porch"][0] - Vector3.UP * 0.31)
	_tread(print_shop,"Printer Sill",Vector3(0,0.152,-0.93),Vector3(1.34,0.30,1.14),_boards)
	_box(print_shop,"ChroniclePaperRack",Vector3(-1.51,0.48,0.30),Vector3(0.59,0.32,0.52),_dark,true)
	_box(print_shop,"Paper Rack Slanted Back",Vector3(-1.51,0.79,0.23),
		Vector3(0.57,0.56,0.066),_boards).rotation.x = -0.23
	for i in 4:
		PRINT.place(print_shop,"Street Edition",Vector3(-1.72 + i * 0.12,0.83,0.294 + (i % 2) * 0.013),
			Vector2(0.18,0.32),preload("res://assets/textures/town_v2/print/newspaper_2.png"),Vector3(-13,0,0),0.009)
	var clinic := _zone("CraneThreshold", L.PORCHES[&"clinic_porch"][0] - Vector3.UP * 0.31)
	clinic.rotation.y = L.CLINIC_YAW
	_tread(clinic,"Dusty Lower Tread",Vector3(0,0.075,-1.52),Vector3(2.58,0.15,0.60),_boards,&"stairs")
	_tread(clinic,"Upper Clinic Threshold",Vector3(0,0.152,0.91),Vector3(1.35,0.30,0.93),_boards)
	_box(clinic,"Notice Plate",Vector3(1.21,1.48,1.21),Vector3(0.46,0.27,0.05),_dark)
	PRINT.place(clinic,"ClinicChainNotice",Vector3(1.21,1.48,1.178),Vector2(0.43,0.24),
		preload("res://assets/textures/town_v2/print/closed.png"),Vector3(0,180,0))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.017
	ring.outer_radius = 0.027
	ring.rings = 10
	ring.ring_segments = 6
	for side in [-1.0,1.0]:
		for i in 6:
			var link := MeshInstance3D.new()
			link.mesh = ring
			link.material_override = _iron
			link.position = Vector3(1.21 + side * (0.194 - i * 0.026),1.77 - i * 0.028,1.17)
			link.rotation_degrees = Vector3(90.0 if i % 2 else 48.0,-side * 31.0,0.0)
			clinic.add_child(link)

func _drain() -> void:
	var zone := _zone("YellowBoyDrain",Vector3.ZERO)
	var ochre := _mat("b88043",CLAY)
	ochre.roughness = 0.65
	var crust := _mat("85502c",CLAY)
	for spec in [[-0.31, -0.22,0.02,0.168,_dark], [0.22,0.31,0.02,0.168,_dark],
			[-0.31,0.31,-0.032,0.042,_boards], [-0.19,0.19,0.038,0.052,ochre]]:
		_strip(zone,spec[0],spec[1],spec[2],spec[3],spec[4])
	for i in DRAIN_POINTS.size() - 2:
		var a := DRAIN_POINTS[i]
		var b := DRAIN_POINTS[i + 1]
		for idx in 5:
			var t := (idx + 0.4) / 5.0
			var p := a.lerp(b,t)
			var offset := Vector3(0.0, maxf(0.016 - p.y, 0.0), sin(i * 2.4 + idx * 1.7) * 0.31)
			var stain := _box(zone,"Rust Crust",p + offset,Vector3(0.35 + 0.16 * idx,0.025,0.065),crust)
			stain.rotation.y = -0.26 + 0.35 * sin(idx * 1.4)

func _strip(zone: Node3D, left: float, right: float, bottom: float, top: float, material: Material) -> void:
	var rings: Array[PackedVector3Array] = []
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in DRAIN_POINTS.size():
		var prior := DRAIN_POINTS[maxi(0,i - 1)]
		var next := DRAIN_POINTS[mini(i + 1,DRAIN_POINTS.size() - 1)]
		var parallel := (next - prior).normalized()
		var axis := Vector3(-parallel.z,0,parallel.x).normalized()
		var at := DRAIN_POINTS[i]
		rings.append(PackedVector3Array([at + axis * left + Vector3.UP * bottom,
			at + axis * right + Vector3.UP * bottom, at + axis * right + Vector3.UP * top,
			at + axis * left + Vector3.UP * top]))
	for i in rings.size() - 1:
		for side in 4:
			var next := (side + 1) % 4
			for entry in [[i,side,0.0],[i + 1,side,0.0],[i,next,1.0],
					[i,next,1.0],[i + 1,side,0.0],[i + 1,next,1.0]]:
				mesh.set_uv(Vector2(float(entry[0]) * 1.75,entry[2]))
				mesh.add_vertex(rings[entry[0]][entry[1]])
	mesh.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = mesh.commit()
	var both := material.duplicate() as StandardMaterial3D
	both.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = both
	zone.add_child(node)

func _prepare_glazing(builder: Node3D) -> void:
	for label in FACADES:
		var config: Array = FACADES[label]
		var facade := builder.get_node_or_null(config[0]) as Node3D
		if facade == null and label == "Marshal":
			for child: Node3D in builder.get_node("NorthBuildings").get_children():
				if child.position.is_equal_approx(L.MARSHAL):
					facade = child
					break
		window_materials[label] = _glass(facade, config[1], config[2], config[3])
	clinic_glass = _glass(builder.get_node("SouthBuildings/CraneClinic"), "recessed window shadow", "161d1c", 0.0)

func _glass(facade: Node3D, material_name: String, tint: String, energy: float) -> Array[StandardMaterial3D]:
	var results: Array[StandardMaterial3D] = []
	if facade == null:
		return results
	var meshes := facade.find_children("*", "MeshInstance3D", true, false)
	if facade is MeshInstance3D:
		meshes.push_front(facade)
	var copies := {}
	for item: MeshInstance3D in meshes:
		if item.mesh == null:
			continue
		for i in item.mesh.get_surface_count():
			var material := item.get_active_material(i) as StandardMaterial3D
			if material == null or material.resource_name.to_lower() != material_name:
				continue
			if not copies.has(material):
				var local := material.duplicate() as StandardMaterial3D
				local.emission = Color(tint)
				local.emission_energy_multiplier = energy
				local.emission_enabled = false
				local.set_meta(&"day_albedo", local.albedo_color)
				copies[material] = local
				results.append(local)
			item.set_surface_override_material(i, copies[material])
	return results

func apply_window_light(lit: bool) -> void:
	for label in window_materials:
		for material: StandardMaterial3D in window_materials[label]:
			material.emission_enabled = lit
			var day: Color = material.get_meta(&"day_albedo")
			material.albedo_color = day.lerp(material.emission,0.29) if lit else day

func _zone(title: String, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = title
	node.position = at
	add_child(node)
	return node

func _mat(tint: String, texture: Texture2D, metallic := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(tint)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	material.albedo_texture = texture
	material.roughness = 0.89
	material.metallic = metallic
	return material

func _tread(parent: Node3D, title: String, at: Vector3, dims: Vector3, material: Material,
		surface := &"boardwalk") -> void:
	var box := _box(parent,title,at,dims,material,true)
	var body := box.get_child(0) as StaticBody3D
	body.add_to_group(&"street_tread")
	FootstepSurfaceResolver.tag(body, surface)

func _box(parent: Node3D, title: String, at: Vector3, dims: Vector3, material: Material,
		solid := false) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = title
	node.position = at
	var mesh := BoxMesh.new()
	mesh.size = dims
	mesh.material = material
	node.mesh = mesh
	parent.add_child(node, true)
	if solid:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		var shape := BoxShape3D.new()
		shape.size = dims
		var collider := CollisionShape3D.new()
		collider.shape = shape
		body.add_child(collider)
		node.add_child(body)
	return node
