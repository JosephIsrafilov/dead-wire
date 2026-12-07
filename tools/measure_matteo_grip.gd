extends SceneTree
## Sample the runtime skinned triangles in left-hand space, not the model's rest pose.

const ACTOR := preload("res://scripts/town/foundation_named_actor.gd")
const OUT := "res://.dream-loop/goal_overhaul/phase6_work/grip.json"
const CLIPS := [&"idle_prop", &"talk_nod", &"react_tell"]

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var actor := ACTOR.new()
	actor.role = &"matteo"
	root.add_child(actor)
	var skeleton: Skeleton3D = actor.skeleton
	var attachment := skeleton.get_node("SignatureProp") as BoneAttachment3D
	var offset := attachment.get_child(0) as Node3D
	var body: MeshInstance3D
	for candidate: MeshInstance3D in actor.get_node("Model").find_children("*", "MeshInstance3D", true, false):
		if candidate.skin != null:
			body = candidate
			break
	if body == null:
		printerr("Missing skinned body")
		quit(1)
		return
	var ap: AnimationPlayer = actor.animation_player
	var hand := skeleton.find_bone("LeftHand")
	var elbow := skeleton.find_bone("LeftLowerArm")
	var right := skeleton.find_bone("RightHand")
	var right_elbow := skeleton.find_bone("RightLowerArm")
	var frames := []
	for cue in CLIPS:
		ap.play(cue, 0, 0)
		var stop := roundi(ap.get_animation(cue).length * 30)
		var step := 1 if "--dense" in OS.get_cmdline_user_args() else 5
		for frame in range(0, stop + 1, step):
			ap.seek(frame / 30.0, true)
			ap.advance(0.0)
			skeleton.force_update_all_bone_transforms()
			await process_frame
			var hand_global := skeleton.global_transform * skeleton.get_bone_global_pose(hand)
			var elbow_global := skeleton.global_transform * skeleton.get_bone_global_pose(elbow)
			var forearm := hand_global.origin - elbow_global.origin
			var right_hand := skeleton.get_bone_global_pose(right)
			var right_lower := skeleton.get_bone_global_pose(right_elbow)
			var axis := (right_hand.origin - right_lower.origin).normalized()
			# Humanoid retargeting gives the forearm and hand different rest-frame rolls.
			var lower_rest := skeleton.get_bone_global_rest(right_elbow).basis
			var hand_rest := skeleton.get_bone_global_rest(right).basis
			var neutral := right_lower.basis * (lower_rest.inverse() * hand_rest.x)
			var across := neutral.slide(axis).normalized()
			var edge := right_hand.basis.x.slide(axis).normalized()
			var book_basis := hand_global.basis * offset.basis
			var local := hand_global.affine_inverse()
			var m := _skin(body, skeleton)
			var relative := local * body.global_transform
			frames.append({"clip": cue, "frame": frame, "tris": _triangles(m, relative, 0.30),
				"up": _vector(local.basis * Vector3.UP), "lateral": _vector(local.basis * Vector3.RIGHT),
				"forward": _vector(local.basis * Vector3.BACK), "forearm": _vector(local.basis * forearm.normalized()),
				"wrist": _vector(hand_global.origin), "right_wrist": _vector(right_hand.origin),
				"book_up": book_basis.y.normalized().dot(Vector3.UP),
				"right_edge": -right_hand.basis.x.normalized().dot(Vector3.RIGHT), "right_twist": rad_to_deg(across.angle_to(edge))})
	var prop: Array = []
	for mesh: MeshInstance3D in offset.find_children("*", "MeshInstance3D", true, false):
		prop.append_array(_triangles(mesh.mesh, offset.global_transform.affine_inverse() * mesh.global_transform, INF))
	var json := FileAccess.open(OUT, FileAccess.WRITE)
	json.store_string(JSON.stringify({"frames": frames, "prop": prop,
		"offset": _vector(offset.position), "rotation": _vector(offset.rotation_degrees)}))
	print("Sampled ", frames.size(), " poses and ", prop.size(), " actual breviary triangles")
	quit()

func _skin(body: MeshInstance3D, skeleton: Skeleton3D) -> ArrayMesh:
	var result := ArrayMesh.new()
	for surface in body.mesh.get_surface_count():
		var arrays := body.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var stride := roundi(bones.size() / float(vertices.size()))
		var matrices: Array[Transform3D] = []
		for i in body.skin.get_bind_count():
			var bone := skeleton.find_bone(body.skin.get_bind_name(i))
			if bone < 0:
				bone = body.skin.get_bind_bone(i)
			matrices.append(skeleton.get_bone_global_pose(bone) * body.skin.get_bind_pose(i))
		for i in vertices.size():
			var skinned := Vector3.ZERO
			for j in stride:
				var k := i * stride + j
				if weights[k] > 0.0:
					skinned += (matrices[bones[k]] * vertices[i]) * weights[k]
			vertices[i] = skinned
		arrays[Mesh.ARRAY_VERTEX] = vertices
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result

func _vector(v: Vector3) -> Array:
	return [v.x, v.y, v.z]

func _triangles(mesh: Mesh, place: Transform3D, radius: float) -> Array:
	var result := []
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var count := indices.size() if not indices.is_empty() else pos.size()
		for j in range(0, count, 3):
			var a := place * pos[indices[j] if not indices.is_empty() else j]
			var b := place * pos[indices[j+1] if not indices.is_empty() else j+1]
			var c := place * pos[indices[j+2] if not indices.is_empty() else j+2]
			# An enclosing triangle can cross the grip volume even if its three vertices lie outside it.
			var lo := a.min(b).min(c)
			var hi := a.max(b).max(c)
			if radius == INF or (lo.x <= radius and hi.x >= -radius and lo.y <= radius and hi.y >= -radius
					and lo.z <= radius and hi.z >= -radius):
				result.append([_vector(a), _vector(b), _vector(c)])
	return result
