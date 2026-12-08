extends Node3D

const RELIEF_SECONDS := 25.0
const SCENE_SECONDS := 4.30
const FLARE_SECONDS := 0.56
const EXHALE_AT := 0.56
const PUFF_SECONDS := 2.40
const PUFF_COOLDOWN := 1.25
const IDLE_PUFF_INTERVAL := 6.50
const PUFF_BURN_STEP := 0.22
const STUB_THRESHOLD := 0.88
const STUB_OUT_SECONDS := 0.92
const PLAYTEST_INFINITE_ROLLUPS := true
const SMOKE_LAYERS := 14
const TIP_SMOKE_LAYERS := 16

# RV There Yet? 1:1 lower-right foreground mouth/screen mount & upward-right angle.
const MOUTH_BASE := Vector3(0.062, -0.098, -0.125)
const MOUTH_TIP_REF := Vector3(0.118, -0.082, -0.215)
const ASHTRAY_POS := Vector3(-1.905, 0.750, -1.780)
const FULL_LEN := 0.104
const STUB_LEN := 0.044
const BASE_PAPER_HEIGHT := FULL_LEN
const BUTT_LEN := 0.032

const MATCH := preload("res://assets/audio/sfx/sfx_match_strike.wav")
const EXHALE := preload("res://assets/audio/sfx/sfx_cig_exhale.wav")
const STUB_SFX := preload("res://assets/audio/sfx/sfx_cig_stub_out.wav")
const SMOKE_SHADER := preload("res://materials/shaders/rollup_smoke.gdshader")
const FLAME_SHADER := preload("res://materials/shaders/match_flare.gdshader")

var charges := 0
var relief_remaining := 0.0
var cigarette_rig: Node3D
var ashtray: DeskAshtray
var _age := SCENE_SECONDS
var _smoke_elapsed := 0.0
var _puff_age := PUFF_SECONDS
var _puff_cooldown := 0.0
var _manual_puff := false
var _next_idle_puff := IDLE_PUFF_INTERVAL
var _exhale_age := SCENE_SECONDS
var _manual_burn := 0.0
var _manual_burn_target := 0.0
var _stubbing := false
var _stub_age := 0.0
var _stub_start_local := Transform3D.IDENTITY
var _stub_target_pos := Vector3.ZERO
var _stub_deposited := false
var _stub_quench_fired := false
var _stub_paper_len := STUB_LEN
var _quality := 1

var _mouth_rig: Node3D
var _cig_dir := Vector3.FORWARD
var _cig_basis := Basis.IDENTITY
var _paper_body: Node3D
var _scorch_band: MeshInstance3D
var _ember_cone: MeshInstance3D
var _ember_mat: StandardMaterial3D
var _ember_light: OmniLight3D
var _ash_cap: Node3D
var _tip_marker: Marker3D

var _match: OmniLight3D
var _match_prop: Node3D
var _sulfur_mat: StandardMaterial3D
var _flame: MeshInstance3D
var _flame_mat: ShaderMaterial
var _smoke: Node3D
var _wisps: Array[MeshInstance3D] = []
var _tip_smoke: Node3D
var _tip_wisps: Array[MeshInstance3D] = []
var _glass_reflection: MeshInstance3D
var _reflection_mat: StandardMaterial3D
var _reflection_seen_this_watch := false
var _foley: AudioStreamPlayer3D

@onready var _office := get_parent() as M1OfficeController
@onready var _session := _office.session_controller
@onready var _sender := _office.get_node("OperatorKeySender") as OperatorKeySender
@onready var _cramp := _office.get_node("GlassArmCramp") as GlassArmCramp
@onready var _pressure := _office.get_node("ClaustrophobiaPressure") as ClaustrophobiaPressure
@onready var _campaign := get_node("/root/CampaignState") as CampaignStateStore

func _ready() -> void:
	charges = 99 if PLAYTEST_INFINITE_ROLLUPS else (1 if _campaign.day_index <= 1 else 2)
	if not PLAYTEST_INFINITE_ROLLUPS and _campaign.has_pocket_item(&"pipe_tobacco"):
		charges += 2
	_quality = GameSettings.load_settings().quality
	_cig_dir = (MOUTH_TIP_REF - MOUTH_BASE).normalized()
	_cig_basis = Basis.looking_at(_cig_dir, Vector3.UP)

	var mount_parent: Node3D = self
	if _office != null and _office.player != null and _office.player.camera != null:
		mount_parent = _office.player.camera
	_mouth_rig = Node3D.new()
	_mouth_rig.name = "MouthCigaretteRig"
	mount_parent.add_child(_mouth_rig)

	_match = OmniLight3D.new()
	_match.name = "MatchLight"
	_match.light_color = Color("ff8c36")
	_match.light_energy = 0.0
	_match.light_specular = 0.45
	_match.omni_range = 2.1
	_match.omni_attenuation = 1.35
	_mouth_rig.add_child(_match)

	_build_mouth_cigarette()
	_build_match_prop()
	_build_smoke()
	_build_tip_smoke()
	_build_glass_reflection()

	ashtray = DeskAshtray.new()
	ashtray.name = "DeskAshtray"
	ashtray.position = ASHTRAY_POS
	ashtray.rotation.y = 0.38
	ashtray.scale = Vector3.ONE * 0.88
	add_child(ashtray)
	ashtray.stub_requested.connect(_on_ashtray_stub_requested)

	_foley = AudioStreamPlayer3D.new()
	_foley.position = Vector3(-1.42, 1.15, -1.36)
	_foley.bus = &"Foley"
	add_child(_foley)
	_session.scheduler.playback_started.connect(_on_playback_started)

