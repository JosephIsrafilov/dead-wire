extends Node3D

const FONT := preload("res://assets/fonts/oldstandard/OldStandardTT-Regular.ttf")
const PLANK := preload("res://assets/textures/town_v2/plank_albedo.png")
const MAIL := preload("res://audio/sfx/foley/sheet_slide.wav")
const BRASS_CAP := preload("res://materials/style_tests/metal_brass_aged.tres")
const CLICK := preload("res://audio/sfx/foley/key_click.wav")

var counter_tobacco := false
var miller_counter := false
var _counter_sign: Label3D
var _packet_stamp: Label3D
var blocked: Callable
var thoughts: DawnWalkThoughts
var _target: Interactable
var _sound: AudioStreamPlayer3D
var _campaign: CampaignStateStore
var _knowledge: KnowledgeStateStore

static func mount_miller(porch: Node3D, blocked_by: Callable, caption: DawnWalkThoughts, daytime: bool) -> void:
	var oil := new()
	oil.name = "MillerOilStand"
	oil.position = Vector3(-3.58, 1.10, -7.82) if daytime else Vector3(-3.21, 0.30, -7.24)
	oil.blocked = blocked_by
	oil.thoughts = caption
	oil.miller_counter = daytime
	porch.add_child(oil)
	if not daytime:
		return
	var tobacco := new()
	tobacco.name = "MillerTobaccoStand"
	tobacco.position = Vector3(-2.76, 1.10, -7.82)
	tobacco.counter_tobacco = true
	tobacco.miller_counter = true
	tobacco.blocked = blocked_by
	tobacco.thoughts = caption
	porch.add_child(tobacco)

func _ready() -> void:
	_campaign = get_node("/root/CampaignState") as CampaignStateStore
	_knowledge = get_node("/root/KnowledgeState") as KnowledgeStateStore
	if counter_tobacco:
		_build_tobacco()
	else:
		_build_oil()
		if miller_counter:
			_build_counter()
	_target = Interactable.new()
	_target.name = "SupplyInteraction"
	_target.collision_layer = 2
	_target.collision_mask = 0
	_target.position = Vector3(0.055, 0.105, 0.0) if counter_tobacco else Vector3(0, 0.37, -0.10)
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.33, 0.21, 0.27) if counter_tobacco else Vector3(0.86, 0.62, 0.46)
	var col := CollisionShape3D.new()
	col.shape = shape
	_target.add_child(col)
	add_child(_target)
	_target.interacted.connect(_buy)
	_sound = AudioStreamPlayer3D.new()
	_sound.stream = CLICK
	_sound.bus = &"Foley"
	_sound.volume_db = -16
	add_child(_sound)
	refresh_locale()

func _item() -> StringName:
	return &"pipe_tobacco" if counter_tobacco else &"clean_lamp_oil"

func refresh_locale() -> void:
	if _counter_sign != null:
		_counter_sign.text = GameLocale.pick("ВЫДАЧА · МАСЛО 35¢ / ТАБАК 15¢", "PORCH SALES · OIL 35¢ / TOBACCO 15¢")
	if _packet_stamp != null:
		_packet_stamp.text = GameLocale.pick("ТАБАК · 15¢", "PIPE TOBACCO · 15¢")
	var bought := _campaign.has_pocket_item(_item())
	_target.is_actionable = not bought
	if counter_tobacco:
		_target.prompt_text = GameLocale.pick("Куплен: табак", "Purchased: Tobacco") if bought else GameLocale.pick(
			"Купить кисет табака (15¢)", "Buy Pipe Tobacco Pouch (15¢)")
	elif bought:
		_target.prompt_text = GameLocale.pick("Куплено: чистое масло", "Purchased: Clean Lamp Oil")
	elif _campaign.phase == CampaignStateStore.PHASE_DAY_TOWN:
		_target.prompt_text = GameLocale.pick("Купить чистое ламповое масло (35¢)", "Buy Clean Lamp Oil (35¢)")
	else:
		_target.prompt_text = GameLocale.pick("Осмотреть ящик с маслом", "Inspect the Oil Crate")

