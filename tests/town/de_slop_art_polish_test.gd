extends SceneTree

const ROOMS := ["miller_mercantile", "bcw_assay_office", "chronicle_print_shop", "crane_clinic"]
const MODELS := {
	"hero_burlap_sack_1890": 420, "hero_mercantile_scales_till": 900, "hero_halls_safe_1890": 900,
	"hero_assay_balance_1890": 950, "hero_printing_press_1890": 1350,
}
const SURFACES := ["cast_iron", "aged_brass", "burlap_cloth", "worn_enamel", "aged_paper", "painted_wood",
	"store_beadboard", "clinic_wallpaper"]
const TOWN_TEXTURES := "res://assets/textures/town_v2/"
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for stem: String in MODELS:
		_check_prop(stem, MODELS[stem])
	for stem: String in SURFACES:
		for suffix in ["albedo", "normal", "roughness"]:
			var texture := load(TOWN_TEXTURES + "surfaces/%s_%s.png" % [stem, suffix]) as Texture2D
			_check(texture != null and texture.get_size() == Vector2(256, 256), "%s %s is 256px" % [stem, suffix])
	var finishes := []
	for i in ROOMS.size():
		var path := "res://scenes/town/interiors/%s.tscn" % ROOMS[i]
		if not _check(change_scene_to_file(path) == OK, "Room boots: " + ROOMS[i]):
			continue
		await scene_changed
		await process_frame
		var room := current_scene
		var fittings := room.get_node_or_null("Furnishings") as Node3D
		if not _check(fittings != null, "Furnishings mount: " + ROOMS[i]):
			continue
		_check(room.targets.size() == 5, "Five unchanged interaction targets: " + ROOMS[i])
		_check_shadows(room)
		_check_grounding(fittings, i, finishes)
		_check_audio(room, i)
		if i == 0:
			await _check_miller(room, fittings)
		if i == 1:
			_check_assay(room, fittings)
		if i == 2:
			await _check_press(room, fittings)
	_check(finishes.size() == 4 and Array(finishes).all(func(piece): return piece != null),
		"Every room has a wall and panel material")
	var distinct := {}
	for f in finishes:
		distinct[f] = true
	_check(distinct.size() == 4, "All four wall/panel finishes are distinct")
	_check_dialogue()
	GameLocale.clear_test_override()
	quit(int(failures > 0))

func _check_prop(stem: String, budget: int) -> void:
	var scene := load("res://assets/models/props/town_interiors/%s.glb" % stem) as PackedScene
	if not _check(scene != null, "Imported prop: " + stem):
		return
	var prop := scene.instantiate()
	var triangles := 0
	var colors := PackedColorArray()
	for mesh_node: MeshInstance3D in prop.find_children("*", "MeshInstance3D", true, false):
		for i in mesh_node.mesh.get_surface_count():
			var arrays := mesh_node.mesh.surface_get_arrays(i)
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			triangles += roundi((indices.size() if not indices.is_empty() else arrays[Mesh.ARRAY_VERTEX].size()) / 3.0)
			if mesh_node.name != &"Glazing":
				var surface_colors: Variant = arrays[Mesh.ARRAY_COLOR]
				if _check(surface_colors != null and surface_colors.size() == arrays[Mesh.ARRAY_VERTEX].size(),
						"Per-vertex AO stream: %s/%s/%d" % [stem, mesh_node.name, i]):
					colors.append_array(surface_colors)
				var mat := mesh_node.mesh.surface_get_material(i) as StandardMaterial3D
				_check(mat != null and mat.albedo_texture != null and mat.albedo_texture.get_size() == Vector2(256, 256),
					"Embedded 256px atlas: %s/%s/%d" % [stem, mesh_node.name, i])
	_check(triangles > 0 and triangles <= budget, "%s: %d triangles <= %d" % [stem, triangles, budget])
	_check(Array(colors).any(func(c): return c.r < 0.90) and Array(colors).any(func(c): return c.r > 0.91),
		"AO is nonuniform, not a white placeholder: " + stem)
	prop.free()

