extends Node3D

## A simple Carpenter Gothic nave: exposed tie beams, clear pine and a spare sanctuary.
const PRINT := preload("res://scripts/town/period_print_surface.gd")
const GROUND := preload("res://scripts/town/foundation_room_grounding.gd")
const REGISTER := preload("res://assets/models/props/town_interiors/kit_open_ledger_1890.glb")
const REGISTER_SPREAD := preload("res://assets/textures/town_v2/print/chapel_register_spread.png")
const ALTAR_FRONTAL := preload("res://assets/textures/town_v2/print/chapel_altar_frontal.png")
const NOTE_CARD := preload("res://assets/textures/town_v2/print/chapel_matteo_note_card.png")
const HYMNS_RU := preload("res://assets/textures/town_v2/print/chapel_hymn_ru.png")
const HYMNS_EN := preload("res://assets/textures/town_v2/print/chapel_hymn_en.png")
const BEAM_SHADER := preload("res://materials/shaders/chapel_sunbeam.gdshader")
const ROPE_POINT := Vector3(-2.64, 1.42, -5.32)
const LEDGER_POINT := Vector3(-1.40, 1.18, 4.38)
const NOTE_POINT := Vector3(-2.02, 1.08, 4.30)
const VOTIVE_POINT := Vector3(1.83, 1.11, 4.37)
const WINDOWS := [-3.30, 0.0, 3.30]
const LANCET := [Vector2(-0.57, 1.24), Vector2(0.57, 1.24), Vector2(0.57, 2.86),
	Vector2(0.42, 3.17), Vector2(0.22, 3.43), Vector2(0, 3.61), Vector2(-0.22, 3.43),
	Vector2(-0.42, 3.17), Vector2(-0.57, 2.86)]

var rope: Node3D
var _wood: StandardMaterial3D
var _floor: StandardMaterial3D
var _wall: StandardMaterial3D
var _stone: StandardMaterial3D
var _pine: StandardMaterial3D
var _iron: StandardMaterial3D
var _brass: StandardMaterial3D
var _wax: StandardMaterial3D
var _cloth: StandardMaterial3D
var _flame: StandardMaterial3D
var _wick_fire: MeshInstance3D
var _votive_light: OmniLight3D
var _hymn_ink: StandardMaterial3D
var _altar_light: OmniLight3D
var _halo: QuadMesh
var _candles: Array[MeshInstance3D] = []
var _batched: Dictionary = {}
var _time := 0.0

func build() -> void:
	_floor = _pbr("plank", Color(0.78, 0.69, 0.57), Vector3(5, 8, 1))
	_pine = _pbr("plank", Color(0.73, 0.63, 0.47), Vector3(1, 2, 1))
	_wood = _pbr("mahogany", Color(0.74, 0.67, 0.58), Vector3(1, 2, 1))
	_wall = _pbr("surfaces/lime_plaster", Color("cdc5b2"), Vector3(4.2, 2.4, 1))
	_stone = _pbr("stone", Color(0.65, 0.64, 0.60), Vector3(4, 1, 1))
	_iron = _pbr("surfaces/cast_iron", Color("38363c"), Vector3.ONE)
	_iron.roughness = 0.58
	_iron.metallic = 0.45
	_brass = _paint("a77a3d", 0.43, 0.58)
	_wax = _paint("e5c893", 0.85)
	_cloth = _pbr("surfaces/aged_paper", Color("e6e0d0"), Vector3(4.5, 2.0, 1))
	_cloth.normal_scale = 0.12
	_cloth.roughness = 0.94
	_flame = _flat(Color(1.0, 0.59, 0.19))
	_flame.emission_enabled = true
	_flame.emission = Color(1, 0.57, 0.13)
	_flame.emission_energy_multiplier = 1.36
	_halo = _soft_sprite(Color(1.0, 0.56, 0.20, 0.22), 0.28, true)
	_shell()
	_pews()
	_sanctuary()
	_vestibule()
	_daylight()
	_ground_contacts()
	_flush_batches()

