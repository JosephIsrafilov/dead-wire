extends "res://tests/telegraph/operator_hand_director_test.gd"

const DeskTest := preload("res://tests/office/stage_a2_tactical_shift_test.gd")

func _run() -> void:
	_campaign = root.get_node("CampaignState")
	_campaign.reset_for_new_game()
	_office = OFFICE.instantiate()
	root.add_child(_office)
	await process_frame
	_office.get_node("IntroCard").skip_immediately()
	_office.get_node("ShiftArrival").skip_immediately()
	_office.get_node("HankPrologueBriefing")._finish()
	_office.get_node("LampLife").set_wick_immediate(1.0)
	_session = _office.session_controller
	_session.scheduler.auto_process = false
	_office.shift_director.set_process(false)
	_session.set_process(false)
	_hand = _office.get_node("OperatorHandDirector")
	_hand.set_process(false)
	_station = _office.get_node("SeatedStationController")
	_rig = _session.transcript_paper.get_writer_rig()
	_office.operator_seat.approach_duration = 0.0
	_office.operator_seat.sit_duration = 0.0
	_office.operator_seat.sit()
	_office.player.reset_physics_interpolation()
	await physics_frame
	await physics_frame
	await process_frame
	_hand._process(0.2)
	check(_hand.state == Hand.IDLE_AT_KEY and not _hand.model.visible,
		"Seated quiet DESK stows idle hand off-screen")
	_check_register_sight()
	await _check_night2_desk_clearance()
	_session.telegraph_key.begin_manual_hold()
	_hand._process(0.2)
	_check_register(Hand.KEYING)
	_session.telegraph_key.end_manual_hold()
	_session.telegraph_key.set_press_amount(0.0)
	_hand._key_blend = 0.0
	_hand._process(0.3)
	_rig.begin_writing("MJ WATCHER")
	_rig.advance_presentation(1.0)
	_rig.request_glyph_motion(2, "MJ WATCHER")
	_hand._process(0.2)
	_check_register(Hand.WRITING_DELEGATED)
	_rig.reset()
	_hand._write_blend = 0.0
	_hand._process(0.3)
	_session._state = TelegraphSessionController.State.COPYING
	_session.telegraph_key.get_interactable().is_actionable = false
	_station._pointer_inside = true
	_station._hovered_target = _session.telegraph_key.get_interactable()
	_station._update_tooltip_visual()
	check(not _station._tooltip_panel.visible, "COPYING hides the occupied key tooltip")
	check(_office.has_node("OperatorCigaretteRitual"), "Production office mounts the cigarette ritual")
	check(_office.has_node("SecretKeyDispatcher"), "Production office mounts the quiet-wire secrets")
	check("form_kind" in _session.get_current_scenario(), "The production scenario declares its paper stock")
	_test_forms()
	_test_ritual()
	_test_secrets()
	_office._presentation_container.queue_free()
	await process_frame
	quit(int(_failures > 0))

func _check_register(expected: int) -> void:
	check(_hand.state == expected, "Samples production pose %s" % Hand.keys()[expected])
	var register := _session.get_tape_register()
	for name in ["Skin", "Sleeve", "Cuff"]:
		var part := _hand.model.find_child(name + "*", true, false) as MeshInstance3D
		for obstacle in register.find_children("Authored*", "MeshInstance3D", true, false):
			_check_mesh_clearance(part, obstacle, "%s %s vs %s" % [Hand.keys()[expected], name, obstacle.name])
		for obstacle in _office.get_node("LooseProps/InkBottle").find_children("*", "MeshInstance3D", true, false):
			if obstacle.is_visible_in_tree():
				_check_mesh_clearance(part, obstacle, "%s %s vs ink bottle" % [Hand.keys()[expected], name])
		var ashtray := _office.get_node("OperatorCigaretteRitual").ashtray as DeskAshtray
		for obstacle in ashtray.find_children("*", "MeshInstance3D", true, false):
			if obstacle.is_visible_in_tree():
				_check_mesh_clearance(part, obstacle, "%s %s vs ashtray %s" % [Hand.keys()[expected], name, obstacle.name])

