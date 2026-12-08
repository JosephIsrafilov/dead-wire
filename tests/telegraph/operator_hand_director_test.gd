extends SceneTree

const OFFICE := preload("res://scenes/office/m1_office.tscn")
const FORM := preload("res://materials/style_tests/form_night_copy.tres")
const Hand := OperatorHandDirector.HandState
const View := SeatedStationController.View

var _failures := 0
var _beats: Array[float] = []
var _office: M1OfficeController
var _hand: OperatorHandDirector
var _station: SeatedStationController
var _rig: WriterRig
var _session: TelegraphSessionController
var _campaign: CampaignStateStore
var _world: WorldStateStore
var _cramp: GlassArmCramp

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	_campaign = root.get_node("CampaignState")
	_world = root.get_node("WorldState")
	_campaign.reset_for_new_game()
	_world.reset_for_new_game()
	_office = OFFICE.instantiate()
	root.add_child(_office)
	await process_frame
	await process_frame
	_office.get_node("IntroCard").skip_immediately()
	_office.get_node("ShiftArrival").skip_immediately()
	_office.get_node("HankPrologueBriefing")._finish()
	_office.get_node("LampLife").set_wick_immediate(1.0)
	_session = _office.session_controller
	_session.scheduler.auto_process = false
	_office.shift_director.set_process(false)
	_session.set_process(false)
	_hand = _office.get_node("OperatorHandDirector")
	_station = _office.get_node("SeatedStationController")
	_rig = _session.transcript_paper.get_writer_rig()
	_cramp = _office.get_node("GlassArmCramp")
	_hand.set_process(false)
	_check_asset()
	_check_grip_geometry()
	await _check_posture_and_key()
	_check_writing()
	_check_tapping()
	_check_cramp()
	_office._presentation_container.queue_free()
	for frame in 6:
		await process_frame
	await create_timer(0.25).timeout
	print("OperatorHandDirector: %d failures" % _failures)
	quit(int(_failures > 0))

func _check_asset() -> void:
	check(ResourceLoader.exists("res://assets/models/operator/operator_right_hand_v2.glb"), "Skinned right hand imported")
	var skeleton := _hand.skeleton
	var names := ["shoulder_root", "upper_arm", "forearm", "wrist", "palm"]
	for i in names.size():
		var idx := skeleton.find_bone(names[i])
		check(idx >= 0 and skeleton.get_bone_parent(idx) == i - 1, "Arm chain: " + names[i])
	for name in ["thumb", "index", "middle", "ring", "pinky"]:
		var parent := skeleton.find_bone("palm")
		for joint in range(1, 4):
			var label := "%s_%d" % [name, joint]
			var idx := skeleton.find_bone(label)
			check(idx >= 0 and skeleton.get_bone_parent(idx) == parent, "Digit chain: " + label)
			parent = idx
	check(skeleton.get_bone_count() == 21 and _hand.pen_socket.bone_name == "pen_socket", "One 21-bone skeleton with pen socket")
	var tris := 0
	var layers_ok := true
	var matte_ok := true
	var skin_luma := 0.0
	var cuff_luma := 0.0
	for node in _hand.model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		layers_ok = layers_ok and mesh.layers == 2
		if mesh.get_parent().name == "Pen":
			continue
		tris += mesh.mesh.get_faces().size() / 3
		var mat := mesh.material_override as StandardMaterial3D
		matte_ok = matte_ok and mat.roughness >= 0.995 and mat.specular_mode == BaseMaterial3D.SPECULAR_DISABLED \
			and mat.vertex_color_use_as_albedo and mat.vertex_color_is_srgb \
			and mat.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST
		if String(mesh.name).begins_with("Skin"):
			skin_luma = _texture_luma(mesh, mat)
		elif String(mesh.name).begins_with("Cuff"):
			cuff_luma = _texture_luma(mesh, mat)
	check(tris >= 700 and tris <= 1400, "Asset triangle budget: %d" % tris)
	check(layers_ok and _hand.model.find_children("*", "CollisionObject3D", true, false).is_empty(),
		"All hand and pen meshes on layer 2, no collision")
	check(matte_ok and skin_luma < FORM.albedo_color.get_luminance(), "Matte skin and textiles, nearest atlas, skin darker than Form 19")
	check(cuff_luma - skin_luma >= 0.15, "Cuff/skin luminance: %.3f / %.3f (difference %.3f)" %
		[cuff_luma, skin_luma, cuff_luma - skin_luma])
	check(_hand._poses.size() == 5, "Five imported production poses")

