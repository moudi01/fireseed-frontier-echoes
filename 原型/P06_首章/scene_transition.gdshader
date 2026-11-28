shader_type canvas_item;
render_mode unshaded;

uniform sampler2D old_plate : source_color, filter_linear, repeat_disable;
uniform sampler2D new_plate : source_color, filter_linear, repeat_disable;
uniform bool has_old_plate = false;
uniform bool has_new_plate = false;
uniform vec4 old_crop = vec4(0.5, 0.5, 1.0, 1.0);
uniform vec4 new_crop = vec4(0.5, 0.5, 1.0, 1.0);
uniform float old_zoom = 1.0;

uniform vec4 plate_tint : source_color;
uniform vec4 backdrop : source_color;
uniform vec4 warm_black : source_color;
uniform vec4 flash_color : source_color;
uniform vec4 composition = vec4(0.0, 0.0, 1.0, 0.0);
uniform bool use_ink_mask = false;
uniform float paper_aspect = 1.0;

float paper_hash(vec2 point) {
	point = fract(point * vec2(0.1031, 0.11369));
	point += dot(point, point.yx + 19.19);
	return fract((point.x + point.y) * point.x);
}

float paper_noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 f = fract(point);
	vec2 weight = f * f * (3.0 - 2.0 * f);
	float top = mix(paper_hash(cell), paper_hash(cell + vec2(1.0, 0.0)), weight.x);
	float bottom = mix(paper_hash(cell + vec2(0.0, 1.0)), paper_hash(cell + 1.0), weight.x);
	return mix(top, bottom, weight.y);
}

float ink_coverage(vec2 uv, float progress) {
	vec2 paper = uv * vec2(paper_aspect, 1.0);
	float cloud = mix(paper_noise(paper * 3.1 + vec2(17.0, 11.0)),
		paper_noise(paper * 6.8 + vec2(2.0, 6.0)), 0.24);
	float edge = mix(-0.125, 1.125, progress);
	float soft_mask = smoothstep(cloud - 0.125, cloud + 0.125, edge);
	return mix(progress, soft_mask, 0.88);
}

vec2 plate_uv(vec2 uv, vec4 crop, float zoom) {
	return crop.xy + (uv - 0.5) * crop.zw / zoom;
}

vec3 plate_color(vec4 plate) {
	return mix(backdrop.rgb, plate.rgb * plate_tint.rgb, plate.a);
}

void fragment() {
	float blend = composition.x;
	float darkening = composition.y;
	vec3 shaded = warm_black.rgb;
	if (darkening < 1.0) {
		if (use_ink_mask && darkening > 0.0) {
			darkening = ink_coverage(UV, darkening);
		}
		vec3 scene = backdrop.rgb;
		if (blend < 1.0 && has_old_plate) {
			scene = plate_color(texture(old_plate, plate_uv(UV, old_crop, old_zoom)));
		}
		if (blend > 0.0) {
			vec3 arriving = backdrop.rgb;
			if (has_new_plate) {
				arriving = plate_color(texture(new_plate, plate_uv(UV, new_crop, composition.z)));
			}
			scene = mix(scene, arriving, blend);
		}
		shaded = mix(scene, warm_black.rgb, darkening);
	}
	COLOR = vec4(mix(shaded, flash_color.rgb, composition.w), 1.0);
}
