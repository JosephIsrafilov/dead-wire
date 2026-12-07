extends "res://scripts/town/foundation_room_fittings.gd"

const LEDGER := Vector3(-1.58, 1.14, 0.02)
const POST := Vector3(2.47, 1.59, 0.11)
const OIL := Vector3(-2.31, 1.16, -1.77)
const BOARD := Vector3(3.62, 1.55, -2.66)
const EXIT := Vector3(0, 1.25, -4.80)
const SACK := preload("res://assets/models/props/town_interiors/hero_burlap_sack_1890.glb")
const SCALES_AND_TILL := preload("res://assets/models/props/town_interiors/hero_mercantile_scales_till.glb")
const STOVE := preload("res://assets/models/stove_v1/stove_static.res")
const MILLWORK := preload("res://scripts/town/miller_mercantile_stock.gd")
const SHELL := preload("res://assets/models/town/interiors/miller_mercantile_shell.glb")
const MILKGLASS := preload("res://assets/models/props/town_interiors/kit_hanging_lamp_milkglass.glb")
const LEDGER_PROP := preload("res://assets/models/props/town_interiors/kit_open_ledger_1890.glb")
const DISPLAY := preload("res://assets/models/props/town_interiors/kit_glass_display_case.glb")
const STOOL := preload("res://assets/models/props/town_interiors/kit_wooden_stool.glb")
const BARREL := preload("res://assets/models/props/town_interiors/kit_barrel_and_crate.glb")
const OIL_PRINT := preload("res://assets/textures/town_v2/print/foundation_oil.png")
const ROOM_SIZE := Vector3(7.6, 3.4, 10.0)

var oiled := textured_surface(TEXTURES + "mahogany", "b38b66", Vector3(2.1, 1.0, 1), 0.47)
var oak_field := textured_surface(TEXTURES + "mahogany", "cc9c6c", Vector3(1.32, 1.0, 1), 0.58)
var pale_board := pbr("plank", "bd9b6d", Vector3(2.0, 1, 1))

func build() -> void:
	stances = [Vector3(0.0, 0.02, -0.42), Vector3(1.32, 0.02, -1.22),
		Vector3(-0.49, 0.02, -2.02), Vector3(1.96, 0.02, -2.83), Vector3(0, 0.02, -3.31)]
	grounding = GROUNDING.new()
	grounding.name = "RoomGrounding"
	add_child(grounding)
	_mount_shell()
	_shop_counter()
	var stock := MILLWORK.new()
	stock.name = "Merchants Stock and Postal Joinery"
	add_child(stock)
	stock.build(self)
	_island()
	_mount_stove()
	box("Notice Frame", BOARD + Vector3(0.018,0,0), Vector3(0.063,0.73,0.81), oiled)
	print_at("Storekeeper's Notices", BOARD - Vector3(0.023,0,0), Vector2(0.67,0.61),
		preload("res://assets/textures/town_v2/print/miller.png"), Vector3(0,-90,0))
	daylight(7.6, 10.0, Color("e3ebfa"), 2.55, 44.0, Vector3(0.25, 0.53, 1.44))
	lamp(Vector3(-2.58, 1.09, 0.83), Color("ffc278"), 1.34, true)
	_lustre(Vector3(0.14, 2.20, -1.62))
	_lustre(Vector3(-1.95, 2.20, 0.96))
	grounding.build(&"miller", ROOM_SIZE, pale_board, [
		[Vector3(-2.18, .003, .43), Vector2(3.18, 1.26)], [Vector3(2.58, .003, .38), Vector2(2.42, .89)],
		[Vector3(-2.67, .003, -1.43), Vector2(1.62, 1.09)], [Vector3(2.78, .003, -3.44), Vector2(1.35, 1.33)],
		[Vector3(0.05, .003, 2.64), Vector2(1.7, 2.05)], [Vector3(-3.03, .003, 4.17), Vector2(1.35, 1.13)],
	])
	grounding.floor_mark("Spilled Flour", Vector3(-.46,.006,3.35), Vector2(1.24,.76), Color("ceb88b"), .52, .14, .79)
	flush()

func _mount_shell() -> void:
	hero(SHELL, "Miller Mercantile Shell", Vector3.ZERO)
	# Keep collision separate from decorative boards and imported visual mesh triangles.
	block_collision(self, Vector3(0,-.10,0), Vector3(7.6,.2,10))
	block_collision(self, Vector3(0,3.48,0), Vector3(7.6,.16,10))
	block_collision(self, Vector3(0,1.70,5.08), Vector3(7.6,3.4,.16))
	for side in [-1.0, 1.0]:
		block_collision(self, Vector3(side * 3.88,1.70,0), Vector3(.16,3.4,10))
		var x: float = side * 2.128
		_pane("Front Window Glass", Vector3(x,1.85,-5.16), Vector2(2.2,1.18))
		grounding.sunbeams(Vector3(x,1.85,-5), 2.20)
	block_collision(self, Vector3(0,1.7,-5.10), Vector3(7.6,3.4,.20))
	_pane("Door Transom Glass", Vector3(0,2.609,-5.16), Vector2(1.17,.51))
	cylinder("Brass Door Latch", Vector3(.43,1.01,-4.94), .046, .07, brass).rotation.x = PI * .5

