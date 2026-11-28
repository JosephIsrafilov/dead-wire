class_name SaloonDrinkCatalog
extends Resource

@export var drinks: Array[SaloonDrinkData] = []

func get_drink(id: StringName) -> SaloonDrinkData:
	for drink in drinks:
		if drink.drink_id == id:
			return drink
	return null
