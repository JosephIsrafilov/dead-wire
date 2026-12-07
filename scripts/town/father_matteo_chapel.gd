extends "res://scripts/town/foundation_named_actor.gd"

func _ready() -> void:
	role = &"matteo"
	var chapel := get_parent()
	player_camera = chapel.get_node("Player/Head/Camera3D") as Camera3D
	director = chapel.get_node("LivingCinemaDirector") as LivingCinemaDirector
	world_blocked = chapel.is_world_view_blocked
	super._ready()
