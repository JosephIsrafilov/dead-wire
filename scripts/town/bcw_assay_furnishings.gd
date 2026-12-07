extends "res://scripts/town/foundation_room_fittings.gd"

const REPORT := Vector3(-2.14, 1.15, 0.37)
const MAP := Vector3(3.28, 1.71, -1.77)
const LEDGER := Vector3(2.04, 1.17, 0.50)
const SAFE := Vector3(2.69, 0.89, 2.89)
const EXIT := Vector3(0, 1.23, -4.50)
const AUDITOR := Vector3(-1.92, 0.00, 3.59)
const SAFE_MODEL := preload("res://assets/models/props/town_interiors/hero_halls_safe_1890.glb")
const BALANCE_MODEL := preload("res://assets/models/props/town_interiors/hero_assay_balance_1890.glb")
const SHELL := preload("res://assets/models/town/interiors/bcw_assay_shell.glb")
const FURNACE := preload("res://assets/models/props/town_interiors/hero_assay_furnace_1890.glb")
const LEDGER_PROP := preload("res://assets/models/props/town_interiors/kit_open_ledger_1890.glb")
const DESK := preload("res://assets/models/props/town_interiors/kit_victorian_desk.glb")
const PENDANT := preload("res://assets/models/props/town_interiors/kit_pendant_green_shade.glb")
const MILLWORK := preload("res://scripts/town/bcw_assay_millwork.gd")
const WAGES_SPREAD := preload("res://assets/textures/town_v2/print/bcw_wages_spread.png")
const ASSAY_SPREAD := preload("res://assets/textures/town_v2/print/bcw_assay_spread.png")
const SIZE := Vector3(6.8, 3.6, 9.4)

var walnut := textured_surface(TEXTURES + "mahogany", "aa7c56", Vector3(1.24, 1.0, 1), .52)
var molding := textured_surface(TEXTURES + "mahogany", "876448", Vector3.ONE, .47)
var sediment := textured_surface("cast_iron", "ffc693", Vector3.ONE, 0.78)
var baize := textured_surface("res://assets/textures/office_surfaces/blotter", "b2bda8", Vector3.ONE, 0.97)
var porcelain := textured_surface("worn_enamel", "e4decb", Vector3.ONE, 0.65)

func build() -> void:
	stances = [Vector3(-1.17,0.03,-0.69), Vector3(1.76,0.03,-1.95),
		Vector3(1.03,0.03,-0.80), Vector3(1.50,0.03,2.05), Vector3(0,0.03,-3.16)]
	enable_glass()
	grounding = GROUNDING.new()
	grounding.name = "RoomGrounding"
	add_child(grounding)
	_mount_shell()
	var joinery := MILLWORK.new()
	joinery.name = "Cashier Cage and Reagent Cabinets"
	add_child(joinery)
	joinery.build(self)
	paymaster()
	assay_bench()
	_mount_furnace()
	auditor_desk()
	daylight(6.8, 9.4, Color("d3e2fa"), 2.45, 39.0, Vector3(0.72, 0.63, 1.97))
	_pendant(Vector3(-2.05, 2.46, -.41), 1.55)
	_pendant(Vector3(-2.05, 2.53, 2.51), 1.20)
	lamp(Vector3(2.61,1.12,.78), Color("ffcc8b"), 1.18, true)
	lamp(Vector3(3.05,1.18,2.37), Color("e9c297"), .95)
	_soft_light("Safe Brass Dial Bounce", Vector3(2.28,1.63,2.24), Color("dfc3a6"), .68, 2.65)
	grounding.build(&"assay", SIZE, molding, [
		[Vector3(2.05,.003,.94), Vector2(2.74,1.80)], [Vector3(2.75,.003,3.30), Vector2(1.55,1.21)],
		[Vector3(-2.25,.003,.80), Vector2(2.16,1.13)], [Vector3(-2.07,.003,2.88), Vector2(1.79,1.12)],
		[Vector3(-2.73,.003,1.56), Vector2(1.61,1.66)],
	])
	var bowl := Vector3(-2.63, .105, -3.29)
	cylinder("Spittoon Foot", bowl - Vector3.UP * .073, .122, .059, brass)
	cylinder("Brass Spittoon", bowl, .147, .11, brass, .101)
	cylinder("Spittoon Mouth", bowl + Vector3.UP * .057, .109, .007, iron)
	flush()

