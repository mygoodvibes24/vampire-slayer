shader_type spatial;
render_mode unshaded, cull_back;
// Parked cars (one MultiMesh per model). COLOR.rgb = paint. The ORM map's red channel marks paint.
#include "street_light.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D orm_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 wp;
varying vec3 paint;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	paint = COLOR.rgb;
}

void fragment() {
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	vec3 v = normalize(eye - wp);
	vec2 nm = texture(normal_tex, UV).xy * 2.0 - 1.0;
	vec3 vn = normalize(TANGENT * nm.x + BINORMAL * nm.y + NORMAL * sqrt(max(1.0 - dot(nm, nm), 0.05)));
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(vn, 0.0)).xyz);
	vec3 a = lin(texture(albedo_tex, UV).rgb);
	vec3 orm = texture(orm_tex, UV).rgb;
	float lum = dot(a, vec3(0.3, 0.59, 0.11));
	vec3 alb = mix(a, paint * clamp(lum / 0.18, 0.2, 1.5), orm.r);
	alb *= mix(0.45, 1.0, smoothstep(0.15, 0.8, wp.y)); // road dirt
	float g = clamp(mix(1.0 - orm.g, 0.72, orm.r), 0.1, 0.92);
	vec3 diff;
	vec3 spec;
	lamp_light(wp, n, v, g, vec4(0.0), diff, spec);
	vec4 sp = spill_at(wp);
	vec3 r = reflect(-v, n);
	float f = 0.06 + 0.94 * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 5.0);
	float beads = 0.75 + 0.5 * texture(albedo_arr, vec3(wp.xz * 0.9 + wp.y, 4.0)).g * 3.0;
	vec3 col = alb * (diff + ambient(n) + spill_light(wp, n, sp)) * mix(0.35, 1.0, smoothstep(0.1, 0.6, wp.y));
	col += (haze_color(vec3(r.x, abs(r.y), r.z)) * 2.6 + sp.rgb * 0.25 * max(-r.y + 0.4, 0.0)) * max(f, orm.b * 0.5) * g;
	col *= under_him(wp, n);
	col += spec * (0.05 + 0.3 * orm.b) * beads;
	ALBEDO = show(with_haze(col, wp, eye));
}
