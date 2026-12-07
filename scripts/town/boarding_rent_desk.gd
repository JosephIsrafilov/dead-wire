extends Node3D

const SLIP := preload("res://data/town/sterling_advance_slip.tres")
const FONT := preload("res://assets/fonts/oldstandard/OldStandardTT-Regular.ttf")
const PAPER := preload("res://audio/sfx/foley/paper_turn.wav")

var room: BoardingHouseRoomController
var _campaign: CampaignStateStore
var _knowledge: KnowledgeStateStore
var _world: WorldStateStore
var _rent: Interactable
var _slip: Interactable
var _sign: Interactable
var _paper: AudioStreamPlayer
var _rent_title: Label3D
var _slip_title: Label3D
var _read_terms := false

func _ready() -> void:
	_campaign = get_node("/root/CampaignState") as CampaignStateStore
	_knowledge = get_node("/root/KnowledgeState") as KnowledgeStateStore
	_world = get_node("/root/WorldState") as WorldStateStore
	_rent = _packet("PayRentEnvelope", Vector3(0.03, 0, -0.36), Vector2(0.19, 0.22), Color("bd9d6b"), _pay)
	_slip = _packet("SterlingAdvanceSlip", Vector3(0.07, 0, 0.33), Vector2(0.25, 0.22), Color("d3bc94"), _read)
	_sign = _packet("SignSterlingAdvance", Vector3(-0.15, 0, 0.34), Vector2(0.10, 0.21), Color("8d745a"), _accept)
	_rent_title = _caption(_rent, Color("533e26"))
	_slip_title = _caption(_slip, Color("4a3d2e"))
	_paper = AudioStreamPlayer.new()
	_paper.stream = PAPER
	_paper.bus = &"Foley"
	_paper.volume_db = -24.0
	add_child(_paper)
	_campaign.wallet_changed.connect(_on_wallet)
	room.document_viewer.document_closed.connect(_on_document_closed)
	refresh_locale()

func _packet(id: String, at: Vector3, size: Vector2, tint: Color, action: Callable) -> Interactable:
	var area := Interactable.new()
	area.name = id
	area.collision_layer = 2
	area.collision_mask = 0
	area.position = at
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, 0.13, size.y)
	cs.shape = box
	area.add_child(cs)
	var page := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(size.x, 0.014, size.y)
	page.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 1
	page.material_override = mat
	area.add_child(page)
	add_child(area)
	area.interacted.connect(action)
	return area

func _caption(on_packet: Interactable, color: Color) -> Label3D:
	var label := Label3D.new()
	label.rotation.x = -PI * 0.5
	label.position.y = 0.009
	label.font = FONT
	label.font_size = 24
	label.pixel_size = 0.001
	label.outline_size = 0
	label.modulate = color
	on_packet.add_child(label)
	return label

func refresh_locale() -> void:
	var due := _campaign.day_index >= BoardingHouseRoomController.RENT_DAY and not _campaign.rent_paid
	var offer := due and not _campaign.sterling_advance_taken and not _campaign.can_afford_rent()
	_enable(_rent, due)
	_enable(_slip, offer)
	_enable(_sign, offer and _read_terms)
	_rent_title.text = GameLocale.pick("ПОСТОЙ\n$4.00", "BOARD\n$4.00")
	_slip_title.text = GameLocale.pick("АВАНС BC&W\n$5.00", "BC&W ADVANCE\n$5.00")
	if _campaign.can_afford_rent():
		_rent.prompt_text = GameLocale.pick("Оставить аренду Кларе ($4.00)", "Leave Clara's Board ($4.00)")
	else:
		_rent.prompt_text = GameLocale.pick("Оставить аренду ($4.00 — не хватает %s)", "Leave Board ($4.00 — %s short)") \
			% CampaignStateStore.format_cents(_campaign.get_rent_shortfall_cents())
	_slip.prompt_text = GameLocale.pick("Прочесть расписку Стерлинга", "Read Sterling's Advance Slip")
	_sign.prompt_text = GameLocale.pick("Подписать расписку Стерлинга (+$5.00)", "Sign Sterling's Advance (+$5.00)")

func _enable(area: Interactable, active: bool) -> void:
	area.visible = active
	area.enabled = active
	area.collision_layer = 2 if active else 0

func _on_wallet(_cents: int) -> void:
	refresh_locale()

func _on_document_closed(id: String) -> void:
	if id == "sterling_advance_terms":
		_read_terms = true
		refresh_locale()

func _pay() -> void:
	if room.is_world_view_blocked():
		return
	if _campaign.pay_clara_rent(_world, _knowledge):
		_feedback(GameLocale.pick("Постой уплачен. Одной заботой меньше.", "Board paid. That's one less care."))
	else:
		room.thoughts.show_thought(GameLocale.pick("До платы за комнату не хватает %s.", "I'm %s short of the board.")
			% CampaignStateStore.format_cents(_campaign.get_rent_shortfall_cents()))

func _read() -> void:
	if not room.is_world_view_blocked():
		SLIP.open_in(room.document_viewer, &"sterling_advance_terms")

func _accept() -> void:
	if not room.is_world_view_blocked() and _sign.enabled and _campaign.accept_sterling_advance(_world, _knowledge):
		_feedback(GameLocale.pick("Пять долларов. На бумаге — моё имя.", "Five dollars. My name on his paper."))

func _feedback(text: String) -> void:
	if DisplayServer.get_name() != "headless":
		_paper.play()
	room.thoughts.show_thought(text)
