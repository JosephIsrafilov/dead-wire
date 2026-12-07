extends SceneTree

var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	campaign.reset_for_new_game()
	campaign.day_index = 2
	var office := (load("res://scenes/office/m1_office.tscn") as PackedScene).instantiate() as M1OfficeController
	root.add_child(office)
	await process_frame
	office.get_node("IntroCard").skip_immediately()
	office.get_node("ShiftArrival").skip_immediately()
	var tension := office.get_node("TensionDirector") as TensionDirector
	var camera := office.player.camera
	var base := camera.fov
	office.player.seated_station_mode = true
	office.shift_director._station_display_hours = 27.5
	tension.menace = 0.88
	tension.advance(3.0)
	check(camera.fov < base and camera.fov >= base - 3.2, "Late menace narrows the seated FOV, never widens it")
	office.player.seated_station_mode = false
	tension.advance(0.1)
	check(is_equal_approx(camera.fov, base), "Standing restores the exact base FOV")
	for name in ["CoreHookDirector", "TelegramFlashCard", "ClaustrophobiaPressure", "PeripheralGazeCue", "OfficeAirAtmosphere"]:
		check(office.has_node(name), "Production office mounts " + name)
	check("soft_flash_transitions" in GameSettings.new(), "Settings expose the soft transitions preference")
	_check_night_two(office, campaign, tension)
	office.queue_free()
	await process_frame
	for outcome in [TelegraphScenarioData.OUTCOME_FILED_AS_COPIED, TelegraphScenarioData.OUTCOME_AMENDED_TRUE]:
		await _check_hook(campaign, outcome)
	_check_settings()
	var saloon := (load("res://scenes/town/interiors/copper_mule_saloon.tscn") as PackedScene).instantiate()
	root.add_child(saloon)
	check(saloon.has_node("SaloonAirAtmosphere/DoorRayWest") and saloon.has_node("SaloonAirAtmosphere/SunDust"),
		"Saloon mounts both dust and light sheets")
	saloon.queue_free()
	await process_frame
	quit(int(failures > 0))

func check(ok: bool, description: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + description)
	failures += int(not ok)

func _check_night_two(office: M1OfficeController, campaign: CampaignStateStore, tension: TensionDirector) -> void:
	var camera := office.player.camera
	var gaze := office.get_node("PeripheralGazeCue") as PeripheralGazeCue
	var pressure := office.get_node("ClaustrophobiaPressure") as ClaustrophobiaPressure
	var card := office.get_node("TelegramFlashCard") as TelegramFlashCard
	var air := office.get_node("OfficeAirAtmosphere") as OfficeAirAtmosphere
	var lamp := office.get_node("LampLife") as LampLife
	var furniture := office.get_node("Bookcase") as Node3D
	var before := furniture.transform
	var eye := (gaze.get_node("BookcaseNiche") as Node3D).global_position
	var direction := camera.global_position.direction_to(eye)
	camera.look_at(camera.global_position + direction.rotated(Vector3.UP, deg_to_rad(44.0)))
	tension.menace = 0.88
	campaign.day_index = 1
	gaze.force_anchor_for_test(0)
	gaze.advance(0.25)
	check(not gaze.is_cue_visible(), "Peripheral cue cannot run on Night 1")
	campaign.day_index = 2
	gaze.advance(0.25)
	check(gaze.is_cue_visible() and gaze.current_alpha <= 0.45, "Night 2 peripheral cue is visible in band and capped")
	var peak := gaze.current_alpha
	camera.look_at(eye)
	gaze.advance(0.01)
	check(gaze.is_cue_visible() and gaze.active_anchor_index == -1,
		"Direct gaze starts fading the visible cue instead of cutting it")
	gaze.advance(0.03)
	check(gaze.is_cue_visible() and gaze.current_alpha > 0.0 and gaze.current_alpha < peak
		and is_equal_approx(gaze._ink.albedo_color.a, gaze.current_alpha), "Fade updates actual mesh alpha")
	gaze.advance(0.03)
	check(not gaze.is_cue_visible() and gaze.current_alpha == 0.0 and gaze._ink.albedo_color.a == 0.0,
		"Direct gaze hides the cue and clears alpha within 0.08 s")
	check(gaze.cooldown_remaining >= 35.0 and gaze.cooldown_remaining <= 55.0,
		"Direct gaze starts a long cooldown")
	check(gaze.find_children("*", "AudioStreamPlayer3D", true, false).is_empty() and furniture.transform == before,
		"The Listener adds no sound source and moves no furniture")
	var director := office.shift_director
	var session := office.session_controller
	session.scheduler.auto_process = false
	check(director._play_on_wire("GO") > 0.0, "Fairness fixture starts real scheduled Morse")
	gaze.force_anchor_for_test(0)
	camera.look_at(camera.global_position + direction.rotated(Vector3.UP, deg_to_rad(44.0)))
	gaze.advance(0.3)
	card.request_card("РУ", "EN", 0.6)
	card.advance(0.3)
	check(not card.is_showing() and card.queued_count() == 1 and card.clicks_played == 0
		and not gaze.is_cue_visible(), "Scheduled Morse gates both the flash/relay and peripheral cue")
	session.scheduler.cancel()
	var night_two_hook := load("res://data/scenarios/n2_scenario_3_dead_heard.tres") as TelegraphScenarioData
	check(session.load_scenario(night_two_hook), "Critical fixture loads the Night 2 hook")
	session._state = TelegraphSessionController.State.COPYING
	card.advance(0.3)
	gaze.advance(0.3)
	check(tension.is_critical_protected() and not card.is_showing() and not gaze.is_cue_visible(),
		"Critical copy gates the cues even after the scheduler stops")
	session._state = TelegraphSessionController.State.IDLE
	office.document_viewer.open_document("test", "Test", "Test")
	card.advance(1.0)
	check(not card.is_showing() and card.queued_count() == 1, "Document leaves flash queued")
	var base := camera.fov
	office.player.seated_station_mode = true
	tension.advance(1.0)
	check(is_equal_approx(camera.fov, base), "Document blocks FOV drift")
	office.document_viewer.close_document()
	office.document_viewer._finish_put_down()
	GameLocale.lock_language_for_test("en")
	card.advance(0.04)
	check(card.layer > 20 and card.layer < 40 and card.is_showing() and card.last_shown_text == "EN",
		"Native card appears in EN above the viewer and below pause")
	card.advance(2.0)
	GameLocale.lock_language_for_test("ru")
	card.request_card("РУ", "EN", 0.6)
	card.advance(0.04)
	check(card.last_shown_text == "РУ", "Same queued card picks RU")
	card.advance(2.0)
	office.apply_presentation_mode(ReadabilityPolicy.Mode.CLASSIC)
	pressure.advance(2.0)
	var grade := office.get_node("PSXDither/Grade") as ColorRect
	check(float(grade.material.get_shader_parameter("vignette")) <= 0.33, "Classic vignette stays within its cap")
	office.apply_presentation_mode(ReadabilityPolicy.Mode.CLEAN)
	pressure.advance(2.0)
	check(not grade.visible, "Pressure never enables CLEAN grading")
	lamp.set_wick_immediate(1.0)
	lamp.set_stove_heat_for_test(1.15)
	air.apply_quality(1)
	check(air.get_node("LampDust").visible and air.get_node("StoveHeatHaze").visible, "Hot wick and stove reveal both volumes")
	lamp.set_wick_immediate(0.0)
	lamp.set_stove_heat_for_test(0.45)
	air.advance(0.0)
	check(not air.get_node("LampDust").visible and not air.get_node("StoveHeatHaze").visible,
		"Cold stove and lowered wick extinguish their volumes")
	air.apply_quality(0)
	check(not air.get_node("SconceDust").visible, "Low quality turns office particles off")

