shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// Her two eyes, drawn over the small ones of her face so that they are found on a phone: slits with a glow round them.
uniform float open = 0.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0, 0, 0), vec4(0, length(MODEL_MATRIX[1].xyz), 0, 0), vec4(0, 0, 1, 0), vec4(0, 0, 0, 1));
}

void fragment() {
	vec2 q = (UV - 0.5) * vec2(2.0, 1.0);
	q.x = abs(q.x) - 0.50;
	q.y += q.x * 0.30; // (they slant toward the nose)
	float slit = length(q * vec2(1.0, 2.6 / max(open, 0.05)));
	vec3 o = vec3(1.0, 0.10, 0.05) * step(slit, 0.26) + vec3(0.0, 0.55, 0.25) * step(slit, 0.12);
	o += vec3(0.30, 0.0, 0.0) * step(slit, 0.33);
	ALBEDO = o * step(0.02, open);
}
