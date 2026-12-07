extends RefCounted

const L := preload("res://scripts/town/black_creek_layout.gd")

const HILLS := preload("res://scripts/town/black_creek_hillside.gd")
const FINISH := preload("res://scripts/town/town_facade_materials.gd")
const HALF_WIDTH := 1.22
const START_Z := L.CHAPEL_PATH_START_Z
const END_Z := L.CHAPEL_PATH_END_Z

static func build(parent: Node3D, chapel: Node3D) -> void:
	# The contact surface and hillside profile share the same linear grade.
	var top := L.CHAPEL_ORIGIN.y - 0.065
	var path := SurfaceTool.new()
	path.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := [Vector2(L.CHAPEL_PATH_START_Z, 0.016), Vector2(L.CHAPEL_PATH_END_Z, top)]
	for row in range(rows.size() - 1):
		var a := Vector3(L.CHAPEL_ORIGIN.x - 1.22, rows[row].y, rows[row].x)
		var b := Vector3(L.CHAPEL_ORIGIN.x + 1.22, rows[row].y, rows[row].x)
		var c := Vector3(L.CHAPEL_ORIGIN.x - 1.22, rows[row + 1].y, rows[row + 1].x)
		var d := Vector3(L.CHAPEL_ORIGIN.x + 1.22, rows[row + 1].y, rows[row + 1].x)
		for point: Vector3 in [a, b, c, b, d, c]:
			path.set_uv(Vector2(point.x, point.z) * 0.6)
			path.add_vertex(point)
	path.generate_normals()
	var mesh := MeshInstance3D.new()
	mesh.name = "ChapelRisingPath"
	mesh.mesh = path.commit()
	mesh.hide()
	parent.add_child(mesh)
	mesh.create_trimesh_collision()
	FootstepSurfaceResolver.tag(mesh.get_child(0), &"stone")
	var finish := Node3D.new()
	finish.name = "ChapelTrailFinish"
	parent.add_child(finish)
	_earth(finish)
	var fence := chapel.find_child("Fence rail*", true, false) as MeshInstance3D
	var wood := fence.get_active_material(0) as StandardMaterial3D
	_timbers(finish, wood)
	_verges(finish)

static func _grade(z: float) -> float:
	return lerpf(0.016, L.CHAPEL_ORIGIN.y - 0.065, inverse_lerp(START_Z, END_Z, z))

static func _ground(x: float, z: float) -> float:
	return maxf(0.0, HILLS.mesh_grade(x, z))

static func _earth(parent: Node3D) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array[PackedVector3Array] = []
	for i in 31:
		var z := lerpf(START_Z - 0.68, END_Z, i / 30.0)
		var width := 2.55 + 0.23 * sin(i * 0.55) + 0.11 * sin(i * 1.23)
		var toe := smoothstep(START_Z - 0.68, START_Z + 0.30, z)
		var row := PackedVector3Array()
		for offset: float in [-width, -1.80, -HALF_WIDTH, -0.56, 0.0, 0.56, HALF_WIDTH, 1.80, width]:
			var x := L.CHAPEL_ORIGIN.x + offset
			var soil := _ground(x, z) - 0.035
			var edge := smoothstep(HALF_WIDTH - 0.12, width, absf(offset))
			var path_y := maxf(0.006, _grade(z) + 0.009 * sin(2.0 * offset + 1.9 * z))
			row.append(Vector3(x, lerpf(soil, path_y, toe * (1.0 - edge)), z))
		rows.append(row)
	for i in range(rows.size() - 1):
		for j in range(rows[i].size() - 1):
			var row := rows[i]
			var next := rows[i + 1]
			for p: Vector3 in [row[j], row[j + 1], next[j], row[j + 1], next[j + 1], next[j]]:
				var shoulder := smoothstep(0.85, 2.35, absf(p.x - L.CHAPEL_ORIGIN.x))
				var shade := Color("c3b096").lerp(Color("857d63"), shoulder)
				surface.set_color(shade * (0.95 + 0.05 * sin(p.x * 3.7 + p.z * 2.1)))
				surface.set_uv(Vector2(p.x, p.z) * 0.58)
				surface.add_vertex(p)
	surface.generate_normals()
	var material := StandardMaterial3D.new()
	material.albedo_texture = preload("res://assets/textures/town_v2/road_albedo.png")
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.95
	_mount(parent, "WornEarthAndShoulders", surface.commit(), material, Transform3D.IDENTITY)

