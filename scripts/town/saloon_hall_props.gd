extends Node3D
## Working props share the saloon's room ownership; no new shadows or blocking bodies.

const PRINTS := preload("res://scripts/town/period_print_surface.gd")
const CHUCK_PRINT := preload("res://assets/textures/town_v2/print/saloon_chuck_layout.png")
const SCORE := preload("res://assets/textures/town_v2/print/saloon_piano_score.png")
const WAL_TUNE := preload("res://audio/sfx/town/symphonion_waltz.wav")
const CLICK := preload("res://audio/sfx/foley/clock_tick.wav")
const SURFACES := "res://assets/textures/town_v2/surfaces/"
const BRASS := Color("aa7947")
const IRON := Color("48352a")
const SECTORS := [Color("9a5543"), Color("364e47"), Color("b6905a"), Color("6b4f46"),
	Color("bdac7f"), Color("3b5345")]
const WAGERS := preload("res://scripts/town/saloon_wager_games.gd")

var _hall: Node3D
var _thoughts: DawnWalkThoughts
var _spinner: Interactable
var _chuck: Interactable
var _music_switch: Interactable
var _wheel: Node3D
var _lever: Node3D
var _disk: Node3D
var _ticks: AudioStreamPlayer3D
var _music: AudioStreamPlayer3D
var _wagers: Node
var _last_tooth := -1
var _elapsed := 0.0
var music_enabled := false
var batwings: Array[Node3D] = []

static func mount(hall: Node3D) -> void:
	var props := new()
	props.name = "SaloonHallProps"
	props._hall = hall
	hall.add_child(props)

func _ready() -> void:
	_thoughts = _hall.thoughts
	_build_spinner()
	var cage := _build_chuck()
	var big_six := _build_big_six()
	_wagers = WAGERS.new()
	_wagers.name = "SaloonWagerGames"
	add_child(_wagers)
	_wagers.mount(self, cage.get_parent(), cage, big_six)
	_build_music()
	_pivot_batwings()
	refresh_locale()

func _build_spinner() -> void:
	var machine := _node(self, "SilverSpur", Vector3(4.18, 1.205, 3.75))
	# Turn the dial toward the room, not toward the bartender's wall.
	machine.rotation_degrees.y = 90.0
	var wood: Material = _hall._wood
	var brass := _metal(BRASS)
	_box(machine, "Beveled walnut plinth", Vector3(0, 0.040, 0), Vector3(0.51, 0.08, 0.46), wood)
	_box(machine, "Beveled base lip", Vector3(0, 0.014, 0), Vector3(0.55, 0.027, 0.50), brass)
	for x in [-0.186, 0.186]:
		_box(machine, "Pedestal cheek", Vector3(x, 0.23, 0.075), Vector3(0.054, 0.34, 0.18), wood)
	_box(machine, "Axle box", Vector3(0, 0.30, 0.082), Vector3(0.43, 0.12, 0.15), wood)
	_wheel = _node(machine, "Wheel", Vector3(0, 0.339, -0.025))
	_build_dial(_wheel, 0.23, 6, brass)
	_rod(machine, _wheel.position + Vector3(0, 0.256, -0.025),
		_wheel.position + Vector3(0, 0.189, -0.034), 0.012, brass)
	_lever = _node(machine, "TripLever", Vector3(-0.26, 0.23, 0.028))
	_rod(_lever, Vector3.ZERO, Vector3(-0.034, 0.14, -0.12), 0.012, brass)
	_ball(_lever, Vector3(-0.034, 0.14, -0.12), 0.037, wood)
	_ticks = _speaker(&"Foley", CLICK, machine.position, -15.0, 5.0)
	_spinner = _target(machine, Vector3(0, 0.31, -0.073), Vector3(0.55, 0.48, 0.27), _spin_wheel)

