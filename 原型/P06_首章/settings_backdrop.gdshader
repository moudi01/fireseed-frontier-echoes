shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform float blur_radius : hint_range(0.0, 6.0) = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 scene = texture(screen_texture, uv).rgb;
	if (blur_radius > 0.01) {
		vec2 radius = SCREEN_PIXEL_SIZE * blur_radius;
		scene *= 0.24;
		scene += (texture(screen_texture, uv + vec2(radius.x, 0.0)).rgb
			+ texture(screen_texture, uv - vec2(radius.x, 0.0)).rgb
			+ texture(screen_texture, uv + vec2(0.0, radius.y)).rgb
			+ texture(screen_texture, uv - vec2(0.0, radius.y)).rgb) * 0.12;
		vec2 diagonal = radius * 0.64;
		scene += (texture(screen_texture, uv + diagonal).rgb
			+ texture(screen_texture, uv - diagonal).rgb
			+ texture(screen_texture, uv + vec2(-diagonal.x, diagonal.y)).rgb
			+ texture(screen_texture, uv + vec2(diagonal.x, -diagonal.y)).rgb) * 0.07;
	}
	vec2 field = (UV - vec2(0.5, 0.48)) * vec2(1.32, 1.08);
	float edge = smoothstep(0.32, 0.82, length(field));
	float luma = dot(scene, vec3(0.29, 0.57, 0.14));
	vec3 warm_scene = mix(scene, vec3(luma) * vec3(1.08, 0.92, 0.77), 0.65 * strength);
	vec3 ink = mix(vec3(0.052, 0.048, 0.037), vec3(0.108, 0.086, 0.064), edge);
	float darken = strength * (0.78 + 0.16 * (1.0 - edge));
	COLOR = vec4(mix(warm_scene, ink, darken), 1.0);
}
