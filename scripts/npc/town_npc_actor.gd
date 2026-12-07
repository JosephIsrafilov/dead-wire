class_name TownNpcActor
extends PSXNpcActor
## Reusable standing town NPC with a body blocker and dialogue area.

@export var dialogue_graph: DialogueGraphData
@export var body_collider_enabled := true
@export var interact_size := Vector3(0.76, 1.56, 0.62)
@export var interact_offset := Vector3(0.0, 0.96, 0.08)
@export var rocking_enabled := false
@export var rocker_radius := 0.85
@export var rocker_period := 4.4
@export var rocker_angle_deg := 3.0
@export var dialogue_rocker_angle_deg := 1.0
@export var external_rock_pivot: Node3D = null

var body_collider: StaticBody3D = null
var _rock_pivot: Node3D = null
var _rock_phase := 0.0
var _rock_amp_current := 0.0
var _rock_amp_target := 0.0
var _dialogue_damped := false


func _ready() -> void:
	ambient_glance_enabled = true
	super._ready()
	if rocking_enabled:
		_setup_rock_pivot()
	if body_collider_enabled:
		body_collider = StaticBody3D.new()
		body_collider.name = "NpcBodyCollision"
		body_collider.collision_layer = 4
		body_collider.collision_mask = 0
		body_collider.position = Vector3(0.0, 0.81, 0.0)
		var body_shape := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.28
		capsule.height = 1.62
		body_shape.shape = capsule
		body_collider.add_child(body_shape)
		add_child(body_collider)

	interactable = Interactable.new()
	interactable.name = "NpcInteraction"
	interactable.collision_layer = 2
	interactable.collision_mask = 0
	interactable.position = interact_offset
	var area_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = interact_size
	area_shape.shape = box
	interactable.add_child(area_shape)
	add_child(interactable)
	interactable.interacted.connect(_on_interacted)
	refresh_locale()


func _on_interacted() -> void:
	if not interaction_requested.has_connections():
		play_cue(&"talk_nod")
	interaction_requested.emit(self)


func _process(delta: float) -> void:
	super._process(delta)
	if not rocking_enabled or _rock_pivot == null:
		return
	var period := maxf(rocker_period, 0.1)
	_rock_phase = fposmod(_rock_phase + delta * TAU / period, TAU)
	var blend := 1.0 - exp(-5.0 * maxf(delta, 0.0))
	_rock_amp_current = lerpf(_rock_amp_current, _rock_amp_target, blend)
	var theta := deg_to_rad(_rock_amp_current) * sin(_rock_phase)
	_apply_rock_transform(_rock_pivot, theta)
	if is_instance_valid(external_rock_pivot):
		_apply_rock_transform(external_rock_pivot, theta)


func set_dialogue_rocking_damped(active: bool) -> void:
	_dialogue_damped = active
	_rock_amp_target = dialogue_rocker_angle_deg if active else rocker_angle_deg


func get_rock_pivot() -> Node3D:
	return _rock_pivot


func _setup_rock_pivot() -> void:
	_rock_amp_target = dialogue_rocker_angle_deg if _dialogue_damped else rocker_angle_deg
	_rock_amp_current = _rock_amp_target
	var model := get_node_or_null("Model") as Node3D
	if model == null:
		return
	_rock_pivot = Node3D.new()
	_rock_pivot.name = "ModelRockPivot"
	_rock_pivot.position = Vector3(0.0, rocker_radius, 0.0)
	add_child(_rock_pivot)
	remove_child(model)
	model.position = Vector3(0.0, -rocker_radius, 0.0)
	_rock_pivot.add_child(model)
	if animation_player != null and not animation_player.is_playing() and animation_player.has_animation(&"idle_prop"):
		animation_player.play(&"idle_prop", 0.0)


func _apply_rock_transform(pivot: Node3D, theta: float) -> void:
	pivot.rotation.x = theta
	pivot.position.z = rocker_radius * theta