func _pane(title: String, at: Vector3, dimensions: Vector2) -> void:
	var mat := paint("c4c6ac", .22)
	mat.albedo_color.a = .22
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var mesh := QuadMesh.new()
	mesh.size = dimensions
	mesh.material = mat
	var piece := MeshInstance3D.new()
	piece.name = title
	piece.mesh = mesh
	piece.position = at
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(piece, true)

func _shop_counter() -> void:
	fielded_counter("Oiled Oak Sales Counter", Vector3(-2.19,.52,.37), Vector3(2.71,1.04,.85), 4)
	fielded_counter("Lamp Oil Counter", Vector3(-2.67,.51,-1.43), Vector3(1.30,1.02,.73), 2)
	fielded_counter("Display Case Return", Vector3(-3.02,.52,1.15), Vector3(.92,1.04,.77), 1)
	var ledger := hero(LEDGER_PROP, "Ruled Miller Ledger", Vector3(LEDGER.x,1.073,.085))
	ledger.rotation.y = PI - .12
	hero(SCALES_AND_TILL, "Counter Scales and Cash Till", Vector3(-2.58,1.073,.37)).rotation.y = .10
	hero(DISPLAY, "Glass Counter Display", Vector3(-2.99,1.072,1.15)).rotation.y = PI * .5
	for i in 4:
		var at := Vector3(-3.03,1.18,.84 + i * .176)
		box("Dry Goods in Display Tray", at, Vector3(.12,.038,.10), pale_board).rotation.y = .07 * i
	var at := Vector3(-3.26,1.115,.18)
	box("Coffee Mill Oak Drawer", at, Vector3(.24,.10,.23), oiled)
	cylinder("Coffee Mill Cast Body", at + Vector3.UP * .16, .099, .23, iron, .068)
	cylinder("Coffee Mill Hopper", at + Vector3.UP * .27, .125, .077, iron, .066)
	box("Coffee Mill Crank", at + Vector3(.07,.32,0), Vector3(.17,.018,.022), brass)
	cylinder("Coffee Mill Handle", at + Vector3(.145,.36,0), .022, .078, oiled)
	hero(STOOL, "Clerk's Turned Stool", Vector3(-1.95,0,1.28))
	block_collision(self, Vector3(-1.95,.252,1.28), Vector3(.43,.51,.43))
	for i in 4:
		var p := Vector3(-2.42 - .19 * i, 1.064, -1.49)
		box("Oil Canister", p + Vector3.UP * .075, Vector3(.15,.15,.27), iron).rotation.y = -.09 + .05 * i
		cylinder("Screwed Cap", p + Vector3(0,.17,.069), .028,.038,brass)
	print_at("Oil Ticket", Vector3(-2.32,.93,-1.825), Vector2(.32,.20),
		OIL_PRINT, Vector3(0,180,0))

func fielded_counter(title: String, at: Vector3, size: Vector3, bays: int) -> void:
	box(title, at, size, oiled, true)
	var top := at.y + size.y * .5
	var face := at.z - size.z * .5
	box("Oiled Oak Working Slab", Vector3(at.x,top,at.z), Vector3(size.x + .14,.066,size.z + .14), oiled)
	box("Milled Counter Apron", Vector3(at.x,top - .089,face - .034), Vector3(size.x + .06,.085,.084), oak_field)
	box("Rebated Counter Plinth", Vector3(at.x,.095,face - .021), Vector3(size.x + .06,.16,.093), oiled)
	var span := size.x / bays
	for i in bays:
		var x := at.x - size.x * .5 + span * (i + .5)
		batch(Vector3(x,.535,face - .006), Vector3(span - .091,.624,.046), oak_field)
		batch(Vector3(x,.535,face - .034), Vector3(span - .157,.509,.034), oiled)
		batch(Vector3(x,.535,face - .054), Vector3(span - .218,.444,.017), oak_field)
	for i in bays + 1:
		var x := at.x - size.x * .5 + span * i
		batch(Vector3(x,.558,face - .029), Vector3(.055,.76,.067), oiled)