func _shell() -> void:
	_box("PineFloor", Vector3(0, -0.10, 0), Vector3(7.8, 0.20, 12.8), _floor, true)
	_box("Foundation", Vector3(0, -0.29, 0), Vector3(7.8, 0.19, 12.8), _stone)
	for end in [-6.3, 6.3]:
		_box("EndWall", Vector3(0, 1.87, end), Vector3(7.6, 3.74, 0.18), _wall, true)
		_face("Gable", [Vector3(-3.80, 3.73, end), Vector3(3.80, 3.73, end),
			Vector3(0, 5.4, end)], _wall)
		_box("EndWainscot", Vector3(0, 0.52, end - signf(end) * 0.12), Vector3(7.55, 1.03, 0.11), _pine)
		_box("ChairRail", Vector3(0, 1.05, end - signf(end) * 0.17), Vector3(7.55, 0.075, 0.09), _wood)
	for side in [-1.0, 1.0]:
		var x: float = side * 3.8
		_roof_and_wall(x)
		for z in WINDOWS:
			_lancet(x, z)
		for end in [-6.16, 6.16]:
			_box("OakCornerPost", Vector3(side * 3.66, 1.87, end), Vector3(0.15, 3.74, 0.15), _wood)
	for z in [-5.42, -3.72, -1.86, 0.0, 1.86, 3.72, 5.68]:
		_beam(Vector3(-3.71, 3.66, z), Vector3(3.71, 3.66, z), 0.18, _wood)
		_beam(Vector3(0, 3.63, z), Vector3(0, 5.23, z), 0.15, _wood)
		for side in [-1.0, 1.0]:
			_beam(Vector3(side * 3.71, 3.69, z), Vector3(0, 5.31, z), 0.17, _wood)
			_beam(Vector3(side * 1.94, 3.68, z), Vector3(0, 4.98, z), 0.12, _wood)
			_beam(Vector3(side * 3.73, 3.02, z), Vector3(side * 3.10, 3.65, z), 0.11, _wood)
	for x in [-2.45, -1.20, 0.0, 1.20, 2.45]:
		_box("Purlin", Vector3(x, 5.30 - absf(x) * 0.44, 0), Vector3(0.12, 0.13, 12.45), _wood)

func _roof_and_wall(x: float) -> void:
	var s := signf(x)
	var eave := Vector3(x, 3.78, 0)
	var ridge := Vector3(0, 5.44, 0)
	var board := _box("RoofBoards", (eave + ridge) * 0.5,
		Vector3(eave.distance_to(ridge), 0.15, 12.8), _floor)
	board.rotation.z = -s * atan2(1.66, 3.8)
	_box("SillWall", Vector3(x, 0.62, 0), Vector3(0.20, 1.24, 12.6), _wall, true)
	_box("Wainscot", Vector3(x - s * 0.105, 0.53, 0), Vector3(0.08, 1.06, 12.55), _pine)
	_box("WainscotCap", Vector3(x - s * 0.155, 1.06, 0), Vector3(0.08, 0.079, 12.55), _wood)
	_box("WallPlate", Vector3(x - s * 0.05, 3.68, 0), Vector3(0.30, 0.19, 12.6), _wood)
	var start := -6.3
	for z in WINDOWS:
		var stop: float = z - 0.57
		_box("WindowPier", Vector3(x, 2.41, (start + stop) * 0.5), Vector3(0.20, 2.34, stop - start), _wall)
		start = z + 0.57
	_box("WindowPier", Vector3(x, 2.41, (start + 6.3) * 0.5), Vector3(0.20, 2.34, 6.3 - start), _wall)

func _lancet(x: float, z: float) -> void:
	var inner := x - signf(x) * 0.115
	var outer := x + signf(x) * 0.100
	for i in range(2, LANCET.size() - 1):
		var a: Vector2 = LANCET[i]
		var b: Vector2 = LANCET[i + 1]
		_face("ArchInfill", [Vector3(x, a.y, z + a.x), Vector3(x, b.y, z + b.x),
			Vector3(x, 3.64, z + b.x), Vector3(x, 3.64, z + a.x)], _wall)
		_face("ArchReveal", [Vector3(inner, a.y, z + a.x), Vector3(inner, b.y, z + b.x),
			Vector3(outer, b.y, z + b.x), Vector3(outer, a.y, z + a.x)], _wood)
	var pane := _paint("e7be82", 0.30)
	pane.albedo_color.a = 0.19
	pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pane.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pane.cull_mode = BaseMaterial3D.CULL_DISABLED
	var points: Array[Vector3] = []
	for i in LANCET.size():
		var a: Vector2 = LANCET[i]
		var b: Vector2 = LANCET[(i + 1) % LANCET.size()]
		points.append(Vector3(x, a.y, z + a.x))
		_beam(Vector3(inner, a.y, z + a.x), Vector3(inner, b.y, z + b.x), 0.078, _wood)
	_face("AmberLancet", points, pane, false)
	_box("WindowSill", Vector3(inner, 1.23, z), Vector3(0.42, 0.085, 1.32), _pine)
	_box("LancetMullion", Vector3(inner, 2.39, z), Vector3(0.055, 2.29, 0.045), _wood)
	for y in [1.82, 2.39, 2.94]:
		_box("GlazingBar", Vector3(inner, y, z), Vector3(0.045, 0.029, 1.01), _wood)

