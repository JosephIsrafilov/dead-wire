class_name DispatcherCitationNotice
extends Node3D
## A division audit records the route decision as it was sent, not the current block.

const DOC_ID := "dispatcher_citation"
const PAPER := preload("res://materials/style_tests/paper_log.tres")
const BOLD := preload("res://assets/fonts/oldstandard/OldStandardTT-Bold.ttf")
const STAMP := preload("res://audio/sfx/foley/ink_stamp_cc0.ogg")
const IRON := preload("res://materials/style_tests/metal_oxidized.tres")
const BRASS := preload("res://materials/style_tests/metal_brass_aged.tres")
const BASE_SLIP_Y := 0.0115
const SIZE := Vector3(0.124, 0.0014, 0.152)
const SUBJECTS := {
	"baseline_train_17": ["BC · Пассажирский № 17", "BC · Passenger Train 17"],
	"attention_hold_freight": ["BC · Товарный № 71", "BC · Freight No. 71"],
	"a2_mail_one": ["BC · Почтовый № 1", "BC · Mail No. 1"],
	"a2_bogus_mj_ore": ["MJ · Ветка рудника · Рудный № 4", "MJ · Mine Spur · Ore No. 4"],
	"n2_train_14_clear": ["BC · Пассажирский № 14", "BC · Passenger Train 14"],
	"n2_bogus_mj_hold": ["MJ · Ветка рудника · Товарный № 71", "MJ · Mine Spur · Freight No. 71"],
	"a2_n2_work_block": ["BC · Рабочий № 1", "BC · Work Extra 1"],
	"a2_n2_mail_one": ["BC · Почтовый № 1", "BC · Mail No. 1"],
}

var _entries: Array[Dictionary] = []
var status_remaining := 0.0
var _pending_contact := false
var _stack: Node3D
var _target: Interactable
var _stamp: AudioStreamPlayer3D

signal citation_spiked(count: int)

@onready var _office := get_parent() as M1OfficeController
@onready var _rules := _office.get_node("WireDispatchRules") as WireDispatchRules

func _ready() -> void:
	_build_spike()
	_stack = Node3D.new()
	_stack.name = "Stack"
	add_child(_stack)
	_target = Interactable.new()
	_target.name = "CitationNoticeInteractable"
	_target.enabled = false
	_target.collision_layer = 0
	_target.collision_mask = 0
	_target.position.y = 0.012
	var shape := CollisionShape3D.new()
	var reach := BoxShape3D.new()
	reach.size = Vector3(0.13, 0.036, 0.145)
	shape.shape = reach
	_target.add_child(shape)
	add_child(_target)
	_target.interacted.connect(_read)
	_stamp = AudioStreamPlayer3D.new()
	_stamp.stream = STAMP
	_stamp.bus = &"Foley"
	_stamp.volume_db = -15.0
	_stamp.max_distance = 4.0
	add_child(_stamp)
	_rules.citation_reported.connect(_receive)
	_office.session_controller.scheduler.playback_started.connect(func(_take: MorsePlaybackScheduleData) -> void:
		_stamp.stop())
	refresh_locale()

func _build_spike() -> void:
	var hardware := Node3D.new()
	hardware.name = "BillSpikeHardware"
	add_child(hardware)
	_cylinder(hardware, "CastIronBase", Vector3(0.028, 0.022, 0.008), 0.004, IRON)
	_cylinder(hardware, "BrassBushing", Vector3(0.009, 0.009, 0.004), 0.009, BRASS)
	_cylinder(hardware, "SpikePin", Vector3(0.0022, 0.0005, 0.068), 0.042, IRON)

func _cylinder(parent: Node3D, title: String, dimensions: Vector3, y: float, material: Material) -> void:
	var part := MeshInstance3D.new()
	part.name = title
	part.position.y = y
	part.material_override = material
	var cylinder := CylinderMesh.new()
	cylinder.bottom_radius = dimensions.x
	cylinder.top_radius = dimensions.y
	cylinder.height = dimensions.z
	cylinder.radial_segments = 12
	cylinder.rings = 0
	part.mesh = cylinder
	parent.add_child(part)

