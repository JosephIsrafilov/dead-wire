extends RefCounted

const PILLAR_STREET := &"street"
const PILLAR_PEOPLE := &"people"
const PILLAR_ARCHIVE := &"archive"
const QUESTIONS := [
	{
		PILLAR_STREET: [&"drank_well_water", &"inspected_flint_wagon", &"bought_flint_tonic",
			&"bought_pipe_tobacco", &"bought_clean_lamp_oil"],
		PILLAR_PEOPLE: [&"heard_amos_well_warning", &"heard_silas_amos_flint_rumor", &"heard_flint_sterling_permit",
			&"heard_silas_jed_prank", &"heard_silas_sterling_flint_hint"],
		PILLAR_ARCHIVE: [&"committed_water_core_hook", &"committed_watcher_core_hook", &"amendment_entered_core_hook",
			&"core_hook_commit_lapsed"],
	},
	{
		PILLAR_STREET: [&"inspected_clinic_plaque", &"paid_clara_rent", &"took_sterling_advance"],
		PILLAR_PEOPLE: [&"heard_clara_clinic_key"],
		PILLAR_ARCHIVE: [&"read_boarding_register", &"inspected_parish_ledger_1885"],
	},
	{
		PILLAR_STREET: [&"inspected_depot_notices", &"read_chronicle_apr14", &"inspected_boone_gun_rack"],
		PILLAR_PEOPLE: [&"heard_silas_mj_1885", &"heard_silas_cole_vanished", &"heard_boone_1885_inquest",
			&"heard_ruby_silas_grief", &"heard_ruby_pike_faro"],
		PILLAR_ARCHIVE: [&"inspected_boone_inquest_1885", &"inspected_parish_ledger_1885", &"read_rourke_wanted_bill",
			&"read_boone_desk_log", &"read_matteo_note"],
	},
	{
		PILLAR_STREET: [&"inspected_mj_gate", &"saw_window_event"],
		PILLAR_PEOPLE: [&"heard_amos_underground_knock", &"heard_hidebehind_folktale", &"heard_silas_pike_hint"],
		PILLAR_ARCHIVE: [&"read_brakeman_clearance_slip", &"read_boone_desk_log"],
	},
]

static func question_progress(knowledge: KnowledgeStateStore) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for i in QUESTIONS.size():
		var routes: Dictionary = QUESTIONS[i]
		var pillars := 0
		var total := 0
		for pillar in routes:
			var count := 0
			for fact: StringName in routes[pillar]:
				count += int(knowledge != null and knowledge.knows(fact))
			pillars += int(count > 0)
			total += count
		rows.append({"index": i + 1, "pillars_found": pillars, "pillars_total": 3,
			"clues_found": total, "complete": pillars == 3})
	return rows

static func label(found: int) -> String:
	if found == 3:
		return GameLocale.pick("[3/3 — нить сведена]", "[3/3 — thread clear]")
	var ru := "[%d/3 опор]" if found == 0 else ("[%d/3 опора]" if found == 1 else "[%d/3 опоры]")
	return GameLocale.pick(ru, "[%d/3 thread]" if found == 1 else "[%d/3 threads]") % found
