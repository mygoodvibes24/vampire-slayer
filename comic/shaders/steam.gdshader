shader_type spatial;
// Steam from the drains: a painter's three greys, rising and torn.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://shaders/street.gdshaderinc"
varying float seed;
varying vec3 at;
void vertex() {
	vec3 m = MODEL_MATRIX[3].xyz;
	vec3 to = CAMERA_POSITION_WORLD - m;
	vec2 f = normalize(to.xz);
	vec3 v = vec3(f.y, 0.0, -f.x) * VERTEX.x * 3.0 + vec3(0.0, VERTEX.y * 4.4, 0.0);
	at = m + v;
	seed = m.x * 0.7 + m.z * 0.13;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
	COLOR.a = smoothstep(1.4, 4.0, length(to));
}
void fragment() {
	float y = 1.0 - UV.y, x = (UV.x - 0.5) * 2.0;
	x += 0.22 * sin(y * 5.0 - TIME * 0.9 + seed) * y;
	float n = texture(paint, vec2(x * 0.16 + seed, UV.y * 0.30 + TIME * 0.055)).r * 0.6 + texture(paint, vec2(x * 0.33 - seed, UV.y * 0.55 + TIME * 0.10)).r * 0.4;
	float body = n + 0.42 - abs(x) / (0.22 + 0.62 * y) * 0.62 - y * 0.62;
	float a = edge(0.36, body) * 0.20 + edge(0.52, body) * 0.24 + edge(0.70, body) * 0.18;
	ALBEDO = night(mix(vec3(0.24, 0.16, 0.175), vec3(0.42, 0.32, 0.33), edge(0.60, body)), at, CAMERA_POSITION_WORLD);
	ALPHA = a * COLOR.a * smoothstep(0.0, 0.06, y);
}
