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
		GameLocale.pick("ТЕТРАДЬ ЭЛИАСА КРЕЙНА", "ELIAS CRANE — CASE NOTEBOOK"),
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
		out = "OPERATOR CASEBOOK — DAY %d (APRIL 1890)\n────────────────────────────────────────\n" % day_num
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
	var progress := get_question_progress(knowledge)
	var signed_at := knowledge.recall_value(&"signed_on_at", "") if knowledge != null else ""
	if not signed_at.is_empty():
		out += GameLocale.pick("В журнале заступил: %s\n", "Signed on in ledger: %s\n") % signed_at

	out += "\n" + _section(
		GameLocale.pick("I. Что не так с водой и моей рукой?", "I. What is wrong with the water and my hand?"),
		_bullets_q1(knowledge, ru), ru, progress[0]
	)
	out += "\n" + _section(
		GameLocale.pick(
			"II. Что случилось с матерью (P01/W) и отцом?",
			"II. What happened to Mother (P01/W) and Father?"
		),
		_bullets_q2(knowledge, rent_str, ru), ru, progress[1]
	)
	out += "\n" + _section(
		GameLocale.pick(
			"III. Кто на самом деле подписал Form 19 14.10.1885?",
			"III. Who really signed Form 19 on Oct. 14, 1885?"
		) if _knows(knowledge, &"heard_boone_signature_doubt") or _knows(knowledge, &"inspected_boone_inquest_1885")
		else GameLocale.pick("III. Следы в городских архивах", "III. Town records"),
		_bullets_q3(knowledge, ru), ru, progress[2]
	)
	out += "\n" + _section(
		GameLocale.pick("IV. Что я слышал и видел", "IV. What I heard and saw"),
		_bullets_q4(knowledge, ru), ru, progress[3]
	)
	out += "\n" + _open_leads_block(knowledge, campaign)
	return out


static func _section(title: String, bullets: Array[String], ru: bool, progress: Dictionary) -> String:
	var block := title + "  " + PROGRESS.label(progress["pillars_found"]) + "\n"
	if bullets.is_empty():
		block += "  — Пока нет записей.\n" if ru else "  — No entries yet.\n"
		return block
	for item in bullets:
		block += "  • " + item + "\n"
	return block


static func _knows(knowledge: KnowledgeStateStore, fact_id: StringName) -> bool:
	return knowledge != null and knowledge.knows(fact_id)


