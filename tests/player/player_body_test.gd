extends SceneTree

## Covers the parts of "having a body" that can be asserted rather than felt.
##
## Feel itself is a playtest question. What is testable is that the camera stays
## inside comfortable bounds, that walking and looking are lockable
## independently, that the seat is required to work the key, and that a player
## who finds a hole in the world is put back rather than falling forever.

var _assertions_passed: int = 0

const COMFORT_BOB_CEILING: float = 0.05

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	GameLocale.lock_language_for_test("en")
	print("--- Starting Player Body Test Suite ---")

	var office := _fresh_office()
	if office == null: return
	var player := office.player
	if not assert_condition(player != null, "Office exposes the player"): return

	# 1. Walking and looking lock independently. The document viewer freezes both;
	#    the chair freezes only the feet.
	player.set_movement_locked(true)
	if not assert_condition(player.is_movement_locked and player.is_look_locked, "set_movement_locked freezes walking and looking"): return
	player.set_movement_locked(false)
	player.set_walk_locked(true)
	if not assert_condition(player.is_movement_locked, "set_walk_locked freezes walking"): return
	if not assert_condition(not player.is_look_locked, "set_walk_locked leaves the head free"): return
	player.set_walk_locked(false)

	# 2. Deceleration is gradual, not a snap to zero.
	player.velocity = Vector3(player.move_speed, 0.0, 0.0)
	player._physics_process(1.0 / 60.0)
	var after_one_frame := absf(player.velocity.x)
	if not assert_condition(after_one_frame > 0.0, "Movement decays over frames rather than snapping to zero"): return
	if not assert_condition(after_one_frame < player.move_speed, "Movement actually decays"): return

	# A short tap should carry the same weight with one or two direction keys.
	player.global_position = Vector3.ZERO
	player.rotation.y = 0.0
	player.velocity = Vector3.ZERO
	Input.action_press("move_forward")
	player._physics_process(1.0 / 60.0)
	var straight_start := Vector2(player.velocity.x, player.velocity.z).length()
	player.global_position = Vector3.ZERO
	player.velocity = Vector3.ZERO
	Input.action_press("move_right")
	player._physics_process(1.0 / 60.0)
	var diagonal_start := Vector2(player.velocity.x, player.velocity.z).length()
	Input.action_release("move_forward")
	Input.action_release("move_right")
	if not assert_condition(straight_start > 0.0 and is_equal_approx(straight_start, diagonal_start), "Diagonal and straight taps gain the same speed"): return

	player.velocity = Vector3(player.move_speed, 0.0, 0.0)
	player._physics_process(1.0 / 60.0)
	var straight_stop := Vector2(player.velocity.x, player.velocity.z).length()
	player.velocity = Vector3(1.0, 0.0, -1.0).normalized() * player.move_speed
	player._physics_process(1.0 / 60.0)
	var diagonal_stop := Vector2(player.velocity.x, player.velocity.z).length()
	if not assert_condition(is_equal_approx(straight_stop, diagonal_stop), "Stopping has the same horizontal braking in any direction"): return

	# 3. Head motion stays inside comfortable bounds. Over-large bob is the most
	#    common comfort failure in first-person horror.
	player.velocity = Vector3(player.move_speed, 0.0, 0.0)
	var peak := 0.0
	for _step in 400:
		player._update_head(1.0 / 60.0)
		peak = maxf(peak, absf(player.head.position.y - player.head_rest_position.y))
		peak = maxf(peak, absf(player.head.position.x - player.head_rest_position.x))
	if not assert_condition(peak > 0.0, "Walking moves the head at all"): return
	if not assert_condition(peak < COMFORT_BOB_CEILING, "Head travel stays under %.0f mm (peak %.1f mm)" % [COMFORT_BOB_CEILING * 1000.0, peak * 1000.0]): return

	# 4. Bob is switchable, and switching it off leaves breathing behind.
	player.head_bob_enabled = false
	player.breathing_enabled = false
	player.velocity = Vector3.ZERO
	for _step in 200:
		player._update_head(1.0 / 60.0)
	var resting := (player.head.position - player.head_rest_position).length()
	if not assert_condition(resting < 0.0005, "With bob and breathing off the head is still"): return

	player.breathing_enabled = true
	var breath_peak := 0.0
	for _step in 400:
		player._update_head(1.0 / 60.0)
		breath_peak = maxf(breath_peak, absf(player.head.position.y - player.head_rest_position.y))
	if not assert_condition(breath_peak > 0.0, "Breathing moves the head while standing still"): return
	if not assert_condition(breath_peak < COMFORT_BOB_CEILING, "Breathing stays inside comfort bounds"): return

	# 5. Urgency raises the breathing rate without raising its amplitude past
	#    comfort. The camera may report Elias is hurrying; it may not nauseate.
	player.set_urgency(1.0)
	var urgent_peak := 0.0
	for _step in 400:
		player._update_head(1.0 / 60.0)
		urgent_peak = maxf(urgent_peak, absf(player.head.position.y - player.head_rest_position.y))
	if not assert_condition(urgent_peak < COMFORT_BOB_CEILING, "Urgent breathing stays inside comfort bounds"): return
	player.set_urgency(0.0)

	# 5b. Plan 8.2: a contact has weight — the key, the stamp, the lever's stop
	#     give the head a nudge of a few millimetres, gone in a fraction of a
	#     second, and none at all with head motion switched off.
	player.breathing_enabled = false
	player.head_bob_enabled = true
	# The room's foley binds itself to the instruments a frame after load.
	for _frame in 3:
		await process_frame
	for _step in 30:
		player._update_head(1.0 / 60.0)
	office.session_controller.telegraph_key.key_touched.emit()
	var nudge_peak := 0.0
	for _step in 6:
		player._update_head(1.0 / 60.0)
		nudge_peak = maxf(nudge_peak, (player.head.position - player.head_rest_position).length())
	if not assert_condition(nudge_peak > 0.0008 and nudge_peak <= 0.003, "The key's contact nudges the head, at most 3 mm (%.1f mm)" % (nudge_peak * 1000.0)): return
	for _step in 30:
		player._update_head(1.0 / 60.0)
	if not assert_condition((player.head.position - player.head_rest_position).length() < 0.0002, "The nudge is gone within half a second"): return
	office.copy_commit_desk.stamp_contact.emit(&"file_as_copied")
	player._update_head(1.0 / 60.0)
	if not assert_condition((player.head.position - player.head_rest_position).length() > 0.0005, "The stamp landing is felt too"): return
	for _step in 30:
		player._update_head(1.0 / 60.0)
	player.head_bob_enabled = false
	office.session_controller.telegraph_key.key_touched.emit()
	player._update_head(1.0 / 60.0)
	if not assert_condition((player.head.position - player.head_rest_position).length() < 0.0001, "With head motion off, contacts move nothing"): return
	player.breathing_enabled = true
	player.head_bob_enabled = true

	# 6. Yaw clamping, used while seated.
	player.rotation.y = 0.0
	player.set_yaw_limit(0.0, deg_to_rad(90.0))
	player.rotation.y = deg_to_rad(200.0)
	player._apply_yaw_limit()
	if not assert_condition(absf(rad_to_deg(player.rotation.y)) <= 90.5, "Yaw clamps to the seated arc, got %.1f" % rad_to_deg(player.rotation.y)): return
	player.clear_yaw_limit()
	player.rotation.y = deg_to_rad(200.0)
	player._apply_yaw_limit()
	if not assert_condition(absf(rad_to_deg(player.rotation.y) - 200.0) < 0.5, "Clearing the limit restores free look"): return

	# 7. Falling out of the world puts the operator back instead of dropping him
	#    forever. The real fix is the door's collision; this is the backstop.
	player.global_position = Vector3(0.0, -50.0, 0.0)
	player._physics_process(1.0 / 60.0)
	if not assert_condition(player.global_position.y > -2.0, "A player below the world is recovered"): return

	# --- the chair ----------------------------------------------------------
	office = _fresh_office()
	if office == null: return
	player = office.player
	var seat := office.operator_seat
	var key := office.session_controller.telegraph_key
	if not assert_condition(seat != null, "Office exposes the operator seat"): return
	if not assert_condition(seat.get_interactable() != null, "The chair is interactable"): return
	if not assert_condition(seat.get_interactable().prompt_text == OperatorSeat.PROMPT_SIT, "Chair invites the operator to sit"): return

	# 8. The key is dead on his feet. This is what turns a prop into pressure.
	if not assert_condition(not key.is_enabled, "Key is inert while the operator stands"): return

	var standing_eye := player.head_rest_position.y
	var chair := seat.get_parent() as Node3D
	var chair_home := chair.position
	seat.approach_duration = 0.0
	if not assert_condition(seat.sit(), "Operator sits"): return
	if not assert_condition(seat.is_seated and player.is_seated, "Both seat and player agree he is seated"): return
	if not assert_condition(player.global_position.distance_to(chair.global_position) < 0.05, "Seated operator is at the chair"): return
	if not assert_condition(key.is_enabled, "Key comes alive once seated"): return
	if not assert_condition(seat.get_interactable().prompt_text == OperatorSeat.PROMPT_STAND, "Prompt offers standing up"): return

	# 9. Seated, he can still look around — that is the whole point of turning
	#    away from the desk — but he cannot spin on the spot.
	if not assert_condition(not player.is_look_locked, "Seated operator can still look"): return
	player.rotation.y = deg_to_rad(seat.seat_facing_degrees) + deg_to_rad(179.0)
	player._apply_yaw_limit()
	var offset := absf(rad_to_deg(wrapf(player.rotation.y - deg_to_rad(seat.seat_facing_degrees), -PI, PI)))
	if not assert_condition(offset <= seat.look_half_arc_degrees + 0.5, "Seated look is clamped to the arc, got %.1f deg" % offset): return

	# 10. Closing a document restores seated movement/look semantics. The viewer
	#    temporarily locks both axes, but reading at the desk must not unlock feet
	#    or leave the head frozen when it closes.
	var viewer := office.document_viewer
	if not assert_condition(viewer != null, "Office exposes the document viewer"): return
	viewer.open_document("player_body_seated_doc", "TEST", "seated document")
	if not assert_condition(player.is_movement_locked and player.is_look_locked, "Opening a document locks seated movement and look"): return
	viewer.close_document()
	if not assert_condition(player.is_movement_locked, "Closing a seated document keeps walking locked"): return
	if not assert_condition(not player.is_look_locked, "Closing a seated document restores free look"): return

	# 11. Standing restores everything.
	if not assert_condition(seat.stand(), "Operator stands"): return
	if not assert_condition(not seat.is_seated and not player.is_seated, "Standing clears the seated state"): return
	if not assert_condition(not player.is_movement_locked, "Standing restores walking"): return
	if not assert_condition(not key.is_enabled, "Key goes inert again once he is on his feet"): return
	seat._set_head_height(standing_eye)
	if not assert_condition(absf(player.head_rest_position.y - standing_eye) < 0.001, "Standing eye height is restored"): return

	# 12. Sitting is idempotent and standing twice is harmless. A new sit waits
	# for the body to finish leaving the chair — repeated input during a
	# transition never stacks a second one.
	var settle12 := 0
	while (seat.is_body_moving() or seat._is_animating) and settle12 < 600:
		await process_frame
		settle12 += 1
	if not assert_condition(seat.sit(), "Can sit again after the body finished standing"): return
	if not assert_condition(not seat.sit(), "Sitting while seated is a no-op"): return
	if not assert_condition(seat.stand(), "Can stand again"): return
	if not assert_condition(not seat.stand(), "Standing while standing is a no-op"): return

	# 13. (H4) The body glides through real transitions: standing is a short,
	# clear move on frames — no teleport, no furniture passed through, and the
	# stand point is somewhere the capsule actually fits.
	seat.approach_duration = 0.34
	seat.sit_duration = 0.8
	seat.stand_duration = 0.6
	# Let the previous section's transitions finish, put the operator on his
	# feet at a known clear spot, and start from a clean standing pose.
	var drain := 0
	while (seat.is_body_moving() or seat._is_animating) and drain < 600:
		await process_frame
		drain += 1
	if seat.is_seated:
		if not assert_condition(seat.stand(), "Stand to start the glide section cleanly"): return
		drain = 0
		while (seat.is_body_moving() or seat._is_animating) and drain < 600:
			await process_frame
			drain += 1
	player.global_position = chair.global_position + Vector3(0.0, 0.0, 0.95)
	await process_frame
	if not assert_condition(seat.sit(), "Sit with the production transition durations"): return
	var settle_frames := 0
	while not seat.is_settled() and settle_frames < 600:
		await process_frame
		settle_frames += 1
	if not assert_condition(seat.is_settled(), "The sit transition completes on frames"): return
	var seated_position := player.global_position
	var max_step := 0.0
	var previous := player.global_position
	if not assert_condition(seat.stand(), "Stand with the production transition durations"): return
	var stand_frames := 0
	while (seat.is_body_moving() or seat._is_animating) and stand_frames < 600:
		await process_frame
		max_step = maxf(max_step, previous.distance_to(player.global_position))
		previous = player.global_position
		stand_frames += 1
	if not assert_condition(stand_frames > 3, "Standing took real frames, not an assignment (%d frames)" % stand_frames): return
	if not assert_condition(max_step < 0.2, "No teleport frame during standing (max %.3f m)" % max_step): return
	if not assert_condition(player.global_position.distance_to(seated_position) > 0.3, "The body actually left the chair"): return
	if not assert_condition(seat._transform_clear(player.global_transform), "The standing point is clear of furniture"): return
	await process_frame
	if not assert_condition(not seat._chair_collision.disabled, "The chair is solid again once the body is out"): return
	# Plan 8.4: rising pushes the chair back from the desk (the desk is to the
	# north), and it stays where it was left.
	var pushed := chair.position
	if not assert_condition(pushed.z - chair_home.z >= 0.15, "Standing pushes the chair back from the desk (%.2f m)" % (pushed.z - chair_home.z)): return
	for _frame in 30:
		await process_frame
	if not assert_condition(chair.position.is_equal_approx(pushed), "The chair stays where it was left"): return

	# 14. (H4) Approaching from different sides: the glide ends at the seat
	# without sweeping the capsule through the desk.
	for approach_side in [Vector3(0.62, 0, 0.64), Vector3(0.0, 0, 0.9), Vector3(-0.64, 0, 0.64)]:
		player.global_transform = Transform3D(
			player.global_transform.basis,
			chair_home + approach_side)
		player.reset_physics_interpolation()
		await physics_frame
		await process_frame
		var side_max_step := 0.0
		var side_prev := player.global_position
		if not assert_condition(seat.sit(), "Sit from a %.1f m offset works" % approach_side.length()): return
		var side_frames := 0
		while not seat.is_settled() and side_frames < 600:
			await process_frame
			side_max_step = maxf(side_max_step, side_prev.distance_to(player.global_position))
			side_prev = player.global_position
			side_frames += 1
		if not assert_condition(seat.is_settled(), "Approach settles from every side"): return
		if not assert_condition(player.global_position.distance_to(chair.global_position) < 0.06, "The body arrives at the chair"): return
		if not assert_condition(chair.position.distance_to(chair_home) < 0.005, "Sitting draws the chair back in to the desk"): return
		if not assert_condition(side_max_step < 0.2, "No teleport frame during the approach (max %.3f m)" % side_max_step): return
		if not assert_condition(seat.stand(), "Stand again for the next side"): return
		var re_stand := 0
		while (seat.is_body_moving() or seat._is_animating) and re_stand < 600:
			await process_frame
			re_stand += 1

	print("--- All Player Body Tests PASSED (%d assertions) ---" % _assertions_passed)
	quit(0)

