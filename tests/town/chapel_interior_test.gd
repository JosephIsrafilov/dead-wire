extends SceneTree

const TOWN := "res://scenes/town/black_creek_exterior.tscn"
const CHAPEL := "res://scenes/town/interiors/chapel_interior.tscn"
const TARGETS := ["ChapelExit", "ChapelBellRope", "ParishLedger1885", "MatteoNote", "VotiveStand"]
var _fails := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	var knowledge := root.get_node("KnowledgeState") as KnowledgeStateStore
	var world := root.get_node("WorldState") as WorldStateStore
	var before := world.snapshot()
	GameLocale.lock_language_for_test("ru")
	campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
	change_scene_to_file(TOWN)
	await scene_changed
	var town := current_scene as BlackCreekExteriorController
	var door := town.builder.get_town_interactable(&"chapel_door")
	_check(door.get_prompt() == "Войти в часовню", "Daytime door advertises entry")
	_check(ResourceLoader.exists(CHAPEL), "Chapel scene exists")
	door.interact()
	for i in 5:
		await process_frame
	_check(current_scene != null and current_scene.scene_file_path == CHAPEL, "Daytime door enters the chapel")
	if current_scene == null or current_scene.scene_file_path != CHAPEL:
		_finish()
		return
	var chapel := current_scene
	var player := chapel.get_node("Player") as PlayerController
	_check(chapel.get_node_or_null("PSXPresentationHost") is PSXPresentationHost and player != null,
		"Presentation host and player mount")
	for target in TARGETS:
		_check(chapel.get_node_or_null(target) is Interactable, "%s mounts" % target)
	if _fails:
		_finish()
		return
	_check_craft(chapel)
	await _check_standing_rays(chapel, player)
	await _walk(player, Vector3(0, 0, 3.85), 460)
	_check(player.position.z > 3.65 and absf(player.position.x) < 0.12 and player.is_on_floor(),
		"Player walks from the entry to the altar step along the center aisle (at %s)" % player.position)
	var matteo := chapel.get_node_or_null("FatherMatteo") as TownNpcActor
	_check(matteo != null and matteo.get_node_or_null("Model") != null, "Father Matteo uses the production cast model")
	if matteo != null:
		var matteo_target := matteo.get_node("NpcInteraction") as Interactable
		_check(matteo_target.get_prompt() == "Поговорить с Отцом Маттео", "Matteo has a Russian interaction prompt")
		matteo_target.interact()
		var director := chapel.get_node("LivingCinemaDirector") as LivingCinemaDirector
		var hud := chapel.get_node("LivingCinemaHud") as LivingCinemaHud
		director.skip_to_ready()
		_check(director.is_active() and hud.is_subtitle_visible() and hud.get_speaker_text().contains("МАТТЕО"),
			"Speaking to Matteo shows his Russian dialogue in Living Cinema")
		_check(chapel.is_world_view_blocked(), "Matteo dialogue blocks other chapel interactions")
		director.end_dialogue(true)
		_check(not chapel.is_world_view_blocked(), "Ending Matteo dialogue restores chapel interactions")
	var viewer := chapel.get_node("DocumentViewer") as DocumentViewer
	var ic := player.get_node("InteractionController") as InteractionController
	var pause_menu := chapel.get_node("PauseMenu") as PauseMenu
	_check(pause_menu.player == player and pause_menu.document_viewer == viewer, "Pause/settings own the player and reader")
	_check(pause_menu.pause() and paused and chapel.is_world_view_blocked(), "Pause blocks the chapel world")
	_check(pause_menu.resume() and not paused and not chapel.is_world_view_blocked(), "Resume restores the world")
	var toast := chapel.get_node("CaseNotebookToast") as CaseNotebookToast
	for entry in [["ParishLedger1885", &"inspected_parish_ledger_1885"], ["MatteoNote", &"read_matteo_note"]]:
		var obj := chapel.get_node(entry[0]) as Interactable
		obj.interact()
		_check(viewer.is_open() and viewer.get_current_doc_id() == String(entry[1]), "%s opens its document" % entry[0])
		_check(knowledge.knows(entry[1]) and toast.last_notified_fact == entry[1], "%s logs a notebook clue" % entry[0])
		_check(player.is_movement_locked and ic.is_ui_blocked and chapel.is_world_view_blocked(),
			"Open document blocks movement and interaction")
		viewer.close_document()
		_check(not player.is_movement_locked and not ic.is_ui_blocked and not chapel.is_world_view_blocked(),
			"Close restores movement and world interaction")
	var j := InputEventKey.new()
	j.physical_keycode = KEY_J
	j.pressed = true
	chapel._unhandled_input(j)
	_check(viewer.get_current_doc_id() == CaseNotebook.DOC_ID and viewer.is_open(), "J opens the case notebook")
	viewer.close_document()
	var ru_prompts: Array[String] = []
	for target in TARGETS:
		ru_prompts.append(chapel.get_node(target).get_prompt())
	GameLocale.lock_language_for_test("en")
	chapel.refresh_locale()
	_check(_hymn_texture(chapel) == "chapel_hymn_en.png", "English hymn slips replace the Russian texture")
	var en_prompts := ["Step Out to the Churchyard", "Pull the Bell Rope", "Read 1885 Parish Register",
		"Read Father Matteo's Note", "Light a Votive Candle"]
	for i in TARGETS.size():
		var obj := chapel.get_node(TARGETS[i]) as Interactable
		_check(obj.get_prompt() == en_prompts[i] and obj.get_prompt() != ru_prompts[i], "%s switches RU to EN" % TARGETS[i])
	var votive := chapel.get_node("VotiveStand") as Interactable
	var votive_light := chapel.get_node("Furnishings/VotiveLight") as OmniLight3D
	_check(not votive_light.visible, "Twelfth candle starts unlit")
	votive.interact()
	votive.interact()
	_check(votive_light.visible and knowledge.knows(&"lit_chapel_candle")
		and votive.get_prompt() == "Your candle is already lit", "Votive lights once and changes prompt")
	GameLocale.lock_language_for_test("ru")
	chapel.refresh_locale()
	_check(_hymn_texture(chapel) == "chapel_hymn_ru.png", "Russian hymn slips return on switching back")
	for i in TARGETS.size() - 1:
		_check(chapel.get_node(TARGETS[i]).get_prompt() == ru_prompts[i], "%s switches EN to RU" % TARGETS[i])
	_check(votive.get_prompt() == "Свеча уже горит", "Lit state survives locale change")
	var rope := chapel.get_node("ChapelBellRope") as Interactable
	var bell := chapel.get_node("ChapelBell") as AudioStreamPlayer3D
	var rope_model := chapel.get_node("Furnishings/Rope") as Node3D
	var rest_y := rope_model.position.y
	rope.interact()
	var deadline: int = chapel._bell_ready_msec
	await create_timer(0.19).timeout
	_check(bell.stream.resource_path.ends_with("chapel_bell_toll.wav") and deadline > Time.get_ticks_msec()
		and rope_model.position.y < rest_y - 0.15, "Pull animates rope and uses the exterior bell sample")
	rope.interact()
	_check(chapel._bell_ready_msec == deadline, "Repeated pull cannot restart the bell during cooldown")
	await create_timer(0.55).timeout
	_check(is_equal_approx(rope_model.position.y, rest_y), "Rope returns to rest")
	_check(world.snapshot() == before, "Chapel investigation never writes WorldState")
	var exit := chapel.get_node("ChapelExit") as Interactable
	exit.interact()
	_check(campaign.pending_spawn_point == &"chapel_porch", "Exit queues the chapel porch spawn")
	await scene_changed
	town = current_scene as BlackCreekExteriorController
	player = town.player
	for i in 15:
		await physics_frame
	_check(campaign.pending_spawn_point == &"" and player.is_on_floor()
		and player.position.distance_to(BlackCreekLayout.PORCHES[&"chapel_porch"][0]) < 0.12,
		"Return consumes the spawn and settles safely on the porch")
	_check((-player.camera.global_basis.z).dot(Vector3.FORWARD) > 0.98, "Return faces Main Street")
	_check(town._dawn_thought_timer == null and town.thoughts.get_current_text().is_empty(),
		"Porch return does not repeat the morning thought")
	await _walk(player, Vector3(BlackCreekLayout.CHAPEL_ORIGIN.x, 0, BlackCreekLayout.AVENUE_Z), 480)
	_check(player.position.z < 23.25 and player.is_on_floor(), "Player can walk down the steps and out the gate")
	_finish()

