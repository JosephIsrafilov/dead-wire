shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform float intensity = 0.0;
uniform float phase = 0.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1],
		INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float sway = 0.06 * sin(phase * 1.7 + p.y * 4.5);
	// Teardrop sulfur flame core near lower center + soft radial warm halo.
	vec2 fp = vec2((p.x - sway) * 2.1, (p.y - 0.10) * 1.3);
	float taper = mix(1.0, 2.0, smoothstep(-0.3, 0.7, fp.y));
	fp.x *= taper;
	float r_flame = length(fp);
	float core = exp(-5.5 * r_flame * r_flame);
	float halo = exp(-2.8 * dot(p, p));
	float sparks = exp(-42.0 * dot(p - vec2(0.20, 0.28 + 0.06 * sin(phase)), p - vec2(0.20, 0.28 + 0.06 * sin(phase)))) * 0.55
		+ exp(-48.0 * dot(p - vec2(-0.22, 0.38), p - vec2(-0.22, 0.38))) * 0.45;
	float edge = 1.0 - smoothstep(0.65, 1.0, length(p));
	vec3 col = mix(vec3(1.0, 0.30, 0.03), vec3(1.0, 0.88, 0.38), clamp(core * 1.35, 0.0, 1.0));
	ALBEDO = col * intensity * (0.48 * halo + 1.45 * core + sparks * 1.1) * edge;
	ALPHA = clamp(intensity * (0.42 * halo + 1.10 * core + sparks) * edge, 0.0, 1.0);
}