func _check_register_sight() -> void:
	_office.player._update_camera_pose()
	var camera := _office.player.camera
	var register := _session.get_tape_register()
	var eye := camera.global_position
	var space := camera.get_world_3d().direct_space_state
	for target in [register.get_interactable(), register.get_node("WindInteractable") as Interactable]:
		var shape := target.get_node("CollisionShape3D") as CollisionShape3D
		var query := PhysicsRayQueryParameters3D.create(eye, shape.global_position, 2)
		query.collide_with_areas = true
		query.collide_with_bodies = false
		check(_station.current_view == SeatedStationController.View.DESK
			and space.intersect_ray(query).get("collider") == target,
			"The production DESK pointer reaches register %s" % target.name)
	var blotter := _office.get_node("DeskBlotter") as CSGBox3D
	var blotter_back := (blotter.global_transform * blotter.get_aabb()).position.z
	var lamp := _office.get_node("DeskSetup/OilLamp") as Node3D
	var lamp_right := _visible_bounds(lamp).end.x
	var sounder_left := _visible_bounds(_office.get_node("TelegraphStation")).position.x
	var window_front := _visible_bounds(_office.get_node("NorthWindow/AuthoredWindow")).end.z
	for part: MeshInstance3D in register.find_children("Authored*", "MeshInstance3D", true, false):
		var bounds := part.global_transform * part.get_aabb()
		check(bounds.end.z < blotter_back, "Register %s clears the back edge of the blotter" % part.name)
		check(bounds.position.x > lamp_right and bounds.end.x < sounder_left,
			"Register %s sits cleanly between OilLamp and Sounder" % part.name)
		if bounds.end.y >= 0.845:
			var high_z := INF
			for surf in part.mesh.get_surface_count():
				var verts: PackedVector3Array = part.mesh.surface_get_arrays(surf)[Mesh.ARRAY_VERTEX]
				for v in verts:
					var w := part.global_transform * v
					if w.y >= 0.845:
						high_z = minf(high_z, w.z)
			check(high_z > window_front,
				"Upper register %s (z=%.4f) clears the overhanging north window sill (%.4f)" % [part.name, high_z, window_front])
	var blockers: Array[MeshInstance3D] = []
	for path in ["TelegraphStation", "DeskSetup/OilLamp", "LooseProps", "DispatchLedger",
			"DispatcherCitationNotice", "TrackBlockBoard", "NorthWindow"]:
		for mesh: MeshInstance3D in _office.get_node(path).find_children("*", "MeshInstance3D", true, false):
			if mesh.is_visible_in_tree():
				blockers.append(mesh)
	# Sample the exposed crown of the roll, the brass stylus, and the free paper end.
	for sample in [["roll", Vector3(0.0, 0.13, -0.025)], ["stylus", Vector3(0.024, 0.097, 0.028)],
			["paper exit", Vector3(0.0, 0.003, 0.141)], ["paper coil", Vector3(0.0, 0.025, 0.17)]]:
		var target := register.to_global(sample[1])
		var blocked_by: Array[String] = []
		for mesh in blockers:
			if DeskTest._mesh_blocks_ray(mesh, eye, target):
				blocked_by.append(str(mesh.get_path()))
		var ray := target - eye
		check(not camera.is_position_behind(target) and camera.get_viewport().get_visible_rect().has_point(
			camera.unproject_position(target)) and blocked_by.is_empty() and not _station._is_solid_occluded(
			space, eye, ray.normalized(), ray.length()), "DESK sees %s; mesh blockers: %s" % [sample[0], blocked_by])
	var ashtray := _office.get_node("OperatorCigaretteRitual").ashtray as DeskAshtray
	var ashtray_bounds := _visible_bounds(ashtray.get_node("Visual"))
	check(absf(ashtray_bounds.position.y - 0.750) <= 0.002,
		"DeskAshtray rests flush on the desk surface (min y=%.4f)" % ashtray_bounds.position.y)
	for blocker_path in ["DeskBlotter", "DeskBlotterEndNear", "DeskSetup/OilLamp",
			"TelegraphSessionController/TapeRegister", "TelegraphStation",
			"DispatcherCitationNotice", "LooseProps/TinCup"]:
		var blocker_bounds := _visible_bounds(_office.get_node(blocker_path))
		check(not ashtray_bounds.grow(0.015).intersects(blocker_bounds),
			"DeskAshtray clears %s by at least 1.5 cm" % blocker_path)

