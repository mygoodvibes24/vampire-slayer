shader_type spatial;
render_mode unshaded, cull_back;
// Lit pictures: windows, shop interiors, signs, lenses. COLOR = tint * strength (up to 8 via alpha).
#include "street_light.gdshaderinc"
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
varying vec3 wp;
varying float on;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	on = 1.0;
	if (abs(abs(wp.x) - LAMP_X) < 0.5 && abs(wp.y - LAMP_Y) < 0.6) { // a street lamp's globe
		on = 0.02 + 0.98 * lamp_on(round(wp.z / LAMP_GAP) * LAMP_GAP);
	} else if (wp.y > 4.5 && UV.y > 0.436 && UV.y < 0.564) { // a window upstairs: a candle at the most
		on = 1.0 - 0.93 * lamps.w;
	}
}

void fragment() {
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	vec3 c = lin(texture(atlas, UV).rgb) * COLOR.rgb * COLOR.a * 8.0 * on;
	vec3 d = wp - eye;
	float l = length(d);
	// light carries through haze further than a dark wall does
	ALBEDO = show(mix(c, haze_color(d / l), haze_amount(l, wp.y) * 0.8));
}
