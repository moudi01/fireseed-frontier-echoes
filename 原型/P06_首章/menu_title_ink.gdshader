shader_type canvas_item;
render_mode unshaded;

float paper_grain(vec2 p) {
	p = fract(p * vec2(0.1031, 0.11369));
	p += dot(p, p.yx + 19.19);
	return fract((p.x + p.y) * p.x);
}

void fragment() {
	// Preserve the font's glyph mask and break up the interior like worn ink.
	vec2 pixel = FRAGCOORD.xy;
	float fleck = paper_grain(floor(pixel * vec2(0.62, 0.28)));
	float fiber = paper_grain(floor(pixel));
	COLOR.rgb *= 0.93 + fiber * 0.07;
	COLOR.a *= 1.0 - smoothstep(0.89, 1.0, fleck) * 0.46;
}