func _buy() -> void:
	if blocked.call():
		return
	if (miller_counter or not counter_tobacco) and _campaign.phase != CampaignStateStore.PHASE_DAY_TOWN:
		thoughts.show_thought(GameLocale.pick("Канистры заперты под брезентом до полудня.",
			"The cans are locked under the canvas till noon."))
		return
	var price := CampaignStateStore.TOBACCO_POUCH_PRICE_CENTS if counter_tobacco \
		else CampaignStateStore.CLEAN_LAMP_OIL_PRICE_CENTS
	var clue := &"bought_pipe_tobacco" if counter_tobacco else &"bought_clean_lamp_oil"
	match _campaign.purchase_supply(_item(), price, _knowledge, clue):
		&"bought":
			if DisplayServer.get_name() != "headless":
				_sound.stream = MAIL if miller_counter else CLICK
				_sound.play()
			if miller_counter:
				thoughts.show_thought(GameLocale.pick("Уолт из окна: Забирайте. Дверь пока закрыта — разбираю почту.",
					"Walt, from the wicket: There you are. Door stays shut till the mail is sorted."))
			elif counter_tobacco:
				thoughts.show_thought(GameLocale.pick("Щепоть табака. Может, рука ночью будет тише.",
					"A pinch of tobacco. Might quiet the hand tonight."))
			else:
				thoughts.show_thought(GameLocale.pick("Чистое масло. Должно гореть ровнее над бланком.",
					"Clean oil. It ought to burn steady over the form."))
			refresh_locale()
		&"no_funds":
			thoughts.show_thought(GameLocale.pick("В кармане не хватает %s.", "I'm %s short.") %
				CampaignStateStore.format_cents(price - _campaign.wallet_cents))

func _build_tobacco() -> void:
	var wood := _material("987558")
	wood.albedo_texture = preload("res://assets/textures/town_v2/mahogany_albedo.png")
	wood.roughness_texture = preload("res://assets/textures/town_v2/mahogany_roughness.png")
	var parchment := _material("c7b38f")
	parchment.albedo_texture = preload("res://assets/textures/town_v2/surfaces/aged_paper_albedo.png")
	parchment.roughness_texture = preload("res://assets/textures/town_v2/surfaces/aged_paper_roughness.png")
	var twine := _material("594431")
	twine.albedo_texture = preload("res://assets/textures/town_v2/surfaces/burlap_cloth_albedo.png")
	var first_piece := get_child_count()
	_cylinder("Turned Humidor Foot", Vector3(0, 0.009, 0.032), 0.077, 0.018, wood)
	_cylinder("TobaccoJar", Vector3(0, 0.079, 0.032), 0.074, 0.145, wood)
	_cylinder("Brass Lid Rim", Vector3(0, 0.151, 0.032), 0.078, 0.012, BRASS_CAP)
	_cylinder("Turned Lid", Vector3(0, 0.16, 0.032), 0.069, 0.009, wood)
	_cylinder("Brass Finial Foot", Vector3(0, 0.169, 0.032), 0.019, 0.010, BRASS_CAP)
	_cylinder("Lid Finial", Vector3(0, 0.178, 0.032), 0.013, 0.011, wood)
	_box("Jar Stock Ticket", Vector3(0, 0.083, -0.042), Vector3(0.108, 0.032, 0.004), parchment)
	_label(Vector3(0, 0.083, -0.045), "TOBACCO", 0.00057)
	_box("TobaccoPaperPacket", Vector3(0.135, 0.026, -0.042), Vector3(0.107, 0.052, 0.083), parchment)
	_box("Tucked Packet Flap", Vector3(0.162, 0.052, -0.037), Vector3(0.047, 0.002, 0.073), parchment)
	_box("Twine Top", Vector3(0.165, 0.054, -0.042), Vector3(0.003, 0.003, 0.085), twine)
	_box("Twine Back", Vector3(0.165, 0.026, 0), Vector3(0.003, 0.052, 0.003), twine)
	_packet_stamp = _label(Vector3(0.135, 0.023, -0.085), "", 0.00043)
	_batch_tobacco_mesh(first_piece)

