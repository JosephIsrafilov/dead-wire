class_name LivingCinemaDirector
extends Node

signal dialogue_started(actor: PSXNpcActor, graph_id: StringName)
signal node_entered(node_id: StringName)
signal choice_selected(choice_id: StringName)
signal dialogue_ended(actor: PSXNpcActor, graph_id: StringName)

const CAMERA_SECONDS := 0.35
const REVEAL_RATE := TextPacing.DIALOGUE_CHARS_PER_SEC
const MAX_ROUTER_HOPS := 8
const GLASS_CONTACT_SECONDS := 0.42
const GLASS_CLINK := [
	preload("res://audio/sfx/foley/cup_clink.wav"),
	preload("res://audio/sfx/foley/cup_clink_2.wav"),
	preload("res://audio/sfx/foley/cup_clink_3.wav"),
]
const GLASS_THUD := [
	preload("res://audio/sfx/foley/bottle_knock.wav"),
	preload("res://audio/sfx/foley/bottle_knock_2.wav"),
]
const CLOTH := preload("res://audio/sfx/foley/cloth_rustle.wav")
const MOVE_CHOICE := preload("res://audio/sfx/foley/key_click.wav")
const PICK_CHOICE := preload("res://audio/sfx/foley/paper_turn.wav")

enum Phase { IDLE, PAUSE_HOLD, REVEALING, READY }

var _player: PlayerController
var _hud: LivingCinemaHud
var _pause_menu: PauseMenu
var _interaction: InteractionController
var _world: WorldStateStore
var _knowledge: KnowledgeStateStore
var _campaign: CampaignStateStore
var _actor: PSXNpcActor
var _graph: DialogueGraphData
var _node: DialogueNodeData
var _choices: Array[DialogueChoiceData] = []
var _phase := Phase.IDLE
var _pause_remaining := 0.0
var _pause_elapsed := 0.0
var _reveal_time := 0.0
var _visible_chars := 0
var _line := ""
var _beat_pending := false
var _action_handler: Callable
var _can_afford: Callable
var _visited: Dictionary[StringName, bool] = {}
var _selected := 0
var _opened_frame := -1
var _instant_frame := false
var _camera_tween: Tween
var _glass_contact: Tween
var _frame_delta := Vector2.ZERO
var _framing_offset := Vector2.ZERO
var _voice_foley: AudioStreamPlayer
var _choice_foley: AudioStreamPlayer

func configure(player_ref: PlayerController, hud_ref: LivingCinemaHud, pause_ref: PauseMenu = null) -> void:
	_player = player_ref
	_hud = hud_ref
	_pause_menu = pause_ref
	_interaction = _player.get_node_or_null("InteractionController") as InteractionController
	_world = get_node("/root/WorldState") as WorldStateStore
	_knowledge = get_node("/root/KnowledgeState") as KnowledgeStateStore
	_campaign = get_node("/root/CampaignState") as CampaignStateStore
	if DisplayServer.get_name() != "headless":
		_voice_foley = _create_foley()
		_choice_foley = _create_foley()

func set_action_handler(handler: Callable, can_afford := Callable()) -> void:
	_action_handler = handler
	_can_afford = can_afford

func start_dialogue(actor: PSXNpcActor, graph: DialogueGraphData, instant_frame: bool = false) -> bool:
	if is_active() or actor == null or graph == null or _player == null:
		return false
	if _player.is_movement_locked or _player.seated_station_mode or get_tree().paused:
		return false
	var entry := _resolve_node(graph, graph.resolve_entry_node_id(_world, _knowledge))
	if entry == null:
		return false
	_actor = actor
	_graph = graph
	_opened_frame = Engine.get_process_frames()
	_instant_frame = instant_frame
	_player.set_walk_locked(true)
	_interaction.is_ui_blocked = true
	_interaction.refresh_prompt()
	_frame_actor()
	_actor.set_look_target_override(_player.camera.global_position)
	_present_node(entry)
	dialogue_started.emit(_actor, _graph.graph_id)
	node_entered.emit(entry.node_id)
	return true

func _frame_actor() -> void:
	if _camera_tween != null:
		_camera_tween.kill()
	var toward := _actor.get_dialogue_focus_point() - _player.head.global_position
	var start := Vector2(_player.rotation.y, _player.head.rotation.x)
	var yaw := atan2(-toward.x, -toward.z)
	var pitch := atan2(toward.y, Vector2(toward.x, toward.z).length())
	_frame_delta = Vector2(angle_difference(start.x, yaw), pitch - start.y)
	_framing_offset = Vector2.ZERO
	var initial_fov := _player.camera.fov
	var target_fov := minf(57.0, _player.base_fov - 8.0)
	if _instant_frame:
		_apply_frame(1.0, start, initial_fov, target_fov)
		return
	_apply_frame(0.0, start, initial_fov, target_fov)
	_camera_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_camera_tween.tween_method(_apply_frame.bind(start, initial_fov, target_fov), 0.0, 1.0, CAMERA_SECONDS)