func _build_form(index: int) -> Node3D:
	var form := Node3D.new()
	form.rotation.y = deg_to_rad(-7.0 + (index % 3) * 6.5)
	_stack.add_child(form, true)
	var stock := PAPER.duplicate() as StandardMaterial3D
	stock.albedo_color = Color("d89a8e")
	var red := StandardMaterial3D.new()
	red.albedo_color = Color("591e21")
	# Four pieces of one sheet leave a real opening for the existing iron pin.
	const HOLE := 0.004
	var half_x := (SIZE.x - HOLE * 2.0) * 0.5
	var half_z := (SIZE.z - HOLE * 2.0) * 0.5
	for side in [-1.0, 1.0]:
		_box(form, "RoseStock", Vector3(side * (half_x * 0.5 + HOLE), 0, 0),
			Vector3(half_x, SIZE.y, SIZE.z), stock)
		_box(form, "RoseStock", Vector3(0, 0, side * (half_z * 0.5 + HOLE)),
			Vector3(HOLE * 2.0, SIZE.y, half_z), stock)
	var rim := TorusMesh.new()
	rim.inner_radius = HOLE
	rim.outer_radius = 0.0058
	rim.rings = 12
	rim.ring_segments = 5
	var hole := MeshInstance3D.new()
	hole.name = "SpikeHole"
	hole.mesh = rim
	hole.material_override = red
	hole.position.y = 0.0012
	form.add_child(hole)
	_box(form, "HeaderRule", Vector3(0, 0.0011, -0.062), Vector3(0.111, 0.0002, 0.010), red)
	for z in [0.012, 0.022, 0.032]:
		_box(form, "EntryRule", Vector3(0, 0.0011, z), Vector3(0.101, 0.0002, 0.001), red)
	_ink(form, "B. C. & W. RY.", Vector3(0, 0.0015, -0.062), 0.00037, Color("e8b99a"))
	_ink(form, "FORM 44-B", Vector3(0, 0.0015, -0.029), 0.00077, Color("411c16"))
	_ink(form, "DUNMORE  −25¢", Vector3(0, 0.0015, 0.054), 0.00048, Color("63251e"))
	return form

func _box(parent: Node3D, title: String, at: Vector3, size: Vector3, material: Material) -> void:
	var part := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	part.mesh = box
	part.name = title
	part.position = at
	part.material_override = material
	parent.add_child(part, true)

func _ink(parent: Node3D, text: String, at: Vector3, pitch: float, color: Color) -> void:
	var ink := Label3D.new()
	ink.font = BOLD
	ink.font_size = 24
	ink.pixel_size = pitch
	ink.position = at
	ink.rotation.x = -PI / 2.0
	ink.shaded = true
	ink.modulate = color
	ink.outline_size = 0
	ink.text = text
	parent.add_child(ink)

func _receive(id: String) -> void:
	var report := _rules.citation_snapshot(id)
	if report.is_empty():
		return
	var index := _entries.size()
	_entries.append(report)
	var form := _build_form(index)
	var height := BASE_SLIP_Y + index * 0.0018
	_target.enabled = true
	_target.collision_layer = 2
	if DisplayServer.get_name() == "headless":
		form.position.y = height
		_contact()
	else:
		form.position.y = height + 0.09
		var landing := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		landing.tween_property(form, "position:y", height, 0.18)
		landing.tween_callback(_contact)

func _contact() -> void:
	status_remaining = 6.0
	_pending_contact = true
	citation_spiked.emit(_entries.size())

func _process(delta: float) -> void:
	advance(delta)

func advance(delta: float) -> void:
	if NightGuidanceController.wire_busy(_office.session_controller):
		return
	status_remaining = maxf(0.0, status_remaining - delta)
	if _pending_contact:
		_pending_contact = false
		if DisplayServer.get_name() != "headless":
			_stamp.play()

