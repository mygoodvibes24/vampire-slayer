shader_type spatial;
// What stands about in Merrow Street: as the houses (town.gdshader), but where it comes between the camera and Dominic
// it is not drawn, and round that only in strokes.
render_mode unshaded, cull_back;
#include "res://shaders/town.gdshaderinc"
uniform vec3 who = vec3(0.0, -99.0, 0.0);
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	tone = COLOR.rgb;
	kind = floor(COLOR.a * 255.0 + 0.5);
}
void fragment() {
	vec3 to = who - CAMERA_POSITION_WORLD, at = wp - CAMERA_POSITION_WORLD;
	float t = dot(at, to) / dot(to, to);
	float beside = length(at - to * t);
	float left = max(smoothstep(0.60, 1.00, beside), smoothstep(0.70, 0.90, t)) * smoothstep(0.5, 1.3, length(at));
	if (fract((FRAGCOORD.x + FRAGCOORD.y) / 9.0) >= left * 1.02) { discard; }
	ALBEDO = drawn(UV, UV2, CAMERA_POSITION_WORLD);
}
