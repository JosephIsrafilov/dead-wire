class_name TrackBlockBoard
extends Node3D

## The pegs are Elias's notes, not an electrical block instrument. Fittings take
## their cues from Abernethy (1887), fig. 19, and Maver (1892), figs. 55–59.
const TYPE := preload("res://assets/fonts/oldstandard/OldStandardTT-Bold.ttf")
const PEG_SOUND := preload("res://audio/sfx/foley/door_latch.wav")
const WALNUT := preload("res://materials/style_tests/timber_trim.tres")
const BRASS := preload("res://materials/style_tests/metal_brass_aged.tres")
const EBONITE := preload("res://materials/style_tests/metal_oxidized.tres")
const PAPER := preload("res://materials/style_tests/paper_log.tres")
const INK := Color(0.10, 0.057, 0.028)
const BUFF := Color(0.79, 0.68, 0.47)
const LANE_X := [-0.091, 0.091]
const SOCKET_Z := [0.008, 0.057]
const SOCKET_Y := 0.005

var pin_targets: Array[Interactable] = []
var pins: Array[Node3D] = []
var _busy := [false, false]
var _pin_tweens: Array[Tween] = [null, null]
var _face: Node3D
var _latched: AudioStreamPlayer3D
var _title: Label3D
var _free: Label3D
var _occupied: Label3D
var _key_plate: Node3D
var _key_ack: Label3D
var _key_query: Label3D
var _ivory: StandardMaterial3D

func _ready() -> void:
	_ivory = PAPER.duplicate() as StandardMaterial3D
	_ivory.albedo_color = Color(0.55, 0.46, 0.33)
	_build_stand()
	_engrave_face()
	for lane in 2:
		_mount_pin(lane)
	_build_key_plate()
	_latched = AudioStreamPlayer3D.new()
	_latched.name = "PegLatch"
	_latched.stream = PEG_SOUND
	_latched.bus = &"Foley"
	_latched.max_distance = 4.0
	_latched.volume_db = -20.0
	_latched.pitch_scale = 1.55
	add_child(_latched)
	refresh_locale()
	var rules := get_parent().get_node("WireDispatchRules") as WireDispatchRules
	var campaign := get_node("/root/CampaignState") as CampaignStateStore
	set_night_active(rules.require_manual_ack or campaign.day_index >= 2)

func set_night_active(active: bool) -> void:
	visible = active
	_key_plate.visible = active
	for target in pin_targets:
		target.enabled = active
		target.collision_layer = 2 if active else 0

func _build_stand() -> void:
	_box(self, "WalnutPlinth", Vector3(0, 0.004, 0), Vector3(0.260, 0.008, 0.160), WALNUT)
	_wedge(self, 0.250, 0.150, 0.008, deg_to_rad(28.0))
	_face = Node3D.new()
	_face.name = "RakedFace"
	_face.rotation.x = deg_to_rad(28.0)
	_face.position.y = 0.008 + tan(_face.rotation.x) * 0.075
	add_child(_face)
	_box(_face, "RecessedSocketBed", Vector3(0, 0.001, 0.032), Vector3(0.226, 0.002, 0.093), EBONITE)
	for x in [-0.117, 0.117]:
		_box(_face, "WalnutSideBead", Vector3(x, 0.0028, 0.018), Vector3(0.008, 0.004, 0.121), WALNUT)
	_box(_face, "FrontLip", Vector3(0, 0.0028, 0.081), Vector3(0.24, 0.004, 0.006), WALNUT)

func _engrave_face() -> void:
	_box(_face, "BrassTitlePlate", Vector3(0, 0.0007, -0.062), Vector3(0.224, 0.0014, 0.035), BRASS)
	_box(_face, "TitleInlay", Vector3(0, 0.0016, -0.062), Vector3(0.196, 0.0008, 0.029), _ivory)
	for x in [-0.106, 0.106]:
		_screw(_face, Vector3(x, 0.0018, -0.062))
	_title = _label(_face, "BlockTitle", Vector3(0, 0.0024, -0.062), 0.00068, INK)
	_title.scale.x = 0.68
	_label(_face, "WestCall", Vector3(-0.086, 0.0024, -0.037), 0.00060, BUFF).text = "DN"
	_label(_face, "EastCall", Vector3(0.086, 0.0024, -0.037), 0.00060, BUFF).text = "RS"
	_free = _label(_face, "FreeRow", Vector3(0, 0.0024, SOCKET_Z[0]), 0.00069, BUFF)
	_occupied = _label(_face, "OccupiedRow", Vector3(0, 0.0024, SOCKET_Z[1]), 0.00069, BUFF)
	_free.font_size = 28
	_occupied.font_size = 28
	_box(_face, "RecessedBrassTrack", Vector3(0, 0.0023, 0.032), Vector3(0.219, 0.001, 0.004), BRASS)
	for x in [-0.091, 0.0, 0.091]:
		_disc(_face, "StationBoss", Vector3(x, 0.003, 0.032), 0.005, 0.002, BRASS)

