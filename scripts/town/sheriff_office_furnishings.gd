extends Node3D

const STOVE := preload("res://assets/models/stove_v1/stove_static.res")
const PRINT := preload("res://scripts/town/period_print_surface.gd")
const GROUNDING := preload("res://scripts/town/foundation_room_grounding.gd")
const LEDGER := preload("res://assets/models/props/town_interiors/kit_open_ledger_1890.glb")
const LOG_SPREAD := preload("res://assets/textures/town_v2/print/sheriff_desk_log_spread.png")
const WANTED_RU := preload("res://assets/textures/town_v2/print/sheriff_wanted_ru.png")
const WANTED_EN := preload("res://assets/textures/town_v2/print/sheriff_wanted_en.png")
const ARCHIVE_TAG := preload("res://assets/textures/town_v2/print/sheriff_archive_tag_1885.png")
const RECEIPT := preload("res://assets/textures/town_v2/print/foundation_advance.png")
const DRAWER := Vector3(2.03, 1.15, -0.58)
const WANTED := Vector3(-2.40, 1.74, -3.03)
const LOG := Vector3(-1.26, 0.92, -1.24)
const RACK := Vector3(-2.42, 1.20, -1.57)

var _zone: Node3D
var _front: Node3D
var _pine: StandardMaterial3D
var _oak: StandardMaterial3D
var _stone: StandardMaterial3D
var _plaster: StandardMaterial3D
var _iron := _paint("343237", 0.58, 0.64)
var _brass := _paint("b68d52", 0.44, 0.58)
var _tin := _paint("858686", 0.67, 0.6)
var _paper := _paint("bca778", 0.91)
var _chalk := _paint("b7b0a0", 1)
var _wanted_ink: StandardMaterial3D
var _batch: Dictionary = {}

func build(day: int) -> void:
	_pine = _pbr("plank", Color("c1ab8a"), Vector3(3.2, 2.5, 1))
	_oak = _pbr("mahogany", Color("ad9175"), Vector3(1.7, 1, 1))
	_stone = _pbr("stone", Color("aaa7a7"), Vector3(0.42, 0.42, 0.42))
	_stone.uv1_triplanar = true
	_plaster = _pbr("surfaces/lime_plaster", Color("c9c0ac"), Vector3(4.5, 3.0, 1))
	_zone = _make_zone("FrontOffice")
	_front = _zone
	_office_shell()
	_desk(day)
	_notice_wall()
	_stove_and_archive()
	_flush()
	_zone = _make_zone("StoneCalaboose")
	_calaboose(day)
	_flush()
	_daylight()
	refresh_locale()

func _make_zone(title: String) -> Node3D:
	var zone := Node3D.new()
	zone.name = title
	add_child(zone)
	return zone

func _office_shell() -> void:
	_box("PineBoards", Vector3(0, -0.12, -2.30), Vector3(5.4, 0.24, 4.60), _pine, &"wood_saloon")
	_box("Threshold", Vector3(0, -0.10, -4.59), Vector3(1.22, 0.20, 0.35), _oak)
	_box("Ceiling", Vector3(0, 3.33, -2.10), Vector3(5.46, 0.16, 5.10), _pine)
	var backing := _pbr("mahogany", Color("5b4736"), Vector3(2.0, 1.0, 1.0))
	for x in [-2.7, 2.7]:
		_box("PlasterWall", Vector3(x, 1.65, -2.10), Vector3(0.16, 3.30, 5.10), _plaster, &"wood_saloon")
		_box("WainscotBacking", Vector3(x - signf(x) * 0.082, 0.545, -2.10), Vector3(0.020, 1.09, 5.04), backing)
		for z in [-4.48, 0.14]:
			_box("OakCornerPost", Vector3(signf(x) * 2.58, 1.65, z), Vector3(0.12, 3.30, 0.12), _oak)
		_box("SideWallPlate", Vector3(signf(x) * 2.574, 3.198, -2.10), Vector3(0.09, 0.11, 4.72), _oak)
		for i in 33:
			_batch_box(Vector3(x - signf(x) * 0.10, 0.545, -4.52 + i * 0.151),
				Vector3(0.045, 1.09, 0.149), _pine if i % 5 != 0 else _oak)
		_box("ChairRail", Vector3(x * 0.955, 1.12, -2.10), Vector3(0.10, 0.09, 5.10), _oak)
		_box("Skirting", Vector3(x * 0.953, 0.09, -2.10), Vector3(0.09, 0.18, 5.10), _oak)
	for side in [-1.0, 1.0]:
		_box("FrontPier", Vector3(side * 2.40, 1.185, -4.61), Vector3(0.60, 2.37, 0.22), _plaster, &"wood_saloon")
		_box("FrontPier", Vector3(side * 0.98, 1.185, -4.61), Vector3(0.68, 2.37, 0.22), _plaster, &"wood_saloon")
		_box("WindowSillWall", Vector3(side * 1.71, 0.60, -4.61), Vector3(0.78, 1.20, 0.22), _plaster,
			&"wood_saloon")
		_front_window(side * 1.71)
	_box("FrontHeader", Vector3(0, 2.84, -4.61), Vector3(5.40, 0.94, 0.22), _plaster, &"wood_saloon")
	_box("FrontWallPlate", Vector3(0, 3.198, -4.454), Vector3(5.06, 0.11, 0.09), _oak)
	_door()
	for z in [-3.84, -0.99, 0.26]:
		_box("CeilingJoist", Vector3(0, 3.19, z), Vector3(5.25, 0.14, 0.15), _oak)

