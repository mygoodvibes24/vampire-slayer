shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// A lamp's light in the smoke over the dance floor: a cone, faint at its rim and brightest near the lamp.
uniform vec3 col = vec3(1.0);
uniform float power = 1.0;
varying float soft;
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	vec3 v = normalize(INV_VIEW_MATRIX[3].xyz - wp);
	float f = abs(dot(n, v));
	soft = f * f * smoothstep(0.6, 3.0, distance(INV_VIEW_MATRIX[3].xyz, wp));
}

void fragment() {
	float along = UV.y;
	float swirl = 0.75 + 0.25 * sin(wp.x * 2.3 + TIME * 0.4) * sin(wp.z * 1.9 - TIME * 0.3 + wp.y * 1.5);
	float a = soft * (1.0 - along) * (0.35 + 0.65 * (1.0 - along)) * swirl * smoothstep(0.0, 0.5, wp.y);
	ALBEDO = col * power * a * 0.34;
}