func _texture_luma(mesh: MeshInstance3D, mat: StandardMaterial3D) -> float:
	var atlas := mat.albedo_texture.get_image()
	if atlas.is_compressed():
		atlas.decompress()
	var uv: PackedVector2Array = mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	var sum := 0.0
	for point in uv:
		var pixel := Vector2i(point * Vector2(atlas.get_size()))
		sum += (atlas.get_pixelv(pixel) * mat.albedo_color).get_luminance()
	return sum / uv.size()

func _check_grip_geometry() -> void:
	var skel := _hand.skeleton
	_hand._set_pose(&"pen_grip", &"pen_grip", 0.0, 0.0)
	skel.force_update_all_bone_transforms()
	var skin := _hand.model.find_child("Skin*", true, false) as MeshInstance3D
	var shaft := _hand.pen_socket.get_node("Pen/Shaft") as MeshInstance3D
	var nib := _hand.pen_nib
	var shaft_box := shaft.get_aabb()
	var nib_box := nib.get_aabb()
	var bottom := shaft.position.y + shaft_box.position.y
	var top := shaft.position.y + shaft_box.end.y
	var nib_top := nib.position.y + nib_box.end.y
	var tip := nib.position.y + nib_box.position.y
	var radius := (shaft.mesh as CylinderMesh).bottom_radius
	var min_gap := {"thumb_3": INF, "index_3": INF, "middle_3": INF}
	var palm_inside := 0
	var to_pen := _hand._pen.global_transform.affine_inverse() * skel.global_transform
	var source := skin.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var joints: PackedInt32Array = source[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = source[Mesh.ARRAY_WEIGHTS]
	var stride := joints.size() / vertices.size()
	var skinned := _skinned_vertices(skin, source)
	var paper_y := (to_pen.affine_inverse() * Vector3(0, tip, 0)).y
	var posed := PackedVector3Array()
	var palm_x := -INF
	var free_x := -INF
	var paper_clearance := INF
	for i in vertices.size():
		var p := to_pen * skinned[i]
		posed.append(p)
		var r := Vector2(p.x, p.z).length()
		var wrist_weight := 0.0
		for k in stride:
			var w := weights[i * stride + k]
			if w < 0.2:
				continue
			var bind := joints[i * stride + k]
			var name := String(skin.skin.get_bind_name(bind))
			if name == "palm":
				palm_x = maxf(palm_x, skinned[i].x)
			elif name.begins_with("ring_") or name.begins_with("pinky_"):
				free_x = maxf(free_x, skinned[i].x)
			elif name == "wrist":
				wrist_weight = w
			if w < 0.5:
				continue
			if name == "palm" and r < radius and p.y >= bottom and p.y <= top:
				palm_inside += 1
			if min_gap.has(name) and w > 0.72:
				if name != "middle_3" and not (p.y - tip >= 0.023 and p.y - tip <= 0.032):
					continue
				var gap := Vector2(absf(r - radius), maxf(0.0, maxf(bottom - p.y, p.y - top))).length()
				min_gap[name] = minf(min_gap[name], gap)
		if wrist_weight < 0.5:
			paper_clearance = minf(paper_clearance, skinned[i].y - paper_y)
	check(is_finite(free_x) and is_finite(palm_x) and free_x <= palm_x + 0.008,
		"Writing ring/pinky extend %.3f mm beyond palm (limit 8 mm)" % ((free_x - palm_x) * 1000))
	check(paper_clearance >= -0.002, "Writing skin clearance above nib plane: %.3f mm" % (paper_clearance * 1000))
	for name: String in min_gap:
		check(min_gap[name] <= 0.0025, "Tripod %s: %.3f mm from shaft" % [name, min_gap[name] * 1000])
	var holder := shaft.mesh as CylinderMesh
	var planes: Array[Plane] = [Plane(Vector3.UP, top), Plane(Vector3.DOWN, -bottom)]
	# Circumscribed around the rendered mesh; can detect an edge/face crossing
	# even when all three vertices lie outside the holder.
	for side in holder.radial_segments:
		var a := TAU * side / holder.radial_segments
		planes.append(Plane(Vector3(cos(a), 0.0, sin(a)), radius))
	var indices: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	var hits := 0
	for t in range(0, indices.size(), 3):
		var face: Array[Vector3] = [posed[indices[t]], posed[indices[t + 1]], posed[indices[t + 2]]]
		if _crosses_convex(face, planes):
			hits += 1
	check(hits == 0, "Whole hand against capped shaft: %d / %d intersecting triangles" % [hits, indices.size() / 3])
	check(palm_inside == 0, "No palm vertices intersect holder: %d" % palm_inside)
	check(nib_top >= bottom - 0.0005 and _hand._pen.has_node("Ferrule"),
		"Nib/Shaft overlap: %.3f mm; joint has ferrule" % ((nib_top - bottom) * 1000))
	var tilt := rad_to_deg(asin(absf(shaft.global_basis.y.normalized().y)))
	check(tilt >= 35 and tilt <= 60, "Writing holder angle: %.2f degrees" % tilt)
	var button := _hand.model.find_child("PearlButton*", true, false) as MeshInstance3D
	var cuff := _hand.model.find_child("Cuff*", true, false) as MeshInstance3D
	var radial := button.get_aabb().get_center() - cuff.get_aabb().get_center()
	var button_angle := rad_to_deg(atan2(radial.x, radial.y))
	check(button_angle >= 75 and button_angle <= 90, "Pearl button on ulnar edge: %.1f degrees" % button_angle)

func _skinned_vertices(skin: MeshInstance3D, source: Array) -> PackedVector3Array:
	var skel := _hand.skeleton
	var vertices: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var joints: PackedInt32Array = source[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = source[Mesh.ARRAY_WEIGHTS]
	var stride := joints.size() / vertices.size()
	var bind_pose: Array[Transform3D] = []
	for bind in skin.skin.get_bind_count():
		var bone := skel.find_bone(skin.skin.get_bind_name(bind))
		bind_pose.append(skel.get_bone_global_pose(bone) * skin.skin.get_bind_pose(bind))
	var posed := PackedVector3Array()
	for i in vertices.size():
		var point := Vector3.ZERO
		for k in stride:
			point += (bind_pose[joints[i * stride + k]] * vertices[i]) * weights[i * stride + k]
		posed.append(point)
	return posed

func _crosses_convex(face: Array[Vector3], planes: Array[Plane]) -> bool:
	for plane in planes:
		var clipped: Array[Vector3] = []
		var prev: Vector3 = face.back()
		var dp := plane.distance_to(prev)
		for cur in face:
			var dc := plane.distance_to(cur)
			if (dp <= 0.0) != (dc <= 0.0):
				clipped.append(prev.lerp(cur, dp / (dp - dc)))
			if dc <= 0.0:
				clipped.append(cur)
			prev = cur
			dp = dc
		if clipped.is_empty():
			return false
		face = clipped
	return true

func _check_desk_frame(label: String) -> void:
	_office.player._update_camera_pose()
	var camera := _office.player.camera
	var skel := _hand.skeleton
	var palm := skel.to_global(skel.get_bone_global_pose(skel.find_bone("palm")).origin)
	var index := _hand.model.to_global(_hand._index_model_position())
	var points: Array[Vector2] = []
	var inside := true
	var cuff := skel.to_global(skel.get_bone_global_pose(skel.find_bone("wrist")).origin)
	for world in [palm, index, cuff]:
		var pixel := camera.unproject_position(world) * Vector2(1920, 1080) / camera.get_viewport().get_visible_rect().size
		points.append(pixel)
		inside = inside and not camera.is_position_behind(world) and Rect2(0, 0, 1920, 995).has_point(pixel)
	check(inside, "DESK %s palm / index / cuff at 1920x1080: %s" % [label, points])

	check(points[2].y > points[0].y and points[2].x > points[0].x,
		"DESK %s sleeve approaches from five o'clock" % label)

func _check_posture_and_key() -> void:
	_hand._process(0.15)
	check(_hand.state == Hand.HIDDEN and not _hand.model.visible, "Standing: hidden")
	_office.operator_seat.sit_duration = 0.0
	_office.operator_seat.approach_duration = 0.0
	_office.operator_seat.sit()
	await physics_frame
	await physics_frame
	await process_frame
	_station._pointer_inside = false
	_station._update_camera(1.0, false)
	_hand._process(0.15)
	check(_hand.state == Hand.IDLE_AT_KEY and not _hand.model.visible and not _hand.pen_nib.is_visible_in_tree(),
		"Seated quiet DESK: idle hand stowed off-screen")
	var key := _session.telegraph_key
	key.begin_manual_hold()
	_hand._process(0.06)
	check(_hand.state == Hand.KEYING and _hand.model.visible and _hand._key_blend == 1.0 and _hand._presence == 1.0,
		"Key press brings hand from off-screen to key in 60 ms")
	_check_desk_frame("keying")
	var face := _hand._knob.to_global(Vector3(0, OperatorHandDirector.KNOB_FACE_Y, 0))
	var index := _hand.model.to_global(_hand._index_model_position())
	var middle := _hand.model.to_global(_hand._middle_model_position())
	var pad_error := maxf(absf(index.y - face.y), absf(middle.y - face.y))
	check(pad_error < 0.002 and index.distance_to(face) < 0.021 and middle.distance_to(face) < 0.021,
		"Both pads contact the moving ebonite face (max height error %.3f mm)" % (pad_error * 1000))
	var thumb := _hand._knob.to_local(_hand.model.to_global(_hand._thumb_model_position()))
	var thumb_radius := Vector2(thumb.x, thumb.z).length()
	var skirt_radius := lerpf(0.025, 0.022, clampf((thumb.y + 0.002) / 0.016, 0.0, 1.0))
	check(thumb.x < 0 and thumb.y > -0.003 and thumb.y < 0.015 and absf(thumb_radius - skirt_radius) < 0.003,
		"Thumb pad contacts the left ebonite skirt: local %s, radial gap %.3f mm" %
		[thumb, (thumb_radius - skirt_radius) * 1000])
	var register := _session.get_node("TapeRegister/Body/AuthoredStatic") as MeshInstance3D
	var sleeve := _hand.model.find_child("Sleeve*", true, false) as MeshInstance3D
	_check_mesh_clearance(sleeve, register, "keying sleeve vs register")
	for view in [View.LEFT_SIGNAL, View.RIGHT_FILING]:
		_station.current_view = view
		_hand._process(0.15)
		check(_hand.state == Hand.HIDDEN and not _hand.model.visible, "Hand hidden in view %d" % view)
	_station.current_view = View.DESK
	_hand._process(0.06)
	_office.document_viewer.open_document("hand_test", "Test", "Test")
	check(_hand.state == Hand.HIDDEN and not _hand.model.visible, "Viewer hides active hand synchronously")
	_hand._process(0.15)
	check(_hand.state == Hand.HIDDEN, "Viewer keeps hand hidden")
	_office.document_viewer.close_document()
	_hand._process(0.06)
	check(_hand.state == Hand.KEYING and _hand.model.visible, "Closing viewer restores active keying hand")
	var pause := _office.get_node("PauseMenu") as PauseMenu
	check(pause.pause() and paused and _hand.state == Hand.HIDDEN and not _hand.model.visible,
		"Pause hides the hand before freezing the scene tree")
	pause.resume()
	_hand._process(0.06)
	check(_hand.state == Hand.KEYING and _hand.model.visible, "Resuming restores the active keying hand")
	key.end_manual_hold()
	key.set_press_amount(0.0)
	_hand._process(0.25)
	check(_hand.state == Hand.IDLE_AT_KEY and not _hand.model.visible, "Releasing key stows the idle hand off-screen")
	var amendment := _office.get_node("DeskAmendment") as DeskAmendment
	amendment._cramp_hold = 0.28
	_hand._process(0.15)
	check(_hand.state == Hand.CRAMP_CLAW and _hand.cramp_weight >= 0.55 and _hand.model.visible, "Physical spasm takes priority")
	_check_desk_frame("cramp")
	amendment._cramp_hold = 0.0
	_hand._process(0.25)
	check(_hand.state == Hand.IDLE_AT_KEY and not _hand.model.visible, "Release restores stowed idle")

func _check_idle_clearance(label: String) -> void:
	var skin := _hand.model.find_child("Skin*", true, false) as MeshInstance3D
	var key := _session.telegraph_key
	for path in ["AuthoredStatic", "Lever/AuthoredLever"]:
		_check_mesh_clearance(skin, key.get_node(path) as MeshInstance3D, "%s vs %s" % [label, path])
	var register := _session.get_node("TapeRegister/Body/AuthoredStatic") as MeshInstance3D
	var sleeve := _hand.model.find_child("Sleeve*", true, false) as MeshInstance3D
	_check_mesh_clearance(sleeve, register, "%s sleeve vs register" % label)

func _check_mesh_clearance(mesh: MeshInstance3D, obstacle: MeshInstance3D, label: String) -> void:
	var source := mesh.mesh.surface_get_arrays(0)
	var posed := _skinned_vertices(mesh, source)
	var indices: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	var box := obstacle.get_aabb()
	var planes: Array[Plane] = [Plane(Vector3.RIGHT, box.end.x), Plane(Vector3.LEFT, -box.position.x),
		Plane(Vector3.UP, box.end.y), Plane(Vector3.DOWN, -box.position.y),
		Plane(Vector3.BACK, box.end.z), Plane(Vector3.FORWARD, -box.position.z)]
	var to_part := obstacle.global_transform.affine_inverse() * _hand.skeleton.global_transform
	var local := PackedVector3Array()
	var vertices_inside := 0
	for point in posed:
		var p := to_part * point
		local.append(p)
		vertices_inside += int(box.has_point(p))
	var hits := 0
	for t in range(0, indices.size(), 3):
		if _crosses_convex([local[indices[t]], local[indices[t + 1]], local[indices[t + 2]]], planes):
			hits += 1
	check(vertices_inside == 0 and hits == 0, "%s: %d vertices / %d triangles in hardware bounds" %
		[label, vertices_inside, hits])

func _check_support(label: String) -> void:
	var palm := _hand.model.to_global(OperatorHandDirector.PALM_SUPPORT)
	var cuff := _hand.model.to_global(OperatorHandDirector.CUFF_SUPPORT)
	var desk := _office.get_node("DeskSetup/DeskSolid/CollisionShape3D") as CollisionShape3D
	var size := (desk.shape as BoxShape3D).size
	var bounds := desk.global_transform * AABB(-size * 0.5, size)
	var support_zone := bounds.grow(0.004)
	var min_support := 0.0 if _hand.state == Hand.IDLE_AT_KEY else -0.002
	check(support_zone.has_point(palm) and support_zone.has_point(cuff) and palm.y >= bounds.end.y + min_support
		and cuff.y >= bounds.end.y + min_support, "Desk supports %s heel / cuff: %.2f / %.2f mm above wood" %
		[label, (palm.y - bounds.end.y) * 1000, (cuff.y - bounds.end.y) * 1000])

	var skin := _hand.model.find_child("Skin*", true, false) as MeshInstance3D
	var min_y := INF
	for point in _skinned_vertices(skin, skin.mesh.surface_get_arrays(0)):
		min_y = minf(min_y, _hand.skeleton.to_global(point).y)
	check(min_y >= bounds.end.y - 0.0005 and min_y < bounds.end.y + 0.004,
		"Skinned hand at %s: lowest surface %.2f mm from wood" % [label, (min_y - bounds.end.y) * 1000])

func _check_writing() -> void:
	var paper := _session.transcript_paper
	check(_office.load_scenario_by_index(2), "Production WATCHER scenario loads")
	_rig.begin_writing("MJ WATCHER")
	_rig.advance_presentation(1.0)
	(paper.get_node("RestingPen") as Node3D).show()
	check(_rig.request_glyph_motion(0, "MJ WATCHER"), "WriterRig requests unchanged prefix glyph")
	_hand._process(0.15)
	check(_hand.state == Hand.WRITING_DELEGATED and _hand.pen_nib.is_visible_in_tree(), "Delegated writing shows attached pen")
	check(not paper.get_node("RestingPen").visible and not _rig.get_node("Sleeve").visible,
		"No second pen or legacy writing hand")
	var before := _hand.cramp_weight
	check(not _hand.false_word_active, "Matching prefix doesn't tense")
	_check_nib("matching prefix")
	_rig.advance_presentation(1.0)
	check(_rig.request_glyph_motion(2, "MJ WATCHER"), "WriterRig requests first false-word glyph")
	_rig.advance_presentation(0.01)
	_hand._process(0.014)
	check(_hand.false_word_active and is_equal_approx(_hand.cramp_weight - before, 0.35),
		"WATER → WATCHER increases claw weight by 0.35")
	var reference := _rig.get_pen_nib_world_transform().basis.orthonormalized()
	var socket := _hand.skeleton.get_bone_global_pose(_hand.pen_socket.bone_idx).basis
	var straight_axis := (reference * _hand._writer_reference.inverse() * socket.y).normalized()
	var new_axis := _hand.pen_nib.global_basis.y.normalized()
	check(absf(rad_to_deg(straight_axis.angle_to(new_axis)) - 7.0) < 1.5, "False word adds about seven degrees of pen tilt")
	_check_nib("false word")
	_rig.reset()

func _check_nib(label: String) -> void:
	var center_error := _hand.pen_nib.global_position.distance_to(_rig.get_pen_nib_world_transform().origin)
	var point := Vector3(0, -0.011, 0)
	var expected_tip := _rig.get_pen_nib_world_transform() * point
	var tip_error := _hand.pen_nib.to_global(point).distance_to(expected_tip)
	check(center_error < 0.003 and tip_error < 0.002, "Nib tracks %s: %.3f mm center / %.3f mm tip" %
		[label, center_error * 1000, tip_error * 1000])

func _check_tapping() -> void:
	var director := _office.shift_director
	director._phase = ShiftDirector.Phase.WAITING
	director._slot_index = 2
	director._phase_timer = 3.0
	_hand.finger_tapped.connect(func(offset: float) -> void: _beats.append(offset))
	_hand._process(0.02)
	_hand._quiet_input_age = 0.0
	check(_session.start_transmission(), "Real scheduler starts wire for fairness test")
	var schedule := _session.scheduler.get_active_schedule()
	_rig.reset()
	_hand._process(2.1)
	check(_hand.state == Hand.IDLE_AT_KEY and _beats.is_empty(), "No taps over live Morse even in WAITING")
	_session.scheduler.cancel()
	_hand._quiet_input_age = 0.0
	_hand._process(1.99)
	check(_hand.state == Hand.IDLE_AT_KEY, "Cannot tap before two seconds without input")
	_hand._process(0.02)
	check(_hand.state == Hand.UNCONSCIOUS_TAP and _beats == [0.0], "Quiet third-slot hook starts the tap at 0.00")
	_check_desk_frame("tap")
	_check_support("first tap")
	var desk := _office.get_node("DeskSetup/DeskSolid/CollisionShape3D") as CollisionShape3D
	var box := desk.shape as BoxShape3D
	var bounds := desk.global_transform * AABB(-box.size * 0.5, box.size)
	var pad := _hand.model.to_global(_hand._index_model_position())
	check(absf(pad.y - bounds.end.y) < 0.002 and bounds.grow(0.001).has_point(pad),
		"The tapping fingertip lands on actual desk wood: %.3f mm" % ((pad.y - bounds.end.y) * 1000))
	_hand._process(0.21)
	check(_beats == [0.0], "Second tap not emitted early")
	_hand._process(0.01)
	_hand._process(0.36)
	check(_beats == [0.0, 0.22, 0.58], "Exactly three tap offsets: 0.00, 0.22, 0.58")
	_hand._process(0.2)
	_hand._process(2.5)
	check(_hand.state == Hand.IDLE_AT_KEY and _beats.size() == 3, "No repeated series during 18 s cooldown")
	_hand._cooldown = 0.0
	_hand._process(0.01)
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(19, 0)
	_hand._input(motion)
	check(_hand.state == Hand.IDLE_AT_KEY and not _hand._tap_audio.playing, "Mouse motion >18 px cancels immediately")
	_hand._cooldown = 0.0
	_hand._process(2.1)
	check(_hand.state == Hand.UNCONSCIOUS_TAP, "Can start a new isolated series after input settles")
	check(_session.scheduler.start(schedule), "Scheduler restarts during a tap series")
	check(_hand.state == Hand.IDLE_AT_KEY and not _hand._tap_audio.playing, "playback_started kills pose and sound synchronously")
	_session.scheduler.cancel()

func _check_cramp() -> void:
	check(_cramp.get_cramp_visual_intensity() == 0.0, "Night 1 has no Glass Arm intensity")
	_campaign.day_index = 2
	(_office.get_node("TensionDirector") as TensionDirector).activate(_office)
	_cramp.activate(_office, _campaign)
	_cramp._tension.menace = 0.0
	check(is_equal_approx(_cramp.get_cramp_visual_intensity(), 0.68), "Unmedicated Night 2 intensity")
	var key := _session.telegraph_key
	key.set_enabled(true)
	key.press()
	_hand._process(0.02)
	check(_cramp.is_cramp_delay_active() and _hand.state == Hand.CRAMP_CLAW, "Queued physical key contact seizes the hand")
	_campaign.add_pocket_item(&"flint_tonic")
	check(is_equal_approx(_cramp.get_cramp_visual_intensity(), 0.32), "One remedy reduces intensity")
	_campaign.add_pocket_item(&"pipe_tobacco")
	check(is_equal_approx(_cramp.get_cramp_visual_intensity(), 0.12), "Both remedies reduce intensity")
	_world.set_fact(&"drank_well_water", true)
	check(is_equal_approx(_cramp.get_cramp_visual_intensity(), 0.37), "Well water adds exactly 0.25")
	_campaign.intoxication_level = 0.5
	_cramp._tension.menace = 0.4
	check(is_equal_approx(_cramp.get_cramp_visual_intensity(), 0.67), "Alcohol and menace add their separate weights")

func check(condition: bool, message: String) -> void:
	if condition:
		print("  PASS: ", message)
	else:
		_failures += 1
		printerr("  FAIL: ", message)