func _pews() -> void:
	var runner := _pbr("surfaces/burlap_cloth", Color("5c2e28"), Vector3(1.5, 9.5, 1))
	var edge := _pbr("surfaces/burlap_cloth", Color("aa874e"), Vector3(1, 18, 1))
	_box("AisleRunner", Vector3(0, 0.009, -0.47), Vector3(1.05, 0.018, 8.53), runner)
	for x in [-0.48, 0.48]:
		_box("WornSelvage", Vector3(x, 0.020, -0.47), Vector3(0.025, 0.005, 8.53), edge)
	for side in [-1.0, 1.0]:
		for z in [-3.14, -2.02, -0.90, 0.22, 1.34, 2.46]:
			var x: float = side * 2.05
			_batch_box(Vector3(x, 0.44, z), Vector3(2.03, 0.079, 0.43), _pine)
			_batch_box(Vector3(x, 0.68, z - 0.20), Vector3(2.03, 0.34, 0.075), _pine)
			_batch_box(Vector3(x, 0.86, z - 0.20), Vector3(2.06, 0.056, 0.13), _wood)
			_batch_box(Vector3(x, 0.37, z - 0.25), Vector3(1.95, 0.09, 0.15), _wood)
			for end in [-1.0, 1.0]:
				var p := Vector3(x + end * 1.02, 0, z)
				_batch_box(p + Vector3(0, 0.25, 0), Vector3(0.085, 0.50, 0.45), _wood)
				_batch_box(p + Vector3(0, 0.62, -0.15), Vector3(0.085, 0.29, 0.18), _wood)
				_batch_box(p + Vector3(0, 0.56, 0.015), Vector3(0.12, 0.075, 0.40), _pine)
			_static_box("PewCollision", Vector3(x, 0.40, z), Vector3(2.14, 0.80, 0.49))

func _sanctuary() -> void:
	_box("LowerStep", Vector3(0, 0.064, 4.29), Vector3(7.4, 0.128, 0.40), _pine, true)
	for z in [4.17, 4.40]:
		_box("BrassStepBar", Vector3(0, 0.130, z), Vector3(1.13, 0.005, 0.017), _brass)
	_box("ChancelPlatform", Vector3(0, 0.125, 5.33), Vector3(7.4, 0.25, 1.90), _floor, true)
	var reredos := _pbr("mahogany", Color("7a6655"), Vector3(2.4, 2.0, 1))
	_box("Reredos", Vector3(0, 1.42, 6.132), Vector3(2.8, 2.3, 0.20), reredos)
	for x in [-1.31, -0.92, 0.92, 1.31]:
		_box("ReredosStile", Vector3(x, 1.48, 6.007), Vector3(0.12, 2.23, 0.09), _pine)
	for y in [0.46, 1.62, 2.55]:
		_box("ReredosMoulding", Vector3(0, y, 5.99), Vector3(2.89, 0.09, 0.12), _pine)
	_box("AltarFront", Vector3(0, 0.69, 5.49), Vector3(2.21, 0.88, 0.48), _wood, true)
	_box("AltarPlinth", Vector3(0, 0.31, 5.48), Vector3(2.36, 0.12, 0.68), _pine)
	for x in [-0.92, 0.0, 0.92]:
		_box("AltarFrontPilaster", Vector3(x, 0.72, 5.21), Vector3(0.09, 0.68, 0.08), _pine)
	_box("AltarTop", Vector3(0, 1.17, 5.50), Vector3(2.55, 0.14, 0.90), _wood)
	_box("LinenCloth", Vector3(0, 1.25, 5.50), Vector3(2.54, 0.026, 0.89), _cloth)
	_box("LinenFrontal", Vector3(0, 1.08, 5.047), Vector3(2.54, 0.36, 0.018), _cloth)
	PRINT.place(self, "EmbroideredAltarFrontal", Vector3(0, 1.08, 5.036), Vector2(2.52, 0.34),
		ALTAR_FRONTAL, Vector3(0, 180, 0))
	_disc(self, "CrossPlinth", Vector3(0, 1.28, 5.65), 0.15, 0.065, _brass)
	_box("BrassCrossUpright", Vector3(0, 1.71, 5.65), Vector3(0.083, 0.86, 0.065), _brass)
	_box("BrassCrossArm", Vector3(0, 1.85, 5.65), Vector3(0.49, 0.080, 0.065), _brass)
	for i in 11:
		var pair: float = absf(i - 5.0)
		var p := Vector3((i - 5) * 0.211, 1.27, 5.28 if i == 5 else 5.37 + fmod(pair, 2.0) * 0.12)
		_candle(p, 0.15 + fmod(pair, 3.0) * 0.046, true)
	_altar_light = _light("AltarCandlesLight", Vector3(0, 1.79, 5.21), 1.12, 4.8)
	_altar_light.light_color = Color("ffaa52")
	_altar_light.omni_attenuation = 1.45
	_lectern()
	_votive_stand()
	_hymn_board()
	for z in [-2.10, 1.65]:
		for x in [-2.20, 2.20]:
			_oil_pendant(Vector3(x, 2.97, z))

