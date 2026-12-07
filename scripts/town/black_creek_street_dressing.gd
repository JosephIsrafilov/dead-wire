extends Node3D
## Street furniture and the valley's near treeline. Coordinates are in the town grid.

const SPRUCE := preload("res://assets/models/town/black_creek_spruce.glb")
const WOOD := preload("res://assets/textures/town_v2/plank_albedo.png")
const NORMAL := preload("res://assets/textures/town_v2/plank_normal.png")
const ROUGH := preload("res://assets/textures/town_v2/plank_roughness.png")
const STONE := preload("res://assets/textures/town_v1/stone_foundation_128.png")
const GRANITE := preload("res://assets/textures/town_v2/stone_albedo.png")
const CLAY := preload("res://assets/textures/town_v2/clay_albedo.png")

const L := preload("res://scripts/town/black_creek_layout.gd")
const HITCH_CENTERS := L.HITCH_CENTERS

var _rng := RandomNumberGenerator.new()
var timber := StandardMaterial3D.new()
var _rock := StandardMaterial3D.new()
var _iron := StandardMaterial3D.new()

func _init() -> void:
	_rng.seed = 18900414
	timber.albedo_texture = WOOD
	timber.albedo_color = Color(0.63, 0.57, 0.48)
	timber.normal_texture = NORMAL
	timber.normal_enabled = true
	timber.normal_scale = 0.72
	timber.roughness_texture = ROUGH
	timber.roughness = 0.94
	_rock.albedo_texture = STONE
	_rock.albedo_color = Color(0.60, 0.59, 0.55)
	_rock.roughness = 1.0
	_iron.albedo_color = Color(0.14, 0.12, 0.1)
	_iron.roughness = 0.88

func build() -> void:
	for lot in [L.SMITHY, L.MARSHAL, L.MERCANTILE, L.BOARDING]:
		var rear := Vector3(0, 0, 3.6 if lot.z > L.AVENUE_Z else -3.4)
		_fence(lot + rear + Vector3(5.4, 0, -2.0), lot + rear + Vector3(5.4, 0, 3.1), 3)
	_fence(Vector3(24.2, 0, 30.0), Vector3(28.0, 0, 27.1), 3)
	_fence(Vector3(14.9, 0, 7.3), Vector3(16.7, 0, 13.3), 3)
	build_deck(self, Vector3(L.CROSSING_X, -0.022, L.AVENUE_Z), Vector3(2.2, 0.064, 10.5), true)
	_bench(L.BOARDING + Vector3(-3.15, 0, -7.65))
	_woodpile(Vector3(-3.7, 0, -5.2))
	var crate := Vector3(11.66, 0.62, -14.35)
	_beam(crate, Vector3(1.18, 0.64, 0.82), timber)
	for y in [-0.19, 0.13]:
		_beam(crate + Vector3(0, y, -0.42), Vector3(1.16, 0.067, 0.04), timber)
	for x in [-0.5, 0.5]:
		_beam(crate + Vector3(x, 0, -0.426), Vector3(0.083, 0.62, 0.04), timber)
	for cluster: Vector2 in [Vector2(-8, 30), Vector2(3.95, 27), Vector2(12, 15.9),
			Vector2(-18, 30), Vector2(27, 30), Vector2(-34, 15), Vector2(37, 31)]:
		_verge(cluster)
	_build_workyards()

func stable_wear() -> PackedVector4Array:
	var patches := PackedVector4Array([Vector4(L.TROUGH.x, L.TROUGH.z, 2.15, 1.09)])
	for p: Vector3 in HITCH_CENTERS:
		patches.append(Vector4(p.x, p.z, 1.61, 0.69))
	return patches


func build_deck(parent: Node3D, center: Vector3, size: Vector3, across: bool = false) -> void:
	var count := maxi(1, roundi((size.z if across else size.x) / 0.26))
	var pitch := (size.z if across else size.x) / count
	var dimensions := Vector3(pitch - 0.009, minf(0.082, size.y), size.x if across else size.z)
	var board := _chamfered_board(dimensions, across)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = board
	batch.instance_count = count
	for i in count:
		var offset := (i + 0.5 - count / 2.0) * pitch
		var p := center + (Vector3(0, 0, offset) if across else Vector3(offset, 0, 0))
		p.y += (size.y - dimensions.y) * 0.5 + _rng.randf_range(-0.003, 0.002)
		var basis_local := Basis(Vector3.UP, PI / 2.0) if across else Basis.IDENTITY
		if across:
			basis_local *= Basis.from_euler(Vector3(0.023 * sin(i * 2.13), 0.0, 0.021 * sin(i * 1.42)))
		batch.set_instance_transform(i, Transform3D(basis_local, p))
		var fade := _rng.randf_range(0.68, 1.0)
		batch.set_instance_color(i, Color(fade, fade * _rng.randf_range(0.92, 1.0), fade * 0.97))
	var visual := MultiMeshInstance3D.new()
	visual.multimesh = batch
	parent.add_child(visual)
	if size.y > 0.1:
		for i in maxi(1, ceili(size.x / 3.0)):
			var x := center.x - size.x * 0.5 + 0.17 + i * 3.0
			_beam(Vector3(x, center.y - 0.032, center.z),
				Vector3(0.19, size.y - 0.07, size.z - 0.05), timber, parent)