static func _bullets_q1(knowledge: KnowledgeStateStore, ru: bool) -> Array[String]:
	var lines: Array[String] = []
	if _knows(knowledge, &"bought_pipe_tobacco"):
		lines.append(GameLocale.pick("Кисет табака куплен: посмотрю, удержит ли дым руку от дрожи.",
			"Bought a pouch of tobacco. I'll see if a pipe steadies the hand."))
	if _knows(knowledge, &"bought_clean_lamp_oil"):
		lines.append(GameLocale.pick("Взял чистое масло: проверю, станет ли ровнее свет над бланком.",
			"Bought clean lamp oil. I'll see whether the light holds steadier over the form."))
	if _knows(knowledge, &"heard_amos_well_warning"):
		lines.append("Старик Амос: после обвала 1885 г. вода из колодца пошла рыжая и горчит медью; он "
			+ "пьёт её четвёртый год." if ru
			else "Old Amos: well turned rusty and copper-bitter right after the 1885 cave-in; he has drunk it four years.")
	if _knows(knowledge, &"heard_flint_sterling_permit"):
		lines.append("Флинт сознался: место у главной улицы подписал Стерлинг — конторе дешевле держать "
			+ "шарлатана, чем чинить шахту." if ru
			else "Flint admitted Sterling signed his main-street stand—cheaper for BC&W to keep a quack than fix the mine.")
	if _knows(knowledge, &"bought_flint_tonic"):
		lines.append("Куплен эликсир Флинта (25¢) — мята и спирт на чистой привозной воде; может унять "
			+ "ночную дрожь руки." if ru
			else "Bought Flint's Golden Elixir (25¢)—peppermint and spirits on pure spring water; may steady a night tremor.")
	var filed_word := knowledge.recall_value(&"filed_word_core_hook", "") if knowledge != null else ""
	if _knows(knowledge, &"committed_water_core_hook"):
		var word := filed_word if not filed_word.is_empty() else "WATER"
		lines.append(
			"Ночь 1, ветка MJ: лента отбила 5 знаков («%s»), хотя рука выводила 7." % word if ru
			else "Night 1, MJ wire: tape struck 5 groups (\"%s\"), though my hand wrote 7 letters." % word
		)
	elif _knows(knowledge, &"committed_watcher_core_hook"):
		var word := filed_word if not filed_word.is_empty() else "WATCHER"
		lines.append(
			"Ночь 1, ветка MJ: в копию пошло слово «%s» вместо короткого вызова с ленты." % word if ru
			else "Night 1, MJ wire: filed \"%s\" instead of the shorter signal on the tape." % word
		)
	elif _knows(knowledge, &"amendment_entered_core_hook"):
		lines.append(
			"Ночь 1: на вызове с мёртвой ветки MJ пришлось править собственную строку (%s)." % filed_word if ru
			else "Night 1: had to amend my own handwriting on the dead MJ call (%s)." % filed_word
		)
	elif _knows(knowledge, &"core_hook_commit_lapsed"):
		lines.append(
			"Ночь 1: вызов с ветки MJ ушёл в просрочку без подшитой копии." if ru
			else "Night 1: the unscheduled MJ call lapsed without a filed copy."
		)
	if _knows(knowledge, &"inspected_mj_gate"):
		lines.append(
			"Ворота MJ: замок ржавый, цепь свежая (карантин с июня 1885 г.); к ручью тянется рыжий осадок." if ru
			else "MJ gate: rusted padlock, fresh chain (June 1885 groundwater quarantine); rusty silt runs toward the creek."
		)
	if _knows(knowledge, &"drank_well_water"):
		lines.append(
			"Городской колодец: ледяная вода отдаёт медью и железом; на кромке сруба та же рыжая накипь." if ru
			else "Town well: ice-cold water carries a copper-iron tang; the same rusty ochre crust coats the curb."
		)
	if _knows(knowledge, &"inspected_flint_wagon"):
		lines.append(
			"Повозка Флинта: синие склянки на мяте, спирту и лаудануме замешаны на привозной воде; место выдал Стерлинг."
			if ru else
			"Flint's wagon: cobalt bottles of peppermint, spirits & laudanum on spring water; Sterling signed his permit."
		)
	if _knows(knowledge, &"heard_silas_amos_flint_rumor"):
		lines.append(
			"Сайлас: старик Амос клянётся, что вода в колодце скребёт когтями; Флинт продаёт эликсир от дрожи по 25¢."
			if ru else
			"Silas: Old Amos swears something claws the well; Flint hawks copper tonic for 'night tremors' at 25¢."
		)
	if _knows(knowledge, &"heard_silas_sterling_flint_hint"):
		lines.append(
			"Сайлас проговорился: место у крыльца шарлатану Флинту отмерил лично ревизор Стерлинг." if ru
			else "Silas let slip: company auditor Sterling personally allotted Flint his prime spot by the porch."
		)
	if _knows(knowledge, &"heard_silas_jed_prank"):
		lines.append(
			"Дневной сменщик Джед Мерсер вчера искал в лавке Миллера «банку запасных точек Морзе»." if ru
			else "Day relief Jed Mercer went round Miller's store asking for a 'jar of spare Morse dots.'"
		)
	if _knows(knowledge, &"read_chronicle_apr14"):
		lines.append(
			"Chronicle (14 апр.): вода у моста поднялась на две зарубки; ветка MJ закрыта для порожних вагонов." if ru
			else "Chronicle (Apr 14): creek rose two notches at the bridge; MJ spur remains closed to empties."
		)
	return lines


