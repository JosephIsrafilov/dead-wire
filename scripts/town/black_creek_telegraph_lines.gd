extends RefCounted

const POLE_Z := BlackCreekLayout.POLE_Z
const POLE_X := BlackCreekLayout.POLE_X
const DEPOT_FEED_X := BlackCreekLayout.DEPOT_FEED_X

static func pole_positions() -> PackedVector3Array:
	var positions := PackedVector3Array()
	for x in POLE_X:
		positions.append(Vector3(x, 0.0, POLE_Z))
	return positions

# The two western uprights span the smithy pitched roof, not just its wall box.
static func pole_lift(index: int) -> float:
	return 2.0 if index < 2 else 0.0

static func build(parent: Node3D, depot_origin: Vector3) -> void:
	var timber := StandardMaterial3D.new()
	timber.albedo_texture = preload("res://assets/textures/town_v2/plank_albedo.png")
	timber.albedo_color = Color("aa9075")
	timber.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color("437b74")
	glass.roughness = 0.21
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color("46403a")
	var poles := pole_positions()
	for i in poles.size():
		var pos := poles[i]
		var lift := pole_lift(i)
		_cylinder(parent, pos + Vector3.UP * (3.50 + lift * 0.5), 0.091, 0.168, 7.08 + lift, timber)
		var arm := MeshInstance3D.new()
		var bar := BoxMesh.new()
		bar.size = Vector3(0.15, 0.14, 1.70)
		arm.mesh = bar
		arm.position = pos + Vector3.UP * (6.57 + lift)
		arm.material_override = timber
		parent.add_child(arm)
		for lane in [-0.60, 0.0, 0.60]:
			var top := pos + Vector3(0, 6.71 + lift, lane)
			_cylinder(parent, top, 0.068, 0.081, 0.13, glass)
			_cylinder(parent, top + Vector3.DOWN * 0.043, 0.086, 0.086, 0.034, glass)
			if i < poles.size() - 1:
				_wire(parent, top, poles[i + 1] + Vector3(0, 6.71 + pole_lift(i + 1), lane), iron)
	for lane in [-0.46, 0.0, 0.46]:
		_wire(parent, depot_origin + Vector3(lane, 5.58, 1.2),
			Vector3(DEPOT_FEED_X, 6.71, POLE_Z + lane * 0.60 / 0.46), iron, 0.18)

static func _cylinder(parent: Node3D, pos: Vector3, top: float, bottom: float,
		height: float, material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var rod := CylinderMesh.new()
	rod.radial_segments = 8
	rod.rings = 0
	rod.top_radius = top
	rod.bottom_radius = bottom
	rod.height = height
	mi.mesh = rod
	mi.material_override = material
	mi.position = pos
	parent.add_child(mi)
	return mi

static func _wire(parent: Node3D, a: Vector3, b: Vector3, material: Material, sag := 0.62) -> void:
	var previous := a
	for i in range(1, 11):
		var t := i / 10.0
		var p := a.lerp(b, t) + Vector3.DOWN * (sag * 4.0 * t * (1.0 - t))
		var segment := _cylinder(parent, (p + previous) * 0.5, 0.012, 0.012, p.distance_to(previous), material)
		segment.quaternion = Quaternion(Vector3.UP, (p - previous).normalized())
		segment.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		previous = p