func _chamfered_board(size: Vector3, worn: bool) -> Mesh:
	var x := size.x * 0.5
	var y := size.y * 0.5
	var z := size.z * 0.5
	var b := 0.011
	var section := [Vector2(-x, -y), Vector2(x, -y), Vector2(x, y - b),
		Vector2(x - b, y), Vector2(-x + b, y), Vector2(-x, y - b)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in section.size():
		var a: Vector2 = section[i]
		var c: Vector2 = section[(i + 1) % section.size()]
		var edges := [-z, -z + 0.18, z - 0.18, z] if worn else [-z, z]
		for edge in range(edges.size() - 1):
			var left: float = edges[edge]
			var right: float = edges[edge + 1]
			_quad(st, Vector3(a.x, a.y, left), Vector3(a.x, a.y, right),
				Vector3(c.x, c.y, right), Vector3(c.x, c.y, left), z if worn else -1.0)
	for end in [-1, 1]:
		for i in range(1, section.size() - 1):
			var a: Vector2 = section[0]
			var c: Vector2 = section[i if end < 0 else i + 1]
			var d: Vector2 = section[i + 1 if end < 0 else i]
			for q: Vector2 in [a, c, d]:
				_vertex(st, Vector3(q.x, q.y, z * end), Vector2(q.x * 4, q.y * 4), worn)
	st.generate_normals()
	st.generate_tangents()
	var deck_material := timber.duplicate() as StandardMaterial3D
	deck_material.vertex_color_use_as_albedo = true
	st.set_material(deck_material)
	return st.commit()

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, end := -1.0) -> void:
	var width := a.distance_to(d)
	for i in [0, 1, 2, 0, 2, 3]:
		var p: Vector3 = [a, b, c, d][i]
		_vertex(st, p, Vector2(0.0 if i < 2 else width * 3.2, p.z * 0.55), is_equal_approx(absf(p.z), end))

func _vertex(st: SurfaceTool, p: Vector3, uv: Vector2, dirt := false) -> void:
	st.set_smooth_group(-1)
	st.set_uv(uv)
	st.set_color(Color(0.51, 0.40, 0.31) if dirt else Color.WHITE)
	st.add_vertex(p)

func build_creek_banks(parent: Node3D) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 1849
	var mud := StandardMaterial3D.new()
	mud.albedo_texture = GRANITE
	mud.vertex_color_use_as_albedo = true
	mud.roughness = 0.92
	for side in [-1.0, 1.0]:
		_build_bank_shelf(parent, side, mud)
	var boulder := SphereMesh.new()
	boulder.radial_segments = 7
	boulder.rings = 2
	var stone := mud.duplicate() as StandardMaterial3D
	stone.uv1_triplanar = true
	stone.uv1_scale = Vector3.ONE * 1.6
	boulder.material = stone
	var stones := _bank_batch(parent, "RiparianGranite", boulder, 320)
	for i in stones.instance_count:
		var side := -1.0 if i < stones.instance_count / 2.0 else 1.0
		var z := -67.0 + (i % 160) * 0.98 + random.randf_range(-0.55, 0.55)
		var x := _bank_edge(side, z) + side * random.randf_range(-0.36, 0.91)
		var size := lerpf(0.14, 1.22, pow(random.randf(), 1.63))
		if absf(z - L.AVENUE_Z) < 4.4:
			size *= 0.43
		var rot := Basis.from_euler(Vector3(random.randf_range(-0.25, 0.25), random.randf() * TAU, 0.13))
		var scale := Vector3(size, size * random.randf_range(0.42, 0.74), size * random.randf_range(0.64, 1.48))
		stones.set_instance_transform(i, Transform3D(rot.scaled_local(scale), Vector3(x, -0.12, z)))
		stones.set_instance_color(i, Color("777267").lerp(Color("b5aa90"), random.randf()))
	var reeds := _bank_batch(parent, "DryCreekReeds", _reed_clump(random), 46)
	for i in reeds.instance_count:
		var side := -1.0 if i % 2 == 0 else 1.0
		var z := random.randf_range(-63.0, 88.0)
		if absf(z - L.AVENUE_Z) < 4.8:
			z += 9.6
		var root := Vector3(_bank_edge(side, z) + side * random.randf_range(0.28, 0.77), -0.08, z)
		var rot := Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3.ONE * random.randf_range(0.56, 1.35))
		reeds.set_instance_transform(i, Transform3D(rot, root))
		reeds.set_instance_color(i, Color("9a8057").lerp(Color("c0a774"), random.randf()))
	var branch := CylinderMesh.new()
	branch.radial_segments = 5
	branch.rings = 0
	branch.top_radius = 0.044
	branch.bottom_radius = 0.085
	branch.height = 1.0
	branch.material = timber
	var snags := _bank_batch(parent, "CreekDriftwood", branch, 12)
	for i in snags.instance_count:
		var side := -1.0 if i % 4 < 2 else 1.0
		var z := -15.0 + floorf(i / 2.0) * 10.3 + (i % 2) * 0.20
		var p := Vector3(_bank_edge(side, z) + side * (0.39 + (i % 2) * 0.32), -0.02, z)
		var rot := Basis.from_euler(Vector3(1.36, 0.47 * sin(i * 2.17), 0.32 * cos(i)))
		snags.set_instance_transform(i, Transform3D(rot.scaled_local(Vector3(0.7, 1.50 - (i % 2) * 0.74, 0.7)), p))
		snags.set_instance_color(i, Color(0.63, 0.54, 0.44))

