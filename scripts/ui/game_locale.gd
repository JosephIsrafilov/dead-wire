class_name GameLocale
extends RefCounted

## Central RU / EN localization helper for UI, documents, prompts and wire
## glosses. Defaults to Russian ("ru") unless GameSettings overrides it.

const LANG_RU := "ru"
const LANG_EN := "en"
const SUPPORTED := [LANG_RU, LANG_EN]

const WIRE_GLOSSES_RU: Dictionary = {
	"BC TRAIN 17 CLEAR EAST": "БЛЭК-КРИК: ПОЕЗД 17 — ПРОПУСТИТЬ НА ВОСТОК",
	"BC FREIGHT 71 EAST": "БЛЭК-КРИК: ТОВАРНЫЙ 71 — НА ВОСТОК",
	"MJ WATER": "МДЖ: ВОДА",
	"DN TO RS 17 ON TIME AUDITOR": "ДАНМОР → РЕДСТОУН: 17 ПО РАСПИСАНИЮ, РЕВИЗОР",
	"DN RS 17 TIME AUD": "ДАНМОР → РЕДСТОУН: 17 ПО РАСПИСАНИЮ, РЕВИЗОР",
	"RS TO DN 4 DEAD WHO KEYED MJ": "РЕДСТОУН → ДАНМОР: 4-Я ЛИНИЯ МЕРТВА, КТО СТУЧАЛ С МДЖ",
	"RS DN 4 DEAD WHO MJ": "РЕДСТОУН → ДАНМОР: 4-Я ЛИНИЯ МЕРТВА, КТО СТУЧАЛ С МДЖ",
	"WHERE IS 17": "ГДЕ 17-Й",
	"71 CLEARED": "71-Й ПРОПУЩЕН",
	"SAID WHAT": "ЧТО ПЕРЕДАЛИ",
	"WATER TO HAND": "ВОДА В РУКИ",
	"WHAT IS WATCHER": "КТО ТАКОЙ СМОТРЯЩИЙ",
	"LINE CLOSED": "ЛИНИЯ ЗАКРЫТА",
	"GN": "СПОКОЙНОЙ НОЧИ (КОНЕЦ СМЕНЫ)",
	"OS 17": "ОТМЕТЬТЕ 17-Й",
	"GO": "СЛУШАЮ",
	"CR CR": "ВЫЗОВ БЛЭК-КРИК",
}

const WIRE_GLOSSES_EN: Dictionary = {
	"BC TRAIN 17 CLEAR EAST": "Black Creek: Clear Passenger No. 17 East",
	"BC FREIGHT 71 EAST": "Black Creek: Freight No. 71 heading East",
	"MJ WATER": "Mine Junction (Line 4): WATER",
	"DN TO RS 17 ON TIME AUDITOR": "Dunmore → Redstone: No. 17 on time, auditor aboard",
	"DN RS 17 TIME AUD": "Dunmore → Redstone: No. 17 on time, auditor aboard",
	"RS TO DN 4 DEAD WHO KEYED MJ": "Redstone → Dunmore: Line 4 is dead, who keyed MJ?",
	"RS DN 4 DEAD WHO MJ": "Redstone → Dunmore: Line 4 is dead, who keyed MJ?",
	"WHERE IS 17": "Where is Train 17?",
	"71 CLEARED": "71 cleared onto main line",
	"SAID WHAT": "Say again — what word?",
	"WATER TO HAND": "WATER acknowledged",
	"WHAT IS WATCHER": "What is WATCHER?",
	"LINE CLOSED": "Line closed for the watch",
	"GN": "Good night — end of watch",
	"OS 17": "Report Train 17 passed",
	"GO": "Go ahead — listening",
	"CR CR": "Calling Black Creek Station",
}

static var _cached_lang: String = ""
static var _test_override: String = ""

