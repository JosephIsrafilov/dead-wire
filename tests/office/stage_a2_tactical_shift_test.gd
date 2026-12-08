extends SceneTree

const OFFICE := preload("res://scenes/office/m1_office.tscn")
const ALPHABET := preload("res://data/morse/m1_american_morse_alphabet.tres")
const WATCH_ONE := preload("res://data/scenarios/a2_night_one.tres")
const WATCH_TWO := preload("res://data/scenarios/a2_night_two.tres")
const State := TelegraphSessionController.State
const Phase := ShiftDirector.Phase

var _failures := 0
var _office: M1OfficeController
var _director: ShiftDirector
var _session: TelegraphSessionController
var _rules: WireDispatchRules
var _key: OperatorKeySender
var _world: WorldStateStore
var _knowledge: KnowledgeStateStore
var _campaign: CampaignStateStore
var _service: Array[String] = []
var _decoded: Array[String] = []
var _clock := 0.0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	GameLocale.lock_language_for_test("en")
	MainMenu.clear_state()
	_world = root.get_node("WorldState") as WorldStateStore
	_knowledge = root.get_node("KnowledgeState") as KnowledgeStateStore
	_campaign = root.get_node("CampaignState") as CampaignStateStore
	_bind_office()
	await process_frame
	_office.apply_presentation_mode(1)
	(_office.get_viewport() as SubViewport).size = Vector2i(1920, 1080)
	_validate_watch(WATCH_ONE, ["baseline_train_17", "attention_hold_freight", "core_hook_water_watcher"])
	_validate_watch(WATCH_TWO, ["n2_train_14_clear", "a2_n2_work_block", "a2_n2_mail_one",
		"n2_bogus_mj_hold", "n2_hook_dead_heard"])
	_encodes([_director.call_sign, _director.answer_sign, _director.missed_call_sign, _director.closing_sign,
		_director.closing_sign_trouble, "OS 14", WireDispatchRules.ACK, WireDispatchRules.NO_ACK,
		WireDispatchRules.MJ_CHECK, "DN BC HOLD ALL"], "Service signs")
	var board := _office.get_node("TrackBlockBoard") as TrackBlockBoard
	_check(board.pin_targets.size() == 2 and board.pins.size() == 2, "Two physical pin targets")
	await _seat()
	_check(not board.visible and not board.get_node("KeyCodePlate").visible, "Night 1 hides both Night 2 props")
	for peg in board.pin_targets:
		_check(not peg.enabled and peg.collision_layer == 0 and not _peg_ray_hits(peg),
			"Night 1 peg %s cannot intercept a click" % peg.name)
	_check_seated_desk(board)
	_check(_director.open_line(), "Production watch opens")
	if _director.get_phase() == Phase.WAITING:
		_run_watch()
	_office.queue_free()
	await process_frame
	await process_frame
	MainMenu.clear_state()
	_campaign.day_index = 2
	_bind_office()
	await process_frame
	_check(_office.get_scenario_list() == WATCH_TWO.scenarios, "Night 2 actually selects its five-slot resource")
	_check(_director.closing_sign_trouble == "OS 14", "Night 2 closing does not page Train 17")
	_office.apply_presentation_mode(1)
	(_office.get_viewport() as SubViewport).size = Vector2i(1920, 1080)
	await _seat()
	board = _office.get_node("TrackBlockBoard") as TrackBlockBoard
	_check(board.visible and board.get_node("KeyCodePlate").is_visible_in_tree(), "Night 2 shows both props")
	_check_pins(board)
	_check_seated_desk(board)
	_check_desk_craft(board)
	_check_working_surface(board)
	var logbook := _office.get_node("TrainSheetLog") as TrainSheetLog
	_check(logbook.visible, "A visible Train Sheet belongs to Night 2")
	var night_two_notice := _office.get_node("DispatcherCitationNotice") as DispatcherCitationNotice
	_spike_sample(night_two_notice)
	var log_footprint := _footprint(_visible_mesh_bounds(logbook))
	for path in ["DispatcherCitationNotice", "TrackBlockBoard", "LooseProps/TinCup", "DeskBlotter",
			"TelegraphSessionController/TapeRegister", "TelegraphStation/Sounder", "LooseProps/InkBottle"]:
		var other := _footprint(_visible_mesh_bounds(_office.get_node(path)))
		_check(not log_footprint.intersects(other), "Night 2 Train Sheet clears %s (%s / %s)" % [path, log_footprint, other])
	for slot in [1, 2]:
		_director._advance_to_slot(slot)
		_director.advance(1.1)
		_check(_rules.party_log.size() == slot - 1 and _rules.block_occupied == (slot == 2),
			"Incomplete bulletin cannot change the train sheet or block")
		_session.scheduler.advance_time(60.0)
		_check(_rules.party_log.size() == slot and _rules.block_occupied == (slot == 1),
			"Completed bulletin lands in the train sheet and changes real occupancy")
	_check(logbook.get_text().contains("WORK 14 WEST") and logbook.get_text().contains("14 IN"),
		"Train Sheet keeps both dated orders, even after the block reopens")
	_office.queue_free()
	for frame in 4:
		await process_frame
	quit(int(_failures > 0))