func _lectern() -> void:
	_box("LecternPlinth", Vector3(-1.72, 0.277, 4.43), Vector3(0.88, 0.09, 0.55), _wood)
	_box("LecternPedestal", Vector3(-1.72, 0.635, 4.48), Vector3(0.34, 0.72, 0.27), _wood, true)
	var slope := _box("LecternDesk", Vector3(-1.72, 1.06, 4.49), Vector3(1.05, 0.084, 0.60), _pine)
	slope.rotation.x = -0.29
	var register := REGISTER.instantiate() as Node3D
	register.name = "ParishOpenRegister"
	slope.add_child(register)
	register.position = Vector3(0.215, 0.043, -0.034)
	register.scale = Vector3.ONE * 0.76
	register.rotation.y = PI - 0.045
	for piece: MeshInstance3D in register.find_children("*", "MeshInstance3D", true, false):
		for i in piece.mesh.get_surface_count():
			var old := piece.get_active_material(i) as StandardMaterial3D
			if old != null and old.resource_name == "Ruled day book":
				var pages := old.duplicate() as StandardMaterial3D
				pages.albedo_texture = REGISTER_SPREAD
				piece.set_surface_override_material(i, pages)
	var note := PRINT.place(slope, "MatteoNoteSheet", Vector3(-0.284, 0.0435, -0.058),
		Vector2(0.208, 0.26), NOTE_CARD, Vector3(-90, 180, 0), 0.002)
	note.rotate_object_local(Vector3.BACK, -0.085)

func _votive_stand() -> void:
	_box("VotiveFoot", Vector3(1.83, 0.28, 4.52), Vector3(0.57, 0.11, 0.49), _wood)
	_box("VotivePedestal", Vector3(1.83, 0.63, 4.52), Vector3(0.19, 0.71, 0.20), _wood, true)
	var tray := _pbr("surfaces/cast_iron", Color("504e56"), Vector3(1.5, 1.0, 1))
	tray.roughness = 0.48
	tray.metallic = 0.50
	_box("VotiveTray", Vector3(1.83, 1.02, 4.49), Vector3(0.65, 0.065, 0.44), tray)
	_spent_candle(Vector3(1.60, 1.0525, 4.53), 0.041, -1.0)
	_spent_candle(Vector3(2.06, 1.0525, 4.53), 0.063, 1.0)
	var p := Vector3(1.83, 1.06, 4.41)
	_wick_fire = _candle(p, 0.20, false)
	_votive_light = _light("VotiveLight", p + Vector3(0, 0.31, 0), 0.67, 2.05)
	_votive_light.hide()

func _spent_candle(p: Vector3, height: float, side: float) -> void:
	var wax := _paint("d8c18f", 0.87)
	var pool := _disc(self, "MeltedWaxPool", p + Vector3(0, 0.004, 0), 0.059, 0.008, wax)
	pool.scale = Vector3(1.14, 1, 0.83)
	pool.rotate_y(side * 0.63)
	_disc(self, "WaxDrip", p + Vector3(side * 0.041, 0.005, 0.019), 0.027, 0.009, wax)
	_disc(self, "SpentCandleStub", p + Vector3(0, height * 0.5 + 0.007, 0), 0.028, height, wax)
	_disc(self, "WaxLip", p + Vector3(0.005 * side, height + 0.005, -0.010), 0.018, 0.010, wax)
	var wick := _disc(self, "SpentWick", p + Vector3(0, height + 0.012, 0), 0.0035, 0.014, _iron)
	wick.rotation.z = side * 0.21

