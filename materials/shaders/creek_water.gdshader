shader_type spatial;
render_mode cull_back, diffuse_burley;

uniform sampler2D water_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float creek_x = 33.5;
uniform float outfall_z = 6.43;
uniform vec3 deep_water : source_color = vec3(0.055, 0.082, 0.085);
uniform vec3 shoal : source_color = vec3(0.155, 0.160, 0.125);
uniform vec3 horizon : source_color = vec3(0.61, 0.65, 0.60);
uniform vec3 iron_sediment : source_color = vec3(0.57, 0.302, 0.109);
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float cell_value(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

// Height and its analytic slope avoid resampling the current for each normal axis.
vec3 water_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 local = fract(p);
	vec2 f = local * local * (3.0 - 2.0 * local);
	vec2 slope = 6.0 * local * (1.0 - local);
	float a = cell_value(cell);
	float b = cell_value(cell + vec2(1.0, 0.0));
	float c = cell_value(cell + vec2(0.0, 1.0));
	float d = cell_value(cell + vec2(1.0, 1.0));
	return vec3(mix(mix(a, b, f.x), mix(c, d, f.x), f.y),
		slope.x * mix(b - a, d - c, f.y), slope.y * mix(c - a, d - b, f.x));
}

void fragment() {
	vec2 p = world_pos.xz;
	vec2 flow = p - vec2(0.0, TIME * 0.49);
	vec2 offset = vec2(water_noise(flow * 0.43).x, water_noise(flow * 0.36 + vec2(14.1)).x);
	vec2 warped = flow + (offset - 0.5) * vec2(1.68, 0.89);
	mat2 cross_current = mat2(vec2(0.86, -0.51), vec2(0.51, 0.86));
	vec2 swell_scale = vec2(1.45, 4.7);
	vec2 chop_scale = vec2(5.2, 10.1);
	vec3 swell = water_noise(warped * swell_scale);
	vec3 chop = water_noise(cross_current * (warped + vec2(0.0, TIME * 0.19)) * chop_scale);
	vec2 ripple = swell.yz * swell_scale * 0.71 + transpose(cross_current) * (chop.yz * chop_scale) * 0.29;
	ripple *= vec2(0.020, 0.022) * mix(1.0, 0.26, smoothstep(12.0, 34.0, length(VERTEX)));
	NORMAL_MAP = vec3(vec2(0.5) + ripple, 1.0);
	NORMAL_MAP_DEPTH = 1.0;
	float shear = water_noise(flow * vec2(1.8, 0.63)).x;
	float grit = texture(water_tex, p * vec2(1.21, 0.87)).g;
	float shallow = smoothstep(2.04, 3.66, abs(p.x - creek_x));
	vec3 color = mix(deep_water, shoal * (0.74 + grit * 0.63), shallow);
	// The west-bank MJ seep stains the shallows first and dilutes downstream.
	float downstream = max(p.y - outfall_z, 0.0);
	float plume_center = creek_x - 3.4 + min(downstream * 0.062, 2.0) + sin(p.y * 0.49) * 0.21;
	float plume_width = 0.79 + min(downstream * 0.045, 1.38);
	float plume = 1.0 - smoothstep(plume_width * 0.18, plume_width, abs(p.x - plume_center));
	plume *= smoothstep(outfall_z - 2.0, outfall_z + 1.6, p.y) * (1.0 - smoothstep(17.0, 45.0, p.y));
	plume *= 0.62 + 0.38 * shear;
	color = mix(color, iron_sediment * (0.75 + grit * 0.65), plume * 0.94);
	float grazing = pow(1.0 - clamp(dot(NORMAL, VIEW) + ripple.y * 0.52, 0.0, 1.0), 3.0);
	float glint = smoothstep(0.42, 0.81, shear * 0.55 + swell.x * 0.32 + chop.x * 0.13);
	ALBEDO = color;
	EMISSION = horizon * grazing * (0.058 + glint * 0.075) * (1.0 - plume * 0.57);
	ROUGHNESS = 0.16;
	SPECULAR = 0.55;
}
