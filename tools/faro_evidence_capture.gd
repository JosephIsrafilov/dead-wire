extends SceneTree
## Windowed 1920×1080 checkpoints for the Copper Mule and the live Faro controls.

const SALOON := preload("res://scenes/town/interiors/copper_mule_saloon.tscn")
const OUT_DIR := "res://.dream-loop/polish_p2/after"
const HALL_CAMERA := Vector3(0.6, 1.56, -4.1)
const HALL_TARGET := Vector3(0.5, 1.38, 4.4)
const TABLE_CAMERA := Vector3(-1.35, 1.56, 0.25)
const TABLE_TARGET := Vector3(-3.05, 1.05, 1.56)

var _output := OUT_DIR
var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Faro capture requires a real window.")
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "--output":
		_output = args[1]
	if DirAccess.make_dir_recursive_absolute(_output) != OK:
		quit(1)
		return
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1920, 1080)
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	var knowledge := root.get_node("KnowledgeState") as KnowledgeStateStore
	var world := root.get_node("WorldState") as WorldStateStore
	campaign.reset_for_new_game()
	knowledge.reset_for_new_game()
	world.reset_for_new_game()
	campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
	campaign.wallet_cents = 175
	GameLocale.lock_language_for_test("ru")
	var saloon := SALOON.instantiate() as Node3D
	root.add_child(saloon)
	await _settle()
	var cam := _prepare_camera(saloon)
	_place_camera(cam, HALL_CAMERA, HALL_TARGET)
	await _snap("00_saloon_hall")
	_place_camera(cam, TABLE_CAMERA, TABLE_TARGET)
	await _snap("01_saloon_faro_table_3d")

	var faro := saloon.get_node("FaroTableController") as FaroTableController
	faro.ui.instant_reveal = true
	faro.interactable.interact()
	await create_timer(0.45).timeout
	for language in ["ru", "en"]:
		GameLocale.lock_language_for_test(language)
		saloon.refresh_locale()
		if language == "en":
			faro.ui.tutorial_requested.emit()
		await _capture_tutorial(faro, language)
	if _failed:
		quit(1)
		return

	faro._start_deal(FaroGameEngine.MODE_SHORT_SHOE, 1890)
	faro.ui.bet_placed.emit(_pick_rank(faro.engine), 10, false)
	faro.ui.deal_requested.emit()
	faro.ui.bet_placed.emit(_pick_rank(faro.engine), 10, false)
	faro.ui.deal_requested.emit()
	var case_r := _pick_rank(faro.engine, -1, true)
	faro.ui.bet_placed.emit(case_r, 10, false)
	faro.ui.bet_placed.emit(case_r, 5, false)
	faro.ui.copper_toggled.emit(_pick_rank(faro.engine, case_r))
	for language in ["ru", "en"]:
		GameLocale.lock_language_for_test(language)
		saloon.refresh_locale()
		await _snap("02_faro_active_turn_" + language)
	faro.ui.instant_reveal = false
	faro.ui.deal_requested.emit()
	await _snap("04_dealing_bank_card", 9)
	await _snap("05_dealing_pair_landed", 33)
	faro.ui.instant_reveal = true
	for i in range(8):
		if not faro.engine.is_finale_ready():
			faro.ui.deal_requested.emit()
	await _snap("03_faro_finale_call_turn_en")
	faro.close_table()
	saloon.queue_free()
	await process_frame
	campaign.reset_for_new_game()
	knowledge.reset_for_new_game()
	world.reset_for_new_game()
	GameLocale.clear_test_override()
	quit(1 if _failed else 0)


func _capture_tutorial(faro: FaroTableController, language: String) -> void:
	if faro.engine.mode != FaroGameEngine.MODE_TUTORIAL:
		printerr("Tutorial did not open.")
		_failed = true
		return
	_click_rank(faro.ui, _pick_rank(faro.engine), MOUSE_BUTTON_LEFT)
	_press_space(faro.ui)
	await _snap("10_tutorial_win_" + language)
	_press_space(faro.ui)

	_click_rank(faro.ui, _pick_rank(faro.engine), MOUSE_BUTTON_RIGHT)
	await _snap("11_tutorial_copper_" + language)
	_press_space(faro.ui)
	await _snap("12_tutorial_refund_" + language)
	_press_space(faro.ui)

	await _snap("13_tutorial_case_" + language)
	var case_rank := int(faro.ui.get("_last_snapshot").get("tutorial_rank", 0))
	if case_rank == 0:
		_failed = true
		return
	_click_rank(faro.ui, case_rank, MOUSE_BUTTON_LEFT)
	_press_space(faro.ui)
	await _snap("14_tutorial_no_split_" + language)
	_press_space(faro.ui)

	var info := faro.engine.get_finale_info()
	if not bool(info.get("ready", false)):
		_failed = true
		return
	var order: Array = info["ranks"]
	var presented := order.duplicate()
	presented.sort()
	faro.ui._on_finale_pick(0, presented.find(order[0]))
	faro.ui._on_finale_pick(1, presented.find(order[1]))
	await _snap("15_tutorial_finale_" + language)
	_press_space(faro.ui)
	await _snap("16_tutorial_finished_" + language)
	_press_space(faro.ui)


func _prepare_camera(saloon: Node3D) -> Camera3D:
	var player := saloon.get_node("Player") as PlayerController
	player.set_process(false)
	player.set_physics_process(false)
	player.set_process_input(false)
	player.set_process_unhandled_input(false)
	player.get_node("InteractionController").set_process(false)
	for child in saloon.get_children():
		if child is PauseMenu:
			saloon.set("_pause_menu", null)
			child.free()
	var fade := saloon.get_node_or_null("TransitionLayer/FadeRect") as Control
	if fade != null:
		fade.visible = false
	var fx := saloon.get_node_or_null("SaloonIntoxicationFx") as SaloonIntoxicationFx
	if fx != null:
		fx.set_capture_mode()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	var pres := saloon.get_node_or_null("PSXPresentationHost") as PSXPresentationHost
	if pres != null:
		pres.apply_presentation_mode(1)
	return player.camera


func _place_camera(cam: Camera3D, face: Vector3, target: Vector3) -> void:
	cam.fov = 65.0
	cam.global_position = face
	cam.look_at(target, Vector3.UP)
	cam.reset_physics_interpolation()
	cam.make_current()


func _pick_rank(engine: FaroGameEngine, exclude := -1, prefer_case := false) -> int:
	if prefer_case:
		for rank in range(1, 14):
			if rank != exclude and engine.is_case_card(rank):
				return rank
	for rank in range(1, 14):
		if rank != exclude and not engine.is_dead_card(rank):
			return rank
	return 0


func _click_rank(ui: FaroTableUi, rank: int, button: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	ui._on_spot_gui_input(event, rank)


func _press_space(ui: FaroTableUi) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_SPACE
	event.pressed = true
	ui._input(event)


func _settle(frames := 12) -> void:
	for i in frames:
		await process_frame


func _snap(name: String, frames := 12) -> void:
	await _settle(frames)
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var path := _output.path_join(name + ".png")
	if frame.get_size() != Vector2i(1920, 1080) or frame.save_png(path) != OK:
		printerr("Failed to save a 1920×1080 image: ", path)
		_failed = true
		return
	print("FARO SHOT ", path)
