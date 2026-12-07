class_name OfficeAirAtmosphere
extends Node3D

var _lamp_dust: GPUParticles3D
var _sconce_dust: GPUParticles3D
var _heat: GPUParticles3D
var _quality := 1
@onready var _lamp := get_parent().get_node("LampLife") as LampLife

func _ready() -> void:
	_lamp_dust = AirParticleVisual.particles(Vector3(-1.50, 1.18, -1.88), Vector3(0.55, 0.42, 0.55),
		26, 0.012, Color(1.0, 0.84, 0.56, 0.34), Vector2(0.014, 0.045), 65.0)
	_sconce_dust = AirParticleVisual.particles(Vector3(-2.12, 1.48, -1.08), Vector3(0.38, 0.36, 0.38),
		14, 0.011, Color(1.0, 0.81, 0.54, 0.31), Vector2(0.014, 0.041), 65.0)
	_heat = AirParticleVisual.particles(Vector3(1.60, 1.24, 1.51), Vector3(0.64, 0.48, 0.60),
		22, 0.011, Color(0.92, 0.64, 0.38, 0.24), Vector2(0.045, 0.11), 32.0)
	var heat_drift := _heat.process_material as ParticleProcessMaterial
	heat_drift.scale_min = 0.35
	heat_drift.scale_max = 0.90
	_lamp_dust.name = "LampDust"
	_sconce_dust.name = "SconceDust"
	_heat.name = "StoveHeatHaze"
	for cloud in [_lamp_dust, _sconce_dust, _heat]:
		add_child(cloud)
	_quality = GameSettings.load_settings().quality
	advance(0.0)

func apply_quality(quality: int) -> void:
	_quality = quality
	if is_node_ready():
		advance(0.0)

func _process(delta: float) -> void:
	advance(delta)

func advance(_delta: float) -> void:
	_level(_lamp_dust, smoothstep(0.08, 0.88, _lamp.wick))
	_level(_sconce_dust, 1.0)
	_level(_heat, smoothstep(0.50, 1.15, _lamp.stove_heat))

func _level(cloud: GPUParticles3D, weight: float) -> void:
	var material := cloud.draw_pass_1.material as StandardMaterial3D
	material.albedo_color.a = weight
	var on := _quality > 0 and weight > 0.001
	cloud.visible = on
	cloud.emitting = on and DisplayServer.get_name() != "headless"