func _enter_tree() -> void:
	if _session != null and _session.scheduler != null \
			and not _session.scheduler.playback_started.is_connected(_on_playback_started):
		_session.scheduler.playback_started.connect(_on_playback_started)

func _exit_tree() -> void:
	if _session != null and _session.scheduler != null \
			and _session.scheduler.playback_started.is_connected(_on_playback_started):
		_session.scheduler.playback_started.disconnect(_on_playback_started)

func _on_playback_started(_schedule: MorsePlaybackScheduleData) -> void:
	_cut_active_ritual_fx()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo \
			and (event.physical_keycode == KEY_F or event.keycode == KEY_F):
		if try_light() or try_puff():
			get_viewport().set_input_as_handled()

func try_light() -> bool:
	if relief_remaining > 0.0 or _stubbing or charges == 0 or _age < SCENE_SECONDS \
			or not _office.player.seated_station_mode or _office.is_world_view_blocked() \
			or get_tree().paused or TensionDirector.wire_busy(_office) \
			or NightGuidanceController.wire_busy(_session) \
			or not _office.shift_director.is_room_quiet() or _sender.has_manual_take():
		return false
	charges -= 1
	relief_remaining = RELIEF_SECONDS
	_age = 0.0
	_smoke_elapsed = 0.0
	_puff_age = PUFF_SECONDS
	_puff_cooldown = PUFF_COOLDOWN
	_manual_puff = false
	_next_idle_puff = IDLE_PUFF_INTERVAL
	_exhale_age = SCENE_SECONDS
	_manual_burn = 0.0
	_manual_burn_target = 0.0
	_stubbing = false
	_stub_age = 0.0
	_stub_deposited = false
	_stub_quench_fired = false
	_update_relief()
	_update_mouth_cigarette(0.0, true, 0.0)
	_foley.global_position = get_cigarette_tip_world_position()
	_foley.volume_db = -14.0
	_foley.stream = MATCH
	_play_foley()
	return true

func try_puff() -> bool:
	if _stubbing or relief_remaining <= 0.65 or _smoke_elapsed < 1.25 or _puff_cooldown > 0.0 \
			or not _office.player.seated_station_mode or _office.is_world_view_blocked() \
			or get_tree().paused or TensionDirector.wire_busy(_office) \
			or NightGuidanceController.wire_busy(_session) or _sender.has_manual_take():
		return false
	if get_burn_progress() >= STUB_THRESHOLD:
		return try_stub_out()
	_start_puff(true)
	return true

func try_stub_out() -> bool:
	if not is_cigarette_lit() or _stubbing \
			or not _office.player.seated_station_mode or _office.is_world_view_blocked() \
			or get_tree().paused or TensionDirector.wire_busy(_office) \
			or NightGuidanceController.wire_busy(_session) or _sender.has_manual_take():
		return false
	_start_stub_out()
	return true

func _on_ashtray_stub_requested() -> void:
	try_stub_out()

func _start_puff(is_manual: bool = false) -> void:
	_puff_age = 0.0
	_puff_cooldown = PUFF_COOLDOWN
	_manual_puff = is_manual
	_exhale_age = 0.0
	if is_manual:
		_manual_burn_target = minf(1.0, maxf(get_burn_progress(), _manual_burn_target) + PUFF_BURN_STEP)
	_foley.global_position = get_cigarette_tip_world_position()
	_foley.volume_db = -16.0 if is_manual else -17.0
	_foley.stream = EXHALE
	_play_foley()

func is_cigarette_lit() -> bool:
	return relief_remaining > 0.0 and not _stubbing

func get_burn_progress() -> float:
	if relief_remaining <= 0.0 and not _stubbing:
		return 0.0
	var time_burn := clampf(1.0 - relief_remaining / RELIEF_SECONDS, 0.0, 1.0)
	return clampf(maxf(time_burn, _manual_burn), 0.0, 1.0)

func get_cigarette_tip_world_position() -> Vector3:
	if _tip_marker != null and cigarette_rig != null and cigarette_rig.is_inside_tree():
		return _tip_marker.global_position
	return Vector3(-1.42, 1.18, -1.44)