func _bind_office() -> void:
	IntroCard.spare_next_card = true
	_office = OFFICE.instantiate() as M1OfficeController
	_office.enable_psx_rendering = true
	root.add_child(_office)
	_director = _office.shift_director
	_session = _office.session_controller
	_rules = _office.get_node("WireDispatchRules") as WireDispatchRules
	_key = _office.get_node("OperatorKeySender") as OperatorKeySender
	_director.set_process(false)
	_session.set_process(false)
	_session.scheduler.auto_process = false
	_key.set_process(false)
	_rules.service_sent.connect(func(text: String) -> void: _service.append(text))
	_key.signal_decoded.connect(func(code: String) -> void: _decoded.append(code))

func _seat() -> void:
	_office.get_node("ShiftArrival").skip_immediately()
	_office.get_node("HankPrologueBriefing")._finish()
	(_office.get_node("LampLife") as LampLife).set_wick_immediate(1.0)
	_office.operator_seat.sit_duration = 0.0
	_office.operator_seat.approach_duration = 0.0
	_office.operator_seat.sit()
	_office.player.reset_physics_interpolation()
	await physics_frame
	await physics_frame
	await process_frame
	_check(_office.operator_seat.is_settled() and _office.player.seated_station_mode, "Player seated at the key")

func _validate_watch(watch: DispatchWatchData, ids: Array) -> void:
	var actual: Array = []
	for scenario in watch.scenarios:
		actual.append(scenario.scenario_id)
		_check(scenario.get_validation_errors().is_empty(), "%s: valid resource and cue count" % scenario.scenario_id)
		var msg := scenario.transmission_data
		var texts: Array = [msg.true_message, msg.elias_perception, msg.written_transcript]
		texts.append_array(scenario.wire_reply_by_outcome.values())
		texts.append_array([scenario.misroute_wire_signal, scenario.wire_reply_fallback])
		_encodes(texts, scenario.scenario_id)
	_check(actual == ids, "Distinct dispatches in authored order: %s" % ids[0])
	_check(watch.wait_seconds == (PackedFloat32Array([6.0, 18.0, 22.0]) if watch == WATCH_ONE
		else PackedFloat32Array([6.0, 14.0, 16.0, 15.0, 18.0])), "Authored call waits")
	_encodes(watch.party_line_by_slot.values(), "Party Line")

func _encodes(texts: Array, label: String) -> void:
	var encoder := AmericanMorseEncoder.new()
	for template in texts:
		var text: String = template.replace("{word}", "WATER")
		if not text.is_empty():
			_check(encoder.encode(text, ALPHABET) != null, "%s encodes %s" % [label, text])

