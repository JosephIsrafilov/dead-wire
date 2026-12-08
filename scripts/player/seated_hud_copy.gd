class_name SeatedHudCopy
extends RefCounted

## Duty strip copy for the 4-view seated workstation, separated to keep
## SeatedStationController focused on view/cursor orchestration.

static func duty_texts(
	office: M1OfficeController, current_view: int, view_enum: Variant
) -> Dictionary:
	var primary := GameLocale.pick("ДЕЖУРСТВО — Следите за линией и окном", "STAND BY — Watch the wire and the yard")
	var sub := ""
	if office == null:
		return {"primary": primary, "sub": sub, "rail": ""}

	var director := office.shift_director
	var slot := director.get_slot_index() if director != null else -1
	var session := office.session_controller
	var phase := director.get_phase() if director != null else ShiftDirector.Phase.PRE_SHIFT
	var booked := teaches_booked_traffic(office)
	var citation := _citation_status(office)
	var night_one := is_night_one(office)
	var rail := step_rail(slot, phase, director.get_scenario_count()) if night_one and director != null else ""
	var pen := office.get_node_or_null("DeskAmendment") as DeskAmendment
	if pen != null and pen.writing:
		primary = GameLocale.pick(
			"ПРАВКА — Впишите слово латиницей",
			"WRITING CORRECTION — Type the word"
		)
		return {"primary": primary, "sub": amendment_hint(), "rail": rail}
	var lamp_life := office.get_node_or_null("LampLife") as LampLife
	if director != null and director.is_shift_over():
		if office.dawn_evidence != null and office.dawn_evidence.is_revealed() \
				and not office.dawn_evidence.is_inspected():
			primary = GameLocale.pick(
				"СМЕНА ОКОНЧЕНА — Встаньте [Tab], прочтите передачу у двери и выходите",
				"WATCH OVER — Stand up [Tab], read the handover by the door, and leave"
			)
		elif office.office_door != null and not office.office_door.is_open:
			primary = GameLocale.pick(
				"СМЕНА ОКОНЧЕНА — Встаньте [Tab] и откройте южную дверь",
				"WATCH OVER — Stand up [Tab] and open the south door to leave"
			)
		else:
			primary = GameLocale.pick(
				"РАССВЕТ — Встаньте [Tab] и выйдите за порог",
				"DAWN — Stand up [Tab] and step out the doorway"
			)
	elif director != null and not night_one:
		return _post_status(office, director, current_view == view_enum.DESK)
	elif director != null and phase == ShiftDirector.Phase.PRE_SHIFT:
		if lamp_life != null and lamp_life.wick < 0.72:
			primary = GameLocale.pick(
				"НАЧАЛО СМЕНЫ — Зажгите лампу на столе", "SHIFT START — Turn up the oil lamp on the desk")
			sub = GameLocale.pick("Кликните по лампе или прокрутите колесо мыши вверх",
				"Click the lamp or scroll the mouse wheel up")
		else:
			primary = GameLocale.pick("НАЧАЛО СМЕНЫ — Откройте линию ключом справа",
				"SHIFT START — Open the wire with the key on the right")
			sub = GameLocale.pick("ЛКМ по ключу или [Пробел]",
				"Click the key or press [Space]")
	elif phase == ShiftDirector.Phase.CALLING:
		primary = GameLocale.pick("ВЫЗОВ НА ЛИНИИ — Ответьте ключом",
			"INCOMING CALL — Answer with the brass key")
		sub = GameLocale.pick("ЛКМ по ключу или [Пробел]", "Click the key or press [Space]")
	elif phase == ShiftDirector.Phase.ANSWERING:
		primary = GameLocale.pick("ОТВЕТ ПРИНЯТ — Ждите передачу...", "LINE ANSWERED — Wait for the telegram...")
	elif session != null:
		var step := _copy_step(session.get_state(), slot, current_view, view_enum, booked, office)
		if not step.is_empty():
			primary = step[0]
			sub = step[1]

	var warning := session.get_deadline_warning_text() if session != null else ""
	var shutter := office.get_node_or_null("ServiceShutterEvent")
	var reg := session.get_tape_register() if session != null else null
	if not warning.is_empty() and sub.is_empty():
		sub = "• %s" % warning
	elif sub.is_empty() and shutter != null and shutter.has_method("has_unread_slip") and shutter.has_unread_slip():
		sub = GameLocale.pick(
			"• Записка под южной дверью — обернитесь [S]",
			"• Clearance slip slid under the south door — look back [S] to read"
		)
	elif sub.is_empty() and reg != null and reg.needs_winding():
		sub = GameLocale.pick(
			"• Регистр замедляется — заведите ручкой справа на столе",
			"• Tape register slowing — click its side crank on the desk to wind"
		)
	elif sub.is_empty() and not citation.is_empty():
		sub = citation
	if sub.is_empty() and phase == ShiftDirector.Phase.WAITING and current_view == view_enum.DESK:
		var ritual := office.get_node_or_null("OperatorCigaretteRitual")
		if ritual != null and not TensionDirector.wire_busy(office):
			sub = ritual.status_text()
	return {"primary": primary, "sub": sub, "rail": rail,
		"alert": not warning.is_empty() or phase == ShiftDirector.Phase.CALLING}