func _mount_shell() -> void:
	var shell := hero(SHELL, "BCW Masonry Assay Shell", Vector3.ZERO)
	_tone(shell, {"Oiled walnut": Color("b68863"), "Lime plaster": Color("c7beaa"),
		"Pressed brick": Color("c09983"), "Dressed stone": Color("b2b5b0")})
	block_collision(self, Vector3(0,-.10,0), Vector3(6.8,.2,9.4))
	block_collision(self, Vector3(0,3.68,0), Vector3(6.8,.16,9.4))
	block_collision(self, Vector3(0,1.8,4.79), Vector3(6.8,3.6,.18))
	block_collision(self, Vector3(0,1.8,-4.80), Vector3(6.8,3.6,.20))
	block_collision(self, Vector3(0,.008,-4.00), Vector3(2.81,.034,1.34))
	FootstepSurfaceResolver.tag(get_child(get_child_count()-1), &"stone")
	for side in [-1.0,1.0]:
		block_collision(self, Vector3(side*3.49,1.8,0), Vector3(.18,3.6,9.4))
		var x: float = side*1.904
		_arch_glass(x)
		grounding.sunbeams(Vector3(x,2.14,-4.7), 1.49)
	var transom := QuadMesh.new()
	transom.size = Vector2(1.20,.501)
	transom.material = _glazing()
	_pane("Door Transom Glass", Vector3(0,2.68,-4.94), transom)
	cylinder("Latch", Vector3(.44,1.01,-4.63), .046,.072,brass).rotation.x = PI*.5

func _glazing() -> StandardMaterial3D:
	var mat := paint("c5d0c1", .20)
	mat.albedo_color.a = .22
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat

