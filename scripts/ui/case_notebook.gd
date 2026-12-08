class_name CaseNotebook
extends RefCounted

## Elias Crane's 4-question investigative notebook (Black Creek, April 1890).
## Reads ONLY KnowledgeState + CampaignState — never peeks into objective WorldState.

const DOC_ID := "elias_case_notebook"
const PROGRESS := preload("res://scripts/ui/case_notebook_progress.gd")

const CLUE_FACTS: Array[StringName] = [
	&"committed_water_core_hook",
	&"committed_watcher_core_hook",
	&"amendment_entered_core_hook",
	&"core_hook_commit_lapsed",
	&"saw_window_event",
	&"inspected_mj_gate",
	&"inspected_clinic_plaque",
	&"inspected_depot_notices",
	&"drank_well_water",
	&"inspected_flint_wagon",
	&"read_chronicle_apr14",
	&"read_boarding_register",
	&"heard_silas_amos_flint_rumor",
	&"heard_silas_jed_prank",
	&"heard_silas_sterling_flint_hint",
	&"heard_silas_mj_1885",
	&"heard_silas_cole_vanished",
	&"heard_silas_pike_hint",
	&"heard_hidebehind_folktale",
	&"heard_amos_well_warning",
	&"heard_amos_underground_knock",
	&"heard_flint_sterling_permit",
	&"bought_flint_tonic",
	&"heard_ruby_pike_faro",
	&"heard_ruby_silas_grief",
	&"heard_boone_1885_inquest",
	&"heard_clara_clinic_key",
	&"inspected_parish_ledger_1885",
	&"read_matteo_note",
	&"bought_pipe_tobacco",
	&"bought_clean_lamp_oil",
	&"paid_clara_rent",
	&"took_sterling_advance",
	&"inspected_boone_inquest_1885",
	&"read_rourke_wanted_bill",
	&"read_boone_desk_log",
	&"inspected_boone_gun_rack",
	&"read_brakeman_clearance_slip",
	&"saw_match_glass_reflection",
	&"secret_wire_jc_reply",
	&"secret_wire_1885_reply",
]


static func is_clue_fact(fact_id: StringName) -> bool:
	return fact_id in CLUE_FACTS


static func get_question_progress(knowledge: KnowledgeStateStore) -> Array[Dictionary]:
	return PROGRESS.question_progress(knowledge)


static func get_total_clues_found(knowledge: KnowledgeStateStore) -> int:
	var count := 0
	for fact in CLUE_FACTS:
		count += int(knowledge != null and knowledge.knows(fact))
	return count


static func open_in(
	viewer: DocumentViewer,
	knowledge: KnowledgeStateStore,
	campaign: CampaignStateStore
) -> void:
	if viewer == null:
		return
	viewer.open_document(
		DOC_ID,
		GameLocale.pick("ТЕТРАДЬ ЭЛИАСА КРЕЙНА", "ELIAS CRANE — NOTEBOOK"),
		build_text(knowledge, campaign),
		GameLocale.pick(
			"[J / E / Esc] Закрыть тетрадь · [↑↓ / PgUp PgDn] Прокрутка",
			"[J / E / Esc] Close Notebook · [Up/Down / PgUp PgDn] Scroll"
		)
	)