func _build_chuck() -> Node3D:
	var stand := _node(self, "ChuckALuck", Vector3(-3.58, 0.873, -0.89))
	var brass := _metal(BRASS.lightened(0.09))
	var dark_brass := _metal(IRON)
	var layout := PRINTS.place(stand, "Painted six-number baize", Vector3(0.013, 0.004, 0.175),
		Vector2(0.78, 0.57), CHUCK_PRINT, Vector3(-90, 0, 0))
	layout.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for x in [-0.205, 0.205]:
		_disc(stand, Vector3(x, 0.026, -0.095), 0.066, 0.046, dark_brass)
		_rod(stand, Vector3(x, 0.045, -0.095), Vector3(x, 0.25, -0.095), 0.013, brass)
	var cage := _node(stand, "Pivoted wire cage", Vector3(0, 0.248, -0.095))
	_rod(stand, Vector3(-0.227, 0.25, -0.095), Vector3(0.227, 0.25, -0.095), 0.012, dark_brass)
	for y in [-0.194, 0.194]:
		_disc(cage, Vector3(0, y, 0), 0.145, 0.019, dark_brass)
	var rails: Array[Transform3D] = []
	for i in 20:
		var ray := Vector3(cos(TAU * i / 20.0), 0, sin(TAU * i / 20.0))
		var mid := ray * 0.073
		var upper := ray * 0.142 + Vector3.UP * 0.193
		var lower := ray * 0.142 - Vector3.UP * 0.193
		rails.append(_rod_pose(mid, upper))
		rails.append(_rod_pose(mid, lower))
		var next := Vector3(cos(TAU * (i + 1) / 20.0), 0, sin(TAU * (i + 1) / 20.0))
		for y in [-0.194, 0.0, 0.194]:
			var radius := 0.073 if y == 0 else 0.142
			rails.append(_rod_pose(ray * radius + Vector3.UP * y, next * radius + Vector3.UP * y))
	_batch(cage, "Brass wire", _cylinder(0.0037, 1.0, 6), brass, rails)
	_chuck = _target(stand, Vector3(0, 0.24, -0.08), Vector3(0.46, 0.36, 0.35), _roll_dice)
	return cage

func _build_big_six() -> Node3D:
	# The two broadsides occupy z 0.27 and 2.26; the dial fits in their gap.
	var mount_point := _node(self, "BigSix", Vector3(-5.151, 2.13, 1.13))
	mount_point.rotation_degrees.y = -90
	var wood: Material = _hall._wood
	_box(mount_point, "Wall cleat", Vector3(0, 0, 0.051), Vector3(0.85, 0.21, 0.15), wood)
	_build_dial(mount_point, 0.48, 12, _metal(BRASS.darkened(0.14)))
	_rod(mount_point, Vector3(0.0, 0.526, -0.06), Vector3(0.024, 0.438, -0.06), 0.016,
		_surface("painted_wood", Color("8e5c49"), 0.79))

	return mount_point

func _build_music() -> void:
	var instrument := _node(self, "Symphonion", Vector3(-1.68, 0.961, 5.97))
	var wood: Material = _hall._wood
	var brass := _metal(BRASS)
	_box(instrument, "Walnut case", Vector3(0, 0.053, 0), Vector3(0.51, 0.106, 0.43), wood)
	_box(instrument, "Raised open lid", Vector3(0, 0.209, 0.198), Vector3(0.52, 0.246, 0.033), wood)
	for x in [-0.201, 0.201]:
		_box(instrument, "Carved lid stile", Vector3(x, 0.212, 0.176), Vector3(0.058, 0.219, 0.024), wood)
	_box(instrument, "Lid rail", Vector3(0, 0.282, 0.176), Vector3(0.43, 0.036, 0.028), brass)
	_disk = _node(instrument, "Pinned steel disc", Vector3(0, 0.113, -0.007))
	_disc(_disk, Vector3.ZERO, 0.178, 0.011, _metal(Color("797160")))
	_disc(_disk, Vector3.UP * 0.010, 0.027, 0.017, brass)
	var punch_marks: Array[Transform3D] = []
	for ring in 6:
		for hole in 29:
			if (hole * 7 + ring * 11) % 14 < 4:
				continue
			var a: float = (hole + ring * 0.29) * TAU / 29.0
			var radius: float = 0.052 + ring * 0.022
			punch_marks.append(Transform3D(Basis(Vector3.UP, a), Vector3(radius * cos(a), 0.007, radius * sin(a))))
	var notch := BoxMesh.new()
	notch.size = Vector3(0.005, 0.002, 0.010)
	_batch(_disk, "Disc perforations", notch, _surface("cast_iron", Color("b29b83"), 0.86), punch_marks)
	_rod(instrument, Vector3(0.24, 0.053, -0.052), Vector3(0.30, 0.080, -0.052), 0.009, brass)
	_ball(instrument, Vector3(0.302, 0.092, -0.052), 0.021, wood)
	var sheet := PRINTS.place(self, "Letterpress piano score", Vector3(-2.9, 1.11, 5.579),
		Vector2(0.30, 0.38), SCORE, Vector3(5, 180, -5), 0.006)
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var wax := _surface("aged_paper", Color("f1dcad"), 0.83)
	for x in [-3.48, -2.32]:
		_disc(self, Vector3(x, 1.355, 5.84), 0.070, 0.031, brass)
		_disc(self, Vector3(x, 1.426, 5.84), 0.019, 0.13, wax)
		var flame := _flat(Color("e3a655"))
		flame.emission_enabled = true
		flame.emission = Color("ed9e48")
		flame.emission_energy_multiplier = 0.64
		var wick := _ball(self, Vector3(x, 1.506, 5.84), 0.011, flame)
		wick.scale.y = 2.0
		wick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_music = _speaker(&"Ambience", WAL_TUNE, instrument.position, -19.0, 17.0)
	var song := WAL_TUNE.duplicate() as AudioStreamWAV
	song.loop_mode = AudioStreamWAV.LOOP_FORWARD
	song.loop_end = roundi(song.mix_rate * song.get_length())
	_music.stream = song
	_music.unit_size = 12.0
	if music_enabled and DisplayServer.get_name() != "headless":
		_music.play()
	_music_switch = _target(instrument, Vector3(0, 0.13, -0.085), Vector3(0.53, 0.24, 0.39), _toggle_music)

