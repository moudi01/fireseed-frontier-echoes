shader_type canvas_item;
render_mode unshaded;

// The three washes sit behind the HUD, the guide, and the open town drawer.
uniform int wash = 0;
uniform vec2 drawer_size = vec2(426.0, 720.0);
uniform float feather_width = 36.0;
uniform vec2 crest_center = vec2(202.0, 113.0);

float leather_noise(vec2 cell) {
	vec3 seed = fract(vec3(cell.xyx) * 0.1031);
	seed += dot(seed, seed.yzx + 33.33);
	return fract((seed.x + seed.y) * seed.z);
}

float drawn_line(float distance, float half_width, float aa) {
	return 1.0 - smoothstep(max(half_width - aa, 0.0), half_width + aa, abs(distance));
}

float compass_sketch(vec2 point, float radius, float aa) {
	float radial = length(point);
	float rings = max(drawn_line(radial - radius, 0.52, aa),
		drawn_line(radial - radius + 4.5, 0.48, aa) * 0.76);
	rings = max(rings, drawn_line(radial - radius * 0.69, 0.48, aa) * 0.67);
	float angle = atan(point.y, point.x + 0.0001);
	float division = abs(fract(angle * (48.0 / TAU) + 0.5) - 0.5);
	float ticks = drawn_line(division * (TAU / 48.0) * radial, 0.43, aa);
	ticks *= smoothstep(radius - 15.0, radius - 12.0, radial) *
		(1.0 - smoothstep(radius - 5.0, radius - 4.0, radial));
	float diagonals = drawn_line((abs(point.x) - abs(point.y)) * 0.7071, 0.44, aa);
	float axes = drawn_line(min(abs(point.x), abs(point.y)), 0.49, aa);
	float spoke_mask = 1.0 - smoothstep(radius - 8.0, radius - 4.0, radial);
	float boss = drawn_line(radial - 11.0, 0.53, aa);
	return max(rings, max(ticks * 0.77, max(boss, max(axes, diagonals * 0.60) * spoke_mask * 0.68)));
}

vec4 drawer_material(vec2 uv) {
	vec2 point = uv * drawer_size;
	vec2 screen_step = fwidth(point);
	float aa = max(0.12, max(screen_step.x, screen_step.y) * 0.65);
	float edge = smoothstep(0.0, max(feather_width, 0.5), point.x);

	vec3 leather = mix(vec3(0.255, 0.164, 0.101), vec3(0.095, 0.071, 0.057),
		smoothstep(0.03, 0.98, uv.y));
	float pores = leather_noise(floor(point * 0.87));
	float fiber = leather_noise(floor(point * vec2(0.41, 1.13)));
	leather *= 1.0 + (mix(pores, fiber, 0.28) * 2.0 - 1.0) * 0.07;

	float upper = compass_sketch(point - vec2(drawer_size.x - 17.0, 32.0), 120.0, aa);
	float lower = compass_sketch(point - vec2(drawer_size.x - 28.0, drawer_size.y - 57.0), 140.0, aa);
	leather = mix(leather, vec3(0.64, 0.46, 0.29), max(upper, lower) * 0.08);

	vec2 rail = point - vec2(feather_width + 6.0, drawer_size.y * 0.5);
	float fade_ends = smoothstep(0.0, 90.0, min(point.y, drawer_size.y - point.y));
	float divider = drawn_line(rail.x, 0.5, aa) * fade_ends * smoothstep(5.0, 7.0, abs(rail.y));
	float diamond = drawn_line((abs(rail.x) + abs(rail.y) - 4.8) * 0.7071, 0.51, aa);
	leather = mix(leather, vec3(0.48, 0.31, 0.16), max(divider * 0.46, diamond * 0.72));

	float amber = (1.0 - smoothstep(0.0, 90.0, length(point - crest_center))) * 0.18;
	leather = mix(leather, vec3(0.93, 0.56, 0.25), amber);
	return vec4(leather, edge * mix(0.88, 0.92, uv.y));
}

void fragment() {
	vec3 shade;
	float opacity;
	if (wash == 0) {
		float west = exp(-pow((UV.x - 0.075) / 0.24, 2.0));
		float center = exp(-pow((UV.x - 0.50) / 0.19, 2.0));
		float east = exp(-pow((UV.x - 0.91) / 0.19, 2.0));
		float falloff = 1.0 - smoothstep(0.19, 1.0, UV.y);
		float pillars = clamp(west * 0.81 + center * 0.73 + east * 0.48, 0.0, 0.88);
		shade = vec3(0.078, 0.065, 0.052);
		opacity = pillars * falloff;
	} else if (wash == 1) {
		float lower = smoothstep(0.03, 0.68, UV.y);
		float center = smoothstep(0.0, 0.26, UV.x) * smoothstep(0.0, 0.26, 1.0 - UV.x);
		shade = vec3(0.087, 0.068, 0.055);
		opacity = lower * mix(0.52, 0.89, center);
	} else {
		vec4 drawer = drawer_material(UV);
		shade = drawer.rgb;
		opacity = drawer.a;
	}
	COLOR *= vec4(shade, opacity);
}
