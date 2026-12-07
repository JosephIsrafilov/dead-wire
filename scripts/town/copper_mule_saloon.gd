extends Node3D

const TOWN := "res://scenes/town/black_creek_exterior.tscn"
const PRINTS := preload("res://scripts/town/period_print_surface.gd")
const STOVE := preload("res://assets/models/stove_v1/stove_static.res")
const PAUSE_SCENE := preload("res://scenes/ui/pause_menu.tscn")
const TIN_MUG := preload("res://assets/models/office_props_v1/tin_cup.res")
const DOCUMENT_VIEWER_SCENE := preload("res://scenes/ui/document_viewer.tscn")
const RUBY_MODEL := preload("res://assets/models/npc/ruby_delacroix.glb")
const RUBY_GRAPH := preload("res://data/dialogue/ruby_day1.tres")
const NPC_ANIM_LIBRARY := preload("res://assets/animations/town_npc_library.res")
const PROP_RUBY_CARDS := preload("res://assets/models/props/npc/prop_ruby_cards.glb")
const RUBY_CLIPS := {
	&"idle_prop": &"ruby_card_idle",
	&"talk_nod": &"ruby_card_talk",
	&"react_tell": &"ruby_card_react",
}
const RUNNER_TEXTURE := preload("res://assets/textures/town_v2/print/copper_mule_runner.png")
const CHANDELIER_ENERGY := 2.05

const STOVE_FIRE_SFX := preload("res://audio/sfx/town/saloon_stove_fire.wav")
const WINDOW_WIND_SFX := preload("res://audio/sfx/town/saloon_window_wind.wav")

const PRINT_DAMASK := preload("res://assets/textures/town_v2/print/damask.png")
const PRINT_MENU := preload("res://assets/textures/town_v2/print/menu.png")
const PRINT_WHISKEY := preload("res://assets/textures/town_v2/print/whiskey.png")
const PRINT_SILVER_SPUR := preload("res://assets/textures/town_v2/print/silver_spur.png")
const PRINT_BEER := preload("res://assets/textures/town_v2/print/beer.png")
const PRINT_CALENDAR := preload("res://assets/textures/town_v2/print/calendar_april_1890.png")
const PRINT_STREET_SKY := preload("res://assets/textures/town_v2/print/saloon_street_sky.png")
const BRICK_ALBEDO := preload("res://assets/textures/town_v2/brick_albedo.png")
const MUD_ALBEDO := preload("res://assets/textures/town_v2/road_albedo.png")

const PBR_TEXTURES := {
	"mahogany": {
		"albedo": preload("res://assets/textures/town_v2/mahogany_albedo.png"),
		"normal": preload("res://assets/textures/town_v2/mahogany_normal.png"),
		"roughness": preload("res://assets/textures/town_v2/mahogany_roughness.png"),
	},
	"plank": {
		"albedo": preload("res://assets/textures/town_v2/plank_albedo.png"),
		"normal": preload("res://assets/textures/town_v2/plank_normal.png"),
		"roughness": preload("res://assets/textures/town_v2/plank_roughness.png"),
	},
	"plaster": {
		"albedo": preload("res://assets/textures/town_v2/plaster_albedo.png"),
		"normal": preload("res://assets/textures/town_v2/plaster_normal.png"),
		"roughness": preload("res://assets/textures/town_v2/plaster_roughness.png"),
	},
}

var _wood: StandardMaterial3D
var _pine: StandardMaterial3D
var _brass: StandardMaterial3D
var _iron: StandardMaterial3D
var _bottle_mats: Array[StandardMaterial3D] = []
var _box_meshes: Dictionary = {}
var _cyl_meshes: Dictionary = {}
var _departing := false
var _exit: Interactable
var _pause_menu: PauseMenu = null
var _document_viewer: DocumentViewer = null
var _notebook_toast: CaseNotebookToast = null
var _dialogue: LivingCinemaDirector
var _bar_service: SaloonBarService
var _faro: FaroTableController
var thoughts: DawnWalkThoughts
var _chandeliers: Array[SpotLight3D] = []
var _flame_time := 0.0

func _ready() -> void:
	RoomMicroFoley.mount(self, "CopperMuleSaloon", Vector3(-4, 1.8, -5.8))
	_wood = _pbr("mahogany", Color("cc987a"), Vector3(3, 1.5, 1), 0.43)
	_pine = _pbr("plank", Color("c6ad91"), Vector3(3, 2, 1), 0.9)
	_brass = _paint("b68a4e", 0.46, 0.65)
	_iron = _paint("312a25", 0.65, 0.48)
	for tint in ["566344", "784930", "765e37", "55473b"]:
		_bottle_mats.append(_paint(tint, 0.29, 0.13))
	_shell()
	_bar()
	_furniture()
	_lights()
	add_child(preload("res://scripts/town/saloon_air_atmosphere.gd").new())
	_build_exit()
	thoughts = DawnWalkThoughts.new()
	thoughts.name = "DawnWalkThoughts"
	add_child(thoughts)
	_build_dialogue()
	preload("res://scripts/town/saloon_counter_supplies.gd").mount(self)
	preload("res://scripts/town/saloon_hall_props.gd").mount(self)
	preload("res://scripts/town/saloon_lively_hall.gd").mount(self)
	_start_room_ambience()

