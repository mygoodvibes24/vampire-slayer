shader_type spatial;
render_mode unshaded, cull_back;
// The high-rises behind the roofs. UV in windows (3.2 x 3.6 m each), COLOR = body tint, a = how lit.
#include "street_light.gdshaderinc"
uniform sampler2D windows : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	vec3 d = wp - eye;
	float l = length(d);
	vec3 w = lin(texture(windows, UV / vec2(32.0, 64.0)).rgb);
	vec2 g = abs(fract(UV) - 0.5);
	float pier = smoothstep(0.36, 0.44, max(g.x, g.y));
	vec3 body = COLOR.rgb * mix(0.012, 0.030, pier);
	float a = haze_amount(l, wp.y);
	vec3 col = mix(body, haze_color(d / l), a);
	ALBEDO = show(col + w * COLOR.a * (1.0 - a * 0.80) * 1.5 * (1.0 - 0.97 * lamps.w));
}
