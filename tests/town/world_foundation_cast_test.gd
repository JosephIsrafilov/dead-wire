extends SceneTree

const MODELS := [["father_matteo", "matteo", "prime_count", "breviary"],
	["jed_mercer", "jed", "nervous_glance", "pad"], ["hank_miller", "hank", "lantern_check", "lantern"],
	["arthur_sterling", "sterling", "austere_tilt", "folio"]]
const ORIGINAL := "res://.dream-loop/goal_world_foundation/town_npc_library-before.res"
const PRE_CHAPEL := "res://.dream-loop/goal_overhaul/phase6_work/library-before.res"
const BANNED := ["нахер", "нахрен", "нахера", "сука", "бляд", "херн", "свалил", "по роже", "башка",
	"башки", "бакс", "впарива", "зажал"]
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var library := load("res://assets/animations/town_npc_library.res") as AnimationLibrary
	for entry in MODELS:
		var stem: String = entry[0]
		var prefix: String = entry[1]
		var manifest_path := "res://assets/models/npc/%s_manifest.json" % stem
		var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
		var roll: Dictionary = manifest.get("bone_roll", {})
		_check(roll.size() == 2 and is_zero_approx(roll.get("neck", 1.0)) and is_zero_approx(roll.get("head", 1.0)),
			stem + " zero neck and head roll")
		_check(manifest.bones.size() == 23 and manifest.triangles <= 1800 and absf(manifest.aabb_godot[1]) <= 0.003,
			stem + " 23 bones, polygon budget, grounded rest")
		var node := (load("res://assets/models/npc/%s.glb" % stem) as PackedScene).instantiate()
		var skeletons := node.find_children("*", "Skeleton3D", true, false)
		if _check(skeletons.size() == 1, stem + " one humanoid skeleton"):
			var sk := skeletons[0] as Skeleton3D
			var l := sk.find_bone("LeftUpperArm")
			var r := sk.find_bone("RightUpperArm")
			_check(l >= 0 and r >= 0 and sk.get_bone_global_rest(l).origin.distance_to(sk.get_bone_global_rest(r).origin)
				< 0.36, stem + " shoulder joints stay within 36 cm")
		node.free()
		var texture := load("res://assets/models/npc/%s_atlas_256.png" % stem) as Texture2D
		_check(texture.get_size() == Vector2(256,256), stem + " crisp atlas")
		_check(ResourceLoader.exists("res://assets/models/props/npc/prop_%s_%s.glb" % [prefix, entry[3]]),
			stem + " separate hand prop")
		for suffix in ["idle", "talk", entry[2]]:
			var key := StringName(prefix + "_" + suffix)
			if not _check(library.has_animation(key), String(key) + " exists"):
				continue
			var anim := library.get_animation(key)
			_check(is_equal_approx(anim.step, 1.0 / 30.0), String(key) + " 30 fps")
			var linear := true
			for i in anim.get_track_count():
				linear = linear and anim.track_get_interpolation_type(i) == Animation.INTERPOLATION_LINEAR
			_check(linear, String(key) + " LINEAR tracks")
	_check_sterling_entry_rules()
	await _check_scene_cast()
	var original := load(ORIGINAL) as AnimationLibrary if ResourceLoader.exists(ORIGINAL) else null
	if original != null:
		for key in original.get_animation_list():
			_check(library.has_animation(key) and _equivalent(library.get_animation(key), original.get_animation(key)),
				"Existing animation unchanged: %s" % key)
	if ResourceLoader.exists(PRE_CHAPEL):
		var pre_chapel := load(PRE_CHAPEL) as AnimationLibrary
		var matteo := [&"matteo_idle", &"matteo_talk", &"matteo_prime_count"]
		_check(library.get_animation_list() == pre_chapel.get_animation_list(), "Chapel keeps the installed clip catalogue")
		for key in pre_chapel.get_animation_list():
			_check(_equivalent(library.get_animation(key), pre_chapel.get_animation(key)) == (key not in matteo),
				"Only Matteo can change: %s" % key)
	quit(int(failures > 0))

func _equivalent(left: Animation, right: Animation) -> bool:
	if not is_equal_approx(left.length, right.length) or not is_equal_approx(left.step, right.step) \
			or left.loop_mode != right.loop_mode or left.get_track_count() != right.get_track_count():
		return false
	for track in right.get_track_count():
		if left.track_get_path(track) != right.track_get_path(track) or left.track_get_type(track) != right.track_get_type(track) \
				or left.track_get_interpolation_type(track) != right.track_get_interpolation_type(track) \
				or left.track_get_key_count(track) != right.track_get_key_count(track):
			return false
		for key in right.track_get_key_count(track):
			if left.track_get_key_time(track, key) != right.track_get_key_time(track, key) \
					or left.track_get_key_value(track, key) != right.track_get_key_value(track, key):
				return false
	return true