func get_cigarette_world_center() -> Vector3:
	if _scorch_band != null and cigarette_rig != null and cigarette_rig.is_inside_tree():
		return _scorch_band.global_position.lerp(get_cigarette_tip_world_position(), 0.25)
	return get_cigarette_tip_world_position()

func status_text() -> String:
	if _stubbing:
		return ""
	if is_cigarette_lit():
		if get_burn_progress() >= STUB_THRESHOLD:
			return GameLocale.pick("[F] Потушить в пепельнице", "[F] Stub out in ashtray")
		return GameLocale.pick(
			"[F] Затянуться · ЛКМ по пепельнице — потушить",
			"[F] Take a drag · Click ashtray to stub out"
		)
	if charges > 0:
		if PLAYTEST_INFINITE_ROLLUPS:
			return GameLocale.pick("[F] Самокрутка (∞)", "[F] Roll-up (∞)")
		return GameLocale.pick("[F] Самокрутка ×%d", "[F] Roll-up ×%d") % charges
	return ""

func apply_quality(quality: int) -> void:
	_quality = quality
	if quality == 0:
		if _smoke != null:
			_smoke.hide()
		if _tip_smoke != null:
			_tip_smoke.hide()

func _process(delta: float) -> void:
	var blocked := _office.is_world_view_blocked() or not _office.player.seated_station_mode
	var busy := TensionDirector.wire_busy(_office) or _sender.has_manual_take()
	if ashtray != null:
		ashtray.set_stub_actionable(is_cigarette_lit() and not busy and not blocked)

	if _stubbing:
		_update_stub_out(delta, busy, blocked)
		return

	if relief_remaining > 0.0:
		relief_remaining = maxf(0.0, relief_remaining - delta)
		_smoke_elapsed += delta
		_puff_cooldown = maxf(0.0, _puff_cooldown - delta)
		_manual_burn = move_toward(_manual_burn, _manual_burn_target, delta * (PUFF_BURN_STEP / 0.48))
		_update_relief()
		if relief_remaining <= 0.0:
			if busy or blocked or delta >= STUB_OUT_SECONDS:
				_complete_stub_out()
			else:
				_start_stub_out()
			return
	else:
		_hide_all_visuals()
		return

	if _age < SCENE_SECONDS:
		var prev_age := _age
		_age = minf(SCENE_SECONDS, _age + delta)
		if prev_age < EXHALE_AT and _age >= EXHALE_AT and not busy and not blocked:
			_exhale_age = 0.0
			_foley.global_position = get_cigarette_tip_world_position()
			_foley.volume_db = -16.0
			_foley.stream = EXHALE
			_play_foley()
	if _puff_age < PUFF_SECONDS:
		_puff_age = minf(PUFF_SECONDS, _puff_age + delta)
	if _exhale_age < SCENE_SECONDS:
		_exhale_age = minf(SCENE_SECONDS, _exhale_age + delta)

	if busy or blocked:
		_cut_active_ritual_fx()
		if blocked:
			cigarette_rig.hide()
			_ember_light.light_energy = 0.0
			return

	if not busy and not blocked and _manual_burn >= 0.98 and _puff_age >= 1.05:
		_start_stub_out()
		return

	if not busy and not blocked and _age >= SCENE_SECONDS and _puff_age >= PUFF_SECONDS \
			and relief_remaining > 3.0 and _smoke_elapsed >= _next_idle_puff:
		_next_idle_puff = _smoke_elapsed + IDLE_PUFF_INTERVAL
		_start_puff(false)

	# Drive ember intensity from match lighting, inhale drags, or quiet idle glow.
	var flare := 0.0
	if _age < SCENE_SECONDS and not busy:
		var rise := smoothstep(0.020, 0.062, _age)
		var fall := 1.0 - smoothstep(0.24, FLARE_SECONDS, _age)
		flare = rise * fall
	var ember_heat := 1.25 if busy else 2.25
	if not busy:
		if _age >= 0.18 and _age < 0.54:
			ember_heat = 1.60 + smoothstep(0.18, 0.42, _age) * 1.35
		elif _age >= 0.54 and _age < 1.15:
			ember_heat = 2.95 + smoothstep(0.54, 0.78, _age) * 0.45
		elif _age < 1.85:
			ember_heat = lerpf(3.40, 2.25, smoothstep(1.15, 1.85, _age))
		elif _puff_age < 1.15:
			var boost := 1.65 if _manual_puff else 1.20
			ember_heat = 2.25 + boost * sin(clampf(_puff_age / 1.15, 0.0, 1.0) * PI)
	ember_heat *= 1.0 - smoothstep(0.0, 0.40, maxf(0.0, 0.40 - relief_remaining))

	_update_mouth_cigarette(delta, true, ember_heat)

	if busy:
		return

	_update_match(flare)
	_update_glass_reflection(flare)
	_update_smoke()
	_update_tip_smoke(get_cigarette_tip_world_position())

