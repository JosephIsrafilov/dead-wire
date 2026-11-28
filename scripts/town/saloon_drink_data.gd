class_name SaloonDrinkData
extends Resource

@export var drink_id: StringName
@export var label_ru: String
@export var label_en: String
@export var price_cents: int
@export var accepts_token: bool
@export var intoxication_delta: float
@export var rapport_delta: int
@export var vessel_kind: StringName
@export var served_node_id: StringName

func localized_label() -> String:
	return GameLocale.pick(label_ru, label_en)
