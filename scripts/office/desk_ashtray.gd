class_name DeskAshtray
extends Node3D

## 1890s Victorian cast-brass desk ashtray: receives stubbed roll-ups, emits quench sparks/smoke,
## and stores persistent cigarette butts inside the charred ash bed.

signal stub_requested

const ASHTRAY_GLB := preload("res://assets/models/office_props_v1/desk_ashtray.glb")
const AGED_BRASS_ALBEDO := preload("res://assets/textures/town_v2/surfaces/aged_brass_albedo.png")
const AGED_BRASS_NORMAL := preload("res://assets/textures/town_v2/surfaces/aged_brass_normal.png")
const AGED_BRASS_ROUGH := preload("res://assets/textures/town_v2/surfaces/aged_brass_roughness.png")
const SMOKE_SHADER := preload("res://materials/shaders/rollup_smoke.gdshader")

const SPARK_COUNT := 6
const QUENCH_WISPS := 8
const MAX_BUTTS := 6
const QUENCH_SECONDS := 1.60
const SPARK_SECONDS := 0.45

const BUTT_SLOTS: Array[Array] = [
	[Vector3(-0.004, 0.0134, 0.002), Vector3(0.08, 1.05, 0.04)],
	[Vector3(0.011, 0.0136, -0.006), Vector3(0.06, -0.72, -0.05)],
	[Vector3(-0.002, 0.0138, -0.012), Vector3(0.04, 1.45, 0.04)],
	[Vector3(0.006, 0.0140, 0.011), Vector3(0.07, -2.10, 0.08)],
	[Vector3(-0.014, 0.0142, -0.004), Vector3(0.05, 0.96, -0.06)],
	[Vector3(0.001, 0.0144, 0.002), Vector3(0.09, -1.18, 0.05)],
]

var interactable: Interactable

var _butts_root: Node3D
var _butts: Array[Node3D] = []
var _sparks_root: Node3D
var _sparks: Array[MeshInstance3D] = []
var _spark_vels: Array[Vector3] = []
var _spark_mat: StandardMaterial3D
var _spark_age := SPARK_SECONDS
var _wisps_root: Node3D
var _wisps: Array[MeshInstance3D] = []
var _quench_age := QUENCH_SECONDS
var _quench_light: OmniLight3D
var _quality := 1

func _ready() -> void:
	_build_visual()
	_build_interactable()
	_build_quench_fx()
	_butts_root = Node3D.new()
	_butts_root.name = "SpentButts"
	add_child(_butts_root)

func set_stub_actionable(active: bool) -> void:
	if interactable == null:
		return
	interactable.enabled = active
	interactable.is_actionable = active
	interactable.prompt_text = GameLocale.pick("Потушить самокрутку", "Stub out roll-up")

func get_stub_press_world_position() -> Vector3:
	var slot: Array = BUTT_SLOTS[_butts.size() % BUTT_SLOTS.size()]
	var local_pos: Vector3 = slot[0]
	return to_global(local_pos + Vector3(0.0, 0.002, 0.0))

func play_quench_burst(quality: int) -> void:
	_quality = quality
	_spark_age = 0.0
	_quench_age = 0.0
	_sparks_root.visible = true
	for i in SPARK_COUNT:
		var spark := _sparks[i]
		var ang := float(i) * (TAU / SPARK_COUNT) + 0.35
		spark.position = Vector3(cos(ang) * 0.004, 0.012, sin(ang) * 0.004)
		spark.scale = Vector3.ONE
		spark.visible = true
		_spark_vels[i] = Vector3(cos(ang) * (0.042 + 0.014 * (i % 2)), 0.068 + 0.018 * (i % 3),
			sin(ang) * (0.042 + 0.014 * ((i + 1) % 2)))
	_spark_mat.emission_energy_multiplier = 2.8
	_quench_light.light_energy = 0.38
	_wisps_root.visible = quality > 0

func deposit_butt(paper_len: float) -> void:
	if _butts.size() >= MAX_BUTTS:
		var oldest := _butts.pop_front() as Node3D
		if is_instance_valid(oldest):
			oldest.queue_free()
	var slot: Array = BUTT_SLOTS[_butts.size() % BUTT_SLOTS.size()]
	var stub := _create_spent_butt(paper_len)
	stub.position = slot[0]
	stub.rotation = slot[1]
	_butts_root.add_child(stub)
	_butts.append(stub)

func get_butt_count() -> int:
	return _butts.size()

func clear_butts() -> void:
	for stub in _butts:
		if is_instance_valid(stub):
			stub.queue_free()
	_butts.clear()