func _batch_tobacco_mesh(first_piece: int) -> void:
	# Bake the stationary trim and packet into one mesh without discarding their different finishes.
	var by_material: Dictionary[Material, SurfaceTool] = {}
	for child in get_children().slice(first_piece):
		var piece := child as MeshInstance3D
		if piece == null:
			continue
		var material := piece.material_override
		if not by_material.has(material):
			var surface := SurfaceTool.new()
			surface.begin(Mesh.PRIMITIVE_TRIANGLES)
			surface.set_material(material)
			by_material[material] = surface
		by_material[material].append_from(piece.mesh, 0, piece.transform)
		remove_child(piece)
		piece.free()
	var mesh := ArrayMesh.new()
	for surface in by_material.values():
		surface.commit(mesh)
	_mesh("Turned Humidor and Parcel", Vector3.ZERO, mesh, null)

func _build_oil() -> void:
	var wood := _material("73543a")
	wood.albedo_texture = PLANK
	var tin := _material("67645b", 0.55)
	tin.albedo_texture = preload("res://assets/textures/town_v2/surfaces/pressed_tin_albedo.png")
	tin.roughness_texture = preload("res://assets/textures/town_v2/surfaces/pressed_tin_roughness.png")
	var stencil := _material("a59875")
	_box("CoalOilCrate", Vector3(0, 0.17, 0), Vector3(0.74, 0.34, 0.46), wood)
	for x in [-0.30, 0.30]:
		_box("CrateBatten", Vector3(x, 0.172, -0.24), Vector3(0.066, 0.326, 0.035), wood)
	for x in [-0.16, 0.16]:
		_box("TinCan", Vector3(x, 0.47, 0.014), Vector3(0.22, 0.26, 0.24), tin)
		_cylinder("ScrewCap", Vector3(x + 0.04, 0.616, 0.015), 0.041, 0.040, BRASS_CAP)
		for z in [0.05, 0.106]:
			_box("Handle foot", Vector3(x - 0.04, 0.612, z), Vector3(0.022, 0.031, 0.018), tin)
		_box("Folded tin handle", Vector3(x - 0.04, 0.632, 0.078), Vector3(0.022, 0.010, 0.071), tin)
		_box("Painted stencil panel", Vector3(x, 0.468, -0.107), Vector3(0.164, 0.091, 0.003), stencil)
		_label(Vector3(x, 0.468, -0.109), "BC&W\nCOAL OIL", 0.00083)
	_label(Vector3(0, 0.215, -0.234), "COAL OIL · BC&W", 0.00195)
	_label(Vector3(0, 0.102, -0.234), "35¢", 0.0030)

func _build_counter() -> void:
	var wood := _material("815a39")
	wood.albedo_texture = PLANK
	_box("Porch counter top", Vector3(0.39, -0.035, 0), Vector3(1.63, 0.079, 0.54), wood)
	_box("Porch counter apron", Vector3(0.39, -0.14, -0.20), Vector3(1.54, 0.15, 0.062), wood)
	for x in [-0.31, 1.06]:
		_box("Pegged counter leg", Vector3(x, -0.41, 0.23), Vector3(0.085, 0.78, 0.10), wood)
	_box("Counter price rail", Vector3(0.39, -0.13, -0.239), Vector3(1.32, 0.108, 0.018), _material("bda276"))
	_counter_sign = _label(Vector3(0.39, -0.13, -0.250), "", 0.00135)

func _label(at: Vector3, text: String, pitch: float) -> Label3D:
	var label := Label3D.new()
	label.font = FONT
	label.font_size = 28
	label.pixel_size = pitch
	label.position = at
	label.rotation.y = PI
	label.modulate = Color("30271e")
	label.shaded = true
	label.outline_size = 0
	label.text = text
	add_child(label)
	return label

func _material(tint: String, metallic := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(tint)
	mat.metallic = metallic
	mat.roughness = 0.8
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	return mat

func _box(title: String, p: Vector3, size: Vector3, mat: Material) -> void:
	var geom := BoxMesh.new()
	geom.size = size
	_mesh(title, p, geom, mat)

func _cylinder(title: String, p: Vector3, radius: float, height: float, mat: Material) -> void:
	var geom := CylinderMesh.new()
	geom.top_radius = radius
	geom.bottom_radius = radius
	geom.height = height
	geom.radial_segments = 10
	_mesh(title, p, geom, mat)

func _mesh(title: String, p: Vector3, geom: Mesh, mat: Material) -> void:
	var node := MeshInstance3D.new()
	node.name = title
	node.position = p
	node.mesh = geom
	node.material_override = mat
	add_child(node)
