shader_type spatial;
// Houses, bridge, poles beside his road into the city (make/opening/ride.py), many of a kind: each instance says how far
// along the road it stands and on which side. Drawn as Merrow Street is.
render_mode unshaded, cull_back;
#define OWN_LIGHT
#include "res://shaders/town.gdshaderinc"
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	lp = VERTEX + vec3(0.0, 0.0, INSTANCE_CUSTOM.x);
	ln = NORMAL;
	way = vec2(VERTEX.x * INSTANCE_CUSTOM.y, INSTANCE_CUSTOM.x + VERTEX.z * INSTANCE_CUSTOM.y);
	tone = COLOR.rgb;
	kind = floor(COLOR.a * 255.0 + 0.5);
	if (kind == 3.0 || kind == 7.0) { tone = fract(tone + INSTANCE_CUSTOM.x * vec3(0.0137, 0.0331, 0.0731)); tone.r = 0.35 + 0.6 * tone.r; }
}
void fragment() { ALBEDO = drawn(UV, UV2, CAMERA_POSITION_WORLD); }
