shader_type canvas_item;
render_mode unshaded;

uniform sampler2D background_texture : source_color, filter_linear, repeat_disable;
uniform vec2 viewport_size = vec2(1440.0, 900.0);
uniform float motion_time = 0.0;

const float PHOTO_ASPECT = 1670.0 / 941.0;
const vec2 TOWER_UV = vec2(0.771, 0.208);

vec3 cell_random(vec2 cell) {
	vec3 seed = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	seed += dot(seed, seed.yxz + 33.33);
	return fract((seed.xxy + seed.yzz) * seed.zyx);
}

float mist_noise(vec2 position) {
	vec2 cell = floor(position);
	vec2 blend = smoothstep(vec2(0.0), vec2(1.0), fract(position));
	float upper = mix(cell_random(cell).x, cell_random(cell + vec2(1.0, 0.0)).x, blend.x);
	float lower = mix(cell_random(cell + vec2(0.0, 1.0)).x, cell_random(cell + vec2(1.0)).x, blend.x);
	return mix(upper, lower, blend.y);
}

void fragment() {
	float aspect = max(viewport_size.x, 1.0) / max(viewport_size.y, 1.0);
	vec2 cover = min(vec2(aspect / PHOTO_ASPECT, PHOTO_ASPECT / aspect), vec2(1.0));
	vec2 center = vec2(0.5);
	// Keep the lantern within the crop as the window changes shape.
	center.x = max(center.x, TOWER_UV.x - 0.40 * cover.x);
	center.y = min(center.y, TOWER_UV.y + 0.39 * cover.y);
	center = clamp(center, cover * 0.5, vec2(1.0) - cover * 0.5);
	vec2 photo_uv = center + (UV - 0.5) * cover;
	vec3 color = texture(background_texture, photo_uv).rgb;

	// Animate the existing pools of warm light without expanding their reach.
	float lit = smoothstep(0.045, 0.30, color.r) * smoothstep(0.015, 0.10, color.r - color.b);
	vec2 mist_uv = photo_uv * vec2(10.0, 27.0) - motion_time * vec2(0.14, 0.025);
	mist_uv.y += 0.37 * sin(mist_uv.x * 1.16);
	float density = smoothstep(0.18, 0.88, mist_noise(mist_uv));
	float phase = dot(photo_uv, vec2(43.0, -19.0));
	float flicker = 0.034 * sin(motion_time * 2.7 + phase) + 0.011 * sin(motion_time * 5.2 - phase);
	float motion_strength = smoothstep(0.0, 0.65, motion_time);
	color *= 1.0 + lit * motion_strength * ((density - 0.5) * 0.22 + flicker);

	float left_shade = 0.80 * (1.0 - smoothstep(0.0, 0.45, UV.x));
	float footer_shade = 0.46 * smoothstep(0.73, 1.0, UV.y);
	color *= (1.0 - left_shade) * (1.0 - footer_shade);
	COLOR = vec4(color, 1.0);
}