func _door() -> void:
	var z := -4.62
	for side in [-1.0, 1.0]:
		_box("DoorJamb", Vector3(side * 0.61, 1.14, z), Vector3(0.06, 2.28, 0.25), _oak)
		_box("DoorCasing", Vector3(side * 0.65, 1.18, -4.479), Vector3(0.10, 2.36, 0.042), _oak)
		_box("DoorStile", Vector3(side * 0.50, 1.14, z), Vector3(0.16, 2.28, 0.09), _oak)
	_box("DoorLintel", Vector3(0, 2.325, z), Vector3(1.28, 0.09, 0.25), _oak)
	_box("DoorCasingHead", Vector3(0, 2.395, -4.479), Vector3(1.40, 0.07, 0.042), _oak)
	_box("DoorBottomRail", Vector3(0, 0.065, z), Vector3(0.84, 0.13, 0.09), _oak)
	_box("DoorLockRail", Vector3(0, 1.14, z), Vector3(0.84, 0.12, 0.09), _oak)
	_box("DoorTopRail", Vector3(0, 2.21, z), Vector3(0.84, 0.14, 0.09), _oak)
	_box("DoorLowerMuntin", Vector3(0, 0.605, z), Vector3(0.06, 0.95, 0.09), _oak)
	var bead := _pbr("mahogany", Color("796049"), Vector3.ONE)
	for x in [-0.225, 0.225]:
		_box("DoorPanelField", Vector3(x, 0.605, z - 0.013), Vector3(0.39, 0.95, 0.028), _oak)
		_box("DoorPanelBevel", Vector3(x, 0.605, z + 0.008), Vector3(0.329, 0.881, 0.025), bead)
		_box("DoorRaisedPanel", Vector3(x, 0.605, z + 0.018), Vector3(0.278, 0.827, 0.027), _pine)
	_box("DoorGlazingMuntin", Vector3(0, 1.67, z), Vector3(0.037, 0.94, 0.052), _oak)
	_box("DoorGlazingRail", Vector3(0, 1.67, z + 0.002), Vector3(0.84, 0.037, 0.049), _oak)
	var glass := _glass(0.16)
	for x in [-0.219, 0.219]:
		for y in [1.426, 1.914]:
			_box("DoorPane", Vector3(x, y, z - 0.006), Vector3(0.403, 0.453, 0.006), glass).cast_shadow = 0
	_box("BrassEscutcheon", Vector3(0.493, 1.051, -4.569), Vector3(0.064, 0.166, 0.013), _brass)
	_disc("LatchSpindle", Vector3(0.493, 1.085, -4.545), 0.021, 0.053, _brass).rotation.x = PI * 0.5
	_disc("BrassDoorKnob", Vector3(0.493, 1.085, -4.512), 0.040, 0.035, _brass).rotation.x = PI * 0.5
	_disc("KeyholeEye", Vector3(0.493, 1.023, -4.561), 0.009, 0.004, _iron).rotation.x = PI * 0.5
	_box("KeyholeStem", Vector3(0.493, 1.010, -4.56), Vector3(0.011, 0.018, 0.005), _iron)
	_solid("EntryDoorCollision", Vector3(0, 1.175, z), Vector3(1.28, 2.35, 0.09), &"wood_saloon")

func _front_window(x: float) -> void:
	for side in [-1.0, 1.0]:
		_box("DeepWindowJamb", Vector3(x + side * 0.355, 1.785, -4.59), Vector3(0.07, 1.035, 0.26), _oak)
		_box("WindowCasing", Vector3(x + side * 0.405, 1.785, -4.461), Vector3(0.082, 1.17, 0.045), _oak)
	_box("WindowHead", Vector3(x, 2.337, -4.587), Vector3(0.78, 0.065, 0.266), _oak)
	_box("DeepOakSill", Vector3(x, 1.232, -4.557), Vector3(0.915, 0.065, 0.34), _oak)
	_box("WindowMuntin", Vector3(x, 1.785, -4.563), Vector3(0.037, 1.035, 0.059), _oak)
	_box("WindowMeetingRail", Vector3(x, 1.772, -4.557), Vector3(0.64, 0.053, 0.052), _oak)
	_box("WindowGlass", Vector3(x, 1.785, -4.59), Vector3(0.645, 1.038, 0.006), _glass(0.13)).cast_shadow = 0

