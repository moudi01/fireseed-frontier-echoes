shader_type canvas_item;
render_mode unshaded;

uniform vec2 field_size = vec2(1280.0, 800.0);
uniform vec2 party_screen = vec2(614.0, 456.0);
uniform vec2 world_offset = vec2(0.0, 0.0);
uniform float clock = 0.0;
uniform float reduced_motion = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = uv * field_size;

	// Soft forest-edge vignette framing outer edges without crushing center readability.
	vec2 edge = (uv - vec2(0.49, 0.53)) * vec2(1.18, 1.08);
	float vig = smoothstep(0.32, 0.86, length(edge));
	vec3 vig_col = vec3(0.032, 0.055, 0.044);
	float vig_alpha = vig * 0.48;

	// Warm commander lantern glow around feet + ~2-3 hexes with gentle breathing pulse.
	float breath = mix(1.0 + 0.055 * sin(clock * 1.9) + 0.025 * sin(clock * 3.7), 1.0, reduced_motion);
	vec2 d_party = (px - party_screen) / vec2(220.0 * breath, 150.0 * breath);
	float dist_sq = dot(d_party, d_party);
	float lantern = exp(-dist_sq * 1.65) * 0.20;
	vec3 lantern_col = vec3(0.96, 0.69, 0.36);

	// 16 subtle slow-drifting warm dust motes / forest glints (hidden under reduced motion).
	float mote_glow = 0.0;
	if (reduced_motion < 0.5) {
		for (int i = 0; i < 16; i++) {
			float fi = float(i);
			float sx = hash21(vec2(fi * 3.17, 1.73));
			float sy = hash21(vec2(fi * 7.41, 4.29));
			float speed = 6.0 + hash21(vec2(fi, 9.13)) * 10.0;
			vec2 base = vec2(sx, sy) * field_size;
			vec2 drift = vec2(sin(clock * 0.45 + fi * 1.9) * 18.0, -clock * speed);
			vec2 pos = mod(base + drift + world_offset * 0.18, field_size);
			float r = length(px - pos);
			float size_px = 1.6 + hash21(vec2(fi, 2.31)) * 1.8;
			float twinkle = 0.45 + 0.55 * sin(clock * (1.2 + sx * 1.6) + fi * 2.7);
			float near_party = 0.38 + 0.62 * exp(-length((pos - party_screen) / vec2(440.0, 310.0)));
			mote_glow += smoothstep(size_px * 2.4, 0.0, r) * twinkle * near_party * 0.24;
		}
	}

	// Composite vignette darken + additive warm lantern & motes via alpha blending.
	vec3 warm = lantern_col * (lantern + mote_glow);
	float out_alpha = clamp(vig_alpha + lantern * 0.55 + mote_glow * 0.85, 0.0, 0.72);
	vec3 out_rgb = mix(vig_col, warm / max(0.001, lantern + mote_glow), clamp((lantern + mote_glow) / max(0.001, out_alpha), 0.0, 1.0));
	COLOR = vec4(out_rgb, out_alpha);
}