static func _copy_step(
	state: int, slot: int, view: int, views: Variant, booked: bool, office: M1OfficeController
) -> Array[String]:
	match state:
		TelegraphSessionController.State.RECEIVING, TelegraphSessionController.State.COPYING:
			if slot == 0:
				return [GameLocale.pick("ИДЁТ ПРИЁМ — Слушайте клопфер", "RECEIVING — Listen to the sounder"), ""]
			return [GameLocale.pick("ИДЁТ ПРИЁМ — Слушайте клопфер", "RECEIVING — Listen to the sounder"),
				GameLocale.pick("Рука сама запишет телеграмму на бланк", "Your hand will copy the telegram onto the form")]
		TelegraphSessionController.State.VERIFYING:
			return _verify_step(slot)
		TelegraphSessionController.State.AWAITING_ROUTE:
			return _route_step(slot, view == views.LEFT_SIGNAL)
		TelegraphSessionController.State.AWAITING_COMMIT:
			return _filing_step(view, views, booked, not office.get_pending_correction().is_empty())
		TelegraphSessionController.State.CONSEQUENCE:
			return [GameLocale.pick("ПОДШИТО — Следите за двором", "ORDER FILED — Watch the night outside"), ""]
	return []

static func _filing_step(view: int, views: Variant, booked: bool, corrected: bool) -> Array[String]:
	var at_filing: bool = view == views.RIGHT_FILING
	var travel := GameLocale.pick("Подшивка [D]", "Filing desk [D]") if view == views.DESK else \
		GameLocale.pick("К столу [W], затем к подшивке [D]", "Desk [W], then filing [D]")
	if booked:
		if at_filing:
			return [GameLocale.pick("СТОЛ ПОДШИВКИ — Кликните по планшету «Оригинал»",
				"FILING DESK — Click the Original plate"), ""]
		return [GameLocale.pick("СИГНАЛ ВЫСТАВЛЕН — Подшейте копию", "SIGNAL SET — File the copy"), travel]
	if at_filing:
		if corrected:
			return [GameLocale.pick("СТОЛ ПОДШИВКИ — Кликните «Подшить правку»",
				"FILING DESK — Click File Correction"), ""]
		return [GameLocale.pick("СТОЛ ПОДШИВКИ — Подшейте как есть", "FILING DESK — File as copied"),
			GameLocale.pick("Или вернитесь к столу [W] для правки", "Or return to the desk [W] to correct the copy")]
	if corrected:
		return [GameLocale.pick("ПРАВКА ВПИСАНА — Подшейте её", "CORRECTION WRITTEN — File it"),
			travel + GameLocale.pick(" · Кликните «Подшить правку»", " · Click File Correction")]
	if view != views.DESK:
		return [GameLocale.pick("ПРОВЕРЬТЕ КОПИЮ — К столу [W]", "CHECK THE COPY — Return to the desk [W]"), travel]
	return [GameLocale.pick("ПРОВЕРЬТЕ КОПИЮ — Лента справа от ключа · Подшивка [D]",
		"CHECK THE COPY — Tape right of the key · Filing [D]"),
		GameLocale.pick("Перо правки внизу листа · На ленте [Пробел] открывает линейку",
			"Correction pen at the foot of the sheet · On the tape, [Space] opens the ruler")]

static func _verify_step(slot: int) -> Array[String]:
	match slot:
		0:
			return [GameLocale.pick("ЗАПИСЬ ГОТОВА — Кликните по листку в центре стола",
				"COPY READY — Click the sheet in the middle of the desk"),
				GameLocale.pick("Сверьте поезд с расписанием [T] или на стене справа",
					"Check the train against the timetable [T] or on the right wall")]
		1:
			return [GameLocale.pick("КОПИЯ ГОТОВА — Сверьте № 71 по Приказу 44",
				"COPY READY — Check No. 71 under Order 44"),
				GameLocale.pick("Откройте лист и нажмите [T] для расписания",
					"Open the copy, then press [T] for the timetable")]
	return [GameLocale.pick("ВНЕПЛАНОВАЯ ЗАПИСЬ — Кликните по бланку в центре стола",
		"UNSCHEDULED COPY — Click the form in the middle of the desk"),
		GameLocale.pick("В окне листа: лента регистра [T] · на ленте: линейка [Пробел]",
			"In the form viewer: register tape [T] · on the tape: ruler [Space]")]