static func build_text(knowledge: KnowledgeStateStore, campaign: CampaignStateStore) -> String:
	var ru := GameLocale.is_ru()
	var day_num := campaign.day_index if campaign != null else 1
	var rent_str := CampaignStateStore.format_cents(CampaignStateStore.RENT_DUE_CENTS)
	var wallet_str := CampaignStateStore.format_cents(
		campaign.wallet_cents if campaign != null else CampaignStateStore.STARTING_WALLET_CENTS
	)
	var out := ""
	if ru:
		out = "ЗАПИСИ ОПЕРАТОРА — ДЕНЬ %d (АПРЕЛЬ 1890)\n────────────────────────────────────────\n" % day_num
		out += "Карман: %s" % wallet_str
		if campaign != null and campaign.last_shift_wage_cents > 0:
			out += "  ·  Смена: %s" % CampaignStateStore.format_cents(campaign.last_shift_wage_cents)
		if campaign != null and campaign.saloon_tokens > 0:
			out += "  ·  Жетоны: %d" % campaign.saloon_tokens
		if campaign != null and campaign.has_pocket_item(&"flint_tonic"):
			out += "  ·  Эликсир Флинта"
		out += "\nСрок постоя у Клары Харгроув (среда, 16 апр.): %s\n" % rent_str
	else:
		out = "OPERATOR’S NOTES — DAY %d (APRIL 1890)\n────────────────────────────────────────\n" % day_num
		out += "Pocket: %s" % wallet_str
		if campaign != null and campaign.last_shift_wage_cents > 0:
			out += "  ·  Last watch: %s" % CampaignStateStore.format_cents(campaign.last_shift_wage_cents)
		if campaign != null and campaign.saloon_tokens > 0:
			out += "  ·  Tokens: %d" % campaign.saloon_tokens
		if campaign != null and campaign.has_pocket_item(&"flint_tonic"):
			out += "  ·  Flint's Tonic"
		out += "\nBoard due Mrs. Hargrove (Wed, Apr 16): %s\n" % rent_str

	if campaign != null:
		var supplies := PackedStringArray()
		if campaign.has_pocket_item(&"clean_lamp_oil"):
			supplies.append(GameLocale.pick("Чистое масло 35¢", "Clean lamp oil 35¢"))
		if campaign.has_pocket_item(&"pipe_tobacco"):
			supplies.append(GameLocale.pick("Табак 15¢", "Pipe tobacco 15¢"))
		out += "  ·  ".join(supplies)
		if campaign.rent_paid:
			out += GameLocale.pick("\nПостой оплачен: $4.00", "\nBoard paid: $4.00")
		elif campaign.get_rent_shortfall_cents() > 0:
			out += GameLocale.pick("\nДо постоя не хватает %s", "\nBoard shortfall: %s") % (
				CampaignStateStore.format_cents(campaign.get_rent_shortfall_cents()))
		if campaign.sterling_advance_taken:
			out += GameLocale.pick("  ·  Стерлинг: долг $5.00", "  ·  Sterling: $5.00 owed")
		out += "\n"
	var signed_at := knowledge.recall_value(&"signed_on_at", "") if knowledge != null else ""
	if not signed_at.is_empty():
		out += GameLocale.pick("Заступил: %s\n", "Signed on in ledger: %s\n") % signed_at

	out += "\n" + _section(GameLocale.pick("I. Колодец и смена", "I. Well and watch"), _bullets_q1(knowledge))
	out += "\n" + _section(GameLocale.pick("II. Постой и счета", "II. Board and accounts"),
		_bullets_q2(knowledge, rent_str))
	out += "\n" + _section(GameLocale.pick("III. Городские книги", "III. Town records"), _bullets_q3(knowledge))
	out += "\n" + _section(GameLocale.pick("IV. Слышал и видел", "IV. Heard and seen"), _bullets_q4(knowledge))
	var sealed := _sealed_notes(knowledge)
	if not sealed.is_empty():
		out += "\n" + _section(GameLocale.pick("ПОД ПЕЧАТЬЮ", "UNDER SEAL"), sealed)
	out += "\n" + _open_leads_block(knowledge, campaign)
	return out


static func _section(title: String, bullets: Array[String]) -> String:
	var block := title + "\n"
	if bullets.is_empty():
		block += GameLocale.pick("  — Нет записей.\n", "  — No entries.\n")
		return block
	for item in bullets:
		block += "  • " + item + "\n"
	return block


static func _knows(knowledge: KnowledgeStateStore, fact_id: StringName) -> bool:
	return knowledge != null and knowledge.knows(fact_id)


