extends SceneTree
## Phase D exterior dressing contract.
##
## The screenshot-2 bugs were all "the artwork disagrees with the world": five
## posters floating at 3.75 m with nothing under them, a wanted bill standing
## perpendicular to the wall it was pasted on, two jail lights laid over solid
## stone, and four bank stones whose flat undersides hovered over the gravel.
## These assertions are the geometric claims that stop that class of bug, plus
## the phase gating that keeps the new life restrained.

const PROPS := "res://assets/models/town/roadside_props.glb"
const JAIL := "res://assets/models/town/stone_calaboose.glb"
const LIFE := preload("res://scripts/town/black_creek_street_life.gd")
## The creek bed and the east bank tops the boulders stand on.
const BED_TOP := -0.425
const BANK_TOP := 0.265
const PLATFORM := 0.30

var _fails := 0

func _initialize() -> void:
	_run.call_deferred()

func _ok(cond: bool, what: String) -> void:
	if cond:
		print("  PASS: " + what)
	else:
		print("  FAIL: " + what)
		_fails += 1

## glTF splits duplicate node names ("FrontWest", "FrontWest2") and mangles the
## minus sign in "SlitBar-1.44"; match the stem and read the box instead.
func _boxes(node: Node) -> Dictionary:
	var out := {}
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		out[String(mi.name)] = (mi as MeshInstance3D).get_aabb()
	return out

