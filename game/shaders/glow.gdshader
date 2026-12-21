shader_type spatial;
render_mode unshaded, cull_back;
// Lit pictures: windows, shop interiors, signs, lenses. COLOR = tint * strength (up to 8 via alpha).
#include "street_light.gdshaderinc"
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
varying vec3 wp;

void vertex() {
	wp = VERTEX;
}

void fragment() {
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	vec3 c = lin(texture(atlas, UV).rgb) * COLOR.rgb * COLOR.a * 8.0;
	vec3 d = wp - eye;
	float l = length(d);
	// light carries through haze further than a dark wall does
	ALBEDO = show(mix(c, haze_color(d / l), haze_amount(l, wp.y) * 0.8));
}