func _build_dialogue() -> void:
	var hud := LivingCinemaHud.new()
	hud.name = "LivingCinemaHud"
	add_child(hud)
	_dialogue = LivingCinemaDirector.new()
	_dialogue.name = "LivingCinemaDirector"
	add_child(_dialogue)
	_dialogue.configure($Player as PlayerController, hud, _pause_menu)
	var fx := SaloonIntoxicationFx.new()
	fx.name = "SaloonIntoxicationFx"
	add_child(fx)
	fx.configure($Player as PlayerController)
	_bar_service = SaloonBarService.new()
	_bar_service.name = "SaloonBarService"
	add_child(_bar_service)
	_bar_service.configure($Player as PlayerController, _dialogue, hud, fx)
	var silas := $SilasVance as PSXNpcActor
	var graph := silas.get("dialogue_graph") as DialogueGraphData
	silas.interaction_requested.connect(func(actor: PSXNpcActor) -> void:
		_dialogue.start_dialogue(actor, graph))
	var ruby := TownNpcActor.new()
	ruby.name = "RubyDelacroix"
	ruby.position = Vector3(-3.57, 0.0, 2.42)
	ruby.rotation.y = PI
	ruby.model_scene = RUBY_MODEL
	ruby.shared_animation_library = NPC_ANIM_LIBRARY
	ruby.clip_map = RUBY_CLIPS
	ruby.dialogue_graph = RUBY_GRAPH
	ruby.player_camera = ($Player as PlayerController).camera
	ruby.eye_height = 1.55
	ruby.focus_offset = Vector3(0.0, 1.38, 0.22)
	ruby.prompt_ru = "Поговорить с Руби"
	ruby.prompt_en = "Talk to Ruby"
	add_child(ruby)
	ruby.attach_prop(&"LeftHand", PROP_RUBY_CARDS, Vector3(-0.038, 0.075, 0.025), Vector3(-90.0, 180.0, 0.0))
	ruby.interaction_requested.connect(func(actor: PSXNpcActor) -> void:
		_dialogue.start_dialogue(actor, RUBY_GRAPH))
	_faro = FaroTableController.new()
	_faro.name = "FaroTableController"
	add_child(_faro)
	_faro.configure(self, $Player as PlayerController, ruby)
	_dialogue.set_action_handler(_handle_dialogue_action, _can_afford_dialogue_action)
	_dialogue.dialogue_started.connect(func(_actor, _graph): _sync_thoughts())
	_dialogue.dialogue_ended.connect(func(_actor, _graph): _sync_thoughts())
	_faro.table_opened.connect(_sync_thoughts)
	_faro.table_closed.connect(_sync_thoughts)


func _handle_dialogue_action(action_id: StringName, choice: DialogueChoiceData) -> StringName:
	if action_id == &"open_faro_table":
		call_deferred("_open_faro_from_dialogue")
		return &""
	if _bar_service != null:
		return _bar_service.handle_action(action_id, choice)
	return &""


func _can_afford_dialogue_action(action_id: StringName) -> bool:
	if action_id == &"open_faro_table":
		return true
	return _bar_service == null or _bar_service.can_afford(action_id)


func _open_faro_from_dialogue() -> void:
	if _dialogue != null:
		var cam_tween: Variant = _dialogue.get("_camera_tween")
		if cam_tween is Tween:
			(cam_tween as Tween).kill()
		if _dialogue.is_active():
			_dialogue.end_dialogue(true)
	var player := get_node_or_null("Player") as PlayerController
	if player != null:
		player.clear_dialogue_fov()
	if _faro != null:
		_faro.open_table()

func _start_room_ambience() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_room_source("SaloonStoveFire", STOVE_FIRE_SFX, Vector3(-4.40, 0.68, 5.65), -6.0, 11.0)
	_room_source("SaloonWindowWind", WINDOW_WIND_SFX, Vector3(3.34, 1.9, -6.54), -12.0, 9.0)

func _room_source(label: String, stream: AudioStream, point: Vector3, gain: float, reach: float) -> void:
	var source := AudioStreamPlayer3D.new()
	source.name = label
	source.stream = stream
	source.position = point
	source.bus = &"Ambience" if AudioServer.get_bus_index(&"Ambience") >= 0 else &"Master"
	source.volume_db = gain
	source.max_distance = reach
	source.finished.connect(func() -> void:
		if is_inside_tree() and is_instance_valid(source):
			source.play())
	add_child(source)
	source.play()

func _shell() -> void:
	var wallpaper := _pbr("plaster", Color("a35e55"), Vector3(4, 3, 1), 0.92)
	wallpaper.albedo_texture = PRINT_DAMASK
	var tin := _pbr("plaster", Color("564232"), Vector3(6, 6, 1), 0.58)
	tin.metallic = 0.34
	var floor_mat := _pbr("plank", Color("c4aa91"), Vector3(5, 6, 1), 0.90)
	_box("Pine flooring", Vector3(0, -0.10, 0), Vector3(10.8, 0.20, 13.2), floor_mat, true)
	_box("Pressed tin field", Vector3(0, 4.30, 0), Vector3(10.8, 0.10, 13.2), tin)
	var tin_squares: Array[Transform3D] = []
	var tin_lozenges: Array[Transform3D] = []
	var lozenge_basis := Basis(Vector3.UP, deg_to_rad(45.0))
	for x in range(-5, 6):
		for z in range(-6, 7):
			var p := Vector3(x, 4.231, z)
			tin_squares.append(Transform3D(Basis.IDENTITY, p))
			tin_lozenges.append(Transform3D(lozenge_basis, p + Vector3.DOWN * 0.03))
	_multimesh("StampedTinSquares", _get_box_mesh(Vector3(0.97, 0.06, 0.97)), tin_squares, tin)
	_multimesh("EmbossedLozenges", _get_box_mesh(Vector3(0.54, 0.035, 0.54)), tin_lozenges, tin)
	for z in [-5.6, -2.8, 0.0, 2.8, 5.6]:
		_box("Ceiling girder", Vector3(0, 4.02, z), Vector3(10.7, 0.28, 0.22), _wood)
	var stile_xforms: Array[Transform3D] = []
	for x in [-5.4, 5.4]:
		_box("Papered flank", Vector3(x, 2.15, 0), Vector3(0.20, 4.3, 13.2), wallpaper, true)
		_box("Tall wainscot", Vector3(x * 0.983, 0.575, 0), Vector3(0.21, 1.15, 13.2), _wood)
		_box("Milled dado rail", Vector3(x * 0.978, 1.15, 0), Vector3(0.24, 0.10, 13.2), _wood)
		for i in 22:
			stile_xforms.append(Transform3D(Basis.IDENTITY, Vector3(x * 0.957, 0.57, i * 0.59 - 6.2)))
	_multimesh("WainscotStiles", _get_box_mesh(Vector3(0.04, 1.01, 0.057)), stile_xforms, _wood)
	_box("Back wall", Vector3(0, 2.15, 6.54), Vector3(10.8, 4.3, 0.16), wallpaper, true)
	_box("Back dado", Vector3(0, 0.58, 6.42), Vector3(10.8, 1.16, 0.13), _wood)
	_front_wall(wallpaper)
	var mud_dark := _paint("554333", 0.96)
	mud_dark.albedo_texture = MUD_ALBEDO
	var mud_light := _paint("685544", 0.96)
	mud_light.albedo_texture = MUD_ALBEDO
	var dark_tracks: Array[Transform3D] = []
	var light_tracks: Array[Transform3D] = []
	for i in 22:
		var p := Vector3(sin(i * 2.39) * (0.28 + 0.023 * i), 0.002 + i * 0.0002, -6.15 + i * 0.13)
		var r := 0.12 + sin(i * 1.2) * 0.06
		var xform := Transform3D(Basis.from_scale(Vector3(r, 1.0, r * 1.5)), p)
		if i % 3 == 0:
			dark_tracks.append(xform)
		else:
			light_tracks.append(xform)
	var track_mesh := _get_cyl_mesh(1.0, 0.004, 7)
	_multimesh("MudTracksDark", track_mesh, dark_tracks, mud_dark)
	_multimesh("MudTracksLight", track_mesh, light_tracks, mud_light)