func _peg_ray_hits(peg: Interactable) -> bool:
	var query := PhysicsRayQueryParameters3D.create(peg.global_position + Vector3.UP * 0.13,
		peg.global_position, 2)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var hit := peg.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.get("collider") == peg

func _check_pins(board: TrackBlockBoard) -> void:
	for lane in board.pin_targets.size():
		var peg := board.pin_targets[lane]
		_check(peg.enabled and _peg_ray_hits(peg), "Peg %d owns its own desktop ray" % lane)
	board.pin_targets[0].interacted.emit()
	_check(board.is_marked_occupied(0) and not board.is_marked_occupied(1), "Pins toggle independently")
	_check(not _rules.block_occupied and not _world.has_fact(WireDispatchRules.BLOCK_FACT),
		"Desk memo never changes the real block")
	_check(_office.routing_board._memo_stops("CLEAR EAST") and not _office.routing_board._memo_stops("CLEAR EAST"),
		"Night 2 occupied memo warns once without changing the real block")

func _check_seated_desk(board: TrackBlockBoard) -> void:
	var station := _office.get_node("SeatedStationController") as SeatedStationController
	_office.player._update_camera_pose()
	var cam := _office.player.camera
	var targets: Array[Interactable] = []
	if board.visible:
		targets.append_array(board.pin_targets)
	targets.append_array([_session.telegraph_key.get_interactable(), _session.transcript_paper.get_interactable(),
		_session.tape_register.get_interactable(), _office.get_node("DeskSetup/OilLamp/WickInteractable") as Interactable])
	_check(station.current_view == SeatedStationController.View.DESK, "The operator is in the production DESK view")
	for target in targets:
		if target == null:
			_check(false, "Missing desktop interaction target")
			continue
		var shape := target.find_children("*", "CollisionShape3D", false, false).front() as CollisionShape3D
		if shape == null:
			_check(false, "No collision shape on %s" % target.get_path())
			continue
		var pos := shape.global_position
		var screen := cam.unproject_position(pos)
		var area := cam.get_viewport().get_visible_rect()
		var origin := cam.project_ray_origin(screen)
		var direction := cam.project_ray_normal(screen)
		var reach: float = SeatedStationController.VIEW_PARAMS[station.current_view].reach
		var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * reach, 2)
		query.collide_with_areas = true
		query.collide_with_bodies = false
		var world_space := cam.get_world_3d().direct_space_state
		var hit := world_space.intersect_ray(query)
		var distance := cam.global_position.distance_to(hit.get("position", pos))
		var actual: Node = hit.get("collider")
		_check(area.has_point(screen) and actual == target and
			not station._is_solid_occluded(world_space, cam.global_position, direction, distance),
			"DESK reaches %s/%s unobstructed (%s → %s)" % [target.get_parent().name, target.name, screen, actual.name if actual else "miss"])

func _check_working_surface(board: TrackBlockBoard) -> void:
	var notice := _office.get_node("DispatcherCitationNotice") as DispatcherCitationNotice
	var paper := _session.transcript_paper
	paper.set_transcript_text("BC 17 EAST")
	paper._is_revealed = true
	paper._archive_visible_sheet()
	paper._advance_previous_slide(1.0)
	_spike_sample(notice)
	var pieces := [board, notice, paper.get_previous_sheet_node(), paper.get_node("CopyBoard"),
		_session.telegraph_key, _session.tape_register, _session.sounder, _office.get_node("DispatchLedger"),
		_office.get_node("DeskSetup/OilLamp"), _office.get_node("LooseProps/TinCup"), _office.get_node("LooseProps/InkBottle")]
	for i in pieces.size():
		var a := _footprint(_visible_mesh_bounds(pieces[i], &"KeyCodePlate"))
		for j in range(i + 1, pieces.size()):
			var b := _footprint(_visible_mesh_bounds(pieces[j], &"KeyCodePlate"))
			_check(not a.intersects(b), "%s / %s clear on the desk (%s / %s)" % [pieces[i].name, pieces[j].name, a, b])
	paper.reset_for_new_transmission()