func _mount_pin(lane: int) -> void:
	var x: float = LANE_X[lane]
	for z: float in SOCKET_Z:
		var here := Vector3(x, 0.0035, z)
		# An actual washer, not a dot painted on the face. The dark hole remains when the peg lifts.
		var socket := TorusMesh.new()
		socket.inner_radius = 0.006
		socket.outer_radius = 0.013
		socket.rings = 12
		socket.ring_segments = 6
		_mesh(_face, "BrassSocket", socket, here, BRASS)
		_disc(_face, "BoredSocket", here - Vector3.UP * 0.0004, 0.006, 0.0005, EBONITE)
	var peg := Node3D.new()
	peg.name = "WestPin" if lane == 0 else "EastPin"
	peg.position = Vector3(x, SOCKET_Y, SOCKET_Z[0])
	_face.add_child(peg)
	pins.append(peg)
	_disc(peg, "TaperedShank", Vector3(0, 0.005, 0), 0.005, 0.015, BRASS)
	_disc(peg, "BrassCollar", Vector3(0, 0.012, 0), 0.011, 0.005, BRASS)
	_disc(peg, "TurnedWalnutGrip", Vector3(0, 0.020, 0), 0.0085, 0.013, WALNUT)
	_disc(peg, "ThumbCap", Vector3(0, 0.027, 0), 0.0105, 0.004, BRASS)
	_box(peg, "ThumbSlot", Vector3(0, 0.0291, 0), Vector3(0.013, 0.0003, 0.0016), EBONITE)
	var target := Interactable.new()
	target.name = "WestPeg" if lane == 0 else "EastPeg"
	target.position = Vector3(x, 0.027, 0.033)
	target.collision_layer = 2
	target.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.name = "PegReach"
	var box := BoxShape3D.new()
	box.size = Vector3(0.051, 0.056, 0.087)
	shape.shape = box
	target.add_child(shape)
	target.interacted.connect(_toggle.bind(lane))
	_face.add_child(target)
	pin_targets.append(target)

func _build_key_plate() -> void:
	var plate := Node3D.new()
	_key_plate = plate
	plate.name = "KeyCodePlate"
	add_child(plate)
	# Rest on the authored north sill, above the sounder and facing the chair.
	plate.global_position = Vector3(-0.81, 0.907, -2.19)
	plate.global_rotation = Vector3(0, deg_to_rad(-28.0), 0)
	(get_parent().get_node("TelegraphStation/KeyCheatSlip") as Node3D).hide()
	var rake := deg_to_rad(42.0)
	_wedge(plate, 0.180, 0.074, 0.004, rake)
	var face := Node3D.new()
	face.position.y = 0.004 + tan(rake) * 0.037
	face.rotation.x = rake
	plate.add_child(face)
	_box(face, "RolledBrassFrame", Vector3(0, 0.0018, 0), Vector3(0.180, 0.004, 0.088), BRASS)
	_box(face, "IvoryInset", Vector3(0, 0.004, 0), Vector3(0.158, 0.0014, 0.074), _ivory)
	_box(face, "RuledDivider", Vector3(0, 0.0048, 0), Vector3(0.124, 0.0003, 0.0008), BRASS)
	for x in [-0.084, 0.084]:
		_screw(face, Vector3(x, 0.004, 0))
	_key_ack = _label(face, "AcknowledgeEngraving", Vector3(0, 0.0052, -0.019), 0.00078, INK)
	_key_query = _label(face, "VerifyEngraving", Vector3(0, 0.0052, 0.019), 0.00078, INK)
	_key_ack.scale.x = 0.72
	_key_query.scale.x = 0.67

