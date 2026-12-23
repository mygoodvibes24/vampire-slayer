shader_type spatial;
// The haze round a light, in two flat rings as one would draw it. One card for each, turned to whoever looks.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
varying vec3 tint;
void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 to = normalize(CAMERA_POSITION_WORLD - at);
	at += to * 0.35;
	float far = length(CAMERA_POSITION_WORLD - at);
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(at, 1.0) + vec4(VERTEX.xy * s, 0.0, 0.0));
	tint = COLOR.rgb * smoothstep(170.0, 60.0, far) * smoothstep(1.0, 3.0, far);
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float w = fwidth(r) * 1.5;
	float a = 0.045 * (1.0 - smoothstep(0.96 - w, 0.96 + w, r)) + 0.085 * (1.0 - smoothstep(0.55 - w, 0.55 + w, r)) + 0.55 * exp(-r * r * 26.0);
	ALBEDO = tint * a * (1.0 - r * 0.35);
}
