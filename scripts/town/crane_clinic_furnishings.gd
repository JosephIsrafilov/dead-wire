extends "res://scripts/town/foundation_room_fittings.gd"

const CASEBOOK := Vector3(1.50, 0.97, 2.22)
const VIALS := Vector3(2.45, 1.12, -0.38)
const CABINET := Vector3(-2.69, 1.45, 2.44)
const COUCH := Vector3(-1.96, 0.91, -0.26)
const EXIT := Vector3(0, 1.19, -3.90)
var linen := textured_surface("burlap_cloth", "fffaf3", Vector3(2, 2, 1), 0.94)
var worn := pbr("plaster","8e897c",Vector3(3,2,1))
var blue_bottle := paint("29445d",0.29,0.17)
var amber_bottle := paint("8c552e",0.25,0.16)
var rust := textured_surface("cast_iron", "ffd7a1", Vector3.ONE, 0.85)
var enamel := textured_surface("worn_enamel", "f4f4eb", Vector3.ONE, 0.42, 0.05)

func build() -> void:
	stances = [Vector3(1.05,0.02,0.91), Vector3(1.28,0.02,-0.80),
		Vector3(-1.31,0.02,2.15), Vector3(-0.73,0.02,-0.64), Vector3(0,0.02,-2.55)]
	enable_glass()
	var wallpaper := textured_surface("clinic_wallpaper", "e2ddcf", Vector3(2.8, 1.0, 1), 0.91)
	var panels := pbr("mahogany", "a59479", Vector3(2.0, 1.1, 1))
	shell(6.4, 8.2, 3.1, wallpaper, 1.49, oak, &"clinic", panels)
	shutters()
	covered_furniture()
	apothecary()
	doctors_desk()
	daylight(6.4, 8.2, Color("dfdfd9"), 0.78, 29.0, Vector3(-1.29, 0.16, -1.95))
	grounding.build(&"clinic", Vector3(6.4, 3.1, 8.2), panels, [
		[Vector3(-2.02, 0.003, -0.08), Vector2(1.23, 2.28)], [Vector3(-2.69, 0.003, 2.44), Vector2(0.86, 2.00)],
		[Vector3(1.68, 0.003, 2.54), Vector2(2.14, 1.08)], [Vector3(2.50, 0.003, -0.42), Vector2(1.01, 1.41)],
	])
	for side in [-1.0, 1.0]:
		var stain := Vector3(side * 1.79, 0.97, -3.962)
		wall_damage(stain)
		for i in 4:
			box("Fallen Plaster Chip", Vector3(stain.x + 0.12 * i, 0.009, -3.86 + 0.08 * sin(i * 1.5)),
				Vector3(0.024 + i * 0.009, 0.012, 0.038), worn).rotation.y = i * 0.42
	var stool := Vector3(-2.52, 0.45, 1.02)
	cylinder("Clinic Stool Seat", stool, 0.19, 0.059, oak).rotation.z = 0.03
	for i in 3:
		var a := i * TAU / 3.0 + 0.17
		cylinder("Clinic Stool Leg", stool + Vector3(cos(a) * 0.12, -0.235, sin(a) * 0.12),
			0.028, 0.433, oak).rotation.x = 0.15 * sin(a)
	print_at("Crane Practice Plate 1885", Vector3(1.09, 1.49, 3.990), Vector2(0.51, 0.23),
		preload("res://assets/textures/town_v2/print/clinic_1885.png"), Vector3(0, 180, -4))
	flush()

func wall_damage(at: Vector3) -> void:
	var damage := QuadMesh.new()
	damage.size = Vector2(0.96, 0.30)
	var surface := MeshInstance3D.new()
	surface.name = "Stained Plaster Under Shutters"
	surface.mesh = damage
	surface.position = at
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = GROUNDING.FLOOR_WEAR
	mat.set_shader_parameter("pigment", Color(0.22, 0.19, 0.14, 0.42))
	mat.set_shader_parameter("grit", 0.83)
	surface.material_override = mat
	add_child(surface, true)

func shutters() -> void:
	for side in [-1.0,1.0]:
		for i in 11:
			var y := 1.32 + i * 0.103
			var p := Vector3(side * 1.792,y,-3.994)
			batch(p,Vector3(1.44,0.081,0.095),oak,Basis(Vector3.RIGHT,0.27))
	for i in 3:
		var origin := Vector3(-1.64 + i * 0.12, 1.94 - i * 0.12, -3.83)
		grounding.window_haze(origin, 0.40 + i * 0.05, 1.90 + i * 0.09, 0.14, 0.021)
	if DisplayServer.get_name() == "headless":
		return
	var motes := GPUParticles3D.new()
	motes.name = "Dust in Shutter Light"
	motes.position = Vector3(-1.48,1.44,-1.96)
	motes.amount = 56
	motes.lifetime = 12.0
	motes.preprocess = 12.0
	motes.cast_shadow = 0
	var drift := ParticleProcessMaterial.new()
	drift.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	drift.emission_box_extents = Vector3(0.61,0.40,1.07)
	drift.gravity = Vector3.ZERO
	drift.direction = Vector3(1,0.11,0)
	drift.initial_velocity_min = 0.011
	drift.initial_velocity_max = 0.046
	var fleck := QuadMesh.new()
	fleck.size = Vector2(0.007,0.007)
	var grit := paint("bcb19a",0.94)
	grit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	grit.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fleck.material = grit
	motes.process_material = drift
	motes.draw_pass_1 = fleck
	add_child(motes)

