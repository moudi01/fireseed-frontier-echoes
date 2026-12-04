shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;

void fragment() {
	ALBEDO = vec3(1.0, 0.99, 0.94);
	ALPHA = 0.72;
}
