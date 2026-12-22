shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// The headlamp's light in the wet night air.
uniform float power = 1.0;
varying float soft;
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	float f = abs(dot(n, normalize(eye - wp)));
	soft = f * f * smoothstep(0.5, 2.5, distance(eye, wp));
}

void fragment() {
	float l = UV.y;
	float swirl = 0.75 + 0.25 * sin(wp.x * 1.9 + TIME * 3.0) * sin(wp.z * 1.3 - TIME * 2.0 + wp.y * 2.5);
	float a = soft * (1.0 - l) * (1.0 - l) * smoothstep(0.0, 0.02, l) * swirl * smoothstep(0.0, 0.35, wp.y);
	ALBEDO = vec3(1.0, 0.86, 0.62) * power * a * 0.20;
}