func cut_fx() -> void:
	_spark_age = SPARK_SECONDS
	_quench_age = QUENCH_SECONDS
	if _sparks_root != null:
		_sparks_root.hide()
	if _wisps_root != null:
		_wisps_root.hide()
	if _quench_light != null:
		_quench_light.light_energy = 0.0

func _process(delta: float) -> void:
	if _spark_age < SPARK_SECONDS:
		_spark_age = minf(SPARK_SECONDS, _spark_age + delta)
		var t := _spark_age / SPARK_SECONDS
		var active := t < 1.0
		_sparks_root.visible = active
		if active:
			_spark_mat.emission_energy_multiplier = 2.8 * (1.0 - smoothstep(0.15, 1.0, t))
			_quench_light.light_energy = 0.38 * (1.0 - smoothstep(0.0, 0.85, t))
			for i in SPARK_COUNT:
				var s := _sparks[i]
				s.position += _spark_vels[i] * delta
				_spark_vels[i].y -= 0.30 * delta
				s.position.y = maxf(0.010, s.position.y)
				s.scale = Vector3.ONE * maxf(0.15, 1.0 - t * 0.85)
		else:
			_quench_light.light_energy = 0.0
	if _quench_age < QUENCH_SECONDS:
		_quench_age = minf(QUENCH_SECONDS, _quench_age + delta)
		var active := _quality > 0 and _quench_age < QUENCH_SECONDS
		_wisps_root.visible = active
		if active:
			for i in QUENCH_WISPS:
				var wisp := _wisps[i]
				var wt := (_quench_age - i * 0.055) / (1.05 + (i % 3) * 0.12)
				wisp.visible = wt > 0.0 and wt < 1.0
				if not wisp.visible:
					continue
				var turn := wt * TAU * 0.85 + i * 0.62
				wisp.position = Vector3(
					0.008 * sin(turn) + 0.012 * wt,
					0.016 + 0.115 * pow(wt, 0.86),
					0.006 * cos(turn)
				)
				wisp.scale = Vector3.ONE * lerpf(0.55, 1.70, wt)
				var fade := smoothstep(0.0, 0.16, wt) * (1.0 - smoothstep(0.45, 1.0, wt))
				wisp.set_instance_shader_parameter("opacity", fade * 0.16)
				wisp.set_instance_shader_parameter("phase", turn)
				wisp.set_instance_shader_parameter("warmth", 0.65 * (1.0 - wt))
	else:
		_wisps_root.visible = false

func _build_visual() -> void:
	var model := ASHTRAY_GLB.instantiate() as Node3D
	model.name = "Visual"
	add_child(model)

	var brass_mat := StandardMaterial3D.new()
	brass_mat.albedo_texture = AGED_BRASS_ALBEDO
	brass_mat.normal_enabled = true
	brass_mat.normal_texture = AGED_BRASS_NORMAL
	brass_mat.normal_scale = 0.72
	brass_mat.roughness_texture = AGED_BRASS_ROUGH
	brass_mat.roughness = 0.62
	brass_mat.metallic = 0.74
	brass_mat.albedo_color = Color("d8b976")
	brass_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	brass_mat.vertex_color_use_as_albedo = true
	brass_mat.vertex_color_is_srgb = true
	brass_mat.uv1_scale = Vector3(2.2, 2.2, 2.2)

	var ash_mat := StandardMaterial3D.new()
	ash_mat.albedo_texture = _build_ash_texture()
	ash_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	ash_mat.roughness = 1.0
	ash_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	ash_mat.vertex_color_use_as_albedo = true
	ash_mat.vertex_color_is_srgb = true

	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_inst := node as MeshInstance3D
		if mesh_inst.name.begins_with("Ash"):
			mesh_inst.material_override = ash_mat
			mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			mesh_inst.material_override = brass_mat
			mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func _build_interactable() -> void:
	interactable = Interactable.new()
	interactable.name = "Interactable"
	interactable.collision_layer = 2
	interactable.collision_mask = 0
	var shape_node := CollisionShape3D.new()
	shape_node.name = "CollisionShape3D"
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.058
	cyl.height = 0.044
	shape_node.shape = cyl
	shape_node.position = Vector3(0.0, 0.022, 0.0)
	interactable.add_child(shape_node)
	add_child(interactable)
	interactable.interacted.connect(func() -> void: stub_requested.emit())
	set_stub_actionable(false)

