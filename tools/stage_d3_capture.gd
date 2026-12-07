extends SceneTree

var before := "--before" in OS.get_cmdline_user_args()
var folder := "res://.dream-loop/stage_d3"
var ok := true

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(2)
		return
	if before:
		folder += "/before"
		if FileAccess.file_exists(folder.path_join("01_saloon_hank_facing_hall.png")):
			push_error("Original baseline already captured; refusing to overwrite it.")
			quit(2)
			return
	DirAccess.make_dir_recursive_absolute(folder)
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1920, 1080)
	GameLocale.lock_language_for_test("ru")
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
	var knowledge := root.get_node("KnowledgeState") as KnowledgeStateStore
	knowledge.learn(&"seen_day1_morning_thought")
	var room := await _mount("interiors/copper_mule_saloon")
	var hank := room.get_node("SaloonLivelyHall/HallHank") as TownNpcActor
	var camera: Camera3D = room.get_node("Player").camera
	_aim(camera, Vector3(2.07, 1.56, 1.30), Vector3(2.89, 1.10, -0.75), 52)
	hank.interactable.interact()
	await create_timer(0.7).timeout
	_aim(camera, Vector3(2.07, 1.56, 1.30), Vector3(2.89, 1.10, -0.75), 52)
	await _shot("01_saloon_hank_facing_hall")
	if not before:
		room.get_node("LivingCinemaDirector").end_dialogue(true)
	_aim(camera, Vector3(-3.55, 1.57, 0.19), Vector3(-3.57, 1.01, -0.84), 47)
	var chuck := room.get_node("SaloonHallProps/ChuckALuck")
	chuck.get_node("Interactable" if before else "Bet4").interact()
	await create_timer(1.86).timeout
	await _shot("02_chuck_direct_spots")
	if before:
		_show_legacy_caption(room)
	else:
		room.thoughts.show_thought("Хозяин разливает выпивку.")
	room.get_node("FaroTableController").open_table()
	await create_timer(0.85).timeout
	await _shot("03_faro_clean_overlay")
	room.queue_free()
	await process_frame
	campaign.pending_spawn_point = &"boarding_house_porch"
	room = await _mount("black_creek_exterior")
	camera = room.get_node("Player").camera
	_aim(camera, Vector3(-20.1, 1.62, 31.7), Vector3(-20.45, 1.12, 34.05), 59)
	await _shot("04_miller_stand_clean")
	room.queue_free()
	await process_frame
	room = await _mount("interiors/bcw_assay_office")
	camera = room.get_node("Player").camera
	if not before:
		knowledge.learn(&"inspected_mj_gate")
		room.get_node("ArthurSterling/NpcInteraction").interact()
		var dialogue: LivingCinemaDirector = room.get_node("LivingCinemaDirector")
		dialogue.skip_to_ready()
		if dialogue.get_current_node_id() != &"greet":
			dialogue._accept_input()
			dialogue.skip_to_ready()
		ok = dialogue.select_choice_index(2) and ok
		dialogue.skip_to_ready()
		dialogue._accept_input()
		await create_timer(3.0).timeout
	_aim(camera, Vector3(-1.17, 1.66, -0.69), Vector3(-1.96, 1.42, 2.25), 67)
	await _shot("05_assay_sterling_distracted")
	if not before:
		ok = room._sterling_distracted() and ok
		_aim(camera, Vector3(0, 1.65, -0.1), Vector3(1.05, 1.18, 2.8), 60)
		await _shot("06_assay_safe_closeup")
	room.queue_free()
	await process_frame
	quit(int(not ok))

func _mount(scene: String) -> Node:
	var room: Node = load("res://scenes/town/" + scene + ".tscn").instantiate()
	root.add_child(room)
	for i in 12:
		await process_frame
	room.get_node("PSXPresentationHost").apply_presentation_mode(1)
	room.get_node("Player").set_physics_process(false)
	room.get_node("Player").set_process(false)
	return room

func _aim(camera: Camera3D, at: Vector3, focus: Vector3, fov: float) -> void:
	camera.global_position = at
	camera.look_at(focus)
	camera.fov = fov
	camera.reset_physics_interpolation()

func _shot(id: String) -> void:
	for i in 14:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var saved := image.get_size() == Vector2i(1920, 1080) and image.save_png(folder.path_join(id + ".png")) == OK
	ok = ok and saved
	print("%s: %s %s" % ["SHOT" if saved else "FAIL", id, image.get_size()])

func _show_legacy_caption(room: Node) -> void:
	room.get_node("SaloonHallProps/CraftThoughts").show_thought("Хозяин разливает выпивку.")
