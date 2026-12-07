extends SceneTree

## The south door.
##
## The first thing the owner hit on playing the slice was walking through a shut
## door and falling out of the world: the prop had no collision at all and the
## south wall has a deliberate 1 m doorway gap. These assertions exist so that
## can never come back silently.

var _assertions_passed: int = 0

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	print("--- Starting Office Door Test Suite ---")
	GameLocale.lock_language_for_test("en")

	var scene: PackedScene = ResourceLoader.load("res://scenes/office/m1_office.tscn")
	if not assert_condition(scene != null, "m1_office.tscn loads"): return
	var office: M1OfficeController = scene.instantiate() as M1OfficeController
	if not assert_condition(office != null, "Office instantiates"): return
	root.add_child(office)
	await process_frame
	await process_frame

	var door_node := office.get_node_or_null("SouthDoor") as Node3D
	if not assert_condition(door_node != null, "South door is in the scene"): return

	# 1. The doorway is physically solid.
	var blocker := door_node.get_node_or_null("DoorBlocker") as StaticBody3D
	if not assert_condition(blocker != null, "Door carries a collision body"): return
	if not assert_condition(blocker.collision_layer & 1 != 0, "Door blocker sits on the world collision layer"): return
	var blocker_shape := blocker.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if not assert_condition(blocker_shape != null and blocker_shape.shape != null, "Door blocker has a shape"): return
	if not assert_condition(not blocker_shape.disabled, "Door blocker starts enabled"): return

	# 2. A ray straight through the doorway is stopped. This is the regression
	#    that dropped the player out of the world.
	var space := office.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(Vector3(-1.6, 1.0, 1.2), Vector3(-1.6, 1.0, 3.4))
	query.collision_mask = 1
	var hit := space.intersect_ray(query)
	if not assert_condition(not hit.is_empty(), "The closed doorway stops a ray leaving the office"): return

	# 3. There is floor beyond the door, so opening it later reveals a landing
	#    rather than the void.
	var floor_query := PhysicsRayQueryParameters3D.create(Vector3(-1.6, 1.2, 3.2), Vector3(-1.6, -0.6, 3.2))
	floor_query.collision_mask = 1
	if not assert_condition(not space.intersect_ray(floor_query).is_empty(), "There is a floor beyond the door"): return

	# 4. Locked, and trying it does something without opening it.
	var door := office.office_door
	if not assert_condition(door != null, "Door controller is wired"): return
	if not assert_condition(door.is_locked(), "Door starts locked"): return
	var interactable := door.get_interactable()
	if not assert_condition(interactable != null, "Door is interactable"): return
	if not assert_condition(interactable.prompt_text == OfficeDoor.PROMPT_LOCKED, "Locked prompt is shown"): return
	if not assert_condition(interactable.is_actionable, "Trying a locked door is still an action"): return

	interactable.interact()
	if not assert_condition(door.rattle_count == 1, "Trying the handle rattles it"): return
	if not assert_condition(not door.is_open, "Rattling does not open the door"): return
	if not assert_condition(door.is_locked(), "The door stays locked"): return

	# 5. It unlocks when the line closes, not before.
	var director := office.shift_director
	if not assert_condition(director != null, "Shift director is wired"): return
	director.shift_closed.emit()
	if not assert_condition(not door.is_locked(), "Closing the line unlocks the door"): return
	if not assert_condition(interactable.prompt_text == OfficeDoor.PROMPT_UNLOCKED, "Prompt now offers a way out"): return

	# 6. Opening swings the leaf and clears the way.
	var leaf := door_node.get_node_or_null("Leaf") as Node3D
	if not assert_condition(leaf != null, "Door leaf hangs on a hinge"): return
	var closed_rotation := leaf.rotation.y
	var knob_mesh := door.knob.get_node_or_null("AuthoredKnob") as MeshInstance3D if door.knob != null else null
	if not assert_condition(knob_mesh != null and knob_mesh.is_visible_in_tree(), "The door has a handle you can see"): return
	# Plan 8.5: the handle turns, the latch lets go, then the leaf swings on
	# its hinges — one after another, not all at once.
	var order: Array[String] = []
	var at_latch: Array[float] = []
	door.latch_released.connect(func():
		order.append("latch")
		at_latch.append(door.knob.rotation.z if door.knob != null else 0.0)
		at_latch.append(leaf.rotation.y))
	door.leaf_swinging.connect(func(): order.append("leaf"))
	door.open()
	if not assert_condition(door.is_open, "The door opens"): return
	await process_frame
	await process_frame
	if not assert_condition(blocker_shape.disabled, "Opening clears the doorway collision"): return

	# The swing is a tween, so it is in progress rather than finished here.
	await create_timer_wait(0.35)
	if not assert_condition(not is_equal_approx(leaf.rotation.y, closed_rotation), "The leaf actually swings"): return
	if not assert_condition(order == ["latch", "leaf"], "The latch lets go first, then the leaf swings (%s)" % str(order)): return
	if not assert_condition(at_latch.size() == 2 and absf(at_latch[0]) > deg_to_rad(10.0) and is_equal_approx(at_latch[1], closed_rotation),
		"By the time the latch lets go the handle is turned and the leaf has not moved (%s)" % str(at_latch)): return

	# 7. Stepping through ends the slice with Elias's own record.
	var trigger := office.get_node_or_null("OfficeExitTrigger") as Area3D
	if not assert_condition(trigger != null, "There is a threshold trigger"): return
	var card := office.shift_end_card
	if not assert_condition(card != null, "End card is wired"): return
	if not assert_condition(not card.is_running(), "End card is idle before the operator leaves"): return

	office._on_exit_body_entered(office.player)
	if not assert_condition(card.is_running(), "Walking out plays the end card"): return
	if not assert_condition(card.visible, "End card is shown"): return
	if not assert_condition(office.player.is_movement_locked, "The operator stops walking once the slice ends"): return
	# Plan 9.6: the record of the night is the ledger's and the duty sheet's,
	# in the room; walking out lays no record over it, and none can leak.
	var body_text := card.body_label.text if card.body_label != null else ""
	if not assert_condition(body_text.is_empty() and not card.body_label.visible and not card.title_label.visible,
		"Walking out lays no record over the room"): return
	if not assert_condition(not body_text.contains("WATER") and not body_text.contains("WATCHER"), "The walk-out never leaks message content"): return

	# 8. No door-zone z-fighting, overlapping walls, or doorway furniture clutter.
	var floor_node := office.get_node_or_null("Floor") as CSGBox3D
	var landing_floor := office.get_node_or_null("LandingFloor") as CSGBox3D
	if not assert_condition(floor_node != null and landing_floor != null, "Office and landing floors exist"): return
	var floor_end_z := floor_node.global_position.z + floor_node.size.z * 0.5
	var landing_start_z := landing_floor.global_position.z - landing_floor.size.z * 0.5
	if not assert_condition(landing_start_z >= floor_end_z - 0.001, "LandingFloor does not overlap coplanarly with Office Floor (no z-fighting at threshold)"): return

	var sw_left := office.get_node_or_null("SouthWall_Left") as CSGBox3D
	var sw_right := office.get_node_or_null("SouthWall_Right") as CSGBox3D
	var sw_top := office.get_node_or_null("SouthWall_Top") as CSGBox3D
	var frame_left := door_node.get_node_or_null("FrameLeft") as CSGBox3D
	var frame_right := door_node.get_node_or_null("FrameRight") as CSGBox3D
	var frame_top := door_node.get_node_or_null("FrameTop") as CSGBox3D
	if not assert_condition(sw_left != null and sw_right != null and sw_top != null and frame_left != null and frame_right != null and frame_top != null, "South wall segments and door frame exist"): return
	var sw_left_max_x := sw_left.global_position.x + sw_left.size.x * 0.5
	var sw_right_min_x := sw_right.global_position.x - sw_right.size.x * 0.5
	var sw_top_min_y := sw_top.global_position.y - sw_top.size.y * 0.5
	var frame_min_x := frame_left.global_position.x - frame_left.size.x * 0.5
	var frame_max_x := frame_right.global_position.x + frame_right.size.x * 0.5
	var frame_max_y := frame_top.global_position.y + frame_top.size.y * 0.5
	if not assert_condition(sw_left_max_x <= frame_min_x + 0.005 and sw_right_min_x >= frame_max_x - 0.005 and sw_top_min_y >= frame_max_y - 0.005, "SouthWall segments do not overlap coplanarly with SouthDoor frame"): return

	var threshold := door_node.get_node_or_null("Threshold") as CSGBox3D
	var gap_glow := office.get_node_or_null("DoorGapGlow") as CSGBox3D
	if not assert_condition(threshold != null and gap_glow != null, "Door threshold and gap glow exist"): return
	if not assert_condition(threshold.size.y >= 0.015 and threshold.size.y <= 0.025 and gap_glow.global_position.y > threshold.global_position.y + threshold.size.y * 0.5 + 0.002, "Door threshold sits cleanly on the floor and DoorGapGlow clears it without z-fighting"): return

	var service_table := office.get_node_or_null("FilingTable") as Node3D
	var commit_desk := office.get_node_or_null("CopyCommitDesk") as Node3D
	var dawn_board := office.get_node_or_null("DawnEvidence") as Node3D
	if not assert_condition(service_table != null and commit_desk != null and dawn_board != null, "South-side furniture and handover board exist"): return
	var commit_top := commit_desk.get_node_or_null("DeskTop") as CSGBox3D
	if not assert_condition(commit_top != null and not commit_top.visible, "Toy CSG CopyCommitDesk frame is hidden in favor of real table geometry"): return
	if not assert_condition(service_table.global_position.distance_to(Vector3(commit_desk.global_position.x, 0.0, commit_desk.global_position.z)) < 0.08, "Real wooden table carries CopyCommitDesk as one integrated filing station"): return
	if not assert_condition(service_table.global_position.distance_to(office.get_node("SouthDoor").global_position) > 1.5
		and service_table.global_position.distance_to(office.get_node("CornerStove").global_position) > 1.5, "Integrated filing station is clear of the doorway and separated from the hot stove"): return
	# The table's top has to meet the commit desk's own collision top, or the
	# option plates hang in the air above it.
	var table_box: AABB = (service_table as VisualInstance3D).global_transform * (service_table as VisualInstance3D).get_aabb()
	var commit_solid := commit_desk.get_node_or_null("Solid/Top") as CollisionShape3D
	var commit_top_y: float = commit_solid.global_position.y + (commit_solid.shape as BoxShape3D).size.y * 0.5 if commit_solid != null else -1.0
	if not assert_condition(commit_top_y > 0.0 and absf(table_box.end.y - commit_top_y) < 0.02, "The filing table top meets the commit desk bearing surface (%.3f vs %.3f)" % [table_box.end.y, commit_top_y]): return
	if not assert_condition(absf(dawn_board.global_position.z - office.get_node("SouthDoor").global_position.z) < 0.30
		and dawn_board.global_position.y > commit_desk.global_position.y, "Night Handover board hangs on the exit wall above desk height"): return
	var handover_frame := dawn_board.get_node("Frame") as CSGBox3D
	var sconce_back := office.get_node("OfficeStorytellingProps/FilingDeskSconceBack") as CSGBox3D
	var sconce_body := office.get_node("OfficeStorytellingProps/FilingDeskSconce") as CSGCylinder3D
	var board_right := handover_frame.global_position.x + handover_frame.size.x * 0.5
	var sconce_left := minf(sconce_back.global_position.x - sconce_back.size.x * 0.5,
		sconce_body.global_position.x - sconce_body.radius)
	if not assert_condition(board_right < sconce_left, "The filing sconce stands clear of the handover board"): return

	print("--- All Office Door Tests PASSED (%d assertions) ---" % _assertions_passed)
	quit(0)

func create_timer_wait(seconds: float) -> Signal:
	return create_timer(seconds).timeout

func assert_condition(condition: bool, message: String) -> bool:
	if condition:
		_assertions_passed += 1
		print("  PASS: ", message)
		return true
	printerr("  FAIL: ", message)
	quit(1)
	return false
