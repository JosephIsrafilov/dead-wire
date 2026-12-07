class_name CasePinBoard
extends Node3D

const FONT := preload("res://assets/fonts/oldstandard/OldStandardTT-Regular.ttf")
const MARKS := ["I", "II", "III", "IV"]
const CARD_CENTERS := [Vector2(-0.32, 0.22), Vector2(0.32, 0.22), Vector2(-0.32, -0.215), Vector2(0.32, -0.215)]
const INK := Color("4d372c")
const PAPER_COLORS := [Color("c1ad83"), Color("d2b78b"), Color("ddc59b"), Color("edd3a0")]

var _cards: Array[MeshInstance3D] = []
var _titles: Array[Label3D] = []
var _progress: Array[Label3D] = []
var _threads: Array[MeshInstance3D] = []
var _knowledge: KnowledgeStateStore

func _ready() -> void:
	_build()
	_knowledge = get_node_or_null("/root/KnowledgeState") as KnowledgeStateStore
	if _knowledge != null:
		_knowledge.knowledge_learned.connect(_on_learned)
		_knowledge.state_reset.connect(_refresh)
	refresh_locale()

func _build() -> void:
	var frame := _mat(Color("6f5037"))
	var cork := _mat(Color("927455"))
	cork.albedo_texture = preload("res://assets/textures/town_v2/plaster_albedo.png")
	cork.uv1_scale = Vector3(2, 2, 1)
	_box(self, "CorkPanel", Vector3.ZERO, Vector3(1.20, 0.81, 0.055), cork)
	for side in [-1.0, 1.0]:
		_box(self, "BeveledFrame", Vector3(side * 0.61, 0, 0.016), Vector3(0.059, 0.88, 0.081), frame)
		_box(self, "BeveledFrame", Vector3(0, side * 0.426, 0.016), Vector3(1.23, 0.055, 0.081), frame)
	for i in CARD_CENTERS.size():
		var p: Vector2 = CARD_CENTERS[i]
		var card := Node3D.new()
		card.name = "Card%d" % (i + 1)
		card.position = Vector3(p.x, p.y, 0.043)
		card.rotation.z = [-0.065, 0.068, 0.036, -0.063][i]
		add_child(card)
		_cards.append(_box(card, "WritingPaper", Vector3.ZERO, Vector3(0.37, 0.226, 0.012), _mat(PAPER_COLORS[0])))
		var heading := _label(card, "Question", Vector3(0, 0.032, 0.009), 17)
		heading.pixel_size = 0.00212
		_titles.append(heading)
		_progress.append(_label(card, "Progress", Vector3(0, -0.051, 0.011), 26))
		_box(card, "BrassPin", Vector3(0, 0.091, 0.015), Vector3(0.014, 0.014, 0.018), frame)
		var a := p * 0.68
		var thread := _box(self, "Thread", Vector3(a.x * 0.5, a.y * 0.5, 0.035),
			Vector3(a.length(), 0.007, 0.006), _mat(Color("826451")))
		thread.rotation.z = a.angle()
		_threads.append(thread)
	_box(self, "CenterTab", Vector3(0, 0, 0.046), Vector3(0.164, 0.089, 0.017), _mat(Color("d3bc92")))
	_label(self, "CaseInitials", Vector3(0, 0, 0.061), 24).text = "P01/W"

func refresh_locale() -> void:
	var names := [GameLocale.pick("ВОДА И РУКА", "WATER / HAND"), GameLocale.pick("СЕМЬЯ", "FAMILY"),
		GameLocale.pick("ПОДПИСЬ", "SIGNATURE"), GameLocale.pick("СТУК", "KNOCKING")]
	for i in _titles.size():
		_titles[i].text = "%s. %s" % [MARKS[i], names[i]]
	_refresh()

func refresh_pinboard(knowledge: KnowledgeStateStore) -> void:
	var progress := CaseNotebook.get_question_progress(knowledge)
	for i in _cards.size():
		var found: int = progress[i]["pillars_found"]
		var ink_marks := ""
		for j in 3:
			ink_marks += "● " if j < found else "○ "
		_progress[i].text = "%s  %d/3" % [ink_marks.strip_edges(), found]
		(_cards[i].material_override as StandardMaterial3D).albedo_color = PAPER_COLORS[found]
		(_threads[i].material_override as StandardMaterial3D).albedo_color = (
			Color("a93f2f") if found == 3 else (Color("aa773b") if found > 0 else Color("826451")))

func _on_learned(fact: StringName) -> void:
	if CaseNotebook.is_clue_fact(fact):
		_refresh()

func _refresh() -> void:
	refresh_pinboard(_knowledge)

func _mat(tint: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	material.roughness = 0.95
	return material

func _box(parent: Node3D, title: String, at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var inst := MeshInstance3D.new()
	inst.name = title
	inst.position = at
	inst.mesh = mesh
	inst.material_override = mat
	parent.add_child(inst)
	return inst

func _label(parent: Node3D, title: String, at: Vector3, size: int) -> Label3D:
	var label := Label3D.new()
	label.name = title
	label.position = at
	label.font = FONT
	label.font_size = size
	label.pixel_size = 0.0028
	label.outline_size = 0
	label.modulate = INK
	parent.add_child(label)
	return label