func _check_night2_desk_clearance() -> void:
	_campaign.day_index = 2
	var n2_office := OFFICE.instantiate() as M1OfficeController
	root.add_child(n2_office)
	await process_frame
	n2_office.get_node("IntroCard").skip_immediately()
	n2_office.get_node("ShiftArrival").skip_immediately()
	n2_office.get_node("HankPrologueBriefing")._finish()
	n2_office.operator_seat.approach_duration = 0.0
	n2_office.operator_seat.sit_duration = 0.0
	n2_office.operator_seat.sit()
	n2_office.player.reset_physics_interpolation()
	await physics_frame
	await physics_frame
	await process_frame
	var n2_hand := n2_office.get_node("OperatorHandDirector") as OperatorHandDirector
	n2_hand.set_process(false)
	n2_hand._process(0.2)
	check(n2_hand.state == Hand.IDLE_AT_KEY and not n2_hand.model.visible,
		"Night 2 quiet DESK stows idle hand off-screen")
	var sheet_log := n2_office.get_node("TrainSheetLog") as TrainSheetLog
	check(sheet_log.visible, "Night 2 restores the visible TrainSheetLog")
	n2_office.session_controller.telegraph_key.begin_manual_hold()
	n2_hand._process(0.1)
	var log_bounds := _visible_bounds(sheet_log)
	var hand_bounds := _visible_bounds(n2_hand.model)
	check(n2_hand.model.visible and not log_bounds.intersects(hand_bounds),
		"Night 2 TrainSheetLog clears keying hand")
	n2_office.session_controller.telegraph_key.end_manual_hold()
	n2_office.session_controller.telegraph_key.set_press_amount(0.0)
	n2_hand._process(0.3)
	var board := n2_office.get_node("TrackBlockBoard") as TrackBlockBoard
	n2_office.player._update_camera_pose()
	var cam := n2_office.player.camera
	var space := cam.get_world_3d().direct_space_state
	for peg in board.pin_targets:
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, peg.global_position, 2)
		q.collide_with_areas = true
		q.collide_with_bodies = false
		check(space.intersect_ray(q).get("collider") == peg,
			"Night 2 %s remains unobstructed from DESK" % peg.name)
	var n2_ashtray := n2_office.get_node("OperatorCigaretteRitual").ashtray as DeskAshtray
	var n2_ash_bounds := _visible_bounds(n2_ashtray.get_node("Visual"))
	check(not n2_ash_bounds.grow(0.015).intersects(_visible_bounds(board))
		and not n2_ash_bounds.grow(0.015).intersects(_visible_bounds(sheet_log)),
		"Night 2 DeskAshtray clears TrackBlockBoard and TrainSheetLog")
	n2_office._presentation_container.queue_free()
	await process_frame
	_campaign.day_index = 1

func _visible_bounds(node: Node) -> AABB:
	var total := AABB()
	var first := true
	var items := [node] if node is VisualInstance3D else node.find_children("*", "VisualInstance3D", true, false)
	for item in items:
		var visual := item as VisualInstance3D
		if visual != null and visual.is_visible_in_tree():
			var box := visual.global_transform * visual.get_aabb()
			total = box if first else total.merge(box)
			first = false
	return total

