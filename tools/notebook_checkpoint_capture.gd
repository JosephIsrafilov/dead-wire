extends SceneTree

const OUT := "res://.dream-loop/goal_p23_p3/m2_notebook/"
const ROOM := "res://scenes/town/interiors/boarding_house_room.tscn"
var _failed := false

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(2)
		return
	root.size = Vector2i(1920, 1080)
	GameLocale.lock_language_for_test("ru")
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
	change_scene_to_file(ROOM)
	await scene_changed
	await _settle_from_load()
	var room := _world() as BoardingHouseRoomController
	var player := room.player
	player.set_process(false)
	player.set_physics_process(false)
	player.camera.make_current()
	room.get_node("PSXPresentationHost").apply_presentation_mode(1)
	var anchor := room.room_builder.global_position
	player.camera.global_position = anchor + Vector3(0.26, 1.55, -0.07)
	player.camera.look_at(anchor + Vector3(1.57, 1.57, -1.31))
	player.camera.fov = 72
	player.camera.reset_physics_interpolation()
	if "--before" in OS.get_cmdline_user_args():
		await _save("before/01_board_wall.png")
	else:
		await _capture_board(room)
	quit(int(_failed))

func _capture_board(room: BoardingHouseRoomController) -> void:
	var board := room.room_builder.get_node("CasePinBoard") as CasePinBoard
	var knowledge := root.get_node("KnowledgeState") as KnowledgeStateStore
	knowledge.reset_for_new_game()
	await _save("01_empty_board.png")
	for fact: StringName in [&"drank_well_water", &"heard_amos_well_warning", &"committed_water_core_hook",
			&"inspected_clinic_plaque", &"heard_clara_clinic_key", &"read_boarding_register",
			&"inspected_depot_notices", &"heard_boone_1885_inquest", &"inspected_boone_inquest_1885",
			&"inspected_mj_gate", &"heard_amos_underground_knock", &"read_brakeman_clearance_slip"]:
		knowledge.learn(fact)
	for row in CaseNotebook.get_question_progress(knowledge):
		_failed = _failed or not row["complete"]
	await _save("02_board_four_complete_questions.png")
	var controller := room.player.get_node("InteractionController") as InteractionController
	controller.interaction_ray.force_raycast_update()
	var target := board.get_node("case_pinboard_Interactable") as Interactable
	if controller.interaction_ray.get_collider() != target:
		printerr("  FAIL: board ray hit ", controller.interaction_ray.get_collider())
		_failed = true
		return
	var press := InputEventKey.new()
	press.physical_keycode = KEY_E
	press.pressed = true
	Input.parse_input_event(press)
	var release := InputEventKey.new()
	release.physical_keycode = KEY_E
	Input.parse_input_event(release)
	await create_timer(0.46).timeout
	var viewer := room.document_viewer
	_failed = _failed or viewer.get_current_doc_id() != CaseNotebook.DOC_ID
	await _save("03_casebook_ru.png")
	viewer.close_document()
	GameLocale.lock_language_for_test("en")
	room.refresh_locale()
	CaseNotebook.open_in(viewer, knowledge, root.get_node("CampaignState") as CampaignStateStore)
	await create_timer(0.46).timeout
	await _save("04_casebook_en.png")

func _world() -> Node:
	if current_scene is SubViewportContainer:
		return current_scene.get_node("OfficeFrame").get_child(0)
	return current_scene

func _settle_from_load() -> void:
	await create_timer(0.95).timeout

func _save(file: String) -> void:
	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var ok := image.get_size() == Vector2i(1920, 1080) and image.save_png(OUT + file) == OK
	_failed = _failed or not ok
	print("  %s: %s %s" % ["PASS" if ok else "FAIL", file, image.get_size()])
