class_name TrainSheetLog
extends Node3D

const BOLD := preload("res://assets/fonts/oldstandard/OldStandardTT-Bold.ttf")

@onready var _office := get_parent() as M1OfficeController
@onready var _rules := _office.get_node("WireDispatchRules") as WireDispatchRules
@onready var _memo := _office.get_node("TrackBlockBoard") as TrackBlockBoard
var _target: Interactable

func _ready() -> void:
	visible = _rules.require_manual_ack or (
		(get_node("/root/CampaignState") as CampaignStateStore).day_index >= 2)
	if not visible:
		return
	var leaf := MeshInstance3D.new()
	var stock := BoxMesh.new()
	stock.size = Vector3(0.13, 0.0014, 0.145)
	leaf.mesh = stock
	leaf.material_override = preload("res://materials/style_tests/paper_log.tres")
	add_child(leaf)
	var label := Label3D.new()
	label.text = "B. C. & W.\nTRAIN SHEET\nDN  /  RS"
	label.font = BOLD
	label.font_size = 24
	label.pixel_size = 0.0007
	label.shaded = true
	label.rotation.x = -PI / 2.0
	label.position.y = 0.001
	label.modulate = Color("4f3a24")
	label.outline_size = 0
	add_child(label)
	_target = Interactable.new()
	_target.collision_layer = 2
	_target.collision_mask = 0
	var hit := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.13, 0.012, 0.145)
	hit.shape = shape
	_target.add_child(hit)
	add_child(_target)
	_target.interacted.connect(_read)
	refresh_locale()

func refresh_locale() -> void:
	if _target != null:
		_target.prompt_text = GameLocale.pick("Журнал перегона DN—RS", "DN—RS Train Sheet")

func get_text() -> String:
	var entries := PackedStringArray()
	for entry in _rules.party_log:
		entries.append("%s  ·  %s\n%s" % [entry.time_str, entry.raw_text,
			GameLocale.pick(entry.summary_ru, entry.summary_en)])
	if entries.is_empty():
		entries.append(GameLocale.pick("Сводок не принято.", "No bulletins received."))
	var clear := GameLocale.pick("СВОБОДЕН", "CLEAR")
	var occupied := GameLocale.pick("ЗАНЯТ", "OCCUPIED")
	entries.append("DN: %s  /  RS: %s" % [occupied if _memo.is_marked_occupied(0) else clear,
		occupied if _memo.is_marked_occupied(1) else clear])
	return "\n\n".join(entries)

func _read() -> void:
	_office.document_viewer.open_document("train_sheet", _target.prompt_text, get_text())
