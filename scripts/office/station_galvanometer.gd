class_name StationGalvanometer
extends Node3D

const PRINT := preload("res://scripts/town/period_print_surface.gd")
const DIAL := preload("res://assets/textures/town_v2/print/office_galvanometer_dial.png")
const CLICK := preload("res://audio/sfx/foley/door_latch.wav")
const LOW := 0.45
const FLOOR := 0.18

var potential := 1.0
var has_trimmed_battery := false
var interactable: Interactable
var needle: Node3D
var knob: Node3D
var _tension: TensionDirector
@onready var _dispatch := get_node_or_null("../WireDispatchRules") as WireDispatchRules
var _sounder: SounderController
var _click: AudioStreamPlayer3D
var _gold: StandardMaterial3D
var _display_potential := 1.0
var _velocity := 0.0
var _elapsed := 0.0
var _trim_tween: Tween

func _ready() -> void:
	_build_case()
	interactable = Interactable.new()
	interactable.name = "Interactable"
	interactable.collision_layer = 2
	interactable.collision_mask = 0
	var hit := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.38, 0.52, 0.13)
	hit.shape = box
	hit.position.z = 0.067
	interactable.add_child(hit)
	add_child(interactable)
	interactable.interacted.connect(trim)
	refresh_locale()
	_update_needle(0.0)
	set_process(false)

func activate(tension: TensionDirector) -> void:
	_tension = tension
	_sounder = tension.session.sounder
	_click = AudioStreamPlayer3D.new()
	_click.stream = CLICK
	_click.bus = &"Foley"
	_click.volume_db = -17.0
	_click.pitch_scale = 1.45
	add_child(_click)
	# This arrives before the scheduler dispatches its very first mark.
	tension.session.scheduler.playback_started.connect(_on_wire_start)
	set_process(true)

func _on_wire_start(_schedule: MorsePlaybackScheduleData) -> void:
	_update_attenuation()

func _process(delta: float) -> void:
	advance(delta)

func advance(delta: float) -> void:
	if _tension == null:
		return
	_elapsed += delta
	if not _tension.is_critical_protected() and _tension.menace > 0.12:
		potential = maxf(FLOOR, potential - delta * (0.006 + 0.045 * _tension.menace))
	if interactable.is_actionable != (potential < LOW):
		refresh_locale()
	_update_attenuation()
	_update_needle(delta)

func refresh_locale() -> void:
	interactable.is_actionable = _tension != null and potential < LOW
	interactable.prompt_text = GameLocale.pick("Подкрутить реостат батареи", "Trim Battery Rheostat") \
		if interactable.is_actionable else GameLocale.pick("Батарея линии в норме", "Line Battery Steady")

func trim() -> void:
	if _tension == null or potential >= LOW:
		return
	potential = 1.0
	has_trimmed_battery = true
	_tension.relieve(0.26)
	refresh_locale()
	_update_attenuation()
	if DisplayServer.get_name() == "headless":
		return
	if not _tension.is_critical_protected() and not _query_is_clean():
		_click.play()
	if _trim_tween != null:
		_trim_tween.kill()
	_trim_tween = create_tween()
	_trim_tween.tween_property(knob, "rotation:z", knob.rotation.z - deg_to_rad(57.0), 0.27) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _update_attenuation() -> void:
	# Set gain before any mark, including the first mark after this quiet stretch.
	_sounder.volume_offset_db = 0.0 if _tension.is_critical_protected() or _query_is_clean() else \
		-4.5 * clampf(inverse_lerp(LOW, FLOOR, potential), 0.0, 1.0)

func _query_is_clean() -> bool:
	return _dispatch != null and _dispatch.clean_query_active

func _update_needle(delta: float) -> void:
	var left := minf(delta, 0.25)
	while left > 0.0:
		var step := minf(left, 0.012)
		_velocity += ((potential - _display_potential) * 98.0 - _velocity * 12.0) * step
		_display_potential += _velocity * step
		left -= step
	var flutter := (sin(_elapsed * 27.0) + 0.3 * sin(_elapsed * 61.0)) * 1.9 if potential < LOW else 0.0
	needle.rotation_degrees.z = lerpf(61.0, -61.0, clampf(_display_potential, 0.0, 1.025)) + flutter