func _apply_frame(weight: float, start: Vector2, initial_fov: float, target_fov: float) -> void:
	var offset := _frame_delta * weight
	var step := offset - _framing_offset
	_framing_offset = offset
	_player.rotation.y += step.x
	_player.head.rotation.x += step.y
	_player.set_yaw_limit(start.x + offset.x, deg_to_rad(12.0))
	_player.set_pitch_limit(start.y + offset.y, deg_to_rad(10.0))
	_player.set_dialogue_fov(lerpf(initial_fov, target_fov, weight))

func end_dialogue(instant_restore: bool = false) -> void:
	if not is_active():
		return
	var actor := _actor
	var graph_id := _graph.graph_id
	_phase = Phase.IDLE
	_actor = null
	_graph = null
	_node = null
	_choices.clear()
	actor.clear_look_target_override()
	actor.clear_speaking_beat()
	_player.clear_yaw_limit()
	_player.clear_pitch_limit()
	_player.set_walk_locked(false)
	_interaction.is_ui_blocked = false
	_interaction.refresh_prompt()
	_hud.clear_and_hide()
	if _glass_contact != null:
		_glass_contact.kill()
	if _camera_tween != null:
		_camera_tween.kill()
	if instant_restore or _instant_frame:
		_player.clear_dialogue_fov()
	else:
		_camera_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_camera_tween.tween_method(
			_player.set_dialogue_fov, _player.camera.fov, _player.base_fov, CAMERA_SECONDS
		)
		_camera_tween.tween_callback(_player.clear_dialogue_fov)
	dialogue_ended.emit(actor, graph_id)

func _resolve_node(graph: DialogueGraphData, id: StringName) -> DialogueNodeData:
	for hop in range(MAX_ROUTER_HOPS + 1):
		var node := graph.get_node_by_id(id)
		if node == null or not node.is_router():
			return node
		if hop == MAX_ROUTER_HOPS:
			break
		id = graph.resolve_router_target(node, _world, _knowledge)
	return null

func _go_to(id: StringName) -> void:
	var next := _resolve_node(_graph, id)
	if next == null:
		end_dialogue()
		return
	_present_node(next)
	node_entered.emit(next.node_id)

func _present_node(node: DialogueNodeData) -> void:
	_node = node
	_selected = 0
	_visible_chars = 0
	_reveal_time = 0.0
	_beat_pending = false
	_pause_elapsed = 0.0
	_pause_remaining = node.pause_before
	_apply_effects(node.grant_knowledge, node.rapport_delta)
	_choices = _graph.filter_choices(node, _world, _knowledge)
	if not node.actor_cue.is_empty():
		if _actor.animation_player != null and _actor.animation_player.current_animation == node.actor_cue:
			_actor.animation_player.seek(0.0)
		_actor.play_cue(node.actor_cue)
	_play_actor_foley(node.sfx_cue, node.actor_cue == &"react_tell")
	_hud.show_pause_beat(node.cinematic_bars)
	if _pause_remaining > 0.0:
		_phase = Phase.PAUSE_HOLD
	else:
		_show_line()

func _show_line() -> void:
	_phase = Phase.REVEALING
	_speaking_beat()
	refresh_locale()

func refresh_locale() -> void:
	if not is_active() or _phase == Phase.PAUSE_HOLD:
		return
	_line = _node.localized_text()
	_hud.show_line(_graph.speaker_for(_node), _line, _phase == Phase.READY, _node.cinematic_bars)
	if _phase == Phase.READY:
		_show_ready_controls()
	else:
		_visible_chars = mini(_visible_chars, _line.length())
		_hud.set_visible_chars(_visible_chars)

func _show_ready_controls() -> void:
	var items: Array[Dictionary] = []
	for choice in _choices:
		items.append({
			"text": choice.localized_text(),
			"silent": choice.is_silent_action,
			"visited": _visited.has(choice.topic_key),
			"unaffordable": _can_afford.is_valid() and not bool(_can_afford.call(choice.action_id)),
		})
	_hud.show_choices(items, _selected)
	_hud.set_advance_hint_visible(items.is_empty())

func _process(delta: float) -> void:
	if is_active():
		_actor.set_look_target_override(_player.camera.global_position)
		_advance_time(delta)

func _advance_time(seconds: float) -> void:
	if _phase == Phase.PAUSE_HOLD:
		_pause_elapsed += seconds
		_pause_remaining -= seconds
		if _pause_remaining > 0.0:
			return
		seconds = -_pause_remaining
		_show_line()
	if _phase == Phase.REVEALING:
		_reveal_time += seconds
		while _reveal_time >= 1.0 / REVEAL_RATE:
			_reveal_time -= 1.0 / REVEAL_RATE
			if _visible_chars >= _line.length():
				skip_to_ready()
				return
			var glyph := _line.unicode_at(_visible_chars)
			_visible_chars += 1
			if _beat_pending and glyph not in [32, 44, 46, 63, 33, 8212, 8230]:
				_beat_pending = false
				_speaking_beat()
			match glyph:
				44, 8212:
					_reveal_time -= 0.14
					_beat_pending = true
				8230:
					_reveal_time -= 0.38
					_beat_pending = true
				46:
					if _line.substr(_visible_chars - 1, 3) == "...":
						_visible_chars += 2
						_reveal_time -= 0.38
					else:
						_reveal_time -= 0.26
					_beat_pending = true
				63, 33:
					_reveal_time -= 0.26
					_beat_pending = true
		_hud.set_visible_chars(_visible_chars)