func _spike_sample(notice: DispatcherCitationNotice) -> void:
	notice._rules._citations["baseline_train_17"] = {
		"id": "baseline_train_17", "action": "HOLD", "required": "CLEAR EAST", "occupied": false, "block_hold": false}
	notice._receive("baseline_train_17")

func _check_desk_craft(board: TrackBlockBoard) -> void:
	var cam := _office.player.camera
	var plate := board.get_node("KeyCodePlate") as Node3D
	var plate_bounds := _visible_mesh_bounds(plate)
	var hand := _office.get_node("OperatorHandDirector") as OperatorHandDirector
	_check(hand.state == OperatorHandDirector.HandState.IDLE_AT_KEY and not hand.model.visible,
		"Quiet Night 2 idle stows the hand off-screen")
	_session.telegraph_key.begin_manual_hold()
	hand._process(0.1)
	var hand_bounds := posed_hand_bounds(hand)
	_check(hand.state == OperatorHandDirector.HandState.KEYING and hand.model.visible
		and hand_bounds.has_volume() and not plate_bounds.intersects(hand_bounds),
		"Plate / skinned KEYING AABBs clear (%s / %s)" % [plate_bounds, hand_bounds])
	var sight := key_code_plate_sight(_office, plate, hand)
	_check(sight.clear == 5, "Five unoccluded plate-face rays from seated DESK: %s" % [sight])
	_session.telegraph_key.end_manual_hold()
	_session.telegraph_key.set_press_amount(0.0)
	hand._key_blend = 0.0
	hand._process(0.3)
	var safe_frame := Rect2(48, 48, 1824, 912)
	var fits := plate_bounds.has_volume()
	for corner in 8:
		var pos := plate_bounds.get_endpoint(corner)
		fits = fits and not cam.is_position_behind(pos) and safe_frame.has_point(cam.unproject_position(pos))
	_check(fits, "The whole call plate fits inside the seated 1920×1080 HUD-safe frame (y < 960)")
	for path in ["TelegraphStation/TelegraphKey", "DeskSetup/Inkwell", "DeskBlotter", "TranscriptPaper/CopyBoard",
			"LooseProps", "TelegraphStation/Sounder", "DeskSetup/OilLamp", "DeskSetup/AuthoredDesk",
			"TelegraphSessionController/TapeRegister", "TrainSheetLog", "TimetableCard", "DispatchLedger",
			"DispatcherCitationNotice"]:
		_check(not plate_bounds.intersects(_visible_mesh_bounds(_office.get_node(path))), "Call plate clears " + path)

	var stand := _visible_mesh_bounds(board, &"KeyCodePlate")
	for path in ["LooseProps/TinCup", "DispatchLedger", "TranscriptPaper/CopyBoard"]:
		_check(not _footprint(stand).intersects(_footprint(_visible_mesh_bounds(_office.get_node(path)))),
			"Block stand footprint clears %s (%s / %s)" % [path, stand, _visible_mesh_bounds(_office.get_node(path))])
	var hardware := _office.get_node("DispatcherCitationNotice/BillSpikeHardware") as Node3D
	var spike := _visible_mesh_bounds(hardware)
	_check(not _office.get_node("DeskSetup/DeskDetails").visible and spike.has_volume()
		and not _footprint(stand).grow(0.025).intersects(_footprint(spike)),
		"Block stand clears the physical bill spike by 2.5 cm, with no baked duplicate")

	var card := _office.get_node("TimetableCard") as TimetableCard
	var paper := (card.get_node("CardFace") as MeshInstance3D).get_aabb().grow(-0.02)
	var title := board.find_child("BlockTitle", true, false) as Label3D
	var orders := _office.get_node("OperatorCard") as Node3D
	_check(title.visible and board.find_child("CitationSlip", true, false) == null, "Only the brass title is visible before a citation")
	for locale in ["ru", "en"]:
		GameLocale.lock_language_for_test(locale)
		_office.refresh_locale()
		var code_fits := true
		for line: Label3D in plate.find_children("*", "Label3D", true, false):
			for corner in 8:
				var pos := line.to_global(line.get_aabb().get_endpoint(corner))
				code_fits = code_fits and safe_frame.has_point(cam.unproject_position(pos))
		_check(code_fits, "Both call codes fit the seated frame in " + locale)
		var ink_fits := true
		for label: Label3D in card.find_children("*", "Label3D", true, false):
			var ink := card.global_transform.affine_inverse() * label.global_transform * label.get_aabb()
			ink_fits = ink_fits and ink.position.x > paper.position.x and ink.end.x < paper.end.x \
				and ink.position.z > paper.position.z and ink.end.z < paper.end.z
		_check(ink_fits, "Timetable lettering stays strictly within the printed margins in " + locale)
		var inset := plate.find_child("IvoryInset", true, false) as MeshInstance3D
		for label: Label3D in plate.find_children("*", "Label3D", true, false):
			_check(_ink_fits(label, inset, 0.006), "%s fits inside the ivory in %s" % [label.name, locale])
			_check(_ink_clears(label, inset.get_parent(), "SlottedScrew*"),
				"%s clears both call plate screws in %s" % [label.name, locale])
		_check(_ink_fits(title, board.find_child("TitleInlay", true, false), 0.006),
			"Block title fits its inlay in " + locale)
		_check(_ink_clears(title, title.get_parent(), "SlottedScrew*"), "Block title clears both screws in " + locale)
		var stock := orders.get_node("CardFace") as MeshInstance3D
		_check(_ink_fits(orders.get_node("Heading"), stock, 0.020, 0.020), "Standing orders title fits in " + locale)
		_check(_ink_fits(orders.get_node("Orders"), stock, 0.020, 0.020), "All five standing orders fit in " + locale)
		var heading_ink := _bounds_in(orders.get_node("Heading"), stock)
		var body_ink := _bounds_in(orders.get_node("Orders"), stock)
		# The 340px stock has rules at rows 74, 113/117 and 268.
		_check(heading_ink.position.z > _orders_stock_z(75) and heading_ink.end.z < _orders_stock_z(113),
			"Standing orders title clears both header rules in " + locale)
		_check(body_ink.position.z > _orders_stock_z(118) and body_ink.end.z < _orders_stock_z(268),
			"All five orders clear the printed body rules in " + locale)
	_check_guidance_locale()

