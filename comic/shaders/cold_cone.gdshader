shader_type spatial;
// The hard light under a lamp of the cold room, in its cold air.
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;
#include "res://shaders/cold.gdshaderinc"
varying vec3 wn;
varying vec3 wp;
varying float down;
varying flat float on;
void vertex() {
	down = -VERTEX.y / 2.72;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	on = lamps[INSTANCE_ID % 3] * (1.0 - night);
}
void fragment() {
	vec3 v = CAMERA_POSITION_WORLD - wp;
	float far = length(v);
	float side = abs(dot(normalize(wn * vec3(1.0, 0.0, 1.0)), normalize(v * vec3(1.0, 0.0, 1.0))));
	ALBEDO = vec3(0.115, 0.150, 0.180) * smoothstep(0.06, 0.60, side) * smoothstep(1.0, 0.0, down) * smoothstep(1.2, 3.5, far) * on;
}
