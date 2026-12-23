shader_type spatial;
// line.gdshader for a body that burns: the line goes where the body goes.
render_mode unshaded, cull_front, shadows_disabled;
#include "burning.gdshaderinc"
uniform float width = 0.0028;
varying vec3 wp;
varying float front;
void vertex() {
	float d = clamp((PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).w, 0.6, 9.0);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	front = UV2.y;
	VERTEX += normalize(NORMAL) * width * d * 0.55 * COLOR.g;
}
void fragment() {
	if (sieve(FRAGCOORD.xy) < veil) { discard; }
	if (burn > 0.001 && still(wp, grain(UV * mix(34.0, 5.0, step(0.5, front)))) < 0.0) { discard; }
	ALBEDO = vec3(0.006, 0.004, 0.006);
}
