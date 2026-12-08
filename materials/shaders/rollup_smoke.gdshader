shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

instance uniform float opacity = 0.0;
instance uniform float phase = 0.0;
instance uniform float warmth = 1.0;

void vertex() {
	// Camera-facing billboard puff; world scale drifts and expands smoothly from ember/mouth.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1],
		INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	// Gentle multi-lobe organic vapor warp — zero sharp vertical stripe streaks.
	vec2 q = p;
	q.x += 0.14 * sin(p.y * 2.3 + phase) + 0.07 * cos(p.y * 4.1 - phase * 0.7);
	q.y += 0.10 * cos(p.x * 2.5 - phase * 0.6);
	float r2 = dot(q, q);
	float core = exp(-3.4 * r2);
	float lobe_a = exp(-4.8 * dot(q - vec2(0.18, 0.12), q - vec2(0.18, 0.12)));
	float lobe_b = exp(-5.2 * dot(q + vec2(0.16, -0.14), q + vec2(0.16, -0.14)));
	float puff = mix(core, max(core, 0.68 * max(lobe_a, lobe_b)), 0.55);
	float wisp = 0.86 + 0.14 * sin(q.x * 3.8 + q.y * 3.1 + phase);
	float edge_fade = 1.0 - smoothstep(0.45, 0.98, length(p));
	vec3 lamp_tint = vec3(0.86, 0.81, 0.73);
	vec3 moon_tint = vec3(0.72, 0.75, 0.80);
	ALBEDO = mix(moon_tint, lamp_tint, clamp(warmth * (1.0 - UV.y * 0.5), 0.0, 1.0));
	ALPHA = clamp(opacity * puff * wisp * edge_fade, 0.0, 0.36);
}
