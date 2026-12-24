shader_type spatial;
// Speed, as it is drawn: thin strokes of rain and light that rush past whoever looks, along his way.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float gone = 0.0; // metres ridden
uniform float fast = 0.0; // 0..1, and more when something carries him along
uniform vec3 ahead = vec3(0.0, 0.0, 1.0);
varying float a;
void vertex() {
	vec3 s = MODEL_MATRIX[3].xyz; // 0 to 1 each way
	vec3 side = vec3(ahead.z, 0.0, -ahead.x);
	float turn = s.x * 6.2831853;
	float out_ = mix(1.5, 5.5, s.y * s.y);
	float z = mod(s.z * 34.0 - gone * 1.25, 34.0) - 3.0;
	vec3 p = CAMERA_POSITION_WORLD + side * cos(turn) * out_ * 1.4 + vec3(0.0, sin(turn) * out_ * 0.8, 0.0) + ahead * z;
	vec3 along = normalize(ahead + vec3(0.0, 0.05, 0.0));
	vec3 wide = normalize(cross(along, p - CAMERA_POSITION_WORLD));
	float far = length(p - CAMERA_POSITION_WORLD);
	vec3 v = p + along * VERTEX.y * mix(0.3, 2.8, fast) + wide * VERTEX.x * 0.0030 * far;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(v, 1.0);
	a = smoothstep(0.25, 0.9, fast) * smoothstep(-3.0, 1.0, z) * smoothstep(31.0, 18.0, z) * step(0.03, p.y) * (1.0 + 1.6 * max(fast - 1.0, 0.0));
}
void fragment() { ALBEDO = vec3(0.72, 0.60, 0.58); ALPHA = 0.42 * a * smoothstep(0.0, 0.4, UV.y) * smoothstep(1.0, 0.6, UV.y); }