static func current() -> String:
	if not _test_override.is_empty():
		return _test_override
	if _cached_lang.is_empty():
		_cached_lang = _normalize(GameSettings.load_settings().language)
	return _cached_lang

static func is_ru() -> bool:
	return current() == LANG_RU

static func set_language(lang: String) -> void:
	_cached_lang = _normalize(lang)

static func lock_language_for_test(lang: String) -> void:
	_test_override = _normalize(lang)
	_cached_lang = _test_override

static func clear_test_override() -> void:
	_test_override = ""
	_cached_lang = ""

static func has_test_override() -> bool:
	return not _test_override.is_empty()

static func reload() -> void:
	_cached_lang = ""

static func pick(ru_text: String, en_text: String) -> String:
	return ru_text if is_ru() else en_text

static func wire_gloss_ru(wire_text: String) -> String:
	var key := wire_text.strip_edges().to_upper()
	if WIRE_GLOSSES_RU.has(key):
		return String(WIRE_GLOSSES_RU[key])
	return ""

static func _watch_gloss(key: String) -> String:
	match key:
		"BC TRAIN 17 ON TIME EAST":
			return pick("Поезд 17 по расписанию, на восток", "Train 17 on time, eastbound")
		"RS DN WORK 14 WEST":
			return pick("Редстоун — Данмору: рабочий 14 вышел на запад", "Redstone to Dunmore: Work Extra 14 out west")
		"DN RS 14 IN":
			return pick("Данмор — Редстоуну: 14 прибыл, перегон свободен", "Dunmore to Redstone: 14 in, block clear")
		"BC MAIL 1 EAST":
			return pick("Почтовый 1, на восток", "Mail No. 1, eastbound")
		"MJ ORE 4 CLEAR EAST":
			return pick("MJ: пропустить рудный 4 на восток", "MJ: Clear Ore No. 4 east")
		"DN SAYS HOLD MJ DEAD":
			return pick("Данмор: держать. Ветка MJ отключена", "Dunmore says hold. MJ is dead")
		"DN BC HOLD ALL":
			return pick("Данмор — Блэк-Крику: задержать все поезда", "Dunmore to Black Creek: Hold all trains")
		"BC SLEEPING":
			return pick("Блэк-Крик спит", "Black Creek is sleeping")
		"BC TRAIN 14 CLEAR EAST":
			return pick("Блэк-Крик: пропустить поезд 14 на восток", "Black Creek: Clear Train 14 east")
		"MJ FREIGHT 71 CLEAR EAST":
			return pick("MJ: пропустить товарный 71 на восток", "MJ: Clear Freight 71 east")
		"DN LINE 4 DEAD", "LINE 4 IS DEAD":
			return pick("Линия 4 мертва", "Line 4 is dead")
		"WHERE IS 14":
			return pick("Где 14-й?", "Where is Train 14?")
		"WHO SENT MJ":
			return pick("Кто передал MJ?", "Who sent MJ?")
		"DN RS 14 ON TIME":
			return pick("Данмор → Редстоун: 14-й по расписанию", "Dunmore → Redstone: 14 on time")
		"RS DN MJ WIRE HUMS":
			return pick("Редстоун → Данмор: провод MJ гудит", "Redstone → Dunmore: MJ wire hums")
		"NOTED STAY BY":
			return pick("Принято. Оставайтесь у аппарата", "Noted. Stand by")
		"OS 14":
			return pick("Отметьте проход 14-го", "Report Train 14 passed")
	return ""

static func wire_gloss(wire_text: String) -> String:
	var key := wire_text.strip_edges().to_upper()
	var watch := _watch_gloss(key)
	if not watch.is_empty():
		return watch
	if is_ru():
		return String(WIRE_GLOSSES_RU.get(key, ""))
	return String(WIRE_GLOSSES_EN.get(key, ""))

static func _normalize(lang: String) -> String:
	var clean := lang.strip_edges().to_lower()
	return clean if clean in SUPPORTED else LANG_RU

