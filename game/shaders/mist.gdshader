shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Steam from the street and slow banks of mist. COLOR.a = strength, UV2.x = 1 for rising steam.
#include "street_light.gdshaderinc"
uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 wp;
varying float steam;

void vertex() {
	steam = UV2.x;
	if (steam > 0.5) { // cards turn to the eye round their own upright axis (UV2.y = half width)
		vec3 eye = INV_VIEW_MATRIX[3].xyz;
		vec2 f = normalize(eye.xz - VERTEX.xz);
		float s = (UV.x * 2.0 - 1.0) * UV2.y * (0.45 + UV.y * 0.9);
		VERTEX.xz += vec2(f.y, -f.x) * s;
		VERTEX.x += UV.y * UV.y * 0.9;
	}
	wp = VERTEX;
}

void fragment() {
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	vec2 e = UV * 2.0 - 1.0;
	float edge = max(1.0 - e.x * e.x, 0.0);
	float a;
	if (steam > 0.5) {
		float n = texture(albedo_arr, vec3(UV * vec2(0.5, 0.45) + vec2(wp.z * 0.1, -TIME * 0.13), 3.0), 2.0).g + texture(albedo_arr, vec3(UV * vec2(0.8, 0.5) + vec2(0.3, -TIME * 0.21), 2.0), 2.0).g;
		a = smoothstep(0.75, 1.55, n) * edge * edge * smoothstep(0.0, 0.08, UV.y) * (1.0 - UV.y) * (1.0 - UV.y);
	} else {
		float n = texture(albedo_arr, vec3(wp.xy * vec2(0.03, 0.06) + vec2(TIME * 0.006, wp.z), 3.0), 2.0).g;
		a = smoothstep(0.3, 0.8, n) * (1.0 - UV.y) * (1.0 - UV.y) * edge;
	}
	vec3 diff;
	vec3 spec;
	lamp_light(wp, vec3(0.0, 1.0, 0.0), vec3(0.0, 1.0, 0.0), 0.0, vec4(0.0), diff, spec);
	vec4 sp = spill_at(wp);
	float l = distance(eye, wp);
	vec3 c = haze_color(normalize(wp - eye)) * 1.2 + diff * 0.17 + spill_light(wp, vec3(0.0), sp) * 0.22;
	ALBEDO = show(c);
	ALPHA = a * COLOR.a * smoothstep(1.0, 5.0, l) * exp(-l * 0.008);
}