func _glass(alpha: float) -> StandardMaterial3D:
	var pane := _paint("bfcbd2", 0.26)
	pane.albedo_color.a = alpha
	pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pane.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return pane

func _slit_window(p: Vector3) -> void:
	for side in [-1.0, 1.0]:
		_batch_box(p + Vector3(side * 0.310, 0, 0), Vector3(0.065, 0.46, 0.13), _stone)
		_batch_box(p + Vector3(0, side * 0.235, -0.012), Vector3(0.685, 0.065, 0.15), _stone)
	for x in [-0.186, 0.0, 0.186]:
		_batch_box(p + Vector3(x, 0, -0.045), Vector3(0.023, 0.47, 0.03), _iron)
	_box("SlitGlass", p + Vector3(0, 0, 0.04), Vector3(0.559, 0.408, 0.008), _glass(0.13)).cast_shadow = 0

func _desk(day: int) -> void:
	var p := Vector3(-1.43, 0, -1.06)
	_box("Desk", p + Vector3(0, 0.79, 0), Vector3(1.53, 0.15, 0.83), _oak, &"wood_saloon")
	for x in [-0.62, 0.62]:
		for z in [-0.32, 0.32]:
			_box("DeskLeg", p + Vector3(x, 0.40, z), Vector3(0.12, 0.78, 0.13), _oak, &"wood_saloon")
		_box("DeskSide", p + Vector3(x, 0.56, 0), Vector3(0.14, 0.34, 0.75), _oak)
	_box("PigeonholeTop", p + Vector3(0, 1.21, 0.29), Vector3(1.49, 0.065, 0.28), _oak)
	_box("PigeonholeBack", p + Vector3(0, 1.04, 0.41), Vector3(1.49, 0.35, 0.053), _oak)
	_box("PigeonholeShelf", p + Vector3(0, 1.025, 0.29), Vector3(1.49, 0.039, 0.28), _oak)
	for x in [-0.72, -0.36, 0, 0.36, 0.72]:
		_box("PigeonholeDivider", p + Vector3(x, 1.034, 0.29), Vector3(0.041, 0.37, 0.28), _oak)
	_box("GreenBlotter", p + Vector3(0, 0.867, -0.12), Vector3(1.09, 0.012, 0.46), _paint("475345", 0.92))
	_open_log()
	_disc("Inkwell", p + Vector3(0.49, 0.91, -0.27), 0.055, 0.072, _iron)
	_disc("PewterMug", p + Vector3(-0.49, 0.94, -0.20), 0.074, 0.14, _tin)
	_ring("MugHandle", p + Vector3(-0.565, 0.94, -0.20), 0.050, _tin)
	_badge(p + Vector3(0.42, 0.878, 0.015))
	_keys(p + Vector3(-0.50, 0.88, 0.015))
	TownOilLight.cage(_zone, p + Vector3(-0.58, 0.88, 0.12), 1.4, 4.0)
	_chair(p + Vector3(0, 0, 1.08))
	if day >= 5:
		var a := _box("TornSterlingSummons", p + Vector3(0.48, 0.881, -0.12), Vector3(0.12, 0.008, 0.19), _paper)
		a.rotation.y = 0.24
		var b := _box("TornSterlingSummons", a.position + Vector3(0.123, 0.002, -0.052),
			Vector3(0.105, 0.008, 0.17), _paper)
		b.rotation.y = -0.29

func _open_log() -> void:
	var book := LEDGER.instantiate() as Node3D
	book.name = "BooneOpenLedger"
	book.position = Vector3(LOG.x, 0.874, LOG.z)
	book.rotation.y = PI - 0.14
	book.scale = Vector3.ONE * 0.78
	_zone.add_child(book)
	for mesh: MeshInstance3D in book.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var original := mesh.get_active_material(i) as StandardMaterial3D
			if original != null and original.resource_name == "Ruled day book":
				var print_ink := original.duplicate() as StandardMaterial3D
				print_ink.albedo_texture = LOG_SPREAD
				mesh.set_surface_override_material(i, print_ink)

func _chair(p: Vector3) -> void:
	_box("ChairSeat", p + Vector3(0, 0.48, 0), Vector3(0.48, 0.068, 0.43), _oak, &"wood_saloon")
	for x in [-0.17, 0.17]:
		for z in [-0.14, 0.14]:
			_rail(p + Vector3(x * 1.20, 0, z * 1.2), p + Vector3(x, 0.49, z), 0.045, 0.045, _oak)
	for x in [-0.20, -0.10, 0, 0.10, 0.20]:
		_rail(p + Vector3(x, 0.48, 0.16), p + Vector3(x * 0.86, 1.03, 0.22), 0.027, 0.03, _oak)
	_box("ChairBow", p + Vector3(0, 1.04, 0.22), Vector3(0.43, 0.077, 0.055), _oak)

func _badge(p: Vector3) -> void:
	for i in 5:
		var point := p + Vector3(cos(i * TAU / 5), 0, sin(i * TAU / 5)) * 0.057
		_rail(p, point, 0.022, 0.009, _brass)
	_disc("MarshalStarCenter", p, 0.029, 0.013, _brass)