func _speaking_beat() -> void:
	_actor.pulse_speaking_beat(&"heavy" if _node.cinematic_bars else &"clause")

func _unhandled_input(event: InputEvent) -> void:
	if not is_active() or Engine.get_process_frames() == _opened_frame:
		return
	if is_instance_valid(_pause_menu) and _pause_menu.is_paused:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		match key:
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6:
				if _phase == Phase.READY and not _choices.is_empty():
					get_viewport().set_input_as_handled()
					select_choice_index(key - KEY_1)
			KEY_W, KEY_UP, KEY_S, KEY_DOWN:
				if _phase == Phase.READY and not _choices.is_empty():
					get_viewport().set_input_as_handled()
					var step := -1 if key in [KEY_W, KEY_UP] else 1
					_selected = posmod(_selected + step, _choices.size())
					_hud.set_selected_choice(_selected)
					_play_foley(_choice_foley, MOVE_CHOICE, -18.0)
			KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
				_accept_input()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			_accept_input()

func _accept_input() -> void:
	get_viewport().set_input_as_handled()
	match _phase:
		Phase.PAUSE_HOLD:
			if _pause_elapsed >= 0.30:
				_show_line()
		Phase.REVEALING:
			skip_to_ready()
		Phase.READY:
			if _choices.is_empty():
				_go_to(_node.next_node_id)
			else:
				select_choice_index(_selected)

func _apply_effects(facts: Array[StringName], rapport_delta: int) -> void:
	for fact in facts:
		_knowledge.learn(fact)
	if rapport_delta == 0:
		return
	if _graph.npc_id == &"silas_vance":
		_campaign.bartender_rapport += rapport_delta
	var trust: int = _campaign.npc_trust.get(_graph.npc_id, 0)
	_campaign.npc_trust[_graph.npc_id] = trust + rapport_delta

func _create_foley() -> AudioStreamPlayer:
	var sound := AudioStreamPlayer.new()
	sound.bus = &"Foley" if AudioServer.get_bus_index(&"Foley") >= 0 else &"Master"
	add_child(sound)
	return sound

func _play_actor_foley(cue: StringName, has_glass_contact: bool) -> void:
	if _voice_foley == null:
		return
	if _glass_contact != null:
		_glass_contact.kill()
	match cue:
		&"glass_clink":
			_play_foley(_voice_foley, GLASS_CLINK.pick_random(), -14.0, randf_range(0.92, 1.05))
		&"cloth_wipe":
			_play_foley(_voice_foley, CLOTH, -15.0, randf_range(0.94, 1.04))
		&"glass_thud":
			var play_thud := _play_foley.bind(
				_voice_foley, GLASS_THUD.pick_random(), -8.0, randf_range(0.76, 0.84)
			)
			if has_glass_contact:
				_voice_foley.stop()
				_glass_contact = create_tween()
				_glass_contact.tween_interval(GLASS_CONTACT_SECONDS)
				_glass_contact.tween_callback(play_thud)
			else:
				play_thud.call()

func _play_foley(sound: AudioStreamPlayer, stream: AudioStream, db: float, pitch: float = 1.0) -> void:
	if sound != null:
		sound.stream = stream
		sound.volume_db = db
		sound.pitch_scale = pitch
		sound.play()

func is_active() -> bool:
	return _phase != Phase.IDLE

func get_current_node_id() -> StringName:
	return _node.node_id if _node != null else &""

func get_phase_name() -> StringName:
	return StringName(Phase.keys()[_phase])

func advance_time_for_test(seconds: float) -> void:
	if not get_tree().paused:
		_advance_time(seconds)

func skip_to_ready() -> void:
	if _phase == Phase.PAUSE_HOLD:
		_show_line()
	if _phase != Phase.REVEALING:
		return
	_phase = Phase.READY
	_hud.set_visible_chars(-1)
	_show_ready_controls()

func select_choice_index(idx: int) -> bool:
	if _phase != Phase.READY or idx < 0 or idx >= _choices.size():
		return false
	var choice := _choices[idx]
	var destination := choice.next_node_id
	if not choice.action_id.is_empty() and _action_handler.is_valid():
		var override: Variant = _action_handler.call(choice.action_id, choice)
		if override is StringName and not override.is_empty():
			destination = override
	if not choice.topic_key.is_empty():
		_visited[choice.topic_key] = true
	_apply_effects(choice.grant_knowledge, choice.rapport_delta)
	if not choice.on_select_cue.is_empty():
		_actor.play_cue(choice.on_select_cue)
	_play_foley(_choice_foley, PICK_CHOICE, -16.0)
	choice_selected.emit(choice.choice_id)
	_go_to(destination)
	return true

func jump_to_node_for_capture(node_id: StringName) -> void:
	if is_active():
		_go_to(node_id)
