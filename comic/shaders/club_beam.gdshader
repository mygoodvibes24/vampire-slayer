shader_type spatial;
// A beam from the trusses of The Lantern: a cone of cold or red light in the haze, brightest at its lamp.
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;
uniform float dim = 1.0;
varying vec3 wn;
varying vec3 wp;
varying float down;
varying flat vec3 tint;
void vertex() {
	down = -VERTEX.y; // 0 at the lamp, 1 at its end
	tint = COLOR.rgb;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 v = CAMERA_POSITION_WORLD - wp;
	float far = length(v);
	float side = abs(dot(normalize(wn), v / far));
	float a = smoothstep(0.02, 0.55, side) * mix(1.0, 0.16, smoothstep(0.0, 0.95, down)) * smoothstep(1.0, 0.85, down) * smoothstep(1.5, 4.5, far);
	ALBEDO = tint * a * (0.45 + 0.55 * dim);
}
