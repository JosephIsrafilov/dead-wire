extends SceneTree
## Windowed 1920x1080 capture for Phase 1 v2 (CC0 Humanoid NPCs + BoneAttachment3D props).

const EXTERIOR_SCENE := preload("res://scenes/town/black_creek_exterior.tscn")
const SALOON_SCENE := preload("res://scenes/town/interiors/copper_mule_saloon.tscn")
const OUTPUT_DIR := "res://.dream-loop/polish_p1_v2/after"

var _failed_capture := false

const EXTERIOR_SHOTS := [
	["01_amos_well_wide", Vector3(4.95, 1.48, 20.65), Vector3(6.65, 1.18, 18.20)],
	["12_flint_feet", Vector3(14.25, 0.62, 23.52), Vector3(15.27, 0.15, 24.42)],
	["02_flint_wagon_wide", Vector3(12.20, 1.58, 22.10), Vector3(14.85, 1.32, 24.85)],
	["03_boone_boardwalk_wide", Vector3(23.55, 1.62, 16.55), Vector3(24.80, 1.25, 13.65)],
	["04_clara_porch_open_bay", Vector3(31.35, 1.86, 32.55), Vector3(31.85, 1.14, 35.35)],
	["05_clara_porch_entry_view", Vector3(29.70, 1.66, 35.25), Vector3(31.85, 1.12, 35.35)],
	["07_amos_closeup", Vector3(6.30, 1.45, 19.55), Vector3(6.65, 1.20, 18.20)],
	["08_flint_closeup", Vector3(14.35, 1.55, 23.35), Vector3(15.27, 1.38, 24.42)],
	["09_boone_holster_closeup", Vector3(24.05, 1.77, 15.00), Vector3(24.80, 1.48, 13.65)],
	["10_clara_rocker_closeup", Vector3(30.10, 1.66, 35.25), Vector3(31.85, 1.20, 35.35)],
]
const SALOON_SHOTS := [
	["06_ruby_saloon_wide", Vector3(-0.35, 1.56, -0.55), Vector3(-2.35, 1.25, 1.56)],
	["11_ruby_closeup", Vector3(-1.05, 1.48, 0.48), Vector3(-2.15, 1.25, 1.56)],
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("polish_p1_v2_capture requires a real window.")
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	var output_dir := OUTPUT_DIR
	if args.size() == 2 and args[0] == "--output":
		output_dir = args[1]
	var motion_dir := output_dir.path_join("motion")
	if DirAccess.make_dir_recursive_absolute(motion_dir) != OK:
		printerr("Could not create capture directory: " + motion_dir)
		quit(1)
		return
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1920, 1080)
	GameLocale.lock_language_for_test("ru")
	var campaign := root.get_node_or_null("CampaignState") as CampaignStateStore
	if campaign != null:
		campaign.reset_for_new_game()
		campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
		campaign.pending_spawn_point = &"boarding_house_porch"

	var scene := await _open_scene(EXTERIOR_SCENE)
	var cam := _prep_scene(scene)
	var cast := scene.get_node("BlackCreekTownCast") as BlackCreekTownCast
	for shot in EXTERIOR_SHOTS:
		await _snap(cam, output_dir, shot)

	# Deterministic motion captures across react_tell & talk_nod + Flint's feet
	var amos := cast.get_actor(&"old_amos")
	await _snap_pose(cam, motion_dir, "amos_bite_1_idle", EXTERIOR_SHOTS[6], amos, &"idle_prop", 0.5)
	await _snap_pose(cam, motion_dir, "amos_bite_2_raise", EXTERIOR_SHOTS[6], amos, &"react_tell", 0.45)
	await _snap_pose(cam, motion_dir, "amos_bite_3_bite", EXTERIOR_SHOTS[6], amos, &"react_tell", 0.72)
	await _snap_pose(cam, motion_dir, "amos_bite_4_talk", EXTERIOR_SHOTS[6], amos, &"talk_nod", 0.80)

	var flint := cast.get_actor(&"barnaby_flint")
	await _snap_pose(cam, motion_dir, "flint_1_idle", EXTERIOR_SHOTS[7], flint, &"idle_prop", 0.4)
	await _snap_pose(cam, motion_dir, "flint_2_talk", EXTERIOR_SHOTS[7], flint, &"talk_nod", 0.8)
	await _snap_pose(cam, motion_dir, "flint_3_react", EXTERIOR_SHOTS[7], flint, &"react_tell", 0.75)
	await _snap_pose(cam, motion_dir, "flint_feet_talk", EXTERIOR_SHOTS[1], flint, &"talk_nod", 1.1)
	await _snap_pose(cam, motion_dir, "flint_feet_react", EXTERIOR_SHOTS[1], flint, &"react_tell", 0.8)

	var boone := cast.get_actor(&"sheriff_boone")
	await _snap_pose(cam, motion_dir, "boone_1_idle", EXTERIOR_SHOTS[8], boone, &"idle_prop", 0.5)
	await _snap_pose(cam, motion_dir, "boone_2_holster", EXTERIOR_SHOTS[8], boone, &"react_tell", 0.75)
	await _snap_pose(cam, motion_dir, "boone_3_talk", EXTERIOR_SHOTS[8], boone, &"talk_nod", 0.9)
	await _close_scene(scene)

	if campaign != null:
		campaign.reset_for_new_game()
		campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
	scene = await _open_scene(SALOON_SCENE)
	cam = _prep_scene(scene)
	var ruby := scene.get_node("RubyDelacroix") as TownNpcActor
	for shot in SALOON_SHOTS:
		await _snap(cam, output_dir, shot)
	await _snap_pose(cam, motion_dir, "ruby_1_idle", SALOON_SHOTS[1], ruby, &"idle_prop", 0.5)
	await _snap_pose(cam, motion_dir, "ruby_2_talk", SALOON_SHOTS[1], ruby, &"talk_nod", 0.8)
	await _snap_pose(cam, motion_dir, "ruby_3_react", SALOON_SHOTS[1], ruby, &"react_tell", 0.75)
	await _close_scene(scene)

	if campaign != null:
		campaign.reset_for_new_game()
	GameLocale.clear_test_override()
	if not _failed_capture:
		print("CAPTURE_DONE")
	quit(1 if _failed_capture else 0)


