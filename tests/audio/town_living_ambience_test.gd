extends SceneTree

var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene := load("res://scenes/town/black_creek_exterior.tscn").instantiate() as Node3D
	root.add_child(scene)
	await process_frame
	var living := scene.find_child("TownLivingAmbience", true, false) as TownLivingAmbience
	_check(living != null, "Production street mounts one incidental manager")
	if living == null:
		quit(1)
		return
	var birds: Array[Vector3] = []
	for id in living.sources:
		var source := living.sources[id]
		if String(id).begins_with("Bird"):
			birds.append(source.global_position)
		_check(source.stream != null and source.bus == &"Ambience", "%s is real positional audio" % id)
	var unique := true
	for i in birds.size():
		for j in range(i + 1, birds.size()):
			unique = unique and birds[i].distance_to(birds[j]) > 5.0
	_check(birds.size() == 4 and unique, "Four different locations answer across the town")
	living.apply_preset(&"DAY_CLEAR", true)
	_check(living.choices().has(&"Bell") and living.choices().has(&"Glass") and living.choices().has(&"Bottle"),
		"Day includes the Angelus and porch details")
	living.advance(16.0)
	if living.sources.has(&"Bell"):
		_check(living._last == &"Bell" and not living.choices().has(&"Bell"), "Only one scheduled bell toll")
	living.apply_preset(&"DAWN")
	_check(living.choices().size() == 5 and not living.choices().has(&"Glass"), "Dawn has only rare birds and wire")
	living.apply_preset(&"DUSK")
	_check(living.choices() == [&"Wire", &"Boardwalk", &"Bell"], "Dusk keeps a single Angelus but no birds or porch traffic")
	living.advance(16.0)
	_check(living.choices() == [&"Wire", &"Boardwalk"], "Dusk has no second toll")
	living.apply_preset(&"NIGHT_APPROACH")
	_check(living.choices() == [&"Wire", &"Boardwalk"], "Approach has the same quiet night palette")
	living._remaining = 0.0
	living._occupied = 0.0
	living.advance(0.01)
	var last := living._last
	_check(living._occupied > 0.0 and living._remaining >= 13.0, "A shot holds a slot for its real duration")
	living._remaining = 0.0
	living.advance(0.01)
	_check(living._last == last, "A due shot cannot overlap the existing one")
	var shot := living.sources[last]
	var shot_gain := living._wire_gain if last == &"Wire" else shot.volume_db
	_check(shot.pitch_scale >= 0.90 and shot.pitch_scale <= 1.10
		and absf(shot_gain - living._gains[last]) <= 3.0, "Shot variation stays in the authored ranges")
	scene.queue_free()
	await process_frame
	quit(int(failures != 0))

func _check(ok: bool, message: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + message)
	failures += int(not ok)