func _island() -> void:
	var pair := hero(BARREL, "Coopered Island Barrel and Crate", Vector3(-.12,0,2.06))
	pair.rotation.y = .13
	block_collision(pair, Vector3(-.03,.36,-.025), Vector3(1.26,.72,.63))
	var second := hero(BARREL, "Rear Freight Barrel and Crate", Vector3(-2.77,0,4.13))
	second.rotation.y = -.12
	block_collision(second, Vector3(-.03,.36,-.025), Vector3(1.26,.72,.63))
	var at := Vector3(.06,0,2.67)
	box("Island Display Top", at + Vector3.UP * .65, Vector3(1.22,.08,.66), oiled)
	box("Island Display Apron", at + Vector3.UP * .53, Vector3(1.12,.15,.55), oak_field)
	block_collision(self, at + Vector3.UP * .34, Vector3(1.22,.69,.66))
	for x in [-.51,.51]:
		for z in [-.25,.25]:
			box("Island Table Leg", at + Vector3(x,.26,z), Vector3(.087,.52,.083), oiled)
	for i in 3:
		var x := -.29 + .29 * i
		var p := at + Vector3(x,.69,-.06)
		box("Handled Kerosene Tin", p + Vector3.UP * .096, Vector3(.19,.19,.23), iron)
		cylinder("Tin Brass Bung", p + Vector3(.04,.205,.035), .031,.035,brass)
		print_at("Island Oil Label", p + Vector3(0,.094,-.118), Vector2(.138,.106),
			OIL_PRINT, Vector3(0,180,0))
	box("Flour Pallet", Vector3(-.23,.052,3.28), Vector3(1.15,.10,.63), pale_board)
	bag(Vector3(-.56,.43,3.28), false, .103)
	bag(Vector3(-.10,.43,3.27), false, .103)
	bag(Vector3(.27,.38,3.25), false, .103)
	block_collision(self, Vector3(-.23,.31,3.28), Vector3(1.15,.62,.63))

func _lustre(at: Vector3) -> void:
	var fixture := hero(MILKGLASS, "Milk Glass Kerosene Chandelier", at)
	fixture.scale.y = .99
	for piece: MeshInstance3D in fixture.find_children("*", "MeshInstance3D", true, false):
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in piece.mesh.get_surface_count():
			var source := piece.get_active_material(i) as StandardMaterial3D
			if source.resource_name.begins_with("Milk glass"):
				var shade := source.duplicate() as StandardMaterial3D
				shade.emission_enabled = true
				shade.emission = Color("faad53")
				shade.emission_energy_multiplier = .54
				piece.set_surface_override_material(i, shade)
	var light := OmniLight3D.new()
	light.name = "Ceiling Kerosene Fill"
	light.position = at + Vector3.UP * .28
	light.light_color = Color("edb375")
	light.light_energy = 1.65
	light.omni_range = 4.3
	light.omni_attenuation = 1.48
	light.shadow_enabled = false
	add_child(light, true)

func _mount_stove() -> void:
	# The authored assembly already has a hearth and a complete wall flue.
	# Its front faces local -Z; local +Z seats the wall plate into the east wall.
	var stove := MeshInstance3D.new()
	stove.name = "Cast-Iron Stove"
	stove.mesh = STOVE
	stove.position = Vector3(2.98, 0.001, -3.44)
	stove.rotation.y = PI * 0.5
	add_child(stove)
	block_collision(stove, Vector3(0, 0.49, 0), Vector3(0.72, 0.98, 0.72))
	for i in STOVE.get_surface_count():
		var source := STOVE.surface_get_material(i) as StandardMaterial3D
		if source == null or not source.resource_name.contains("iron"):
			continue
		var cast_iron := source.duplicate() as StandardMaterial3D
		cast_iron.albedo_color = Color(0.83, 0.81, 0.76)
		cast_iron.metallic = 0.25
		cast_iron.roughness = 0.69
		cast_iron.metallic_specular = 0.29
		stove.set_surface_override_material(i, cast_iron)
	var embers := paint("9b4522", 0.92)
	embers.emission_enabled = true
	embers.emission = Color("bc5729")
	embers.emission_energy_multiplier = 0.62
	var glow := MeshInstance3D.new()
	glow.name = "Recessed Firebox Glow"
	var seam := QuadMesh.new()
	seam.size = Vector2(0.184, 0.047)
	seam.material = embers
	glow.mesh = seam
	glow.position = Vector3(0, 0.624, -0.344)
	glow.rotation.y = PI
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stove.add_child(glow)
	var fill := OmniLight3D.new()
	fill.name = "Stove Firebox Fill"
	fill.position = Vector3(-0.30, 0.78, -0.66)
	fill.light_color = Color("ffd4a6")
	fill.light_energy = 0.94
	fill.omni_range = 1.6
	fill.omni_attenuation = 1.65
	fill.shadow_enabled = false
	stove.add_child(fill)

func bag(at: Vector3, mail: bool, floor_y := 0.0) -> void:
	var burlap := hero(SACK, "Postal Sack" if mail else "Provision Sack", Vector3(at.x, floor_y, at.z))
	var variation := sin(at.x * 12.0)
	burlap.rotation.y = 0.0 if mail else 0.19 * variation
	burlap.scale = Vector3(1.0 + 0.10 * variation, 0.94 + 0.09 * variation, 1.0 - 0.07 * variation)
	if mail:
		print_at("US Mail Mark", at - Vector3(0, 0.057, 0.213), Vector2(0.26, 0.12),
			preload("res://assets/textures/town_v2/print/foundation_mail.png"), Vector3(0, 180, 0))
