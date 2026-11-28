class_name SaloonIntoxicationFx
extends Node

const EDGE_GRADE := """
shader_type canvas_item;
render_mode unshaded;
uniform float strength = 0.0;
void fragment() {
	vec2 offset = abs(UV * 2.0 - 1.0);
	float edge = smoothstep(0.52, 1.04, length(offset * vec2(0.88, 0.74)));
	COLOR = vec4(0.48, 0.21, 0.055, edge * strength * 0.23);
}
"""

var _player: PlayerController
var _campaign: CampaignStateStore
var _edge: ShaderMaterial
var _weight := 0.0
var _time := 0.0
var _sip_time := 0.40

func configure(player: PlayerController) -> void:
	_player = player
	_campaign = get_node("/root/CampaignState") as CampaignStateStore
	var layer := CanvasLayer.new()
	layer.layer = 6
	add_child(layer)
	var tint := ColorRect.new()
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(tint)
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shader := Shader.new()
	shader.code = EDGE_GRADE
	_edge = ShaderMaterial.new()
	_edge.shader = shader
	tint.material = _edge

func dip_for_drink() -> void:
	_sip_time = 0.0

func set_capture_mode() -> void:
	set_process(false)
	_player.set_saloon_camera_motion(0.0, 0.0)
	_edge.set_shader_parameter("strength", 0.0)

func _process(delta: float) -> void:
	_time += delta
	_weight = move_toward(_weight, smoothstep(0.30, 1.0, _campaign.intoxication_level), delta * 0.65)
	_sip_time = minf(_sip_time + delta, 0.40)
	var roll := deg_to_rad(2.2) * _weight * sin(_time * TAU * 0.45)
	var dip := deg_to_rad(-1.6) * sin(_sip_time / 0.40 * PI) if _sip_time < 0.40 else 0.0
	_player.set_saloon_camera_motion(roll, dip)
	_edge.set_shader_parameter("strength", _weight)