# Test the visible geometry, not just gameplay hitboxes: the sounder and
# posed hand are not solid physics bodies in the office.
static func key_code_plate_sight(office: M1OfficeController, plate: Node3D, hand: OperatorHandDirector) -> Dictionary:
	var camera := office.player.camera
	var eye := camera.global_position
	var face := plate.find_child("IvoryInset", true, false) as MeshInstance3D
	var bounds := face.get_aabb()
	var center := bounds.get_center()
	center.y = bounds.end.y
	var points := [center]
	for x in [bounds.position.x, bounds.end.x]:
		for z in [bounds.position.z, bounds.end.z]:
			points.append(Vector3(x, center.y, z))
	var blockers: Array[MeshInstance3D] = []
	for path in ["DeskSetup", "TelegraphStation", "LooseProps", "NorthWindow/AuthoredWindow", "TrainSheetLog",
			"TimetableCard", "DispatchLedger", "TranscriptPaper", "TelegraphSessionController/TapeRegister"]:
		var root := office.get_node(path) as Node3D
		if root is MeshInstance3D:
			blockers.append(root)
		for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			if mesh.is_visible_in_tree():
				blockers.append(mesh)
	var posed := _posed_hand_surfaces(hand)
	var bounds_hand := _posed_bounds(posed)
	var space := camera.get_world_3d().direct_space_state
	var stand := office.get_node("SeatedStationController") as SeatedStationController
	var clear := 0
	var misses: Array[String] = []
	for point: Vector3 in points:
		var target := face.to_global(point)
		if camera.is_position_behind(target) or not camera.get_viewport().get_visible_rect().has_point(
				camera.unproject_position(target)):
			misses.append("outside frame")
			continue
		var sight_ray := target - eye
		if stand._is_solid_occluded(space, eye, sight_ray.normalized(), sight_ray.length()):
			misses.append("solid room geometry")
			continue
		if bounds_hand.intersects_segment(eye, target) != null and _hand_blocks_ray(posed, eye, target):
			misses.append("posed hand")
			continue
		var blocker := ""
		for mesh in blockers:
			if _mesh_blocks_ray(mesh, eye, target):
				blocker = str(office.get_path_to(mesh))
				break
		if blocker.is_empty():
			clear += 1
		else:
			misses.append(blocker)
	return {"clear": clear, "blocked_by": misses}

