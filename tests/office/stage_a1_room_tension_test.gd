extends SceneTree

const SCENE := preload("res://scenes/office/m1_office.tscn")
const PHASE := ShiftDirector.Phase
const WORK := TelegraphSessionController.State
var _failed := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var office := SCENE.instantiate() as M1OfficeController
	office.enable_psx_rendering = false
	root.add_child(office)
	await process_frame
	await process_frame
	office.get_node("IntroCard").skip_immediately()
	var pressure := office.get_node_or_null("OfficeSurvivalPressure")
	_check(pressure != null, "Production office mounts survival pressure")
	if pressure == null:
		quit(1)
		return
	var lamp := office.get_node("LampLife") as LampLife
	var pen := office.get_node("DeskAmendment") as DeskAmendment
	var seat := office.operator_seat
	var session := office.session_controller
	var director := office.shift_director
	var station := office.get_node("SeatedStationController") as SeatedStationController
	var interaction := office.player.get_node("InteractionController") as InteractionController
	var paper := session.transcript_paper
	var key := session.telegraph_key
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	seat.approach_duration = 0.0
	seat.sit_duration = 0.0
	seat.stand_duration = 0.0
	seat.sit()
	await process_frame
	_check(station.is_activated() and interaction.cursor_mode, "Seated cursor owns the desk")
	_office_prepare_copy(office)
	lamp.set_wick_immediate(0.32)
	await process_frame
	_check(paper.get_interactable().get_prompt().contains(GameLocale.pick("Слишком темно", "Too dark")),
		"The sheet says why it cannot be read")
	paper.get_interactable().interact()
	_check(not office.document_viewer.is_open() and session.get_state() == WORK.VERIFYING, "Low wick blocks verification")
	paper._archive_visible_sheet()
	var previous := paper.get_node("PreviousSheet/Interactable") as Interactable
	previous.interact()
	_check(not office.document_viewer.is_open(), "Low wick also blocks the previous sheet")
	session._state = WORK.AWAITING_COMMIT
	_check(not pen.begin() and not pen.writing, "Low wick blocks the correction pen")
	lamp.set_wick_immediate(1.0)
	session._state = WORK.VERIFYING
	paper.get_interactable().interact()
	_check(office.document_viewer.is_open(), "Raising the wick makes the copy readable")
	office.document_viewer.close_document()
	office.document_viewer._finish_put_down()
	session._state = WORK.AWAITING_COMMIT
	_check(pen.begin(), "Raising the wick also releases the correction pen")
	station._on_stand_pressed()
	_check(station.is_activated() and interaction.cursor_mode, "A physical pen draft owns the seat until put down")
	pen.cancel()
	previous.interact()
	_check(office.document_viewer.get_current_doc_id() == "previous_transcript", "Relighting restores the archived sheet")
	office.document_viewer.close_document()
	office.document_viewer._finish_put_down()
	await process_frame
	director._phase = PHASE.RECEIVING
	director._station_display_hours = 26.0
	lamp.advance(20.0)
	pressure.advance(0.0)
	_check(lamp.stove_heat < 0.50 and key.cramp_delay_seconds > 0.0, "Midwatch cooling slows the key")
	var cold_delay := key.cramp_delay_seconds
	campaign.add_pocket_item(&"pipe_tobacco")
	pressure.advance(0.0)
	_check(is_equal_approx(key.cramp_delay_seconds, cold_delay * 0.5), "Tobacco halves the cold delay")
	(office.get_node("RoomPropsInteract") as RoomPropsInteract)._process(0.0)
	var stove := office.get_node("CornerStove/StoveInteractable") as Interactable
	_check(stove.is_actionable, "Cold stove presents a ready coal door")
	_check(paper.get_writer_rig().cold_tremor_intensity > 0.0, "Cold adds a small tremor independently of authored ink")
	stove.interact()
	_check(is_equal_approx(lamp.stove_heat, 1.15) and is_zero_approx(key.cramp_delay_seconds),
		"Stoking restores heat and clears the cold delay immediately")
	_check(not stove.is_actionable and paper.get_writer_rig().cold_tremor_intensity == 0.0,
		"A warm stove cannot be stoked repeatedly and no longer chills the pen")
	session._state = WORK.READY
	session.scheduler.auto_process = false
	_check(session.start_transmission(), "Critical signal can start from the seated station")
	director._phase = PHASE.RECEIVING
	var tab := InputEventKey.new()
	tab.keycode = KEY_TAB
	tab.pressed = true
	station._unhandled_input(tab)
	_check(not station.is_activated() and not office.player.seated_station_mode and not interaction.cursor_mode,
		"Tab during receiving returns to free walk without cursor mode")
	_check(paper.is_copy_paused() and session.scheduler.is_playing(), "Standing pauses ink but not the wire")
	var before := session.scheduler.get_elapsed_seconds()
	session.scheduler.advance_time(0.25)
	_check(session.scheduler.get_elapsed_seconds() > before, "The live wire advances while the chair is empty")
	var chair := office.get_node("Chair/Interactable") as Interactable
	chair.interact()
	await process_frame
	_check(station.is_activated() and interaction.cursor_mode and office.player.seated_station_mode
		and not paper.is_copy_paused(), "Returning via the chair restores cursor and ink")
	station._on_stand_pressed()
	var unease := office.get_node("UneaseDirector") as UneaseDirector
	office.player.velocity = Vector3(0.8, 0, 0)
	unease.advance(0.1)
	_check(unease._armed, "Movement still primes the floorboard creak")
	_check(is_equal_approx(director.call_repeat_gap_seconds, 2.8) and is_equal_approx(director.answer_grace_seconds, 3.2),
		"The watch uses the shorter repeat and grace windows")
	_check_window(office, pressure, lamp)
	office.queue_free()
	await process_frame
	quit(int(_failed != 0))

func _check_window(office: M1OfficeController, pressure: OfficeSurvivalPressure, lamp: LampLife) -> void:
	var tension := office.get_node("TensionDirector") as TensionDirector
	var glass := office.get_node("WindowGlassMirror") as WindowGlassMirror
	var drone := office.get_node("ShepardWireDrone") as ShepardWireDrone
	_check(tension.enabled and drone.players.size() == 3, "Night 1 uses line pressure after the teaching slot")
	var figure := office.window_observation
	figure.is_active = true
	var camera := office.player.camera
	camera.look_at(camera.global_position + Vector3.BACK)
	lamp.set_wick_immediate(1.0)
	glass._process(0.0)
	tension.menace = 0.0
	pressure.advance(2.0)
	tension.advance(2.0)
	var bright_pressure := tension.menace
	_check(bright_pressure >= 0.20, "Close figure behind the reflected room raises pressure when looking away")
	lamp.set_wick_immediate(0.29)
	camera.look_at((office.get_node("NorthWindow/NightGlass") as Node3D).global_position)
	glass._process(0.0)
	pressure.advance(2.0)
	_check(glass.yard_visibility_now > 0.9 and tension.menace < bright_pressure,
		"A clear look through the dimmed pane releases pressure")

func _office_prepare_copy(office: M1OfficeController) -> void:
	office.load_scenario_by_index(office.get_scenario_list().size() - 1)
	office.shift_director._slot_index = 2
	var session := office.session_controller
	session.transcript_paper.set_transcript_text(office.scenario_3.transmission_data.written_transcript)
	session.transcript_paper.reveal_transcript()
	session._state = WORK.VERIFYING

func _check(ok: bool, message: String) -> void:
	_failed += int(not ok)
	print("  %s: %s" % ["PASS" if ok else "FAIL", message])
