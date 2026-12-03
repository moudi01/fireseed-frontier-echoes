shader_type canvas_item;
render_mode unshaded;

uniform vec2 surface_size = vec2(1.0);
uniform vec2 center = vec2(0.0);
uniform vec2 half_extent = vec2(1.0);
uniform float ellipse_weight = 0.0;
uniform float ring_strength = 0.9;
uniform float shade_strength = 0.72;
uniform bool has_target = false;
uniform vec4 caption_rect = vec4(0.0);
uniform bool ring_only = false;

float hole_edge(vec2 point) {
	vec2 extent = max(half_extent, vec2(1.0));
	float roundness = min(17.0, extent.y * 0.64);
	vec2 corner = abs(point) - extent + roundness;
	float rounded_box = length(max(corner, vec2(0.0))) + min(max(corner.x, corner.y), 0.0) - roundness;
	float ellipse = (length(point / extent) - 1.0) * min(extent.x, extent.y);
	return mix(rounded_box, ellipse, ellipse_weight);
}

void fragment() {
	vec3 ink = vec3(0.056, 0.041, 0.035);
	if (ring_only) {
		float edge = hole_edge(UV * surface_size - center);
		float core = 1.0 - smoothstep(0.65, 1.85, abs(edge));
		float trim = (1.0 - smoothstep(0.3, 1.20, abs(edge - 4.1))) * 0.63;
		float halo = (1.0 - smoothstep(0.0, 17.0, abs(edge + 0.5))) * 0.29;
		vec3 gold = mix(vec3(0.71, 0.39, 0.17), vec3(1.0, 0.80, 0.49), max(core, trim));
		COLOR = vec4(gold, max(max(core, trim), halo) * ring_strength);
	} else {
		float shade = shade_strength;
		if (has_target) {
			float edge = hole_edge(UV * surface_size - center);
			shade *= smoothstep(-10.0, 11.0, edge);
		}
		if (caption_rect.z > 0.0) {
			vec2 pixel = UV * surface_size;
			vec2 edge = min(pixel - caption_rect.xy, caption_rect.xy + caption_rect.zw - pixel);
			float readable = smoothstep(0.0, 5.0, min(edge.x, edge.y));
			shade = mix(shade, min(shade, 0.14), readable);
		}
		COLOR = vec4(ink, shade);
	}
}