func _pivot_batwings() -> void:
	for side in [-1.0, 1.0]:
		var hinge := _node(self, "BatwingHinge", Vector3(side * 1.233, 1.0, -6.51))
		batwings.append(hinge)
		for child in _hall.get_children():
			if not child is MeshInstance3D or child.position.x * side <= 0.0:
				continue
			if child.name.begins_with("Spring-hinged door leaf") or child.name.begins_with("Batwing curved shoulder") \
					or child.name.begins_with("Raised stile") and child.position.z < -6.4:
				child.reparent(hinge)

func refresh_locale() -> void:
	_wagers.refresh_locale()
	_music_switch.prompt_text = GameLocale.pick("Остановить симфонион", "Stop the Symphonion") if music_enabled \
		else GameLocale.pick("Завести симфонион", "Wind the Symphonion")

func is_score_yielding() -> bool:
	return music_enabled

func is_music_suspended() -> bool:
	return _hall.is_world_view_blocked() or _hall._dialogue.is_active()

func _process(delta: float) -> void:
	_elapsed += delta
	for i in batwings.size():
		batwings[i].rotation.y = sin(_elapsed * 1.23 + i * 1.8) * deg_to_rad(3.5)
	var suspended := is_music_suspended()
	if music_enabled and not suspended:
		_disk.rotate_y(delta * 0.85)
	# Paused AudioStreamPlayer3D reports not playing; wake it before fading back in.
	if not suspended and _music.stream_paused:
		_music.stream_paused = false
	if not _music.playing:
		return
	_music.volume_db = move_toward(_music.volume_db, -64.0 if suspended else -19.0, delta * 108.0)
	_music.stream_paused = suspended and _music.volume_db <= -63.0

func _toggle_music() -> void:
	if is_music_suspended():
		return
	music_enabled = not music_enabled
	if DisplayServer.get_name() != "headless":
		if music_enabled:
			_music.volume_db = -41.0
			_music.play()
		else:
			_music.stop()
	refresh_locale()

func _spin_wheel() -> void:
	_wagers.spin()

func _roll_dice() -> void:
	_wagers.roll()

func _move_wheel(angle: float) -> void:
	_wheel.rotation.z = angle
	var tooth := floori(angle / TAU * 24.0)
	if tooth != _last_tooth and DisplayServer.get_name() != "headless" and not is_music_suspended():
		_ticks.pitch_scale = 0.99 + (tooth % 5) * 0.034
		_ticks.play()
	_last_tooth = tooth

func _build_dial(parent: Node3D, radius: float, count: int, brass: Material) -> void:
	var wood: Material = _hall._wood
	var backing := _disc(parent, Vector3.ZERO, radius, radius * 0.18, wood)
	backing.rotate_x(PI * 0.5)
	var hub := _disc(parent, Vector3(0, 0, -radius * 0.12), radius * 0.19, radius * 0.15, brass)
	hub.rotate_x(PI * 0.5)
	var nails: Array[Transform3D] = []
	var spokes: Array[Transform3D] = []
	var wedge := SurfaceTool.new()
	wedge.begin(Mesh.PRIMITIVE_TRIANGLES)
	var face := Vector3.FORWARD * radius * 0.127
	var pigment_plane := Vector3.FORWARD * radius * 0.095
	for i in count:
		var a := TAU * i / count
		spokes.append(_rod_pose(face, Vector3(sin(a), cos(a), 0) * radius * 0.92 + face))
		for j in 5:
			var edge := a - TAU / count * 0.46
			var lo := edge + TAU / count * 0.92 * j / 5.0
			var hi := edge + TAU / count * 0.92 * (j + 1) / 5.0
			for p: Vector3 in [Vector3.ZERO, Vector3(sin(hi), cos(hi), 0), Vector3(sin(lo), cos(lo), 0)]:
				wedge.set_color(SECTORS[i % SECTORS.size()])
				wedge.set_uv(Vector2(p.x, p.y) * 0.5 + Vector2(0.5, 0.5))
				wedge.add_vertex(p * radius * 0.96 + pigment_plane)
	wedge.generate_normals()
	var paint := _surface("painted_wood", Color("e0dbc9"), 0.80)
	paint.vertex_color_use_as_albedo = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh(parent, "Painted dial sectors", Vector3.ZERO, wedge.commit(), paint)
	_batch(parent, "Brass dial spokes", _cylinder(radius * 0.032, 1.0, 7), brass, spokes)
	for i in count * 4:
		var a := TAU * i / (count * 4)
		var p := Vector3(sin(a) * radius * 0.969, cos(a) * radius * 0.969, -radius * 0.127)
		nails.append(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), p))
	_batch(parent, "Rim pegs", _cylinder(radius * 0.021, radius * 0.096, 7), brass, nails)

