extends SceneTree

const OFFICE := preload("res://scenes/office/m1_office.tscn")
const SALOON := preload("res://scenes/town/interiors/copper_mule_saloon.tscn")
const OUT := "res://.dream-loop/phase4a_signalis/"
const POLISH_SHOTS := ["01b_office_stove_air_psx360", "03_office_peripheral_gaze_psx360",
	"03b_peripheral_gone_on_look", "05_saloon_air_godrays_psx360"]
var after := false
var polish := false
var saved := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless" or ("--before" in args) == ("--after" in args):
		printerr("Run windowed with exactly one of --before or --after")
		quit(2)
		return
	after = "--after" in args
	polish = after and "--polish" in args
	if not after and FileAccess.file_exists(OUT + "before/01_office_air_lamp_stove_psx360.png"):
		printerr("Refusing to replace BEFORE evidence")
		quit(2)
		return
	root.size = Vector2i(1920, 1080)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT + ("after" if after else "before")))
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	campaign.reset_for_new_game()
	campaign.day_index = 2
	var office := OFFICE.instantiate() as M1OfficeController
	root.add_child(office)
	await _frames(8)
	office.get_node("IntroCard").skip_immediately()
	office.get_node("ShiftArrival").skip_immediately()
	office.get_node("HankPrologueBriefing")._finish()
	office.apply_presentation_mode(1)
	office.get_node("LampLife").set_wick_immediate(1.0)
	var camera := office.player.camera
	office.player.set_process(false)
	office.player.set_physics_process(false)
	await _pose(camera, Vector3(0.27, 1.81, -0.13), Vector3(-0.31, 1.06, -0.30), 80.0)
	await _shot("01_office_air_lamp_stove_psx360")
	if after:
		await _pose(camera, Vector3(0.12, 1.43, 0.58), Vector3(1.96, 1.14, 1.53), 54.0)
		await _shot("01b_office_stove_air_psx360")
	var tension := office.get_node("TensionDirector") as TensionDirector
	tension.set_process(false)
	office.shift_director._station_display_hours = 27.5
	office.player.seated_station_mode = true
	await _pose(camera, Vector3(-1.42, 1.22, -0.88), Vector3(-1.46, 0.96, -1.87), 68.0)
	tension.menace = 0.88
	if after:
		for i in 120:
			tension._update_fov(1.0 / 60.0)
	await _shot("02_office_claustrophobia_menace_psx360")
	var eye := Vector3(2.35, 2.28, -0.45)
	var origin := Vector3(-0.7, 1.65, 0.63)
	var direction := origin.direction_to(eye).rotated(Vector3.UP, deg_to_rad(42.0))
	await _pose(camera, origin, origin + direction, 76.0)
	tension.menace = 0.85
	if after:
		var gaze := office.get_node("PeripheralGazeCue") as PeripheralGazeCue
		gaze.set_process(false)
		gaze.force_anchor_for_test(0)
		gaze.advance(0.25)
		if not gaze.is_cue_visible():
			printerr("Peripheral cue is not visible at the authored peripheral pose")
			quit(1)
			return
	await _shot("03_office_peripheral_gaze_psx360")
	if after:
		await _pose(camera, origin, eye, 76.0)
		var gaze := office.get_node("PeripheralGazeCue") as PeripheralGazeCue
		gaze.advance(0.0)
		gaze.advance(0.06)
		if gaze.is_cue_visible() or gaze.current_alpha != 0.0:
			printerr("Peripheral cue did not finish fading at the direct pose")
			quit(1)
			return
		await _shot("03b_peripheral_gone_on_look")
		var card := office.get_node("TelegramFlashCard")
		card.set_process(false)
		for language in ["ru", "en"]:
			GameLocale.lock_language_for_test(language)
			card.request_card("5 ЗНАКОВ НА ЛЕНТЕ.\n7 НА БУМАГЕ.", "5 MARKS ON THE TAPE.\n7 ON THE PAGE.", 0.60,
				&"CHARCOAL", false)
			card.advance(0.35)
			await _shot("04_flash_card_night1_ru" if language == "ru" else "04b_flash_card_night1_en")
			card.advance(2.0)
		GameLocale.clear_test_override()
		GameLocale.set_language(GameLocale.LANG_RU)
	office.apply_presentation_mode(2)
	await _pose(camera, Vector3(-1.42, 1.22, -0.88), Vector3(-1.46, 0.96, -1.87), 68.0)
	tension.menace = 0.88
	if after:
		for i in 120:
			tension._update_fov(1.0 / 60.0)
	await _shot("06_office_clean_mode")
	office.get_viewport().get_parent().queue_free()
	await _frames(5)
	var saloon := SALOON.instantiate() as Node3D
	root.add_child(saloon)
	await _frames(8)
	saloon.get_node("PSXPresentationHost").apply_presentation_mode(1)
	var saloon_player := saloon.get_node("Player") as PlayerController
	saloon_player.set_process(false)
	saloon_player.set_physics_process(false)
	await _pose(saloon_player.camera, Vector3(-3.85, 1.80, 0.70), Vector3(1.0, 1.45, 0.15), 83.0)
	await _shot("05_saloon_air_godrays_psx360")
	quit(int(saved != (POLISH_SHOTS.size() if polish else (9 if after else 5))))

func _pose(camera: Camera3D, at: Vector3, target: Vector3, fov: float) -> void:
	camera.global_position = at
	camera.look_at(target)
	camera.fov = fov
	camera.reset_physics_interpolation()
	await _frames(10)

func _frames(count: int) -> void:
	for i in count:
		await process_frame

func _shot(label: String) -> void:
	if polish and label not in POLISH_SHOTS:
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := OUT + ("after/" if after else "before/") + label + ".png"
	if image != null and image.get_size() == Vector2i(1920, 1080) and image.save_png(path) == OK:
		saved += 1
		print("Saved ", path)
	else:
		printerr("Missing 1920×1080 capture: ", path)