static func _route_step(slot: int, at_lever: bool) -> Array[String]:
	if slot not in [0, 1]:
		return [GameLocale.pick("СЕМАФОР НЕ ВЫСТАВЛЕН — Рычаг [A]", "SIGNAL PENDING — Lever [A]"), ""]
	if slot == 1:
		if at_lever:
			return [GameLocale.pick("РЫЧАГ СИГНАЛА — Выставьте путь для № 71",
				"SIGNAL LEVER — Set the route for No. 71"),
				GameLocale.pick("[1] ПРОПУСТИТЬ · [2] ДЕРЖАТЬ · см. Приказ 44", "[1] CLEAR · [2] HOLD · see Order 44")]
		return [GameLocale.pick("РЕШЕНИЕ ПО № 71 — Повернитесь к рычагу [A]",
			"DECISION FOR NO. 71 — Turn to the lever [A]"),
			GameLocale.pick("Приказ 44: ПРОПУСТИТЬ или ДЕРЖАТЬ?", "Order 44: CLEAR or HOLD?")]
	if at_lever:
		return [GameLocale.pick("РЫЧАГ СИГНАЛА — Нажмите правый паз «ПРОПУСТИТЬ»",
			"SIGNAL LEVER — Click the right stop: CLEAR EAST"),
			GameLocale.pick("Или [1] — ПРОПУСТИТЬ",
				"Or press [1] — CLEAR EAST")]
	return [GameLocale.pick("ПОЕЗД № 17 ПО РАСПИСАНИЮ — Повернитесь налево [A] к рычагу",
		"NO. 17 IS ON THE TIMETABLE — Turn left [A] to the lever"), ""]

static func is_night_one(office: M1OfficeController) -> bool:
	var campaign := office.get_node_or_null("/root/CampaignState") as CampaignStateStore
	return campaign == null or campaign.day_index <= 1

static func teaches_booked_traffic(office: M1OfficeController) -> bool:
	if not office.is_shift_directed():
		return false
	var director := office.shift_director
	var slot := director.get_slot_index()
	return is_night_one(office) and slot >= 0 and slot < director.get_scenario_count() - 1

static func _citation_status(office: M1OfficeController) -> String:
	var notice := office.get_node_or_null("DispatcherCitationNotice") as DispatcherCitationNotice
	if notice == null or notice.status_remaining <= 0.0:
		return ""
	return GameLocale.pick("Форма 44-Б на штыре · −25¢", "Form 44-B on spike · −25¢")

static func amendment_hint() -> String:
	return GameLocale.pick("[Enter] Оставить · [Esc] Отмена", "[Enter] Keep · [Esc] Cancel")

static func _post_status(office: M1OfficeController, director: ShiftDirector, at_desk: bool) -> Dictionary:
	var campaign := office.get_node_or_null("/root/CampaignState") as CampaignStateStore
	var minutes := posmod(floori(director.get_station_hours() * 60.0), 1440)
	var session := office.session_controller
	var warning := session.get_deadline_warning_text() if session != null else ""
	var sub := warning if not warning.is_empty() else _citation_status(office)
	if campaign != null and campaign.day_index == 2:
		var meter := office.get_node_or_null("StationGalvanometer") as StationGalvanometer
		var battery := ""
		if (meter != null and not meter.has_trimmed_battery and meter.potential < StationGalvanometer.LOW
				and not NightGuidanceController.wire_busy(session)):
			battery = GameLocale.pick("Стрелка гальванометра падает — подкрутите реостат на столе",
				"Galvanometer dropping — turn the desk rheostat")
		var dispatch := office.get_node_or_null("WireDispatchRules") as WireDispatchRules
		if dispatch != null and dispatch.ack_remaining >= 0.0:
			var ack := GameLocale.pick("ОТБОЙ «I» (· ·) — Два коротких нажатия ключа · %d с",
				"ACKNOWLEDGE I (· ·) — Two short key taps · %d s") % ceili(dispatch.ack_remaining)
			var keys := GameLocale.pick("[Пробел] или ЛКМ дважды · Памятка на подоконнике",
				"[Space] or click twice · Code card on the windowsill") if at_desk else \
				GameLocale.pick("К столу [W] — ключ справа", "Return to the desk [W] — key on the right")
			return {"primary": ack, "sub": keys if battery.is_empty() else keys + "\n" + battery,
				"rail": "", "alert": true}
		if director.get_phase() == ShiftDirector.Phase.PRE_SHIFT:
			return {"primary": GameLocale.pick("СМЕНА II — Расписание справа обновилось",
				"WATCH II — The timetable on the right has changed"),
				"sub": GameLocale.pick("Памятка I / K на подоконнике · Откройте линию ключом",
					"I / K code card on the windowsill · Use the key to open the wire"), "rail": ""}
		if sub.is_empty():
			sub = battery
	var board := office.get_node_or_null("TrackBlockBoard") as TrackBlockBoard
	if sub.is_empty() and board != null and board.visible:
		var occupied := board.is_marked_occupied(0) or board.is_marked_occupied(1)
		sub = GameLocale.pick("Перегон (памятка): ЗАНЯТ", "Block memo: OCCUPIED") if occupied else \
			GameLocale.pick("Перегон (памятка): СВОБОДЕН", "Block memo: CLEAR")
	return {
		"primary": GameLocale.pick("БЛЭК-КРИК · СМЕНА %d · %02d:%02d", "BLACK CREEK · WATCH %d · %02d:%02d")
			% [campaign.day_index if campaign != null else 1, floori(minutes / 60.0), minutes % 60],
		"sub": sub,
		"rail": "",
		"alert": not warning.is_empty(),
	}