func _keys(p: Vector3) -> void:
	_ring("CellKeyRing", p, 0.058, _iron).rotation.x = PI * 0.5
	for i in 3:
		var a := p + Vector3(-0.03 + i * 0.032, 0, 0.041)
		_rail(a, a + Vector3(-0.04 + i * 0.046, 0, 0.099), 0.016, 0.012, _iron)
		_batch_box(a + Vector3(-0.04 + i * 0.046, 0.0, 0.087), Vector3(0.029, 0.013, 0.017), _iron)

func _notice_wall() -> void:
	var board := WANTED + Vector3(-0.142, 0, 0)
	_box("NoticeBacking", board, Vector3(0.10, 0.90, 0.92), _pine)
	for side in [-1.0, 1.0]:
		_box("NoticeFrameStile", board + Vector3(0.036, 0, side * 0.462), Vector3(0.071, 0.98, 0.059), _oak)
		_box("NoticeFrameRail", board + Vector3(0.036, side * 0.463, 0), Vector3(0.071, 0.054, 0.864), _oak)
	var at := board + Vector3(0.052, 0.004, -0.110)
	var sheet := PRINT.place(_zone, "WantedBroadside", at, Vector2(0.576, 0.72), WANTED_RU,
		Vector3(0, 90, 0), 0.004)
	_wanted_ink = sheet.material_override as StandardMaterial3D
	for y in [-0.333, 0.333]:
		for z in [-0.262, 0.262]:
			_disc("BrassBroadsidePin", at + Vector3(0.006, y, z), 0.009, 0.005, _brass).rotation.z = PI * 0.5
	var receipt := PRINT.place(_zone, "PinnedReceipt", board + Vector3(0.053, -0.145, 0.311),
		Vector2(0.204, 0.123), RECEIPT, Vector3(0, 90, 0), 0.007)
	receipt.rotate_object_local(Vector3.BACK, -0.13)
	_disc("ReceiptPin", receipt.position + Vector3(0.008, 0.049, 0), 0.007, 0.005, _brass).rotation.z = PI * 0.5
	_box("RifleRackBacking", RACK - Vector3(0.164, 0, 0), Vector3(0.14, 1.58, 0.76), _oak, &"wood_saloon")
	_box("RifleRackFoot", RACK + Vector3(-0.07, -0.69, 0), Vector3(0.32, 0.075, 0.75), _oak)
	for z in [-0.18, 0.18]:
		_rifle_silhouette(RACK + Vector3(-0.042, -0.66, z))
	_box("LockedSteelKeeper", RACK + Vector3(0.057, 0.07, 0), Vector3(0.039, 0.10, 0.74), _iron)
	_ring("PadlockShackle", RACK + Vector3(0.084, 0.054, 0.262), 0.045, _iron).rotation.y = PI * 0.5
	_box("PadlockBody", RACK + Vector3(0.096, -0.007, 0.262), Vector3(0.053, 0.087, 0.088), _brass)
	_manacles()

func _manacles() -> void:
	var mount := Vector3(-2.60, 1.57, -1.005)
	_box("ManacleWallPlate", mount, Vector3(0.052, 0.055, 0.284), _iron)
	for z in [-0.121, 0.121]:
		_disc("WallPlatePin", mount + Vector3(0.029, 0, z), 0.008, 0.009, _iron).rotation.z = PI * 0.5
	for z in [-0.082, 0.082]:
		var hook := mount + Vector3(0.02, -0.013, z)
		_rail(hook, hook + Vector3(0.072, -0.017, 0), 0.015, 0.015, _iron)
		_rail(hook + Vector3(0.072, -0.017, 0), hook + Vector3(0.084, 0.008, 0), 0.015, 0.015, _iron)
		_ring("Manacle", mount + Vector3(0.077, -0.100, z), 0.071, _iron).rotation.z = PI * 0.5
	var low := mount + Vector3(0.084, -0.207, 0)
	_chain(mount + Vector3(0.084, -0.162, -0.059), low)
	_chain(low, mount + Vector3(0.084, -0.162, 0.059))

## Scenic silhouettes only: a stock and iron profile, no independent weapon nodes or action.
func _rifle_silhouette(p: Vector3) -> void:
	_rail(p, p + Vector3(0.012, 0.51, -0.024), 0.054, 0.087, _oak)
	_rail(p + Vector3(0.012, 0.40, -0.024), p + Vector3(0.009, 1.30, -0.033), 0.034, 0.035, _iron)
	_rail(p + Vector3(0.027, 0.53, -0.023), p + Vector3(0.026, 0.78, -0.028), 0.035, 0.057, _oak)
	_ring("RifleLeverProfile", p + Vector3(0, 0.438, 0.055), 0.056, _iron).rotation.y = PI * 0.5

