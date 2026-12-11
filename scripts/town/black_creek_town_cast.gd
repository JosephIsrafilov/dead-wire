class_name BlackCreekTownCast
extends Node3D
## Daytime cast and Flint's one-time purchase.

const FLINT_TONIC_PRICE_CENTS := CampaignStateStore.FLINT_TONIC_PRICE_CENTS
const AMOS := preload("res://assets/models/npc/old_amos.glb")
const FLINT := preload("res://assets/models/npc/barnaby_flint.glb")
const BOONE := preload("res://assets/models/npc/sheriff_boone.glb")
const CLARA := preload("res://assets/models/npc/clara_hargrove.glb")
const NPC_ANIM_LIBRARY := preload("res://assets/animations/town_npc_library.res")
const PROP_FLINT_TONIC := preload("res://assets/models/props/npc/prop_flint_tonic.glb")
const AMOS_CRUNCH := preload("res://audio/sfx/foley/onion_crunch.wav")
const PROP_AMOS_ONION := preload("res://assets/models/props/npc/prop_amos_onion.glb")
const PROP_BOONE_REVOLVER := preload("res://assets/models/props/npc/prop_boone_revolver.glb")
const AMOS_GRAPH := preload("res://data/dialogue/amos_day1.tres")
const FLINT_GRAPH := preload("res://data/dialogue/flint_day1.tres")
const BOONE_GRAPH := preload("res://data/dialogue/boone_day1.tres")
const CLARA_GRAPH := preload("res://data/dialogue/clara_day1.tres")

const AMOS_CLIPS := {
	&"idle_prop": &"amos_idle",
	&"talk_nod": &"amos_talking",
	&"react_tell": &"amos_onion_bite",
}
# Contact keys in build_ual_signature_clips.py, at 30 fps.
const AMOS_BITE_FRAMES := {&"idle_prop": [53, 64, 74], &"react_tell": [48]}
const FLINT_CLIPS := {
	&"idle_prop": &"flint_tonic_idle",
	&"talk_nod": &"flint_tonic_talk",
	&"react_tell": &"flint_tonic_react",
}
const BOONE_CLIPS := {
	&"idle_prop": &"boone_idle",
	&"talk_nod": &"boone_talking",
	&"react_tell": &"boone_holster_warn",
}

var _actors: Dictionary[StringName, TownNpcActor] = {}
var _director: LivingCinemaDirector
var _hud: LivingCinemaHud
var _player: PlayerController


func setup(player_ref: PlayerController, director_ref: LivingCinemaDirector,
		hud_ref: LivingCinemaHud, is_day_town: bool, clara_rock_pivot: Node3D = null) -> void:
	_player = player_ref
	_director = director_ref
	_hud = hud_ref
	_director.set_action_handler(handle_action, can_afford)
	_director.node_entered.connect(_on_node_entered)
	_director.dialogue_started.connect(_on_dialogue_started)
	_director.dialogue_ended.connect(_on_dialogue_ended)
	if not is_day_town:
		return
	var amos := _create_actor("OldAmos", AMOS, AMOS_GRAPH, BlackCreekLayout.WELL + Vector3(1.45, 0, 0.6), 0.25,
		1.56, Vector3(0.0, 1.38, 0.22), "Поговорить со Стариком Амосом", "Talk to Old Amos")
	amos.ambient_glance_enabled = true
	amos.nervous_glances = true
	_apply_humanoid_clips(amos, AMOS_CLIPS)
	_mount_actor(&"old_amos", amos)
	amos.attach_prop(&"LeftHand", PROP_AMOS_ONION, Vector3(0.0, 0.085, 0.025), Vector3(90.0, 0.0, 0.0))
	amos.add_bite_foley(AMOS_CRUNCH, AMOS_BITE_FRAMES)

	var campaign := get_node("/root/CampaignState") as CampaignStateStore
	var at_well := campaign.day_index == 1
	var flint_position := BlackCreekLayout.WELL + Vector3(3.83, 0, 1.2) if at_well \
		else BlackCreekLayout.WAGON + Vector3(1.07, 0, -1.78)
	var flint := _create_actor("BarnabyFlint", FLINT, FLINT_GRAPH, flint_position, -1.82 if at_well else -2.35,
		1.63, Vector3(0.0, 1.46, 0.22), "Поговорить с Флинтом", "Talk to Prof. Flint")
	_apply_humanoid_clips(flint, FLINT_CLIPS)
	_mount_actor(&"barnaby_flint", flint)
	flint.attach_prop(&"LeftHand", PROP_FLINT_TONIC, Vector3(-0.032, 0.078, 0.0), Vector3(-90.0, 0.0, 0.0))

	var boone := _create_actor("SheriffBoone", BOONE, BOONE_GRAPH,
		BlackCreekLayout.MARSHAL + Vector3(-1.20, 0.30, 6.25), -0.22,
		1.66, Vector3(0.0, 1.48, 0.24), "Поговорить с Шерифом Буном", "Talk to Sheriff Boone")
	_apply_humanoid_clips(boone, BOONE_CLIPS)
	_mount_actor(&"sheriff_boone", boone)
	boone.attach_prop(&"Hips", PROP_BOONE_REVOLVER, Vector3(-0.242, -0.096, 0.223), Vector3(-18.0, 14.0, 12.0))

	var clara := _create_actor("ClaraHargrove", CLARA, CLARA_GRAPH,
		BlackCreekLayout.BOARDING + Vector3(2.55, 0.53, -4.65), -2.65,
		1.18, Vector3(0.0, 1.04, 0.20), "Поговорить с Кларой Харгроув", "Talk to Clara Hargrove")
	clara.interact_offset = Vector3(0.0, 0.86, 0.08)
	clara.interact_size = Vector3(0.84, 1.44, 0.84)
	clara.rocking_enabled = true
	clara.external_rock_pivot = clara_rock_pivot
	_mount_actor(&"clara_hargrove", clara)