static func step_rail(slot: int, phase: ShiftDirector.Phase, slots: int = 3) -> String:
	if slot < 0 or slot >= slots or phase in [ShiftDirector.Phase.PRE_SHIFT,
			ShiftDirector.Phase.CLOSING, ShiftDirector.Phase.SHIFT_OVER]:
		return ""
	var heading := GameLocale.pick("ПОСТ БЛЭК-КРИК · СМЕНА I", "BLACK CREEK DEPOT · WATCH I")
	var entry := GameLocale.pick("ВНЕПЛАНОВАЯ", "UNSCHEDULED") if slot == slots - 1 else "%d/%d" % [slot + 1, slots]
	return "%s · %s" % [heading, entry]

static func add_step_rail(box: VBoxContainer, font: Font) -> Label:
	var rail := Label.new()
	rail.name = "StepRail"
	rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rail.add_theme_font_override("font", font)
	rail.add_theme_font_size_override("font_size", 13)
	rail.add_theme_color_override("font_color", Color(0.87, 0.75, 0.51, 0.95))
	box.add_child(rail)
	return rail

static func refresh_step_rail(panel: PanelContainer, rail: Label, texts: Dictionary) -> void:
	rail.text = texts.rail
	rail.visible = not rail.text.is_empty()
	var style := panel.get_theme_stylebox("panel") as StyleBoxFlat
	style.border_color = Color(0.76, 0.58, 0.31, 0.92) if texts.get("alert", false) else Color(0.48, 0.39, 0.27, 0.42)

static func bind_desk_impacts(station: SeatedStationController, office: M1OfficeController) -> void:
	if office == null:
		return
	var impact: Array[Tween] = [null]
	var pulse := func() -> void:
		if impact[0] != null and impact[0].is_valid():
			impact[0].kill()
		station.desk_impact_deg = 0.18
		impact[0] = station.create_tween()
		impact[0].tween_property(station, "desk_impact_deg", 0.0, 0.14)
	if office.routing_board != null:
		office.routing_board.lever_stopped.connect(pulse)
	if office.copy_commit_desk != null:
		office.copy_commit_desk.stamp_contact.connect(func(_action: StringName) -> void: pulse.call())

static func cursor_label(_office: M1OfficeController, target: Interactable) -> String:
	if target == null or not target.can_interact():
		return ""
	var raw := target.get_prompt()
	var n: String = String(target.name)
	var pname: String = String(target.get_parent().name) if target.get_parent() != null else ""
	if n == "WickInteractable":
		return GameLocale.pick("Керосиновая лампа — %s", "Oil Lamp — %s") % raw
	if n == "LeanAtWindow":
		if not target.is_actionable:
			return GameLocale.pick(
				"Окно — Удерживайте ПКМ, чтобы прильнуть",
				"Window Glass — Hold RMB to Lean"
			)
		return raw
	if pname == "TelegraphKey":
		if not target.is_actionable:
			return GameLocale.pick(
				"Телеграфный ключ — %s (Пробел / Удерж. ЛКМ)",
				"Brass Key — %s (Space / Hold LMB)"
			) % raw
	return raw