func _update_mouth_cigarette(_delta: float, visible_now: bool, ember_heat: float) -> void:
	cigarette_rig.visible = visible_now
	if not visible_now:
		_ember_light.light_energy = 0.0
		return

	var burn := get_burn_progress()
	var current_len := lerpf(FULL_LEN, STUB_LEN, burn)
	_paper_body.scale.z = current_len / BASE_PAPER_HEIGHT
	_scorch_band.position.z = -current_len + 0.0008
	_ember_cone.position.z = -current_len - 0.0022

	# Keep fiery ember dome cleanly exposed like RV There Yet?; ash stays tucked behind rim.
	var ash_cycle := fmod(_smoke_elapsed, IDLE_PUFF_INTERVAL) / IDLE_PUFF_INTERVAL
	var ash_len := lerpf(0.0008, 0.0016, ash_cycle)
	_ash_cap.scale.z = ash_len / 0.0046
	_ash_cap.position.z = -current_len - 0.0012
	_tip_marker.position = Vector3(0.0, 0.0, -current_len - 0.0078)

	# Insert slide, exhale pull-in, and exit drop from bottom-right corner (RV There Yet style).
	var insert_t := smoothstep(0.0, 0.16, _smoke_elapsed)
	var exit_t := 1.0 - smoothstep(0.0, 0.45, relief_remaining)
	var retract := (1.0 - insert_t) * 0.060 + exit_t * 0.065

	var drag := 0.0
	if _age >= 0.52 and _age < 1.16:
		drag = sin(smoothstep(0.52, 1.16, _age) * PI)
	elif _puff_age < 0.72:
		var drag_amp := 1.15 if _manual_puff else 0.90
		drag = sin(smoothstep(0.0, 0.72, _puff_age) * PI) * drag_amp

	var breath := sin(_smoke_elapsed * TAU * 0.21)
	var sway_pos := Vector3(
		sin(_smoke_elapsed * 1.4) * 0.0005,
		breath * 0.0012,
		retract + drag * 0.0075
	)
	var sway_rot := Vector3(
		breath * 0.010 + drag * 0.038,
		sin(_smoke_elapsed * 1.1) * 0.007,
		sin(_smoke_elapsed * 0.9) * 0.008
	)
	var local_basis := _cig_basis * Basis.from_euler(sway_rot)
	var local_pos := MOUTH_BASE + local_basis * Vector3(0.0, 0.0, sway_pos.z) \
		+ Vector3(sway_pos.x, sway_pos.y, 0.0)
	cigarette_rig.transform = Transform3D(local_basis, local_pos)

	_ember_mat.emission_energy_multiplier = ember_heat
	_ember_light.light_energy = ember_heat * 0.075

func _update_match(flare: float) -> void:
	var match_visible := _age < 0.66
	_match_prop.visible = match_visible
	if match_visible:
		var tip_local := _mouth_rig.to_local(get_cigarette_tip_world_position())
		var touch_rot := Vector3(0.14, -0.10, -0.46)
		var flame_offset := Basis.from_euler(touch_rot) * Vector3(0.0, 0.048, 0.0)
		var touch_pos := tip_local + Vector3(-0.002, -0.002, -0.001) - flame_offset
		var entry_pos := touch_pos + Vector3(-0.076, -0.068, 0.022)
		var exit_pos := touch_pos + Vector3(-0.088, -0.092, 0.018)
		if _age < 0.15:
			_match_prop.position = entry_pos.lerp(touch_pos, smoothstep(0.0, 0.15, _age))
			_match_prop.rotation = Vector3(0.14, -0.08, -0.46)
		elif _age < 0.48:
			_match_prop.position = touch_pos + Vector3(0.0, sin(_age * 11.0) * 0.0009, 0.0)
			_match_prop.rotation = touch_rot
		else:
			var k := smoothstep(0.48, 0.66, _age)
			_match_prop.position = touch_pos.lerp(exit_pos, k)
			_match_prop.rotation = touch_rot.lerp(Vector3(0.18, -0.12, -0.74), k)
	var flicker := 1.0 + 0.11 * sin(_age * 79.0) + 0.06 * cos(_age * 131.0)
	_match.global_position = _flame.global_position
	_match.light_energy = flare * 2.1 * flicker
	_sulfur_mat.emission_energy_multiplier = flare * 2.8 * flicker
	_flame.visible = match_visible and flare > 0.01
	if _flame.visible:
		_flame_mat.set_shader_parameter("intensity", flare * 1.9 * flicker)
		_flame_mat.set_shader_parameter("phase", _age * 18.0)

func _build_paper_texture() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 18900419
	for y in 64:
		var v := float(y) / 63.0
		var crease := sin(v * 23.0) * 0.022 + sin(v * 51.0) * 0.012
		for x in 64:
			var u := float(x) / 63.0
			var grain := rng.randf_range(-0.028, 0.028)
			var seam := -0.055 if absf(u - 0.18) < 0.035 else 0.0
			var damp := -0.045 * smoothstep(0.78, 1.0, v)
			var c := Color(
				clampf(0.86 + crease + grain + seam + damp, 0.0, 1.0),
				clampf(0.80 + crease + grain + seam + damp * 1.15, 0.0, 1.0),
				clampf(0.68 + crease + grain + seam + damp * 1.35, 0.0, 1.0),
				1.0
			)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

