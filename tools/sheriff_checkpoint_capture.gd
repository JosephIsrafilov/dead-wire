extends SceneTree
## Windowed marshal office checkpoint. Use --before for the untouched exterior.

const TOWN := "res://scenes/town/black_creek_exterior.tscn"
const OUT := "res://.dream-loop/goal_p23_p3/m1_sheriff/"
const SIZE := Vector2i(1920, 1080)
const DOOR_EYE := Vector3(26.02, 1.94, 13.02)
const DOOR_LOOK := Vector3(26.0, 1.51, 11.25)
var _failed := false

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(2)
		return
	root.mode = Window.MODE_WINDOWED
	root.size = SIZE
	GameLocale.lock_language_for_test("ru")
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	campaign.reset_for_new_game()
	campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
	campaign.pending_spawn_point = &"boarding_house_porch"
	change_scene_to_file(TOWN)
	await scene_changed
	await _settle()
	var town := _world()
	var player := _prepare(town)
	_hush_town(town)
	var before := "--before" in OS.get_cmdline_user_args()
	if before and FileAccess.file_exists(OUT + "before/01_marshal_entry.png"):
		printerr("Baseline already exists.")
		quit(2)
		return
	var door_frame := "before/01_marshal_entry.png" if before else "01_marshal_entry.png"
	await _shot(player, door_frame, DOOR_EYE, DOOR_LOOK, 72)
	if before:
		await _shot(player, "before/06_marshal_return.png", Vector3(26.15, 1.87, 11.85),
			Vector3(25, 1.8, 24), 75)
	else:
		await _interior(town)
	quit(int(_failed))

func _interior(town: BlackCreekExteriorController) -> void:
	if not _interact_at(town.player, town.builder.get_town_interactable(&"calaboose_door")):
		return
	await scene_changed
	await _settle()
	await _wait_for_transition()
	var office := _world()
	var player := _prepare(office)
	await _shot(player, "02_marshal_front_office.png", Vector3(0, 1.67, -4.04), Vector3(0, 1.55, -0.13), 82)
	await _shot(player, "03_wanted_and_locked_rack.png", Vector3(-0.31, 1.62, -3.40),
		Vector3(-2.40, 1.41, -2.18), 80)
	await _shot(player, "04_calaboose_grating.png", Vector3(0.14, 1.72, -0.78), Vector3(0.04, 1.35, 3.1), 76)
	_aim(player, Vector3(0.88, 1.64, -0.50), Vector3(2.03, 1.15, -0.58), 75)
	await _settle()
	if not _interact_at(player, office.get_node("InquestDrawer1885")):
		return
	await create_timer(0.50).timeout
	await _save("05_county_inquest_document.png")
	office.get_node("DocumentViewer").close_document()
	await _settle()
	_aim(player, Vector3(0.04, 1.62, -3.35), Vector3(0, 1.19, -4.49), 74)
	await _settle()
	if not _interact_at(player, office.get_node("SheriffExit")):
		return
	await scene_changed
	await _settle()
	await _wait_for_transition()
	var returned := _world() as BlackCreekExteriorController
	_check(returned.player.is_on_floor() and returned.player.position.distance_to(Vector3(26.15, 0.31, 11.85)) < 0.13,
		"Windowed marshal return stands on the porch")
	player = _prepare(returned)
	_hush_town(returned)
	await _shot(player, "06_marshal_return.png", Vector3(26.15, 1.87, 11.85), Vector3(25, 1.8, 24), 75)

func _interact_at(player: PlayerController, target: Interactable) -> bool:
	var ic := player.get_node("InteractionController") as InteractionController
	ic.interaction_ray.force_raycast_update()
	if not _check(ic.interaction_ray.get_collider() == target, "Ray reaches " + String(target.name)):
		print("Hit: ", ic.interaction_ray.get_collider())
		return false
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	key.pressed = true
	Input.parse_input_event(key)
	var released := InputEventKey.new()
	released.physical_keycode = KEY_E
	Input.parse_input_event(released)
	return true

func _check(ok: bool, label: String) -> bool:
	_failed = _failed or not ok
	print("  %s: %s" % ["PASS" if ok else "FAIL", label])
	return ok

func _prepare(scene: Node) -> PlayerController:
	var host := scene.get_node("PSXPresentationHost") as PSXPresentationHost
	host.apply_presentation_mode(1)
	var player := scene.get_node("Player") as PlayerController
	player.set_process(false)
	player.set_physics_process(false)
	player.camera.make_current()
	return player

func _hush_town(town: Node) -> void:
	town.get_node("TransitionLayer/FadeRect").hide()
	town.get_node("DawnWalkThoughts").hide()

func _wait_for_transition() -> void:
	var transition := root.get_node("SceneTransition") as SceneTransitionManager
	while transition.visible:
		await process_frame

func _settle() -> void:
	for i in 16:
		await process_frame

func _shot(player: PlayerController, file: String, eye: Vector3, target: Vector3, fov: float) -> void:
	_aim(player, eye, target, fov)
	await _save(file)

func _aim(player: PlayerController, eye: Vector3, target: Vector3, fov: float) -> void:
	player.camera.global_position = eye
	player.camera.look_at(target)
	player.camera.fov = fov
	player.camera.reset_physics_interpolation()

func _save(file: String) -> void:
	await _settle()
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var ok := image.get_size() == SIZE and image.save_png(OUT + file) == OK
	_failed = _failed or not ok
	print("  %s: %s %s" % ["PASS" if ok else "FAIL", file, image.get_size()])

func _world() -> Node:
	if current_scene is SubViewportContainer:
		return current_scene.get_node("OfficeFrame").get_child(0)
	return current_scene