func _test_forms() -> void:
	_session.reset_session()
	var paper := _session.transcript_paper
	var viewer := _office.document_viewer
	var previous_texture: Texture2D
	for index in [0, 1]:
		_session.scheduler.cancel()
		_office.load_scenario_by_index(index)
		var scenario := _session.get_current_scenario()
		var expected := &"form_19" if index == 0 else &"form_31"
		print("STOCK ", scenario.scenario_id, " ", scenario.form_kind, " state=", _session.get_state())
		check(scenario.form_kind == expected and _session.start_transmission(), "Authored stock starts: %s" % expected)
		var face := paper.get_node("Sheet/FormFace") as MeshInstance3D
		var texture := (face.material_override as StandardMaterial3D).albedo_texture
		check(paper.form_kind == expected and texture == paper.FORM_STOCK.texture_for(expected),
			"Desk face uses the authored stock %s" % expected)
		paper.reveal_transcript()
		viewer.open_document("transcript_paper", "Copy", paper.get_display_text())
		check(viewer.get_node("TranscriptSheet").texture == texture, "Lifted copy uses the identical printed face")
		viewer.close_document()
		viewer._finish_put_down()
		if index == 1:
			var archive := paper.get_node("PreviousSheet/PreviousFormFace") as MeshInstance3D
			check(paper.previous_form_kind == &"form_19" and archive.material_override.albedo_texture == previous_texture,
				"Feeding the yellow blank preserves the previous green stock")
		previous_texture = texture
	_session.scheduler.cancel()
	var invalid := TelegraphScenarioData.new()
	check(invalid.form_kind == &"form_19", "Old scenarios default to Form 19")
	invalid.form_kind = &"unknown"
	check("form_kind must be form_19 or form_31" in invalid.get_validation_errors(), "Unknown stock fails validation")
	for entry in ["1_train_14", "2_bogus_mj"]:
		var scenario := load("res://data/scenarios/n2_scenario_%s.tres" % entry) as TelegraphScenarioData
		check(scenario.form_kind == (&"form_19" if entry.begins_with("1") else &"form_31"),
			"Night 2 keeps the authored stock split")