func _build_ember_texture() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 18900421
	for y in 32:
		for x in 32:
			var n := rng.randf()
			var c := Color("ffcf38") if n > 0.72 else (Color("ff640a") if n > 0.28 else Color("7a2408"))
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

func _build_mouth_cigarette() -> void:
	cigarette_rig = Node3D.new()
	cigarette_rig.name = "RollupCigarette"
	cigarette_rig.hide()
	_mouth_rig.add_child(cigarette_rig)

	var butt_mat := StandardMaterial3D.new()
	butt_mat.albedo_color = Color("c57c32")
	butt_mat.roughness = 0.92
	butt_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var butt := MeshInstance3D.new()
	butt.name = "ButtCollar"
	var butt_mesh := CylinderMesh.new()
	butt_mesh.height = BUTT_LEN
	butt_mesh.bottom_radius = 0.0074
	butt_mesh.top_radius = 0.0072
	butt_mesh.radial_segments = 16
	butt_mesh.rings = 0
	butt_mesh.material = butt_mat
	butt.mesh = butt_mesh
	butt.material_override = butt_mat
	butt.rotation.x = -PI * 0.5
	butt.position.z = -BUTT_LEN * 0.5
	cigarette_rig.add_child(butt)

	var paper_mat := StandardMaterial3D.new()
	paper_mat.albedo_texture = _build_paper_texture()
	paper_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	paper_mat.roughness = 0.97
	paper_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED

	_paper_body = Node3D.new()
	_paper_body.name = "PaperBody"
	cigarette_rig.add_child(_paper_body)
	var body_mesh := CylinderMesh.new()
	body_mesh.height = BASE_PAPER_HEIGHT
	body_mesh.bottom_radius = 0.0071
	body_mesh.top_radius = 0.0064
	body_mesh.radial_segments = 16
	body_mesh.rings = 0
	body_mesh.material = paper_mat
	var paper_mesh_node := MeshInstance3D.new()
	paper_mesh_node.name = "PaperMesh"
	paper_mesh_node.mesh = body_mesh
	paper_mesh_node.material_override = paper_mat
	paper_mesh_node.rotation.x = -PI * 0.5
	paper_mesh_node.position.z = -BASE_PAPER_HEIGHT * 0.5
	_paper_body.add_child(paper_mesh_node)

	var scorch_mat := StandardMaterial3D.new()
	scorch_mat.albedo_color = Color("5e3118")
	scorch_mat.roughness = 1.0
	scorch_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	_scorch_band = MeshInstance3D.new()
	_scorch_band.name = "ScorchBand"
	var scorch_mesh := CylinderMesh.new()
	scorch_mesh.height = 0.0010
	scorch_mesh.top_radius = 0.00642
	scorch_mesh.bottom_radius = 0.00646
	scorch_mesh.radial_segments = 16
	scorch_mesh.rings = 0
	scorch_mesh.material = scorch_mat
	_scorch_band.mesh = scorch_mesh
	_scorch_band.material_override = scorch_mat
	_scorch_band.rotation.x = -PI * 0.5
	cigarette_rig.add_child(_scorch_band)

	var ember_tex := _build_ember_texture()
	_ember_mat = StandardMaterial3D.new()
	_ember_mat.albedo_texture = ember_tex
	_ember_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_ember_mat.roughness = 0.88
	_ember_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	_ember_mat.emission_enabled = true
	_ember_mat.emission = Color.WHITE
	_ember_mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	_ember_mat.emission_texture = ember_tex
	_ember_mat.emission_energy_multiplier = 0.0
	_ember_cone = MeshInstance3D.new()
	_ember_cone.name = "EmberTip"
	var ember_mesh := SphereMesh.new()
	ember_mesh.radius = 0.00662
	ember_mesh.height = 0.01324
	ember_mesh.radial_segments = 16
	ember_mesh.rings = 8
	ember_mesh.material = _ember_mat
	_ember_cone.mesh = ember_mesh
	_ember_cone.material_override = _ember_mat
	_ember_cone.scale = Vector3(1.0, 1.0, 1.32)
	cigarette_rig.add_child(_ember_cone)

	_ash_cap = Node3D.new()
	_ash_cap.name = "AshCap"
	cigarette_rig.add_child(_ash_cap)
	var ash_dark := StandardMaterial3D.new()
	ash_dark.albedo_color = Color("59534c")
	ash_dark.roughness = 1.0
	ash_dark.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var ash_a := MeshInstance3D.new()
	ash_a.name = "AshCore"
	ash_a.visible = false
	_ash_cap.add_child(ash_a)

	var ash_b := MeshInstance3D.new()
	ash_b.name = "AshCrust"
	ash_b.visible = false
	_ash_cap.add_child(ash_b)

	_tip_marker = Marker3D.new()
	_tip_marker.name = "TipMarker"
	cigarette_rig.add_child(_tip_marker)

	_ember_light = OmniLight3D.new()
	_ember_light.name = "EmberLight"
	_ember_light.light_color = Color("ff5e1e")
	_ember_light.light_energy = 0.0
	_ember_light.omni_range = 0.36
	_ember_light.omni_attenuation = 1.5
	_tip_marker.add_child(_ember_light)

	for part in [butt, paper_mesh_node, _scorch_band, _ember_cone]:
		(part as MeshInstance3D).layers = 2
		(part as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _build_match_prop() -> void:
	_match_prop = Node3D.new()
	_match_prop.name = "MatchStickProp"
	_match_prop.hide()
	_mouth_rig.add_child(_match_prop)

	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color("c69e6a")
	wood_mat.roughness = 0.95
	wood_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var stick := MeshInstance3D.new()
	stick.name = "Stick"
	var stick_mesh := BoxMesh.new()
	stick_mesh.size = Vector3(0.0024, 0.088, 0.0024)
	stick_mesh.material = wood_mat
	stick.mesh = stick_mesh
	_match_prop.add_child(stick)

	var char_mat := StandardMaterial3D.new()
	char_mat.albedo_color = Color("201712")
	char_mat.roughness = 1.0
	char_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var char_neck := MeshInstance3D.new()
	char_neck.name = "CharNeck"
	var char_mesh := BoxMesh.new()
	char_mesh.size = Vector3(0.0025, 0.0050, 0.0025)
	char_mesh.material = char_mat
	char_neck.mesh = char_mesh
	char_neck.position.y = 0.041
	_match_prop.add_child(char_neck)

	_sulfur_mat = StandardMaterial3D.new()
	_sulfur_mat.albedo_color = Color("6b2618")
	_sulfur_mat.roughness = 0.94
	_sulfur_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	_sulfur_mat.emission_enabled = true
	_sulfur_mat.emission = Color("ff6a1a")
	_sulfur_mat.emission_energy_multiplier = 0.0
	var head := MeshInstance3D.new()
	head.name = "SulfurHead"
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.0023
	head_mesh.height = 0.0058
	head_mesh.radial_segments = 10
	head_mesh.rings = 5
	head_mesh.material = _sulfur_mat
	head.mesh = head_mesh
	head.position.y = 0.045
	_match_prop.add_child(head)

	_flame = MeshInstance3D.new()
	_flame.name = "MatchFlame"
	_flame.position = Vector3(0.0, 0.052, 0.0)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.032, 0.050)
	_flame_mat = ShaderMaterial.new()
	_flame_mat.shader = FLAME_SHADER
	quad.material = _flame_mat
	_flame.mesh = quad
	_flame.hide()
	_match_prop.add_child(_flame)

	for part: MeshInstance3D in [stick, char_neck, head, _flame]:
		part.layers = 2
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _build_smoke() -> void:
	_smoke = Node3D.new()
	_smoke.name = "RollSmoke"
	_smoke.position = Vector3(-1.34, 1.15, -1.36)
	add_child(_smoke)
	_smoke.hide()
	var material := ShaderMaterial.new()
	material.shader = SMOKE_SHADER
	for i in SMOKE_LAYERS:
		var ribbon := MeshInstance3D.new()
		var quad := QuadMesh.new()
		var size := 0.064 + 0.009 * (i % 4)
		quad.size = Vector2(size, size * 1.15)
		quad.material = material
		ribbon.mesh = quad
		ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_smoke.add_child(ribbon)
		_wisps.append(ribbon)

