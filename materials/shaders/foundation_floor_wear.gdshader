shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 pigment : source_color = vec4(0.13, 0.11, 0.09, 0.4);
uniform float grit : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec2 texel = floor(UV * 56.0);
	float edge = max(abs(p.x), abs(p.y));
	float fleck = fract(sin(dot(texel, vec2(42.19, 17.513))) * 43756.175);
	float shoe = 1.0 - smoothstep(0.17, 0.95, length(vec2(p.x, p.y * 0.89)) + (fleck - 0.5) * 0.26);
	float tread = mix(0.52, 1.0, step(0.48, fract(UV.y * 8.0 + abs(p.x) * 0.7)));
	ALBEDO = pigment.rgb;
	ALPHA = pigment.a * mix(1.0 - smoothstep(0.20, 1.0, edge), shoe * tread * (0.55 + fleck * 0.45), grit);
}