func _test_ritual() -> void:
	_session.transcript_paper.clear_transcript()
	_office.shift_director._phase = ShiftDirector.Phase.WAITING
	_office.load_scenario_by_index(0)
	var ritual := _office.get_node("OperatorCigaretteRitual")
	var cramp := _office.get_node("GlassArmCramp") as GlassArmCramp
	var pressure := _office.get_node("ClaustrophobiaPressure") as ClaustrophobiaPressure
	var tension := _office.get_node("TensionDirector") as TensionDirector
	var key := _session.telegraph_key
	_campaign.day_index = 2
	if not cramp.is_processing():
		tension.session = _session
		cramp.activate(_office, _campaign)
	tension.menace = 0.83
	cramp.refresh_delay()
	var original := key.cramp_delay_seconds
	pressure.advance(10.0)
	var weight := pressure.weight
	var charges: int = ritual.charges
	_office.document_viewer.open_document("test", "Orders", "Read")
	check(not ritual.try_light() and ritual.charges == charges, "Open papers block the match without charging")
	_office.document_viewer.close_document()
	_office.document_viewer._finish_put_down()
	var f := InputEventKey.new()
	f.physical_keycode = KEY_F
	f.pressed = true
	_office.get_viewport().push_input(f, true)
	check(ritual.charges == charges - 1 and ritual.relief_remaining == 25.0, "Physical [F] spends one roll-up in quiet")
	ritual._process(0.05)
	check(ritual.cigarette_rig.get_parent().get_parent() == _office.player.camera and ritual.cigarette_rig.visible,
		"Roll-up cigarette mounts inside the lower-left mouth corner on the player camera")
	pressure.advance(10.0)
	check(original > 0.0 and key.cramp_delay_seconds <= original * 0.5 and pressure.weight < weight,
		"A roll-up halves Glass Arm delay and eases pressure")
	_hand._process(0.1)
	check(_hand.state == Hand.IDLE_AT_KEY and not _hand.model.visible,
		"Smoking in the mouth keeps the right hand free and stowed in quiet")
	ritual.apply_quality(0)
	ritual._process(0.20)
	var know := root.get_node("KnowledgeState") as KnowledgeStateStore
	check(ritual._match.light_energy > 0.0 and ritual._match_prop.visible and ritual._flame.visible
		and ritual._glass_reflection.visible and know.knows(&"saw_match_glass_reflection")
		and ritual.cigarette_rig.visible and not ritual._smoke.visible and not ritual._tip_smoke.visible,
		"Low quality keeps 3D match, flame, Night 2 glass reflection, and mouth roll-up, omitting smoke")
	ritual._process(0.45)
	check(ritual._match.light_energy == 0.0 and not ritual._flame.visible and not ritual._glass_reflection.visible,
		"Matchlight, flame, and glass reflection are gone after flare window")
	ritual._process(0.62)
	check(not ritual._smoke.visible and not ritual._tip_smoke.visible, "Low quality still omits smoke at full exhale")
	ritual.apply_quality(1)
	ritual._process(0.01)
	var lamp_right := _visible_bounds(_office.get_node("DeskSetup/OilLamp")).end.x
	check(ritual._smoke.visible and ritual._tip_smoke.visible and ritual._smoke.global_position.x > lamp_right,
		"Full quality draws tip wisp and exhale smoke strictly right of the oil lamp")
	var initial_scale_z: float = ritual._paper_body.scale.z
	ritual._process(3.0)
	check(ritual.get_burn_progress() > 0.1 and ritual._paper_body.scale.z < initial_scale_z,
		"Roll-up cigarette physically burns shorter over time")
	var scale_before_drag: float = ritual._paper_body.scale.z
	_office.get_viewport().push_input(f, true)
	ritual._process(0.15)
	check(ritual.charges == charges - 1 and ritual._puff_age < 0.25 and ritual._smoke.visible,
		"Pressing [F] while smoking takes a manual puff without spending another charge")
	ritual._process(0.55)
	check(ritual._paper_body.scale.z < scale_before_drag - 0.08,
		"Manual [F] drag visibly burns cigarette shorter than passive idle")
	_office.document_viewer.open_document("test", "Orders", "Read")
	ritual._process(0.02)
	check(not ritual.cigarette_rig.visible, "Fullscreen document viewer hides the mouth cigarette cleanly")
	_office.document_viewer.close_document()
	_office.document_viewer._finish_put_down()
	ritual._process(0.02)
	check(ritual.cigarette_rig.visible, "Closing the document viewer restores the lit mouth cigarette")
	_office.load_scenario_by_index(2)
	check(_session.start_transmission(), "Critical fixture starts scheduled Morse")
	ritual._process(0.01)
	check(ritual._match.light_energy == 0.0 and not ritual._match_prop.visible and not ritual._flame.visible
		and not ritual._smoke.visible and not ritual._tip_smoke.visible and not ritual._foley.playing
		and ritual.cigarette_rig.visible and ritual.is_cigarette_lit()
		and not ritual.try_light() and not ritual.try_puff() and ritual.charges == charges - 1,
		"Live Morse cuts smoke/match/foley per GDD §7 while roll-up stays silently in mouth")
	_session.scheduler._process(1.2)
	_session.transcript_paper._process(0.5)
	_session.transcript_paper._process(0.1)
	_hand._process(0.05)
	check(_hand.state == Hand.WRITING_DELEGATED and _hand.model.visible and ritual.cigarette_rig.visible,
		"Right hand writes delegated copy while lit roll-up stays in Elias's mouth")
	ritual._process(25.0)
	check(ritual.relief_remaining == 0.0 and not ritual.cigarette_rig.visible
		and cramp.ritual_delay_multiplier == 1.0 and pressure.ritual_pressure_multiplier == 1.0,
		"Relief expires, removes cigarette from mouth, and restores both effects")
	var ashtray := ritual.ashtray as DeskAshtray
	check(ashtray.get_butt_count() >= 1, "Finished cigarette deposits a persistent butt in DeskAshtray")
	_session.scheduler.cancel()
	_office.load_scenario_by_index(0)
	_session.transcript_paper.clear_transcript()
	_office.shift_director._phase = ShiftDirector.Phase.WAITING
	_hand.state = Hand.IDLE_AT_KEY
	ritual.charges = 1
	check(ritual.try_light(), "Lights a fresh roll-up to test physical ashtray stub-out")
	ritual._process(0.05)
	check(ashtray.interactable.enabled and ashtray.interactable.is_actionable,
		"DeskAshtray becomes actionable while smoking in quiet")
	ashtray.interactable.interact()
	check(ritual._stubbing and ritual.relief_remaining == 0.0,
		"Interacting with DeskAshtray starts the stub-out animation and ends relief")
	ritual._process(0.42)
	check(ashtray._wisps_root.visible and ritual.cigarette_rig.visible,
		"Mid stub-out emits quench smoke inside DeskAshtray while butt presses down")
	ritual._process(0.65)
	check(not ritual._stubbing and not ritual.cigarette_rig.visible and ashtray.get_butt_count() == 2
		and not ashtray.interactable.enabled,
		"Completed stub-out extinguishes rig, locks ashtray prompt, and leaves a second persistent butt")
	if ritual.PLAYTEST_INFINITE_ROLLUPS:
		check(ritual.charges > 0 and ritual.try_light(),
			"Playtest infinite roll-ups replenish charges after stubbing out")
		ritual._complete_stub_out()
	_campaign.day_index = 1

