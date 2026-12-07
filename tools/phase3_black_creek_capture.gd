extends SceneTree
const SHOTS := [
	["01_aerial_north", Vector3(29,39,-23),Vector3(-4,1,22)],
	["02_aerial_south", Vector3(-9,40,63),Vector3(3,1,14)],
	["03_main_street_eye", Vector3(-23,1.71,20.1),Vector3(15,2.4,22)],
	["04_east_bridge_residential", Vector3(33.5,2.09,21.5),Vector3(46,2.7,22)],
	["05_west_chapel_rise", Vector3(-35,1.71,21.5),Vector3(-35,3.4,35)],
	["06_depot_sightline", Vector3(-1.5,2,28.2),Vector3(0,2.6,-9.5)],
]
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(2)
		return
	root.size = Vector2i(1920,1080)
	var dir := "res://.dream-loop/phase3_black_creek/" + ("before" if "--before" in OS.get_cmdline_user_args() else "after")
	DirAccess.make_dir_recursive_absolute(dir)
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	campaign.reset_for_new_game()
	campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
	var town := (load("res://scenes/town/black_creek_exterior.tscn") as PackedScene).instantiate() as BlackCreekExteriorController
	root.add_child(town)
	for i in 12:
		await process_frame
	town.fade_rect.hide()
	town.thoughts.hide()
	town.player.set_process(false)
	town.player.set_physics_process(false)
	var cam := town.player.camera
	for shot in SHOTS:
		cam.global_position = shot[1]
		cam.look_at(shot[2])
		cam.reset_physics_interpolation()
		for i in 10:
			await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		if image.get_size() != Vector2i(1920,1080) or image.save_png(dir.path_join(shot[0] + ".png")) != OK:
			quit(1)
			return
		print("SHOT ", shot[0])
	quit()
