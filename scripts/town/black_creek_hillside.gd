extends RefCounted
## Visual-only terrain outside the authored collision envelope.
##
## The mesh is a coarse 2 m grid on purpose: it is background, not walkable, and
## the spruce cluster hides most of the faceting. What it must not do is show the
## geometry's own UVs. Those quads are metres wide in y and tens of metres in
## x/z, so a planar projection smears into contour bands — the "stretched" streaks
## visible from the aerial cameras. Every surface here therefore samples the
## town's CC0 stone and clay triplanar from world space through
## black_creek_ground.gdshader in `triplanar_slope` mode, and every open mesh
## border gets a skirt so no camera can see the hill's underside.

const FACADE_FINISHES := preload("res://scripts/town/town_facade_materials.gd")
const SPRUCE := preload("res://assets/models/town/black_creek_spruce.glb")
const COTTAGES := [
	preload("res://assets/models/town/black_creek_cottage_a.glb"),
	preload("res://assets/models/town/black_creek_cottage_b.glb"),
]
const LOT_X := [-34.0, -12.0, 12.0, 53.0]
const LOT_Z := [58.0, 61.0, 58.0, 60.0]
const LOT_Y := [3.1, 4.2, 3.8, 4.6]
## The valley floor is a half-metre box whose top face sits at y = 0, so the hill
## must dive below that plane or its rim reads as a slot from an aerial camera.
const L := preload("res://scripts/town/black_creek_layout.gd")
const GRID := 2.0
const NORTH_EDGE := -112.0
const SOUTH_EDGE := 146.0
const SKIRT := -4.0
const COLUMNS := 120
const ROWS := 129

static func build(parent: Node3D) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 18900414
	_slope(parent, random)
	for i in LOT_X.size():
		var cottage := COTTAGES[i % 2].instantiate() as Node3D
		cottage.position = Vector3(LOT_X[i], LOT_Y[i] - 0.05, LOT_Z[i])
		cottage.rotation.y = random.randf_range(-0.20, 0.20)
		parent.add_child(cottage)
		FACADE_FINISHES.finish_hillside(cottage)
	_foothill_cover(parent, random)
	build_ridge(parent, 177.0, 44.0, false, true)
	build_ridge(parent, -164.0, 43.0, false, true)
	build_ridge(parent, 153.0, 31.0, true, true)
	build_ridge(parent, -156.0, 41.0, true, true)

static func _foothill_cover(parent: Node3D, random: RandomNumberGenerator) -> void:
	var trees: Array[Transform3D] = []
	for i in 1550:
		var x := random.randf_range(-111.0, 111.0)
		var z := random.randf_range(-102.0, 128.0)
		if _grade(x, z) < 1.4 or absf(x - L.CREEK_X) < 6.0 or _near_lot(x, z):
			continue
		var timberline := sin(x * 0.14 + z * 0.081) * 0.6 + sin(x * 0.071 - z * 0.22) * 0.4
		if timberline < -0.37:
			continue
		var size := random.randf_range(0.38, 1.40)
		var tree_height := size * random.randf_range(0.84, 1.23)
		var yaw := Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3(size, tree_height, size))
		trees.append(Transform3D(yaw, Vector3(x, mesh_grade(x, z) - 0.23, z)))
	var spruce := SPRUCE.instantiate() as Node3D
	var meshes := spruce.find_children("*", "MeshInstance3D", true, false)
	if spruce is MeshInstance3D:
		meshes.push_front(spruce)
	for part: MeshInstance3D in meshes:
		var part_transform := part.transform
		var ancestor := part.get_parent() as Node3D
		while ancestor != null:
			part_transform = ancestor.transform * part_transform
			ancestor = ancestor.get_parent() as Node3D
		var batch := _cover_batch(parent, "FoothillSpruce", part.mesh, trees.size())
		for i in trees.size():
			batch.set_instance_transform(i, trees[i] * part_transform)
	spruce.free()
	var outcrop := SphereMesh.new()
	outcrop.radial_segments = 7
	outcrop.rings = 2
	outcrop.material = _slope_material()
	var rocks := _cover_batch(parent, "GraniteOutcrops", outcrop, 34)
	for i in rocks.instance_count:
		var x := random.randf_range(-90.0, 85.0)
		var z := random.randf_range(50.0, 91.0)
		if _near_lot(x, z) or absf(x - L.CREEK_X) < 7.0:
			z += 14.0
		var size := random.randf_range(0.85, 2.9)
		var pitch := Basis.from_euler(Vector3(random.randf_range(-0.24, 0.24), random.randf() * TAU, 0.15))
		var center := Vector3(x, mesh_grade(x, z) - size * 0.17, z)
		rocks.set_instance_transform(i, Transform3D(pitch.scaled(Vector3(1.42, 0.55, 1.0) * size), center))

