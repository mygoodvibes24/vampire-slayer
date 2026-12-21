shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Low cloud over the city, lit from below: never plain black.
#include "street_light.gdshaderinc"
uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 dir;

void vertex() {
	dir = VERTEX;
	VERTEX += INV_VIEW_MATRIX[3].xyz;
}

void fragment() {
	vec3 d = normalize(dir);
	vec3 c = haze_color(d);
	vec2 uv = d.xz / (max(d.y, 0.0) + 0.16);
	float n = texture(albedo_arr, vec3(uv * 0.11 + TIME * 0.0009, 2.0), 1.0).g * 0.6 + texture(albedo_arr, vec3(uv * 0.27 - TIME * 0.0006, 3.0), 1.0).g;
	c *= mix(1.0, 0.45 + 1.15 * n, smoothstep(0.03, 0.3, d.y));
	ALBEDO = show(c);
}