func _test_secrets() -> void:
	var secret := _office.get_node("SecretKeyDispatcher")
	var sender := _office.get_node("OperatorKeySender") as OperatorKeySender
	var knowledge := root.get_node("KnowledgeState") as KnowledgeStateStore
	var world := root.get_node("WorldState") as WorldStateStore
	var watch := _office.shift_director
	var original_world := world.snapshot()
	var schedule := _session.scheduler.get_active_schedule()
	secret._on_decoded("JC")
	secret._process(2.0)
	check(secret._pending.is_empty() and _session.scheduler.get_active_schedule() == schedule,
		"Critical Morse refuses secrets without replacing its active schedule")
	_session.scheduler.cancel()
	_office.load_scenario_by_index(2)
	watch._phase = ShiftDirector.Phase.WAITING
	watch._slot_index = 2
	watch._phase_timer = 0.0
	for data in [["JC", "-.-./.. .", &"secret_wire_jc_reply"], ["1885", ".--./-..../-..../---", &"secret_wire_1885_reply"]]:
		var fact: StringName = data[2]
		var count := _session.get_tape_register().get_strip_count()
		for index in data[1].length():
			var mark: String = data[1][index]
			if mark in [".", "-"]:
				sender._start_press()
				sender._process(0.1 if mark == "." else 0.3)
				sender._finish_press()
				if index + 1 < data[1].length() and data[1][index + 1] in [".", "-"]:
					sender._process(0.1)
			else:
				sender._process(0.3 if mark == "/" else 0.2)
		sender._process(0.8)
		check(secret._pending == data[0] and _session.get_tape_register().get_strip_count() == count + 1,
			"Manual durations decode %s and ink the player's take" % data[0])
		secret._process(1.19)
		check(not _session.scheduler.is_playing(), "Secret does not answer before its full delay")
		secret._process(0.02)
		var expected := AmericanMorseEncoder.new().encode(secret.REPLIES[data[0]], watch.alphabet)
		check(expected != null and _session.scheduler.is_playing() and not knowledge.knows(fact),
			"Reply encodes in the production alphabet; fact waits for completion")
		_session.scheduler.advance_time(_session.scheduler.get_total_duration_seconds() + 0.1)
		var segment: Dictionary = _session.get_tape_register().get_segment_snapshots().back()
		var matches: bool = expected != null and segment.complete and segment.events.size() == expected.events.size()
		if matches:
			for i in expected.events.size():
				matches = matches and segment.events[i].kind == expected.events[i].kind \
					and is_equal_approx(segment.events[i].duration_units, float(expected.events[i].duration_units))
		check(matches and knowledge.knows(fact), "Completed reply leaves only its exact MARK/GAP on tape and a fact in knowledge")
		secret._on_decoded(data[0])
		secret._process(2.0)
		check(not _session.scheduler.is_playing(), "Same callsign cannot answer twice in the watch")
	check(world.snapshot() == original_world, "Secret never writes WorldState")
	for locale in ["ru", "en"]:
		GameLocale.lock_language_for_test(locale)
		var text := CaseNotebook.build_text(knowledge, _campaign)
		var sealed := text.find(GameLocale.pick("ПОД ПЕЧАТЬЮ", "UNDER SEAL"))
		check(sealed >= 0 and text.find("MJ NOT COLE") > sealed and text.find("OCT 14") > sealed,
			"Wire replies appear under seal only in %s" % locale)
	GameLocale.clear_test_override()
