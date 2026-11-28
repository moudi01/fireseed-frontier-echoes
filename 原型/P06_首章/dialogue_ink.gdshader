shader_type canvas_item;
render_mode unshaded;

uniform vec4 ink_top : source_color;
uniform vec4 ink_bottom : source_color;
uniform float line_height = 32.0;
uniform float line_spacing = 0.0;
varying float label_y;

void vertex() {
	label_y = VERTEX.y;
}

void fragment() {
	float line_y = mod(max(label_y, 0.0), line_height + line_spacing) / line_height;
	vec3 ink = mix(ink_top.rgb, ink_bottom.rgb, smoothstep(0.14, 0.90, line_y));
	COLOR.rgb *= ink;
}