func _stove_and_archive() -> void:
	_mount_stove()
	var cabinet := Vector3(2.32, 0, -0.63)
	_solid("CountyArchiveCabinetCollision", cabinet + Vector3(0, 0.87, 0), Vector3(0.64, 1.73, 1.08),
		&"wood_saloon")
	_box("CabinetBack", cabinet + Vector3(0.19, 0.86, 0), Vector3(0.22, 1.72, 1.01), _oak)
	for z in [-0.511, 0.511]:
		_box("CabinetSide", cabinet + Vector3(0, 0.86, z), Vector3(0.60, 1.72, 0.058), _oak)
	_box("CabinetCornice", cabinet + Vector3(-0.014, 1.71, 0), Vector3(0.69, 0.064, 1.13), _oak)
	_box("CabinetPlinth", cabinet + Vector3(-0.005, 0.087, 0), Vector3(0.67, 0.15, 1.10), _oak)
	_box("CabinetTopPanel", cabinet + Vector3(-0.263, 1.57, 0), Vector3(0.073, 0.21, 0.965), _oak)
	for i in 5:
		var point := cabinet + Vector3(-0.30 if i != 3 else -0.51, 0.272 + i * 0.274, 0)
		_box("ArchiveDrawerFront", point, Vector3(0.073, 0.248, 0.96), _pine)
		_box("BrassDrawerPull", point + Vector3(-0.049, -0.060, 0), Vector3(0.036, 0.029, 0.134), _brass)
		if i == 3:
			_inquest_drawer(point)

func _inquest_drawer(front: Vector3) -> void:
	_box("OpenDrawerBed", front + Vector3(0.248, -0.108, 0), Vector3(0.48, 0.025, 0.92), _oak)
	for z in [-0.455, 0.455]:
		_box("OpenDrawerSide", front + Vector3(0.248, -0.035, z), Vector3(0.48, 0.13, 0.03), _pine)
	var tag := front + Vector3(-0.048, 0.033, -0.138)
	_box("BrassLabelHolder", tag, Vector3(0.024, 0.102, 0.208), _brass)
	PRINT.place(_zone, "CountyInquestCard", tag - Vector3(0.013, 0, 0), Vector2(0.189, 0.084),
		ARCHIVE_TAG, Vector3(0, -90, 0))
	var packet := front + Vector3(0.155, -0.064, -0.16)
	_box("InquestFoldedFile", packet, Vector3(0.221, 0.038, 0.315), _paper).rotation.y = -0.07
	_box("InquestLooseLeaf", packet + Vector3(0.005, 0.019, 0.006), Vector3(0.204, 0.004, 0.288), _paper)
	var twine := _paint("716249", 1.0)
	_box("PacketTwine", packet + Vector3(0, 0.022, 0), Vector3(0.213, 0.005, 0.006), twine)
	_box("PacketTwine", packet + Vector3(0.032, 0.022, 0), Vector3(0.005, 0.004, 0.309), twine)
	_disc("TwineKnot", packet + Vector3(0.032, 0.027, 0), 0.009, 0.009, twine)

func _mount_stove() -> void:
	var stove := MeshInstance3D.new()
	stove.name = "CastIronStove"
	stove.mesh = STOVE
	# The assembly's local +Z wall plate meets the plaster's inner face at x = 2.62.
	stove.position = Vector3(1.896, 0.001, -2.96)
	stove.rotation.y = PI * 0.5
	_zone.add_child(stove)
	_solid("StoveCollision", stove.position + Vector3(0, 0.52, 0), Vector3(0.73, 1.04, 0.71), &"wood_saloon")
	for i in STOVE.get_surface_count():
		var original := STOVE.surface_get_material(i) as StandardMaterial3D
		match original.resource_name:
			"dw_stove_iron":
				var patina := original.duplicate() as StandardMaterial3D
				patina.albedo_color = Color(0.80, 0.78, 0.74)
				patina.metallic = 0.25
				patina.roughness = 0.69
				patina.metallic_specular = 0.29
				stove.set_surface_override_material(i, patina)
			"dw_stove_sheet_iron":
				# The sheet surface uses the old atlas's small iron tile; sample fresh steel across it.
				var steel := _pbr("surfaces/cast_iron", Color("3e4247"), Vector3(8.0, 8.0, 1.0))
				steel.metallic = 0.42
				steel.roughness = 0.54
				steel.normal_scale = 0.30
				steel.vertex_color_use_as_albedo = original.vertex_color_use_as_albedo
				stove.set_surface_override_material(i, steel)
	var embers := _paint("9b4522", 0.92)
	embers.emission_enabled = true
	embers.emission = Color("bc5729")
	embers.emission_energy_multiplier = 0.62
	var seam := QuadMesh.new()
	seam.size = Vector2(0.184, 0.047)
	var glow := _mesh("Recessed Firebox Glow", Vector3(0, 0.624, -0.344), seam, embers)
	glow.reparent(stove, false)
	glow.rotation.y = PI
	glow.cast_shadow = 0
	var fill := _light("Stove Firebox Fill", stove.transform * Vector3(0.0, 0.60, -0.52),
		Color("e89054"), 0.42, 1.32)
	fill.shadow_enabled = false
	fill.omni_attenuation = 1.85

