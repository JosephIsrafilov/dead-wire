class_name GlassArmCramp
extends Node

var _campaign: CampaignStateStore
var _tension: TensionDirector
var _key: TelegraphKey
var _murmur: MurmurCaption
var _remarked := false
var ritual_delay_multiplier := 1.0

func _ready() -> void:
	set_process(false)

func activate(office: M1OfficeController, campaign: CampaignStateStore) -> void:
	_campaign = campaign
	_tension = office.get_node("TensionDirector") as TensionDirector
	_key = _tension.session.telegraph_key
	_murmur = office.get_node("MurmurCaption") as MurmurCaption
	_key.key_touched.connect(_on_touched)
	refresh_delay()
	set_process(true)

func _process(_delta: float) -> void:
	refresh_delay()

func refresh_delay() -> void:
	_key.cramp_delay_seconds = (delay_for(
		_campaign.day_index, _campaign.get_hand_steadiness_bonus(), _tension.menace) \
		+ _campaign.alcohol_key_delay()) * ritual_delay_multiplier

static func delay_for(day: int, remedies: int, menace: float) -> float:
	if day <= 1:
		return 0.0
	match remedies:
		1: return 0.18
		2: return 0.06
		_: return 0.42 + 0.08 * smoothstep(TensionDirector.PRESSURE, 1.0, menace)

func get_cramp_visual_intensity() -> float:
	if _campaign == null or _campaign.day_index <= 1:
		return 0.0
	var intensity := [0.68, 0.32, 0.12][clampi(_campaign.get_hand_steadiness_bonus(), 0, 2)] as float
	intensity += _tension.menace * 0.25
	if _campaign.alcohol_key_delay() > 0.0:
		intensity += 0.20
	var world := get_node_or_null("/root/WorldState") as WorldStateStore
	if world != null and world.get_fact(&"drank_well_water", false):
		intensity += 0.25
	return clampf(intensity, 0.0, 1.0)

func is_cramp_delay_active() -> bool:
	return _key != null and not _key._pending_contacts.is_empty()

func _on_touched() -> void:
	if _remarked or not _key.is_enabled:
		return
	_remarked = true
	var line := GameLocale.pick("Кисть свело. Ключ не идёт.", "My hand's locked. The key won't go down.")
	if _campaign.get_hand_steadiness_bonus() == 2:
		line = GameLocale.pick("Кисть дёрнулась. С эликсиром и табаком всё же легче.",
			"My hand jumped. The tonic and tobacco take the edge off.")
	elif _campaign.has_pocket_item(&"flint_tonic"):
		line = GameLocale.pick("Кисть дёрнулась. С эликсиром легче держать ключ.",
			"My hand jumped. The tonic helps me hold the key steady.")
	elif _campaign.has_pocket_item(&"pipe_tobacco"):
		line = GameLocale.pick("Кисть дёрнулась. От табака хоть пальцы спокойнее.",
			"My hand jumped. At least the tobacco steadies my fingers.")
	_murmur.show_outside_line(line, 4.0)
