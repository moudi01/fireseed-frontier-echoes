shader_type canvas_item;
render_mode unshaded;

uniform vec4 guide_bounds;
uniform vec4 hover_bounds;
uniform bool reduced_motion = false;
uniform sampler2D scenery_texture : filter_linear, repeat_disable;

float influence(vec2 uv, vec4 bounds) {
	vec2 offset = (uv - bounds.xy) / max(bounds.zw, vec2(0.0001));
	return 1.0 - smoothstep(0.60, 1.0, length(offset));
}

float surrounding_alpha(vec2 at, vec2 pixel) {
	vec2 x = vec2(pixel.x, 0.0);
	vec2 y = vec2(0.0, pixel.y);
	float horizontally = max(texture(scenery_texture, at + x).a, texture(scenery_texture, at - x).a);
	float vertically = max(texture(scenery_texture, at + y).a, texture(scenery_texture, at - y).a);
	vec2 diagonal = pixel * 0.72;
	float corners = max(texture(scenery_texture, at + diagonal).a, texture(scenery_texture, at - diagonal).a);
	diagonal.x = -diagonal.x;
	corners = max(corners, max(texture(scenery_texture, at + diagonal).a, texture(scenery_texture, at - diagonal).a));
	return max(max(horizontally, vertically), corners);
}

void fragment() {
	float guide = influence(UV, guide_bounds);
	float hovered = influence(UV, hover_bounds);
	float alpha = 0.0;
	if (max(guide, hovered) > 0.0) {
		float pulse = reduced_motion ? 0.77 : (0.77 + cos(TIME * 1.7453) * 0.17);
		float solid = texture(scenery_texture, UV).a;
		float edge = max(0.0, surrounding_alpha(UV, TEXTURE_PIXEL_SIZE * 3.0) - solid);
		float halo = max(0.0, surrounding_alpha(UV, TEXTURE_PIXEL_SIZE * 6.0) - solid);
		alpha = guide * pulse * (0.56 * edge + 0.14 * halo + 0.10 * solid);
		alpha = max(alpha, hovered * (0.05 * edge + 0.10 * solid));
	}
	COLOR = vec4(1.0, 0.72, 0.37, alpha);
}