func _candle(p: Vector3, height: float, lit: bool) -> MeshInstance3D:
	_disc(self, "BrassSaucer", p, 0.075, 0.026, _brass)
	_disc(self, "CandleSocket", p + Vector3(0, 0.041, 0), 0.046, 0.069, _brass)
	_disc(self, "BeeswaxCandle", p + Vector3(0, 0.055 + height * 0.5, 0), 0.031, height, _wax)
	_disc(self, "CharredWick", p + Vector3(0, height + 0.052, 0), 0.008, 0.038, _iron)
	var flame := SphereMesh.new()
	flame.radius = 0.018
	flame.height = 0.059
	flame.radial_segments = 6
	flame.rings = 3
	var mesh := _mesh(self, "CandleFlame", p + Vector3(0, height + 0.085, 0), flame, _flame)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.visible = lit
	var halo := _mesh(mesh, "CandleHalo", Vector3.ZERO, _halo, null)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_candles.append(mesh)
	return mesh

func light_votive() -> void:
	_wick_fire.show()
	_votive_light.show()

func _hymn_board() -> void:
	var p := Vector3(3.05, 2.13, 6.10)
	_box("HymnBoardBacking", p, Vector3(0.64, 1.12, 0.092), _wood)
	for x in [-0.302, 0.302]:
		_box("HymnBoardStile", p + Vector3(x, 0, -0.054), Vector3(0.053, 1.15, 0.059), _wood)
	_box("HymnBoardShelf", p + Vector3(0, -0.565, -0.066), Vector3(0.693, 0.049, 0.105), _wood)
	_box("HymnBoardCornice", p + Vector3(0, 0.560, -0.060), Vector3(0.691, 0.055, 0.090), _wood)
	var peak := p + Vector3(0, 0.815, -0.047)
	var base := p + Vector3(0, 0.555, -0.047)
	_face("PointedHymnPediment", [base - Vector3(0.323, 0, 0), peak, base + Vector3(0.323, 0, 0)], _wood)
	for side in [-1.0, 1.0]:
		_beam(base + Vector3(side * 0.327, 0.01, -0.024), peak - Vector3(0, 0, 0.024), 0.042, _wood)
	_box("HymnPedimentCross", p + Vector3(0, 0.694, -0.068), Vector3(0.022, 0.119, 0.019), _brass)
	_box("HymnPedimentCrossbar", p + Vector3(0, 0.710, -0.072), Vector3(0.078, 0.019, 0.013), _brass)
	var sheet := PRINT.place(self, "HymnBoardFace", p - Vector3(0, 0, 0.048), Vector2(0.535, 1.07),
		HYMNS_RU, Vector3(0, 180, 0))
	_hymn_ink = sheet.material_override as StandardMaterial3D
	for row in 4:
		var y := 0.535 - (347 + row * 198) * 1.07 / 1024.0
		_box("HymnSlipGuide", p + Vector3(0, y, -0.058), Vector3(0.410, 0.017, 0.021), _wood)
	refresh_locale()

func refresh_locale() -> void:
	_hymn_ink.albedo_texture = HYMNS_RU if GameLocale.pick("ru", "en") == "ru" else HYMNS_EN

func _oil_pendant(p: Vector3) -> void:
	var lower := p + Vector3(0, 0.19, 0)
	var roof := Vector3(p.x, 5.35 - absf(p.x) * 0.44, p.z)
	_beam(lower, roof, 0.027, _iron)
	_disc(self, "OilBowl", p - Vector3(0, 0.19, 0), 0.15, 0.079, _iron)
	_disc(self, "PendantCrown", p + Vector3(0, 0.17, 0), 0.20, 0.065, _iron)
	var glass := _paint("8f6937", 0.49)
	glass.emission_enabled = true
	glass.emission = Color(0.78, 0.43, 0.12)
	glass.emission_energy_multiplier = 0.32
	_disc(self, "MicaChimney", p, 0.101, 0.31, glass)
	for i in 4:
		var a: float = i * TAU / 4.0 + PI / 4.0
		var v := Vector3(cos(a), 0, sin(a))
		_beam(p + v * 0.106 - Vector3(0, 0.19, 0), p + v * 0.166 + Vector3(0, 0.17, 0), 0.022, _iron)
	_light("KeroseneGlow", p - Vector3(0, 0.075, 0), 0.29, 3.2)

