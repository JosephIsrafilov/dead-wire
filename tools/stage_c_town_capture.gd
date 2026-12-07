extends SceneTree

const TOWN := preload("res://scenes/town/black_creek_exterior.tscn")
const ASSAY := preload("res://scenes/town/interiors/bcw_assay_office.tscn")
var folder: String
var ok := true

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var before := "--before" in OS.get_cmdline_user_args()
	folder = "res://.dream-loop/stage_c/" + ("before" if before else "after")
	if DisplayServer.get_name() == "headless" or (before and FileAccess.file_exists(folder.path_join("01_well.png"))):
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1920, 1080)
	GameLocale.lock_language_for_test("ru")
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
	campaign.pending_spawn_point = &"boarding_house_porch"
	(root.get_node("WorldState") as WorldStateStore).set_fact(&"train_17_held_in_error", true)
	(root.get_node("KnowledgeState") as KnowledgeStateStore).learn(&"seen_day1_morning_thought")
	var recording := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, recording)
	recording.set_recording_active(true)
	var town := TOWN.instantiate() as BlackCreekExteriorController
	var cam := await _prepare(town)
	town.player.global_position = Vector3(8.5, 0.02, 22.8)
	town.player.reset_physics_interpolation()
	_aim(cam, Vector3(7.7, 1.65, 24.7), Vector3(8.45, 1.24, 19.3), 66)
	await create_timer(2.4).timeout
	if not before:
		var life := town.get_node("StreetLifeDirector")
		_check(life._line >= 0 and not town.player.is_movement_locked, "Well exchange runs while movement is free")
	await _shot("01_well")
	_aim(cam, Vector3(-20.1, 1.62, 31.7), Vector3(-20.45, 1.12, 34.05), 59)
	if not before:
		var shop := town.builder.get_node("SouthBuildings/MillerMercantile")
		var tobacco := shop.get_node("MillerTobaccoStand/SupplyInteraction") as Interactable
		await _use(town.player, tobacco)
		_check(campaign.has_pocket_item(&"pipe_tobacco"), "Standing ray buys tobacco from Walt's counter")
		_aim(cam, Vector3(-20.1, 1.62, 31.7), Vector3(-20.45, 1.12, 34.05), 59)
	await _shot("02_miller")
	if not before:
		var print_door := town.builder.get_town_interactable(&"chronicle_door")
		cam.global_position = print_door.global_position + Vector3(0, 0.18, 1.6)
		await _use(town.player, print_door)
		_check(town.get_node("StreetLifeDirector/PressBehindDoor").playing, "Knocking starts the press foley behind the door")
		await create_timer(1.78).timeout
		_check(town.thoughts.get_current_text().contains("новый номер"), "Locked press shop names the outdoor issue")
	town.queue_free()
	for i in 6:
		await process_frame
	var assay := ASSAY.instantiate()
	cam = await _prepare(assay)
	_aim(cam, Vector3(-1.17, 1.66, -0.69), Vector3(-1.96, 1.42, 2.25), 67)
	if not before:
		await _use(assay.get_node("Player"), assay.get_node("WaterReport1885"))
		_check(not assay.viewer.is_open() and assay.thoughts.get_current_text().contains("Руки прочь"),
			"Sterling stops the production interaction before opening a document")
		_aim(cam, Vector3(-1.17, 1.66, -0.69), Vector3(-1.96, 1.42, 2.25), 67)
		await create_timer(0.65).timeout
	await _shot("03_sterling")
	recording.set_recording_active(false)
	var audio := recording.get_recording()
	if audio != null:
		audio.save_to_wav(folder.path_join("town_mix.wav"))
	assay.queue_free()
	await process_frame
	quit(int(not ok))

func _prepare(room: Node) -> Camera3D:
	root.add_child(room)
	for i in 14:
		await process_frame
	(room.get_node("PSXPresentationHost") as PSXPresentationHost).apply_presentation_mode(1)
	var player := room.get_node("Player") as PlayerController
	player.set_process(false)
	player.set_physics_process(false)
	return player.camera

func _aim(cam: Camera3D, at: Vector3, focus: Vector3, fov: float) -> void:
	cam.global_position = at
	cam.look_at(focus)
	cam.fov = fov
	cam.reset_physics_interpolation()

func _use(player: PlayerController, target: Interactable) -> void:
	player.camera.look_at(target.global_position)
	player.camera.reset_physics_interpolation()
	await physics_frame
	await physics_frame
	await process_frame
	var interaction := player.get_node("InteractionController") as InteractionController
	interaction._update_target(true)
	if interaction.current_target != target:
		_check(false, "Standing ray misses %s, hit %s" % [target.name, interaction.current_target])
		return
	var event := InputEventKey.new()
	event.physical_keycode = KEY_E
	event.pressed = true
	player.get_viewport().push_input(event)
	event = event.duplicate() as InputEventKey
	event.pressed = false
	player.get_viewport().push_input(event)
	_check(true, "Standing ray and E reach %s" % target.get_path())

func _check(value: bool, label: String) -> void:
	ok = ok and value
	print("%s: %s" % ["PASS" if value else "FAIL", label])

func _shot(id: String) -> void:
	for i in 14:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var saved := image.get_size() == Vector2i(1920, 1080) and image.save_png(folder.path_join(id + ".png")) == OK
	ok = ok and saved
	print("%s: %s %s" % ["SHOT" if saved else "FAIL", id, image.get_size()])