func _run() -> void:
	var props := (load(PROPS) as PackedScene).instantiate() as Node3D
	root.add_child(props)
	var jail := (load(JAIL) as PackedScene).instantiate() as Node3D
	jail.position = Vector3(26.0, 0.0, 6.0)
	root.add_child(jail)
	await process_frame
	var boxes := _boxes(props)
	var jail_boxes := _boxes(jail)

	# --- screenshot 2a: no bill may hang in the air off a telegraph pole. ---
	var pole_bills: Array[String] = []
	for name in boxes:
		if name.begins_with("PolePoster"):
			pole_bills.append(name)
	_ok(pole_bills.is_empty(), "no PolePoster survives in roadside_props %s" % str(pole_bills))
	# The eye-height, pole-wrapped broadside in black_creek_telegraph_lines.gd is
	# the replacement; its own placement is asserted where it is built.

	# --- screenshot 2b: four angular boulders bedded on the bank, not floating. ---
	var boulders: Array[String] = []
	for name in boxes:
		if name.begins_with("CreekBoulder") and name.right(1).is_valid_int():
			boulders.append(name)
	boulders.sort()
	_ok(boulders.size() == 4, "four creek boulders (%d)" % boulders.size())
	for i in boulders.size():
		var name := boulders[i]
		var box: AABB = boxes[name]
		var ground := BANK_TOP if i == 3 else BED_TOP
		_ok(absf(box.position.y - ground) < 0.02,
			"%s is bedded on its ground (base %.3f vs %.3f)" % [name, box.position.y, ground])
		_ok(box.size.y > 0.35, "%s stands above the gravel (%.2f m)" % [name, box.size.y])
		var mesh := props.find_child(name, true, false) as MeshInstance3D
		if mesh == null:
			_ok(false, "%s has a mesh" % name)
			continue
		# A drum keeps one radius per ring; a chipped block does not.
		var verts: PackedVector3Array = mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var radii := {}
		for v in verts:
			if v.y > 0.02:
				radii[snappedf(Vector2(v.x, v.z).length(), 0.01)] = true
		_ok(radii.size() >= 5, "%s is faceted, not a drum (%d radii)" % [name, radii.size()])
		_ok(box.size.x > 0.5 and box.size.z > 0.5, "%s reads at street distance" % name)

	# The bill sits on the porch noticeboard; the cell lights are cut through the rear wall.
	var poster: AABB = jail_boxes.get("WantedPoster", AABB(Vector3.INF, Vector3.ZERO))
	var backing: AABB = jail_boxes.get("WantedBackingBoard", AABB())
	_ok(poster.size.z < 0.002, "WantedPoster is flat against the street-facing board")
	_ok(absf(poster.position.z - backing.end.z) < 0.01, "WantedPoster touches its backing")
	_ok(poster.position.x > backing.position.x and poster.end.x < backing.end.x,
		"WantedPoster stays inside the board's width")
	_ok(poster.position.y > backing.position.y and poster.end.y < backing.end.y,
		"WantedPoster stays inside the board's height")
	_ok(jail_boxes.has("MarshalBoard") and jail_boxes.has("JailSignIron"), "office mounts its name and blade signs")
	_ok(jail_boxes.has("PorchBottomTread") and jail_boxes.has("PorchUpperTread"), "office has both approach treads")
	var lining_ok := true
	var bar_ok := true
	var split_ok := true
	for side in ["W", "E"]:
		var lining: AABB = jail_boxes.get("SlitLining" + side, AABB())
		lining_ok = lining_ok and lining.size.x > 0.5 and lining.position.z > -4.0
		for i in range(3):
			var bar: AABB = jail_boxes.get("SlitBar%s%d" % [side, i], AABB())
			bar_ok = bar_ok and bar.size.y > 0.65 and bar.end.z < lining.position.z - 0.2
		var opening_center := lining.get_center()
		opening_center.z = -4.0
		for name in jail_boxes:
			if name.begins_with("CellRear") and (jail_boxes[name] as AABB).has_point(opening_center):
				split_ok = false
	_ok(lining_ok, "both rear lights carry a dark lining inset in the stone")
	_ok(bar_ok, "iron bars sit between the rear face and the dark lining")
	_ok(split_ok, "stonework leaves the center of both rear lights open")

	# --- work props: each one rests on what it stands on. ---
	for pair in [["DepotCrateA", PLATFORM], ["DepotSack", PLATFORM],
			["QuenchTub", 0.0], ["StoreHogshead", 0.0], ["StoreCrate", 0.0],
			["TroughBucket", 0.0], ["CurryBrush", 0.0]]:
		var name := String(pair[0])
		if not boxes.has(name):
			_ok(false, "%s exists" % name)
			continue
		var box: AABB = boxes[name]
		_ok(absf(box.position.y - float(pair[1])) < 0.03,
			"%s rests on its support (base %.3f)" % [name, box.position.y])
	var crate_a: AABB = boxes.get("DepotCrateA", AABB(Vector3.INF, Vector3.ZERO))
	var crate_b: AABB = boxes.get("DepotCrateB", AABB(Vector3.INF, Vector3.ZERO))
	_ok(crate_b.position.y > crate_a.position.y and crate_b.position.y < crate_a.end.y + 0.05,
		"the second depot crate stacks on the first")
	var tub: AABB = boxes.get("QuenchTub", AABB(Vector3.INF, Vector3.ZERO))
	_ok(boxes.has("QuenchWater") and (boxes["QuenchWater"] as AABB).position.y > tub.position.y,
		"the quench tub holds water")

	# --- restrained life: phase gating, licensed clips, no free physics. ---
	var life := LIFE.new()
	life.name = "StreetLifeProbe"
	root.add_child(life)
	var host := Node3D.new()
	root.add_child(host)
	life.build(host, Node3D.new(), Vector3.ZERO, false)
	var mist: Array[MeshInstance3D] = []
	var wren: AudioStreamPlayer3D = null
	var creek: AudioStreamPlayer3D = null
	for child in life.get_children():
		if child is MeshInstance3D and String(child.name).begins_with("CreekMist"):
			mist.append(child as MeshInstance3D)
		if child.name == "CottonwoodWren":
			wren = child as AudioStreamPlayer3D
		if child.name == "CreekReach":
			creek = child as AudioStreamPlayer3D
	_ok(mist.size() == 2, "two low mist sheets lie on the creek reach (%d)" % mist.size())
	_ok(creek != null and creek.stream != null and creek.bus == &"Ambience",
		"the creek reach has its own Ambience bed emitter")
	if wren != null:
		_ok(wren.stream != null and wren.bus == &"Ambience", "the wren rides the Ambience bus")
		_ok(wren.max_distance <= 70.0, "the wren is local, not global (%.0f m)" % wren.max_distance)
		_ok(wren.stream.get_length() < 3.0,
			"the wren plays one recorded call (%.2f s), not a music bed" % wren.stream.get_length())
	life.apply_preset(&"DAWN")
	var dawn := 0
	for sheet in mist:
		dawn += int(sheet.visible)
	_ok(dawn == 2, "the mist shows at DAWN (%d)" % dawn)
	life.apply_preset(&"DAY_CLEAR")
	var day := 0
	for sheet in mist:
		day += int(sheet.visible)
	_ok(day == 0, "the mist is gone by mid-morning (%d)" % day)
	_ok(wren == null or not wren.playing, "no bird call is left running under the day preset")
	life.free()
	host.free()
	props.queue_free()
	jail.queue_free()
	_check_telegraph_clearance()
	print("-- Phase D dressing: %d failure(s)" % _fails)
	quit(1 if _fails else 0)