func _check_grounding(fittings: Node3D, i: int, finishes: Array) -> void:
	var plaster: StandardMaterial3D
	var wood: StandardMaterial3D
	if i < 2:
		var shell := fittings.get_node("Miller Mercantile Shell" if i == 0 else "BCW Masonry Assay Shell")
		for mesh: MeshInstance3D in shell.find_children("*", "MeshInstance3D", true, false):
			for index in mesh.mesh.get_surface_count():
				var mat := mesh.get_active_material(index) as StandardMaterial3D
				if mat.resource_name == ("Beadboard" if i == 0 else "Lime plaster"):
					plaster = mat
				elif mat.resource_name == ("Bulkhead boards" if i == 0 else "Oiled walnut"):
					wood = mat
	else:
		var wall := fittings.get_node("RearWall") as MeshInstance3D
		var panel := fittings.get_node("Rear Wainscot") as MeshInstance3D
		plaster = wall.material_override as StandardMaterial3D
		wood = panel.material_override as StandardMaterial3D
	if not _check(plaster != null and wood != null, "Room has beadboard/wainscot materials"):
		return
	finishes.append([plaster.albedo_texture.resource_path, plaster.albedo_color,
		wood.albedo_texture.resource_path, wood.albedo_color])
	_check(plaster.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS,
		"Wall uses nearest-filtered PBR")
	var ground := fittings.get_node_or_null("RoomGrounding") as Node3D
	if not _check(ground != null, "Room has grounding assembly"):
		return
	for prefix in ["Skirting Board", "Contact Shadow", "Tracked Threshold Mud", "Woven Door Mat"]:
		_check(ground.find_child(prefix + "*", false, false) != null, "Grounding contains " + prefix)
	_check_window_haze(fittings, ground, i == 3)
	var diorama := ground.get_node_or_null("StreetDiorama")
	if i < 3:
		_check(diorama != null and diorama.get_node_or_null("Mountain Sky") != null, "Street and sky behind glass")
		_check(ground.find_child("Dusty Window Sunbeam", false, false) != null, "Window has a slanting beam")
		var pane := fittings.get_node("Front Window Glass") as MeshInstance3D
		var mat := pane.mesh.surface_get_material(0) as StandardMaterial3D
		_check(mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and mat.albedo_color.a < 0.30
			and not mat.emission_enabled and pane.cast_shadow == 0, "Thin, transparent, non-emissive glazing")
	else:
		_check(diorama == null and fittings.get_node_or_null("Stained Plaster Under Shutters") != null,
			"Clinic retains its closed shutters and damp plaster")

func _check_window_haze(fittings: Node3D, ground: Node3D, clinic: bool) -> void:
	var shafts := ground.find_children("Dusty Window Sunbeam*", "MeshInstance3D", false, false)
	_check(shafts.size() == (3 if clinic else 4), "Only the short light shafts mount: " + str(fittings.get_parent().name))
	var keep_clear := ["Cast-Iron Stove", "Lamp Oil Counter", "Rail Survey of 1885", "Rail Survey Frame"]
	for shaft: MeshInstance3D in shafts:
		var v: PackedVector3Array = shaft.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var start := (v[0] + v[1]) * 0.5
		var end := (v[2] + v[3]) * 0.5
		var fall := end - start
		var shader := shaft.material_override as ShaderMaterial
		_check(fall.z >= 1.8 and fall.z <= 2.2 and absf(fall.x) >= 0.35 and absf(fall.x) <= 0.55
			and absf(shaft.position.y + end.y - 0.03) < 0.01 and shader.get_shader_parameter("density") <= 0.041,
			"Window haze reaches the floor short, narrow and soft")
		var bounds := shaft.transform * shaft.mesh.get_aabb()
		for label in keep_clear:
			var obstacle := fittings.get_node_or_null(label) as MeshInstance3D
			if obstacle != null:
				_check(not bounds.intersects(obstacle.transform * obstacle.mesh.get_aabb()), "Haze clears " + label)

func _check_shadows(room: Node) -> void:
	var shadow_count := 0
	for light: Light3D in room.find_children("*", "Light3D", true, false):
		shadow_count += int(light.shadow_enabled)
	_check(shadow_count > 0 and shadow_count <= 2, "%d shadowed sources: %s" % [shadow_count, room.name])
	var env := (room.get_node("WorldEnvironment") as WorldEnvironment).environment
	_check(env.ambient_light_energy <= 0.2701 and env.ambient_light_energy >= 0.2199, "Ambient remains in polish range")