static func _mesh_blocks_ray(mesh: MeshInstance3D, eye: Vector3, target: Vector3) -> bool:
	var from := mesh.to_local(eye)
	var to := mesh.to_local(target)
	if mesh.mesh == null or mesh.get_aabb().intersects_segment(from, to) == null:
		return false
	var triangles := mesh.mesh.get_faces()
	for i in range(0, triangles.size(), 3):
		if Geometry3D.segment_intersects_triangle(from, to, triangles[i], triangles[i + 1], triangles[i + 2]) != null:
			return true
	return false

static func posed_hand_bounds(hand: OperatorHandDirector) -> AABB:
	return _posed_bounds(_posed_hand_surfaces(hand))

static func _posed_bounds(surfaces: Array[Dictionary]) -> AABB:
	var result := AABB()
	var first := true
	for surface in surfaces:
		for point: Vector3 in surface.vertices:
			result = AABB(point, Vector3.ZERO) if first else result.expand(point)
			first = false
	return result

static func _hand_blocks_ray(surfaces: Array[Dictionary], eye: Vector3, target: Vector3) -> bool:
	for surface in surfaces:
		var points: PackedVector3Array = surface.vertices
		var indices: PackedInt32Array = surface.indices
		var count := indices.size() if not indices.is_empty() else points.size()
		for i in range(0, count, 3):
			var a := indices[i] if not indices.is_empty() else i
			var b := indices[i + 1] if not indices.is_empty() else i + 1
			var c := indices[i + 2] if not indices.is_empty() else i + 2
			if Geometry3D.segment_intersects_triangle(eye, target, points[a], points[b], points[c]) != null:
				return true
	return false

static func _posed_hand_surfaces(hand: OperatorHandDirector) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	hand.skeleton.force_update_all_bone_transforms()
	for part: MeshInstance3D in hand.model.find_children("*", "MeshInstance3D", true, false):
		if part.skin == null:
			continue
		var matrices: Array[Transform3D] = []
		for bind in part.skin.get_bind_count():
			var bone_name := part.skin.get_bind_name(bind)
			var bone := hand.skeleton.find_bone(bone_name) if bone_name != &"" else part.skin.get_bind_bone(bind)
			matrices.append(hand.skeleton.get_bone_global_pose(bone) * part.skin.get_bind_pose(bind))
		for surface in part.mesh.get_surface_count():
			var arrays := part.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			@warning_ignore("integer_division")
			var stride := bones.size() / vertices.size()
			var posed := PackedVector3Array()
			for i in vertices.size():
				var point := Vector3.ZERO
				for j in range(i * stride, (i + 1) * stride):
					if weights[j] > 0.0:
						point += (matrices[bones[j]] * vertices[i]) * weights[j]
				posed.append(hand.skeleton.to_global(point))
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null \
				else PackedInt32Array()
			result.append({"vertices": posed, "indices": indices})
	return result

