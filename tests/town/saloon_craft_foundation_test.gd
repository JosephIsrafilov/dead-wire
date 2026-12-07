extends SceneTree

var _failed := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	(root.get_node("CampaignState") as CampaignStateStore).wallet_cents = 150
	var room := preload("res://scenes/town/interiors/copper_mule_saloon.tscn").instantiate()
	root.add_child(room)
	await process_frame
	var craft := room.get_node_or_null("SaloonHallProps")
	_check(craft != null, "Saloon mounts its working craft props")
	if craft == null:
		quit(1)
		return
	var player := room.get_node("Player") as PlayerController
	var wheel := craft.get_node("SilverSpur/Wheel") as Node3D
	var spinner := craft.get_node("SilverSpur/Interactable") as Interactable
	var chuck := craft.get_node("ChuckALuck/Interactable") as Interactable
	var number := craft.get_node("ChuckALuck/Bet2") as Interactable
	var music := craft.get_node("Symphonion/Interactable") as Interactable
	_check(craft.get_node_or_null("BigSix") != null, "Big Six hangs apart from the paper broadsides")
	_check(craft.find_children("*", "StaticBody3D", true, false).is_empty() and
		craft.find_children("*", "Light3D", true, false).is_empty(), "Furniture keeps its body and shadow budget")
	for target in [spinner, chuck, music, number]:
		var shape := target.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if shape == null:
			_check(false, "Missing craft interaction shape")
			continue
		var query := PhysicsShapeQueryParameters3D.new()
		query.transform = shape.global_transform
		query.shape = shape.shape
		query.collision_mask = 1
		await physics_frame
		_check(player.get_world_3d().direct_space_state.intersect_shape(query).is_empty(),
			"%s interaction volume clears the supporting solid" % target.get_parent().name)
	var russian := PackedStringArray()
	GameLocale.lock_language_for_test("ru")
	room.refresh_locale()
	for target in [spinner, chuck, music, number]:
		russian.append(target.get_prompt())
	_check(number.get_prompt().contains("2") and number.get_prompt().contains("5¢"),
		"Chuck-a-Luck names the selected number and nickel stake")
	var start := wheel.rotation.z
	spinner.interact()
	spinner.interact()
	_check(not spinner.is_actionable, "Spinner ignores a second pull while running")
	await create_timer(0.15).timeout
	_check(not is_equal_approx(start, wheel.rotation.z), "Spinner physically turns")
	await create_timer(3.4).timeout
	_check(spinner.is_actionable and not room.get_node("DawnWalkThoughts").get_current_text().is_empty(),
		"Spinner settles and reports its result")
	_check(not craft.music_enabled,
		"Symphonion waits unwound at the threshold so parlor music leads")
	music.interact()
	_check(craft.music_enabled and not craft.is_music_suspended(), "Winding the Symphonion starts its disc")
	var windowed := DisplayServer.get_name() != "headless"
	if windowed:
		await create_timer(0.45).timeout
		_check(craft._music.playing and craft._music.get_playback_position() > 0.08 and craft._music.bus == &"Ambience",
			"Windowed audio advances the recorded waltz on Ambience")
	var faro := room.get_node("FaroTableController") as FaroTableController
	faro.open_table()
	_check(faro.is_open() and craft.is_music_suspended(), "Open Faro pauses the waltz")
	if windowed:
		await create_timer(0.48).timeout
		_check(craft._music.stream_paused and craft._music.volume_db <= -63.0,
			"Windowed Faro fade pauses the actual stem")
	faro.close_table()
	var dialogue := room.get_node("LivingCinemaDirector") as LivingCinemaDirector
	var ruby := room.get_node("RubyDelacroix") as PSXNpcActor
	var graph := preload("res://data/dialogue/ruby_day1.tres")
	_check(dialogue.start_dialogue(ruby, graph, true) and craft.is_music_suspended(), "Dialogue pauses the waltz")
	dialogue.end_dialogue(true)
	_check(craft.music_enabled and not craft.is_music_suspended(), "Music resumes after dialogue and Faro")
	if windowed:
		await create_timer(0.33).timeout
		_check(craft._music.playing and not craft._music.stream_paused, "Windowed sound resumes after the modal")
	music.interact()
	_check(not craft.music_enabled, "Stopping the Symphonion switches it off")
	GameLocale.lock_language_for_test("en")
	room.refresh_locale()
	for i in russian.size():
		var target: Interactable = [spinner, chuck, music, number][i]
		_check(target.get_prompt() != russian[i], "Craft prompt localizes: %s" % target.get_parent().name)
	var barrier := room.find_child("DoorwayBarrier", true, false)
	_check(barrier != null and craft.batwings.size() == 2, "Both moving leaves keep the fixed doorway barrier")
	GameLocale.clear_test_override()
	room.queue_free()
	await process_frame
	quit(int(_failed > 0))

func _check(ok: bool, description: String) -> void:
	_failed += int(not ok)
	print("  %s: %s" % ["PASS" if ok else "FAIL", description])