func _open_scene(packed: PackedScene) -> Node3D:
	var scene := packed.instantiate() as Node3D
	root.add_child(scene)
	for _i in 12:
		await process_frame
	return scene


func _prep_scene(scene: Node3D) -> Camera3D:
	var player := scene.get_node("Player") as PlayerController
	player.set_process(false)
	player.set_physics_process(false)
	player.set_process_input(false)
	player.set_process_unhandled_input(false)
	var interaction := player.get_node_or_null("InteractionController")
	if interaction != null:
		interaction.set_process(false)
	for child in scene.get_children():
		if child is PauseMenu:
			if "pause_menu" in scene:
				scene.set("pause_menu", null)
			if "_pause_menu" in scene:
				scene.set("_pause_menu", null)
			child.free()
	var fade := scene.get_node_or_null("TransitionLayer/FadeRect") as Control
	if fade != null:
		fade.visible = false
	var thoughts := scene.get_node_or_null("DawnWalkThoughts")
	if thoughts != null and thoughts.has_method("clear_thought"):
		thoughts.call("clear_thought")
		thoughts.hide()
	var fx := scene.get_node_or_null("SaloonIntoxicationFx") as SaloonIntoxicationFx
	if fx != null:
		fx.set_capture_mode()
	paused = false
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	var presentation := scene.get_node_or_null("PSXPresentationHost") as PSXPresentationHost
	if presentation != null:
		presentation.apply_presentation_mode(1)
	var cam := player.get_node("Head/Camera3D") as Camera3D
	cam.fov = 65.0
	cam.make_current()
	return cam


func _snap(cam: Camera3D, out_dir: String, shot: Array) -> void:
	cam.global_position = shot[1]
	cam.look_at(shot[2], Vector3.UP)
	cam.reset_physics_interpolation()
	cam.make_current()
	for _i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	_save_frame(out_dir.path_join(shot[0] + ".png"))


func _snap_pose(cam: Camera3D, out_dir: String, tag: String, shot: Array,
		actor: TownNpcActor, clip: StringName, seek_time: float) -> void:
	var ap := actor.animation_player
	ap.play(clip, 0.0)
	ap.seek(seek_time, true)
	ap.speed_scale = 0.0
	cam.global_position = shot[1]
	cam.look_at(shot[2], Vector3.UP)
	cam.reset_physics_interpolation()
	cam.make_current()
	for _i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	_save_frame(out_dir.path_join(tag + ".png"))
	ap.speed_scale = 1.0


func _save_frame(path: String) -> void:
	var frame := root.get_texture().get_image()
	if frame.get_size() != Vector2i(1920, 1080) or frame.save_png(path) != OK:
		_failed_capture = true
		printerr("Could not save a 1920x1080 PNG: " + path)
		return
	print("SHOT ", path)


func _close_scene(scene: Node3D) -> void:
	if not is_instance_valid(scene):
		return
	var parent := scene.get_parent()
	var host := parent.get_parent() if parent != null else null
	if host is SubViewportContainer:
		host.queue_free()
	else:
		scene.queue_free()
	for _i in 6:
		await process_frame