static func _bullets_q2(knowledge: KnowledgeStateStore, rent_str: String, ru: bool) -> Array[String]:
	var lines: Array[String] = []
	if _knows(knowledge, &"paid_clara_rent"):
		lines.append(GameLocale.pick("Постой Кларе уплачен. Плата за крышу — $4.00.",
			"Clara's board is paid. Four dollars for a roof."))
	if _knows(knowledge, &"took_sterling_advance"):
		lines.append(GameLocale.pick("Стерлинг выдал $5.00 под расписку к воскресной сверке.",
			"Sterling advanced $5.00 on my signature ahead of Sunday's hearing."))
	if _knows(knowledge, &"heard_clara_clinic_key"):
		lines.append("Клара Харгроув: д-р Артур Крейн просил не отдавать записи конторе BC&W; запасной "
			+ "ключ от врачебницы у неё." if ru
			else "Clara Hargrove: late Dr. Arthur Crane asked her to keep his books from BC&W; she holds the spare clinic key.")
	lines.append(
		"В кармане с Приказом № 41 — обрывок с шифром P01/W; ради него и матери я вернулся в Блэк-Крик." if ru
		else "Tucked beside Order 41 is a torn slip reading P01/W—the reason I came back to Black Creek."
	)
	if _knows(knowledge, &"inspected_clinic_plaque"):
		lines.append(
			"Врачебница д-ра Артура Крейна закрыта с ноября 1885 г.; запасной ключ хранит миссис Харгроув." if ru
			else "Dr. Arthur Crane's office has stood closed since Nov. 1885; Mrs. Hargrove keeps the spare key."
		)
	if _knows(knowledge, &"read_boarding_register"):
		lines.append(
			"Книга пансиона: комната № 3 заперта с прошлой осени; постой %s по средам." % rent_str if ru
			else "Boarding register: Room 3 locked since last fall; %s board settles Wednesday." % rent_str
		)
	return lines


static func _bullets_q3(knowledge: KnowledgeStateStore, ru: bool) -> Array[String]:
	var lines: Array[String] = []
	if _knows(knowledge, &"inspected_boone_inquest_1885"):
		lines.append(GameLocale.pick("Акт Буна: подпись на Form 19 — E.C., не J.C. Оригиналы лент забрала BC&W.",
			"Boone's inquest: Form 19 bears E.C., not J.C. The BC&W took the original strips."))
	if _knows(knowledge, &"read_rourke_wanted_bill"):
		lines.append(GameLocale.pick("Денвер ищет шулера Калеба Рурка. Последний след — ветка BC&W.",
			"Denver wants cardsharp Caleb Rourke. Last seen on the BC&W spur."))
	if _knows(knowledge, &"read_boone_desk_log"):
		lines.append(GameLocale.pick("В журнале Буна: Стерлинг просил караул у MJ; пришла посылка от 1885 года.",
			"Boone's log: Sterling wanted a watch at MJ; a parcel from 1885 turned up."))
	if _knows(knowledge, &"inspected_boone_gun_rack"):
		lines.append(GameLocale.pick("Винчестеры Буна заперты под стальной полосой.",
			"Boone keeps both Winchesters locked behind a steel strap."))
	if _knows(knowledge, &"inspected_parish_ledger_1885"):
		lines.append(GameLocale.pick(
			"Книга погребений: 11 из штрека № 4, среди них Томас Вэнс. BC&W внесла $200 «на ремонт крыши».",
			"Burial register: eleven from No. 4, including Thomas Vance. BC&W paid $200 ‘for repairs to the roof.’"))
	if _knows(knowledge, &"read_matteo_note"):
		lines.append(GameLocale.pick(
			"Маттео оставил одиннадцать свечей за горняков. На полях записки — простые числа от 2 до 19.",
			"Matteo left eleven candles burning for the miners. Prime numbers from 2 to 19 in the margin."))
	if _knows(knowledge, &"heard_ruby_pike_faro"):
		lines.append("Руби Делакруа: сторож Холлис Пайк с ветки MJ ставит в Фаро на 7 и 11 и держит на "
			+ "столе потухший фонарь." if ru
			else "Ruby Delacroix: MJ watchman Hollis Pike sets a dead lantern on the Faro cloth and bets 7 and 11.")
	if _knows(knowledge, &"heard_ruby_silas_grief"):
		lines.append("Руби: в обвале 14 октября 1885 г. погиб брат Сайласа Томас Вэнс; с тех пор Сайлас "
			+ "растит племянницу Нору." if ru
			else "Ruby: Silas lost his brother Thomas Vance in the Oct. 14, 1885 collapse and has raised niece Nora since.")
	if _knows(knowledge, &"heard_boone_1885_inquest"):
		lines.append(GameLocale.pick("Шериф Бун: окружной акт дознания 1885 г. хранится у него в запертом ящике.",
			"Sheriff Boone: the county inquest from 1885 sits in his locked drawer."))
	if _knows(knowledge, &"heard_boone_signature_doubt"):
		lines.append(GameLocale.pick("Бун: на той копии Form 19 стояла не подпись Коула.",
			"Boone: that copy of Form 19 did not carry Cole's signature."))
	if _knows(knowledge, &"inspected_depot_notices"):
		lines.append(
			"Доска депо (Приказ № 44): ветка рудника MJ закрыта с 14 октября 1885 года." if ru
			else "Depot board (Order 44): Mine Junction spur closed since Oct. 14, 1885."
		)
	if _knows(knowledge, &"heard_silas_mj_1885"):
		lines.append(
			"Сайлас: 14 октября 1885 г. под сланцем завалило 11 горняков; правление списало на сырой порох." if ru
			else "Silas: 11 miners buried under slate on Oct. 14, 1885; directors blamed damp powder."
		)
	if _knows(knowledge, &"heard_silas_cole_vanished"):
		lines.append(
			"В ту ночь ключ бросил старый телеграфист Джозеф Коул — оставил мальчишку на смене и сгинул." if ru
			else "Old operator Joseph Cole walked off the key that night—left some kid on watch and vanished."
		)
	return lines