func _check_standing_rays(chapel: Node, player: PlayerController) -> void:
	var start := player.transform
	var ray := player.get_node("Head/Camera3D/InteractionRay") as RayCast3D
	var views := {
		"ChapelExit": Vector3(0, 0.03, -4.78),
		"ChapelBellRope": Vector3(-1.32, 0.03, -4.19),
		"ParishLedger1885": Vector3(-1.10, 0.03, 3.37),
		"MatteoNote": Vector3(-1.80, 0.03, 3.45),
		"VotiveStand": Vector3(1.16, 0.03, 3.28),
		"FatherMatteo/NpcInteraction": Vector3(1.59, 0.03, 2.10),
	}
	for path in views:
		var target := chapel.get_node(path) as Interactable
		player.position = views[path]
		player.velocity = Vector3.ZERO
		player.reset_physics_interpolation()
		await physics_frame
		await physics_frame
		await process_frame
		player.aim_at(target.global_position)
		ray.force_raycast_update()
		_check(ray.get_collider() == target, "Standing ray reaches %s" % path)
	player.transform = start
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	await physics_frame
	await physics_frame
	await process_frame

func _hymn_texture(chapel: Node) -> String:
	var face := chapel.get_node_or_null("Furnishings/HymnBoardFace") as MeshInstance3D
	if face == null:
		return ""
	var ink := face.material_override as StandardMaterial3D
	return ink.albedo_texture.resource_path.get_file()

