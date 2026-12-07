extends SceneTree
## Protects Block 1 contracts: phase-aware town door knocks, 1890s RU/EN literary voice,
## cold-open personal stakes (P01/W), Night 1 pure MARK/GAP group cadence, and
## NightGuidanceController RU reaction localization.
##   godot --headless --audio-driver Dummy --path . --script tests/town/block1_world_and_voice_test.gd

var _passed := 0
var _failed := 0

const BANNED_MODERNISMS := [
	"нахер", "нахрен", "нахера", "сука", "бляд", "херн",
	"свалил", "по роже", "башка", "башки", "бакс", "впарива", "зажал",
]


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, desc: String) -> bool:
	if ok:
		_passed += 1
		print("  PASS: " + desc)
	else:
		_failed += 1
		printerr("  FAIL: " + desc)
	return ok


func _has_modernism(text: String) -> String:
	var low := text.to_lower()
	for term: String in BANNED_MODERNISMS:
		if low.contains(term):
			return term
	return ""


func _run() -> void:
	print("--- Starting Block 1 World & Voice Test Suite ---")
	var campaign := root.get_node_or_null("CampaignState") as CampaignStateStore
	var world := root.get_node_or_null("WorldState") as WorldStateStore
	var knowledge := root.get_node_or_null("KnowledgeState") as KnowledgeStateStore
	if not _check(campaign != null and world != null and knowledge != null, "Autoload stores available"):
		quit(1)
		return

	# 1. Phase-aware door knocks
	for locale in ["ru", "en"]:
		GameLocale.lock_language_for_test(locale)
		var assay_day := BlackCreekExteriorController.door_knock_reply(
			&"assay_door", CampaignStateStore.PHASE_DAY_TOWN)
		var smithy_day := BlackCreekExteriorController.door_knock_reply(
			&"smithy_door", CampaignStateStore.PHASE_DAY_TOWN)
		var chron_day := BlackCreekExteriorController.door_knock_reply(
			&"chronicle_door", CampaignStateStore.PHASE_DAY_TOWN)
		var merc_day := BlackCreekExteriorController.door_knock_reply(
			&"mercantile_door", CampaignStateStore.PHASE_DAY_TOWN)

		var assay_dawn := BlackCreekExteriorController.door_knock_reply(
			&"assay_door", CampaignStateStore.PHASE_DAWN_WALK)
		var smithy_dawn := BlackCreekExteriorController.door_knock_reply(
			&"smithy_door", CampaignStateStore.PHASE_DAWN_WALK)
		var chron_dawn := BlackCreekExteriorController.door_knock_reply(
			&"chronicle_door", CampaignStateStore.PHASE_DAWN_WALK)
		var merc_dawn := BlackCreekExteriorController.door_knock_reply(
			&"mercantile_door", CampaignStateStore.PHASE_DAWN_WALK)

		if locale == "ru":
			_check(not assay_day.contains("до утра") and assay_day.contains("полуд"),
				"RU daytime assay_door reflects noon hour, not 'till morning'")
			_check(smithy_day.contains("дым") and not smithy_day.contains("остыл"),
				"RU daytime smithy_door reflects smoking forge")
		else:
			_check(not assay_day.contains("till morning") and assay_day.to_lower().contains("noon"),
				"EN daytime assay_door reflects noon hour, not 'till morning'")
			_check(smithy_day.to_lower().contains("smoke") and not smithy_day.to_lower().contains("cold"),
				"EN daytime smithy_door reflects smoking forge")
			_check(assay_dawn == "Bolted tight till morning.",
				"EN non-day assay_door preserves exact door_knock_delay_test contract")
			_check(chron_dawn == "Dead inside. Press is cold, only stale newsprint through the keyhole.",
				"EN non-day chronicle_door preserves exact door_knock_delay_test contract")

		_check(chron_day != chron_dawn and merc_day != merc_dawn and assay_day != assay_dawn and smithy_day != smithy_dawn,
			"Daytime replies differ from dawn replies (%s)" % locale)

	# 2. 1890s Voice Hygiene Guard
	GameLocale.lock_language_for_test("ru")
	var hygiene_violations: Array[String] = []
	for filed_flag in [&"", &"committed_water_core_hook", &"committed_watcher_core_hook"]:
		for saw_flag in [false, true]:
			knowledge.reset_for_new_game()
			if not filed_flag.is_empty():
				knowledge.learn(filed_flag)
			if saw_flag:
				knowledge.learn(&"saw_window_event")
			for line in DawnWalkThoughts.build_dawn_thoughts(knowledge, campaign):
				var hit := _has_modernism(line)
				if not hit.is_empty():
					hygiene_violations.append("dawn:%s" % hit)
	var sunny_hit := _has_modernism(DawnWalkThoughts.build_sunny_morning_thought())
	if not sunny_hit.is_empty():
		hygiene_violations.append("sunny:%s" % sunny_hit)
	for door_id in [&"chronicle_door", &"assay_door", &"mercantile_door", &"clinic_door",
			&"smithy_door", &"calaboose_door", &"chapel_door"]:
		for ph in [CampaignStateStore.PHASE_DAY_TOWN, CampaignStateStore.PHASE_DAWN_WALK]:
			var hit := _has_modernism(BlackCreekExteriorController.door_knock_reply(door_id, ph))
			if not hit.is_empty():
				hygiene_violations.append("%s:%s" % [door_id, hit])
	var graph := load("res://data/dialogue/silas_day1.tres") as DialogueGraphData
	_check(graph != null, "silas_day1.tres loads as DialogueGraphData")
	var length_ok := true
	if graph != null:
		for n in graph.nodes:
			if n.is_router():
				continue
			if n.text_ru.length() > 128 or n.text_en.length() > 128:
				length_ok = false
			var hit := _has_modernism(n.text_ru)
			if not hit.is_empty():
				hygiene_violations.append("%s:%s" % [n.node_id, hit])
			for ch in n.choices:
				var chit := _has_modernism(ch.text_ru)
				if not chit.is_empty():
					hygiene_violations.append("%s:%s" % [ch.choice_id, chit])
	_check(hygiene_violations.is_empty(),
		"Zero banned modernisms across dawn thoughts, doors, and silas_day1 (hits=%s)" % str(hygiene_violations))
	_check(length_ok, "All silas_day1 spoken RU/EN lines remain <= 128 chars")

	# 3. Cold open personal stakes (P01/W)
	campaign.reset_for_new_game()
	campaign.phase = CampaignStateStore.PHASE_NIGHT_APPROACH
	campaign.pending_spawn_point = &"night_arrival"
	var ext_scene := load("res://scenes/town/black_creek_exterior.tscn") as PackedScene
	var ext := ext_scene.instantiate() as BlackCreekExteriorController
	ext.enable_psx_rendering = false
	root.add_child(ext)
	await process_frame
	await process_frame
	var intro := ext.get_node_or_null("NightApproachIntro") as NightApproachIntro
	_check(intro != null, "NightApproachIntro exists in PHASE_NIGHT_APPROACH")
	if intro != null:
		for locale in ["ru", "en"]:
			GameLocale.lock_language_for_test(locale)
			intro.refresh_locale()
			_check(intro._order_body.text.contains("P01/W") and intro._title_label.text == "FORM 19",
				"Cold open order body includes P01/W and FORM 19 title (%s)" % locale)
	ext.queue_free()
	await process_frame

	# 4. Tape Register pure MARK/GAP group-count contract
	var alphabet := load("res://data/morse/m1_american_morse_alphabet.tres") as AmericanMorseAlphabetData
	var profile := load("res://data/morse/m1_morse_playback_profile.tres") as MorsePlaybackProfileData
	var encoder := AmericanMorseEncoder.new()
	var compiler := MorseScheduleCompiler.new()
	var seq := encoder.encode("MJ WATER", alphabet)
	var schedule := compiler.compile(seq, profile)
	var tape := load("res://scenes/telegraph/tape_register.tscn").instantiate() as TapeRegisterController
	var sched := MorseRuntimeScheduler.new()
	sched.auto_process = false
	root.add_child(sched)
	root.add_child(tape)
	await process_frame
	tape.connect_scheduler(sched)

	_check(tape.get_latest_fed_group_summary() == "", "Empty TapeRegister returns empty group summary")
	GameLocale.lock_language_for_test("en")
	_check(not tape.get_viewer_footer().is_empty(), "Empty TapeRegister still provides base viewer footer")

	sched.start(schedule)
	sched.advance_time(schedule.total_duration_seconds + 0.5)
	var groups: PackedInt32Array = TapeRegisterController.count_word_groups(tape.get_fed_record())
	_check(groups == PackedInt32Array([2, 5]),
		"count_word_groups on 'MJ WATER' yields [2, 5] preserving internal R space (got %s)" % str(groups))
	for locale in ["ru", "en"]:
		GameLocale.lock_language_for_test(locale)
		_check(tape.get_latest_fed_group_summary().contains("2 + 5") and tape.get_viewer_footer().contains("2 + 5"),
			"TapeRegister group summary & viewer footer surface '2 + 5' (%s)" % locale)

	# Slack-spring feed guard
	var seq2 := encoder.encode("HI", alphabet)
	var sched2_data := compiler.compile(seq2, profile)
	tape.spring_tension = 0.40
	sched.start(sched2_data)
	sched.advance_time(sched2_data.total_duration_seconds + 0.5)
	_check(tape.get_latest_fed_group_summary().contains("2 + 5"),
		"Slack spring below SLACK_TENSION keeps un-fed marks hidden behind rollers")

	tape.queue_free()
	sched.queue_free()
	await process_frame

	# 5. NightGuidanceController RU reaction localization & m1_guidance.tres compare clarity
	var prod_data := load("res://data/night_guidance/m1_guidance.tres") as NightGuidanceData
	_check(prod_data != null and prod_data.reactions.size() == 1
		and not prod_data.reaction_for(&"tape_cadence_read").is_empty(),
		"Production suppresses generic reactions; only inspecting the cadence has a bespoke response")
	var tools_ok := prod_data.entry_for(&"compare").is_empty()
	for lang in ["ru", "en"]:
		GameLocale.lock_language_for_test(lang)
		var copy := SeatedHudCopy._verify_step(2)
		var hint := copy[0] + " " + copy[1]
		tools_ok = tools_ok and hint.contains(GameLocale.pick("лента регистра", "register tape"))
		tools_ok = tools_ok and hint.contains("[T]") and not hint.contains("WATER") and not hint.contains("WATCHER")
	_check(tools_ok, "DutyStrip alone names the register without leaking WATER or WATCHER")

	var test_data := prod_data.duplicate(true) as NightGuidanceData
	test_data.reactions = [{"id": &"call", "text": "The office call.", "text_ru": "Вызывают станцию.", "duration": 7.0}]
	var guidance := NightGuidanceController.new()
	guidance.data = test_data
	guidance.set_context(&"entry", false)
	GameLocale.lock_language_for_test("ru")
	guidance.react(&"call")
	guidance.advance_guidance(0.1)
	_check(guidance.current_text == "Вызывают станцию.",
		"NightGuidanceController.react() localizes reaction to RU")
	guidance.advance_guidance(8.0)
	GameLocale.lock_language_for_test("en")
	guidance.react(&"call")
	guidance.advance_guidance(0.1)
	_check(guidance.current_text == "The office call.",
		"NightGuidanceController.react() localizes reaction to EN")
	guidance.free()

	GameLocale.clear_test_override()
	campaign.reset_for_new_game()
	world.reset_for_new_game()
	knowledge.reset_for_new_game()
	print("Block 1 tests: %d PASS, %d FAIL" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