var _live: Array[Node] = []

func _fresh_office() -> M1OfficeController:
	for stale in _live:
		if is_instance_valid(stale):
			stale.get_parent().remove_child(stale)
			stale.queue_free()
	_live.clear()

	var world := root.get_node_or_null("WorldState") as WorldStateStore
	var knowledge := root.get_node_or_null("KnowledgeState") as KnowledgeStateStore
	if world != null:
		world.reset_for_new_game()
	if knowledge != null:
		knowledge.reset_for_new_game()

	var scene: PackedScene = ResourceLoader.load("res://scenes/office/m1_office.tscn")
	if not assert_condition(scene != null, "m1_office.tscn loads"): return null
	var office: M1OfficeController = scene.instantiate() as M1OfficeController
	if not assert_condition(office != null, "Office instantiates"): return null
	root.add_child(office)
	_live.append(office)
	var intro := office.get_node_or_null("IntroCard") as IntroCard
	if intro != null:
		intro.skip_immediately()
	office.session_controller.scheduler.auto_process = false
	office.shift_director.set_process(false)
	return office

func assert_condition(condition: bool, message: String) -> bool:
	if condition:
		_assertions_passed += 1
		print("  PASS: ", message)
		return true
	printerr("  FAIL: ", message)
	quit(1)
	return false