func _front_wall(wallpaper: Material) -> void:
	var pane := _paint("e0d4be", 0.20, 0.10)
	pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pane.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	pane.albedo_color = Color(0.88, 0.83, 0.74, 0.22)
	var dust_band := StandardMaterial3D.new()
	dust_band.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_band.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	dust_band.albedo_color = Color(0.46, 0.36, 0.26, 0.32)
	dust_band.roughness = 0.92
	var door_leaf := _pbr("mahogany", Color("8a5e48"), Vector3(1, 1, 1), 0.62)
	var wood_xforms: Array[Transform3D] = []
	for x in [-3.35, 3.35]:
		var suffix := "_L" if x < 0.0 else "_R"
		_box("Front kickplate" + suffix, Vector3(x, 0.45, -6.52), Vector3(4.12, 0.90, 0.20), _wood, true)
		_box("Front header" + suffix, Vector3(x, 3.56, -6.52), Vector3(4.12, 1.48, 0.20), wallpaper, true)
		var glass := _box("Drawn cylinder glass" + suffix, Vector3(x, 1.86, -6.56), Vector3(4.08, 1.92, 0.04), pane, true)
		glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sill_dust := _box("Window dust band" + suffix, Vector3(x, 1.02, -6.535), Vector3(4.06, 0.24, 0.015), dust_band)
		sill_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in range(-2, 3):
			wood_xforms.append(Transform3D(
				Basis.from_scale(Vector3(0.09, 2.01, 0.14)), Vector3(x + i * 1.03, 1.86, -6.46)))
		for y in [0.87, 2.36, 2.86]:
			wood_xforms.append(Transform3D(
				Basis.from_scale(Vector3(4.16, 0.09, 0.14)), Vector3(x, y, -6.46)))
	# Open framed saloon doorway & transom (no solid vestibule backing)
	for side in [-1.0, 1.0]:
		_box("Door jamb", Vector3(side * 1.24, 1.41, -6.52), Vector3(0.11, 2.82, 0.20), _wood, true)
	_box("Door header wall", Vector3(0.0, 3.59, -6.52), Vector3(2.58, 1.42, 0.20), wallpaper, true)
	_box("Door transom beam", Vector3(0.0, 2.34, -6.52), Vector3(2.44, 0.10, 0.19), _wood)
	_box("Door top casing", Vector3(0.0, 2.85, -6.52), Vector3(2.58, 0.10, 0.19), _wood)
	var transom := _box("Door transom glass", Vector3(0.0, 2.60, -6.55), Vector3(2.38, 0.44, 0.04), pane)
	transom.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mx in [-0.78, 0.0, 0.78]:
		wood_xforms.append(Transform3D(Basis.from_scale(Vector3(0.06, 0.48, 0.10)), Vector3(mx, 2.60, -6.49)))
	_multimesh("FrontWindowMullions", _get_box_mesh(Vector3.ONE), wood_xforms, _wood)
	# Folded-open storm doors tucked cleanly along vestibule cheeks
	for side in [-1.0, 1.0]:
		var sx: float = side * 1.18
		_box("Open storm leaf lower", Vector3(sx, 0.52, -6.92), Vector3(0.06, 1.00, 0.64), door_leaf)
		var storm_glass := _box("Open storm leaf sash", Vector3(sx, 1.56, -6.92), Vector3(0.04, 1.00, 0.56), pane)
		storm_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Carved batwing swinging doors with open daylight above and below
	for x in [-0.67, 0.67]:
		_box("Spring-hinged door leaf", Vector3(x, 1.0, -6.51), Vector3(1.13, 1.06, 0.065), door_leaf)
		_box("Batwing curved shoulder", Vector3(x * 1.26, 1.53, -6.51), Vector3(0.77, 0.10, 0.063), _wood)
		for dx in [-0.33, 0.0, 0.33]:
			_box("Raised stile", Vector3(x + dx, 1.0, -6.46), Vector3(0.055, 0.89, 0.037), _wood)
	_static_box("DoorwayBarrier", Vector3(0.0, 1.20, -6.78), Vector3(2.60, 2.40, 0.14))
	_front_street_diorama()