func _check_audio(room: Node, i: int) -> void:
	var audio := room.get_node("RoomAudio")
	for id in ["RoomTone", "WindowWind", "ExitLatch", "PaperFoley"]:
		var source := audio.get_node_or_null(id) as AudioStreamPlayer3D
		if _check(source != null and source.stream != null, "Positional audio: %s/%s" % [room.name, id]):
			var loop: bool = id in ["RoomTone", "WindowWind"]
			_check(source.bus == (&"Ambience" if loop else &"Foley"), "Correct audio bus: " + id)
			if loop:
				_check(source.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "Room loop set on stream copy")
			if DisplayServer.get_name() == "headless":
				_check(not source.playing, "No audio started in headless: " + id)
	var clock := audio.get_node_or_null("AuditorClock")
	_check((clock != null) == (i == 1), "Only the assay office has a ticking clock")

func _check_miller(room: Node, fittings: Node) -> void:
	var shell := fittings.get_node("Miller Mercantile Shell") as Node3D
	_check(shell.scene_file_path.ends_with("miller_mercantile_shell.glb"), "Miller uses the dedicated Blender shell")
	var ceiling := false
	var light_count := 0
	var ao: Array[Color] = []
	for mesh: MeshInstance3D in shell.find_children("*", "MeshInstance3D", true, false):
		for index in mesh.mesh.get_surface_count():
			var mat := mesh.get_active_material(index) as StandardMaterial3D
			var colors: Variant = mesh.mesh.surface_get_arrays(index)[Mesh.ARRAY_COLOR]
			if _check(mat != null and mat.vertex_color_use_as_albedo and colors != null,
					"Shell surface uses baked vertex AO: %d" % index):
				ao.append_array(colors)
				ceiling = ceiling or (mat.resource_name == "Pressed tin" and mat.normal_texture != null)
	_check(ceiling and ao.any(func(c): return c.r < .82) and ao.any(func(c): return c.r > .92),
		"Stamped ceiling uses scan relief; shell AO has real seam contrast")
	for light: Light3D in fittings.find_children("Ceiling Kerosene Fill*", "Light3D", true, false):
		light_count += int(not light.shadow_enabled)
	_check(light_count == 2, "Two chandelier fills are non-shadowing")
	_check(fittings.has_node("Ruled Miller Ledger") and not fittings.has_node("Leaves"), "Curved ledger replaces stripe geometry")
	_check(fittings.has_node("Glass Counter Display") and fittings.has_node("Coopered Island Barrel and Crate"),
		"Counter display and trading island mount")
	_check(fittings.find_child("Postal Cells A–Z", true, false) != null, "Postal case has an A–Z plate")
	var stove := fittings.get_node_or_null("Cast-Iron Stove") as MeshInstance3D
	_check(stove != null and stove.mesh.resource_path.ends_with("/stove_static.res"), "Authored stove mounted")
	var fill := stove.get_node_or_null("Stove Firebox Fill") as OmniLight3D
	_check(fill != null and not fill.shadow_enabled and is_equal_approx(fill.omni_range, 1.6),
		"Stove lifts locally without consuming a shadow slot")
	_check(stove.get_node_or_null("Recessed Firebox Glow") != null and not fittings.has_node("Stovepipe"),
		"Original wall flue has no duplicate riser; grate has a recessed glow")
	var sacks := 0
	var proxy := false
	for m: MeshInstance3D in fittings.find_children("*", "MeshInstance3D", true, false):
		if str(m.mesh.resource_path).contains("hero_burlap_sack_1890"):
			sacks += 1
		proxy = proxy or (m.mesh is SphereMesh and not "Flame" in m.name)
	_check(sacks == 6 and not proxy, "Six sewn sacks replace all sphere proxies")
	var hud := room.get_node("TownHudStrip/TopLeftStrip") as HBoxContainer
	for language in ["ru", "en"]:
		GameLocale.lock_language_for_test(language)
		room.refresh_locale()
		await process_frame
		await process_frame
		var purse := room.hud_label as Label
		var hint := room.get_node("TownHudStrip/TopLeftStrip/NotebookHint") as Label
		_check(purse.text.begins_with("Карман:" if language == "ru" else "Purse:") and hint.text.begins_with("[J]"),
			"Wallet and [J] prompt refresh: " + language)
		_check(not purse.get_global_rect().intersects(hint.get_global_rect()) and hud.get_global_rect().end.x < 320,
			"Compact non-overlapping HUD footprint: " + language)

