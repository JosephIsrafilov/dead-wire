class_name ClaustrophobiaPressure
extends Node

var weight := 0.0
var ritual_pressure_multiplier := 1.0
var _rest_ambient := 0.0
@onready var _office := get_parent() as M1OfficeController
@onready var _tension := _office.get_node("TensionDirector") as TensionDirector
@onready var _hook := _office.get_node("CoreHookDirector") as CoreHookDirector
@onready var _grade := _office.get_node("PSXDither/Grade") as ColorRect
@onready var _environment := (_office.get_node("WorldEnvironment") as WorldEnvironment).environment

func _ready() -> void:
	process_priority = 22
	process_mode = Node.PROCESS_MODE_ALWAYS
	_grade.material = _grade.material.duplicate()
	_rest_ambient = _environment.ambient_light_energy

func _process(delta: float) -> void:
	advance(delta)

func advance(delta: float) -> void:
	if get_tree().paused:
		_tension._restore_fov()
	var target := 0.0
	var looking_out := _tension.enabled and _tension._looking_out()
	if not get_tree().paused and not _office.is_world_view_blocked() and not looking_out \
			and not _office.shift_director.is_shift_over():
		target = maxf(smoothstep(0.35, 1.0, _tension.menace) * ritual_pressure_multiplier,
			_hook.hook_vignette_boost)
	weight = move_toward(weight, target, delta * 0.9)
	if _grade.visible:
		var profile := ReadabilityPolicy.profile(_office.get_window().size.y, _office._presentation_mode)
		var material := _grade.material as ShaderMaterial
		material.set_shader_parameter("vignette", minf(float(profile.vignette) + 0.11 * weight, 0.33))
		material.set_shader_parameter("shadow_crush_factor", lerpf(0.94, 0.84, weight))
		material.set_shader_parameter("color_saturation", lerpf(0.88, 0.72, weight))
	_environment.ambient_light_energy = _rest_ambient * (1.0 - 0.22 * weight)

func _exit_tree() -> void:
	if _environment != null:
		_environment.ambient_light_energy = _rest_ambient
