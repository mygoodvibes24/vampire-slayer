shader_type spatial;
render_mode unshaded, cull_back;
// People, lit by the same street light as the walls behind them, plus a rim from the glowing haze.
#include "street_light.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D orm_tex : filter_linear_mipmap, repeat_disable, hint_default_white;
uniform vec4 tint = vec4(1.0);
uniform float gloss = 0.35; // rain-damp cloth or leather
uniform float has_orm = 1.0;
uniform float rim = 1.0;
uniform float eyes = 0.0;
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	vec3 v = normalize(eye - wp);
	vec2 nm = texture(normal_tex, UV).xy * 2.0 - 1.0;
	vec3 vn = normalize(TANGENT * nm.x + BINORMAL * nm.y + NORMAL * sqrt(max(1.0 - dot(nm, nm), 0.05)));
	if (!FRONT_FACING) {
		vn = -vn;
	}
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(vn, 0.0)).xyz);
	vec3 alb = lin(texture(albedo_tex, UV).rgb) * tint.rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	float ao = mix(1.0, orm.r, has_orm);
	float g = clamp(mix(gloss, 1.0 - orm.g, has_orm * 0.6) + 0.10, 0.05, 0.62);
	vec3 diff;
	vec3 spec;
	lamp_light(wp, n, v, g, vec4(0.0), diff, spec);
	vec4 sp = spill_at(wp);
	float low = smoothstep(-0.1, 0.9, wp.y);
	vec3 light = diff + ambient(n) * 1.25 + spill_light(wp, n, sp);
	vec3 col = alb * light * ao * mix(0.55, 1.0, low);
	float nv = dot(n, v);
	float f = nv > 0.0 ? pow(1.0 - min(nv, 1.0), 4.0) : 0.0; // folds that face away get no rim
	col += spec * (0.035 + 0.05 * g) * ao;
	col += (haze_color(reflect(-v, n)) * 1.5 + sp.rgb * 0.10) * (0.05 + f * 0.7) * (0.35 + g) * ao * rim;
	ALBEDO = show(with_haze(col, wp, eye));
}
