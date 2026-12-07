extends "res://scripts/town/foundation_interior.gd"

const FITTINGS := preload("res://scripts/town/chronicle_print_furnishings.gd")
const ARCHIVE := preload("res://data/town/chronicle_archive_oct1885.tres")
const NOTES := preload("res://data/town/bellamy_editorial_notes.tres")

func _ready() -> void:
	mount(FITTINGS)
	target("HandPress", FITTINGS.PRESS, Vector3(1.08,1.02,0.90), "Провернуть маховик пресса", "Turn the Press Flywheel",
		_turn_press)
	target("OctoberArchive1885", FITTINGS.ARCHIVE, Vector3(0.57,0.35,0.57),
		"Прочесть подшивку за октябрь 1885 г.", "Read the October 1885 Archive",
		read_document.bind(ARCHIVE, &"read_chronicle_archive_oct1885"))
	target("BellamyNotes", FITTINGS.EDITOR, Vector3(0.52,0.20,0.43), "Прочесть заметки Беллами", "Read Bellamy's Notes",
		read_document.bind(NOTES, &"read_bellamy_editorial_notes"))
	target("LooseFloorboard", FITTINGS.FLOORBOARD, Vector3(0.29,0.105,0.94),
		"Осмотреть расшатанную половицу", "Inspect the Loose Floorboard",
		inspect.bind("Край доски приподымается. От пресса, должно быть, разболталась.",
			"The board lifts at one edge. The press must have shaken it loose.", &"noticed_chronicle_loose_board"))
	target("ChronicleExit", FITTINGS.EXIT, Vector3(1.20,2.26,0.20), "Выйти из типографии", "Step Out of the Print Shop",
		leave.bind(&"chronicle_porch"))
	refresh_locale()

func _turn_press() -> void:
	furnishings.cycle_press()
	inspect("Маховик едва поддаётся. От валика ещё пахнет краской.",
		"The flywheel barely moves. The roller still smells of ink.", &"inspected_chronicle_hand_press")
