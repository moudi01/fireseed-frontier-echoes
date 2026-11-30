shader_type canvas_item;
render_mode unshaded;

uniform sampler2D field_paint : source_color, filter_linear_mipmap;
uniform vec2 ground_origin;
uniform vec2 field_size = vec2(1440.0, 900.0);
uniform vec2 party_screen;

varying vec2 surface_point;

void vertex() {
	surface_point = VERTEX;
}

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	for (int i = 0; i < 3; i++) {
		v += amp * vnoise(p);
		p = rot * p * 2.03 + vec2(17.1, 31.7);
		amp *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 world = surface_point - ground_origin;
	// Smooth non-mirrored world-space organic mottling (eliminates kaleidoscope tiling).
	float macro = fbm(world * 0.0042);
	float micro = fbm(world * 0.019 + vec2(macro * 1.8, -macro * 1.4));
	vec2 warp = vec2(macro - 0.5, micro - 0.5) * 0.22;
	vec2 paint_uv = fract(world / vec2(520.0, 390.0) + warp);
	vec3 soil = texture(field_paint, vec2(0.32, 0.62) + paint_uv * vec2(0.28, 0.22)).rgb;
	float soil_luma = dot(soil, vec3(0.31, 0.56, 0.13));

	float trail = smoothstep(0.025, 0.13, COLOR.r - COLOR.g);
	float dither = (hash21(floor(world * 0.75)) - 0.5) * 0.032;

	// Large-scale subtle earth/moss tonal variation across clearings & corridors.
	float tone_soil = mix(0.82, 1.14, macro * 0.65 + micro * 0.35) * (0.86 + soil_luma * 0.26);
	float tone_forest = mix(0.76, 1.12, macro * 0.55 + micro * 0.45);
	vec3 textured = COLOR.rgb * (mix(tone_forest, tone_soil, trail) + dither);

	// Subtle cool-damp patches on soil to break flat uniform tan color.
	vec3 damp_tint = vec3(0.36, 0.34, 0.24);
	textured = mix(textured, damp_tint * (0.7 + macro * 0.5), trail * smoothstep(0.58, 0.86, macro) * 0.22);

	vec2 edge = abs(surface_point / field_size - vec2(0.48, 0.57));
	float vignette = smoothstep(0.26, 0.78, length(edge * vec2(1.18, 1.08)));
	float falloff = smoothstep(0.08, 0.88, length((surface_point - party_screen) / field_size));
	float moss = 1.0 - smoothstep(0.14, 0.28, max(COLOR.r, max(COLOR.g, COLOR.b)));
	vec3 mist = mix(vec3(0.068, 0.098, 0.080), vec3(0.096, 0.126, 0.100), macro);
	textured = mix(textured, mist, moss * 0.36 + falloff * 0.14);
	COLOR.rgb = textured * (1.0 - vignette * 0.28);
}