static func _cover_batch(parent: Node3D, label: String, mesh: Mesh, count: int) -> MultiMesh:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = count
	var instance := MultiMeshInstance3D.new()
	instance.name = label
	instance.multimesh = batch
	parent.add_child(instance, true)
	return batch

static func mesh_grade(x: float, z: float) -> float:
	# Interpolate the same triangles as _slope, not the unsampled height function.
	var gx := floorf(x / GRID) * GRID
	var gz := floorf(z / GRID) * GRID
	var u := (x - gx) / GRID
	var v := (z - gz) / GRID
	var b := _grade(gx + GRID, gz)
	var c := _grade(gx, gz + GRID)
	if u + v <= 1.0:
		return _grade(gx, gz) * (1.0 - u - v) + b * u + c * v
	return _grade(gx + GRID, gz + GRID) * (u + v - 1.0) + b * (1.0 - v) + c * (1.0 - u)

static func _near_lot(x: float, z: float) -> bool:
	if absf(x - L.CHAPEL_ORIGIN.x) < 9.0 and z > L.CHAPEL_PATH_START_Z - 1.0 \
			and z < L.CHAPEL_ORIGIN.z + 8.0:
		return true
	for i in LOT_X.size():
		if absf(x - LOT_X[i]) < 6.4 and absf(z - LOT_Z[i]) < 5.5:
			return true
	return false

static func _grade(x: float, z: float) -> float:
	var south := maxf(0.0, z - 46.0 + sin(x * 0.13) * 2.0)
	var north := maxf(0.0, -z - 31.0 + sin(x * 0.13 + 1.0) * 2.8)
	var west := maxf(0.0, -x - 48.0 + sin(z * 0.14) * 1.1)
	var east := maxf(0.0, x - 59.0 + sin(z * 0.12 + 2.0) * 1.4)
	var rise := maxf(maxf(south, north), maxf(west, east))
	var contour := 0.46 + 0.09 * sin(x * 0.066 + z * 0.053)
	var height := minf(48.0, rise * contour)
	height += smoothstep(0.0, 16.0, rise) * (2.4 * sin(x * 0.23 + z * 0.13) + 1.9 * cos(z * 0.19 - x * 0.17))
	for i in LOT_X.size():
		var radius := maxf(absf(x - LOT_X[i]) / 7.0, absf(z - LOT_Z[i]) / 6.0)
		height = lerpf(LOT_Y[i], height, smoothstep(0.76, 1.45, radius))
	var grade := clampf(inverse_lerp(L.CHAPEL_PATH_START_Z, L.CHAPEL_PATH_END_Z, z), 0.0, 1.0)
	var lot := 1.0 - smoothstep(5.2, 10.8, absf(x - L.CHAPEL_ORIGIN.x)) if z >= L.CHAPEL_PATH_END_Z else \
		1.0 - smoothstep(1.4, 7.2, absf(x - L.CHAPEL_ORIGIN.x))
	lot *= 1.0 - smoothstep(L.CHAPEL_ORIGIN.z + 6.0, L.CHAPEL_ORIGIN.z + 11.0, z)
	height = maxf(height, (L.CHAPEL_ORIGIN.y - 0.13) * grade * lot)
	var creek := smoothstep(3.7, 14.0, absf(x - L.CREEK_X))
	var rail := smoothstep(2.2, 13.0, absf(z - preload("res://scripts/town/black_creek_rail_layout.gd").MAIN_LINE_Z))
	return lerpf(-0.54, height * rail - 0.065, creek)