func _calaboose(day: int) -> void:
	var pewter := _pbr("surfaces/cast_iron", Color("828688"), Vector3(2.0, 1.0, 1.0))
	pewter.metallic = 0.32
	pewter.roughness = 0.68
	var ticking := _pbr("surfaces/burlap_cloth", Color("827256"), Vector3(2.2, 1.0, 1.2))
	var wool := _pbr("surfaces/burlap_cloth", Color("4b4f56"), Vector3(1.8, 1.0, 1.0))
	_box("StoneApron", Vector3(0, -0.12, 0.20), Vector3(5.4, 0.24, 0.40), _stone, &"stone")
	_box("StoneFloor", Vector3(0, -0.12, 2.50), Vector3(5.43, 0.24, 4.20), _stone, &"stone")
	_box("StoneRoof", Vector3(0, 3.31, 2.55), Vector3(5.5, 0.22, 4.48), _stone)
	for x in [-2.69, 2.69]:
		_box("GraniteSide", Vector3(x, 1.65, 2.50), Vector3(0.24, 3.3, 4.20), _stone, &"stone")
		_box("StoneArchPier", Vector3(x * 0.75, 1.35, 0.40), Vector3(1.35, 2.69, 0.49), _stone, &"stone")
	_box("StoneArchLintel", Vector3(0, 2.88, 0.40), Vector3(5.44, 0.84, 0.49), _stone, &"stone")
	_box("RearLowerGranite", Vector3(0, 1.04, 4.58), Vector3(5.4, 2.08, 0.25), _stone, &"stone")
	_box("RearUpperGranite", Vector3(0, 2.96, 4.58), Vector3(5.4, 0.68, 0.25), _stone, &"stone")
	for x in [-2.27, 0.0, 2.27]:
		_box("GraniteSlitJamb", Vector3(x, 2.35, 4.58), Vector3(0.84 if x else 2.30, 0.54, 0.25), _stone, &"stone")
	_strap_grating()
	for side in [-1.0, 1.0]:
		var x: float = side * 1.50
		_slit_window(Vector3(x, 2.35, 4.52))
		_cot(Vector3(side * 2.04, 0.68, 2.82), side, ticking, wool)
		var stool := Vector3(side * 1.38, 0.0, 1.52)
		_disc("CellStoolSeat", stool + Vector3(0, 0.43, 0), 0.20, 0.057, _pine)
		_disc("CellStoolLeg", stool + Vector3(0, 0.22, 0), 0.07, 0.42, _oak)
		_disc("TinPail", Vector3(side * 2.15, 0.14, 3.94), 0.17, 0.28, pewter)
		_ring("PailBail", Vector3(side * 2.15, 0.275, 3.94), 0.163, _iron)
		var sky_light := _light("CellWindowLight", Vector3(x, 2.30, 4.23), Color("a3bad2"), 1.08, 5.2)
		sky_light.omni_attenuation = 1.21
	var slit_sky := _paint("92a5b5", 1)
	slit_sky.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_box("ColdSkyBeyondSlits", Vector3(0, 2.4, 5.04), Vector3(5.3, 0.96, 0.06), slit_sky).cast_shadow = 0
	if day >= 2:
		_disc("ClaraSoupBowl", Vector3(-1.38, 0.497, 1.52), 0.13, 0.076, pewter)
		_disc("SoupSurface", Vector3(-1.38, 0.537, 1.52), 0.108, 0.01, _paint("806443", 0.84))
		_rail(Vector3(-1.43, 0.541, 1.51), Vector3(-1.27, 0.557, 1.45), 0.018, 0.008, _tin)
	for i in 11:
		var p := Vector3(0.89 + i * 0.080, 1.55 + 0.027 * sin(i * 2.9), 4.447)
		_rail(p, p + Vector3(0.021 * sin(i * 2.1), 0.103, 0), 0.010, 0.007, _chalk)
	_light("StoneArchBounce", Vector3(0.7, 2.25, 0.92), Color("bca790"), 0.38, 3.7)

func _strap_grating() -> void:
	var rivet := _paint("45444a", 0.52, 0.62)
	for x in [-1.33, -0.73, 0.73, 1.33]:
		_batch_box(Vector3(x, 1.28, 0.43), Vector3(0.076, 2.56, 0.079), _iron)
	for i in 17:
		var x := -1.28 + i * 0.16
		_batch_box(Vector3(x, 1.28, 0.45), Vector3(0.038, 2.56, 0.022), _iron)
		for y in [0.21, 0.98, 1.72, 2.47]:
			_batch_box(Vector3(x, y, 0.402), Vector3(0.022, 0.022, 0.012), rivet)
	for y in [0.21, 0.98, 1.72, 2.47]:
		_batch_box(Vector3(0, y, 0.416), Vector3(2.64, 0.073, 0.034), _iron)
	_box("CellGateBolt", Vector3(0.69, 1.20, 0.35), Vector3(0.38, 0.052, 0.05), _iron)
	_box("CellGateBoltKeeper", Vector3(0.78, 1.20, 0.334), Vector3(0.071, 0.127, 0.073), _iron)
	_solid("GateCollision", Vector3(0, 1.30, 0.49), Vector3(2.67, 2.60, 0.07), &"stone")
	for i in 24:
		_batch_box(Vector3(0, 1.35, 0.51 + i * 0.165), Vector3(0.03, 2.70, 0.044), _iron)
	for y in [0.21, 1.08, 2.54]:
		_batch_box(Vector3(0, y, 2.48), Vector3(0.042, 0.069, 4.12), _iron)