func _check_craft(chapel: Node) -> void:
	var fittings := chapel.get_node("Furnishings")
	_check(fittings.find_children("*", "Label3D", true, false).is_empty(), "Chapel signage has no floating labels")
	_check(_hymn_texture(chapel) == "chapel_hymn_ru.png", "Russian hymn slips are printed on the board")
	var register := fittings.find_child("ParishOpenRegister", true, false)
	_check(register != null and register.scene_file_path.ends_with("/kit_open_ledger_1890.glb"),
		"The parish register uses the curved ledger model")
	var print_found := false
	if register != null:
		for piece: MeshInstance3D in register.find_children("*", "MeshInstance3D", true, false):
			for i in piece.mesh.get_surface_count():
				var material := piece.get_active_material(i) as StandardMaterial3D
				print_found = print_found or (material != null and material.albedo_texture != null
					and material.albedo_texture.resource_path.ends_with("/chapel_register_spread.png"))
	_check(print_found and fittings.find_child("OpenLedgerPages", true, false) == null,
		"The burial spread replaces the striped placeholder")
	var desk := fittings.get_node("LecternDesk") as MeshInstance3D
	var pedestal := fittings.get_node("LecternPedestal") as MeshInstance3D
	var top := (pedestal.mesh as BoxMesh).size * 0.5
	var reaches_pages := false
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			var point := desk.to_local(pedestal.to_global(top * Vector3(x, 1, z)))
			reaches_pages = reaches_pages or point.y >= (desk.mesh as BoxMesh).size.y * 0.5
	_check(not reaches_pages, "Lectern pedestal stays below the writing surface at every upper corner")
	var frontal := fittings.get_node_or_null("EmbroideredAltarFrontal") as MeshInstance3D
	_check(frontal != null and (frontal.material_override as StandardMaterial3D).albedo_texture.resource_path
		.ends_with("/chapel_altar_frontal.png"), "Altar linen carries the embroidered frontal")
	var shadows: Array[StringName] = []
	for lamp: Light3D in chapel.find_children("*", "Light3D", true, false):
		if lamp.shadow_enabled:
			shadows.append(lamp.name)
	_check(shadows == [&"MountainSun"], "Only the mountain sun casts real-time shadows")
	var environment := chapel.get_node("WorldEnvironment") as WorldEnvironment
	_check(environment.environment.ambient_light_energy <= 0.27, "Ambient leaves space for the candles")
	for name_hint in ["RoomTone", "WindowWind", "AltarCandleBed"]:
		var sound := chapel.get_node_or_null(name_hint) as AudioStreamPlayer3D
		var wav := sound.stream as AudioStreamWAV if sound != null else null
		_check(wav != null and wav.loop_mode == AudioStreamWAV.LOOP_FORWARD and sound.bus == &"Ambience"
			and not sound.playing, "%s loops on Ambience but is silent headless" % name_hint)
	for name_hint in ["PaperFoley", "ExitLatch"]:
		var sound := chapel.get_node_or_null(name_hint) as AudioStreamPlayer3D
		_check(sound != null and sound.bus == &"Foley" and not sound.playing, "%s is quiet on Foley headless" % name_hint)

func _walk(player: PlayerController, target: Vector3, ticks: int) -> void:
	player.aim_at(Vector3(target.x, player.global_position.y + 1.56, target.z))
	Input.action_press("move_forward")
	for i in ticks:
		await physics_frame
		if Vector2(player.position.x, player.position.z).distance_to(Vector2(target.x, target.z)) < 0.14:
			break
	Input.action_release("move_forward")
	player.velocity = Vector3.ZERO

func _check(ok: bool, desc: String) -> void:
	_fails += int(not ok)
	print("  %s: %s" % ["PASS" if ok else "FAIL", desc])

func _finish() -> void:
	GameLocale.clear_test_override()
	quit(int(_fails > 0))