static func _bullets_q1(knowledge: KnowledgeStateStore) -> Array[String]:
	var lines: Array[String] = []
	if _knows(knowledge, &"bought_pipe_tobacco"):
		lines.append(GameLocale.pick("Кисет табака — 15¢.", "Pouch of tobacco — 15¢."))
	if _knows(knowledge, &"bought_clean_lamp_oil"):
		lines.append(GameLocale.pick("Ламповое масло — 35¢.", "Lamp oil — 35¢."))
	if _knows(knowledge, &"heard_amos_well_warning"):
		lines.append(GameLocale.pick("Амос: с обвала 1885 г. вода рыжая, привкус меди.",
			"Amos: rust-coloured water since the 1885 fall. Taste of copper."))
	if _knows(knowledge, &"heard_flint_sterling_permit"):
		lines.append(GameLocale.pick("Со слов Флинта: разрешение на стоянку подписал А. Стерлинг.",
			"Flint says A. Sterling signed the stand permit."))
	if _knows(knowledge, &"bought_flint_tonic"):
		lines.append(GameLocale.pick("Эликсир Флинта — 25¢.", "Flint's elixir — 25¢."))
	var word := knowledge.recall_value(&"filed_word_core_hook", "") if knowledge != null else ""
	if _knows(knowledge, &"committed_water_core_hook") or _knows(knowledge, &"committed_watcher_core_hook"):
		if word.is_empty():
			word = "WATER" if _knows(knowledge, &"committed_water_core_hook") else "WATCHER"
		lines.append(GameLocale.pick("Ночь 1. MJ. Подшито: %s.", "Night 1. MJ. Filed: %s.") % word)
	elif _knows(knowledge, &"amendment_entered_core_hook"):
		lines.append(GameLocale.pick("Ночь 1. MJ. Правка: %s.", "Night 1. MJ. Amendment: %s.") % word)
	elif _knows(knowledge, &"core_hook_commit_lapsed"):
		lines.append(GameLocale.pick("Ночь 1. MJ. Копия не подшита.", "Night 1. MJ. Copy not filed."))
	if _knows(knowledge, &"inspected_mj_gate"):
		lines.append(GameLocale.pick("Ворота MJ. Ржавый замок; новая цепь.", "MJ gate. Rusted lock; new chain."))
	if _knows(knowledge, &"drank_well_water"):
		lines.append(GameLocale.pick("Колодец. Привкус меди. Рыжий налёт на срубе.",
			"Well. Taste of copper. Rust-coloured crust on the curb."))
	if _knows(knowledge, &"inspected_flint_wagon"):
		lines.append(GameLocale.pick("Повозка Флинта. Синие склянки; мята, спирт, лауданум.",
			"Flint's wagon. Blue bottles; peppermint, spirits, laudanum."))
	if _knows(knowledge, &"heard_silas_amos_flint_rumor"):
		lines.append(GameLocale.pick("С. Вэнс: Амос слышал скрежет в колодце; Флинт берёт 25¢ за склянку.",
			"S. Vance: Amos heard scraping in the well; Flint asks 25¢ a bottle."))
	if _knows(knowledge, &"heard_silas_sterling_flint_hint"):
		lines.append(GameLocale.pick("С. Вэнс: место Флинту отвёл А. Стерлинг.",
			"S. Vance: A. Sterling allotted Flint his stand."))
	if _knows(knowledge, &"heard_silas_jed_prank"):
		lines.append(GameLocale.pick("Д. Мерсер спрашивал у Миллера «запасные точки».",
			"J. Mercer asked Miller for ‘spare Morse dots.’"))
	if _knows(knowledge, &"read_chronicle_apr14"):
		lines.append(GameLocale.pick("Chronicle, 14 апр. У моста вода на две зарубки выше. MJ закрыта для порожняка.",
			"Chronicle, Apr. 14. Water up two notches at the bridge. MJ closed to empties."))
	return lines


static func _bullets_q2(knowledge: KnowledgeStateStore, rent_str: String) -> Array[String]:
	var lines: Array[String] = []
	if _knows(knowledge, &"paid_clara_rent"):
		lines.append(GameLocale.pick("К. Харгроув. Постой уплачен: $4.00.", "C. Hargrove. Board paid: $4.00."))
	if _knows(knowledge, &"took_sterling_advance"):
		lines.append(GameLocale.pick("Аванс А. Стерлинга: $5.00 под расписку.", "A. Sterling. Advance: $5.00, signed."))
	if _knows(knowledge, &"read_boarding_register"):
		lines.append(GameLocale.pick("Книга пансиона. № 3 заперта с осени. Постой %s по средам.",
			"Boarding register. No. 3 locked since autumn. Board %s on Wednesdays.") % rent_str)
	return lines