func _cot(p: Vector3, side: float, ticking: Material, wool: Material) -> void:
	_box("HingedCot", p, Vector3(0.94, 0.09, 1.91), _oak)
	_box("StrawTick", p + Vector3(0, 0.090, 0), Vector3(0.84, 0.118, 1.81), ticking)
	var fold := p + Vector3(0, 0.169, -0.675)
	_box("FoldedWoolBlanket", fold, Vector3(0.78, 0.042, 0.40), wool)
	_box("BlanketTurnback", fold + Vector3(0.038, 0.030, 0.036), Vector3(0.68, 0.021, 0.318), wool)
	var bolster := _disc("TickingBolster", p + Vector3(0, 0.212, 0.695), 0.074, 0.65, ticking)
	bolster.rotation.z = PI * 0.5
	bolster.scale.x = 0.65
	for s in [-1.0, 1.0]:
		var a := p + Vector3(-side * 0.43, 0.055, s * 0.82)
		var b := p + Vector3(side * 0.47, 0.98, s * 0.82)
		_box("CotAnchorPlate", b + Vector3(side * 0.03, 0, 0), Vector3(0.075, 0.087, 0.065), _iron)
		_ring("CotAnchorEye", b, 0.040, _iron).rotation.z = PI * 0.5
		_chain(a, b)

func _chain(a: Vector3, b: Vector3) -> void:
	var length := a.distance_to(b)
	var count := maxi(2, ceili(length / 0.019))
	var link := TorusMesh.new()
	link.inner_radius = 0.57
	link.outer_radius = 1.0
	link.rings = 8
	link.ring_segments = 4
	var axis := (b - a).normalized()
	var across := axis.cross(Vector3.FORWARD).normalized()
	var links := MultiMesh.new()
	links.transform_format = MultiMesh.TRANSFORM_3D
	links.mesh = link
	links.instance_count = count
	for i in count:
		var face := across if i % 2 == 0 else across.rotated(axis, PI * 0.5)
		var basis := Basis(face, axis.cross(face), axis).scaled_local(Vector3(0.009, 0.014, 0.013))
		links.set_instance_transform(i, Transform3D(basis, a.lerp(b, (i + 0.5) / count)))
	var chain := MultiMeshInstance3D.new()
	chain.name = "ForgedChain"
	chain.multimesh = links
	chain.material_override = _iron
	_zone.add_child(chain, true)

func _daylight() -> void:
	_zone = _front
	var grounds := GROUNDING.new()
	grounds.name = "FrontOfficeGrounding"
	_zone.add_child(grounds)
	grounds.position.z = -0.01
	grounds.street(&"marshal", Vector3(5.4, 3.3, 9.2))
	grounds.floor_mark("DeskContact", Vector3(-1.43, 0.004, -1.045), Vector2(1.94, 1.23), Color("282421"), 0.48)
	grounds.floor_mark("ArchiveContact", Vector3(2.30, 0.004, -0.64), Vector2(0.94, 1.35), Color("282421"), 0.55)
	for side in [-1.0, 1.0]:
		grounds.floor_mark("SideFloorSeam", Vector3(side * 2.54, 0.004, -2.28), Vector2(0.22, 4.56),
			Color("282421"), 0.38)
		grounds.floor_mark("FrontFloorSeam", Vector3(side * 1.61, 0.004, -4.46), Vector2(2.02, 0.22),
			Color("282421"), 0.38)
	var mat := _pbr("surfaces/burlap_cloth", Color("8f7a61"), Vector3(1.6, 1.0, 1))
	_box("ThresholdMat", Vector3(0, 0.008, -4.14), Vector3(1.04, 0.015, 0.56), mat).rotation.y = 0.04
	for i in 10:
		var at := Vector3(sin(i * 2.41) * 0.18, 0.005, -3.78 + i * 0.185)
		grounds.floor_mark("TrackedThresholdMud", at, Vector2(0.14, 0.29),
			Color("594338"), 0.46 - i * 0.029, 0.28 * cos(i * 1.19), 1.0)
	for x in [-1.71, 1.71]:
		var side := signf(x)
		# Start in the inner half-pane; the east shaft stays clear of the stove even at AABB level.
		grounds.window_haze(Vector3(x - side * 0.32, 1.58, -4.40), -side * 0.35, 1.56, 0.10, 0.032)
		var bounce := _light("FrontWindowLight", Vector3(side * 1.12, 1.92, -3.50), Color("dce6f2"), 0.48, 6.2)
		bounce.omni_attenuation = 1.48
		if DisplayServer.get_name() != "headless":
			_dust(Vector3(x * 0.92, 1.66, -3.95))
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-32, 165, 0)
	sun.light_color = Color("ffe1b2")
	sun.light_energy = 1.03
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 23
	_zone.add_child(sun)

