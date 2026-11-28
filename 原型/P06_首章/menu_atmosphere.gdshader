shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D background_texture : source_color, filter_linear, repeat_disable;
uniform vec2 viewport_size = vec2(1440.0, 900.0);
uniform float motion_time = 0.0;

const float PHOTO_ASPECT = 1672.0 / 941.0;
const vec2 TOWER_UV = vec2(0.771, 0.208);
const vec3 SHADE = vec3(0.0863, 0.0745, 0.0627);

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

float snow_layer(vec2 position, vec2 wind, vec2 radius, float cutoff) {
	vec3 seed = cell_random(floor(position));
	vec2 offset = fract(position) - mix(vec2(0.23), vec2(0.77), seed.xy);
	vec2 along_wind = vec2(dot(offset, wind), dot(offset, vec2(-wind.y, wind.x)));
	float flake = 1.0 - smoothstep(0.25, 1.0, length(along_wind / radius));
	return flake * step(cutoff, seed.z);
}

void fragment() {
	float aspect = max(viewport_size.x, 1.0) / max(viewport_size.y, 1.0);
	vec2 cover = min(vec2(aspect / PHOTO_ASPECT, PHOTO_ASPECT / aspect), vec2(1.0));
	float drift = motion_time * 0.043;
	vec2 span = cover * (0.982 - 0.012 * sin(drift));
	vec2 center = vec2(0.5) + vec2(0.005 * sin(drift), 0.004 * sin(drift * 0.72));
	// Keep the lantern within the crop as the window changes shape.
	center.x = max(center.x, TOWER_UV.x - 0.40 * span.x);
	center.y = min(center.y, TOWER_UV.y + 0.39 * span.y);
	center = clamp(center, span * 0.5, vec2(1.0) - span * 0.5);
	vec2 photo_uv = center + (UV - 0.5) * span;
	vec3 color = texture(background_texture, photo_uv).rgb;

	// The moving haze follows the valley and the foot of the bridge.
	vec2 mist_uv = photo_uv * vec2(8.0, 23.0) - motion_time * vec2(0.046, 0.018);
	mist_uv.y += 0.37 * sin(mist_uv.x * 1.16);
	float density = smoothstep(0.18, 0.88, mist_noise(mist_uv));
	float valley = 1.0 - smoothstep(0.035, 0.115, abs(photo_uv.y - (0.55 + 0.16 * photo_uv.x)));
	valley *= smoothstep(0.34, 0.47, photo_uv.x) * (1.0 - smoothstep(0.60, 0.75, photo_uv.x));
	float gorge = smoothstep(0.54, 0.74, photo_uv.x) * smoothstep(0.66, 0.90, photo_uv.y);
	color = mix(color, vec3(0.52, 0.59, 0.65), density * (0.088 * valley + 0.112 * gorge));

	vec2 from_lantern = (photo_uv - TOWER_UV) * vec2(PHOTO_ASPECT, 1.0);
	float radius_squared = dot(from_lantern, from_lantern);
	float lantern_core = 1.0 - smoothstep(0.000025, 0.00029, radius_squared);
	float lantern_halo = 1.0 - smoothstep(0.00013, 0.009, radius_squared);
	float breath = 0.5 + 0.5 * sin(motion_time * 0.83 - 0.60);
	color += vec3(1.0, 0.65, 0.32) * (0.055 * lantern_core + 0.027 * lantern_halo) * breath;

	vec2 screen_position = UV * vec2(aspect, 1.0);
	vec2 far_wind = vec2(0.86, 0.51);
	vec2 near_wind = vec2(0.94, 0.34);
	float far_snow = snow_layer(screen_position * 37.0 - far_wind * motion_time * 1.10, far_wind, vec2(0.082, 0.044), 0.915);
	float near_snow = snow_layer(screen_position * 17.0 - near_wind * motion_time * 1.62 + vec2(9.2, 4.8), near_wind, vec2(0.105, 0.045), 0.945);
	color = mix(color, vec3(0.74, 0.82, 0.90), 0.29 * far_snow + 0.42 * near_snow);

	float left_shade = 0.80 * (1.0 - smoothstep(0.0, 0.45, UV.x));
	float footer_shade = 0.46 * smoothstep(0.73, 1.0, UV.y);
	color = mix(color, SHADE, 1.0 - (1.0 - left_shade) * (1.0 - footer_shade));
	COLOR = vec4(color, 1.0);
}
