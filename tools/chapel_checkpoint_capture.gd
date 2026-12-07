extends SceneTree
## Windowed chapel checkpoint. Pass -- --before for the untouched exterior pair.

const TOWN := "res://scenes/town/black_creek_exterior.tscn"
const OUT := "res://.dream-loop/playtest_r2/w4/"
const SIZE := Vector2i(1920, 1080)
const DOOR_EYE := Vector3(-46.0, 2.18, 32.3)
const DOOR_LOOK := Vector3(-46.0, 1.97, 34.02)
var _failed := false
var _door_followup := false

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
	_door_followup = "--door-and-matteo" in OS.get_cmdline_user_args()
	if before and FileAccess.file_exists(OUT + "before/chapel_door.png"):
		printerr("Baseline already exists.")
		quit(2)
		return
	var door_frame := "before/chapel_door.png" if before else "review/chapel_door.png"
	if _door_followup:
		door_frame = "review/chapel_door_lowered.png"
	await _shot(player, door_frame, DOOR_EYE, DOOR_LOOK, 72)
	if before:
		await _shot(player, "before/06_chapel_return_porch.png", Vector3(-46, 2.18, 33.4),
			Vector3(-46, 1.8, 23), 75)
	else:
		await _interior(town)
	quit(int(_failed))

func _interior(town: BlackCreekExteriorController) -> void:
	if not _interact_at(town.player, town.builder.get_town_interactable(&"chapel_door")):
		return
	await scene_changed
	await _settle()
	await _wait_for_transition()
	var chapel := _world()
	var player := _prepare(chapel)
	if _door_followup:
		var matteo := chapel.get_node("FatherMatteo") as TownNpcActor
		_aim(player, Vector3(1.1, 1.65, 2.0), matteo.global_position + Vector3(0, 1.30, 0), 64)
		await _settle()
		if not _interact_at(player, matteo.interactable):
			return
		await create_timer(0.55).timeout
		await _save("review/chapel_father_matteo.png")
		return
	await _shot(player, "01_chapel_entry_nave.png", Vector3(0, 1.67, -5.16), Vector3(0.15, 2.43, 4.45), 76)
	await _shot(player, "02_chapel_altar_candles.png", Vector3(-0.12, 1.83, 2.45), Vector3(0, 1.33, 5.45), 76)
	await _shot(player, "03_chapel_bell_rope.png", Vector3(-1.32, 1.76, -3.55), Vector3(-1.40, 2.16, -6.05), 82)
	_aim(player, Vector3(-1.32, 1.76, -3.86), Vector3(-2.64, 1.42, -5.32), 82)
	await _settle()
	if not _interact_at(player, chapel.get_node("ChapelBellRope")):
		return
	await create_timer(0.28).timeout
	_check(chapel.get_node("ChapelBell").playing, "Spatial bell plays after a real E input")
	await create_timer(0.43).timeout
	chapel.get_node("DawnWalkThoughts").clear_thought()
	_aim(player, Vector3(-1.10, 1.71, 3.37), Vector3(-1.40, 1.18, 4.38), 75)
	await _settle()
	if not _interact_at(player, chapel.get_node("ParishLedger1885")):
		return
	await create_timer(0.46).timeout
	await _save("04_chapel_ledger_doc.png")
	var viewer := chapel.get_node("DocumentViewer") as DocumentViewer
	viewer.close_document()
	await _settle()
	_aim(player, Vector3(-1.80, 1.60, 3.45), Vector3(-2.02, 1.08, 4.30), 75)
	await _settle()
	if not _interact_at(player, chapel.get_node("MatteoNote")):
		return
	await _settle()
	_check(viewer.is_open() and viewer.get_current_doc_id() == "read_matteo_note", "Matteo's note opens with E")
	viewer.close_document()
	await _settle()
	_aim(player, Vector3(1.16, 1.58, 3.28), Vector3(1.83, 1.18, 4.37), 72)
	await _settle()
	if not _interact_at(player, chapel.get_node("VotiveStand")):
		return
	await create_timer(0.5).timeout
	await _save("05_chapel_candle_lit.png")
	_aim(player, Vector3(0, 1.64, -4.78), Vector3(0, 1.40, -6.12), 75)
	await _settle()
	if not _interact_at(player, chapel.get_node("ChapelExit")):
		return
	await scene_changed
	await _settle()
	await _wait_for_transition()
	var returned := _world() as BlackCreekExteriorController
	for i in 10:
		await physics_frame
	_check(returned.player.is_on_floor() and returned.player.position.distance_to(Vector3(-46, 0.62, 33.4)) < 0.12,
		"Windowed return stands on the porch")
	player = _prepare(returned)
	_hush_town(returned)
	await _shot(player, "06_chapel_return_porch.png", Vector3(-46, 2.18, 33.4), Vector3(-46, 1.8, 23), 75)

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
