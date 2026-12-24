shader_type spatial;
// The dark under Dominic's motorcycle on Merrow Street, which goes with it (bike.gd): the street's own light knows
// nothing of it, for it is not always there.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D paint : filter_linear_mipmap, repeat_enable;
varying vec3 p;
void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 o = (UV - 0.5) * 2.0;
	float far = length(o) + (texture(paint, p.xz * 0.33).r - 0.5) * 0.30;
	ALBEDO = vec3(0.010, 0.005, 0.008);
	ALPHA = 0.88 * (1.0 - smoothstep(0.62, 0.86, far));
}
