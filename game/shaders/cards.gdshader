shader_type spatial;
render_mode unshaded, cull_disabled;
// Cut-out cards: leaves (UV2.x = 1), railings, chain link.
#include "street_light.gdshaderinc"
uniform sampler2D cards : source_color, filter_linear_mipmap, repeat_disable;
varying vec3 wp;
varying vec3 wn;

void vertex() {
	float sway = sin(TIME * 0.9 + VERTEX.x * 0.7 + VERTEX.z * 0.5) * 0.035 * UV2.x;
	VERTEX += vec3(sway, sway * 0.4, -sway);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = mat3(MODEL_MATRIX) * NORMAL;
}

void fragment() {
	vec4 t = texture(cards, UV);
	if (t.a < 0.42) {
		discard;
	}
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	vec3 v = normalize(eye - wp);
	vec3 n = normalize(wn);
	vec3 diff;
	vec3 spec;
	vec3 back;
	lamp_light(wp, n, v, 0.5, vec4(0.0), diff, spec);
	lamp_light(wp, -n, v, 0.5, vec4(0.0), back, back);
	diff = mix(max(diff, back), diff + back * 0.8, UV2.x);
	vec4 sp = spill_at(wp);
	vec3 col = lin(t.rgb) * COLOR.rgb * (diff + ambient(n) + spill_light(wp, n, sp)) + spec * 0.02;
	ALBEDO = show(with_haze(col, wp, eye));
}