func _front_street_diorama() -> void:
	var diorama := Node3D.new()
	diorama.name = "SaloonStreetDiorama"
	add_child(diorama)
	var sun_plank := _unshaded_tex(PBR_TEXTURES["plank"]["albedo"] as Texture2D, Color(0.86, 0.78, 0.66))
	sun_plank.uv1_scale = Vector3(5.0, 3.0, 1.0)
	var sun_dirt := _unshaded_tex(MUD_ALBEDO, Color(0.84, 0.66, 0.46))
	sun_dirt.uv1_scale = Vector3(6.0, 5.0, 1.0)
	var sun_trim := _unshaded_col(Color(0.78, 0.62, 0.42))
	var sun_brick := _unshaded_tex(BRICK_ALBEDO, Color(0.88, 0.72, 0.66))
	sun_brick.uv1_scale = Vector3(3.0, 2.0, 1.0)
	var sun_timber := _unshaded_tex(PBR_TEXTURES["plank"]["albedo"] as Texture2D, Color(0.66, 0.59, 0.48))
	sun_timber.uv1_scale = Vector3(3.0, 2.5, 1.0)
	var sun_chronicle_trim := _unshaded_col(Color(0.32, 0.38, 0.31))
	var sun_slate := _unshaded_col(Color(0.32, 0.33, 0.35))
	var sun_pole := _unshaded_col(Color(0.30, 0.23, 0.17))

	_diorama_box(diorama, "DioramaPorchDeck", Vector3(0.0, -0.05, -8.15), Vector3(13.0, 0.16, 3.2), sun_plank)
	_diorama_box(diorama, "DioramaCanopy", Vector3(0.0, 3.55, -8.05), Vector3(13.0, 0.18, 2.9), sun_trim)
	_diorama_box(diorama, "DioramaDirtRoad", Vector3(0.0, -0.24, -17.0), Vector3(36.0, 0.12, 16.0), sun_dirt)
	_diorama_box(diorama, "DioramaNorthBoardwalk", Vector3(0.0, -0.10, -23.8), Vector3(36.0, 0.24, 2.4), sun_plank)

	var post_xforms: Array[Transform3D] = []
	for px in [-5.3, -2.5, 2.5, 5.3]:
		post_xforms.append(Transform3D(Basis.from_scale(Vector3(0.19, 3.35, 0.19)), Vector3(px, 1.72, -9.25)))
	for hx in [-4.0, -1.6, 1.6, 4.0]:
		post_xforms.append(Transform3D(Basis.from_scale(Vector3(0.13, 0.96, 0.13)), Vector3(hx, 0.40, -10.15)))
	post_xforms.append(Transform3D(Basis.from_scale(Vector3(3.0, 0.09, 0.09)), Vector3(-2.8, 0.80, -10.15)))
	post_xforms.append(Transform3D(Basis.from_scale(Vector3(3.0, 0.09, 0.09)), Vector3(2.8, 0.80, -10.15)))
	_multimesh_in(diorama, "DioramaPorchAndHitch", _get_box_mesh(Vector3.ONE), post_xforms, sun_trim)

	# Opposite street landmarks visible through windows & doorway
	_diorama_box(diorama, "DioramaWellCrib", Vector3(2.2, 0.55, -20.2), Vector3(1.45, 1.05, 1.45), sun_timber)
	_diorama_box(diorama, "DioramaWellRoof", Vector3(2.2, 2.48, -20.2), Vector3(2.15, 0.65, 1.85), sun_slate)
	_diorama_box(diorama, "DioramaAssayOffice", Vector3(10.0, 2.70, -27.2), Vector3(9.0, 5.4, 3.0), sun_brick)
	_diorama_box(diorama, "DioramaAssayCornice", Vector3(10.0, 5.45, -26.4), Vector3(9.3, 0.40, 1.6), sun_slate)
	_diorama_box(diorama, "DioramaPrintShop", Vector3(-9.5, 2.35, -27.0), Vector3(6.4, 4.7, 3.0), sun_timber)
	_diorama_box(diorama, "DioramaPrintTrim", Vector3(-9.5, 4.75, -26.4), Vector3(6.6, 0.55, 1.6), sun_chronicle_trim)

	var pole_xforms: Array[Transform3D] = []
	for px in [-7.5, 7.5]:
		pole_xforms.append(Transform3D(Basis.from_scale(Vector3(0.20, 6.2, 0.20)), Vector3(px, 2.90, -23.6)))
		pole_xforms.append(Transform3D(Basis.from_scale(Vector3(1.4, 0.12, 0.12)), Vector3(px, 5.55, -23.6)))
	pole_xforms.append(Transform3D(Basis.from_scale(Vector3(24.0, 0.025, 0.025)), Vector3(0.0, 5.55, -23.6)))
	pole_xforms.append(Transform3D(Basis.from_scale(Vector3(24.0, 0.025, 0.025)), Vector3(0.0, 5.20, -23.6)))
	pole_xforms.append(Transform3D(Basis.from_scale(Vector3(0.14, 1.50, 0.14)), Vector3(1.48, 1.75, -20.2)))
	pole_xforms.append(Transform3D(Basis.from_scale(Vector3(0.14, 1.50, 0.14)), Vector3(2.92, 1.75, -20.2)))
	_multimesh_in(diorama, "DioramaPolesAndWires", _get_box_mesh(Vector3.ONE), pole_xforms, sun_pole)

	var sky_mesh := QuadMesh.new()
	sky_mesh.size = Vector2(54.0, 18.0)
	var sky_mat := StandardMaterial3D.new()
	sky_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sky_mat.albedo_texture = PRINT_STREET_SKY
	sky_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	var sky_card := MeshInstance3D.new()
	sky_card.name = "DioramaSkyMountains"
	sky_card.position = Vector3(0.0, 6.4, -32.5)
	sky_card.mesh = sky_mesh
	sky_card.material_override = sky_mat
	sky_card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	diorama.add_child(sky_card)
	_build_window_sunbeams(diorama)

func _build_window_sunbeams(parent: Node3D) -> void:
	var beam_tex := _make_sunbeam_texture()
	var beam_mat := StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam_mat.albedo_texture = beam_tex
	beam_mat.albedo_color = Color(1.0, 0.90, 0.66, 0.075)
	var beam_mesh := QuadMesh.new()
	beam_mesh.size = Vector2(2.1, 4.4)
	var idx := 0
	for spec: Array in [[-3.35, -4.75, 0.08], [0.0, -4.65, 0.0], [3.35, -4.75, -0.08]]:
		var shaft := MeshInstance3D.new()
		shaft.name = "SaloonSunbeam_%d" % idx
		idx += 1
		shaft.mesh = beam_mesh
		shaft.material_override = beam_mat
		shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shaft.position = Vector3(float(spec[0]), 1.35, float(spec[1]))
		shaft.rotation = Vector3(-0.78, float(spec[2]), 0.0)
		parent.add_child(shaft)

