extends SceneTree

const BASE := "res://.dream-loop/stage_d4"
var _folder := BASE
var _ok := true
var _before := "--before" in OS.get_cmdline_user_args()

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(2)
		return
	if _before:
		_folder += "/before"
		if FileAccess.file_exists(_folder.path_join("03_office_timetable_and_orders_ru.png")):
			quit(2)
			return
	DirAccess.make_dir_recursive_absolute(_folder)
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1920, 1080)
	GameLocale.lock_language_for_test("ru")
	await _capture_office()
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
	var knowledge := root.get_node("KnowledgeState") as KnowledgeStateStore
	knowledge.learn(&"seen_day1_morning_thought")
	await _capture_town(campaign, knowledge)
	quit(int(not _ok))

func _capture_office() -> void:
	IntroCard.spare_next_card = true
	var office := await _mount("office/m1_office") as M1OfficeController
	office.get_node("ShiftArrival").skip_immediately()
	office.get_node("HankPrologueBriefing")._finish()
	office.apply_presentation_mode(1)
	office.get_node("LampLife").set_wick_immediate(1.0)
	var station := office.get_node("SeatedStationController") as SeatedStationController
	office.operator_seat.sit_duration = 0.0
	office.operator_seat.approach_duration = 0.0
	office.operator_seat.sit()
	await physics_frame
	await physics_frame
	await process_frame
	station.set_process(false)
	var eye: Vector3 = office.get_node("Chair").global_position + Vector3.UP * office.operator_seat.seat_eye_height
	var desk: Dictionary = SeatedStationController.VIEW_PARAMS[SeatedStationController.View.DESK]
	var pitch := deg_to_rad(desk.pitch)
	await _shot(office.player, "01_office_desk_ru", eye, eye + Vector3(0, sin(pitch), -cos(pitch)), desk.fov)
	office.get_node("WireDispatchRules").citation_reported.emit("capture")
	await _shot(office.player, "02_office_call_and_citation_ru", Vector3(-1.54, 1.42, -1.03),
		Vector3(-1.56, 0.78, -1.93), 55.0)
	for name in ["VerifyEngraving", "Penalty", "BlockTitle"]:
		_check_framed(office.player.camera, office.get_node("TrackBlockBoard").find_child(name, true, false))
	var guidance := office.get_node("NightGuidance") as NightGuidanceController
	guidance.set_process(false)
	GameLocale.lock_language_for_test("en")
	guidance.set_context(&"open_line", false)
	guidance.repeat_current()
	GameLocale.lock_language_for_test("ru")
	office.refresh_locale()
	guidance.advance_guidance(0.25)
	var card := office.get_node("TimetableCard") as Node3D
	var orders := office.get_node("OperatorCard") as Node3D
	var center := card.global_position.lerp(orders.global_position, 0.5)
	await _shot(office.player, "03_office_timetable_and_orders_ru", center + Vector3(0, 0.03, 0.72), center, 48.0)
	_check_framed(office.player.camera, card.get_node("CardFace"))
	_check_framed(office.player.camera, orders.get_node("CardFace"))
	office.queue_free()
	await process_frame

func _capture_town(campaign: CampaignStateStore, knowledge: KnowledgeStateStore) -> void:
	var room := await _mount("town/interiors/copper_mule_saloon")
	var player := room.get_node("Player") as PlayerController
	var hank := room.get_node("SaloonLivelyHall/HallHank") as TownNpcActor
	var eye := Vector3(-1.55, 1.58, 2.95)
	var focus := Vector3(-2.16, 1.01, 4.46)
	_aim(player, eye, focus, 59.0)
	hank.interactable.interact()
	var dialogue := room.get_node("LivingCinemaDirector") as LivingCinemaDirector
	dialogue.skip_to_ready()
	await create_timer(0.5).timeout
	await _shot(player, "04_saloon_hank_stove_lantern", eye, focus, 59.0)
	dialogue.end_dialogue(true)
	await _shot(player, "05_saloon_bar_tobacco_clean", Vector3(0.12, 1.49, 2.68),
		Vector3(0.33, 1.13, 3.55), 44.0)
	room.queue_free()
	await process_frame
	campaign.pending_spawn_point = &"boarding_house_porch"
	room = await _mount("town/black_creek_exterior")
	await _shot(room.get_node("Player"), "06_miller_porch_unobstructed", Vector3(-21.18, 1.56, 31.35),
		Vector3(-21.18, 1.12, 33.65), 47.0)
	room.queue_free()
	await process_frame
	room = await _mount("town/interiors/bcw_assay_office")
	knowledge.learn(&"inspected_mj_gate")
	room.get_node("ArthurSterling/NpcInteraction").interact()
	dialogue = room.get_node("LivingCinemaDirector") as LivingCinemaDirector
	dialogue.skip_to_ready()
	if dialogue.get_current_node_id() != &"greet":
		dialogue._accept_input()
		dialogue.skip_to_ready()
	_ok = dialogue.select_choice_index(2) and _ok
	dialogue.skip_to_ready()
	dialogue._accept_input()
	await create_timer(3.9).timeout
	_ok = room._sterling_distracted() and _ok
	await _shot(room.get_node("Player"), "07_assay_sterling_at_safe_dial", Vector3(1.15, 1.60, 1.94),
		Vector3(2.63, 1.01, 2.58), 50.0)
	room.queue_free()
	await process_frame

func _mount(path: String) -> Node:
	var scene: Node = load("res://scenes/" + path + ".tscn").instantiate()
	root.add_child(scene)
	for frame in 14:
		await process_frame
	if scene.has_node("PSXPresentationHost"):
		scene.get_node("PSXPresentationHost").apply_presentation_mode(1)
	return scene

func _aim(player: PlayerController, eye: Vector3, focus: Vector3, fov: float) -> void:
	player.camera.global_position = eye
	player.camera.look_at(focus)
	player.camera.fov = fov
	player.camera.reset_physics_interpolation()
	player.set_process(false)
	player.set_physics_process(false)

func _shot(player: PlayerController, stem: String, eye: Vector3, focus: Vector3, fov: float) -> void:
	_aim(player, eye, focus, fov)
	for frame in 24:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var saved := image.get_size() == Vector2i(1920, 1080) and image.save_png(_folder.path_join(stem + ".png")) == OK
	_ok = _ok and saved
	print("%s: %s (%s)" % ["SHOT" if saved else "FAIL", stem, image.get_size()])

func _check_framed(camera: Camera3D, item: Node3D) -> void:
	var frame := camera.get_viewport().get_visible_rect().grow(-12.0)
	var fits := true
	for corner in 8:
		var point := item.to_global(item.get_aabb().get_endpoint(corner))
		fits = fits and not camera.is_position_behind(point) and frame.has_point(camera.unproject_position(point))
	print("%s: %s inside capture frame" % ["PASS" if fits else "FAIL", item.name])
	_ok = _ok and fits