func _build_tip_smoke() -> void:
	_tip_smoke = Node3D.new()
	_tip_smoke.name = "TipSmoke"
	add_child(_tip_smoke)
	_tip_smoke.hide()
	var material := ShaderMaterial.new()
	material.shader = SMOKE_SHADER
	for i in TIP_SMOKE_LAYERS:
		var ribbon := MeshInstance3D.new()
		var quad := QuadMesh.new()
		var w := 0.016 + 0.003 * (i % 3)
		quad.size = Vector2(w, w * 1.85)
		quad.material = material
		ribbon.mesh = quad
		ribbon.layers = 2
		ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_tip_smoke.add_child(ribbon)
		_tip_wisps.append(ribbon)

func _update_smoke() -> void:
	var breath := _exhale_age - 0.06
	_smoke.visible = _quality > 0 and breath > 0.0 and _exhale_age < SCENE_SECONDS
	if not _smoke.visible:
		return
	var cam := _office.player.camera if _office != null and _office.player != null else null
	if cam != null:
		# Soft exhale vapor drifting subtly upward/forward without floating as an opaque blob.
		_smoke.global_position = get_cigarette_tip_world_position()
	for i in _wisps.size():
		var ribbon := _wisps[i]
		var t := (breath - i * 0.055) / (1.85 + (i % 4) * 0.10)
		ribbon.visible = t > 0.0 and t < 1.0
		if not ribbon.visible:
			continue
		var turn := t * TAU * 0.95 + i * 0.68
		var spread := 0.004 + 0.014 * t
		var drift_local := Vector3(
			lerpf(0.0, 0.022 + 0.016 * (float(i % 5) / 4.0 - 0.5), pow(t, 0.90)) + spread * sin(turn),
			0.18 * pow(t, 0.88),
			-0.16 * t + spread * cos(turn)
		)
		ribbon.position = cam.global_basis * drift_local if cam != null else drift_local
		ribbon.scale = Vector3.ONE * lerpf(0.32, 1.15, t)
		var fade := smoothstep(0.0, 0.18, t) * (1.0 - smoothstep(0.42, 1.0, t))
		var exhale_amp := 0.048 if _manual_puff else 0.036
		ribbon.set_instance_shader_parameter("opacity", fade * (exhale_amp + 0.006 * (i % 4)))
		ribbon.set_instance_shader_parameter("phase", turn)
		ribbon.set_instance_shader_parameter("warmth", 0.45 * (1.0 - smoothstep(0.15, 0.85, t)))