func _footprint(bounds: AABB) -> Rect2:
	return Rect2(Vector2(bounds.position.x, bounds.position.z), Vector2(bounds.size.x, bounds.size.z))

func _orders_stock_z(row: int) -> float:
	return 0.24 * (float(row) / 340.0 - 0.5)

func _bounds_in(item: Node3D, parent: Node3D) -> AABB:
	return parent.global_transform.affine_inverse() * item.global_transform * item.get_aabb()

func _ink_fits(label: Label3D, stock: MeshInstance3D, margin: float, z_margin := 0.0) -> bool:
	var ink := _bounds_in(label, stock)
	var paper := stock.get_aabb()
	return ink.position.x > paper.position.x + margin and ink.end.x < paper.end.x - margin \
		and ink.position.z > paper.position.z + z_margin and ink.end.z < paper.end.z - z_margin

func _ink_clears(label: Label3D, parent: Node3D, pattern: String) -> bool:
	var ink := _bounds_in(label, parent)
	var rect := Rect2(Vector2(ink.position.x, ink.position.z), Vector2(ink.size.x, ink.size.z))
	for piece: MeshInstance3D in parent.find_children(pattern, "MeshInstance3D", false, false):
		var metal := _bounds_in(piece, parent)
		if rect.intersects(Rect2(Vector2(metal.position.x, metal.position.z), Vector2(metal.size.x, metal.size.z))):
			return false
	return true

func _check_guidance_locale() -> void:
	var guidance := _office.get_node("NightGuidance") as NightGuidanceController
	guidance.enabled = true
	guidance.set_context(&"open_line", false)
	guidance.repeat_current()
	guidance.advance_guidance(0.7)
	var remaining := guidance._remaining
	_check(guidance.current_text.begins_with("Signal board"), "Open-line tip starts in English")
	GameLocale.lock_language_for_test("ru")
	_office.refresh_locale()
	_check(guidance.current_text.begins_with("Слева доска") and guidance._label.text == guidance.current_text,
		"Active open-line tip switches immediately to Russian")
	GameLocale.lock_language_for_test("en")
	_office.refresh_locale()
	_check(guidance.current_text.begins_with("Signal board") and is_equal_approx(guidance._remaining, remaining),
		"Switching back to English preserves the active countdown")
	guidance.set_context(&"", true)

func _visible_mesh_bounds(node: Node3D, skip := &"") -> AABB:
	var result := AABB()
	if not node.is_visible_in_tree() or node.name == skip:
		return result
	if node is MeshInstance3D or node is CSGShape3D:
		result = node.global_transform * node.get_aabb()
	for child in node.get_children():
		if child is Node3D:
			var bounds := _visible_mesh_bounds(child, skip)
			if bounds.has_volume():
				result = result.merge(bounds) if result.has_volume() else bounds
	return result