func _apply_humanoid_clips(actor: TownNpcActor, clips: Dictionary) -> void:
	actor.shared_animation_library = NPC_ANIM_LIBRARY
	actor.clip_map = clips


func _create_actor(actor_name: String, model: PackedScene, graph: DialogueGraphData,
		pos: Vector3, yaw: float, eyes: float, focus: Vector3, ru: String, en: String) -> TownNpcActor:
	var actor := TownNpcActor.new()
	actor.name = actor_name
	actor.position = pos
	actor.rotation.y = yaw
	actor.model_scene = model
	actor.dialogue_graph = graph
	actor.player_camera = _player.camera
	actor.eye_height = eyes
	actor.focus_offset = focus
	actor.prompt_ru = ru
	actor.prompt_en = en
	return actor


func _mount_actor(id: StringName, actor: TownNpcActor) -> void:
	add_child(actor)
	_actors[id] = actor
	actor.interaction_requested.connect(_on_interaction_requested)


func _on_interaction_requested(actor: PSXNpcActor) -> void:
	var town_actor := actor as TownNpcActor
	_director.start_dialogue(town_actor, town_actor.dialogue_graph)


func get_actor(npc_id: StringName) -> TownNpcActor:
	return _actors.get(npc_id)


func can_afford(action_id: StringName) -> bool:
	if action_id != &"buy_flint_tonic":
		return true
	var campaign := get_tree().root.get_node_or_null("CampaignState") as CampaignStateStore
	return campaign != null and campaign.wallet_cents >= FLINT_TONIC_PRICE_CENTS


func handle_action(action_id: StringName, _choice: DialogueChoiceData) -> StringName:
	if action_id != &"buy_flint_tonic":
		return &""
	var campaign := get_tree().root.get_node_or_null("CampaignState") as CampaignStateStore
	var knowledge := get_tree().root.get_node_or_null("KnowledgeState") as KnowledgeStateStore
	if campaign == null:
		return &"tonic_no_credit"
	var bought := campaign.purchase_supply(&"flint_tonic", FLINT_TONIC_PRICE_CENTS, knowledge, &"bought_flint_tonic")
	if bought == &"already_owned":
		return &"tonic_already_owned"
	if bought != &"bought":
		return &"tonic_no_credit"
	campaign.npc_trust[&"barnaby_flint"] = int(campaign.npc_trust.get(&"barnaby_flint", 0)) + 1
	_refresh_purse_badge()
	return &"tonic_bought"


func _on_node_entered(_node_id: StringName) -> void:
	_refresh_purse_badge()


func _on_dialogue_started(actor: PSXNpcActor, _graph_id: StringName) -> void:
	var town_actor := actor as TownNpcActor
	if town_actor != null and town_actor.rocking_enabled:
		town_actor.set_dialogue_rocking_damped(true)
	_refresh_purse_badge()


func _on_dialogue_ended(actor: PSXNpcActor, _graph_id: StringName) -> void:
	var town_actor := actor as TownNpcActor
	if town_actor != null and town_actor.rocking_enabled:
		town_actor.set_dialogue_rocking_damped(false)
	_refresh_purse_badge()


func _refresh_purse_badge() -> void:
	if _hud == null:
		return
	var campaign := get_tree().root.get_node_or_null("CampaignState") as CampaignStateStore
	if campaign != null and _director != null and _director.is_active() \
			and _director.get_current_node_id() == &"pitch_offer":
		_hud.set_purse_badge(GameLocale.pick("КАРМАН: %s", "PURSE: %s") %
			CampaignStateStore.format_cents(campaign.wallet_cents))
	else:
		_hud.set_purse_badge("")


func refresh_locale() -> void:
	for actor in _actors.values():
		actor.refresh_locale()
	_refresh_purse_badge()
