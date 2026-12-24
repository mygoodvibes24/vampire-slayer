shader_type spatial;
// The dusty light under the lamp in his cellar: a cone that fades downward, and is gone where one stands in it.
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;
uniform float on = 1.0;
varying vec3 n;
varying vec3 v;
varying float low;
void vertex() {
	n = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v = CAMERA_POSITION_WORLD - w;
	low = UV.y;
}
void fragment() {
	float side = abs(dot(normalize(n * vec3(1.0, 0.0, 1.0)), normalize(v * vec3(1.0, 0.0, 1.0))));
	float fall = clamp(1.0 - fract(low * 2.0), 0.0, 1.0);
	ALBEDO = vec3(0.26, 0.195, 0.115) * smoothstep(0.10, 0.85, side) * fall * fall * on;
}