static func refresh_office_locale(office: Node) -> void:
	if office == null:
		return
	for node_path in [
		"SeatedStationController", "TimetableCard", "OperatorCard", "DispatchLedger",
		"DutySheet", "Bookcase/BookshelfInspect", "RoutingBoard", "CopyCommitDesk",
		"MorseReferenceCard", "DawnEvidence", "ServiceShutterEvent", "LampLife",
		"DeskAmendment", "ShiftDirector", "SouthDoor/DoorController", "StationGalvanometer", "TrackBlockBoard",
		"DispatcherCitationNotice", "KeyRhythmIndicator", "TrainSheetLog",
		"TelegraphSessionController/TapeRegister", "RoomPropsInteract", "WindowGlassMirror", "NightGuidance",
	]:
		var n := office.get_node_or_null(node_path)
		if n != null and n.has_method("refresh_locale"):
			n.refresh_locale()
	var roster := office.get_node_or_null("OfficeStorytellingProps/DutyRosterText") as Label3D
	if roster != null:
		roster.text = pick("НОЧНОЙ НАРЯД\n23:00 — 06:00", "NIGHT ORDERS\n11 P.M. — 6 A.M.")
	var lean_act := office.get_node_or_null("DeskSetup/LeanAtWindow") as Interactable
	if lean_act != null:
		lean_act.prompt_text = pick("Прильнуть к стеклу", "Lean to the Glass")

static func open_doc(viewer: Node, doc_id: String, body: String, extra_footer: String = "") -> void:
	if viewer == null:
		return
	var title := ""
	var footer := ""
	match doc_id:
		"morse_reference":
			title = pick("АМЕРИКАНСКАЯ АЗБУКА МОРЗЕ (1890)", "AMERICAN MORSE CODE (1890)")
			footer = pick("[E / Esc / ПКМ] Отложить справочник", "[E / Esc] Put Down Reference Card")
		"dispatch_ledger":
			title = pick("СТАНЦИЯ БЛЭК-КРИК — ЖУРНАЛ СМЕНЫ", "BLACK CREEK STATION — DISPATCH LEDGER")
			footer = pick("[E / Esc / ПКМ] Отложить журнал", "[E / Esc] Put Down Ledger")
		"duty_sheet":
			title = pick("НОЧНОЙ НАРЯД", "NIGHT ORDERS")
			footer = pick("[E / Esc / ПКМ] Отложить", "[E / Esc] Put Down")
		"bookshelf":
			title = pick("БЛЭК-КРИК — КНИГИ УЧАСТКА", "BLACK CREEK — DIVISION VOLUMES")
			footer = pick("[E / Esc / ПКМ] Отложить том", "[E / Esc] Put Down the Volumes")
		"dawn_evidence":
			title = pick("БЛЭК-КРИК — ПЕРЕДАЧА СМЕНЫ", "BLACK CREEK — NIGHT HANDOVER")
			footer = pick("[E / Esc / ПКМ] Отложить передачу смены", "[E / Esc] Put Down the Night Handover")
		"division_map":
			title = pick("КАРТА УЧАСТКА — РЕВИЗИЯ 1885", "EAST DIVISION MAP — REV. 1885")
			footer = pick("[E / Esc / ПКМ] Отойти от карты", "[E / Esc] Step Back")
		"wall_notices":
			title = pick("ДОСКА ОБЪЯВЛЕНИЙ", "STATION NOTICEBOARD")
			footer = pick("[E / Esc / ПКМ] Отойти от доски", "[E / Esc] Step Back")
		_:
			title = pick("НОЧНАЯ КОПИЯ — Э. КРЕЙН", "NIGHT COPY — E. CRANE")
			footer = extra_footer if not extra_footer.is_empty() else pick("[E / Esc / ПКМ] Отложить", "[E / Esc] Put Down")
	viewer.call("open_document", doc_id, title, body, footer)