func _vestibule() -> void:
	for x in [-0.89, 0.89]:
		_box("DoorJamb", Vector3(x, 1.25, -6.135), Vector3(0.19, 2.50, 0.22), _wood)
	_box("DoorLintel", Vector3(0, 2.45, -6.13), Vector3(1.97, 0.19, 0.23), _wood)
	_box("StoneSill", Vector3(0, 0.055, -6.14), Vector3(1.95, 0.11, 0.36), _stone)
	for side in [-1.0, 1.0]:
		for i in 4:
			_box("DoorBoard", Vector3(side * (0.118 + i * 0.197), 1.22, -6.172),
				Vector3(0.193, 2.32, 0.15), _pine)
		for y in [0.54, 1.91]:
			_box("DoorBatten", Vector3(side * 0.43, y, -6.065), Vector3(0.80, 0.14, 0.076), _wood)
			_box("IronStrapHinge", Vector3(side * 0.62, y, -6.014), Vector3(0.46, 0.052, 0.026), _iron)
			for x in [0.44, 0.77]:
				_box("HingeStud", Vector3(side * x, y, -5.991), Vector3(0.028, 0.028, 0.024), _brass)
	_box("IronLatch", Vector3(0.04, 1.19, -5.989), Vector3(0.43, 0.061, 0.058), _iron)
	_box("LatchKeeper", Vector3(-0.15, 1.19, -5.97), Vector3(0.064, 0.134, 0.088), _iron)
	_box("BelfryHatch", Vector3(ROPE_POINT.x, 3.62, ROPE_POINT.z), Vector3(1.01, 0.13, 0.86), _wood)
	_disc(self, "RopeGrommet", Vector3(ROPE_POINT.x, 3.542, ROPE_POINT.z), 0.073, 0.056, _iron)
	rope = Node3D.new()
	rope.name = "Rope"
	add_child(rope)
	var hemp := _paint("91794e", 1.0)
	var twist := _paint("b09964", 1.0)
	_disc(rope, "HempRope", Vector3(ROPE_POINT.x, 2.48, ROPE_POINT.z), 0.024, 2.71, hemp)
	for row in 55:
		var y: float = 1.16 + row * 0.044
		var band := _disc(rope, "TwistedHemp", Vector3(ROPE_POINT.x, y, ROPE_POINT.z), 0.026, 0.013, twist)
		band.rotation.z = 0.33
	var knot := TorusMesh.new()
	knot.inner_radius = 0.039
	knot.outer_radius = 0.071
	knot.rings = 10
	knot.ring_segments = 6
	var hand_loop := _mesh(rope, "SplicedPullLoop", ROPE_POINT - Vector3(0, 0.25, 0), knot, hemp)
	hand_loop.rotation.x = PI * 0.5
	_disc(rope, "StopperKnot", ROPE_POINT - Vector3(0, 0.16, 0), 0.041, 0.12, hemp)
	_light("VestibuleBounce", Vector3(-1.46, 2.65, -5.35), 0.22, 3.1)

func _daylight() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "MountainSun"
	sun.rotation_degrees = Vector3(-27, 75, 0)
	sun.light_color = Color(1.0, 0.83, 0.61)
	sun.light_energy = 1.45
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 31
	add_child(sun)
	for side in [-1.0, 1.0]:
		_window_vista(side)
		for z in WINDOWS:
			var bounce := _light("WindowBounce", Vector3(side * 3.37, 2.24, z), 0.29, 4.5)
			bounce.light_color = Color(0.79, 0.84, 1.0) if side < 0 else Color(1.0, 0.77, 0.47)
	var priest := _light("MatteoCandleFill", Vector3(1.90, 1.54, 2.48), 0.48, 2.6)
	priest.light_color = Color("f6bd78")
	priest.omni_attenuation = 1.42
	var east := _light("MatteoEastWindowRim", Vector3(3.48, 2.22, 3.14), 0.29, 2.7)
	east.light_color = Color("c3d4ee")
	east.omni_attenuation = 1.46
	for z in WINDOWS:
		_sunbeam(z)
		if DisplayServer.get_name() != "headless":
			_dust(Vector3(2.08, 1.79, z - 0.34))