static func _sealed_notes(knowledge: KnowledgeStateStore) -> Array[String]:
	var lines: Array[String] = []
	if _knows(knowledge, &"secret_wire_jc_reply"):
		lines.append(GameLocale.pick("Лента. На JC ответили: MJ NOT COLE.", "Tape. Reply to JC: MJ NOT COLE."))
	if _knows(knowledge, &"secret_wire_1885_reply"):
		lines.append(GameLocale.pick("Лента. На 1885 ответили: OCT 14.", "Tape. Reply to 1885: OCT 14."))
	if _knows(knowledge, &"inspected_clinic_plaque"):
		lines.append(GameLocale.pick("Врачебница А. Крейна. Закрыта с ноября 1885 г.",
			"A. Crane's surgery. Closed since Nov. 1885."))
	if _knows(knowledge, &"heard_clara_clinic_key"):
		lines.append(GameLocale.pick("К. Харгроув: запасной ключ у неё. Книги не отдавать BC&W.",
			"C. Hargrove: has the spare key. Keep the books from BC&W."))
	if _knows(knowledge, &"read_crane_casebook_1885"):
		lines.append(GameLocale.pick("Книга А. Крейна, 18 окт. 1885. P01/W. Пробы — под печать.",
			"A. Crane's casebook, Oct. 18, 1885. P01/W. Samples to be sealed."))
	return lines


static func _bullets_q3(knowledge: KnowledgeStateStore) -> Array[String]:
	var lines: Array[String] = []
	if _knows(knowledge, &"inspected_boone_inquest_1885"):
		lines.append(GameLocale.pick("Акт Буна. Form 19: E.C. Ленты забрала BC&W.",
			"Boone's inquest. Form 19: E.C. Strips taken by BC&W."))
	if _knows(knowledge, &"read_rourke_wanted_bill"):
		lines.append(GameLocale.pick("Розыск: Калеб Рурк. Последний след — ветка BC&W.",
			"Wanted: Caleb Rourke. Last sighting on the BC&W spur."))
	if _knows(knowledge, &"read_boone_desk_log"):
		lines.append(GameLocale.pick("Журнал Буна. Стерлинг просил караул у MJ. Посылка 1885 г.",
			"Boone's log. Sterling requested a watch at MJ. Parcel dated 1885."))
	if _knows(knowledge, &"inspected_boone_gun_rack"):
		lines.append(GameLocale.pick("Два винчестера за запертой планкой.", "Two Winchesters behind a locked bar."))
	if _knows(knowledge, &"inspected_parish_ledger_1885"):
		lines.append(GameLocale.pick("Книга погребений. Штрек № 4: 11 имён, в том числе Т. Вэнс. От BC&W — $200 на крышу.",
			"Burial register. No. 4: eleven names, T. Vance among them. BC&W paid $200 for the roof."))
	if _knows(knowledge, &"read_matteo_note"):
		lines.append(GameLocale.pick("Записка Маттео. 11 свечей. На полях числа от 2 до 19.",
			"Matteo's note. Eleven candles. Numbers from 2 to 19 in the margin."))
	if _knows(knowledge, &"heard_ruby_pike_faro"):
		lines.append(GameLocale.pick("Р. Делакруа: Пайк ставит на 7 и 11. На сукне погасший фонарь.",
			"R. Delacroix: Pike bets 7 and 11. Unlit lantern on the Faro cloth."))
	if _knows(knowledge, &"heard_ruby_silas_grief"):
		lines.append(GameLocale.pick("Руби: Т. Вэнс погиб 14 окт. 1885. Нора живёт у Сайласа.",
			"Ruby: T. Vance killed Oct. 14, 1885. Nora lives with Silas."))
	if _knows(knowledge, &"heard_boone_1885_inquest"):
		lines.append(GameLocale.pick("Бун: акт 1885 г. в запертом ящике.", "Boone: 1885 inquest in his locked drawer."))
	if _knows(knowledge, &"heard_boone_signature_doubt"):
		lines.append(GameLocale.pick("Бун: подпись на копии Form 19 не Коула.",
			"Boone: not Cole's signature on the Form 19 copy."))
	if _knows(knowledge, &"inspected_depot_notices"):
		lines.append(GameLocale.pick("Депо. Приказ № 44: MJ закрыта с 14 окт. 1885.",
			"Depot board. Order 44: MJ closed since Oct. 14, 1885."))
	if _knows(knowledge, &"heard_silas_mj_1885"):
		lines.append(GameLocale.pick("С. Вэнс: 11 погибших, 14 окт. 1885. Правление указало сырой порох.",
			"S. Vance: eleven dead, Oct. 14, 1885. The board cited damp powder."))
	if _knows(knowledge, &"heard_silas_cole_vanished"):
		lines.append(GameLocale.pick("С. Вэнс: в ту ночь Дж. Коул ушёл. За ключом остался мальчишка.",
			"S. Vance: J. Cole left that night. A boy stayed at the key."))
	return lines