func _update_tip_smoke(tip: Vector3) -> void:
	var active := _quality > 0 and relief_remaining > 0.35 and _smoke_elapsed >= 0.32
	_tip_smoke.visible = active
	if not active:
		return
	_tip_smoke.global_position = tip
	for i in _tip_wisps.size():
		var ribbon := _tip_wisps[i]
		var phase_t := fmod(maxf(0.0, _smoke_elapsed - 0.32) * 0.62 + float(i) / TIP_SMOKE_LAYERS, 1.0)
		var turn := phase_t * TAU * 1.15 + i * 0.42
		ribbon.position = Vector3(0.008 * phase_t + 0.007 * sin(turn), 0.155 * phase_t, 0.004 * cos(turn))
		ribbon.scale = Vector3.ONE * lerpf(0.58, 1.95, phase_t)
		var fade := smoothstep(0.0, 0.14, phase_t) * (1.0 - smoothstep(0.48, 1.0, phase_t))
		ribbon.set_instance_shader_parameter("opacity", fade * 0.14)
		ribbon.set_instance_shader_parameter("phase", turn)
		ribbon.set_instance_shader_parameter("warmth", 0.82 * (1.0 - phase_t))

func _build_glass_reflection() -> void:
	_reflection_mat = StandardMaterial3D.new()
	_reflection_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_reflection_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_reflection_mat.albedo_color = Color(0.76, 0.80, 0.86, 0.0)
	_reflection_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_glass_reflection = MeshInstance3D.new()
	_glass_reflection.name = "MatchGlassReflection"
	var quad := QuadMesh.new()
	quad.size = Vector2(0.18, 0.32)
	quad.material = _reflection_mat
	_glass_reflection.mesh = quad
	_glass_reflection.position = Vector3(-1.05, 1.56, -2.62)
	_glass_reflection.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glass_reflection.hide()
	add_child(_glass_reflection)

func _update_glass_reflection(flare: float) -> void:
	if _glass_reflection == null:
		return
	var night_two_plus := _campaign != null and _campaign.day_index >= 2
	var show_now := night_two_plus and not _reflection_seen_this_watch and flare > 0.30
	_glass_reflection.visible = show_now
	if show_now:
		_reflection_mat.albedo_color.a = minf(0.24, flare * 0.24)
		var knowledge := get_node_or_null("/root/KnowledgeState") as KnowledgeStateStore
		if knowledge != null:
			knowledge.learn(&"saw_match_glass_reflection")
	elif _reflection_mat.albedo_color.a > 0.01:
		_reflection_seen_this_watch = true
		_reflection_mat.albedo_color.a = 0.0

func _update_relief() -> void:
	var multiplier := 0.5 if relief_remaining > 0.0 else 1.0
	_cramp.ritual_delay_multiplier = multiplier
	if _cramp.is_processing():
		_cramp.refresh_delay()
	_pressure.ritual_pressure_multiplier = 0.76 if relief_remaining > 0.0 else 1.0

func _play_foley() -> void:
	if DisplayServer.get_name() != "headless":
		_foley.play()

func _cut_active_ritual_fx() -> void:
	_age = SCENE_SECONDS
	_puff_age = PUFF_SECONDS
	_exhale_age = SCENE_SECONDS
	if ashtray != null:
		ashtray.cut_fx()
	if _foley != null and _foley.playing:
		_foley.stop()
	if _match != null:
		_match.light_energy = 0.0
	if _sulfur_mat != null:
		_sulfur_mat.emission_energy_multiplier = 0.0
	if _flame != null:
		_flame.hide()
	if _match_prop != null:
		_match_prop.hide()
	if _smoke != null:
		_smoke.hide()
	if _tip_smoke != null:
		_tip_smoke.hide()
	if _glass_reflection != null:
		_glass_reflection.hide()
		_reflection_mat.albedo_color.a = 0.0

