shader_type canvas_item;
render_mode unshaded;

uniform sampler2D background_texture : source_color, filter_linear, repeat_disable;
uniform vec2 viewport_size = vec2(1440.0, 900.0);
uniform float motion_time = 0.0;

const vec2 PHOTO_SIZE = vec2(1672.0, 941.0);
const float PHOTO_ASPECT = 1672.0 / 941.0;
const vec2 TOWER_UV = vec2(0.771, 0.208);
// Pixel centers and flame sizes sampled from the background plate, with the enclosed beacon first.
const vec3 FIRE_SOURCES[10] = {
	vec3(1286.0, 190.0, 10.0),
	vec3(774.0, 691.0, 12.0), vec3(915.0, 651.0, 9.0),
	vec3(1053.0, 623.0, 8.0), vec3(1236.0, 574.0, 7.0),
	vec3(878.0, 363.0, 7.0), vec3(974.0, 359.0, 7.0),
	vec3(1118.0, 351.0, 7.0), vec3(1202.0, 365.0, 8.0),
	vec3(1409.0, 375.0, 6.0)
};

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

float soft_ellipse(vec2 offset, vec2 axes) {
	vec2 point = offset / axes;
	return 1.0 - smoothstep(0.08, 1.0, dot(point, point));
}

vec3 fire_motion(vec2 pixel, float fire_time) {
	vec3 effect = vec3(0.0);
	for (int i = 0; i < FIRE_SOURCES.length(); i++) {
		vec3 source = FIRE_SOURCES[i];
		vec2 offset = pixel - source.xy;
		float size = source.z;
		vec2 light_axes = size * vec2(7.0, 8.0);
		vec2 outer = offset / (light_axes * 1.045);
		if (dot(outer, outer) >= 1.0) {
			continue;
		}
		float phase = float(i) * 1.73;
		float flutter = sin(fire_time * 5.4 + phase);
		float flutter_fast = sin(fire_time * 8.9 + phase * 1.9);
		float reach = 1.0 + 0.045 * sin(fire_time * 2.25 + phase);
		float light_pool = soft_ellipse(offset, light_axes * reach);
		effect.z += light_pool * (0.077 * flutter + 0.022 * flutter_fast);
		if (i > 0) {
			// Move the painted flame tips while keeping the brazier and masonry fixed.
			float flame = soft_ellipse(offset + vec2(0.0, size * 0.52), size * vec2(0.74, 0.92));
			effect.xy += size * flame * vec2(0.085 * flutter_fast, 0.10 * flutter);
		}
	}
	return effect;
}

float drifting_fog(vec2 pixel) {
	float near_bridge = soft_ellipse(pixel - vec2(866.0, 660.0), vec2(188.0, 66.0));
	float gorge = soft_ellipse(pixel - vec2(1043.0, 715.0), vec2(240.0, 99.0));
	float bend = soft_ellipse(pixel - vec2(1208.0, 579.0), vec2(149.0, 67.0));
	float light = max(max(near_bridge * 0.94, gorge * 0.82), bend * 0.67);
	if (light <= 0.0) {
		return 0.0;
	}
	vec2 wind = pixel / vec2(156.0, 25.0) - motion_time * vec2(0.36, 0.13);
	wind.y += 0.33 * sin(wind.x * 1.7);
	float cloud = mist_noise(wind);
	float threads = mist_noise(wind * vec2(1.91, 1.56) + vec2(4.2, 6.9));
	float wisp = smoothstep(0.43, 0.81, cloud * 0.74 + threads * 0.26);
	return light * wisp * 0.31;
}

vec3 sample_detail(vec2 uv, vec2 screen_pixel_size) {
	vec3 color = texture(background_texture, uv).rgb;
	if (uv.x > 0.37 && color.r > 0.055 && screen_pixel_size.y * PHOTO_SIZE.y < 1.0) {
		vec2 texel = 1.0 / PHOTO_SIZE;
		vec3 area = 0.25 * (
			texture(background_texture, uv + vec2(texel.x, 0.0)).rgb
			+ texture(background_texture, uv - vec2(texel.x, 0.0)).rgb
			+ texture(background_texture, uv + vec2(0.0, texel.y)).rgb
			+ texture(background_texture, uv - vec2(0.0, texel.y)).rgb
		);
		// Retain small masonry edges on larger displays without ringing out into the mist.
		color += clamp(color - area, vec3(-0.075), vec3(0.075)) * 0.19;
	}
	return clamp(color, vec3(0.0), vec3(1.0));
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
	vec2 pixel = photo_uv * PHOTO_SIZE;
	float motion_strength = smoothstep(0.0, 0.48, motion_time);
	vec3 flame = vec3(0.0);
	if (motion_strength > 0.0 && pixel.x > 660.0) {
		flame = fire_motion(pixel, motion_time / 3.0) * motion_strength;
	}
	vec3 color = sample_detail(photo_uv + flame.xy / PHOTO_SIZE, SCREEN_PIXEL_SIZE);
	color *= 1.0 + flame.z;
	if (motion_strength > 0.0 && pixel.y > 500.0) {
		color = mix(color, vec3(0.31, 0.217, 0.145), drifting_fog(pixel) * motion_strength);
	}

	float left_shade = 0.80 * (1.0 - smoothstep(0.0, 0.45, UV.x));
	float footer_shade = 0.46 * smoothstep(0.73, 1.0, UV.y);
	color *= (1.0 - left_shade) * (1.0 - footer_shade);
	COLOR = vec4(color, 1.0);
}
