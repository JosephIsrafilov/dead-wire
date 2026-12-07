class_name SaloonBarService
extends Node

const CATALOG := preload("res://data/town/saloon_drinks.tres")
const CLINK := preload("res://audio/sfx/foley/cup_clink.wav")
const POUR := preload("res://audio/sfx/town/water_splash_basin.wav")
const SLIDE := preload("res://audio/sfx/foley/sheet_slide.wav")
const ROUND_PRICE := 20
const WOOD_KNOCK := preload("res://audio/sfx/foley/bottle_knock.wav")

var _campaign: CampaignStateStore
var _world: WorldStateStore
var _knowledge: KnowledgeStateStore
var _player: PlayerController
var _director: LivingCinemaDirector
var _hud: LivingCinemaHud
var _fx: SaloonIntoxicationFx
var _served: ServedDrinkProp
var _handoff: Tween

func configure(player: PlayerController, director: LivingCinemaDirector, hud: LivingCinemaHud,
		fx: SaloonIntoxicationFx) -> void:
	_player = player
	_director = director
	_hud = hud
	_fx = fx
	_campaign = get_node("/root/CampaignState") as CampaignStateStore
	_world = get_node("/root/WorldState") as WorldStateStore
	_knowledge = get_node("/root/KnowledgeState") as KnowledgeStateStore
	_director.set_action_handler(handle_action, can_afford)
	_director.node_entered.connect(_on_node_entered)

func handle_action(action_id: StringName, _choice: DialogueChoiceData) -> StringName:
	if action_id == &"buy_hall_round":
		return _buy_hall_round()
	if action_id == &"sip_served_drink":
		if is_instance_valid(_served):
			_served.consume()
		return &""
	var drink := _get_order(action_id)
	if drink == null:
		return &""
	if is_instance_valid(_served) and _served.is_full():
		return _served.drink.served_node_id
	if _campaign.intoxication_level >= 0.72 and drink.intoxication_delta > 0.0:
		return &"drink_cutoff"
	if _campaign.wallet_cents >= drink.price_cents:
		if not _campaign.adjust_wallet(-drink.price_cents):
			return &"drink_no_credit"
	elif drink.accepts_token and _campaign.saloon_tokens > 0:
		_campaign.saloon_tokens -= 1
	else:
		return &"drink_no_credit"
	_campaign.bartender_rapport += drink.rapport_delta
	if drink.rapport_delta != 0:
		var trust: int = _campaign.npc_trust.get(&"silas_vance", 0)
		_campaign.npc_trust[&"silas_vance"] = trust + drink.rapport_delta
	_serve(drink)
	return drink.served_node_id

func can_afford(action_id: StringName) -> bool:
	if action_id == &"buy_hall_round":
		return _round_bought_today() or _campaign.wallet_cents >= ROUND_PRICE
	var drink := _get_order(action_id)
	return drink == null or _campaign.wallet_cents >= drink.price_cents \
		or (drink.accepts_token and _campaign.saloon_tokens > 0)

func _round_bought_today() -> bool:
	return _world.get_fact(&"saloon_round_day", 0) == _campaign.day_index

func _buy_hall_round() -> StringName:
	if _round_bought_today():
		return &"hall_round_already"
	if not _campaign.adjust_wallet(-ROUND_PRICE):
		return &"drink_no_credit"
	_world.set_fact(&"saloon_round_day", _campaign.day_index)
	_campaign.npc_trust[&"hank_miller"] = int(_campaign.npc_trust.get(&"hank_miller", 0)) + 1
	_play_foley(CLINK, -14.0)
	return &"hall_round_rumor"

func _get_order(action_id: StringName) -> SaloonDrinkData:
	var action := str(action_id)
	if not action.begins_with("order_"):
		return null
	return CATALOG.get_drink(StringName(action.trim_prefix("order_")))

func get_served_drink() -> ServedDrinkProp:
	return _served

func _serve(drink: SaloonDrinkData) -> void:
	if is_instance_valid(_served):
		get_parent().remove_child(_served)
		_served.queue_free()
	_served = ServedDrinkProp.new()
	_served.name = "ServedDrink"
	_served.drink = drink
	_served.position = ServedDrinkProp.COUNTER_SPOT
	_served.position.z = ServedDrinkProp.SLIDE_START_Z
	get_parent().add_child(_served)
	_served.interactable.enabled = false
	_served.consumed.connect(_on_drink_consumed.bind(drink))
	_play_foley(CLINK, -16.0)
	_handoff = create_tween()
	_handoff.tween_interval(0.18)
	_handoff.tween_callback(_play_foley.bind(POUR, -14.0, 1.25))
	_handoff.tween_interval(0.56)
	_handoff.tween_callback(_served.slide_to_player)
	_handoff.tween_callback(_play_foley.bind(SLIDE, -19.0))
	_handoff.tween_interval(ServedDrinkProp.SLIDE_SECONDS)
	_handoff.tween_callback(_play_foley.bind(WOOD_KNOCK, -13.0, 1.06))

func _on_drink_consumed(drink: SaloonDrinkData) -> void:
	if _handoff != null:
		_handoff.kill()
	_campaign.intoxication_level = clampf(_campaign.intoxication_level + drink.intoxication_delta, 0.0, 1.0)
	_knowledge.learn(&"had_drink_at_copper_mule")
	if drink.intoxication_delta > 0.0 and _world.get_fact(&"saloon_warmth_day", 0) != _campaign.day_index:
		_world.set_fact(&"saloon_warmth_day", _campaign.day_index)
		_knowledge.learn(&"saloon_found_courage")
	_player.contact_nudge(0.8)
	_fx.dip_for_drink()
	_play_foley(POUR, -24.0, 1.46)
	var put_down := create_tween()
	put_down.tween_interval(0.22)
	put_down.tween_callback(_play_foley.bind(CLINK, -20.0))
	put_down.tween_interval(0.08)
	put_down.tween_callback(_play_foley.bind(WOOD_KNOCK, -21.0))

func _play_foley(stream: AudioStream, volume_db: float, pitch_scale: float = 1.0) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var sound := AudioStreamPlayer3D.new()
	sound.stream = stream
	sound.volume_db = volume_db
	sound.pitch_scale = pitch_scale
	sound.max_distance = 8.0
	sound.bus = &"Foley" if AudioServer.get_bus_index(&"Foley") >= 0 else &"Master"
	add_child(sound)
	sound.global_position = ServedDrinkProp.COUNTER_SPOT + Vector3.UP * 0.10
	sound.finished.connect(sound.queue_free)
	sound.play()

func _on_node_entered(_node_id: StringName) -> void:
	refresh_locale()

func refresh_locale() -> void:
	var tag := ""
	if _director.get_current_node_id() == &"bar_menu":
		tag = GameLocale.pick("КАРМАН: %s", "PURSE: %s") % CampaignStateStore.format_cents(_campaign.wallet_cents)
		if _campaign.saloon_tokens > 0:
			tag += GameLocale.pick("  ·  ЖЕТОНЫ: %d", "  ·  TOKENS: %d") % _campaign.saloon_tokens
	_hud.set_purse_badge(tag)
	if is_instance_valid(_served):
		_served.refresh_locale()
