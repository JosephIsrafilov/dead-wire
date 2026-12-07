extends SceneTree

const SCENE := preload("res://scenes/town/interiors/copper_mule_saloon.tscn")
const SHOTS := [
	["01_entry", Vector3(0, 1.63, -5.48), Vector3(0.06, 1.03, 1.1), 70.0],
	["02_silver_spur", Vector3(3.21, 1.64, 3.28), Vector3(4.18, 1.52, 3.75), 46.0],
	["03_chuck", Vector3(-3.55, 1.57, 0.19), Vector3(-3.57, 1.01, -0.84), 47.0],
]
var _folder: String
var _good := true

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(2)
		return
	var before := "--before" in OS.get_cmdline_user_args()
	var english := "--en" in OS.get_cmdline_user_args()
	_folder = "res://.dream-loop/stage_b/" + ("before" if before else ("after_en" if english else "after"))
	if before and FileAccess.file_exists(_folder.path_join("01_entry.png")):
		push_error("Original baseline already captured; refusing to overwrite it.")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(_folder)
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1920, 1080)
	GameLocale.lock_language_for_test("en" if english else "ru")
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
	campaign.wallet_cents = 150
	(root.get_node("WorldState") as WorldStateStore).set_fact(&"freight_held_correctly", true)
	var room := SCENE.instantiate() as Node3D
	root.add_child(room)
	for frame in 8:
		await process_frame
	(room.get_node("PSXPresentationHost") as PSXPresentationHost).apply_presentation_mode(1)
	var player := room.get_node("Player") as PlayerController
	player.set_process(false)
	player.set_physics_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if before else Input.MOUSE_MODE_CAPTURED
	var hall := room.get_node("SaloonHallProps")
	var games := hall.get_node_or_null("SaloonWagerGames")
	if not before:
		var seed_picker := RandomNumberGenerator.new()
		for candidate in 40:
			seed_picker.seed = candidate
			if seed_picker.randi_range(0, 5) == 4:
				games.rng.seed = candidate
				break
	var sound := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, sound)
	sound.set_recording_active(true)
	for shot in SHOTS:
		player.camera.global_position = shot[1]
		player.camera.look_at(shot[2])
		player.camera.fov = shot[3]
		player.camera.reset_physics_interpolation()
		if before or shot[0] == "01_entry":
			await _shot(shot[0])
			if not before:
				await create_timer(4.5).timeout
				var live := room.get_node("SaloonLivelyHall")
				_assert(hall._music.get_playback_position() > 0.1 and live._bed.get_playback_position() > 0.1,
					"Waltz and live bed advance from the threshold")
			continue
		var path := "SilverSpur/Interactable" if shot[0] == "02_silver_spur" else "ChuckALuck/Bet2"
		var target := hall.get_node(path) as Interactable
		if shot[0] == "03_chuck":
			var selector := RandomNumberGenerator.new()
			for candidate in 40:
				selector.seed = candidate
				var faces := PackedInt32Array([selector.randi_range(1, 6), selector.randi_range(1, 6),
					selector.randi_range(1, 6)])
				if faces.count(2) == 2:
					games.rng.seed = candidate
					break
		player.camera.look_at(target.global_position)
		await _use(player, target)
		await create_timer(2.85 if shot[0] == "02_silver_spur" else 1.88).timeout
		var expected_wallet := 165 if shot[0] == "02_silver_spur" else 175
		if campaign.wallet_cents != expected_wallet:
			push_error("Unexpected purse after the real wager: %d != %d" % [campaign.wallet_cents, expected_wallet])
			_good = false
		player.camera.look_at(shot[2])
		player.camera.reset_physics_interpolation()
		await _shot(shot[0])
	if not before:
		var lively := room.get_node("SaloonLivelyHall")
		var hank := lively.get_node("HallHank") as TownNpcActor
		player.camera.global_position = Vector3(2.07, 1.56, 1.30)
		player.camera.fov = 52.0
		await _use(player, hank.interactable)
		await _shot("05_hank")
		room.get_node("LivingCinemaDirector").end_dialogue(true)
	var faro := room.get_node("FaroTableController") as FaroTableController
	player.set_process(true)
	faro.open_table()
	await create_timer(0.8, true).timeout
	await _shot("04_faro")
	if not before:
		var live := room.get_node("SaloonLivelyHall")
		_assert(faro.engine.mode == FaroGameEngine.MODE_SHORT_SHOE and hall._music.stream_paused
			and live._bed.volume_db <= -39.0, "Faro starts with cash and ducks both hall stems")
	sound.set_recording_active(false)
	var tape := sound.get_recording()
	if tape != null:
		tape.save_to_wav(_folder.path_join("hall_mix.wav"))
	room.queue_free()
	for frame in 5:
		await process_frame
	quit(int(not _good))

func _assert(ok: bool, label: String) -> void:
	print("%s: %s" % ["PASS" if ok else "FAIL", label])
	_good = _good and ok

func _use(player: PlayerController, target: Interactable) -> void:
	player.camera.look_at(target.global_position)
	player.camera.reset_physics_interpolation()
	await physics_frame
	await physics_frame
	await process_frame
	var ic := player.get_node("InteractionController") as InteractionController
	ic._update_target(true)
	ic._update_prompt_ui(true)
	if ic.current_target != target:
		push_error("Standing ray did not reach %s; got %s" % [target.get_path(), ic.current_target.get_path() if ic.current_target != null else "none"])
		_good = false
		return
	var event := InputEventKey.new()
	event.physical_keycode = KEY_E
	event.pressed = true
	player.get_viewport().push_input(event)
	event = event.duplicate() as InputEventKey
	event.pressed = false
	player.get_viewport().push_input(event)
	print("RAY + E: %s" % target.get_path())

func _shot(id: String) -> void:
	for frame in 20:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var ok := image.get_size() == Vector2i(1920, 1080) and image.save_png(_folder.path_join(id + ".png")) == OK
	_good = _good and ok
	print("%s: %s %s" % ["SHOT" if ok else "FAIL", id, image.get_size()])