func _window_vista(side: float) -> void:
	var sky := _flat(Color("a6b9bf"))
	var ridge := _flat(Color("677b79"))
	var pine := _flat(Color("405451"))
	var cedar := _flat(Color("516560"))
	var edge: float = side * 11.8
	var backdrop := _box("OpenSky", Vector3(side * 20.0, 6.0, 0), Vector3(0.14, 25, 53), sky)
	backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_face("DistantRidge", [Vector3(edge, -1, -23), Vector3(edge, -1, 21), Vector3(edge, 2.85, 21),
		Vector3(edge, 2.47, 8), Vector3(edge, 3.07, -2), Vector3(edge, 1.65, -13),
		Vector3(edge, 2.51, -23)], ridge, false)
	for i in 17:
		var z: float = -18.2 + i * 2.2 + sin(i * 1.71) * 0.6
		var x: float = side * (8.8 + fmod(i * 0.83, 2.25))
		var height := 1.8 + fmod(i * 1.31, 2.7)
		for j in 3:
			var cone := CylinderMesh.new()
			cone.top_radius = 0
			cone.bottom_radius = height * (0.18 - j * 0.032)
			cone.height = height * 0.52
			cone.radial_segments = 6
			var tree := _mesh(self, "SpruceCrown", Vector3(x, 0.16 + height * (0.30 + j * 0.22), z),
				cone, pine if i % 2 else cedar)
			tree.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _sunbeam(z: float) -> void:
	var material := ShaderMaterial.new()
	material.shader = BEAM_SHADER
	material.set_shader_parameter("density", 0.028)
	for y in [1.78, 2.36, 2.92]:
		var a := Vector3(3.68, y, z)
		# Route the middle sheet of the sanctuary lancet down the aisle, clear of Matteo's head.
		var sanctuary_middle := is_equal_approx(z, 3.30) and is_equal_approx(y, 2.36)
		var b := a + Vector3(-4.6, -2.31, -3.65 if is_equal_approx(z, 3.30) else -1.24)
		# Crossed soft sheets, kept faint so the real shadow mask reads on the floor.
		for width in [Vector3(0, 0.10, 0.42), Vector3(0, 0.26, 0.14)]:
			var edge: Vector3 = width * (0.60 if sanctuary_middle else 1.0)
			_face("SunShaft", [a - edge, a + edge, b + edge * 1.55, b - edge * 1.55], material, false)

func _soft_sprite(tint: Color, size: float, additive: bool) -> QuadMesh:
	var glow := Gradient.new()
	glow.offsets = PackedFloat32Array([0.0, 0.24, 0.60, 1.0])
	glow.colors = PackedColorArray([tint, Color(tint, tint.a * 0.69), Color(tint, tint.a * 0.19), Color(tint, 0)])
	var sprite := GradientTexture2D.new()
	sprite.gradient = glow
	sprite.width = 48
	sprite.height = 48
	sprite.fill = GradientTexture2D.FILL_RADIAL
	sprite.fill_from = Vector2(0.5, 0.5)
	sprite.fill_to = Vector2(1, 0.5)
	var material := _flat(Color.WHITE)
	material.albedo_texture = sprite
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	if additive:
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	quad.material = material
	return quad

func _dust(p: Vector3) -> void:
	var speck := _soft_sprite(Color(1, 0.82, 0.59, 0.39), 0.007, false)
	var drift := ParticleProcessMaterial.new()
	drift.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	drift.emission_box_extents = Vector3(1.44, 0.68, 0.45)
	drift.gravity = Vector3.ZERO
	drift.direction = Vector3(0.24, 0.45, 0.32)
	drift.spread = 55
	drift.initial_velocity_min = 0.022
	drift.initial_velocity_max = 0.07
	drift.scale_min = 0.45
	var dust := GPUParticles3D.new()
	dust.name = "SunDust"
	dust.position = p
	dust.amount = 33
	dust.lifetime = 8
	dust.preprocess = 8
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dust.process_material = drift
	dust.draw_pass_1 = speck
	add_child(dust)

func _ground_contacts() -> void:
	var grounds := GROUND.new()
	grounds.name = "ChapelFloorGrounding"
	add_child(grounds)
	var ink := Color("28231f")
	for side in [-1.0, 1.0]:
		grounds.floor_mark("WallFloorSeam", Vector3(side * 3.65, 0.006, 0), Vector2(0.22, 12.40), ink, 0.43)
		for z in [-3.14, -2.02, -0.90, 0.22, 1.34, 2.46]:
			grounds.floor_mark("PewContact", Vector3(side * 2.05, 0.005, z), Vector2(2.31, 0.69), ink, 0.37)
	grounds.floor_mark("AltarContact", Vector3(0, 0.254, 5.48), Vector2(2.59, 0.94), ink, 0.46)
	grounds.floor_mark("LecternContact", Vector3(-1.72, 0.132, 4.40), Vector2(0.98, 0.53), ink, 0.41)
	grounds.floor_mark("VotiveContact", Vector3(1.83, 0.132, 4.43), Vector2(0.66, 0.64), ink, 0.43)