func _start_stub_out() -> void:
	_cut_active_ritual_fx()
	_stubbing = true
	_stub_age = 0.0
	_stub_deposited = false
	_stub_quench_fired = false
	_stub_paper_len = lerpf(FULL_LEN, STUB_LEN, get_burn_progress())
	_stub_start_local = cigarette_rig.transform if cigarette_rig != null else Transform3D.IDENTITY
	_stub_target_pos = ashtray.get_stub_press_world_position() if ashtray != null else ASHTRAY_POS
	relief_remaining = 0.0
	_manual_burn = 0.0
	_manual_burn_target = 0.0
	_update_relief()

func _update_stub_out(delta: float, busy: bool, blocked: bool) -> void:
	if busy or blocked or cigarette_rig == null:
		_complete_stub_out()
		return
	_stub_age += delta
	var t := clampf(_stub_age / STUB_OUT_SECONDS, 0.0, 1.0)
	if t >= 1.0:
		_complete_stub_out()
		return
	var local_target: Vector3 = _mouth_rig.to_local(_stub_target_pos)
	var tip_local_z := -_stub_paper_len - 0.004
	var press_dir := Vector3(-0.32, -0.78, -0.54).normalized()
	var press_basis := Basis.looking_at(press_dir, Vector3.UP)
	var twist_ang := 0.0
	var plunge := 0.014
	var ember_heat := 1.4
	if t < 0.34:
		var u := smoothstep(0.0, 0.34, t)
		var start_tip := _stub_start_local.origin + _stub_start_local.basis * Vector3(0.0, 0.0, tip_local_z)
		var hover_tip := local_target + Vector3(0.0, plunge, 0.0)
		var cur_tip := start_tip.lerp(hover_tip, u) + Vector3(0.0, sin(u * PI) * 0.014, 0.0)
		var cur_basis := _stub_start_local.basis.slerp(press_basis, u).orthonormalized()
		cigarette_rig.transform = Transform3D(cur_basis, cur_tip - cur_basis * Vector3(0.0, 0.0, tip_local_z))
	elif t < 0.54:
		var u := smoothstep(0.34, 0.54, t)
		plunge = lerpf(0.014, -0.001, u)
		twist_ang = lerpf(0.0, 0.48, u)
		ember_heat = lerpf(2.2, 1.1, u)
		if t >= 0.36 and not _stub_quench_fired:
			_stub_quench_fired = true
			if ashtray != null:
				ashtray.play_quench_burst(_quality)
			_foley.global_position = _stub_target_pos
			_foley.volume_db = -13.5
			_foley.stream = STUB_SFX
			_play_foley()
		var cur_basis := (press_basis * Basis(Vector3.FORWARD, twist_ang)).orthonormalized()
		var cur_tip := local_target + Vector3(0.0, plunge, 0.0)
		cigarette_rig.transform = Transform3D(cur_basis, cur_tip - cur_basis * Vector3(0.0, 0.0, tip_local_z))
	elif t < 0.76:
		var u := smoothstep(0.54, 0.76, t)
		plunge = sin(u * PI) * 0.005 - 0.001
		twist_ang = lerpf(0.48, -0.38, u)
		ember_heat = lerpf(1.1, 0.0, u)
		var cur_basis := (press_basis * Basis(Vector3.FORWARD, twist_ang)).orthonormalized()
		var cur_tip := local_target + Vector3(0.0, plunge, 0.0)
		cigarette_rig.transform = Transform3D(cur_basis, cur_tip - cur_basis * Vector3(0.0, 0.0, tip_local_z))
	else:
		if not _stub_deposited:
			_stub_deposited = true
			if ashtray != null:
				ashtray.deposit_butt(_stub_paper_len)
		cigarette_rig.hide()
		ember_heat = 0.0
	if cigarette_rig.visible:
		_ember_mat.emission_energy_multiplier = ember_heat
		_ember_light.light_energy = ember_heat * 0.075
	else:
		_ember_light.light_energy = 0.0

func _complete_stub_out() -> void:
	if not _stub_deposited and ashtray != null:
		ashtray.deposit_butt(_stub_paper_len)
		_stub_deposited = true
	_stubbing = false
	_stub_age = 0.0
	relief_remaining = 0.0
	_manual_burn = 0.0
	_manual_burn_target = 0.0
	if PLAYTEST_INFINITE_ROLLUPS and charges <= 0:
		charges = 99
	_update_relief()
	_hide_all_visuals()

func _end_cigarette() -> void:
	_complete_stub_out()

func _hide_all_visuals() -> void:
	_cut_active_ritual_fx()
	if cigarette_rig != null:
		cigarette_rig.hide()
	if _ember_mat != null:
		_ember_mat.emission_energy_multiplier = 0.0
	if _ember_light != null:
		_ember_light.light_energy = 0.0