func _arch_glass(x: float) -> void:
	var shape: Array[Vector2] = [Vector2(-.745,1.421), Vector2(.745,1.421), Vector2(.745,2.252)]
	for i in range(1,13):
		var a := PI*i/12.0
		shape.append(Vector2(.745*cos(a),2.252+.608*sin(a)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(_glazing())
	for i in range(1,shape.size()-1):
		for v: Vector2 in [shape[0],shape[i+1],shape[i]]:
			st.set_uv(Vector2(v.x/1.49+.5,(2.86-v.y)/1.44))
			st.add_vertex(Vector3(v.x,v.y,0))
	st.generate_normals()
	_pane("Front Window Glass", Vector3(x,0,-4.952), st.commit())

func _pane(title: String, at: Vector3, mesh: Mesh) -> void:
	var pane := MeshInstance3D.new()
	pane.name = title
	pane.position = at
	pane.mesh = mesh
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pane, true)

func _tone(model: Node3D, colors: Dictionary) -> void:
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for index in mesh.mesh.get_surface_count():
			var src := mesh.get_active_material(index) as StandardMaterial3D
			if src != null and colors.has(src.resource_name):
				var finish := src.duplicate() as StandardMaterial3D
				finish.albedo_color *= colors[src.resource_name]
				mesh.set_surface_override_material(index, finish)

func worktop(title: String, p: Vector3, size: Vector3, panels: int) -> void:
	box(title, p, size, walnut, true)
	var z := p.z - size.z*.5
	var y := p.y + size.y*.5
	box("Rounded Walnut Slab", Vector3(p.x,y,z+size.z*.5), Vector3(size.x+.106,.066,size.z+.095), molding)
	box("Walnut Plinth", Vector3(p.x,.09,z-.020), Vector3(size.x+.035,.148,.076), molding)
	box("Walnut Apron", Vector3(p.x,y-.102,z-.021), Vector3(size.x+.035,.073,.068), walnut)
	var span := size.x/panels
	for i in panels:
		var x := p.x-size.x*.5+span*(i+.5)
		batch(Vector3(x,.54,z-.016), Vector3(span-.095,.60,.047), molding)
		batch(Vector3(x,.54,z-.037), Vector3(span-.171,.49,.035), walnut)
		batch(Vector3(x,.54,z-.052), Vector3(span-.238,.418,.019), molding)

func paymaster() -> void:
	_ledger("Curved Wages Ledger", Vector3(LEDGER.x,1.103,LEDGER.z+.043), WAGES_SPREAD).rotation.y = PI+.11
	var safe := hero(SAFE_MODEL, "Halls Cast-Iron Safe", Vector3(2.75,0,3.30))
	block_collision(safe, Vector3(0,.62,.03), Vector3(1.10,1.22,.72))
	print_at("Hall Safe Cartouche", Vector3(2.75,1.00,2.878), Vector2(.48,.16),
		preload("res://assets/textures/town_v2/print/foundation_safe.png"), Vector3(0,180,0))
	box("Rail Survey Frame", MAP + Vector3(.037,0,0), Vector3(.060,.92,1.22), molding)
	print_at("Rail Survey of 1885", MAP - Vector3(.008,0,0), Vector2(1.13,.83),
		preload("res://assets/textures/town_v2/print/foundation_survey.png"), Vector3(0,-90,0))
	for y in [-.438,.438]:
		cylinder("Survey Walnut Roller", MAP+Vector3(-.012,y,0), .023,1.185,walnut).rotation.x = PI*.5
		for z in [-.603,.603]:
			cylinder("Survey Roller Ferrule", MAP+Vector3(-.012,y,z), .030,.047,brass).rotation.x = PI*.5

func _ledger(title: String, point: Vector3, spread: Texture2D) -> Node3D:
	var prop := hero(LEDGER_PROP, title, point)
	for mesh: MeshInstance3D in prop.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var base := mesh.get_active_material(i) as StandardMaterial3D
			if base.resource_name == "Ruled day book":
				var paper_mat := base.duplicate() as StandardMaterial3D
				paper_mat.albedo_texture = spread
				mesh.set_surface_override_material(i, paper_mat)
	return prop

func _mount_furnace() -> void:
	var furnace := hero(FURNACE, "West Wall Brick Muffle Furnace", Vector3(-2.78,0,1.61))
	_tone(furnace, {"Pressed brick": Color("c89882"), "Dressed stone": Color("b7a991")})
	for piece: MeshInstance3D in furnace.find_children("*", "MeshInstance3D", true, false):
		for i in piece.mesh.get_surface_count():
			var mat := piece.get_active_material(i) as StandardMaterial3D
			if mat.resource_name == "Furnace seam":
				var glow := mat.duplicate() as StandardMaterial3D
				glow.emission_enabled = true
				glow.emission = Color("c26836")
				glow.emission_energy_multiplier = .63
				piece.set_surface_override_material(i,glow)
	block_collision(furnace, Vector3(.071,.81,0), Vector3(1.40,1.62,1.59))
	block_collision(furnace, Vector3(.05,.15,.91), Vector3(.36,.30,.36))
	_soft_light("Muffle Door Warm Bounce",Vector3(-2.01,.99,1.58),Color("dc8248"),.73,1.69)

func _pendant(p: Vector3, power: float) -> void:
	var lamp_node := hero(PENDANT, "Green Enamel Pendant", p)
	for piece: MeshInstance3D in lamp_node.find_children("*", "MeshInstance3D", true, false):
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in piece.mesh.get_surface_count():
			var mat := piece.get_active_material(i) as StandardMaterial3D
			if mat.resource_name == "Milk glass":
				var bulb := mat.duplicate() as StandardMaterial3D
				bulb.emission_enabled = true
				bulb.emission = Color("f9c480")
				bulb.emission_energy_multiplier = .61
				piece.set_surface_override_material(i,bulb)
	_soft_light("Green Pendant Fill", p+Vector3.UP*.14, Color("ecc58d"), power, 4.1)

func _soft_light(title: String, p: Vector3, tint: Color, power: float, reach: float) -> void:
	var fill := OmniLight3D.new()
	fill.name = title
	fill.position = p
	fill.light_color = tint
	fill.light_energy = power
	fill.omni_range = reach
	fill.omni_attenuation = 1.40
	fill.shadow_enabled = false
	add_child(fill,true)

func assay_bench() -> void:
	worktop("Assayer's Bench", Vector3(-2.25,.526,.80), Vector3(1.87,1.052,.86), 3)
	_ledger("Curved Assay Book", Vector3(REPORT.x,1.091,REPORT.z+.038), ASSAY_SPREAD).rotation.y = PI-.16
	var balance := hero(BALANCE_MODEL, "Cased Assayer Balance", Vector3(-2.20, 1.11, 0.99))
	var glazing := balance.find_child("Glazing", true, false) as MeshInstance3D
	glazing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 4:
		var sample := Vector3(-3.0 + i * 0.135,1.17,1.10)
		cylinder("Ore Sample Crucible",sample,0.052,0.15,porcelain,0.028)
		box("Ore",sample + Vector3.UP * 0.079, Vector3(0.066,0.038,0.058),sediment).rotation.y = i * 0.9
	worktop("1885 Sample Shelf", Vector3(-3.13,.58,-1.48), Vector3(.38,1.16,1.87), 1)
	var cork := paint("8e6c46", .92)
	for i in 7:
		var sample := Vector3(-3.06,1.16,-2.21 + i * 0.214)
		var settled := .024 + .009 * ((i * 3) % 7)
		cylinder("Yellow Boy Sediment", sample + Vector3.UP * (.009 + settled * .5), .044, settled, sediment)
		cylinder("Water Sample Glass Body", sample + Vector3.UP * .080, .052, .160, glass).cast_shadow = 0
		cylinder("Glass Shoulders", sample + Vector3.UP * .182, .020, .044, glass, .052).cast_shadow = 0
		cylinder("Narrow Glass Neck", sample + Vector3.UP * .221, .020, .034, glass).cast_shadow = 0
		cylinder("Rolled Glass Lip", sample + Vector3.UP * .241, .024, .012, glass).cast_shadow = 0
		cylinder("Vial Cork", sample + Vector3.UP * .253, .018, .024, cork, .016)
		print_at("Numbered Sample Ticket", sample + Vector3(0.054,0.021,0), Vector2(0.16,0.078),
			preload("res://assets/textures/town_v2/print/foundation_samples.png"),Vector3(0,90,0))

func auditor_desk() -> void:
	var p := Vector3(-2.02,0,2.85)
	var desk := hero(DESK, "Auditor's Handled Walnut Desk", p)
	desk.rotation.y = PI
	_tone(desk, {"Oak": Color("b59a80"), "Mahogany": Color("b28b78")})
	block_collision(desk, Vector3(0,.397,0), Vector3(1.47,.795,.724))
	var rug := PRINT.place(self, "Burgundy Woven Auditor Rug", Vector3(-1.65,.012,3.17),
		Vector2(2.56,2.53), preload("res://assets/textures/town_v2/print/print_parlor_rug.png"), Vector3(-90,0,0))
	rug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	print_at("Five Dollar Advance Forms", p + Vector3(.17,.822,-.080), Vector2(.26,.28),
		preload("res://assets/textures/town_v2/print/foundation_advance.png"), Vector3(-90,-14,0))
	var ledger := _ledger("Auditor's Open Ledger", p+Vector3(-.30,.803,.005), WAGES_SPREAD)
	ledger.scale = Vector3.ONE*.81
	ledger.rotation.y = -.15
	work_chair(Vector3(-2.66,0,3.54), PI-.12)
	var decanter := p + Vector3(.55,.863,.098)
	cylinder("Springwater",decanter, .071,.113,paint("7f9c8f",.37))
	cylinder("Sealed Springwater Decanter",decanter+Vector3.UP*.027,.083,.18,glass).cast_shadow = 0
	cylinder("Decanter Glass Neck",decanter+Vector3.UP*.142,.037,.086,glass,.049).cast_shadow = 0
	cylinder("Wax Seal",decanter+Vector3.UP*.195,.037,.045,paint("472821",.71))
	var stand := p + Vector3(-0.52, 0.80, -0.18)
	var shade := paint("345f48", .34, .15)
	var chimney := glass.duplicate() as StandardMaterial3D
	chimney.albedo_color = Color(.96, .81, .52, .27)
	cylinder("Auditor Lamp Brass Foot", stand + Vector3.UP * .017, .087, .034, brass, .100).cast_shadow = 0
	cylinder("Auditor Lamp Stem", stand + Vector3.UP * .093, .027, .122, brass, .039).cast_shadow = 0
	cylinder("Auditor Lamp Font", stand + Vector3.UP * .178, .056, .051, brass, .061).cast_shadow = 0
	cylinder("Auditor Lamp Chimney", stand + Vector3.UP * .285, .025, .164, chimney, .041).cast_shadow = 0
	cylinder("Auditor Lamp Green Shade", stand + Vector3.UP * .287, .058, .076, shade, .144).cast_shadow = 0
	_soft_light("AuditorDeskWarmKey", Vector3(-2.22, 1.18, 2.86), Color("f2bc79"), 0.52, 1.95)
