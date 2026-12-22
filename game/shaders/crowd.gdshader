shader_type spatial;
render_mode unshaded, cull_back;
// The dancers of The Lantern, many at once (crowd.gd): two poses swung between on the beat, and one to stand in when the
// music has stopped. INSTANCE_CUSTOM: moment of their own, how much they dance, which colours, how dark they are kept.
#include "street_light.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D orm_tex : filter_linear_mipmap, repeat_disable;
uniform float still_breath = 0.004;
varying vec3 light;
varying vec3 wp;
varying flat vec4 mine;

void vertex() {
	mine = INSTANCE_CUSTOM;
	float b = club_main.w * 0.5 + mine.x;
	float s = 0.5 - 0.5 * cos(b * 6.2831853);
	s = mix(s, smoothstep(0.1, 0.9, s), 0.6);
	vec3 p = mix(VERTEX, CUSTOM0.xyz, s);
	p.y -= 0.045 * abs(sin(b * 6.2831853)) * smoothstep(0.3, 1.0, p.y);
	p.x += 0.05 * sin(b * 3.1415927 + mine.x * 9.0) * smoothstep(0.2, 1.4, p.y);
	vec3 q = CUSTOM1.xyz;
	q.z += still_breath * sin(TIME * 1.3 + mine.x * 20.0) * smoothstep(0.9, 1.4, q.y);
	VERTEX = mix(q, p, mine.y);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	vec3 mean = club_mean(wp) * 1.7;
	vec3 v = normalize(INV_VIEW_MATRIX[3].xyz - wp);
	float e = 1.0 - max(dot(n, v), 0.0);
	light = (mean * max(1.0 + 1.25 * dot(club_way(wp), n), 0.05) + beams(wp, n) + mean * e * e * e * 2.4) * mix(0.55, 1.0, smoothstep(0.0, 0.8, VERTEX.y)) * mine.w;
}

void fragment() {
	vec3 alb = lin(texture(albedo_tex, UV).rgb);
	float part = texture(orm_tex, UV).b;
	vec4 is = 1.0 - smoothstep(vec4(0.035), vec4(0.06), abs(vec4(part) - vec4(0.25, 0.5, 0.75, 0.875)));
	int k = int(mine.z + 0.5);
	vec3 c1 = k == 1 ? vec3(5.0, 1.1, 1.3) : (k == 2 ? vec3(1.7, 1.9, 4.5) : (k == 3 ? vec3(4.0, 3.4, 2.6) : vec3(1.0)));
	vec3 c2 = k == 1 ? vec3(0.3, 1.0, 1.0) : (k == 2 ? vec3(3.0, 9.0, 9.0) : (k == 3 ? vec3(1.0, 0.5, 3.0) : vec3(1.0)));
	vec3 hr = k == 1 ? vec3(20.0, 18.0, 14.0) : (k == 2 ? vec3(6.0, 2.0, 1.4) : vec3(1.0));
	alb *= mix(vec3(1.0), vec3(0.88, 0.90, 0.96), is.x) * mix(vec3(1.0), c1, is.y) * mix(vec3(1.0), c2, is.z) * mix(vec3(1.0), hr, is.w);
	vec3 col = min(alb, vec3(0.8)) * light;
	ALBEDO = show(with_haze(col, wp, INV_VIEW_MATRIX[3].xyz));
}
