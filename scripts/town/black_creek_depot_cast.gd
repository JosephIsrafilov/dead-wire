extends Node3D
## Separate from the original four street residents; day watch only.

const ACTOR := preload("res://scripts/town/foundation_named_actor.gd")

static func mount(world: BlackCreekExteriorController, director: LivingCinemaDirector) -> void:
	var cast := new()
	cast.name = "BlackCreekDepotCast"
	world.add_child(cast)
	cast._add_actor(world, director, "JedMercer", &"jed", Vector3(0.56,0.30,2.98), 0.18)

func _add_actor(world: BlackCreekExteriorController, director: LivingCinemaDirector, title: String,
		role: StringName, local_position: Vector3, yaw: float) -> void:
	var actor := ACTOR.new()
	actor.name = title
	actor.role = role
	actor.director = director
	actor.world_blocked = world.is_world_view_blocked
	actor.player_camera = world.player.camera
	actor.position = TownArchitectureBuilder.DEPOT_ORIGIN + local_position
	actor.rotation.y = yaw
	add_child(actor)

func refresh_locale() -> void:
	for actor in get_children():
		actor.refresh_locale()
