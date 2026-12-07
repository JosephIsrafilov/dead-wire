class_name SaloonAirAtmosphere
extends Node3D

const GODRAY := preload("res://materials/shaders/saloon_godray.gdshader")

func _ready() -> void:
	name = "SaloonAirAtmosphere"
	for at in [Vector3(-2.6, 1.95, -4.3), Vector3(2.6, 1.94, -4.3), Vector3(2.3, 1.7, 3.2)]:
		var dust := AirParticleVisual.particles(at, Vector3(2.2, 1.44, 2.7), 27, 0.012,
			Color(1.0, 0.80, 0.47, 0.38), Vector2(0.022, 0.079), 55.0)
		dust.name = "SunDust"
		dust.emitting = DisplayServer.get_name() != "headless"
		add_child(dust, true)
	var ray_material := ShaderMaterial.new()
	ray_material.shader = GODRAY
	# The visible air falls steeply from the upper facade panes to the front boards.
	var west := Vector3(-3.30, 2.48, -6.50)
	var west_floor := Vector3(-2.42, 0.10, -4.52)
	_ray("DoorRayWest", west, west_floor, 0.34, 0.0, ray_material)
	_ray("DoorRayWestCross", west, west_floor, 0.29, deg_to_rad(63.0), ray_material)
	_ray("DoorRayEast", Vector3(0.62, 2.59, -6.50), Vector3(1.49, 0.09, -4.56), 0.30, 0.0, ray_material)
	for i in 2:
		var plane := QuadMesh.new()
		plane.size = Vector2(6.3, 4.4)
		var tint := Color(0.83, 0.70, 0.54, 0.055)
		plane.material = _air_material(AirParticleVisual.radial(tint))
		var haze := _sheet("CeilingHaze%d" % i, plane)
		haze.position = Vector3(-0.4 + i * 0.72, 2.78 + i * 0.20, 1.0 + i * 1.45)
		haze.rotation.x = -PI * 0.5

func _ray(title: String, source: Vector3, end: Vector3, width: float, twist: float,
		material: ShaderMaterial) -> void:
	var direction := source.direction_to(end)
	var side := Vector3.UP.cross(direction).normalized().rotated(direction, twist) * width
	var normal := side.cross(direction).normalized()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var points := [source - side, source + side, end - side * 2.7, end + side * 2.7]
	var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]
	for i in points.size():
		surface.set_normal(normal)
		surface.set_uv(uv[i])
		surface.add_vertex(points[i])
	var mesh := surface.commit()
	mesh.surface_set_material(0, material)
	_sheet(title, mesh)

func _air_material(texture: Texture2D) -> StandardMaterial3D:
	var material := AirParticleVisual.material_for(texture)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material

func _sheet(title: String, mesh: Mesh) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = title
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node