func covered_furniture() -> void:
	var p := Vector3(-2.02,0.73,-0.08)
	box("Examination Couch Frame",p - Vector3.UP * 0.11,Vector3(1.02,0.16,1.96),oak,true)
	for x in [-0.43,0.43]:
		for z in [-0.87,0.87]:
			box("Couch Foot",Vector3(p.x + x,0.27,p.z + z),Vector3(0.094,0.54,0.098),oak,true)
	drape("Linen Couch Cover",p,Vector2(1.04,2.03),0.34)
	box("Pillow Under Linen",p + Vector3(0,0.053,0.68),Vector3(0.80,0.16,0.43),linen).rotation.z = -0.025
	var chair := Vector3(-1.96,0.54,3.36)
	box("Consulting Chair Seat",chair,Vector3(0.67,0.18,0.66),oak,true)
	for x in [-0.26,0.26]:
		for z in [-0.24,0.24]:
			box("Chair Leg", chair + Vector3(x,-0.27,z),Vector3(0.076,0.57,0.079),oak)
	box("Chair Back Under Linen",chair + Vector3(0,0.34,0.28),Vector3(0.67,0.57,0.075),linen).rotation.x = 0.11
	drape("Linen Chair Cover",chair + Vector3.UP * 0.078,Vector2(0.73,0.77),0.37)

func drape(title: String, p: Vector3, dims: Vector2, drop: float) -> void:
	var sheet := SurfaceTool.new()
	sheet.begin(Mesh.PRIMITIVE_TRIANGLES)
	for along in 12:
		for across in 14:
			for corner in [Vector2(0,0),Vector2(1,0),Vector2(0,1),Vector2(1,0),Vector2(1,1),Vector2(0,1)]:
				var uv := Vector2((across + corner.x) / 14.0, (along + corner.y) / 12.0)
				var x := (uv.x - 0.5) * 2.0
				var z := (uv.y - 0.5) * 2.0
				var edge := maxf(absf(x), absf(z))
				var y := -drop * smoothstep(0.69,1.0,edge) + 0.017 * sin(32.0 * z + 4 * x) * edge
				sheet.set_uv(uv)
				sheet.add_vertex(Vector3(x * dims.x * 0.5,y,z * dims.y * 0.5))
	sheet.generate_normals()
	var cloth := MeshInstance3D.new()
	cloth.name = title
	cloth.mesh = sheet.commit()
	cloth.position = p
	var both := linen.duplicate() as StandardMaterial3D
	both.cull_mode = BaseMaterial3D.CULL_DISABLED
	cloth.material_override = both
	add_child(cloth)

func apothecary() -> void:
	box("Apothecary Cabinet Back",CABINET + Vector3(-0.29,0,0),Vector3(0.18,2.09,1.76),oak,true)
	for z in [-0.87,0.87]:
		box("Apothecary End",CABINET + Vector3(-0.03,0,z),Vector3(0.61,2.08,0.08),oak,true)
	var blue: Array[Transform3D] = []
	var amber: Array[Transform3D] = []
	for row in 4:
		var at := CABINET + Vector3(-0.02,-0.69 + row * 0.41,0)
		box("Bottle Shelf",at,Vector3(0.59,0.058,1.68),oak)
		for i in 9:
			var p := at + Vector3(-0.07 + (i % 2) * 0.07,0.137,-0.72 + i * 0.18)
			var instance := Transform3D(Basis.IDENTITY.scaled(Vector3(0.85,0.82 + i % 4 * 0.07,0.93)),p)
			if (i + row * 2) % 3 == 0:
				blue.append(instance)
			else:
				amber.append(instance)
			batch(p + Vector3(0.048,0,0),Vector3(0.006,0.060,0.060),paper)
			batch(p + Vector3(0,0.10,0),Vector3(0.050,0.055,0.049),oak)
	instances("Cobalt Bottles",cylinder_mesh(0.057,0.176,blue_bottle),blue)
	instances("Amber Bottles",cylinder_mesh(0.057,0.176,amber_bottle),amber)
	counter("Sample Bench",Vector3(2.50,0.43,-0.42),Vector3(0.76,0.87,1.22))
	box("Enamel Tray",Vector3(2.53,0.91,-0.40),Vector3(0.54,0.036,0.51),enamel)
	for i in 6:
		var p := Vector3(2.42 + i % 2 * 0.24,0.974,-0.59 + (i / 2) * 0.17)
		cylinder("Ochre Sediment",p,0.031,0.052,rust)
		cylinder("1885 Sample Tube",p + Vector3.UP * 0.087,0.037,0.23,glass).cast_shadow = 0
		cylinder("Tube Cork",p + Vector3.UP * 0.21,0.032,0.042,oak)

func doctors_desk() -> void:
	counter("Crane's Oak Desk",Vector3(1.68,0.44,2.54),Vector3(1.79,0.90,0.76))
	book(CASEBOOK - Vector3(0,0.047,0),rust)
	cylinder("Stopped Clock Dial",Vector3(2.22,1.23,2.83),0.16,0.055,enamel).rotation.x = PI * 0.5
	box("Clock Frame",Vector3(2.22,1.20,2.91),Vector3(0.35,0.39,0.18),oak)
	box("Minute Hand",Vector3(2.25,1.246,2.796),Vector3(0.112,0.011,0.013),iron).rotation.z = 0.39
	box("Hour Hand",Vector3(2.20,1.26,2.795),Vector3(0.087,0.016,0.014),iron).rotation.z = -1.01
	var p := Vector3(2.58,0.85,3.47)
	cylinder("Enamel Wash Basin",p,0.33,0.17,enamel,0.22)
	cylinder("Basin Rim",p + Vector3.UP * 0.081,0.341,0.027,iron)
	cylinder("Basin Interior",p + Vector3.UP * 0.099,0.311,0.013,enamel)
	cylinder("Basin Stand",p - Vector3.UP * 0.48,0.091,0.76,iron)