func _check_telegraph_clearance() -> void:
	var builder := TownArchitectureBuilder.new()
	root.add_child(builder)
	builder.build_town()
	var infra := builder.get_node("TelegraphAndLamps")
	var shafts: Array[MeshInstance3D] = []
	var segments: Array[MeshInstance3D] = []
	var colliders: Array[Vector2] = []
	for child in infra.get_children():
		if child is StaticBody3D and String(child.name).begins_with("PoleCollision"):
			colliders.append(Vector2(child.position.x, child.position.z))
		if child is not MeshInstance3D or child.mesh is not CylinderMesh:
			continue
		if child.mesh.height > 7.0:
			shafts.append(child)
		if is_equal_approx(child.mesh.top_radius, 0.012):
			segments.append(child)
	_ok(shafts.size() == 6 and not segments.is_empty(), "all six poles and the wire spans are present")
	var west_arrivals := 0
	for segment in segments:
		var axis: Vector3 = segment.transform.basis.y * segment.mesh.height * 0.5
		var end: Vector3 = segment.position + axis
		if segment.position.x < -18.0 and is_equal_approx(end.x, -18.0) and is_equal_approx(end.y, 6.71):
			west_arrivals += 1
	_ok(west_arrivals == 3, "all three western wires land on the third pole's insulators")
	var aligned := colliders.size() == shafts.size()
	for shaft in shafts:
		var pos := Vector2(shaft.position.x, shaft.position.z)
		aligned = aligned and pos in colliders
		for step_x in [-28.0, -10.0, 10.0, 22.0]:
			aligned = aligned and absf(pos.x - step_x) > 1.6
	_ok(aligned, "pole collision aligns with the uprights, outside the four north steps")
	_ok(infra.find_child("WeatheredBroadside", true, false) == null, "no redundant broadside on telegraph poles")
	for shell_name in ["SmithyShell", "PressShell", "OfficeShell", "MarshalOfficeShell",
			"MarshalPorch", "CalabooseShell", "DepotShell"]:
		var shell := builder.find_child(shell_name, true, false) as StaticBody3D
		var shape := shell.get_child(0) as CollisionShape3D
		var half: Vector3 = shape.shape.size * 0.5
		var bounds: AABB = shape.global_transform * AABB(-half, half * 2.0)
		var clear := true
		for shaft in shafts:
			clear = clear and not bounds.intersects(shaft.global_transform * shaft.get_aabb())
		for segment in segments:
			var axis: Vector3 = segment.global_transform.basis.y * segment.mesh.height * 0.5
			var at := segment.global_position
			clear = clear and bounds.grow(0.012).intersects_segment(at - axis, at + axis) == null
		_ok(clear, "poles and wires stay outside " + shell_name)
	var roof := builder.find_child("GabledRoof", true, false) as MeshInstance3D
	var roof_bounds: AABB = roof.global_transform * roof.get_aabb()
	var over_roof := true
	for segment in segments:
		var axis: Vector3 = segment.global_transform.basis.y * segment.mesh.height * 0.5
		var at := segment.global_position
		over_roof = over_roof and roof_bounds.grow(0.012).intersects_segment(at - axis, at + axis) == null
	_ok(over_roof, "wires clear the pitched smithy roof above its shell")
	builder.free()

func _piece(boxes: Dictionary, stem: String, x: float) -> AABB:
	var best: AABB = AABB()
	var found := false
	for name in boxes:
		if not name.begins_with(stem):
			continue
		var box: AABB = boxes[name]
		if absf(box.get_center().x - x) > 0.05:
			continue
		if not found or box.size.y > best.size.y:
			best = box
			found = true
	return best if found else AABB()