func _run_watch() -> void:
	_check(not _rules.require_manual_ack, "Night 1 does not require the manual acknowledgement")
	for slot in 3:
		if not _check(_director.get_slot_index() == slot and _director.get_phase() == Phase.WAITING,
			"Watch enters waiting slot %d" % (slot + 1)):
			return
		if not _check(_until(func() -> bool: return _director.get_phase() == Phase.CALLING, 60.0),
			"Booked dispatch calls in slot %d" % (slot + 1)):
			return
		if slot == 1:
			_check(not _rules.block_occupied and _rules.party_log.size() == 1
				and _rules.party_log[0].raw_text == "DN RS 17 TIME AUD", "First watch bulletin is atmospheric only")
		_session.telegraph_key.press()
		var post_copy := State.AWAITING_ROUTE if slot == 0 else State.VERIFYING
		if not _check(_until(func() -> bool: return _session.get_state() == post_copy, 90.0),
			"Signal and hand finish slot %d" % (slot + 1)):
			return
		if slot < 2:
			var board := _office.routing_board
			if slot == 1:
				_check(not board.throw_direct_route("CLEAR EAST"), "An unread freight copy still rejects a direct route")
				_check(_session.mark_transcript_verified(), "Freight order is inspected before routing")
			else:
				_check(_session.can_submit_route(), "Slot 1 offers the lever without a document gate")
				_check(_session.transcript_paper.is_ready_to_inspect(), "Slot 1 leaves the physical copy readable")
			if slot == 0:
				var memo := _office.get_node("TrackBlockBoard") as TrackBlockBoard
				memo._busy[0] = true
				_check(not board._memo_stops("CLEAR EAST")
					and not bool(_world.get_fact(WireDispatchRules.BLOCK_FACT, false)),
					"An occupied hidden memo cannot stop the Night 1 release")
			_check(board.throw_direct_route("CLEAR EAST" if slot == 0 else "HOLD"), "Direct route accepted after the applicable copy step")
		else:
			var scenario := _session.get_current_scenario()
			_check(scenario.transmission_data.true_message == "MJ WATER" and
				scenario.transmission_data.elias_perception == "MJ WATER" and
				_session.transcript_paper.get_transcript_text() == "MJ WATCHER", "Final signal, ear and hand stay separate")
			_check(_session.mark_transcript_verified(), "Unscheduled copy is inspected before filing")
			_write_water()
		var action := &"amend_copy" if slot == 2 else &"file_as_copied"
		if not _check(_office.copy_commit_desk.commit_option(action) and _office.copy_commit_desk.has_committed()
				and _rules.ack_remaining < 0.0, "Filing desk files slot %d without an acknowledgement trap" % (slot + 1)):
			return
		if not _check(_until(func() -> bool: return _director.get_slot_index() != slot, 60.0),
			"Slot %d closes without waiting for the key" % (slot + 1)):
			return
	_check(_until(func() -> bool: return _director.get_phase() == Phase.SHIFT_OVER, 60.0), "Three slots lead to dawn")
	for fact in [&"train_17_routed_clear", &"freight_held_correctly", &"core_hook_filed_water"]:
		_check(_world.has_fact(fact), "Day 1 still reads %s" % fact)

func _write_water() -> void:
	var pen := _office.get_node("DeskAmendment") as DeskAmendment
	if not _check(pen.begin(), "The final copy opens the physical pen"):
		return
	for letter in "WATER":
		pen._input(_event(OS.find_keycode_from_string(letter), true))
	pen._input(_event(KEY_ENTER, true))
	for step in 160:
		pen.advance(0.05)
	_check(pen.get_pending("core_hook_water_watcher") == "WATER", "All five corrected glyphs are inked")

func _tap(lengths: Array, mouse := false) -> void:
	if mouse:
		var controller := _office.player.get_node("InteractionController") as InteractionController
		controller.set_cursor_target(_session.telegraph_key.get_interactable())
	for length in lengths:
		_key._unhandled_input(_tap_event(mouse, true))
		_key._process(length)
		_key._unhandled_input(_tap_event(mouse, false))
		_key._process(0.10)
	_key._process(0.73)
	_tick(0.01)

func _tap_event(mouse: bool, down: bool) -> InputEvent:
	if not mouse:
		return _event(KEY_SPACE, down)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	return event

func _event(code: Key, down: bool) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	return event

func _until(predicate: Callable, budget: float) -> bool:
	while not predicate.call() and budget > 0.0:
		var step := minf(0.10, budget)
		_tick(step)
		budget -= step
	return predicate.call()

func _tick_for(seconds: float) -> void:
	var end := _clock + seconds
	_until(func() -> bool: return _clock >= end, seconds)

func _tick(delta: float) -> void:
	_clock += delta
	_session.scheduler.advance_time(delta)
	_session.transcript_paper.advance_paper(delta)
	_session.advance_post_signal(delta)
	_session.advance_consequence(delta)
	_director.advance(delta)

func _check(condition: bool, label: String) -> bool:
	_failures += int(not condition)
	print("  %s: %s" % ["PASS" if condition else "FAIL", label])
	return condition