static func _slope(parent: Node3D, random: RandomNumberGenerator) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	for iz in ROWS:
		for ix in COLUMNS:
			var x := -120.0 + ix * GRID
			var z := NORTH_EDGE + iz * GRID
			var a := Vector3(x, _grade(x, z), z)
			var b := Vector3(x + GRID, _grade(x + GRID, z), z)
			var c := Vector3(x, _grade(x, z + GRID), z + GRID)
			var d := Vector3(x + GRID, _grade(x + GRID, z + GRID), z + GRID)
			_triangle(surface, a, b, c, random.randf())
			_triangle(surface, b, d, c, random.randf())
	_skirt(surface)
	_finish(parent, "GraniteThawTerraces", surface, _slope_material())

## The old grid stopped dead at its outline; from any aerial camera the open
## underside showed as a pale slot beside the chapel terrace. Three borders are
## unshared (the north edge meets the valley floor), so each gets a wall down
## below the floor plane, closed at the lip.
static func _skirt(surface: SurfaceTool) -> void:
	var west := -120.0
	var east := -120.0 + COLUMNS * GRID
	var south := SOUTH_EDGE
	for ix in COLUMNS:
		var x0 := west + ix * GRID
		var x1 := x0 + GRID
		_wall(surface, Vector3(x1, _grade(x1, NORTH_EDGE), NORTH_EDGE), Vector3(x0, _grade(x0, NORTH_EDGE), NORTH_EDGE),
			Vector3(0, 0, -1))
		_wall(surface, Vector3(x0, _grade(x0, south), south), Vector3(x1, _grade(x1, south), south),
			Vector3(0, 0, 1))
	for iz in ROWS:
		var z0 := NORTH_EDGE + iz * GRID
		var z1 := z0 + GRID
		_wall(surface, Vector3(west, _grade(west, z0), z0), Vector3(west, _grade(west, z1), z1),
			Vector3(-1, 0, 0))
		_wall(surface, Vector3(east, _grade(east, z1), z1), Vector3(east, _grade(east, z0), z0),
			Vector3(1, 0, 0))

static func _wall(surface: SurfaceTool, a: Vector3, b: Vector3, _outward: Vector3) -> void:
	var a_low := Vector3(a.x, SKIRT, a.z)
	var b_low := Vector3(b.x, SKIRT, b.z)
	var rock := Color("554b3e")
	var front_verts := [a_low, b_low, b, a_low, b, a]
	var back_verts := [a_low, b, b_low, a_low, a, b]
	for tris in [front_verts, back_verts]:
		surface.set_color(rock)
		for p: Vector3 in tris:
			surface.set_uv(Vector2(p.x + p.z, p.y) * 0.2)
			surface.add_vertex(p)

static func _slope_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://materials/shaders/black_creek_ground.gdshader")
	mat.set_shader_parameter("triplanar_slope", true)
	mat.set_shader_parameter("slope_scale", 0.23)
	mat.set_shader_parameter("rock_albedo", load("res://assets/textures/town_v2/stone_albedo.png"))
	mat.set_shader_parameter("dirt_albedo", load("res://assets/textures/town_v2/road_albedo.png"))
	return mat

static func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, variation: float) -> void:
	var cliff := 1.0 - (c - a).cross(b - a).normalized().y
	var base := Color("5e6647").lerp(Color("8d8272"), clampf(cliff * 2.4, 0, 1))
	base = base.lightened(variation * 0.13)
	for p: Vector3 in [a, b, c]:
		surface.set_color(base)
		surface.set_uv(Vector2(p.x + p.y * 0.55, p.z - p.y) * 0.21)
		surface.add_vertex(p)