func _make_sunbeam_texture() -> ImageTexture:
	var sz := 32
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in sz:
		var vy := float(y) / float(sz - 1)
		var v_fade := sin(vy * PI) * (1.0 - vy * 0.35)
		for x in sz:
			var vx := float(x) / float(sz - 1)
			var h_fade := sin(vx * PI)
			var a := clampf(pow(v_fade * h_fade, 1.35), 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(img)

func _unshaded_col(col: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	return mat

func _unshaded_tex(tex: Texture2D, tint: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = tex
	mat.albedo_color = tint
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	return mat

func _diorama_box(parent: Node3D, title: String, at: Vector3, size: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = title
	mi.position = at
	mi.mesh = _get_box_mesh(size)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

func _multimesh_in(
	parent: Node3D,
	title: String,
	shape: Mesh,
	xforms: Array[Transform3D],
	mat: Material
) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = shape
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var inst := MultiMeshInstance3D.new()
	inst.name = title
	inst.multimesh = mm
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)

func _static_box(title: String, at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = title
	body.position = at
	var col := CollisionShape3D.new()
	var volume := BoxShape3D.new()
	volume.size = size
	col.shape = volume
	body.add_child(col)
	add_child(body)

func _bar() -> void:
	var p := Vector3(2.40, 0, 3.78)
	_box("Counter cabinet", p + Vector3.UP * 0.51, Vector3(5.02, 1.02, 0.75), _wood, true)
	_box("Rounded bar cap", p + Vector3.UP * 1.017, Vector3(5.20, 0.106, 0.95), _wood)
	_box("Bar skirting", p + Vector3.UP * 0.09, Vector3(5.12, 0.18, 0.81), _wood)
	for i in 7:
		var a := p + Vector3(-2.14 + i * 0.71, 0.57, -0.39)
		_box("Mahogany panel surround", a, Vector3(0.62, 0.70, 0.063), _wood)
		_box("Raised panel", a + Vector3.FORWARD * 0.04, Vector3(0.47, 0.53, 0.058), _wood)
	_rod("Brass foot rail", Vector3(-0.12, 0.18, 3.16), Vector3(4.94, 0.18, 3.16), 0.034, _brass)
	for x in [0.02, 1.60, 3.19, 4.83]:
		_rod("Foot-rail mounting bracket", Vector3(x, 0.18, 3.16), Vector3(x, 0.10, 3.48), 0.027, _brass)
	_box("Back bar case", Vector3(2.38, 1.86, 6.06), Vector3(5.14, 3.46, 0.49), _wood, true)
	var silver := _paint("aaa8a0", 0.13, 0.91)
	for x in [0.81, 2.38, 3.95]:
		_box("Bevelled silvered plate", Vector3(x, 2.21, 5.792), Vector3(1.34, 1.50, 0.034), silver)
		for y in [1.43, 3.01]:
			_box("Gilt mirror edge", Vector3(x, y, 5.769), Vector3(1.42, 0.034, 0.07), _brass)
	for y in [1.09, 1.75, 2.35, 3.21, 3.46]:
		_box("Backbar moulding", Vector3(2.38, y, 5.71), Vector3(5.22, 0.10, 0.66), _wood)
	for x in [-0.11, 1.56, 3.16, 4.88]:
		_disc("Turned pilaster", Vector3(x, 2.26, 5.63), 0.081, 1.92, _wood, 12)
		for y in [1.35, 3.15]:
			_box("Capital", Vector3(x, y, 5.61), Vector3(0.22, 0.14, 0.24), _wood)
	var body_xforms := [[], [], [], []]
	var neck_xforms := [[], [], [], []]
	var cork_xforms: Array[Transform3D] = []
	var label_xforms: Array[Transform3D] = []
	var label_rot := Basis(Vector3.UP, PI)
	for shelf in [1.15, 1.81, 2.41]:
		for i in 20:
			if i % 5 == 2 and shelf > 2.0:
				continue
			var bp := Vector3(0.12 + i * 0.237, shelf, 5.59 - 0.03 * cos(i * 3))
			var t_idx := i % _bottle_mats.size()
			var h := 0.18 + 0.024 * (i % 5)
			var r := 0.05 + 0.009 * (i % 3)
			body_xforms[t_idx].append(Transform3D(Basis.from_scale(Vector3(r, h, r)), bp + Vector3.UP * h * 0.5))
			neck_xforms[t_idx].append(Transform3D(
				Basis.from_scale(Vector3(r * 0.48, 0.077, r * 0.48)), bp + Vector3.UP * (h + 0.037)))
			cork_xforms.append(Transform3D(
				Basis.from_scale(Vector3(r * 0.40, 0.027, r * 0.40)), bp + Vector3.UP * (h + 0.085)))
			if i % 3 != 0:
				label_xforms.append(Transform3D(
					label_rot * Basis.from_scale(Vector3(r * 1.56, h * 0.57, 1.0)),
					bp + Vector3(0, h * 0.47, -r - 0.002)))
	var bottle_cyl := _get_cyl_mesh(1.0, 1.0, 8)
	for t_idx in _bottle_mats.size():
		var bodies: Array[Transform3D] = []
		var necks: Array[Transform3D] = []
		bodies.assign(body_xforms[t_idx])
		necks.assign(neck_xforms[t_idx])
		_multimesh("BarBottles_%d" % t_idx, bottle_cyl, bodies, _bottle_mats[t_idx])
		_multimesh("BarBottleNecks_%d" % t_idx, bottle_cyl, necks, _bottle_mats[t_idx])
	_multimesh("BarBottleCorks", bottle_cyl, cork_xforms, _brass)
	var label_mesh := QuadMesh.new()
	label_mesh.size = Vector2.ONE
	var label_mat := StandardMaterial3D.new()
	label_mat.albedo_texture = PRINT_WHISKEY
	label_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	label_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	label_mat.roughness = 0.92
	_multimesh("BarBottleLabels", label_mesh, label_xforms, label_mat)
	_disc("Copper spittoon", Vector3(0.21, 0.09, 2.91), 0.20, 0.18, _brass, 14)
	_disc("Spittoon rim", Vector3(0.21, 0.193, 2.91), 0.21, 0.025, _brass, 14)
	_box("Silver Spur mount", Vector3(4.18, 1.14, 3.75), Vector3(0.63, 0.13, 0.58), _wood)
	_frame("Slate price board", Vector3(-1.15, 2.29, 6.38), Vector2(1.23, 1.14), PRINT_MENU)

func _furniture() -> void:
	var baize := _paint("405747", 0.98)
	_disc("Chuck-a-luck rim", Vector3(-3.58, 0.80, -0.89), 0.66, 0.11, _wood, 16)
	_disc("Green gaming cloth", Vector3(-3.58, 0.863, -0.89), 0.59, 0.017, baize, 16)
	_disc("Pedestal", Vector3(-3.58, 0.40, -0.89), 0.14, 0.78, _wood, 10)
	_static_box("Round table collision", Vector3(-3.58, 0.43, -0.89), Vector3(1.02, 0.86, 1.02))
	var tabletop := _pbr("mahogany", Color("a77d57"), Vector3(2, 2, 1), 0.65)
	var legs: Array[Transform3D] = []
	for p: Vector3 in [Vector3(2.92, 0, -3.38), Vector3(-2.84, 0, -3.77),
			Vector3(2.89, 0, -0.51), Vector3(-3.72, 0, 4.09)]:
		_table(p, tabletop, legs)
		_chair(p + Vector3(0, 0, 0.67), false)
		_chair(p + Vector3(0, 0, -0.69), true)
		var cup := _mesh("Tin mug", p + Vector3(0.31, 0.815, 0.21), TIN_MUG, null)
		cup.rotation.y = 0.4 + p.z
	_multimesh("Turned table legs", _turned_table_leg(), legs, _wood)
	var runner := QuadMesh.new()
	runner.size = Vector2(1.62, 7.96)
	var wool := _paint("c5ab91", 1.0)
	wool.albedo_texture = RUNNER_TEXTURE
	wool.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	var rug := _mesh("Worn woven runner", Vector3(0.55, 0.006, -1.22), runner, wool)
	rug.rotation_degrees.x = -90.0
	rug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for y in [0.49, 1.06]:
		_box("Alcove banquette", Vector3(-4.87, y, 4.38), Vector3(0.68, 0.32, 2.63), _wood, true)
	_mesh("Cast-iron stove", Vector3(-4.40, 0, 5.65), STOVE, null)
	_static_box("Stove collision", Vector3(-4.40, 0.42, 5.65), Vector3(0.65, 0.84, 0.63))
	_rod("Cast-iron flue", Vector3(-4.40, 0.95, 5.65), Vector3(-4.40, 4.23, 5.65), 0.10, _iron)
	_piano()
	_frame("Silver Spur broadside", Vector3(-5.263, 2.18, 0.27), Vector2(0.76, 0.59), PRINT_SILVER_SPUR, 90)
	_frame("Imported beers broadside", Vector3(-5.263, 2.15, 2.26), Vector2(0.57, 0.47), PRINT_BEER, 90)

func _table(p: Vector3, face: Material, legs: Array[Transform3D]) -> void:
	_box("Mahogany table apron", p + Vector3.UP * 0.705, Vector3(1.13, 0.14, 0.79), _wood, true)
	_box("Table top", p + Vector3.UP * 0.786, Vector3(1.24, 0.058, 0.92), face)
	for x in [-0.51, 0.51]:
		for z in [-0.34, 0.34]:
			legs.append(Transform3D(Basis.IDENTITY, p + Vector3(x, 0.0, z)))

func _turned_table_leg() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var heights := [0.0, 0.045, 0.080, 0.16, 0.25, 0.45, 0.53, 0.62, 0.68]
	var radii := [0.040, 0.052, 0.033, 0.038, 0.057, 0.036, 0.043, 0.064, 0.057]
	for ring in range(heights.size() - 1):
		for side in 8:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1),
					Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var index := ring + corner.y
				var turn := float(side + corner.x) / 8.0
				surface.set_uv(Vector2(turn, heights[index]))
				surface.add_vertex(Vector3(cos(turn * TAU) * radii[index], heights[index],
					sin(turn * TAU) * radii[index]))
	surface.generate_normals()
	return surface.commit()

func _chair(p: Vector3, flip: bool) -> void:
	_box("Chair seat", p + Vector3.UP * 0.47, Vector3(0.42, 0.07, 0.40), _wood, true)
	var side := -1.0 if flip else 1.0
	for x in [-0.163, 0.163]:
		_box("Front chair leg", p + Vector3(x, 0.23, -0.15 * side), Vector3(0.041, 0.46, 0.041), _wood)
		_box("Back chair stile", p + Vector3(x, 0.48, 0.16 * side), Vector3(0.041, 0.96, 0.041), _wood)
	for y in [0.65, 0.91]:
		_box("Chair back rail", p + Vector3(0, y, 0.16 * side), Vector3(0.38, 0.065, 0.038), _wood)

func _piano() -> void:
	var p := Vector3(-2.9, 0, 5.93)
	_box("Upright piano cabinet", p + Vector3.UP * 0.67, Vector3(1.62, 1.34, 0.58), _wood, true)
	_box("Keybed lip", p + Vector3(0, 0.75, -0.34), Vector3(1.48, 0.15, 0.31), _wood)
	var ivory := _paint("cfbe9b", 0.74)
	var ivory_xforms: Array[Transform3D] = []
	var ebony_xforms: Array[Transform3D] = []
	for i in 41:
		var a := p + Vector3((i - 20) * 0.033, 0.84, -0.36)
		ivory_xforms.append(Transform3D(Basis.IDENTITY, a))
		if i % 7 not in [2, 6]:
			ebony_xforms.append(Transform3D(Basis.IDENTITY, a + Vector3(0.014, 0.023, 0.056)))
	_multimesh("PianoIvoryKeys", _get_box_mesh(Vector3(0.030, 0.031, 0.24)), ivory_xforms, ivory)
	_multimesh("PianoEbonyKeys", _get_box_mesh(Vector3(0.018, 0.04, 0.135)), ebony_xforms, _iron)
	for dx in [-0.58, 0, 0.58]:
		_box("Reeded music desk", p + Vector3(dx, 1.07, -0.304), Vector3(0.34, 0.33, 0.05), _wood)
	var stool := p + Vector3(0, 0, -0.87)
	_disc("Piano stool seat", stool + Vector3.UP * 0.48, 0.26, 0.09, _wood, 12)
	_disc("Piano stool screw", stool + Vector3.UP * 0.23, 0.11, 0.46, _iron, 10)
	_box("Symphonion cabinet", Vector3(-1.68, 0.48, 5.97), Vector3(0.57, 0.96, 0.56), _wood, true)
	_frame("Framed railroad lithograph", Vector3(-2.96, 2.28, 6.37), Vector2(0.69, 0.90), PRINT_CALENDAR)

func _lights() -> void:
	var white := _paint("dec8a4", 0.58)
	white.emission_enabled = true
	white.emission = Color("ffcf8a")
	white.emission_energy_multiplier = 0.48
	var shade_brass := _paint("61472e", 0.62, 0.5)
	for z in [-2.62, 1.82]:
		var hub := Vector3(0.32, 3.02, z)
		_rod("Chandelier suspension", hub, hub + Vector3.UP * 1.23, 0.027, _brass)
		_disc("Chandelier reservoir", hub, 0.16, 0.18, _brass, 12)
		for i in 5:
			var a := i * TAU / 5.0
			var arm := Vector3(cos(a), 0, sin(a)) * 0.64
			var bowl := hub + arm + Vector3.UP * 0.08
			_rod("Kerosene chandelier branch", hub, bowl, 0.028, _brass)
			_disc("Burner gallery", bowl, 0.11, 0.066, _brass, 12)
			var globe := MeshInstance3D.new()
			var shape := SphereMesh.new()
			shape.radius = 0.146
			shape.height = 0.225
			shape.radial_segments = 12
			shape.rings = 6
			globe.name = "MilkGlass"
			globe.mesh = shape
			globe.material_override = white
			globe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			globe.position = bowl + Vector3.UP * 0.115
			add_child(globe)
			_shade("MilkGlass brass reflector", bowl + Vector3.UP * 0.195, 0.107, 0.181, 0.105, shade_brass)
		var downlight := SpotLight3D.new()
		downlight.name = "Chandelier downlight"
		downlight.position = hub + Vector3.DOWN * 0.18
		downlight.rotation_degrees.x = -90.0
		downlight.light_color = Color("ffbd76")
		downlight.light_energy = CHANDELIER_ENERGY
		downlight.spot_range = 7.6
		downlight.spot_angle = 62.0
		downlight.spot_angle_attenuation = 0.55
		add_child(downlight)
		_chandeliers.append(downlight)
	_faro_pendant(white, shade_brass)
	_light(Vector3(2.63, 2.94, 4.70), Color("ffd7a4"), 1.04, 5.4)
	_light(Vector3(-3.49, 2.35, 4.67), Color("f3c295"), 0.93, 4.8)
	for x in [-3.3, 3.3]:
		var daylight := SpotLight3D.new()
		daylight.name = "FacadeWindowDaylight"
		daylight.position = Vector3(x, 2.36, -7.35)
		daylight.light_color = Color("ffe2b9")
		daylight.light_energy = 6.2
		daylight.spot_range = 15.5
		daylight.spot_angle = 46.0
		daylight.spot_attenuation = 0.80
		daylight.shadow_enabled = (x < 0.0)
		daylight.light_size = 0.0
		daylight.shadow_blur = 1.0
		add_child(daylight)
		daylight.look_at(Vector3(x * 0.65, 0.3, 2.4), Vector3.UP)

func _faro_pendant(glass: StandardMaterial3D, brass: StandardMaterial3D) -> void:
	var lamp := Vector3(-3.57, 1.83, 1.93)
	_rod("Faro lamp stem", lamp + Vector3.UP * 0.17, Vector3(lamp.x, 4.19, lamp.z), 0.014, brass)
	_disc("Faro burner gallery", lamp + Vector3.UP * 0.135, 0.083, 0.046, brass, 12)
	var green_glass := _paint("203e2f", 0.27, 0.17)
	green_glass.emission_enabled = true
	green_glass.emission = Color("315742")
	green_glass.emission_energy_multiplier = 0.27
	_shade("Faro green glass shade", lamp, 0.078, 0.275, 0.185, green_glass)
	_shade("Faro shade rim", lamp + Vector3.DOWN * 0.089, 0.27, 0.278, 0.019, brass)
	_disc("Faro milk glass chimney", lamp + Vector3.DOWN * 0.086, 0.055, 0.16, glass, 10)
	var pool := _light(lamp + Vector3.DOWN * 0.23, Color("ffcc92"), 0.79, 3.6)
	pool.name = "Faro kerosene light"
	pool.omni_attenuation = 1.35

func _shade(title: String, pos: Vector3, top: float, bottom: float, height: float, mat: Material) -> void:
	var shape := CylinderMesh.new()
	shape.top_radius = top
	shape.bottom_radius = bottom
	shape.height = height
	shape.cap_bottom = false
	shape.radial_segments = 14
	shape.rings = 1
	_mesh(title, pos, shape, mat)

func _light(pos: Vector3, tone: Color, energy: float, reach: float) -> OmniLight3D:
	var omni := OmniLight3D.new()
	omni.light_color = tone
	omni.light_energy = energy
	omni.omni_range = reach
	omni.position = pos
	add_child(omni)
	return omni

func _process(delta: float) -> void:
	_flame_time += delta
	for i in _chandeliers.size():
		var flutter := 0.025 * sin(_flame_time * (3.2 + i * 0.63) + i * 2.1)
		flutter += 0.014 * sin(_flame_time * (6.3 + i * 0.53))
		_chandeliers[i].light_energy = CHANDELIER_ENERGY * (1.0 + flutter)

func _build_exit() -> void:
	_exit = Interactable.new()
	_exit.name = "SaloonExit"
	_exit.position = Vector3(0, 1.29, -6.24)
	var shape := CollisionShape3D.new()
	var trigger := BoxShape3D.new()
	trigger.size = Vector3(2.18, 2.18, 0.36)
	shape.shape = trigger
	_exit.add_child(shape)
	add_child(_exit)
	_exit.interacted.connect(_return_to_town)
	var player := $Player as PlayerController
	_document_viewer = DOCUMENT_VIEWER_SCENE.instantiate() as DocumentViewer
	if _document_viewer != null:
		_document_viewer.name = "DocumentViewer"
		add_child(_document_viewer)
		_document_viewer.document_opened.connect(_on_document_opened)
		_document_viewer.document_closed.connect(_on_document_closed)
	_notebook_toast = CaseNotebookToast.new()
	_notebook_toast.name = "CaseNotebookToast"
	add_child(_notebook_toast)
	var pause := PAUSE_SCENE.instantiate() as PauseMenu
	if pause != null:
		pause.player = player
		pause.document_viewer = _document_viewer
		add_child(pause)
		_pause_menu = pause
	refresh_locale()
	if player != null:
		player.set_movement_locked(false)
		player.reset_physics_interpolation()
		player.aim_at(Vector3(0, 1.65, 4.0))
		# Phase B: the saloon floor is its own pine, not the depot's boards.
		player.configure_footstep_surface(true, &"wood_saloon")
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func refresh_locale() -> void:
	if has_node("SaloonHallProps"):
		$SaloonHallProps.refresh_locale()
	if has_node("SaloonLivelyHall"):
		$SaloonLivelyHall.refresh_locale()
	if has_node("SaloonCounterSupplies"):
		$SaloonCounterSupplies.refresh_locale()
	_exit.prompt_text = GameLocale.pick("Выйти на Главную улицу", "Return to Main Street")
	if _pause_menu != null:
		_pause_menu.refresh_locale()
	var silas := get_node_or_null("SilasVance") as PSXNpcActor
	if silas != null:
		silas.refresh_locale()
	var ruby := get_node_or_null("RubyDelacroix") as PSXNpcActor
	if ruby != null:
		ruby.refresh_locale()
	if _dialogue != null:
		_dialogue.refresh_locale()
	if _bar_service != null:
		_bar_service.refresh_locale()
	if _faro != null:
		_faro.refresh_locale()
	if _notebook_toast != null:
		_notebook_toast.refresh_locale()

func is_world_view_blocked() -> bool:
	if _departing:
		return true
	if _faro != null and _faro.is_open():
		return true
	if _document_viewer != null and _document_viewer.is_open():
		return true
	return _pause_menu != null and _pause_menu.is_paused

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or is_world_view_blocked():
		return
	if _dialogue != null and _dialogue.is_active():
		return
	if event.physical_keycode == KEY_J or event.keycode == KEY_J:
		CaseNotebook.open_in(_document_viewer, _knowledge(), _campaign())
		get_viewport().set_input_as_handled()

func _sync_thoughts() -> void:
	var blocked := is_world_view_blocked() or _dialogue.is_active()
	if blocked:
		thoughts.clear_thought()
	thoughts.visible = not blocked

func _on_document_opened(_doc_id: String) -> void:
	_sync_thoughts()
	var player := get_node_or_null("Player") as PlayerController
	if player != null:
		player.set_movement_locked(true)
		var ic := player.get_node_or_null("InteractionController") as InteractionController
		if ic != null:
			ic.is_ui_blocked = true
			ic.refresh_prompt()

func _on_document_closed(_doc_id: String) -> void:
	_sync_thoughts()
	if _dialogue != null and _dialogue.is_active():
		return
	if _faro != null and _faro.is_open():
		return
	var player := get_node_or_null("Player") as PlayerController
	if player != null:
		player.set_movement_locked(false)
		var ic := player.get_node_or_null("InteractionController") as InteractionController
		if ic != null:
			ic.is_ui_blocked = false
			ic.refresh_prompt()

func _campaign() -> CampaignStateStore:
	return get_tree().root.get_node_or_null("CampaignState") as CampaignStateStore if is_inside_tree() else null

func _knowledge() -> KnowledgeStateStore:
	return get_tree().root.get_node_or_null("KnowledgeState") as KnowledgeStateStore if is_inside_tree() else null

func _return_to_town() -> void:
	if _departing or not is_inside_tree():
		return
	_departing = true
	var player := get_node_or_null("Player") as PlayerController
	if player != null:
		player.set_movement_locked(true)
	var campaign := get_node_or_null("/root/CampaignState") as CampaignStateStore
	if campaign != null:
		campaign.pending_spawn_point = &"saloon_porch"
	SceneTransitionManager.go(get_tree(), TOWN)

func _frame(title: String, at: Vector3, size: Vector2, tex: Texture2D, angle := 180.0) -> void:
	var frame := _box(title, at, Vector3(size.x + 0.14, size.y + 0.14, 0.086), _wood)
	frame.rotation_degrees.y = angle
	var normal := Vector3(sin(deg_to_rad(angle)), 0, cos(deg_to_rad(angle)))
	PRINTS.place(self, title + " print", at + normal * 0.047, size, tex, Vector3(0, angle, 0))

func _get_box_mesh(size: Vector3) -> BoxMesh:
	var key := Vector3i(roundi(size.x * 1000.0), roundi(size.y * 1000.0), roundi(size.z * 1000.0))
	if not _box_meshes.has(key):
		var shape := BoxMesh.new()
		shape.size = size
		_box_meshes[key] = shape
	return _box_meshes[key] as BoxMesh

func _get_cyl_mesh(radius: float, height: float, sides: int) -> CylinderMesh:
	var key := Vector3i(roundi(radius * 1000.0), roundi(height * 1000.0), sides)
	if not _cyl_meshes.has(key):
		var shape := CylinderMesh.new()
		shape.radial_segments = sides
		shape.rings = 0
		shape.top_radius = radius
		shape.bottom_radius = radius
		shape.height = height
		_cyl_meshes[key] = shape
	return _cyl_meshes[key] as CylinderMesh

func _multimesh(title: String, shape: Mesh, xforms: Array[Transform3D], mat: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = shape
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var inst := MultiMeshInstance3D.new()
	inst.name = title
	inst.multimesh = mm
	inst.material_override = mat
	add_child(inst)
	return inst

func _box(title: String, at: Vector3, size: Vector3, mat: Material, collide := false) -> MeshInstance3D:
	if mat == null:
		if collide:
			_static_box(title, at, size)
		return null
	var mi := _mesh(title, at, _get_box_mesh(size), mat)
	if collide:
		var body := StaticBody3D.new()
		body.position = at
		var col := CollisionShape3D.new()
		var volume := BoxShape3D.new()
		volume.size = size
		col.shape = volume
		body.add_child(col)
		add_child(body)
	return mi

func _disc(title: String, at: Vector3, radius: float, height: float, mat: Material, sides: int) -> MeshInstance3D:
	return _mesh(title, at, _get_cyl_mesh(radius, height, sides), mat)

func _rod(title: String, a: Vector3, b: Vector3, radius: float, mat: Material) -> void:
	var rod := _disc(title, (a + b) / 2, radius, a.distance_to(b), mat, 8)
	rod.quaternion = Quaternion(Vector3.UP, (b - a).normalized())

func _mesh(title: String, at: Vector3, shape: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = title
	mi.position = at
	mi.mesh = shape
	mi.material_override = mat
	add_child(mi)
	return mi

func _paint(html: String, rough: float, metal := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(html)
	material.roughness = rough
	material.metallic = metal
	return material

func _pbr(stem: String, tint: Color, repeat: Vector3, rough: float) -> StandardMaterial3D:
	var texs: Dictionary = PBR_TEXTURES[stem]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = rough
	mat.uv1_scale = repeat
	mat.albedo_texture = texs["albedo"] as Texture2D
	mat.normal_enabled = true
	mat.normal_texture = texs["normal"] as Texture2D
	mat.normal_scale = 0.54
	mat.roughness_texture = texs["roughness"] as Texture2D
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	return mat