func _bank_edge(side: float, z: float) -> float:
	var ripple := 0.41 * sin(z * 0.39 + side * 1.5) + 0.25 * sin(z * 0.93 - side * 0.7)
	return L.CREEK_X + side * (3.24 + ripple)

func _build_bank_shelf(parent: Node3D, side: float, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 160:
		var z := -68.0 + i
		var a := _bank_profile(side, z)
		var b := _bank_profile(side, z + 1.0)
		for band in 3:
			var vertices := [a[band], a[band + 1], b[band], a[band + 1], b[band + 1], b[band]]
			for k in ([0, 1, 2, 3, 4, 5] if side < 0.0 else [0, 2, 1, 3, 5, 4]):
				var p: Vector3 = vertices[k]
				var dry := smoothstep(-0.17, 0.01, p.y)
				var tint := Color("62594b").lerp(Color("9c8869"), dry)
				tint *= 0.90 + 0.10 * sin(p.z * 0.58 + p.x * 3.2)
				st.set_color(tint)
				st.set_uv(Vector2(p.x, p.z) * 0.46)
				st.add_vertex(p)
	st.generate_normals()
	st.set_material(mat)
	var shelf := MeshInstance3D.new()
	shelf.name = "BankWest" if side < 0.0 else "BankEast"
	shelf.mesh = st.commit()
	parent.add_child(shelf)

func _bank_profile(side: float, z: float) -> PackedVector3Array:
	var edge := _bank_edge(side, z)
	var rim := L.CREEK_X + side * (4.68 + 0.15 * sin(z * 0.32))
	return PackedVector3Array([Vector3(rim, -0.018, z), Vector3(lerpf(rim, edge, 0.44), 0.012, z),
		Vector3(edge, -0.094, z), Vector3(edge - side * 0.47, -0.27, z)])

func _bank_batch(parent: Node3D, label: String, mesh: Mesh, count: int) -> MultiMesh:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = mesh
	batch.instance_count = count
	var instance := MultiMeshInstance3D.new()
	instance.name = label
	instance.multimesh = batch
	parent.add_child(instance)
	return batch

func _reed_clump(random: RandomNumberGenerator) -> Mesh:
	var straw := StandardMaterial3D.new()
	straw.vertex_color_use_as_albedo = true
	straw.cull_mode = BaseMaterial3D.CULL_DISABLED
	straw.roughness = 1.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 16:
		var angle := random.randf() * TAU
		var across := Vector3(cos(angle), 0, sin(angle))
		var root := across * random.randf_range(0.0, 0.24)
		var tip := root + Vector3.UP * random.randf_range(0.28, 0.72) + across * (0.10 + i * 0.014)
		for point: Vector3 in [root + across * 0.016, root - across * 0.016, tip]:
			st.add_vertex(point)
	st.generate_normals()
	st.set_material(straw)
	return st.commit()

func _grove(center: Vector3) -> void:
	var ground := Vector3(center.x, 0, center.z)
	_rock_at(ground - Vector3(0, 0.64, 0), Vector3(center.y * 1.55, 2.5, 7.8))
	var prototype := SPRUCE.instantiate()
	var meshes := prototype.find_children("*", "MeshInstance3D", true, false)
	if prototype is MeshInstance3D:
		meshes.push_front(prototype)
	var trees: Array[Transform3D] = []
	var colors: Array[Color] = []
	for i in 17:
		var angle := _rng.randf_range(0, TAU)
		var r := sqrt(_rng.randf())
		var p := ground + Vector3(cos(angle) * center.y * r, -0.12, sin(angle) * center.y * 0.56 * r)
		var s := _rng.randf_range(0.55, 1.5)
		var basis_local := Basis(Vector3.UP, _rng.randf_range(0, TAU))
		trees.append(Transform3D(basis_local.scaled(Vector3(s, s * _rng.randf_range(0.9, 1.2), s)), p))
		colors.append(Color(0.72, 0.82, 0.70).lerp(Color(1.0, 1.0, 0.91), _rng.randf()))
	for source: MeshInstance3D in meshes:
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		batch.mesh = source.mesh
		batch.instance_count = trees.size()
		var part := source.transform
		var ancestor := source.get_parent() as Node3D
		while ancestor != null:
			part = ancestor.transform * part
			ancestor = ancestor.get_parent() as Node3D
		for i in trees.size():
			batch.set_instance_transform(i, trees[i] * part)
			batch.set_instance_color(i, colors[i])
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = batch
		add_child(inst)
	prototype.free()
	for i in 7:
		var p := ground + Vector3(_rng.randf_range(-center.y, center.y), 0, _rng.randf_range(5, 8))
		_rock_at(p, Vector3(1.6, 0.95, 1.4) * _rng.randf_range(0.35, 1.3))

func _fence(start: Vector3, end: Vector3, bays: int) -> void:
	for i in range(bays + 1):
		var here := start.lerp(end, float(i) / bays)
		_beam(here + Vector3.UP * 0.53, Vector3(0.16, 1.08, 0.17), timber)
		if i == bays:
			break
		var there := start.lerp(end, float(i + 1) / bays)
		for y in [0.35, 0.75]:
			rail(here + Vector3.UP * y, there + Vector3.UP * (y + _rng.randf_range(-0.1, 0.1)))

func rail(start: Vector3, end: Vector3, thickness: float = 0.11) -> MeshInstance3D:
	var rail_mesh := _beam((start + end) * 0.5, Vector3(thickness, thickness, start.distance_to(end)), timber)
	rail_mesh.look_at(end)
	return rail_mesh

func _bench(p: Vector3) -> void:
	for x in [-0.72, 0.72]:
		for z in [-0.19, 0.17]:
			_beam(p + Vector3(x, 0.25, z), Vector3(0.11, 0.5, 0.12), timber)
		_beam(p + Vector3(x, 0.68, 0.20), Vector3(0.075, 0.67, 0.08), timber)
	for z in [-0.18, -0.035, 0.11]:
		_beam(p + Vector3(0, 0.48, z), Vector3(1.87, 0.071, 0.132), timber)
	for y in [0.73, 0.90]:
		_beam(p + Vector3(0, y, 0.16), Vector3(1.83, 0.13, 0.058), timber)
	for x in [-0.72, 0.72]:
		_beam(p + Vector3(x, 0.9, 0.125), Vector3(0.03, 0.03, 0.02), _iron)

func _woodpile(p: Vector3) -> void:
	var cut := timber.duplicate() as StandardMaterial3D
	cut.albedo_color = Color(0.88, 0.69, 0.44)
	for row in 4:
		for i in range(7 - row):
			var log_mesh := CylinderMesh.new()
			log_mesh.height = _rng.randf_range(0.54, 0.78)
			log_mesh.top_radius = _rng.randf_range(0.055, 0.088)
			log_mesh.bottom_radius = log_mesh.top_radius * 0.94
			log_mesh.radial_segments = 5
			log_mesh.rings = 0
			var instance := MeshInstance3D.new()
			instance.mesh = log_mesh
			instance.material_override = cut if i % 3 == 0 else timber
			instance.position = p + Vector3((i + row * 0.5) * 0.15, 0.09 + row * 0.123, 0)
			instance.rotation = Vector3(PI * 0.5, _rng.randf_range(-0.12, 0.12), i * 0.47)
			add_child(instance)

func _verge(p: Vector2) -> void:
	var grass := StandardMaterial3D.new()
	grass.albedo_color = Color(0.43, 0.36, 0.21)
	grass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Baked around the tuft's own origin, then placed by node position, so the
	# tuft can lean on the wind without its root sliding across the verge.
	for i in 42:
		var v := Vector3(_rng.randf_range(-0.42, 0.42), 0, _rng.randf_range(-0.25, 0.25))
		var across := Vector3.FORWARD.rotated(Vector3.UP, _rng.randf_range(0, TAU)) * 0.013
		st.add_vertex(v + across)
		st.add_vertex(v - across)
		st.add_vertex(v + Vector3.UP * _rng.randf_range(0.07, 0.28) + across * 5.0)
	st.generate_normals()
	st.set_material(grass)
	var blades := MeshInstance3D.new()
	blades.mesh = st.commit()
	blades.position = Vector3(p.x, 0.0, p.y)
	# StreetLife bends every tuft on the shared gust; the group is the contract.
	blades.add_to_group(&"town_sway_grass")
	add_child(blades)
	for i in 4:
		var point := Vector3(p.x + _rng.randf_range(-0.6, 0.6), 0.025, p.y + _rng.randf_range(-0.3, 0.3))
		_rock_at(point, Vector3(0.14, 0.12, 0.10) * _rng.randf_range(0.75, 1.6))

func _rock_at(p: Vector3, size: Vector3) -> MeshInstance3D:
	var stone := SphereMesh.new()
	stone.radial_segments = 7
	stone.rings = 2
	stone.height = 1.0
	stone.radius = 0.5
	var instance := MeshInstance3D.new()
	instance.mesh = stone
	instance.material_override = _rock
	instance.position = p
	instance.scale = size
	instance.rotation.y = _rng.randf_range(0, TAU)
	add_child(instance)
	return instance

func _beam(p: Vector3, size: Vector3, mat: Material, parent: Node3D = null) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = p
	instance.material_override = mat
	(parent if parent != null else self).add_child(instance)
	return instance


func _build_workyards() -> void:
	var wood: Array[Transform3D] = []
	var barrels: Array[Transform3D] = []
	var sacks: Array[Transform3D] = []
	var ropes: Array[Transform3D] = []
	var random := RandomNumberGenerator.new()
	random.seed = 189003
	# Close off the service yard behind the boardwalk, not the street-facing doors.
	var back := Vector3(20.4, 0, 6.25)
	_fence_bays(wood, Vector3(18.7, 0, 11.15), Vector3(22.9, 0, 11.15), 2)
	_block(wood, Vector3(21.85, 0.72, 11.22), Vector3(1.92, 0.11, 0.12), Vector3(0, 0, -0.40))
	for x in [-1.30, 1.30]:
		for z in [-0.81, 0.81]:
			var h: float = 1.93 - z * 0.22
			_block(wood, back + Vector3(x, h * 0.5, z), Vector3(0.15, h, 0.16))
		_block(wood, back + Vector3(x, 1.70, 0.64), Vector3(0.10, 0.73, 0.10), Vector3(-0.58, 0, 0))
	for i in 12:
		_block(wood, back + Vector3((i - 5.5) * 0.25, 2.02, 0),
			Vector3(0.247, 0.075, 2.19), Vector3(0.203, 0, (i % 3 - 1) * 0.015))
	_log_stack(back + Vector3(0, 0, -0.12), random)
	_issued_crate(wood, Vector3(19.45, 0, 8.68), Vector3(0.77, 0.60, 0.58), -0.14)
	_issued_crate(wood, Vector3(19.44, 0.60, 8.67), Vector3(0.62, 0.39, 0.50), 0.13)
	_block(barrels, Vector3(20.65, 0, 9.15), Vector3.ONE * 0.89)
	_block(barrels, Vector3(21.54, 0, 8.58), Vector3.ONE * 0.77)

	# Split rails and a returned corner make a working pen while leaving the
	# bridge approach and west bank walk unoccupied.
	_fence_bays(wood, Vector3(L.CREEK_X - 18.95, 0, 6.1), Vector3(L.CREEK_X - 10.25, 0, 6.1), 4, false)
	_fence_bays(wood, Vector3(L.CREEK_X - 10.25, 0, 6.1), Vector3(L.CREEK_X - 10.25, 0, 16.7), 5, false)
	_fence_bays(wood, Vector3(L.CREEK_X - 10.25, 0, 16.7), Vector3(L.CREEK_X - 13.70, 0, 16.7), 2)
	_fence_bays(wood, Vector3(L.CREEK_X - 16.30, 0, 16.7), Vector3(L.CREEK_X - 18.95, 0, 16.7), 1, false)
	_fence_bays(wood, Vector3(L.CREEK_X - 18.95, 0, 16.7), Vector3(L.CREEK_X - 18.95, 0, 6.1), 5, false)
	var open_gate := Vector3(L.CREEK_X - 16.30, 0, 16.7)
	var gate_end := Vector3(L.CREEK_X - 15.25, 0, 15.18)
	for y in [0.37, 0.72, 1.04]:
		_rail_between(wood, open_gate + Vector3.UP * y, gate_end + Vector3.UP * y, 0.105, 0.10)
	_rail_between(wood, open_gate + Vector3.UP * 0.39, gate_end + Vector3.UP * 1.07, 0.079, 0.084)
	_block(wood, gate_end + Vector3.UP * 0.71, Vector3(0.09, 0.79, 0.10))
	var wheel := Transform3D(Basis.from_euler(Vector3(1.31, -0.30, 0.12)), Vector3(L.CREEK_X - 12.60, 0.63, 17.02))
	var tire := _ring(0.572, 0.627, _iron)
	var rim := _ring(0.493, 0.578, timber)
	_bank_batch(self, "WagonWheelTire", tire, 1).set_instance_transform(0, wheel)
	_bank_batch(self, "WagonWheelFelloe", rim, 1).set_instance_transform(0, wheel)
	for i in 10:
		var angle := TAU * i / 10.0
		var spoke := Vector3(cos(angle), 0, sin(angle))
		_rail_between(wood, wheel * (spoke * 0.056), wheel * (spoke * 0.51), 0.058, 0.064)
	_rail_between(wood, wheel * Vector3.DOWN * 0.11, wheel * Vector3.UP * 0.10, 0.20, 0.20)
	_tie_stack(wood, Vector3(L.CREEK_X - 13.15, 0, 12.35), 0.22, 4)
	_tie_stack(wood, Vector3(10.6, 0, -3.76), 0.10, 3)
	_tie_stack(wood, Vector3(25.15, 0, -23.25), -0.42, 3)

	# Support the boardwalk's visible fascia without adding a second tread body.
	for x in [24.95, 26.84]:
		for z in [12.83, 15.15]:
			_block(wood, Vector3(x, 0.10, z), Vector3(0.22, 0.24, 0.20))
	_block(wood, Vector3(26.87, 0.177, 14.0), Vector3(0.17, 0.10, 2.59))
	_block(wood, Vector3(25.9, 0.177, 15.22), Vector3(2.10, 0.13, 0.15))

	for i in HITCH_CENTERS.size():
		var p: Vector3 = HITCH_CENTERS[i]
		for side in [-1.1, 1.1]:
			_block(wood, p + Vector3(side, 0.465, 0), Vector3(0.16, 0.96, 0.17))
			_block(wood, p + Vector3(side, 0.95, 0), Vector3(0.18, 0.035, 0.19), Vector3(0.17, 0, 0))
		_block(wood, p + Vector3(0, 0.81, 0), Vector3(2.43, 0.12, 0.145), Vector3(0, 0, 0.022 * sin(i)))
		_block(wood, p + Vector3(0, 0.48, 0), Vector3(2.16, 0.095, 0.105), Vector3(0, 0, -0.028 * cos(i)))
		if i in [0, 2, 3, 5]:
			var angle := Vector3(1.62, 0.28 * cos(i), 0.24)
			_block(ropes, p + Vector3(0.68, 0.71, -0.103), Vector3(0.57, 0.64, 0.97), angle)
			_block(ropes, p + Vector3(0.65, 0.678, -0.090), Vector3(0.62, 0.75, 0.89), angle)
		if i in [0, 5]:
			_block(sacks, p + Vector3(-0.72, 0.19, -0.12), Vector3(0.49, 0.39, 0.37), Vector3(0, 0.27, -0.18))

	# Stock is pushed against the front walls, well outside the door center lines.
	for point: Vector3 in [L.SALOON + Vector3(-4.9, 0.3, -8.16), L.SALOON + Vector3(-4.12, 0.3, -7.91),
			L.MERCANTILE + Vector3(4.06, 0.3, -7.05), L.MERCANTILE + Vector3(2.97, 0.3, -7.04)]:
		_block(barrels, point, Vector3.ONE * random.randf_range(0.77, 1.0))
	_issued_crate(wood, L.SALOON + Vector3(4.75, 0.3, -8.06), Vector3(0.78, 0.53, 0.53), 0.08)
	_issued_crate(wood, L.MERCANTILE + Vector3(-4.58, 0.3, -7.04), Vector3(0.76, 0.52, 0.62), -0.08)
	_block(sacks, L.SALOON + Vector3(5.34, 0.48, -7.97), Vector3(0.58, 0.36, 0.45), Vector3(0, -0.43, 0.06))
	_block(sacks, L.MERCANTILE + Vector3(-4.52, 0.99, -7.04), Vector3(0.52, 0.35, 0.41), Vector3(0, 0.34, -0.07))

	_batch_props("WorkyardTimbers", _chamfered_board(Vector3.ONE, false), wood, random)
	_batch_props("OakStaveBarrels", _coopered_vessel(false), barrels, random)
	_batch_props("WeatheredSacks", _sack_mesh(), sacks, random)
	_batch_props("HitchRopeCoils", _ring(0.145, 0.181, _rough_color("9c784a")), ropes, random)
	_dress_well_and_corral(random)
	_build_ochre_outfall()


func _block(parts: Array[Transform3D], at: Vector3, size: Vector3, angle := Vector3.ZERO) -> void:
	parts.append(Transform3D(Basis.from_euler(angle).scaled_local(size), at))


func _rail_between(parts: Array[Transform3D], a: Vector3, b: Vector3, width: float, height: float) -> void:
	var axis := (b - a).normalized()
	var up := Vector3.RIGHT if absf(axis.y) > 0.98 else Vector3.UP
	parts.append(Transform3D(Basis.looking_at(axis, up).scaled_local(Vector3(width, height, a.distance_to(b))),
		(a + b) * 0.5))


func _fence_bays(parts: Array[Transform3D], start: Vector3, end: Vector3, bays: int,
		end_post: bool = true) -> void:
	for i in range(bays + 1 if end_post else bays):
		var at := start.lerp(end, float(i) / bays)
		var h := 1.21 + 0.10 * sin(at.x * 4.3 + at.z)
		_block(parts, at + Vector3.UP * (h * 0.5 - 0.03), Vector3(0.179, h, 0.16),
			Vector3(0.042 * sin(at.z), at.x * 0.27, 0.037 * cos(at.x)))
		if i == bays:
			break
		var next := start.lerp(end, float(i + 1) / bays)
		for y in [0.37, 0.72, 1.04]:
			var lift := 0.058 * sin(next.x * 1.52 + next.z * 2.32 + y)
			_rail_between(parts, at + Vector3.UP * y, next + Vector3.UP * (y + lift), 0.12, 0.11)


func _issued_crate(parts: Array[Transform3D], p: Vector3, size: Vector3, yaw: float) -> void:
	var rot := Basis(Vector3.UP, yaw)
	parts.append(Transform3D(rot.scaled_local(size), p + Vector3.UP * size.y * 0.5))
	for side in [-1, 1]:
		for x in [-0.39, 0.39]:
			var batten := Vector3(size.x * x, size.y * 0.5, side * (size.z * 0.5 + 0.012))
			parts.append(Transform3D(rot.scaled_local(Vector3(0.105, size.y + 0.017, 0.046)), p + rot * batten))


func _tie_stack(parts: Array[Transform3D], p: Vector3, angle: float, rows: int) -> void:
	for row in rows:
		for i in range(4 - (row >> 1)):
			var yaw := angle + (PI / 2.0 if row % 2 else 0.0)
			var off := Vector3((i - 1.5 + 0.25 * row) * 0.27, 0.083 + 0.164 * row, 0.11 * sin(i * 8.51 + row))
			_block(parts, p + off.rotated(Vector3.UP, yaw), Vector3(0.23, 0.164, 1.98 + 0.19 * sin(i + row)),
				Vector3(0, yaw + 0.04 * cos(i + row), 0))


func _log_stack(p: Vector3, random: RandomNumberGenerator) -> void:
	var pieces: Array[Transform3D] = []
	var log_mesh := CylinderMesh.new()
	log_mesh.radial_segments = 6
	log_mesh.rings = 0
	log_mesh.top_radius = 0.47
	log_mesh.bottom_radius = 0.53
	log_mesh.height = 1.0
	log_mesh.material = timber
	for row in 6:
		for i in range(11 - row):
			_block(pieces, p + Vector3((i - 5 + row * 0.5) * 0.193, 0.103 + row * 0.161, 0.07 * cos(i + row)),
				Vector3(0.19, random.randf_range(0.70, 0.94), 0.206), Vector3(PI / 2.0, 0.09 * sin(i), i))
	_batch_props("SplitFirewood", log_mesh, pieces, random)


func _batch_props(label: String, mesh: Mesh, items: Array[Transform3D], random: RandomNumberGenerator) -> void:
	var batch := _bank_batch(self, label, mesh, items.size())
	for i in items.size():
		batch.set_instance_transform(i, items[i])
		var shade := random.randf_range(0.64, 1.0)
		batch.set_instance_color(i, Color(shade, shade * 0.96, shade * 0.92))


func _rough_color(html: String) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(html)
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.96
	return mat


func _ring(inner: float, outer: float, mat: Material) -> TorusMesh:
	var ring := TorusMesh.new()
	ring.inner_radius = inner
	ring.outer_radius = outer
	ring.rings = 16
	ring.ring_segments = 6
	ring.material = mat
	return ring


func _sack_mesh() -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.height = 1.0
	mesh.radius = 0.5
	mesh.radial_segments = 8
	mesh.rings = 4
	var cloth := _rough_color("aa936d")
	cloth.albedo_texture = CLAY
	mesh.material = cloth
	return mesh


func _coopered_vessel(bucket: bool) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := [Vector2(0.30, 0.012), Vector2(0.362, 0.38), Vector2(0.306, 0.76)]
	if bucket:
		rows = [Vector2(0.132, 0.015), Vector2(0.156, 0.134), Vector2(0.180, 0.307),
			Vector2(0.151, 0.307), Vector2(0.124, 0.040)]
	for layer in range(rows.size() - 1):
		var low: Vector2 = rows[layer]
		var high: Vector2 = rows[layer + 1]
		for i in 12:
			var a := Vector3(cos(TAU * i / 12.0), 0, sin(TAU * i / 12.0))
			var b := Vector3(cos(TAU * (i + 1) / 12.0), 0, sin(TAU * (i + 1) / 12.0))
			var tint := Color(0.80, 0.74, 0.64).lerp(Color.WHITE, 0.5 + 0.5 * sin(i * 3.7))
			var verts := [a * low.x + Vector3.UP * low.y, b * low.x + Vector3.UP * low.y,
				b * high.x + Vector3.UP * high.y, a * high.x + Vector3.UP * high.y]
			for j in [0, 1, 2, 0, 2, 3]:
				st.set_smooth_group(-1)
				st.set_color(tint)
				st.set_uv(Vector2((i + j / 4.0) * 0.12, verts[j].y * 0.82))
				st.add_vertex(verts[j])
	st.generate_normals()
	st.generate_tangents()
	var oak := timber.duplicate() as StandardMaterial3D
	oak.albedo_color = Color(0.83, 0.68, 0.51)
	oak.vertex_color_use_as_albedo = true
	oak.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(oak)
	var mesh := st.commit()
	var metal := SurfaceTool.new()
	for band: Vector2 in ([Vector2(0.148, 0.065), Vector2(0.183, 0.274)] if bucket else
			[Vector2(0.326, 0.111), Vector2(0.367, 0.388), Vector2(0.328, 0.667)]):
		metal.append_from(_ring(band.x - 0.031, band.x, _iron), 0, Transform3D(Basis.IDENTITY, Vector3.UP * band.y))
	metal.set_material(_iron)
	metal.commit(mesh)
	var lid := CylinderMesh.new()
	lid.top_radius = 0.121 if bucket else 0.298
	lid.bottom_radius = lid.top_radius
	lid.height = 0.026
	lid.radial_segments = 12
	var top := SurfaceTool.new()
	top.append_from(lid, 0, Transform3D(Basis.IDENTITY, Vector3.UP * (0.037 if bucket else 0.741)))
	top.set_material(timber)
	top.commit(mesh)
	return mesh


func _dress_well_and_corral(random: RandomNumberGenerator) -> void:
	var bucket := MeshInstance3D.new()
	bucket.name = "WellDrawBucket"
	bucket.mesh = _coopered_vessel(true)
	bucket.position = L.WELL + Vector3(-1.17, 0, -0.36)
	add_child(bucket)
	var bail := _ring(0.153, 0.174, _iron)
	var handle := MeshInstance3D.new()
	handle.mesh = bail
	handle.rotation.x = 0.74
	handle.position = Vector3(0, 0.285, 0)
	bucket.add_child(handle)
	var grits: Array[Transform3D] = []
	var brush: Array[Transform3D] = []
	for corner: Vector2 in [Vector2(4.11, 16.62), Vector2(6.16, 16.70), Vector2(6.08, 18.54), Vector2(4.29, 18.22)]:
		_block(grits, Vector3(corner.x, 0.024, corner.y), Vector3(0.38, 0.22, 0.29), Vector3(0.31, corner.y, 0))
		_block(brush, Vector3(corner.x + 0.19, 0, corner.y), Vector3.ONE * 0.38, Vector3(0, corner.x, 0))
	for i in 34:
		var x := random.randf_range(L.CREEK_X - 14, L.CREEK_X - 5.2)
		var z := random.randf_range(5.8, 18.25)
		var size := random.randf_range(0.52, 1.20)
		_block(brush, Vector3(x, -0.02, z), Vector3.ONE * size, Vector3(0, random.randf() * TAU, 0))
		if i % 3 == 0:
			_block(grits, Vector3(x + 0.14, 0.02, z), Vector3(0.79, 0.50, 0.56) * size,
				Vector3(0.38, random.randf() * TAU, 0.26))
	var stone := SphereMesh.new()
	stone.radial_segments = 7
	stone.rings = 2
	var stone_mat := _rough_color("857b66")
	stone_mat.albedo_texture = GRANITE
	stone.material = stone_mat
	_batch_props("YardAndWellGranite", stone, grits, random)
	var scrub := _reed_clump(random) as ArrayMesh
	var scrub_mat := scrub.surface_get_material(0) as StandardMaterial3D
	scrub_mat.albedo_color = Color("ae9468")
	_batch_props("YardAndWellDryBrush", scrub, brush, random)


func _build_ochre_outfall() -> void:
	var exit := L.OUTFALL
	var head := L.OUTFALL + Vector3(-3.62, 0.14, -1.48)
	var sides := Vector3(-(exit - head).z, 0, (exit - head).x).normalized()
	var bed := _rough_color("894f2d")
	bed.albedo_texture = GRANITE
	var ochre := _rough_color("82502b")
	ochre.albedo_texture = CLAY
	ochre.roughness = 0.48
	for shape in [[0.0, 0.57, 0.045, bed], [0.0, 0.27, 0.027, ochre],
			[-0.265, 0.092, 0.16, timber], [0.265, 0.092, 0.16, timber]]:
		var offset: Vector3 = sides * shape[0] + Vector3.UP * shape[2] * 0.5
		var channel := _beam((head + exit) * 0.5 + offset,
			Vector3(shape[1], shape[2], exit.distance_to(head)), shape[3])
		channel.name = "YellowBoyOutfall"
		channel.look_at(exit + offset)