func _build_case() -> void:
	var wood := _surface("Walnut stain", "mahogany", 0.0)
	var brass := _surface("Spun aged brass", "surfaces/aged_brass", 0.8)
	var dark := _metal(Color("654b2b"), 0.5)
	_gold = _metal(Color("d6ae65"), 0.57)
	var copper := _metal(Color("a56340"), 0.72)
	_backboard(wood)
	var face := Vector3(0.0, 0.058, 0.07)
	_disc(self, "CaseCasting", face, 0.181, 0.082, dark)
	_disc(self, "CaseShoulder", face + Vector3.BACK * 0.024, 0.174, 0.058, brass)
	_disc(self, "DialSeat", face + Vector3.BACK * 0.051, 0.160, 0.008, dark)
	PRINT.place(self, "LithographedDial", face + Vector3.BACK * 0.056, Vector2(0.318, 0.318), DIAL)
	_ring("OuterRolledRim", face + Vector3.BACK * 0.056, 0.163, 0.178, brass)
	_ring("InnerBead", face + Vector3.BACK * 0.065, 0.158, 0.166, _gold)
	needle = Node3D.new()
	needle.name = "Needle"
	needle.position = face + Vector3.BACK * 0.061
	add_child(needle)
	_pointer()
	_disc(self, "PivotCap", needle.position + Vector3.BACK * 0.002, 0.009, 0.006, brass, 20)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.86, 0.92, 0.85, 0.057)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.19
	_disc(self, "WatchGlass", face + Vector3.BACK * 0.069, 0.158, 0.002, glass)
	for side in [-1.0, 1.0]:
		var terminal := Vector3(side * 0.102, -0.172, 0.043)
		_disc(self, "BindingPostFoot", terminal, 0.020, 0.017, dark, 20)
		_disc(self, "BrassBindingPost", terminal + Vector3.BACK * 0.013, 0.013, 0.023, brass, 16)
		_screw(terminal + Vector3.BACK * 0.030, 0.013, brass, dark)
		for y in [-0.229, 0.222]:
			_screw(Vector3(side * 0.147, y, 0.035), 0.009, brass, dark)
		_wire([terminal + Vector3.BACK * 0.014, Vector3(side * 0.127, -0.133, 0.054),
			Vector3(side * 0.126, -0.091, 0.045), Vector3(side * 0.120, -0.069, 0.065)], copper)
	_build_rheostat(brass, dark)

func _build_rheostat(brass: Material, dark: Material) -> void:
	knob = Node3D.new()
	knob.name = "RheostatKnob"
	knob.position = Vector3(0.0, -0.167, 0.072)
	add_child(knob)
	_disc(self, "RheostatCollar", knob.position - Vector3.BACK * 0.024, 0.052, 0.029, dark)
	_disc(knob, "KnobBarrel", Vector3.ZERO, 0.036, 0.038, brass, 32)
	_disc(knob, "KnobFace", Vector3.BACK * 0.021, 0.038, 0.008, brass, 32)
	for i in 36:
		var angle := TAU * i / 36.0
		var rib := BoxMesh.new()
		rib.size = Vector3(0.0023, 0.0044, 0.030)
		var tooth := _mesh(knob, "Knurl", rib, Vector3(-sin(angle), cos(angle), 0) * 0.035, _gold)
		tooth.rotation.z = angle
	_ring("KnobRoll", knob.position + Vector3.BACK * 0.025, 0.029, 0.035, _gold).reparent(knob)
	var index := BoxMesh.new()
	index.size = Vector3(0.0022, 0.014, 0.0018)
	_mesh(knob, "IndexScribe", index, Vector3(0, 0.020, 0.026), dark)
	_screw(knob.position + Vector3.BACK * 0.026, 0.009, brass, dark).reparent(knob)