func _check_sterling_entry_rules() -> void:
	var graph := load("res://data/dialogue/sterling_day1.tres") as DialogueGraphData
	var world := WorldStateStore.new()
	var knowledge := KnowledgeStateStore.new()
	_check(graph.resolve_entry_node_id(world, knowledge) == &"greet", "Sterling greets a shift with no recorded outcome directly")
	for fact in [&"freight_cleared_in_error", &"train_17_held_in_error", &"train_17_no_order_sent",
			&"freight_no_order_sent", &"train_17_copy_unfiled", &"freight_copy_unfiled"]:
		world.set_fact(fact, true)
		var expected := &"greet_fault"
		if fact == &"freight_cleared_in_error":
			expected = &"greet_stage_c_freight"
		elif fact == &"train_17_held_in_error":
			expected = &"greet_stage_c_passenger"
		_check(graph.resolve_entry_node_id(world, knowledge) == expected, "Sterling notices %s" % fact)
		world.set_fact(fact, false)
	_check(graph.resolve_entry_node_id(world, knowledge) == &"greet", "False fault flags do not trigger a warning")
	knowledge.learn(&"committed_watcher_core_hook")
	_check(graph.resolve_entry_node_id(world, knowledge) == &"greet_watcher", "Sterling notices the filed extra word")
	world.set_fact(&"train_17_held_in_error", true)
	_check(graph.resolve_entry_node_id(world, knowledge) == &"greet_watcher", "The extra word takes priority, as with Boone")
	for id in [&"greet_watcher", &"greet_fault"]:
		var reaction := graph.get_node_by_id(id)
		_check(reaction != null and reaction.next_node_id == &"greet", "Reaction %s returns to the original choices" % id)
	world.free()
	knowledge.free()

func _check_scene_cast() -> void:
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	var knowledge := root.get_node("KnowledgeState") as KnowledgeStateStore
	var world := root.get_node("WorldState") as WorldStateStore
	var baseline := world.snapshot()
	var topics := {}
	GameLocale.lock_language_for_test("en")
	for existing in ["amos", "flint", "ruby", "boone", "clara", "silas"]:
		var graph := load("res://data/dialogue/%s_day1.tres" % existing) as DialogueGraphData
		for node in graph.nodes:
			for choice in node.choices:
				if not choice.topic_key.is_empty():
					topics[choice.topic_key] = true
	campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
	var scenes := [
		["black_creek_exterior", [["BlackCreekDepotCast/JedMercer", Vector3(-0.07,0.31,-5.07), &"heard_jed_dispatch_pad"]]],
		["interiors/copper_mule_saloon", [["SaloonLivelyHall/HallHank", Vector3(-1.55,0.03,2.95), &"heard_hank_lantern_check"]]],
		["interiors/chapel_interior", [["FatherMatteo",Vector3(1.59,0.03,2.10), &"heard_matteo_eleven_candles"]]],
		["interiors/bcw_assay_office", [["ArthurSterling",Vector3(-0.59,0.03,3.53), &"heard_sterling_wage_rate"]]],
	]
	for entry in scenes:
		var scene := (load("res://scenes/town/%s.tscn" % entry[0]) as PackedScene).instantiate()
		if scene is BlackCreekExteriorController:
			scene.enable_psx_rendering = false
		root.add_child(scene)
		var player := scene.get_node("Player") as PlayerController
		var director := scene.get_node_or_null("LivingCinemaDirector") as LivingCinemaDirector
		for setup in entry[1]:
			var actor := scene.get_node_or_null(setup[0]) as TownNpcActor
			if not _check(actor != null and director != null, "Mounted daytime actor and director: %s" % setup[0]):
				continue
			_check(actor.skeleton.get_bone_count() == 23, "Imported runtime rig has 23 bones")
			var attachment := actor.skeleton.get_node_or_null("SignatureProp") as BoneAttachment3D
			_check(attachment != null and attachment.bone_name == &"LeftHand" and attachment.get_child_count() == 1,
				"Signature prop follows the left hand: %s" % actor.name)
			if attachment != null and actor.name in [&"HallHank", &"ArthurSterling", &"FatherMatteo"]:
				await _check_prop_motion(actor, attachment.get_child(0))
			if actor.name == &"HallHank":
				_check(actor.position == Vector3(-2.15, 0, 4.45) and actor.body_collider != null,
					"Hank stands at floor level in the back aisle")
				for furnishing: Vector3 in [Vector3(-3.72, 0, 4.09), Vector3(-4.4, 0, 5.65),
						Vector3(-2.9, 0, 5.06), Vector3(-3.57, 0, 2.42)]:
					_check(actor.position.distance_to(furnishing) > 0.75, "Hank clears neighboring furnishing %s" % furnishing)
			for node in actor.dialogue_graph.nodes:
				_check(not node.text_ru.is_empty() and not node.text_en.is_empty() and BANNED.all(
					func(word): return not node.text_ru.to_lower().contains(word) and not node.text_en.to_lower().contains(word)),
					"Bilingual period text: %s/%s" % [actor.name,node.node_id])
				for choice in node.choices:
					_check(not topics.has(choice.topic_key) and not choice.topic_key.is_empty(),
						"Unique conversation topic: %s" % choice.topic_key)
					topics[choice.topic_key] = true
			player.global_position = setup[1]
			player.aim_at(actor.get_dialogue_focus_point())
			player.reset_physics_interpolation()
			await physics_frame
			await physics_frame
			await process_frame
			player.aim_at(actor.interactable.global_position)
			var ray := player.get_node("InteractionController").interaction_ray as RayCast3D
			ray.force_raycast_update()
			if ray.get_collider() != actor.interactable:
				print("Ray geometry: ", ray.global_position, " -> ", ray.to_global(ray.target_position),
					" actor ", actor.interactable.global_position, " player ", player.global_position)
			_check(ray.get_collider() == actor.interactable, "Standing ray reaches %s (hit %s)" % [actor.name,ray.get_collider()])
			actor.interactable.interact()
			_check(director.is_active(), "Game interaction starts the localized dialogue")
			director.skip_to_ready()
			_check(director.select_choice_index(0) and knowledge.knows(setup[2]), "A story choice teaches its fact")
			_check(world.snapshot() == baseline, "Dialogue leaves WorldState unchanged")
			director.end_dialogue(true)
		scene.queue_free()
		await process_frame
	GameLocale.clear_test_override()

