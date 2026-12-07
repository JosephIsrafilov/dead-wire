extends SceneTree

const TownContract := preload("res://tests/town/phase3_black_creek_layout_test.gd")
const Mode := GameSettings.DisplayMode
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	_check_display()
	IntroCard.spare_next_card = true
	var office := preload("res://scenes/office/m1_office.tscn").instantiate() as M1OfficeController
	root.add_child(office)
	await process_frame
	await process_frame
	if DisplayServer.get_name() != "headless":
		office.get_node("IntroCard").skip_immediately()
		office.get_node("ShiftArrival").skip_immediately()
		office.get_node("HankPrologueBriefing")._finish()
	for resolution in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = resolution
		for mode in ReadabilityPolicy.Mode.values():
			office.apply_presentation_mode(mode)
			await process_frame
			_check_frame(office, resolution, mode)
			if DisplayServer.get_name() != "headless":
				_check_standing_look(office.player, resolution, mode)
	_check_layers(office)
	office.get_viewport().get_parent().queue_free()
	await process_frame
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	campaign.reset_for_new_game()
	campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
	var town := preload("res://scenes/town/black_creek_exterior.tscn").instantiate() as BlackCreekExteriorController
	root.add_child(town)
	await process_frame
	TownContract.check_wind(town.builder, check)
	_check_layers(town)
	if DisplayServer.get_name() != "headless":
		var host := town.get_node("PSXPresentationHost") as PSXPresentationHost
		host.apply_presentation_mode(ReadabilityPolicy.Mode.READABLE)
		_check_frame(town, root.size, ReadabilityPolicy.Mode.READABLE)
		town.get_viewport().get_parent().queue_free()
	else:
		town.queue_free()
	await process_frame
	quit(int(failures != 0))

func _check_display() -> void:
	check(ProjectSettings.get_setting("application/config/name") == "FORM 19", "Project identity is FORM 19")
	check(GameSettings.is_forced_windowed() and not GameSettings.default_fullscreen(), "Suite launch stays windowed")
	check(GameSettings.window_mode_for(Mode.WINDOWED) == DisplayServer.WINDOW_MODE_WINDOWED, "Windowed mapping")
	check(GameSettings.window_mode_for(Mode.BORDERLESS) == DisplayServer.WINDOW_MODE_FULLSCREEN, "Borderless mapping")
	check(GameSettings.window_mode_for(Mode.EXCLUSIVE) == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN,
		"Exclusive mapping")
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_ENTER
	check(not SceneTransitionManager.is_display_shortcut(key), "Plain Enter remains game input")
	key.alt_pressed = true
	check(SceneTransitionManager.is_display_shortcut(key), "Alt+Enter is a display shortcut")
	key.alt_pressed = false
	key.keycode = KEY_F11
	check(SceneTransitionManager.is_display_shortcut(key), "F11 is a display shortcut")
	key.echo = true
	check(not SceneTransitionManager.is_display_shortcut(key), "Holding F11 cannot toggle repeatedly")
	var path := "user://phase35_display_test.cfg"
	var legacy := ConfigFile.new()
	legacy.set_value(GameSettings.SECTION, "fullscreen", false)
	legacy.save(path)
	check(GameSettings.load_settings(path).display_mode == Mode.WINDOWED, "Legacy windowed setting loads")
	legacy.set_value(GameSettings.SECTION, "fullscreen", true)
	legacy.save(path)
	check(GameSettings.load_settings(path).display_mode == Mode.EXCLUSIVE, "Legacy fullscreen setting loads")
	var saved := GameSettings.new()
	saved.display_mode = Mode.BORDERLESS
	saved.save(path)
	var restored := GameSettings.load_settings(path)
	check(restored.fullscreen and restored.display_mode == Mode.BORDERLESS, "Display mode survives save and reload")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _check_frame(scene: Node, resolution: Vector2i, mode: int) -> void:
	var frame := scene.get_viewport() as SubViewport
	check(frame != null, "Scene uses its original OfficeFrame")
	if frame == null:
		return
	var lines: float = [270.0, 540.0, float(resolution.y)][mode]
	var profile := ReadabilityPolicy.profile(resolution.y, mode)
	check(frame.size == resolution and frame.size_2d_override == Vector2i(1280, 720)
		and frame.size_2d_override_stretch, "Output %s has a native canvas in mode %d" % [resolution, mode])
	var expected_aa := Viewport.SCREEN_SPACE_AA_FXAA if bool(profile.fxaa) else Viewport.SCREEN_SPACE_AA_DISABLED
	check(frame.scaling_3d_mode == int(profile.scaling_mode) and frame.screen_space_aa == expected_aa
		and is_equal_approx(frame.scaling_3d_scale, lines / resolution.y), "Only 3D targets %.0fp" % lines)
	var grade := scene.find_child("PSXDither", true, false) as CanvasLayer
	var rect := grade.get_node("Grade") as ColorRect
	check(rect.visible == (mode != ReadabilityPolicy.Mode.CLEAN) and is_equal_approx(
		float(rect.material.get_shader_parameter("pixel_size")), profile.pixel_size), "Grade tracks the world, not UI")

func _check_standing_look(player: PlayerController, resolution: Vector2i, mode: int) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(root.size) * 0.5
	motion.relative = Vector2(90.0, 30.0)
	motion.screen_relative = motion.relative
	var yaw_before := player.rotation.y
	var pitch_before := player.head.rotation.x
	Input.parse_input_event(motion)
	Input.flush_buffered_events()
	var yaw := wrapf(player.rotation.y - yaw_before, -PI, PI)
	var pitch := player.head.rotation.x - pitch_before
	var expected_pitch := motion.screen_relative.y * player.mouse_sensitivity * (1 if player.invert_y else -1)
	check(is_equal_approx(yaw, -90.0 * player.mouse_sensitivity) and is_equal_approx(pitch, expected_pitch),
		"Standing mouse look uses screen pixels at %s in mode %d (yaw %.3f, pitch %.3f)" % [resolution, mode, yaw, pitch])
	motion.relative = -motion.relative
	motion.screen_relative = -motion.screen_relative
	Input.parse_input_event(motion)
	Input.flush_buffered_events()

func _check_layers(scene: Node) -> void:
	var grade_count := 0
	var bad_layers: Array[String] = []
	for layer: CanvasLayer in scene.find_children("*", "CanvasLayer", true, false):
		if layer.name == &"PSXDither" and layer.layer == 1:
			grade_count += 1
		elif layer.layer < 2:
			bad_layers.append(str(layer.name))
	check(grade_count == 1 and bad_layers.is_empty(), "%s: grade under all UI: %s" % [scene.name, bad_layers])

func check(ok: bool, description: String) -> void:
	print(("  PASS: " if ok else "  FAIL: ") + description)
	failures += int(not ok)
