class_name ServedDrinkProp
extends Node3D

signal consumed

const COUNTER_SPOT := Vector3(1.95, 1.07, 3.66)
const SLIDE_SECONDS := 0.45
const SLIDE_START_Z := 3.92

var drink: SaloonDrinkData
var interactable: Interactable
var _liquid: MeshInstance3D
var _foam: MeshInstance3D
var _steam: GPUParticles3D
var _slide: Tween
var _full := true

func _ready() -> void:
	_build_vessel()
	interactable = Interactable.new()
	interactable.name = "DrinkInteraction"
	interactable.position = Vector3(0.0, 0.073, -0.025)
	interactable.collision_layer = 2
	interactable.collision_mask = 0
	var shape := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = Vector3(0.16, 0.15, 0.22)
	shape.shape = bounds
	interactable.add_child(shape)
	add_child(interactable)
	interactable.interacted.connect(consume)
	refresh_locale()

func refresh_locale() -> void:
	var beverage := drink.localized_label().get_slice(" — ", 0)
	interactable.prompt_text = GameLocale.pick("Выпить %s", "Drink %s") % beverage.to_lower()

func slide_to_player() -> void:
	position.z = SLIDE_START_Z
	interactable.enabled = false
	_slide = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_slide.tween_property(self, "position:z", COUNTER_SPOT.z, SLIDE_SECONDS)
	_slide.tween_callback(func() -> void: interactable.enabled = _full)

func is_full() -> bool:
	return _full

func consume() -> void:
	if not _full:
		return
	_full = false
	interactable.enabled = false
	# A quick choice can finish the handoff before its visual tween ends.
	if _slide != null and _slide.is_running():
		_slide.kill()
	position.z = COUNTER_SPOT.z
	_liquid.hide()
	if _foam != null:
		_foam.hide()
	if _steam != null:
		_steam.emitting = false
	consumed.emit()

func _build_vessel() -> void:
	var coffee := drink.vessel_kind == &"coffee_mug"
	var beer := drink.vessel_kind == &"beer_mug"
	var bourbon := drink.vessel_kind == &"bourbon_glass"
	var height := 0.095 if coffee else (0.151 if beer else (0.112 if bourbon else 0.098))
	var radius := 0.059 if beer else (0.053 if bourbon else 0.046)
	var fill := height * (0.84 if beer or coffee else 0.47)
	var sides := 14 if coffee else 10
	var shell := _material(Color("353637") if coffee else Color(0.50, 0.53, 0.47, 0.22), 0.24)
	if not coffee:
		shell.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		shell.metallic_specular = 0.23
	var profile := PackedVector2Array([
		Vector2(0.0, 0.001), Vector2(radius * 0.83, 0.001),
		Vector2(radius * 0.92, 0.013), Vector2(radius, height - 0.003),
		Vector2(radius * 0.99, height), Vector2(radius - 0.004, height),
		Vector2(radius * 0.81, 0.016), Vector2(0.0, 0.016),
	])
	_add_mesh(_profile_mesh(profile, sides), shell, Vector3.ZERO)
	if not coffee:
		var foot := _material(Color(0.58, 0.60, 0.53, 0.43), 0.27)
		foot.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		foot.metallic_specular = 0.23
		_cylinder(radius * 0.91, radius * 0.83, 0.012, 0.006, sides, foot)
	var liquid_color := Color("2e160d") if coffee else Color("bb6920")
	if drink.vessel_kind == &"whiskey_glass":
		liquid_color = Color("d59c40")
	elif bourbon:
		liquid_color = Color("602506")
	_liquid = _cylinder(radius * 0.86, radius * 0.79, fill - 0.014, (fill + 0.014) * 0.5,
		sides, _material(liquid_color, 0.31))
	if beer:
		_foam = _cylinder(radius * 0.90, radius * 0.86, 0.012, fill + 0.003, sides,
			_material(Color("e7c692"), 0.93))
	if coffee or beer:
		var handle := TorusMesh.new()
		handle.inner_radius = 0.020 if coffee else 0.031
		handle.outer_radius = handle.inner_radius + 0.008
		handle.rings = 12
		handle.ring_segments = 6
		var handle_node := _add_mesh(handle, shell, Vector3(radius * 0.91, height * 0.54, 0.0))
		handle_node.rotation.x = PI * 0.5
		handle_node.scale.x = 0.75
	if coffee and DisplayServer.get_name() != "headless":
		_add_steam(height)

func _profile_mesh(profile: PackedVector2Array, sides: int) -> ArrayMesh:
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	builder.set_smooth_group(-1)
	for ring in profile.size() - 1:
		for i in sides:
			var angle := TAU * float(i) / sides
			var next := TAU * float(i + 1) / sides
			var a := _profile_point(profile[ring], angle)
			var b := _profile_point(profile[ring], next)
			var c := _profile_point(profile[ring + 1], next)
			var d := _profile_point(profile[ring + 1], angle)
			for point in [a, d, c, a, c, b]:
				builder.add_vertex(point)
	builder.generate_normals()
	return builder.commit()

func _profile_point(point: Vector2, angle: float) -> Vector3:
	return Vector3(sin(angle) * point.x, point.y, cos(angle) * point.x)

func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = roughness
	return paint

func _add_mesh(shape: Mesh, paint: Material, at: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = shape
	instance.material_override = paint
	instance.position = at
	add_child(instance)
	return instance

func _cylinder(top: float, bottom: float, height: float, y: float, sides: int,
		paint: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = sides
	mesh.rings = 0
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	return _add_mesh(mesh, paint, Vector3(0.0, y, 0.0))

func _add_steam(height: float) -> void:
	_steam = GPUParticles3D.new()
	_steam.amount = 11
	_steam.lifetime = 1.9
	_steam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_steam.position.y = height
	var motion := ParticleProcessMaterial.new()
	motion.direction = Vector3.UP
	motion.spread = 16.0
	motion.gravity = Vector3.ZERO
	motion.initial_velocity_min = 0.052
	motion.initial_velocity_max = 0.084
	_steam.process_material = motion
	var wisp := QuadMesh.new()
	wisp.size = Vector2(0.015, 0.033)
	var mist := _material(Color(0.83, 0.76, 0.65, 0.13), 1.0)
	mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	wisp.material = mist
	_steam.draw_pass_1 = wisp
	add_child(_steam)
