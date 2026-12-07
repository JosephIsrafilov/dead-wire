extends RefCounted


static func tutorial_prompt(step: int) -> Array[String]:
	match step:
		1:
			return [
				"ЛКМ по карте — ставка ЗА неё. Тяни пару из латунной коробки или жми Пробел: "
				+ "1-я карта играет за банк (красная), 2-я — за тебя (зелёная).",
				"Left-click a card to back it. Click the brass box or press Space to pull two cards: "
				+ "the first plays for the bank (red), the second plays for you (green)."]
		2:
			return [
				"ПКМ кладёт Коппер — ставку ПРОТИВ карты: тебе платит 1-я карта. "
				+ "Я поставлю рядом. Если моя карта не выйдет, фишка останется на сукне.",
				"Right-click to bet AGAINST a card with a copper. Now the first card pays you. "
				+ "I'll bet beside you. If my rank misses both cards, my chip stays on the baize."]
		3:
			return [
				"Бусины показывают, сколько карт этого номинала ещё в коробке. Ставь на золотую: "
				+ "одна бусина — второй такой карты нет, сплита не будет.",
				"The beads count what's left of each rank. Back the gold card: one bead means "
				+ "there's no second card of that rank, so there's no split."]
		_:
			return ["В коробке три карты. Угадай порядок первых двух за 4 к 1.",
				"Three cards left. Call the order of the first two for 4 to 1."]


static func finale_cue(slot: int) -> String:
	return GameLocale.pick("Выбери, какая карта выйдет 1-й (Банку) · 4 к 1",
		"Pick the card that comes out 1st (Bank) · 4 to 1") if slot == 0 else GameLocale.pick(
		"Теперь выбери 2-ю (Тебе) · 4 к 1", "Now pick the 2nd card (Player) · 4 to 1")


static func spot_controls() -> String:
	return GameLocale.pick("ЛКМ: ставка · ПКМ: Коппер · СКМ/Shift+ЛКМ: снять",
		"LMB: bet · RMB: Copper · MMB/Shift+LMB: remove")


static func phase_badge(phase: StringName) -> String:
	match phase:
		&"bank": return GameLocale.pick("1-я · БАНК", "1st · BANK")
		&"player": return GameLocale.pick("2-я · ИГРОК", "2nd · PLAYER")
		&"split": return GameLocale.pick("ДУБЛЬ · СПЛИТ", "SPLIT!")
	return ""


static func outcome_badge(outcome: StringName, amount: int) -> String:
	match outcome:
		&"win": return GameLocale.pick("+%d¢ ПОБЕДА!", "+%d¢ WIN!") % amount
		&"copper": return GameLocale.pick("+%d¢ КОППЕР!", "+%d¢ COPPER!") % amount
		&"loss": return GameLocale.pick("−%d¢ БАНКУ", "−%d¢ HOUSE") % amount
		&"split": return GameLocale.pick("СПЛИТ −50%", "SPLIT −50%")
		&"riding": return GameLocale.pick("В ИГРЕ · %d¢", "RIDING · %d¢") % amount
		&"demo": return GameLocale.pick("ПРИМЕР · %d¢", "DEMO · %d¢") % amount
	return ""