func _check_assay(room: Node, fittings: Node) -> void:
	for model in [["BCW Masonry Assay Shell", "bcw_assay_shell.glb"],
			["West Wall Brick Muffle Furnace", "hero_assay_furnace_1890.glb"]]:
		var prop := fittings.get_node_or_null(model[0]) as Node3D
		if not _check(prop != null and prop.scene_file_path.ends_with(model[1]), "Assay uses Blender " + model[0]):
			continue
		var shadowed := false
		var open := false
		for mesh: MeshInstance3D in prop.find_children("*", "MeshInstance3D", true, false):
			for i in mesh.mesh.get_surface_count():
				var mat := mesh.get_active_material(i) as StandardMaterial3D
				var colors: Variant = mesh.mesh.surface_get_arrays(i)[Mesh.ARRAY_COLOR]
				if _check(mat != null and mat.vertex_color_use_as_albedo and colors != null,
						"BCW imported AO: %s/%d" % [model[0],i]):
					for color: Color in colors:
						shadowed = shadowed or color.r < .81
						open = open or color.r > .92
		_check(shadowed and open, "BCW ambient occlusion has baked contrast: " + model[0])
	var lights := fittings.find_children("Green Pendant Fill*", "OmniLight3D", true, false)
	_check(lights.size() == 2 and lights.all(func(l): return not l.shadow_enabled), "Two non-shadowing green lamps")
	_check(fittings.has_node("Curved Wages Ledger") and fittings.has_node("Curved Assay Book")
		and not fittings.has_node("Leaves"), "BCW uses the curved book kit instead of strip geometry")
	_check(fittings.find_child("Turned Walnut Cashier Spindle", true, false) != null
		and fittings.find_child("Walnut Reagent Cabinet",true,false) != null, "Assay cage and walnut cabinet mount")
	_check(room.has_node("ArthurSterling") and room.has_node("TownHudStrip/TopLeftStrip/NotebookHint"),
		"BCW retains Sterling and the notebook HUD")

func _check_press(room: Node, fittings: Node) -> void:
	var wheel := fittings.wheel as Node3D
	if not _check(wheel != null and wheel.name == &"Flywheel" and wheel.get_parent().name == &"Press Frame",
			"Press owns an imported, movable Flywheel"):
		return
	var cycle_start := wheel.rotation.x
	fittings.cycle_press()
	await create_timer(0.23).timeout
	_check(absf(wheel.rotation.x - cycle_start) > 0.01, "Press crank rotates the imported flywheel")
	var foley := room.get_node("RoomAudio/PressFoley") as AudioStreamPlayer3D
	_check(foley.bus == &"Foley" and is_equal_approx(foley.pitch_scale, 0.58), "Press has pitched mechanical Foley")

func _check_dialogue() -> void:
	var incorrect := RegEx.create_from_string("(?i)\\bVance\\b|Вэнс")
	for name in ["sterling", "jed", "hank", "matteo"]:
		var graph := load("res://data/dialogue/%s_day1.tres" % name) as DialogueGraphData
		for line: DialogueNodeData in graph.nodes:
			_check(incorrect.search(line.text_ru) == null and incorrect.search(line.text_en) == null,
				"No wrong surname: %s/%s" % [name, line.node_id])
		var greet := graph.get_node_by_id(&"greet")
		if name == "sterling":
			var spur := graph.get_node_by_id(&"sterling_spur")
			_check(greet.text_ru.contains("Мистер Крейн") and greet.text_en.contains("Mr. Crane")
				and spur.text_ru.contains("Мистер Крейн") and spur.text_en.contains("Mr. Crane"),
				"Sterling addresses Mr. Crane in both branches and locales")
		elif name == "matteo":
			var candles := graph.get_node_by_id(&"matteo_candles")
			_check(candles.text_ru.contains("старый доктор") and candles.text_en.contains("old doctor")
				and not candles.text_en.contains("among them"), "Eleven miners; Dr. Crane is not one of them")
		else:
			_check(greet.text_ru.contains("Элиас") and greet.text_en.contains("Elias"), "First name greeting: " + name)
	var report := FileAccess.get_file_as_string("res://data/town/assay_water_report_1885.tres")
	_check(report.contains("rust-colored") and not report.contains("rust-coloured"), "Assay spelling matches Colorado")

func _check(ok: bool, message: String) -> bool:
	failures += int(not ok)
	print("  %s: %s" % ["PASS" if ok else "FAIL", message])
	return ok
