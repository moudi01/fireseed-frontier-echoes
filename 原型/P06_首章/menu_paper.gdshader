shader_type canvas_item;
render_mode unshaded;

uniform int state = 0;
uniform vec2 face_size = vec2(420.0, 66.0);

float grain(vec2 p) {
	p = fract(p * vec2(0.1031, 0.11369));
	p += dot(p, p.yx + 19.19);
	return fract((p.x + p.y) * p.x);
}

void fragment() {
	vec2 p = UV * face_size;
	float fiber = grain(floor(p * 1.4));
	float edge_x = min(p.x, face_size.x - p.x);
	float edge_y = min(p.y, face_size.y - p.y);
	float rough_edge = min(
		edge_x + (grain(vec2(floor(p.y * 0.72), 12.0)) - 0.5) * 0.84,
		edge_y + (grain(vec2(floor(p.x * 0.72), 17.0)) - 0.5) * 0.84
	);
	float coverage = smoothstep(-0.18, 1.1, rough_edge);
	float rim = 1.0 - smoothstep(1.1, 2.3, rough_edge);
	float mottling = sin(p.x * 0.051 + 0.8 * sin(p.y * 0.16)) * sin(p.y * 0.137);
	float texture_value = (fiber - 0.5) * 0.051 + mottling * 0.012;

	vec3 ink = vec3(0.137, 0.122, 0.106);
	float opacity = 0.88;
	if (state == 1 || state == 2) {
		vec3 paper = state == 1 ? vec3(0.898, 0.847, 0.749) : vec3(0.812, 0.753, 0.643);
		vec3 vermilion = state == 1 ? vec3(0.710, 0.216, 0.149) : vec3(0.588, 0.173, 0.118);
		float strip_width = clamp(face_size.y * 0.095, 4.5, 7.0);
		ink = mix(vermilion, paper, smoothstep(strip_width + 1.0, strip_width + 2.0, p.x));
		ink = mix(ink, ink * 0.81, rim * 0.49);
		opacity = 0.98;
	} else if (state == 4) {
		ink = vec3(0.682, 0.229, 0.153);
		ink = mix(ink, ink * 0.6, rim * 0.74);
		texture_value *= 1.9;
	} else {
		bool disabled = state == 3;
		vec3 rim_ink = disabled ? vec3(0.286, 0.259, 0.223) : vec3(0.459, 0.405, 0.337);
		ink = mix(ink, rim_ink, rim * (0.78 + fiber * 0.22));
		opacity = disabled ? mix(0.54, 0.83, rim) : mix(0.87, 0.99, rim);
		texture_value *= 0.71;
	}
	COLOR = vec4(ink + texture_value, coverage * opacity);
}
