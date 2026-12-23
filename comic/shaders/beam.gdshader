shader_type spatial;
// The light that falls from a lamp through the wet air: a pale cone, hardly there, ending in strokes.
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;
varying vec3 wp;
varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = NORMAL; }
void fragment() {
	vec3 v = normalize(CAMERA_POSITION_WORLD - wp);
	float side = abs(dot(normalize(wn * vec3(1.0, 0.0, 1.0)), normalize(v * vec3(1.0, 0.0, 1.0))));
	float far = length(CAMERA_POSITION_WORLD - wp);
	float a = smoothstep(0.05, 0.75, side) * mix(0.10, 1.0, smoothstep(1.0, 9.0, wp.y)) * smoothstep(1.2, 4.0, far) * smoothstep(120.0, 40.0, far);
	ALBEDO = vec3(0.100, 0.086, 0.076) * a;
}