func refresh_locale() -> void:
	_title.text = GameLocale.pick("ОДНОПУТНЫЙ ПЕРЕГОН", "SINGLE TRACK BLOCK")
	_free.text = GameLocale.pick("СВОБОДЕН", "CLEAR")
	_occupied.text = GameLocale.pick("ЗАНЯТ", "OCCUPIED")
	_key_ack.text = GameLocale.pick("· ·  (I)  ОТБОЙ", "· ·  (I)  RECEIVED")
	_key_query.text = GameLocale.pick("— · —  (K)  ПРОВЕРКА", "— · —  (K)  VERIFY")
	for lane in pin_targets.size():
		_refresh_pin(lane)

func is_marked_occupied(lane: int) -> bool:
	return visible and _busy[lane]

func _toggle(lane: int) -> void:
	_busy[lane] = not _busy[lane]
	_refresh_pin(lane)
	if _pin_tweens[lane] != null:
		_pin_tweens[lane].kill()
	var pin := pins[lane]
	var destination := Vector3(LANE_X[lane], SOCKET_Y, SOCKET_Z[int(_busy[lane])])
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	_pin_tweens[lane] = tween
	tween.tween_property(pin, "position", Vector3(pin.position.x, SOCKET_Y + 0.024, pin.position.z), 0.08)
	tween.tween_property(pin, "position", destination + Vector3.UP * 0.024, 0.11)
	tween.tween_property(pin, "position", destination, 0.08)
	tween.tween_callback(_latch)

func _refresh_pin(lane: int) -> void:
	var side := "DN" if lane == 0 else "RS"
	pin_targets[lane].prompt_text = GameLocale.pick(
		"Памятка перегона (%s): ЗАНЯТ → переставить в СВОБОДЕН" if _busy[lane]
		else "Памятка перегона (%s): СВОБОДЕН → отметить ЗАНЯТ",
		"Block Memo (%s): OCCUPIED → mark CLEAR" if _busy[lane] else "Block Memo (%s): CLEAR → mark OCCUPIED"
	) % side

func _latch() -> void:
	var office := get_parent() as M1OfficeController
	if DisplayServer.get_name() != "headless" and not office.session_controller.scheduler.is_playing():
		_latched.play()

static func _wedge(parent: Node3D, width: float, depth: float, lip: float, rake: float) -> void:
	var run := depth * 0.5
	var stock := CSGPolygon3D.new()
	stock.name = "RakedWalnutStock"
	stock.polygon = PackedVector2Array([
		Vector2(-run, 0), Vector2(run, 0), Vector2(run, lip), Vector2(-run, lip + depth * tan(rake)),
	])
	stock.rotation.y = -PI / 2.0
	stock.position.x = -width * 0.5
	stock.depth = width
	stock.material = WALNUT
	parent.add_child(stock)

static func _screw(parent: Node3D, at: Vector3) -> void:
	_disc(parent, "SlottedScrew", at, 0.0035, 0.0015, BRASS)
	_box(parent, "ScrewSlot", at + Vector3.UP * 0.00085, Vector3(0.005, 0.0002, 0.00085), EBONITE)

static func _label(parent: Node3D, title: String, at: Vector3, pitch: float, ink: Color) -> Label3D:
	var text := Label3D.new()
	text.name = title
	text.font = TYPE
	text.font_size = 24
	text.pixel_size = pitch
	text.line_spacing = 0.0
	text.outline_size = 1
	text.outline_modulate = ink
	text.shaded = true
	text.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	text.modulate = ink
	text.position = at
	text.rotation.x = -PI / 2.0
	parent.add_child(text)
	return text

static func _box(parent: Node3D, title: String, at: Vector3, dims: Vector3, mat: Material) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = dims
	return _mesh(parent, title, shape, at, mat)

static func _disc(parent: Node3D, title: String, at: Vector3, radius: float, depth: float, mat: Material) -> void:
	var shape := CylinderMesh.new()
	shape.radial_segments = 12
	shape.rings = 0
	shape.top_radius = radius * 0.88
	shape.bottom_radius = radius
	shape.height = depth
	_mesh(parent, title, shape, at, mat)

static func _mesh(parent: Node3D, title: String, model: Mesh, at: Vector3, mat: Material) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = title
	piece.mesh = model
	piece.material_override = mat
	piece.position = at
	parent.add_child(piece, true)
	return piece
