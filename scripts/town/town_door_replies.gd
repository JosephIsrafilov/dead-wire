extends RefCounted

static func get_reply(id: StringName, phase: StringName) -> String:
	var is_day := phase == CampaignStateStore.PHASE_DAY_TOWN
	match id:
		&"chronicle_door":
			if is_day:
				return GameLocale.pick(
					"Под дверью дрожат половицы. Набирают новый номер; свежий выпуск оставили на стойке снаружи.",
					"The boards shiver under the door. They are setting the next issue; the fresh paper is on the rack."
				)
			return GameLocale.pick(
				"Глухо. Станок молчит, из скважины тянет залежалой газетной бумагой.",
				"Dead inside. Press is cold, only stale newsprint through the keyhole."
			)
		&"assay_door":
			if is_day:
				return GameLocale.pick(
					"Окно кассира прикрыто на полуденный час. За стеклом шуршат "
					+ "конторские книги — расчёт смен после полудня.",
					"The paymaster's wicket is shuttered for the noon hour. "
					+ "Ledgers rustle behind the glass—wages open after midday."
				)
			return GameLocale.pick(
				"Засов изнутри — контора заперта до утра.",
				"Bolted tight till morning."
			)
		&"mercantile_door":
			if is_day:
				return GameLocale.pick(
					"На стекле «РАЗБОР ПОЧТЫ». За маслом и табаком Миллер велел подходить к прилавку на крыльце.",
					"The sign reads SORTING MAIL. Miller is serving oil and tobacco at the porch counter."
				)
			return GameLocale.pick(
				"Дверь на замке. Почту Миллер всё равно в руки не отдаст раньше срока.",
				"Locked. Old Miller won't hand over the mail early anyway."
			)
		&"clinic_door":
			return GameLocale.pick(
				"Никто не откликается... с ноября восемьдесят пятого за этими ставнями ни души.",
				"Nobody answers... not a living soul behind those shutters since November eighty-five."
			)
		&"smithy_door":
			if is_day:
				return GameLocale.pick(
					"Из трубы тянет угольным дымом, но ворота на крюке — "
					+ "Ковальски ушёл на перегон править стрелку.",
					"Coal smoke drifts from the flue, yet the gates are hooked—"
					+ "Kowalski's down on the siding dressing track iron."
				)
			return GameLocale.pick(
				"Угли присыпаны золой, наковальня молчит. Кузнец давно ушёл со двора.",
				"Coals banked in ash and the anvil's quiet. The smith knocked off hours ago."
			)
		&"calaboose_door":
			return GameLocale.pick(
				"Железный засов толщиной в руку — слава богу, с этой стороны.",
				"Iron bar thick as a wrist—thank heaven it's on this side of the cell."
			)
		&"chapel_door":
			return GameLocale.pick(
				"Щеколда тяжёлая, не заперто... может, потом зайду, "
				+ "посидеть в тишине хоть минуту.",
				"Heavy iron latch, not locked... might step inside later "
				+ "just to sit out of the wind for a minute."
			)
	return ""
