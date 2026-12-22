shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// The red of vampires' eyes in the dark, for all of them at once (eyes.gd): a card on each eye that never gets smaller
// than a few points on the screen, so that the pair is seen from across the street. INSTANCE_CUSTOM: which way the eye
// looks (xyz), how bright it burns (w).
varying float strength;

void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz;
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	vec3 to = eye - c;
	float l = max(length(to), 0.01);
	to /= l;
	float px = l * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y); // metres a point covers there
	float size = max(0.020, px * 4.0) * (0.75 + 0.25 * min(INSTANCE_CUSTOM.w, 2.0));
	vec3 p = c + to * min(0.035 + l * 0.004, l * 0.5) + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * size;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
	strength = INSTANCE_CUSTOM.w * smoothstep(-0.05, 0.45, dot(INSTANCE_CUSTOM.xyz, to)) * mix(0.35, 1.0, smoothstep(2.0, 9.0, l)) * smoothstep(75.0, 45.0, l);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float g = max(1.0 - r, 0.0);
	ALBEDO = (vec3(1.0, 0.020, 0.010) * g * g * 0.75 + vec3(1.0, 0.22, 0.08) * exp(-r * r * 22.0) * 0.9) * strength;
}
