shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform float density : hint_range(0.0, 0.15) = 0.082;

void fragment() {
	float width = sin(UV.y * 3.14159);
	float fade = smoothstep(0.0, 0.12, UV.x) * (1.0 - smoothstep(0.35, 1.0, UV.x));
	ALBEDO = vec3(1.0, 0.75, 0.43);
	ALPHA = width * width * fade * density;
}
