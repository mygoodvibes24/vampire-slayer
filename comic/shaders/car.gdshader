shader_type spatial;
// A car that drives, one of many of its kind (scripts/traffic.gd). Its colour is its paint; its own numbers: how far the
// wheels have turned, how deep its nose dips, brake lights, which paint. The haze takes it at both ends of the street.
render_mode unshaded, cull_back;
#include "res://shaders/town.gdshaderinc"
uniform vec3 axles = vec3(1.5, -1.38, 0.335); // front, rear, height
uniform vec3 paints[8];
uniform vec3 who = vec3(0.0, -99.0, 0.0);
varying flat float brakes;
varying flat float gone;
void vertex() {
	kind = floor(COLOR.a * 255.0 + 0.5);
	vec3 v = VERTEX, n = NORMAL;
	if (kind > 14.5 && kind < 16.5) {
		vec2 c = vec2(kind < 15.5 ? axles.x : axles.y, axles.z);
		float s = sin(INSTANCE_CUSTOM.x), o = cos(INSTANCE_CUSTOM.x);
		vec2 q = v.zy - c;
		v.zy = c + vec2(q.x * o + q.y * s, q.y * o - q.x * s);
		n.zy = vec2(n.z * o + n.y * s, n.y * o - n.z * s);
	} else {
		v.y -= INSTANCE_CUSTOM.y * v.z;
	}
	VERTEX = v;
	wp = (MODEL_MATRIX * vec4(v, 1.0)).xyz;
	wn = (MODEL_MATRIX * vec4(n, 0.0)).xyz;
	tone = kind > 13.5 && kind < 14.5 ? paints[int(INSTANCE_CUSTOM.w + 0.5)] : COLOR.rgb;
	brakes = INSTANCE_CUSTOM.z;
	gone = smoothstep(92.0, 122.0, abs(MODEL_MATRIX[3].z + 14.0));
}
void fragment() {
	if (between(who, CAMERA_POSITION_WORLD, FRAGCOORD.xy)) { discard; }
	vec3 c;
	if (kind > 16.5 && kind < 17.5) {
		c = vec3(1.0, 0.92, 0.74);
	} else if (kind > 17.5 && kind < 18.5) {
		c = vec3(0.42, 0.02, 0.015) + vec3(0.58, 0.10, 0.06) * brakes;
	} else {
		c = drawn(UV, UV2, CAMERA_POSITION_WORLD);
		c = mix(vec3(dot(c, vec3(0.35, 0.45, 0.2))), c, 0.78) * (kind > 13.5 && kind < 14.5 ? 0.66 : 0.9); // (they come right under the lamps)
	}
	ALBEDO = mix(c, night(c, CAMERA_POSITION_WORLD + normalize(wp - CAMERA_POSITION_WORLD) * 400.0, CAMERA_POSITION_WORLD), gone);
}
