shader_type spatial;
render_mode unshaded, cull_back;
// The motorcycle's lamps: a glass that burns, brightest in its middle, with the bowl's rings in it.
#include "street_light.gdshaderinc"
uniform vec3 col = vec3(1.0, 0.88, 0.66);
uniform float power = 0.0;
varying vec3 wp;
varying vec3 at;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	at = VERTEX;
}

void fragment() {
	vec3 v = normalize(INV_VIEW_MATRIX[3].xyz - wp);
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float face = clamp(dot(n, v), 0.0, 1.0);
	float ribs = 0.80 + 0.20 * sin(at.x * 420.0);
	vec3 off = haze_color(reflect(-v, n)) * (0.4 + 2.0 * pow(1.0 - face, 4.0)) + ambient(n) * 0.10;
	ALBEDO = show(off * ribs + col * power * (0.35 + 0.65 * face * face) * ribs);
}
