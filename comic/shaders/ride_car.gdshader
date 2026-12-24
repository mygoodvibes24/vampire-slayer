shader_type spatial;
// The cars on that road (as car.gdshader). COLOR of the instance is white; its own numbers: how far the wheels have
// turned, how solid it is (0: right beside whoever looks), brake lights, paint + how far along the road it is (in fractions).
render_mode unshaded, cull_back;
#define OWN_LIGHT
#include "res://shaders/town.gdshaderinc"
uniform vec3 axles = vec3(1.5, -1.38, 0.335);
uniform vec3 paints[8];
varying flat float brakes;
varying flat float there;
void vertex() {
	kind = floor(COLOR.a * 255.0 + 0.5);
	vec3 v = VERTEX, n = NORMAL;
	if (kind > 14.5 && kind < 16.5) {
		vec2 c = vec2(kind < 15.5 ? axles.x : axles.y, axles.z);
		float s = sin(INSTANCE_CUSTOM.x), o = cos(INSTANCE_CUSTOM.x);
		vec2 q = v.zy - c;
		v.zy = c + vec2(q.x * o + q.y * s, q.y * o - q.x * s);
		n.zy = vec2(n.z * o + n.y * s, n.y * o - n.z * s);
	}
	VERTEX = v;
	wp = (MODEL_MATRIX * vec4(v, 1.0)).xyz;
	wn = (MODEL_MATRIX * vec4(n, 0.0)).xyz;
	lp = v;
	ln = n;
	float p = floor(INSTANCE_CUSTOM.w);
	way = vec2(3.0, fract(INSTANCE_CUSTOM.w) * 2000.0);
	tone = kind > 13.5 && kind < 14.5 ? paints[int(p + 0.5)] : COLOR.rgb;
	brakes = INSTANCE_CUSTOM.z;
	there = INSTANCE_CUSTOM.y;
}
void fragment() {
	float near = length(wp - CAMERA_POSITION_WORLD) * mix(0.5, 1.0, there); // (what comes this near to whoever looks is hatched away)
	if (near < 3.4 && fract((FRAGCOORD.x + FRAGCOORD.y * 0.8) / max(VIEWPORT_SIZE.y / 72.0, 5.0)) > smoothstep(1.5, 3.4, near)) { discard; }
	vec3 c;
	if (kind > 16.5 && kind < 17.5) {
		c = vec3(1.0, 0.92, 0.74) * (0.25 + 0.75 * step(-0.5, brakes));
	} else if (kind > 17.5 && kind < 18.5) {
		c = vec3(0.42, 0.02, 0.015) + vec3(0.58, 0.10, 0.06) * max(brakes, 0.0);
	} else {
		c = drawn(UV, UV2, CAMERA_POSITION_WORLD);
		c = mix(vec3(dot(c, vec3(0.35, 0.45, 0.2))), c, 0.85) * (kind > 13.5 && kind < 14.5 ? 0.85 : 0.95);
	}
	ALBEDO = c;
}
