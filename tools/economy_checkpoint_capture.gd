extends SceneTree

const OUT := "res://.dream-loop/goal_p23_p3/m3_economy/"
const SALOON := "res://scenes/town/interiors/copper_mule_saloon.tscn"
const TOWN := "res://scenes/town/black_creek_exterior.tscn"
const ROOM := "res://scenes/town/interiors/boarding_house_room.tscn"
var _fail := false

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(2)
		return
	root.size = Vector2i(1920, 1080)
	GameLocale.lock_language_for_test("ru")
	var campaign := root.get_node("CampaignState") as CampaignStateStore
	campaign.phase = CampaignStateStore.PHASE_DAY_TOWN
	campaign.day_index = 3
	campaign.wallet_cents = 445
	var saloon := await _open(SALOON)
	var tobacco := saloon.get_node("SaloonCounterSupplies/SupplyInteraction") as Interactable
	_aim(saloon, Vector3(0.06, 1.62, 2.10), tobacco.global_position)
	await _save("01_tobacco_on_bar.png")
	await _press_e(saloon, tobacco)
	_check(campaign.has_pocket_item(&"pipe_tobacco"), "Bought tobacco from the counter")
	var town := await _open(TOWN)
	town.get_node("TransitionLayer/FadeRect").hide()
	town.get_node("DawnWalkThoughts").hide()
	var oil := town.get_node("TownArchitectureBuilder/SouthBuildings/MillerMercantile/MillerOilStand/SupplyInteraction")
	var oil_target := oil as Interactable
	_aim(town, oil_target.global_position + Vector3(-0.82, 1.04, -1.38), oil_target.global_position)
	await _save("02_coal_oil_at_miller.png")
	await _press_e(town, oil_target)
	_check(campaign.has_pocket_item(&"clean_lamp_oil") and campaign.wallet_cents == 395, "Oil purchase leaves 395¢")
	var room := await _open(ROOM) as BoardingHouseRoomController
	var finance := room.room_builder.get_node("BoardingRentDesk")
	var slip := finance.get_node("SterlingAdvanceSlip") as Interactable
	var rent := finance.get_node("PayRentEnvelope") as Interactable
	var sign := finance.get_node("SignSterlingAdvance") as Interactable
	_aim(room, slip.global_position + Vector3(-0.68, 0.61, 0.15), slip.global_position.lerp(rent.global_position, 0.33))
	await _save("03_rent_envelope_and_slip.png")
	_aim(room, slip.global_position + Vector3(-0.65, 0.63, 0.15), slip.global_position)
	await _press_e(room, slip)
	_check(room.document_viewer.get_current_doc_id() == "sterling_advance_terms" and not sign.enabled,
		"Reading shows terms without accepting the advance")
	room.document_viewer.close_document()
	_aim(room, sign.global_position + Vector3(-0.55, 0.63, 0.04), sign.global_position)
	await _press_e(room, sign)
	_aim(room, rent.global_position + Vector3(-0.68, 0.63, 0.12), rent.global_position)
	await _press_e(room, rent)
	_check(campaign.rent_paid_via_sterling and campaign.wallet_cents == 495, "Separate signature then rent moves $5/$4")
	room._open_notebook()
	await create_timer(0.46).timeout
	await _save("04_casebook_purse_debt.png")
	quit(int(_fail))

func _open(path: String) -> Node3D:
	change_scene_to_file(path)
	await scene_changed
	await create_timer(0.94).timeout
	var scene := current_scene
	if scene is SubViewportContainer:
		scene = scene.get_node("OfficeFrame").get_child(0)
	var player := scene.get_node("Player") as PlayerController
	player.set_process(false)
	player.set_physics_process(false)
	player.camera.make_current()
	return scene as Node3D

func _aim(scene: Node3D, at: Vector3, toward: Vector3) -> void:
	var player := scene.get_node("Player") as PlayerController
	player.camera.global_position = at
	player.camera.look_at(toward)
	player.camera.fov = 70
	player.camera.reset_physics_interpolation()

func _press_e(scene: Node3D, target: Interactable) -> void:
	for i in 12:
		await process_frame
	var controller := scene.get_node("Player/InteractionController") as InteractionController
	controller.interaction_ray.force_raycast_update()
	_check(controller.interaction_ray.get_collider() == target, "Ray hits %s" % target.name)
	var press := InputEventKey.new()
	press.physical_keycode = KEY_E
	press.pressed = true
	Input.parse_input_event(press)
	var release := InputEventKey.new()
	release.physical_keycode = KEY_E
	Input.parse_input_event(release)
	for i in 5:
		await process_frame

func _save(file: String) -> void:
	for i in 16:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.get_size() == Vector2i(1920, 1080) and image.save_png(OUT + file) == OK, file)

func _check(ok: bool, title: String) -> void:
	_fail = _fail or not ok
	print("  %s: %s" % ["PASS" if ok else "FAIL", title])
