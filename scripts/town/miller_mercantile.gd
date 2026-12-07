extends "res://scripts/town/foundation_interior.gd"

const FITTINGS := preload("res://scripts/town/miller_mercantile_furnishings.gd")
const LEDGER := preload("res://data/town/miller_supply_ledger.tres")
const POST := preload("res://data/town/miller_postal_notice.tres")
const OIL := &"clean_lamp_oil"
const PRICE := 35

func _ready() -> void:
	mount(FITTINGS, true)
	target("SupplyLedger", FITTINGS.LEDGER, Vector3(0.49,0.15,0.37),
		"Прочесть торговую книгу", "Read the Supply Ledger", read_document.bind(LEDGER, &"read_miller_supply_ledger"))
	target("PostalWicket", FITTINGS.POST, Vector3(0.76,0.59,0.29), "Прочесть расписание почты", "Read the Mail Times",
		read_document.bind(POST, &"read_miller_postal_notice"))
	target("CleanOil", FITTINGS.OIL, Vector3(0.36,0.30,0.23),
		"Купить чистое масло — 35¢", "Buy Clean Lamp Oil — 35¢", _buy_oil)
	target("NoticeBoard", FITTINGS.BOARD, Vector3(0.21,0.68,0.75), "Осмотреть доску лавки", "Inspect the Store Notices",
		inspect.bind("У Миллера в долг больше не отпускают. На доске приколота старая квитанция за муку.",
			"Miller won't sell on tick anymore. There's an old flour receipt tacked to the board.",
			&"inspected_miller_notice_board"))
	target("MercantileExit", FITTINGS.EXIT, Vector3(1.20,2.27,0.20), "Выйти на крыльцо лавки",
		"Step Out to the Store Porch", leave.bind(&"mercantile_porch"))
	refresh_locale()

func refresh_locale() -> void:
	super.refresh_locale()
	if campaign().has_pocket_item(OIL):
		targets["CleanOil"].prompt_text = GameLocale.pick("Чистое масло уже куплено", "Clean Lamp Oil Already Bought")
		interaction.refresh_prompt()

func _buy_oil() -> void:
	match campaign().purchase_supply(OIL, PRICE, knowledge(), &"bought_clean_lamp_oil"):
		&"bought":
			thoughts.show_thought(GameLocale.pick("Тридцать пять центов. Это масло не коптит.",
				"Thirty-five cents. This oil won't smoke."))
		&"already_owned":
			thoughts.show_thought(GameLocale.pick("Одной канистры на смену хватит.", "One tin will see me through the watch."))
		_:
			thoughts.show_thought(GameLocale.pick(
				"Миллер в долг не даёт. А у меня нет и тридцати пяти центов.",
				"Miller gives no credit. I haven’t even thirty-five cents."))
	refresh_locale()