static func _timbers(parent: Node3D, wood: StandardMaterial3D) -> void:
	var tints: Array[StandardMaterial3D] = [wood]
	for factor in [0.88, 1.12]:
		var shade := wood.duplicate() as StandardMaterial3D
		shade.albedo_color = wood.albedo_color * Color(factor, factor, factor)
		tints.append(shade)
	var stock := BoxMesh.new()
	for i in 12:
		var z := START_Z + 0.42 + float(i) * 0.735 + 0.036 * sin(i * 1.7)
		var size := Vector3(2.43 - 0.12 * (0.5 + 0.5 * cos(i * 1.9)), 0.16, 0.19 + 0.03 * sin(i))
		var pose := Basis.from_euler(Vector3(-0.11, 0.026 * sin(i * 2.34), 0.0)).scaled_local(size)
		var at := Vector3(L.CHAPEL_ORIGIN.x + 0.038 * sin(i * 2.1), _grade(z) - 0.041, z)
		_mount(parent, "HalfBuriedSleeper", stock, tints[i % tints.size()], Transform3D(pose, at))
	for side: float in [-1.0, 1.0]:
		var x := L.CHAPEL_ORIGIN.x + side * (HALF_WIDTH + 0.12)
		var previous := Vector3.ZERO
		var start := START_Z + (0.32 if side < 0.0 else 0.51)
		for i in 5:
			var z := lerpf(start, END_Z - 0.47, i * 0.25)
			var foot := Vector3(x + 0.045 * sin(i * 2.7 + side), _grade(z) - 0.058, z)
			var height := 0.78 + 0.05 * cos(i * 2.4 + side)
			var head := foot + Vector3(0.035 * sin(i * 2.3 + side), height, 0.024 * cos(i + side))
			_beam(parent, stock, wood, "SplitPost", foot - Vector3.UP * 0.27, head, Vector2(0.115, 0.138))
			if i > 0:
				_beam(parent, stock, wood, "LowTimberEdging", previous, foot, Vector2(0.14, 0.20))
				var rail := Vector3.UP * 0.62
				_beam(parent, stock, tints[i % 3], "SingleRakeRail", previous + rail, foot + rail, Vector2(0.10, 0.12))
			previous = foot

static func _verges(parent: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 189005
	var stone := SphereMesh.new()
	stone.radial_segments = 7
	stone.rings = 2
	var granite := FINISH.churchyard_bank()
	var grass := SurfaceTool.new()
	grass.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		for i in 8:
			var z := START_Z + (i - 0.2) * 1.25 + rng.randf_range(-0.29, 0.29)
			var center := L.CHAPEL_ORIGIN.x + side * rng.randf_range(1.65, 2.38)
			for j in (3 if i in [0, 2, 6, 7] else 2):
				var x := center + side * j * rng.randf_range(0.20, 0.39)
				var zz := z + rng.randf_range(-0.26, 0.30)
				var size := rng.randf_range(0.44, 0.91) * (1.0 if j == 0 else 0.53)
				var y := _verge_height(x, zz)
				var tilt := Basis.from_euler(Vector3(0.24 * sin(z), rng.randf() * TAU, 0.22 * cos(z)))
				var scale := Vector3(size, size * rng.randf_range(0.46, 0.74), size * rng.randf_range(0.70, 1.22))
				_mount(parent, "GraniteRubble", stone, granite, Transform3D(tilt.scaled_local(scale), Vector3(x, y, zz)))
			for j in 3:
				var x := center + side * rng.randf_range(-0.14, 1.08)
				var zz := z + rng.randf_range(-0.47, 0.48)
				_tuft(grass, Vector3(x, _verge_height(x, zz) - 0.025, zz), rng)
	grass.generate_normals()
	var straw := StandardMaterial3D.new()
	straw.vertex_color_use_as_albedo = true
	straw.cull_mode = BaseMaterial3D.CULL_DISABLED
	straw.roughness = 1.0
	_mount(parent, "DryBunchgrass", grass.commit(), straw, Transform3D.IDENTITY)

static func _verge_height(x: float, z: float) -> float:
	var terrain := _ground(x, z)
	var edge := smoothstep(HALF_WIDTH - 0.12, 2.55, absf(x - L.CHAPEL_ORIGIN.x))
	var toe := smoothstep(START_Z - 0.68, START_Z + 0.30, z)
	return maxf(terrain, lerpf(terrain, _grade(z), toe * (1.0 - edge)))

static func _tuft(surface: SurfaceTool, at: Vector3, rng: RandomNumberGenerator) -> void:
	for i in 9:
		var angle := rng.randf() * TAU
		var outward := Vector3(cos(angle), 0.0, sin(angle))
		var across := Vector3(-outward.z, 0.0, outward.x) * rng.randf_range(0.009, 0.019)
		var base := at + outward * rng.randf_range(0.01, 0.075)
		var tip := base + outward * rng.randf_range(0.07, 0.18) + Vector3.UP * rng.randf_range(0.12, 0.34)
		var gold := Color("92794a").lerp(Color("c2a472"), rng.randf())
		for p: Vector3 in [base - across, base + across, tip]:
			surface.set_color(gold.darkened(0.32) if p != tip else gold)
			surface.add_vertex(p)

static func _beam(parent: Node3D, mesh: BoxMesh, wood: Material, title: String,
		a: Vector3, b: Vector3, section: Vector2) -> void:
	var axis := (b - a).normalized()
	var up := Vector3.RIGHT if absf(axis.y) > 0.9 else Vector3.UP
	var basis := Basis.looking_at(axis, up).scaled_local(Vector3(section.x, section.y, a.distance_to(b)))
	_mount(parent, title, mesh, wood, Transform3D(basis, (a + b) * 0.5))

static func _mount(parent: Node3D, title: String, mesh: Mesh, material: Material, pose: Transform3D) -> void:
	var piece := MeshInstance3D.new()
	piece.name = title
	piece.mesh = mesh
	piece.material_override = material
	piece.transform = pose
	parent.add_child(piece)