func _dust(p: Vector3) -> void:
	var dust := GPUParticles3D.new()
	dust.name = "DustInWindowLight"
	dust.position = p
	dust.amount = 24
	dust.lifetime = 7
	dust.preprocess = 7
	dust.cast_shadow = 0
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(0.32, 0.45, 0.38)
	process.gravity = Vector3.ZERO
	process.direction = Vector3(0.24, 0.45, 0.32)
	process.spread = 49
	process.initial_velocity_min = 0.02
	process.initial_velocity_max = 0.036
	dust.process_material = process
	var shape := QuadMesh.new()
	shape.size = Vector2(0.005, 0.005)
	var matte := _paint("ead2a4", 0.9)
	matte.albedo_color = Color(Color("ead2a4"), 0.32)
	matte.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	matte.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	matte.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	matte.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shape.material = matte
	dust.draw_pass_1 = shape
	_zone.add_child(dust)

func refresh_locale() -> void:
	_wanted_ink.albedo_texture = WANTED_RU if GameLocale.pick("ru", "en") == "ru" else WANTED_EN

static func _paint(tint: String, rough: float, metal := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(tint)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	mat.roughness = rough
	mat.metallic = metal
	return mat

func _pbr(stem: String, tint: Color, repeat: Vector3) -> StandardMaterial3D:
	var mat := _paint("ffffff", 0.89)
	mat.albedo_color = tint
	mat.uv1_scale = repeat
	var path := "res://assets/textures/town_v2/%s_" % stem
	mat.albedo_texture = load(path + "albedo.png")
	mat.roughness_texture = load(path + "roughness.png")
	mat.normal_texture = load(path + "normal.png")
	mat.normal_enabled = true
	mat.normal_scale = 0.42
	return mat

func _light(title: String, at: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = title
	light.position = at
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	_zone.add_child(light)
	return light

func _solid(title: String, at: Vector3, size: Vector3, voice: StringName) -> void:
	var body := StaticBody3D.new()
	body.name = title
	body.position = at
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	FootstepSurfaceResolver.tag(body, voice)
	_zone.add_child(body)

func _box(title: String, at: Vector3, size: Vector3, mat: Material, voice: StringName = &"") -> MeshInstance3D:
	var geom := BoxMesh.new()
	geom.size = size
	if not voice.is_empty():
		_solid(title + "Collision", at, size, voice)
	return _mesh(title, at, geom, mat)

func _disc(title: String, at: Vector3, radius: float, height: float, mat: Material) -> MeshInstance3D:
	var geom := CylinderMesh.new()
	geom.radial_segments = 10
	geom.top_radius = radius
	geom.bottom_radius = radius
	geom.height = height
	return _mesh(title, at, geom, mat)

func _ring(title: String, at: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var geom := TorusMesh.new()
	geom.inner_radius = radius - 0.012
	geom.outer_radius = radius + 0.012
	geom.rings = 10
	geom.ring_segments = 5
	return _mesh(title, at, geom, mat)

func _mesh(title: String, at: Vector3, geom: Mesh, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = title
	node.position = at
	node.mesh = geom
	node.material_override = mat
	_zone.add_child(node)
	return node

func _rail(a: Vector3, b: Vector3, width: float, depth: float, mat: Material) -> void:
	var axis := (b - a).normalized()
	var across := axis.cross(Vector3.FORWARD).normalized()
	if across.length_squared() < 0.01:
		across = Vector3.RIGHT
	var basis := Basis(across, axis, across.cross(axis)).scaled_local(Vector3(width, a.distance_to(b), depth))
	_batch_transform(mat, Transform3D(basis, (a + b) * 0.5))

func _batch_box(at: Vector3, size: Vector3, mat: Material) -> void:
	_batch_transform(mat, Transform3D(Basis.from_scale(size), at))

func _batch_transform(mat: Material, transform_hint: Transform3D) -> void:
	if not _batch.has(mat):
		_batch[mat] = []
	_batch[mat].append(transform_hint)

func _flush() -> void:
	var cube := BoxMesh.new()
	for mat: Material in _batch:
		var transforms: Array = _batch[mat]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = cube
		batch.instance_count = transforms.size()
		for i in transforms.size():
			batch.set_instance_transform(i, transforms[i])
		var node := MultiMeshInstance3D.new()
		node.name = "FittingBatch"
		node.multimesh = batch
		node.material_override = mat
		_zone.add_child(node)
	_batch.clear()
