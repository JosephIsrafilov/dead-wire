shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform vec4 tint : source_color = vec4(1.0, 0.86, 0.60, 0.075);

void fragment() {
	float across = UV.x > 0.0 && UV.x < 1.0 ? pow(max(0.0, sin(UV.x * PI)), 2.2) : 0.0;
	float along = smoothstep(0.0, 0.18, UV.y) * pow(max(0.0, 1.0 - UV.y), 1.85);
	float view_fade = smoothstep(0.22, 0.75, abs(dot(normalize(NORMAL), normalize(VIEW))));
	ALBEDO = tint.rgb;
	ALPHA = clamp(tint.a * across * along * view_fade, 0.0, 0.14);
}