func _check_prop_motion(actor: TownNpcActor, grip: Node3D) -> void:
	var ap := actor.animation_player
	ap.speed_scale = 0.0
	var heights: Array[float] = []
	for cue in [&"idle_prop", &"talk_nod", &"react_tell"]:
		ap.play(cue, 0)
		var length := ap.get_animation(cue).length
		var min_vertical := 1.0
		var min_right_edge := 1.0
		var max_right_twist := 0.0
		for frame in 9:
			ap.seek(length * (0.04 + frame * 0.11), true)
			await process_frame
			min_vertical = minf(min_vertical, grip.global_basis.y.normalized().dot(Vector3.UP))
			if actor.name == &"FatherMatteo":
				var hand := actor.skeleton.find_bone("RightHand")
				var arm := actor.skeleton.get_bone_parent(hand)
				var wrist := actor.skeleton.get_bone_global_pose(hand)
				var forearm := actor.skeleton.get_bone_global_pose(arm)
				var rest := actor.skeleton.get_bone_global_rest(arm).basis.inverse()
				var neutral := forearm.basis * (rest * actor.skeleton.get_bone_global_rest(hand).basis.x)
				var along := (wrist.origin - forearm.origin).normalized()
				var twist := neutral.slide(along).angle_to(wrist.basis.x.slide(along))
				max_right_twist = maxf(max_right_twist, rad_to_deg(twist))
				min_right_edge = minf(min_right_edge, -wrist.basis.x.normalized().dot(Vector3.RIGHT))
		if actor.name == &"FatherMatteo":
			_check(min_vertical > 0.65, "Matteo's Latin cross stays upright through %s" % cue)
			_check(min_right_edge > 0.55 and max_right_twist < 25.0,
				"Matteo's right wrist presents its edge without a cuff twist through %s" % cue)
		if actor.name == &"HallHank":
			_check(min_vertical > 0.98, "Hank's lantern hangs vertically through %s" % cue)
		ap.seek(length * (0.50 if cue == &"react_tell" else 0.35), true)
		await process_frame
		heights.append(grip.global_position.y)
		if actor.name == &"ArthurSterling":
			var left := actor.global_basis.inverse() * (grip.get_parent() as Node3D).global_basis
			var folio := actor.global_basis.inverse() * grip.global_basis
			var player_side := Vector3(-0.74, 0.0, 0.67).normalized()
			if cue == &"idle_prop":
				_check(left.x.dot(Vector3.LEFT) > 0.65 and left.y.dot(Vector3.DOWN) > 0.93,
					"Sterling's closed left hand hangs comfortably beside his coat")
				_check(min_vertical >= cos(deg_to_rad(8.0)), "Sterling's folio hangs within eight degrees of vertical")
			else:
				_check(left.x.dot(Vector3.LEFT) > 0.65 and left.z.dot(Vector3.UP) > 0.5,
					"Sterling keeps his left palm inward and thumb up in %s" % cue)
				_check(folio.x.dot(Vector3.UP) > 0.5 and absf(folio.z.dot(player_side)) > 0.55,
					"Sterling's folio rises from its spine and presents a cover in %s" % cue)
			if cue == &"talk_nod":
				var right := actor.skeleton.get_bone_global_pose(actor.skeleton.find_bone("RightHand")).basis
				right = actor.global_basis.inverse() * actor.skeleton.global_basis * right
				_check(-right.x.dot(Vector3.RIGHT) > 0.65, "Sterling gestures with his right palm inward")
	if actor.name == &"ArthurSterling":
		_check(heights[1] - heights[0] > 0.10 and heights[2] - heights[1] > 0.06,
			"Sterling's three beats present the folio at distinct heights")
	ap.speed_scale = 1.0
	ap.play(&"idle_prop", 0)

func _check(ok: bool, message: String) -> bool:
	failures += int(not ok)
	print("  %s: %s" % ["PASS" if ok else "FAIL", message])
	return ok