func _check_hook(campaign: CampaignStateStore, outcome: StringName) -> void:
	campaign.reset_for_new_game()
	var office := (load("res://scenes/office/m1_office.tscn") as PackedScene).instantiate() as M1OfficeController
	root.add_child(office)
	await process_frame
	office.get_node("IntroCard").skip_immediately()
	office.get_node("ShiftArrival").skip_immediately()
	office.get_node("HankPrologueBriefing")._finish()
	office.operator_seat.approach_duration = 0.0
	office.operator_seat.sit_duration = 0.0
	office.operator_seat.sit()
	await process_frame
	var hook := office.get_node("CoreHookDirector") as CoreHookDirector
	var hand := office.get_node("OperatorHandDirector") as OperatorHandDirector
	var card := office.get_node("TelegramFlashCard") as TelegramFlashCard
	var lamp := office.get_node("LampLife") as LampLife
	var ambience := office.get_node("OfficeAmbience") as OfficeAmbience
	var session := office.session_controller
	office.load_scenario_by_index(office.get_scenario_list().size() - 1)
	var scenario := session.get_current_scenario()
	var director := office.shift_director
	session.scheduler.auto_process = false
	director._play_on_wire("GO")
	hook._on_glyph_contact(5)
	hook._on_transmission_finished(scenario)
	hook.advance(0.1)
	check(hook.hook_vignette_boost > 0.0 and hand._spasm_age > 0.0 and hook.scratches_played == 0,
		"Divergent glyph has a physical/visual pulse but no scratch on live Morse")
	session.scheduler.cancel()
	hook.advance(0.1)
	check(hook.scratches_played == 1, "Dry scratch plays once after the signal ends")
	session._resolved_outcome = outcome
	director._play_on_wire("GO")
	hook._on_completed(scenario)
	hook.advance(0.1)
	check(card.queued_count() == 0 and not ambience.clock_muted and not hook.tap_started,
		"Neither branch fires while the reply is playing")
	session.scheduler.cancel()
	hand._process(0.16)
	hook.advance(0.1)
	if outcome == TelegraphScenarioData.OUTCOME_FILED_AS_COPIED:
		check(is_equal_approx(lamp._draft, 0.70) and hook.tap_started
			and hand.state == OperatorHandDirector.HandState.UNCONSCIOUS_TAP,
			"WATCHER starts a gust and one desk tap cycle")
	else:
		check(ambience.clock_muted and not hook.tap_started, "WATER mutes the clock without the tap")
		hook.advance(2.4)
		check(not ambience.clock_muted, "WATER restores the clock after 2.4 seconds")
	card.advance(0.04)
	check(card.last_shown_text == "5 ЗНАКОВ НА ЛЕНТЕ.\n7 НА БУМАГЕ." and card.clicks_played == 1,
		"Resolved branch shows the single bilingual count card after reply")
	hook._on_completed(scenario)
	hook.advance(0.1)
	check(card.queued_count() == 0 and hook.scratches_played == 1, "Repeated completion cannot replay the hook")
	office.queue_free()
	await process_frame

func _check_settings() -> void:
	var path := "user://phase4a_soft_test.cfg"
	var settings := GameSettings.new()
	settings.soft_flash_transitions = true
	check(settings.save(path) == OK and GameSettings.load_settings(path).soft_flash_transitions,
		"Soft transitions persist")
	settings.restore_defaults()
	check(not settings.soft_flash_transitions, "Soft transitions reset to off")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
