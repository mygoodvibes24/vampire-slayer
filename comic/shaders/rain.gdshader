shader_type spatial;
// A few strokes of rain round whoever looks. Each is a thin card; they fall and begin again above.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
varying float a;
void vertex() {
	vec3 s = MODEL_MATRIX[3].xyz; // 0 to 1 each way
	vec3 box = vec3(14.0, 7.0, 14.0);
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 p = s * box;
	p.y -= TIME * (8.0 + 3.0 * s.x);
	p.x += TIME * 0.9;
	p = eye + mod(p - eye, box) - box * 0.5;
	vec3 fall = normalize(vec3(0.10, -1.0, 0.0));
	vec3 side = normalize(cross(fall, p - eye));
	float far = length(p - eye);
	vec3 v = p + fall * (VERTEX.y * 0.42) + side * VERTEX.x * 0.0022 * far;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(v, 1.0);
	a = smoothstep(1.6, 3.0, far) * step(0.02, p.y);
}
void fragment() { ALBEDO = vec3(0.42, 0.34, 0.35); ALPHA = 0.34 * a * smoothstep(0.0, 0.5, UV.y); }
