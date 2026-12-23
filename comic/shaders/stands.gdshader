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
	if (between(who, CAMERA_POSITION_WORLD, FRAGCOORD.xy)) { discard; }
	ALBEDO = drawn(UV, UV2, CAMERA_POSITION_WORLD);
}
