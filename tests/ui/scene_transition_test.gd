extends SceneTree

var _failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var cfg := ConfigFile.new()
	_check(cfg.load("res://project.godot") == OK, "project.godot loads cleanly")
	_check(str(cfg.get_value("autoload", "SceneTransition", "")).ends_with("scene_transition.gd"),
		"SceneTransition autoload is registered in project.godot")
	var splash_path := str(cfg.get_value("application", "boot_splash/image", ""))
	_check(not splash_path.is_empty() and ResourceLoader.exists(splash_path),
		"Configured boot splash image exists: " + splash_path)
	var clear_col: Variant = cfg.get_value("rendering", "environment/defaults/default_clear_color", Color.GRAY)
	_check(clear_col is Color and (clear_col as Color).r < 0.1 and (clear_col as Color).g < 0.1 and (clear_col as Color).b < 0.1,
		"Default clear color is dark charcoal rather than grey")

	var mgr := root.get_node_or_null("SceneTransition") as SceneTransitionManager
	if mgr == null:
		mgr = SceneTransitionManager.new()
		mgr.name = "SceneTransition"
		root.add_child(mgr)
	await process_frame
	_check(not mgr.visible and mgr.layer == 120, "SceneTransitionManager mounts hidden at top overlay layer")
	var film_node := mgr.get_node_or_null("Root/VintageFilmOverlay") as ColorRect
	_check(film_node != null and film_node.material is ShaderMaterial and film_node.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"SceneTransitionManager mounts 1890s vintage film overlay above register animation")
	var art := mgr.get_node("Root/RegisterArt") as Control
	_check(SceneTransitionManager.GALLOP.get_size() == Vector2(1152, 52)
		and SceneTransitionManager.GALLOP_FRAMES == 12 and SceneTransitionManager.GALLOP_FPS == 14.0,
		"Muybridge strip has twelve complete frames and runs at 14 fps")
	_check(SceneTransitionManager.gallop_frame(10.5 / 14.0) == 10
		and SceneTransitionManager.gallop_frame(11.5 / 14.0) == 0
		and SceneTransitionManager.gallop_frame(21.5 / 14.0) == 10,
		"The eleven movement poses loop without the stationary archival frame")
	_check(art.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST and art.get_index() < film_node.get_index(),
		"Gallop uses nearest sampling below the film overlay")

	for locale in ["ru", "en"]:
		GameLocale.lock_language_for_test(locale)
		for path in [
			"res://scenes/office/m1_office.tscn",
			"res://scenes/town/interiors/copper_mule_saloon.tscn",
			"res://scenes/town/interiors/boarding_house_room.tscn",
			"res://scenes/town/black_creek_exterior.tscn",
			"res://scenes/ui/main_menu.tscn",
		]:
			mgr.preview_for_capture(path, 0.55, 1.2)
			_check(not mgr._title_label.text.is_empty() and not mgr._status_label.text.is_empty(),
				"Loading screen renders destination & status in %s for %s" % [locale, path.get_file()])

	mgr.visible = false
	mgr._is_transitioning = true
	_check(not mgr.transition_to("res://scenes/ui/main_menu.tscn"),
		"Re-entrant transitions are rejected while one is active")
	mgr._is_transitioning = false
	_check(SceneTransitionManager.go(self, "res://scenes/ui/main_menu.tscn"),
		"Headless SceneTransitionManager.go switches scene immediately")
	await process_frame
	_check(current_scene is MainMenu, "Scene switched cleanly to MainMenu")
	if current_scene != null:
		current_scene.queue_free()
	await _check_dawn_stamp(mgr)
	GameLocale.clear_test_override()
	await process_frame
	quit(int(_failures > 0))

func _check_dawn_stamp(mgr: SceneTransitionManager) -> void:
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	campaign.reset_for_new_game()
	campaign.phase = CampaignStateStore.PHASE_DAWN_WALK
	var wrapper := SubViewportContainer.new()
	var frame := SubViewport.new()
	frame.size_2d_override = Vector2i(1280, 720)
	frame.size_2d_override_stretch = true
	var town := Node3D.new()
	town.name = "BlackCreekExterior"
	root.add_child(wrapper)
	wrapper.add_child(frame)
	frame.add_child(town)
	current_scene = wrapper
	mgr._show_watch_stamp("res://scenes/town/black_creek_exterior.tscn")
	var card: TelegramFlashCard
	for child in town.get_children():
		if child is TelegramFlashCard:
			card = child
			break
	_check(card != null and card.get_viewport() == frame, "Dawn stamp mounts inside the town's logical canvas")
	if card != null:
		card.set_process(false)
		card.request_card("РУ", "EN", 0.1, &"CHARCOAL", false)
		card.advance(2.0)
		_check(not card.is_queued_for_deletion() and card.queued_count() == 1, "Transient stamp drains its queue")
		card.advance(2.0)
		await process_frame
		_check(not is_instance_valid(card), "Transient stamp frees itself after the last fade")
	wrapper.queue_free()
	await process_frame

func _check(ok: bool, desc: String) -> void:
	_failures += int(not ok)
	print("  %s: %s" % ["PASS" if ok else "FAIL", desc])