func _backboard(wood: Material) -> void:
	var board := CSGPolygon3D.new()
	board.name = "WalnutBackboard"
	board.polygon = PackedVector2Array([
		Vector2(-0.195, -0.213), Vector2(-0.149, -0.257), Vector2(0.149, -0.257),
		Vector2(0.195, -0.213), Vector2(0.195, 0.218), Vector2(0.148, 0.270),
		Vector2(0.083, 0.281), Vector2(0, 0.300), Vector2(-0.083, 0.281),
		Vector2(-0.148, 0.270), Vector2(-0.195, 0.218)])
	board.depth = 0.033
	board.position.z = 0.035
	board.material = wood
	add_child(board)
	var trim := CSGPolygon3D.new()
	trim.name = "RaisedMoulding"
	var scaled := PackedVector2Array()
	for p in board.polygon:
		scaled.append(p * Vector2(0.944, 0.955))
	trim.polygon = scaled
	trim.depth = 0.010
	trim.position.z = 0.043
	trim.material = wood
	add_child(trim)

func _pointer() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := Vector3(-0.006, -0.034, 0)
	var b := Vector3(-0.004, 0.061, 0)
	var c := Vector3(0, 0.129, 0)
	var d := Vector3(0.004, 0.061, 0)
	var e := Vector3(0.006, -0.034, 0)
	var ridge := Vector3(0, 0.025, 0.003)
	for v in [a, b, ridge, b, c, ridge, c, d, ridge, d, e, ridge, e, a, ridge]:
		surface.add_vertex(v)
	surface.generate_normals()
	_mesh(needle, "PressedBrassPointer", surface.commit(), Vector3.ZERO, _gold)

func _screw(at: Vector3, radius: float, brass: Material, dark: Material) -> MeshInstance3D:
	var head := _disc(self, "SlottedScrew", at, radius, 0.004, brass, 16)
	var cut := BoxMesh.new()
	cut.size = Vector3(radius * 1.41, 0.0015, 0.0008)
	var slot := _mesh(head, "Slot", cut, Vector3.BACK * 0.0024, dark)
	slot.rotation.z = 0.6
	return head

func _wire(points: Array[Vector3], mat: Material) -> void:
	for i in range(1, points.size()):
		var span := points[i] - points[i - 1]
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = 0.0028
		cylinder.bottom_radius = 0.0028
		cylinder.height = span.length() + 0.002
		cylinder.radial_segments = 8
		var joint := _mesh(self, "CopperLink", cylinder, (points[i] + points[i - 1]) * 0.5, mat)
		joint.quaternion = Quaternion(Vector3.UP, span.normalized())

func _ring(part: String, at: Vector3, inner: float, outer: float, mat: Material) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = 64
	mesh.ring_segments = 12
	var result := _mesh(self, part, mesh, at, mat)
	result.rotation.x = PI / 2.0
	return result

func _disc(parent: Node3D, part: String, at: Vector3, radius: float, depth: float, mat: Material,
		sides: int = 64) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = sides
	mesh.rings = 1
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = depth
	var result := _mesh(parent, part, mesh, at, mat)
	result.rotation.x = PI / 2.0
	return result

func _mesh(parent: Node3D, part: String, mesh: Mesh, at: Vector3, mat: Material) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	model.name = part
	model.position = at
	model.mesh = mesh
	model.material_override = mat
	parent.add_child(model)
	return model

func _metal(color: Color, metallic: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.39
	mat.metallic = metallic
	return mat

func _surface(label: String, stem: String, metallic: float) -> StandardMaterial3D:
	var mat := _metal(Color.WHITE, metallic)
	var path := "res://assets/textures/town_v2/" + stem
	mat.resource_name = label
	mat.albedo_texture = load(path + "_albedo.png") as Texture2D
	mat.roughness_texture = load(path + "_roughness.png") as Texture2D
	mat.normal_enabled = true
	mat.normal_scale = 0.45
	mat.normal_texture = load(path + "_normal.png") as Texture2D
	return mat
