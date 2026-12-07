class_name TelegraphCodeGloss
extends RefCounted

## Division annotations read only the visible ink on Form 19.
static func explain_written_copy(written_text: String, amendment_word: String = "") -> Dictionary:
	var clean := written_text.strip_edges().to_upper()
	var headline := GameLocale.pick("ДОНЕСЕНИЕ С ПОСТА", "STATION REPORT")
	var meaning := GameLocale.pick("Копия: «%s»", "Copy: \"%s\"") % clean
	var stats := ""
	match clean:
		"BC TRAIN 17 ON TIME EAST":
			headline = GameLocale.pick(
				"ПОЗЫВНОЙ: BC (Блэк-Крик) · ПОЕЗД № 17 (пасс.)",
				"CALL: BC (Black Creek) · TRAIN No. 17 (Passenger)"
			)
			meaning = GameLocale.pick("Копия: «По расписанию, на восток»", "Copy: \"On time, eastbound\"")
		"BC FREIGHT 71 EAST":
			headline = GameLocale.pick(
				"ПОЗЫВНОЙ: BC (Блэк-Крик) · ТОВАРНЫЙ № 71", "CALL: BC (Black Creek) · FREIGHT No. 71"
			)
			meaning = GameLocale.pick(
				"Копия: «Направление — восток» (допуск в тексте не указан)",
				"Copy: \"East\" (direction only; no clearance cited)"
			)
		"BC MAIL 1 EAST":
			headline = GameLocale.pick("ПОЗЫВНОЙ: BC · ПОЧТОВЫЙ № 1", "CALL: BC · MAIL No. 1")
			meaning = GameLocale.pick(
				"Копия: «На восток» (пропуск только при свободном перегоне DN—RS)",
				"Copy: ‘Eastbound’ (clear east only when the DN—RS single-track block is free)")
		"MJ ORE 4 CLEAR EAST":
			headline = GameLocale.pick("ПОЗЫВНОЙ: MJ (Линия 4, рудник · закрыта с окт. 1885)",
				"CALL: MJ (Line 4 Mine Spur · closed Oct 1885)")
			meaning = GameLocale.pick("Копия: «Рудный № 4 — пропустить на восток» (требуется сверка кодом K)",
				"Copy: ‘Ore No. 4 — Clear East’ (verify an unlisted station by code K)")
		"MJ WATCHER":
			headline = GameLocale.pick(
				"ПОЗЫВНОЙ: MJ (Линия 4, рудник · отключена 14.10.1885)",
				"CALL: MJ (Line 4 Mine Spur · dead Oct 14, 1885)"
			)
			meaning = GameLocale.pick("Копия: «WATCHER» (Наблюдатель)", "Copy: \"WATCHER\"")
			stats = GameLocale.pick("На листе: 2 + 7 знаков", "Sheet: 2 + 7 letters")
		"BC TRAIN 14 CLEAR EAST":
			headline = GameLocale.pick("ПОЗЫВНОЙ: BC · ПОЕЗД № 14", "CALL: BC · TRAIN No. 14")
			meaning = GameLocale.pick("Копия: «Пропустить на восток»", "Copy: 'Clear East'")
		"MJ FREIGHT 71 CLEAR EAST":
			headline = GameLocale.pick("ПОЗЫВНОЙ: MJ · ТОВАРНЫЙ № 71", "CALL: MJ · FREIGHT No. 71")
			meaning = GameLocale.pick("Копия: «Пропустить на восток»", "Copy: 'Clear East'")
		"DN LINE 4 HEARD":
			headline = GameLocale.pick("ПОЗЫВНОЙ: DN (Данмор) · ЛИНИЯ 4", "CALL: DN (Dunmore) · LINE 4")
			meaning = GameLocale.pick("Копия: «HEARD» (Слышно)", "Copy: 'HEARD'")
			stats = GameLocale.pick("Последнее слово: 5 букв", "Last word: 5 letters")
		"":
			meaning = GameLocale.pick("Записи нет", "No entry")
	var amendment := amendment_word.strip_edges().to_upper()
	return {"headline": headline, "meaning": meaning, "word_stats": stats,
		"amendment_note": (GameLocale.pick("ПРАВКА НА ЛИСТЕ: %s", "INKED AMENDMENT: %s") % amendment
			if not amendment.is_empty() else "")}

static func tonight_rules_text(night_two := false) -> String:
	if night_two:
		return GameLocale.pick(
			"№ 14 · ПАССАЖИРСКИЙ НА ВОСТОК · 01:15\n"
			+ "№ 71 · ТОВАРНЫЙ · ПРИКАЗ 44: СВЕРИТЬ ПОЗЫВНОЙ\n"
			+ "MJ · ЛИНИЯ 4 ЗАКРЫТА С 1885 ГОДА\n\n"
			+ "На DN—RS: WORK 14 WEST — ДЕРЖАТЬ до сводки 14 IN.\n"
			+ "Код K (— · —) — запрос о ветке MJ. Отбой I (· ·) — после подшивки.\n\n"
			+ "§7. Расхождение с лентой исправить пером до подшивки.",
			"No. 14 · EASTBOUND PASSENGER · 1:15 A.M.\n"
			+ "No. 71 · FREIGHT · RULE 44: VERIFY THE CALL SIGN\n"
			+ "MJ · LINE 4 CLOSED SINCE 1885\n\n"
			+ "On DN—RS: WORK 14 WEST — HOLD until bulletin 14 IN.\n"
			+ "Code K (— · —) — verify MJ. Code I (· ·) — acknowledge after filing.\n\n"
			+ "§7. Amend discrepancies against register tape by pen before filing.")
	return GameLocale.pick(
		"№ 17  ПАССАЖИРСКИЙ (01:15) ..... ДОПУСК: ПРОПУСТИТЬ\n"
		+ "№ 71  ТОВАРНЫЙ (02:00) ......... БЕЗ ДОПУСКА (ДЕРЖАТЬ)\n"
		+ "MJ    ЛИНИЯ 4 (РУДНИК) ......... ОТКЛЮЧЕНА · ОКТ. 1885\n\n"
		+ "КОДЫ: BC — Блэк-Крик · DN — Данмор · RS — Редстоун\n"
		+ "CLEAR — пропуск · EAST — направление · HOLD — стоп\n\n"
		+ "§7. Расхождение копии с лентой регистра исправляется пером на бланке до подшивки.",
		"No. 17  PASSENGER (01:15) ...... CLEARED: CLEAR EAST\n"
		+ "No. 71  FREIGHT (02:00) ........ NO CLEARANCE (HOLD)\n"
		+ "MJ      LINE 4 (MINE SPUR) ..... CLOSED · OCT 1885\n\n"
		+ "CODES:  BC — Black Creek · DN — Dunmore · RS — Redstone\n"
		+ "CLEAR — open main · EAST — direction · HOLD — siding\n\n"
		+ "§7. Any discrepancy against register tape is amended by pen on the sheet prior to filing."
	)
