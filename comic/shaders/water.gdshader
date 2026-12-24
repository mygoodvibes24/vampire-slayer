shader_type spatial;
// The river far below the bridge: black, torn by the red moon.
render_mode unshaded, cull_disabled;
#include "res://shaders/street.gdshaderinc"
varying vec3 p;
void vertex() { p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 v = normalize(p - CAMERA_POSITION_WORLD);
	float az = dot(normalize(v.xz), normalize(MOON.xz));
	float n = texture(paint, p.xz * vec2(0.012, 0.045) + vec2(0.0, TIME * 0.012)).r * 0.6 + texture(paint, p.xz * vec2(0.05, 0.16) - vec2(TIME * 0.02, 0.0)).g * 0.4;
	vec3 c = mix(vec3(0.040, 0.026, 0.034), vec3(0.085, 0.040, 0.048), edge(0.52, n));
	c = mix(c, vec3(0.62, 0.115, 0.105), edge(0.63 - 0.30 * smoothstep(0.93, 0.998, az), n) * smoothstep(0.80, 0.97, az));
	ALBEDO = night(c, vec3(p.x, 1.0, p.z), CAMERA_POSITION_WORLD);
}