func _process(delta: float) -> void:
	_time += delta
	for i in _candles.size():
		_candles[i].scale.y = 1.0 + 0.12 * sin(_time * 7.6 + i * 1.9) + 0.045 * sin(_time * 18 + i * 0.6)
	_altar_light.light_energy = 1.12 + 0.045 * sin(_time * 2.7) + 0.016 * sin(_time * 6.9)
	_votive_light.light_energy = 0.67 + 0.044 * sin(_time * 3.1 + 1.4) + 0.018 * sin(_time * 8.8)

func _paint(html: String, roughness: float, metal := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(html)
	mat.roughness = roughness
	mat.metallic = metal
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	return mat

func _flat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat

func _pbr(stem: String, tint: Color, repeat: Vector3) -> StandardMaterial3D:
	var mat := _paint("ffffff", 0.92)
	var path := "res://assets/textures/town_v2/%s_" % stem
	mat.albedo_texture = load(path + "albedo.png") as Texture2D
	mat.normal_enabled = true
	mat.normal_texture = load(path + "normal.png") as Texture2D
	mat.normal_scale = 0.38
	mat.roughness_texture = load(path + "roughness.png") as Texture2D
	mat.albedo_color = tint
	mat.uv1_scale = repeat
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat

func _light(title: String, at: Vector3, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = title
	light.position = at
	light.light_color = Color(1.0, 0.68, 0.35)
	light.light_energy = energy
	light.omni_range = reach
	add_child(light)
	return light

func _box(title: String, at: Vector3, size: Vector3, mat: Material, collide := false) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	if collide:
		_static_box(title + "Collision", at, size)
	return _mesh(self, title, at, shape, mat)

func _static_box(title: String, at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = title
	if title in ["LowerStepCollision", "ChancelPlatformCollision"]:
		body.add_to_group(&"street_tread")
	body.position = at
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	add_child(body)

func _disc(parent: Node3D, title: String, at: Vector3, radius: float, height: float, mat: Material) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = height
	shape.radial_segments = 8
	return _mesh(parent, title, at, shape, mat)

func _beam(a: Vector3, b: Vector3, width: float, mat: Material) -> void:
	var axis := (b - a).normalized()
	var across := axis.cross(Vector3.FORWARD).normalized()
	if across.length_squared() < 0.01:
		across = Vector3.RIGHT
	var basis := Basis(across, axis, across.cross(axis)).scaled_local(Vector3(width, a.distance_to(b), width))
	_batch(mat, Transform3D(basis, (a + b) * 0.5))

func _batch_box(at: Vector3, size: Vector3, mat: Material) -> void:
	_batch(mat, Transform3D(Basis.from_scale(size), at))

func _batch(mat: Material, placement: Transform3D) -> void:
	if not _batched.has(mat):
		_batched[mat] = []
	_batched[mat].append(placement)

func _flush_batches() -> void:
	var shape := BoxMesh.new()
	shape.size = Vector3.ONE
	for mat: Material in _batched:
		var transforms: Array = _batched[mat]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = shape
		batch.instance_count = transforms.size()
		for i in transforms.size():
			batch.set_instance_transform(i, transforms[i])
		var node := MultiMeshInstance3D.new()
		node.name = "TimberAndTrimBatch"
		node.multimesh = batch
		node.material_override = mat
		add_child(node)
	_batched.clear()

func _mesh(parent: Node3D, title: String, at: Vector3, shape: Mesh, mat: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = title
	instance.position = at
	instance.mesh = shape
	instance.material_override = mat
	parent.add_child(instance)
	return instance

func _face(title: String, points: Array[Vector3], mat: Material, shadow := true) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1, points.size() - 1):
		for index in [0, i, i + 1]:
			var p: Vector3 = points[index]
			if title == "SunShaft":
				surface.set_uv([Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)][index])
			else:
				surface.set_uv(Vector2(p.x + p.z, p.y) * 0.25)
			surface.add_vertex(p)
	surface.generate_normals()
	surface.generate_tangents()
	var instance := _mesh(self, title, Vector3.ZERO, surface.commit(), mat)
	if not shadow:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
