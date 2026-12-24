shader_type spatial;
// Smoke over the melting pot: a thin torn ribbon in three greys, warm below.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D paint : filter_linear_mipmap, repeat_enable;
uniform float thick = 1.0;
float edge(float at, float x) { float w = clamp(fwidth(x), 0.002, 0.3); return smoothstep(at - w, at + w, x); }
void vertex() {
	vec3 m = MODEL_MATRIX[3].xyz;
	vec3 s = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
	vec2 f = normalize((CAMERA_POSITION_WORLD - m).xz);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(m + vec3(f.y, 0.0, -f.x) * VERTEX.x * s.x + vec3(0.0, (VERTEX.y + 0.5) * s.y, 0.0), 1.0);
}
void fragment() {
	float y = 1.0 - UV.y, x = (UV.x - 0.5) * 2.0;
	x += (0.30 * sin(y * 6.0 - TIME * 1.1) + 0.16 * sin(y * 13.0 - TIME * 1.9)) * y;
	float n = texture(paint, vec2(x * 0.20, UV.y * 0.35 + TIME * 0.07)).r;
	float body = 0.62 + 0.5 * (n - 0.5) - abs(abs(x) - 0.16 * y) / (0.07 + 0.30 * y) * 0.42 - y * 0.42;
	ALBEDO = mix(mix(vec3(0.40, 0.36, 0.33), vec3(0.78, 0.71, 0.62), edge(0.48, body)), vec3(1.0, 0.50, 0.18), smoothstep(0.22, 0.0, y));
	ALPHA = (edge(0.22, body) * 0.18 + edge(0.42, body) * 0.24) * smoothstep(0.0, 0.05, y) * thick;
}
