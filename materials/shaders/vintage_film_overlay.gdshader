shader_type canvas_item;

// Authentic 1890s early nitrate-celluloid / kinetoscope camera film overlay
// for the FORM 19 loading screen. No CRT scanlines, no VHS warble, no RGB split.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float film_time = 0.0;
uniform float intensity : hint_range(0.0, 1.0) = 1.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = 1.0 / max(SCREEN_PIXEL_SIZE, vec2(0.0001));
	float aspect = px.x / max(px.y, 1.0);

	// 18 fps hand-cranked kinetoscope / early 35mm reel cadence
	float film_frame = floor(film_time * 18.0);

	// Subtle mechanical film-gate weave (+/-0.65 px vertical, +/-0.25 px horizontal)
	vec2 gate_jitter = vec2(
		(hash11(film_frame * 1.73) - 0.5) * 0.5,
		(hash11(film_frame * 3.19 + 7.1) - 0.5) * 1.3
	) * SCREEN_PIXEL_SIZE * intensity;

	vec3 base = texture(screen_tex, clamp(uv + gate_jitter, vec2(0.001), vec2(0.999))).rgb;

	// Warm 1890s silver-sepia projector lamp flicker (~4.5% organic shutter/arc pulse)
	float flicker = 1.0 + (
		(hash11(film_frame * 0.91) - 0.5) * 0.055 +
		sin(film_time * 37.0) * 0.014
	) * intensity;
	base *= flicker;

	// Subtle aged silver-nitrate sepia toning in midtones/highlights
	float luma = dot(base, vec3(0.299, 0.587, 0.114));
	vec3 sepia_tint = mix(base, vec3(luma) * vec3(1.10, 0.98, 0.80), 0.16 * intensity);
	vec3 col = sepia_tint;

	// Fine 18-fps silver-halide emulsion grain (stronger in warm midtones & darks)
	vec2 grain_cell = floor(uv * px * 0.65);
	float grain = hash12(grain_cell + vec2(film_frame * 17.3, film_frame * 9.7)) - 0.5;
	col += grain * 0.048 * intensity * vec3(1.05, 0.94, 0.76);

	// Traveling vertical celluloid scratches ("rain" on worn 35mm stock)
	float scratch_acc = 0.0;
	float dark_scratch = 0.0;
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		float active = step(0.32, hash11(floor(film_frame * 0.5) + fi * 19.7));
		float sx = fract(hash11(fi * 41.3 + floor(film_time * 0.8)) + sin(film_time * (0.35 + fi * 0.17)) * 0.04);
		// Keep primary scratches slightly away from dead center text if needed, or ultra-delicate
		float dist = abs(uv.x - sx) * px.x;
		float line = smoothstep(1.35, 0.15, dist);
		float v_break = smoothstep(0.25, 0.75, hash12(vec2(floor(uv.y * 26.0), film_frame + fi * 13.0)));
		if (i < 2) {
			scratch_acc += line * v_break * active;
		} else {
			dark_scratch += line * v_break * active;
		}
	}
	col += scratch_acc * vec3(0.24, 0.20, 0.14) * intensity;
	col *= 1.0 - dark_scratch * 0.35 * intensity;

	// Sparse frame-stepped dust specks, tiny emulsion pinholes & occasional gate hair
	vec2 speck_grid = floor(uv * vec2(34.0 * aspect, 34.0));
	float speck_rnd = hash12(speck_grid + film_frame * 5.13);
	if (speck_rnd > 0.9945) {
		vec2 local = fract(uv * vec2(34.0 * aspect, 34.0)) - 0.5;
		float d = length(local);
		float blotch = smoothstep(0.34, 0.08, d);
		if (fract(speck_rnd * 91.7) > 0.45) {
			col *= 1.0 - blotch * 0.55 * intensity; // dark soot dust speck
		} else {
			col += blotch * vec3(0.22, 0.18, 0.12) * intensity; // silver emulsion pinhole
		}
	}

	// Subtle scrolling 35mm Edison archival sprocket perforations on far left/right dark margins
	float edge_x = min(uv.x, 1.0 - uv.x) * px.x;
	if (edge_x > 3.5 && edge_x < 14.5) {
		float scroll_y = fract(uv.y * 9.0 + film_time * 1.35);
		vec2 perf_uv = vec2((edge_x - 9.0) / 4.2, (scroll_y - 0.5) / 0.24);
		vec2 q = abs(perf_uv) - vec2(0.55, 0.55);
		float rrect = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 0.25;
		float perf = 1.0 - smoothstep(-0.08, 0.12, rrect);
		col = mix(col, vec3(0.16, 0.125, 0.08), perf * 0.28 * intensity);
	}

	// Soft 1890s brass-lens optical vignette + rounded celluloid gate corners
	vec2 centered = (uv - 0.5) * 2.0;
	float vig = 1.0 - smoothstep(0.62, 1.48, length(centered * vec2(0.96, 1.06))) * 0.48 * intensity;
	col *= vig;

	// Rounded vintage camera gate aperture corners (18 px radius)
	vec2 corner_px = min(uv * px, (1.0 - uv) * px);
	float gate_r = 20.0;
	if (corner_px.x < gate_r && corner_px.y < gate_r) {
		float cd = length(vec2(gate_r) - corner_px);
		float mask = smoothstep(gate_r - 1.5, gate_r + 1.0, cd);
		col = mix(col, vec3(0.012, 0.009, 0.007), mask * intensity);
	}

	COLOR = vec4(clamp(col, vec3(0.0), vec3(1.0)), 1.0);
}
