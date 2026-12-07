class_name TensionDirector
extends Node

const PRESSURE := 0.72
const RELEASE := 0.28

var enabled := false
var menace := 0.0
var pressure := false
var director: ShiftDirector
var session: TelegraphSessionController
var player: PlayerController
var galvanometer: StationGalvanometer
var window: Node3D
var _settle_seconds := 0.0
var window_pressure_rate := 0.0
var _drift_fov := true
var _elapsed := 0.0
var _fov_offset := 0.0
var _fov_written := -1.0

func _ready() -> void:
	process_priority = 20
	set_process(false)

func activate(office: M1OfficeController, drift_fov: bool = true) -> void:
	_drift_fov = drift_fov
	director = office.get_node("ShiftDirector") as ShiftDirector
	session = director.session
	player = office.player
	window = office.get_node("NorthWindow") as Node3D
	galvanometer = office.get_node("StationGalvanometer") as StationGalvanometer
	director.traffic_missed.connect(func(_i: int, _scenario: TelegraphScenarioData) -> void: _raise(0.20))
	session.routing_resolved.connect(_on_route)
	session.session_completed.connect(_on_slot_complete)
	enabled = true
	set_process(true)

func is_critical_protected() -> bool:
	if not enabled or session == null:
		return false
	var scenario := session.get_current_scenario()
	if scenario == null or not scenario.critical_copy:
		return false
	return session.scheduler.is_playing() or (scenario.scenario_id == "n2_hook_dead_heard" \
		and session.get_state() in [TelegraphSessionController.State.RECEIVING,
			TelegraphSessionController.State.COPYING])

func _process(delta: float) -> void:
	advance(delta)

func advance(delta: float) -> void:
	if not enabled or delta <= 0.0:
		return
	_elapsed += delta
	var phase := director.get_phase()
	var quiet := phase in [ShiftDirector.Phase.WAITING, ShiftDirector.Phase.CALLING]
	var looking_out := _looking_out()
	var weak := galvanometer.potential < 0.45
	if quiet and not looking_out and (weak or (director.is_operator_seated() and player.camera != null \
			and player.camera.global_basis.z.y > 0.13)):
		_settle_seconds += delta
	else:
		_settle_seconds = 0.0
	if window_pressure_rate > 0.0:
		_raise(delta * window_pressure_rate)
	elif pressure or looking_out:
		relieve(delta * (0.078 if looking_out else 0.036))
	elif _settle_seconds > 2.0:
		_raise(delta * (0.058 if weak else 0.036))
	if _drift_fov:
		_update_fov(delta)

func _looking_out() -> bool:
	var camera := player.camera
	if camera == null or window == null:
		return false
	return (-camera.global_basis.z).dot(camera.global_position.direction_to(window.global_position)) > 0.96

func relieve(amount: float) -> void:
	menace = maxf(0.0, menace - amount)
	if menace <= RELEASE:
		pressure = false

func _raise(amount: float) -> void:
	menace = minf(1.0, menace + amount)
	if menace >= PRESSURE:
		pressure = true

func _on_route(_action: String, outcome: TelegraphSessionController.RoutingOutcome) -> void:
	if outcome != TelegraphSessionController.RoutingOutcome.CORRECT:
		_raise(0.24)

func _on_slot_complete(_scenario: TelegraphScenarioData) -> void:
	if session.get_resolved_outcome() in [TelegraphScenarioData.OUTCOME_LAPSED,
			TelegraphScenarioData.OUTCOME_AMENDED_OTHER]:
		_raise(0.22)
	else:
		relieve(0.19)

func _update_fov(delta: float) -> void:
	var camera := player.camera
	if camera == null:
		return
	# Only the seated lens drifts. Standing/leaning keeps its original rays.
	if not player.seated_station_mode or player.get_lean_weight() > 0.001 or _looking_out() or _is_world_blocked():
		_restore_fov()
		return
	var base := camera.fov - _fov_offset if is_equal_approx(camera.fov, _fov_written) else camera.fov
	var target := 0.0
	if _claustrophobia_active():
		var breath := 0.72 + 0.28 * sin(_elapsed * TAU * 0.22)
		target = -clampf(2.9 * menace * breath, 0.0, 3.2)
	_fov_offset = move_toward(_fov_offset, target, delta * 0.75)
	camera.fov = base + _fov_offset
	_fov_written = camera.fov

func _claustrophobia_active() -> bool:
	return not director.is_shift_over() and (director.get_station_hours() >= 27.0 or pressure)

func _is_world_blocked() -> bool:
	return get_tree().paused or (get_parent() as M1OfficeController).is_world_view_blocked()

static func wire_busy(office: M1OfficeController) -> bool:
	var session_node := office.session_controller
	return session_node.scheduler.is_playing() or (office.get_node("TensionDirector") as TensionDirector) \
		.is_critical_protected()

func _restore_fov() -> void:
	if not is_zero_approx(_fov_offset) and is_instance_valid(player) and is_instance_valid(player.camera) \
			and is_equal_approx(player.camera.fov, _fov_written):
		player.camera.fov -= _fov_offset
	_fov_offset = 0.0
	_fov_written = -1.0

func _exit_tree() -> void:
	_restore_fov()
