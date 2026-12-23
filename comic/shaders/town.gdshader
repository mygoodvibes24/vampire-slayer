shader_type spatial;
// Merrow Street (make/street): see town.gdshaderinc.
render_mode unshaded, cull_back;
#include "res://shaders/town.gdshaderinc"
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	tone = COLOR.rgb;
	kind = floor(COLOR.a * 255.0 + 0.5);
}
void fragment() { ALBEDO = drawn(UV, UV2, CAMERA_POSITION_WORLD); }