func _build_quench_fx() -> void:
	_sparks_root = Node3D.new()
	_sparks_root.name = "QuenchSparks"
	_sparks_root.hide()
	add_child(_sparks_root)
	_spark_mat = StandardMaterial3D.new()
	_spark_mat.albedo_color = Color("ffb838")
	_spark_mat.emission_enabled = true
	_spark_mat.emission = Color("ff6c14")
	_spark_mat.emission_energy_multiplier = 2.8
	_spark_mat.roughness = 0.4
	var chip := BoxMesh.new()
	chip.size = Vector3(0.0020, 0.0020, 0.0024)
	chip.material = _spark_mat
	for i in SPARK_COUNT:
		var spark := MeshInstance3D.new()
		spark.mesh = chip
		spark.material_override = _spark_mat
		spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_sparks_root.add_child(spark)
		_sparks.append(spark)
		_spark_vels.append(Vector3.ZERO)

	_wisps_root = Node3D.new()
	_wisps_root.name = "QuenchSmoke"
	_wisps_root.hide()
	add_child(_wisps_root)
	var smoke_mat := ShaderMaterial.new()
	smoke_mat.shader = SMOKE_SHADER
	for i in QUENCH_WISPS:
		var wisp := MeshInstance3D.new()
		var quad := QuadMesh.new()
		var size := 0.024 + 0.004 * (i % 3)
		quad.size = Vector2(size, size * 1.45)
		quad.material = smoke_mat
		wisp.mesh = quad
		wisp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_wisps_root.add_child(wisp)
		_wisps.append(wisp)

	_quench_light = OmniLight3D.new()
	_quench_light.name = "QuenchLight"
	_quench_light.position = Vector3(0.0, 0.036, 0.0)
	_quench_light.light_color = Color("ff7a22")
	_quench_light.light_energy = 0.0
	_quench_light.omni_range = 0.24
	_quench_light.omni_attenuation = 1.6
	add_child(_quench_light)

func _create_spent_butt(paper_len: float) -> Node3D:
	var stub := Node3D.new()
	stub.name = "SpentButt"
	var clamped_paper := clampf(paper_len * 0.34, 0.010, 0.020)

	var cork_mat := StandardMaterial3D.new()
	cork_mat.albedo_color = Color("b66f2a")
	cork_mat.roughness = 0.94
	cork_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var cork := MeshInstance3D.new()
	var cork_mesh := CylinderMesh.new()
	cork_mesh.height = 0.015
	cork_mesh.bottom_radius = 0.0054
	cork_mesh.top_radius = 0.0052
	cork_mesh.radial_segments = 10
	cork_mesh.rings = 0
	cork_mesh.material = cork_mat
	cork.mesh = cork_mesh
	cork.material_override = cork_mat
	cork.rotation.x = -PI * 0.5
	cork.position.z = 0.0075
	cork.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stub.add_child(cork)

	var paper_mat := StandardMaterial3D.new()
	paper_mat.albedo_color = Color("cdc2aa")
	paper_mat.roughness = 0.98
	paper_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var paper := MeshInstance3D.new()
	var paper_mesh := CylinderMesh.new()
	paper_mesh.height = clamped_paper
	paper_mesh.bottom_radius = 0.0052
	paper_mesh.top_radius = 0.0046
	paper_mesh.radial_segments = 10
	paper_mesh.rings = 0
	paper_mesh.material = paper_mat
	paper.mesh = paper_mesh
	paper.material_override = paper_mat
	paper.rotation.x = -PI * 0.5
	paper.position.z = -clamped_paper * 0.5
	paper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stub.add_child(paper)

	var char_mat := StandardMaterial3D.new()
	char_mat.albedo_color = Color("2a2522")
	char_mat.roughness = 1.0
	char_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var char_tip := MeshInstance3D.new()
	var char_mesh := CylinderMesh.new()
	char_mesh.height = 0.0046
	char_mesh.bottom_radius = 0.0046
	char_mesh.top_radius = 0.0032
	char_mesh.radial_segments = 10
	char_mesh.rings = 0
	char_mesh.material = char_mat
	char_tip.mesh = char_mesh
	char_tip.material_override = char_mat
	char_tip.rotation.x = -PI * 0.5
	char_tip.position.z = -clamped_paper - 0.0020
	char_tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stub.add_child(char_tip)
	return stub

func _build_ash_texture() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 18900425
	for y in 32:
		var dy := (float(y) / 31.0 - 0.5) * 2.0
		for x in 32:
			var dx := (float(x) / 31.0 - 0.5) * 2.0
			var radial := clampf(sqrt(dx * dx + dy * dy), 0.0, 1.0)
			var base := lerpf(0.35, 0.21, radial * radial) + rng.randf_range(-0.045, 0.045)
			var v := clampf(base, 0.14, 0.44)
			img.set_pixel(x, y, Color(v * 1.03, v, v * 0.96, 1.0))
	return ImageTexture.create_from_image(img)