func _node(parent: Node3D, title: String, p: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = title
	node.position = p
	parent.add_child(node)
	return node

func _target(parent: Node3D, p: Vector3, size: Vector3, action: Callable) -> Interactable:
	var area := Interactable.new()
	area.name = "Interactable"
	area.collision_layer = 2
	area.collision_mask = 0
	area.position = p
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	shape.shape = box
	area.add_child(shape)
	area.interacted.connect(action)
	parent.add_child(area)
	return area

func _speaker(bus: StringName, sound: AudioStream, p: Vector3, db: float, distance: float) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.stream = sound
	player.position = p
	player.bus = bus
	player.volume_db = db
	player.max_distance = distance
	add_child(player)
	return player

func _flat(col: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.78
	return mat

func _metal(col: Color) -> StandardMaterial3D:
	var is_brass := col.r >= 0.45
	var stem := "aged_brass" if is_brass else "cast_iron"
	var tint := Color("edd2af") if is_brass else Color("d2b9a1")
	var mat := _surface(stem, tint, 0.47 if is_brass else 0.68)
	mat.metallic = 0.55
	return mat

func _surface(stem: String, tint: Color, roughness: float) -> StandardMaterial3D:
	var mat := _flat(tint)
	var path := SURFACES + stem
	mat.albedo_texture = load(path + "_albedo.png")
	mat.normal_enabled = true
	mat.normal_texture = load(path + "_normal.png")
	mat.normal_scale = 0.36
	mat.roughness = roughness
	mat.roughness_texture = load(path + "_roughness.png")
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	return mat

func _cylinder(r: float, h: float, sides: int) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r
	mesh.bottom_radius = r
	mesh.height = h
	mesh.radial_segments = sides
	mesh.rings = 0
	return mesh

func _mesh(parent: Node3D, title: String, p: Vector3, shape: Mesh, material: Material) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name = title
	item.mesh = shape
	item.position = p
	item.material_override = material
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(item)
	return item

func _box(parent: Node3D, title: String, p: Vector3, size: Vector3, material: Material) -> void:
	var shape := BoxMesh.new()
	shape.size = size
	_mesh(parent, title, p, shape, material)

func _disc(parent: Node3D, p: Vector3, r: float, h: float, material: Material) -> MeshInstance3D:
	return _mesh(parent, "Turned disc", p, _cylinder(r, h, 28), material)

func _ball(parent: Node3D, p: Vector3, r: float, material: Material) -> MeshInstance3D:
	var shape := SphereMesh.new()
	shape.radius = r
	shape.height = 2.0 * r
	shape.radial_segments = 10
	shape.rings = 5
	return _mesh(parent, "Turned finial", p, shape, material)

func _rod(parent: Node3D, a: Vector3, b: Vector3, r: float, material: Material) -> MeshInstance3D:
	var part := _mesh(parent, "Metal rod", (a + b) * 0.5, _cylinder(r, a.distance_to(b), 7), material)
	part.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
	return part

func _rod_pose(a: Vector3, b: Vector3) -> Transform3D:
	var shaft := Basis(Quaternion(Vector3.UP, (b - a).normalized()))
	return Transform3D(shaft.scaled_local(Vector3(1, a.distance_to(b), 1)), (a + b) * 0.5)

func _batch(parent: Node3D, title: String, mesh: Mesh, mat: Material, poses: Array[Transform3D]) -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = poses.size()
	for i in poses.size():
		batch.set_instance_transform(i, poses[i])
	var instance := MultiMeshInstance3D.new()
	instance.name = title
	instance.multimesh = batch
	instance.material_override = mat
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