static func build_ridge(parent: Node3D, distance: float, height: float, flank := false, town_view := false) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var relief := FastNoiseLite.new()
	relief.seed = roundi(distance * 24.0)
	relief.frequency = 0.035
	var width := absf(distance) * 1.7
	var flip := (distance < 0.0) != flank
	for row in 15:
		var near := row / 15.0
		var far := (row + 1) / 15.0
		for i in 120:
			var x := lerpf(-width, width, i / 120.0)
			var end := lerpf(-width, width, (i + 1) / 120.0)
			var a := _ridge_point(x, distance, height, near, relief, flank, town_view)
			var b := _ridge_point(end, distance, height, near, relief, flank, town_view)
			var c := _ridge_point(x, distance, height, far, relief, flank, town_view)
			var d := _ridge_point(end, distance, height, far, relief, flank, town_view)
			if town_view:
				var vertices := [a, c, b, b, c, d] if flip else [a, b, c, b, d, c]
				for vertex: Vector3 in vertices:
					surface.add_vertex(vertex)
			else:
				_ridge_face(surface, a, b, c, height, relief)
				_ridge_face(surface, b, d, c, height, relief)
	var mat: Material
	if town_view:
		var granite := _slope_material()
		granite.set_shader_parameter("ridge_height", height)
		granite.set_shader_parameter("slope_scale", 0.16)
		mat = granite
	else:
		# The boarding room keeps its existing distant view through the window.
		var window_ridge := StandardMaterial3D.new()
		window_ridge.cull_mode = BaseMaterial3D.CULL_DISABLED
		window_ridge.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		window_ridge.vertex_color_use_as_albedo = true
		window_ridge.vertex_color_is_srgb = true
		mat = window_ridge
	_finish(parent, "AlpineDivide", surface, mat)
	var ridge := parent.get_child(-1) as MeshInstance3D
	ridge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func _ridge_point(axis: float, distance: float, height: float, row: float,
		relief: FastNoiseLite, flank: bool, town_view: bool) -> Vector3:
	var mapped := axis * 155.0 / absf(distance)
	var crest := 0.83 + 0.25 * sin(mapped * 0.066 + distance) + 0.12 * sin(mapped * 0.14)
	crest += relief.get_noise_2d(mapped * 1.45, 13.0) * 0.24
	var run := axis + sin(mapped * 0.077) * absf(distance) * 0.055 * (1.0 - row)
	var near_ratio := 0.44 if flank else 0.52
	var forward := distance * lerpf(near_ratio, 1.0, row) + sin(mapped * 0.075) * row * absf(distance) * 0.07
	var fold := relief.get_noise_2d(mapped * 1.8, row * 76.0) * sin(row * PI) * 0.46
	var y := height * (crest * pow(row, 1.12) + fold) - 7.0 * (1.0 - row)
	if town_view:
		var flank_cut := relief.get_noise_2d(mapped * 2.6, 31.0)
		var gullies := relief.get_noise_2d(mapped * 3.2 + 6.0, row * 49.0)
		var escarpment := smoothstep(-0.38, 0.24, (row - 0.53) * 2.8 + flank_cut * 0.55)
		var ledge := smoothstep(-0.21, 0.10, (row - 0.77) * 3.5 + gullies * 0.45)
		var summit := crest * 0.86 + flank_cut * 0.39
		y = height * (summit * pow(row, 1.64) + escarpment * 0.15 + ledge * 0.10 + fold * 0.61)
		y -= 8.0 * (1.0 - row)
		forward += gullies * absf(distance) * 0.036 * sin(row * PI)
	return Vector3(forward, y, run) if flank else Vector3(run, y, forward)

static func _ridge_face(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, height: float,
		relief: FastNoiseLite) -> void:
	var normal := (c - a).cross(b - a).normalized()
	if normal.y < 0.0:
		normal = -normal
	var shadow := normal.dot(Vector3(-0.59, 0.68, -0.44))
	for p: Vector3 in [a, b, c]:
		var grain := relief.get_noise_3d(p.x * 4, p.y * 6, p.z * 4)
		var altitude := p.y / height + grain * 0.12
		var rock := smoothstep(0.28, 0.72, altitude + (1.0 - normal.y) * 0.30)
		var snow := smoothstep(0.59, 0.91, altitude - (1.0 - normal.y) * 0.34)
		var pigment := Color("4a685b").lerp(Color("65717e"), rock).lerp(Color("d8e0e4"), snow)
		pigment *= 0.84 + shadow * 0.22 + grain * 0.14
		# Blue aerial perspective softens the foothills, not the snow on the skyline.
		surface.set_color(pigment.lerp(Color("91afc5"), lerpf(0.37, 0.15, smoothstep(0.05, 0.9, altitude))))
		surface.add_vertex(p)

static func _finish(parent: Node3D, label: String, surface: SurfaceTool, mat: Material) -> void:
	surface.generate_normals()
	var model := MeshInstance3D.new()
	model.name = label
	model.mesh = surface.commit()
	model.material_override = mat
	parent.add_child(model)
