shader_type spatial;
render_mode unshaded, cull_disabled;
// Harrow Point without power, from across the river: black against its own fires. COLOR.r: how far back in the haze.
#include "street_light.gdshaderinc"
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 d = normalize(wp - INV_VIEW_MATRIX[3].xyz);
	ALBEDO = show(mix(vec3(0.0016, 0.0019, 0.0028), haze_color(d), COLOR.r + 0.14 * exp(-abs(wp.y) / 16.0)));
}
