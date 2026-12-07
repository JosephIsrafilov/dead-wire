extends "res://scripts/town/foundation_interior.gd"

const FITTINGS := preload("res://scripts/town/crane_clinic_furnishings.gd")
const CASEBOOK := preload("res://data/town/crane_medical_casebook_1885.tres")

func _ready() -> void:
	mount(FITTINGS)
	target("CraneCasebook1885", FITTINGS.CASEBOOK, Vector3(0.53,0.17,0.42),
		"Прочесть медкнигу Крейна 1885 г.", "Read Crane's 1885 Casebook",
		read_document.bind(CASEBOOK, &"read_crane_casebook_1885"))
	target("WaterVials1885", FITTINGS.VIALS, Vector3(0.61,0.42,0.65), "Осмотреть пробы воды", "Inspect the Water Samples",
		inspect.bind("У каждой склянки на дне рыжая полоса. На пробках — октябрь восемьдесят пятого.",
			"A russet line in the bottom of every vial. The corks say October of eighty-five.",
			&"inspected_crane_water_vials"))
	target("ApothecaryCabinet", FITTINGS.CABINET, Vector3(0.40,1.41,1.55),
		"Осмотреть аптечный шкаф", "Inspect the Apothecary Cabinet",
		inspect.bind("На синих склянках ярлыки выцвели. Дозы ещё можно разобрать.",
			"The labels on the blue bottles have faded. I can still make out the doses.",
			&"inspected_crane_apothecary"))
	target("CoveredCouch", FITTINGS.COUCH, Vector3(0.92,0.37,1.61),
		"Осмотреть накрытую кушетку", "Inspect the Draped Couch",
		inspect.bind("Простыня пожелтела на сгибах. Кто-то накрыл кушетку, чтобы вернуться.",
			"The sheet has yellowed at the folds. Whoever covered the couch meant to come back.",
			&"inspected_crane_couch"))
	target("ClinicExit", FITTINGS.EXIT, Vector3(1.19,2.24,0.20), "Выйти на крыльцо врачебницы",
		"Step Out onto the Clinic Porch", leave.bind(&"clinic_porch"))
	refresh_locale()
