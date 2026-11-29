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

float grain(vec2 point) {
	return fract(sin(dot(point, vec2(21.139, 67.879))) * 22543.78125);
}

void fragment() {
	vec2 world = surface_point - ground_origin;
	vec2 grain_uv = 1.0 - abs(fract(world / vec2(408.0, 286.0)) * 2.0 - 1.0);
	vec3 soil = texture(field_paint, vec2(0.30, 0.60) + grain_uv * vec2(0.37, 0.26)).rgb;
	vec3 leaves = texture(field_paint, vec2(0.024, 0.075) + grain_uv * vec2(0.25, 0.165)).rgb;
	float soil_luma = dot(soil, vec3(0.31, 0.56, 0.13));
	float leaf_luma = dot(leaves, vec3(0.31, 0.56, 0.13));
	float trail = smoothstep(0.025, 0.13, COLOR.r - COLOR.g);
	float dither = (grain(floor(world * 0.8)) - 0.5) * 0.042;
	vec3 textured = COLOR.rgb * (mix(0.71 + leaf_luma * 0.76, 0.58 + soil_luma * 0.80, trail) + dither);
	vec2 edge = abs(surface_point / field_size - vec2(0.48, 0.57));
	float vignette = smoothstep(0.24, 0.74, length(edge * vec2(1.2, 1.1)));
	float falloff = smoothstep(0.05, 0.86, length((surface_point - party_screen) / field_size));
	float moss = 1.0 - smoothstep(0.14, 0.28, max(COLOR.r, max(COLOR.g, COLOR.b)));
	vec3 mist = mix(vec3(0.075, 0.105, 0.088), vec3(0.104, 0.133, 0.107), leaf_luma);
	textured = mix(textured, mist, moss * 0.34 + falloff * 0.16);
	COLOR.rgb = textured * (1.0 - vignette * 0.32);
}
