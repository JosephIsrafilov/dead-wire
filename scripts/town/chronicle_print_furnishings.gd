extends "res://scripts/town/foundation_room_fittings.gd"

const PRESS := Vector3(-1.64, 1.13, 0.12)
const ARCHIVE := Vector3(2.23, 1.28, 0.41)
const EDITOR := Vector3(1.67, 0.97, 3.12)
const FLOORBOARD := Vector3(-1.32, 0.06, 1.37)
const EXIT := Vector3(0, 1.20, -4.20)
const NEWS := preload("res://assets/textures/town_v2/print/newspaper.png")
const SECOND := preload("res://assets/textures/town_v2/print/newspaper_2.png")
const PRESS_MODEL := preload("res://assets/models/props/town_interiors/hero_printing_press_1890.glb")
var green := textured_surface("painted_wood", "678467", Vector3.ONE, 0.72)
var black_ink := paint("272422", 0.98)
var type_metal := textured_surface("cast_iron", "ede2dc", Vector3.ONE, 0.62, 0.57)
var wheel: Node3D
var _crank: Tween

func build() -> void:
	stances = [Vector3(-0.39, 0.02, -0.96), Vector3(0.82, 0.02, 0.18),
		Vector3(1.08, 0.02, 1.96), Vector3(-0.56, 0.02, 2.14), Vector3(0, 0.02, -2.85)]
	pine = pbr("plank", "9d8066", Vector3(2.6, 3.0, 1))
	var panels := textured_surface("painted_wood", "8f9e86", Vector3(2.5, 1, 1), 0.86)
	shell(5.4, 8.8, 3.2, pbr("plaster", "a89479", Vector3(3, 2, 1)), 1.49, green, &"chronicle", panels)
	printing_press()
	type_cases()
	proofs_and_editor()
	daylight(5.4, 8.8, Color("e5eaf4"), 2.38, 42.0, Vector3(-1.42, 0.74, 0.67))
	lamp(Vector3(2.10,0.92,3.19), Color("ffc47e"), 1.47, true)
	grounding.build(&"chronicle", Vector3(5.4, 3.2, 8.8), green, [
		[Vector3(-1.69, 0.003, 0.32), Vector2(1.82, 2.02)], [Vector3(2.35, 0.003, 0.56), Vector2(0.81, 1.87)],
		[Vector3(1.65, 0.003, 3.49), Vector2(2.01, 1.06)], [Vector3(-2.12, 0.003, 2.80), Vector2(1.05, 1.74)],
	])
	grounding.floor_mark("Oil-Rubbed Press Boards", Vector3(-1.48, 0.005, 0.09), Vector2(1.94, 2.66),
		Color("3d2f26"), 0.28, 0.0, 0.22)
	for i in 3:
		var at := Vector3(-1.04 + i * 0.14, 0.008 + i * 0.002, -0.72 + i * 0.25)
		print_at("Dropped Galley", at, Vector2(0.19, 0.27), SECOND, Vector3(-90, 13 - i * 19, 0))
	for i in 7:
		var at := Vector3(-1.3 + 0.20 * sin(i * 2.4), 0.007, -0.35 - i * 0.048)
		box("Discarded Lead Sort", at, Vector3(0.027, 0.011, 0.036), type_metal).rotation.y = i * 0.6
	flush()

