shader_type canvas_item;
render_mode unshaded;

// The three washes sit behind the HUD, the guide, and the open town drawer.
uniform int wash = 0;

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
		float edge = smoothstep(0.0, 0.37, UV.x);
		float pocket = exp(-pow((UV.y - 0.43) / 0.30, 2.0)) * (1.0 - smoothstep(0.14, 0.54, UV.x));
		shade = mix(vec3(0.077, 0.103, 0.104), vec3(0.18, 0.134, 0.094), pocket * 0.57);
		opacity = edge * 0.97;
	}
	COLOR *= vec4(shade, opacity);
}
