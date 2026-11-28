extends PSXNpcActor
## Copper Mule host and entry point for his Day 1 conversation.

@export var dialogue_graph: DialogueGraphData = preload("res://data/dialogue/silas_day1.tres")

func _ready() -> void:
	ambient_glance_enabled = true
	prompt_ru = "Поговорить с Сайласом"
	prompt_en = "Talk to Silas"
	super._ready()
	interactable = Interactable.new()
	interactable.name = "SilasCounterInteraction"
	interactable.collision_layer = 2
	interactable.collision_mask = 0
	# A hall-facing area above the solid cap, within 2.7 m of the foot rail.
	interactable.position = Vector3(0, 1.42, 0.90)
	var volume := BoxShape3D.new()
	volume.size = Vector3(0.85, 0.62, 0.24)
	var shape := CollisionShape3D.new()
	shape.shape = volume
	interactable.add_child(shape)
	add_child(interactable)
	interactable.interacted.connect(_acknowledge_player)
	refresh_locale()

func _acknowledge_player() -> void:
	if not interaction_requested.has_connections():
		play_cue(&"talk_nod")
	interaction_requested.emit(self)
