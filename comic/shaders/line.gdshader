shader_type spatial;
// The ink line round him: the shape again, blown up along its normals and seen from inside, as wide on the screen near
// as far. The gear's edges are hard, so its rounded normals come with its colour (build/gear.py) and the line stays shut.
render_mode unshaded, cull_front, shadows_disabled;
uniform float width = 0.0028;
uniform float body = 1.0;
uniform float flat_ = 0.0; // a plain shape: its colour says nothing of the line
void vertex() {
	float d = clamp((PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).w, 0.6, 9.0);
	vec3 n = mix(COLOR.rgb * 2.0 - 1.0, NORMAL, body);
	VERTEX += normalize(n) * width * d * 0.55 * mix(mix(0.8, COLOR.g, body), 1.0, flat_);
}
void fragment() { ALBEDO = vec3(0.006, 0.004, 0.006); }