func refresh_locale() -> void:
	_target.prompt_text = GameLocale.pick("Прочесть бланк ревизии 44-Б", "Read Form 44-B Citation")

func _read() -> void:
	status_remaining = 0.0
	_office.document_viewer.open_document(DOC_ID,
		GameLocale.pick("ФОРМА 44-Б · РЕВИЗИЯ ТЕЛЕГРАФА", "FORM 44-B · TELEGRAPH AUDIT CITATION"), _body(),
		GameLocale.pick("[E / Esc / ПКМ] Отложить бланк", "[E / Esc / RMB] Put Down Citation"))

func _body() -> String:
	var body := GameLocale.pick(
		"БЛЭК-КРИК И ЗАПАДНАЯ Ж. Д. · ДАНМОРСКИЙ УЧАСТОК\n"
		+ "Ревизия ночной смены · Оператор: Э. Крейн\nСт. диспетчер: Р. Колдуэлл",
		"BLACK CREEK & WESTERN RY. · DUNMORE DIVISION\n"
		+ "Night Watch Audit · Operator: E. Crane\nChief Dispatcher: R. Caldwell")
	for entry in _entries:
		var names: Array = SUBJECTS[entry.id]
		body += "\n──────────\n%s\n%s\n%s" % [GameLocale.pick(names[0], names[1]), _reason(entry),
			GameLocale.pick("Подано: %s. Требовалось: %s.\nУдержано: −25¢.",
				"Signal sent: %s. Required: %s.\nDeduction: −25¢.") % [_route(entry.action), _route(entry.required)]]
	return body + GameLocale.pick("\nИтого: −%d¢", "\nTotal: −%d¢") % (_entries.size() * 25)

static func _route(action: String) -> String:
	return GameLocale.pick("ДЕРЖАТЬ", "HOLD") if action == "HOLD" \
		else GameLocale.pick("ПРОПУСТИТЬ НА ВОСТОК", "CLEAR EAST")

static func _reason(entry: Dictionary) -> String:
	if entry.block_hold or (entry.id == "a2_n2_work_block" and entry.occupied):
		return GameLocale.pick(
			"ВЫПУСК НА ЗАНЯТЫЙ ПЕРЕГОН. На DN—RS шёл встречный Рабочий № 14 "
			+ "(WORK 14 WEST). Держать восточные составы до сводки 14 IN.",
			"RELEASE INTO AN OCCUPIED BLOCK. Westbound Work Extra 14 was on DN—RS when the signal was sent "
			+ "(WORK 14 WEST). Eastbound trains were to be held until bulletin 14 IN.")
	if entry.id in ["a2_bogus_mj_ore", "n2_bogus_mj_hold"]:
		return GameLocale.pick(
			"ЛОЖНЫЙ ВЫЗОВ С ВЕТКИ MJ. Линия 4 отключена 14.10.1885. "
			+ "По приказу 44 надлежало запросить сверку кодом — · — (K) и выставить ДЕРЖАТЬ.",
			"FALSE CALL FROM MJ. Line 4 was cut off on Oct 14, 1885. "
			+ "Rule 44 required a verification query — · — (K) and a HOLD signal.")
	if entry.required == "HOLD":
		return GameLocale.pick("НЕТ ДОПУСКА. Приказ 44: EAST указывает направление, но не разрешает пропуск.",
			"NO CLEARANCE. Rule 44: EAST gives direction, not permission to proceed.")
	if entry.id in ["a2_mail_one", "a2_n2_mail_one"]:
		return GameLocale.pick("ЗАДЕРЖКА ПОЧТЫ. Перегон DN—RS был свободен; ведомость требует пропуска на восток.",
			"MAIL DELAYED. The DN—RS block was clear; the standing order required clearance east.")
	return GameLocale.pick("ЗАДЕРЖКА ПО РАСПИСАНИЮ. Пассажирский следует на восток, если нет сводки о препятствии.",
		"SCHEDULED TRAIN HELD. A booked passenger train proceeds east unless an obstruction is reported.")