func printing_press() -> void:
	var p := Vector3(-1.69,0.0,0.37)
	var press := hero(PRESS_MODEL, "Open Frame Chronicle Press", p)
	wheel = press.find_child("Flywheel", true, false) as Node3D
	for x in [-0.54, 0.54]:
		block_collision(press, Vector3(x, 0.095, 0.08), Vector3(0.24, 0.19, 1.04))
		for z in [-0.21, 0.49]:
			block_collision(press, Vector3(x, 0.80, z), Vector3(0.106, 1.40, 0.13))
	block_collision(press, Vector3(0, 0.81, -0.17), Vector3(0.97, 0.10, 1.47))
	box("Cream Proof Sheet", p + Vector3(0, 0.897, -0.53), Vector3(0.53, 0.010, 0.47), paper)
	print_at("Fresh Galley Proof", p + Vector3(0, 0.905, -0.53), Vector2(0.48, 0.42), NEWS, Vector3(-90, 0, 0))
	box("Lifted Pine Board",FLOORBOARD - Vector3(0,0.034,0),Vector3(0.22,0.048,1.01),pine).rotation.x = 0.063
	for i in 9:
		cylinder("Ink Fleck",Vector3(-1.31 + sin(i * 2.40) * 0.58,0.005,-0.44 - i * 0.082),
			0.024 + i * 0.007,0.004,black_ink).scale.x = 0.76
	var ink := p + Vector3(-0.56,0.37,-1.11)
	cylinder("Ink Cask",ink,0.25,0.71,oak)
	cylinder("Ink Cask Hoop",ink + Vector3.UP * 0.28,0.257,0.055,iron)
	cylinder("Inking Roller",ink + Vector3(0,0.41,0),0.042,0.31,black_ink).rotation.z = PI * 0.5

func cycle_press() -> void:
	if _crank != null and _crank.is_running():
		return
	get_parent().room_audio.press_cycle()
	_crank = create_tween()
	_crank.tween_property(wheel,"rotation:x",wheel.rotation.x + TAU,1.12).set_trans(Tween.TRANS_SINE)

func type_cases() -> void:
	counter("Archive Shelves",Vector3(2.35,0.55,0.56),Vector3(0.55,1.10,1.68))
	for i in 4:
		box("Bound Editions",ARCHIVE + Vector3(0.05,-0.145 + i * 0.045, 0.04),
			Vector3(0.37,0.041,0.50),oak if i % 2 else paper).rotation.y = i * 0.048
	print_at("Archive Top Sheet",ARCHIVE + Vector3(0.05,0.022,0.04),Vector2(0.37,0.46),NEWS,Vector3(-90,0,0))
	counter("Type Case Cabinet",Vector3(-2.12,0.54,2.80),Vector3(0.80,1.08,1.44))
	var tray := Vector3(-2.15,1.19,2.78)
	box("Open Type Case",tray,Vector3(0.77,0.069,1.34),oak).rotation.z = -0.19
	for i in 12:
		batch(tray + Vector3(0,0.068,-0.62 + i * 0.112),Vector3(0.74,0.055,0.020),oak,
			Basis(Vector3.BACK,-0.19))
	for i in 7:
		var x := -0.34 + i * 0.11
		batch(tray + Vector3(x,0.055 - x * 0.19,0),Vector3(0.019,0.053,1.31),oak)
		for j in 10:
			if (i * 5 + j) % 4 != 0:
				batch(tray + Vector3(x + 0.044,0.058 - x * 0.19,-0.56 + j * 0.112),
					Vector3(0.044,0.021,0.065),type_metal)

func proofs_and_editor() -> void:
	for z in [-2.05,0.74]:
		box("Proof Drying Line",Vector3(0,2.59,z),Vector3(5.22,0.017,0.019),oak)
		for i in 4:
			var p := Vector3(-1.69 + i * 1.06,2.30 + 0.034 * sin(i),z)
			print_at("Hanging News Proof",p,Vector2(0.43,0.56),NEWS if i % 2 == 0 else SECOND,
				Vector3(0,169 + 6 * i,2.0 * (i - 1)))
			batch(p + Vector3(0.13,0.277,0),Vector3(0.032,0.083,0.024),pine)
	counter("Bellamy's Editorial Desk",Vector3(1.65,0.44,3.49),Vector3(1.70,0.89,0.76))
	work_chair(Vector3(2.04, 0, 4.01), PI + 0.16)
	book(EDITOR - Vector3(0,0.04,0),green)
	print_at("Loose News Slips",EDITOR + Vector3(0.48,-0.027,0.29),Vector2(0.25,0.32),SECOND,Vector3(-90,19,0))
	box("Editor's Green Eyeshade",EDITOR + Vector3(-0.49,0.019,0.29),Vector3(0.22,0.039,0.13),green).rotation.y = 0.23