static func _bullets_q4(knowledge: KnowledgeStateStore) -> Array[String]:
	var lines: Array[String] = []
	if _knows(knowledge, &"read_brakeman_clearance_slip"):
		lines.append(GameLocale.pick("Записка тормозного. У 4-й мили человек без фонаря. Линия MJ заземлена.",
			"Brakeman's slip. Man without a lantern at mile 4. MJ wire grounded."))
	if _knows(knowledge, &"heard_amos_underground_knock"):
		lines.append(GameLocale.pick("Амос: три удара по железу под колодцем в полночь.",
			"Amos: three knocks on iron below the well at midnight."))
	if _knows(knowledge, &"saw_window_event"):
		lines.append(GameLocale.pick("Северное окно. У ограды фигура без фонаря.",
			"North window. Figure by the fence. No lantern."))
	if _knows(knowledge, &"heard_hidebehind_folktale"):
		lines.append(GameLocale.pick("Байка лесорубов: «Прятун» за окном, на которое не смотришь.",
			"Lumberjacks' yarn: ‘Hidebehind’ at the window you're not watching."))
	if _knows(knowledge, &"heard_silas_pike_hint"):
		lines.append(GameLocale.pick("Со слов С. Вэнса: Пайк слышал гул под шпалами MJ.",
			"Per S. Vance: Pike heard a hum beneath the MJ ties."))
	if _knows(knowledge, &"saw_match_glass_reflection"):
		lines.append(GameLocale.pick("Окно в момент спички. На тёмном стекле стояла вторая пара глаз.",
			"Glass at match flare. A second pair of eyes held the pane."))
	return lines


static func _open_leads_block(knowledge: KnowledgeStateStore, campaign: CampaignStateStore) -> String:
	var pending: Array[String] = []
	if campaign == null or not campaign.slept_after_shift:
		pending.append(GameLocale.pick("Выспаться в пансионе.", "Get some sleep at the boarding house."))
	if not _knows(knowledge, &"inspected_depot_notices"):
		pending.append(GameLocale.pick("Осмотреться на Главной улице.", "Get your bearings on Main Street."))
	if not _knows(knowledge, &"met_silas_day1"):
		pending.append(GameLocale.pick("Заглянуть в салун «Медный Мул».", "Drop by the Copper Mule Saloon."))
	if _knows(knowledge, &"heard_boone_1885_inquest") and not _knows(knowledge, &"inspected_boone_inquest_1885"):
		pending.append(GameLocale.pick("Проверить акт 1885 г. у маршала.", "Ask the marshal about the 1885 inquest."))
	if (_knows(knowledge, &"heard_mj_wire_call") or _knows(knowledge, &"read_brakeman_clearance_slip")) \
			and not _knows(knowledge, &"inspected_mj_gate"):
		pending.append(GameLocale.pick("Осмотреть ворота ветки MJ к северо-востоку от депо.",
			"Inspect the MJ spur gate northeast of the depot."))
	if pending.is_empty():
		pending.append(GameLocale.pick("Я записал всё, что пока удалось узнать.", "I've written down what I know so far."))
	var header := GameLocale.pick("ДНЕВНЫЕ НИТИ В БЛЭК-КРИКЕ:\n", "OPEN LEADS IN BLACK CREEK:\n")
	return header + "  • " + "\n  • ".join(pending)
