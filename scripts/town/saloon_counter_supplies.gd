extends RefCounted

static func mount(saloon: Node3D) -> void:
	var stand := preload("res://scripts/town/town_supply_stands.gd").new()
	stand.name = "SaloonCounterSupplies"
	stand.position = Vector3(0.18, 1.07, 3.52)
	stand.counter_tobacco = true
	stand.blocked = func() -> bool: return saloon.is_world_view_blocked() or saloon._dialogue.is_active()
	stand.thoughts = saloon.thoughts
	saloon.add_child(stand)