static func _bullets_q4(knowledge: KnowledgeStateStore, ru: bool) -> Array[String]:
	var lines: Array[String] = []
	if _knows(knowledge, &"read_brakeman_clearance_slip"):
		lines.append(GameLocale.pick("Записка тормозного: человек без фонаря у 4-й версты; линия MJ заземлена.",
			"Brakeman's slip: a man without a lantern at the 4th mile; the MJ wire was grounded."))
	if _knows(knowledge, &"heard_amos_underground_knock"):
		lines.append("Амос: в полночь со дна колодца кто-то трижды бьёт по железу, а на рассвете у депо — "
			+ "ни единого следа." if ru
			else "Amos: at midnight iron knocks three times below the well, yet come dawn there isn't "
			+ "a boot print by the depot.")
	if _knows(knowledge, &"saw_window_event"):
		lines.append(
			"За северным стеклом у забора стоял человек без фонаря; к рассвету под окном — ни следа." if ru
			else "A figure stood beyond the north pane without a lantern; by dawn, zero boot prints in the mud."
		)
	if _knows(knowledge, &"heard_hidebehind_folktale"):
		lines.append(
			"Байка лесорубов про Прятуна: стоит ровно за тем окном, куда ты сейчас не смотришь." if ru
			else "Lumberjack yarn of the Hidebehind: stands behind whichever window you aren't watching."
		)
	if _knows(knowledge, &"heard_silas_pike_hint"):
		lines.append(
			"Сайлас: сторож Холлис Пайк после второго стакана клянётся, что зарытые шпалы MJ ещё гудят." if ru
			else "Silas: watchman Hollis Pike swears after two pours those buried MJ ties still hum."
		)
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
	if _knows(knowledge, &"heard_clara_clinic_key") and not _knows(knowledge, &"inspected_clinic_plaque"):
		pending.append(GameLocale.pick("Осмотреть врачебницу отца, о которой сказала Клара.",
			"Look for Father's clinic, the one Clara mentioned."))
	elif _knows(knowledge, &"inspected_clinic_plaque") and not _knows(knowledge, &"heard_clara_clinic_key"):
		pending.append(GameLocale.pick("Спросить Клару о ключе от врачебницы.",
			"Ask Clara about the key to Father's clinic."))
	if (_knows(knowledge, &"heard_mj_wire_call") or _knows(knowledge, &"read_brakeman_clearance_slip")) \
			and not _knows(knowledge, &"inspected_mj_gate"):
		pending.append(GameLocale.pick("Осмотреть ворота ветки MJ к северо-востоку от депо.",
			"Inspect the MJ spur gate northeast of the depot."))
	if pending.is_empty():
		pending.append(GameLocale.pick("Я записал всё, что пока удалось узнать.", "I've written down what I know so far."))
	var header := GameLocale.pick("ДНЕВНЫЕ НИТИ В БЛЭК-КРИКЕ:\n", "OPEN LEADS IN BLACK CREEK:\n")
	return header + "  • " + "\n  • ".join(pending)
