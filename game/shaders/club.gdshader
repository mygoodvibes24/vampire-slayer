shader_type spatial;
render_mode unshaded, cull_back;
// Every solid thing in The Lantern. The light was worked out by tools/club/bake.py: two states of each room, mixed by
// club_state(). COLOR.rgb = tint (its square root), UV = place in the light map, UV2 = surface (tools/club/kit.py) and gloss.
// What shines shows env: the room all round, as seen from its middle, set back on to its walls.
#include "street_light.gdshaderinc"
uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray normal_arr : filter_linear_mipmap, repeat_enable;
uniform sampler2D light0 : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D light1 : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D env0 : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform sampler2D env1 : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform sampler2D papers : source_color, filter_linear_mipmap, repeat_disable; // (surface 17: a paper, and COLOR.rg its place in there; ride.gd)
uniform float two = 0.0;
uniform vec4 room = vec4(-1.0, 1.0, -1.0, 1.0); // x0, x1, z0, z1
uniform float high = 4.0;
uniform vec4 folk[8]; // who stands on the floor (xyz) and how dark under him
const float TILE[7] = float[7](1.72, 2.8, 4.2, 3.4, 3.0, 1.5, 2.0);
varying vec3 wp;
varying vec3 wn;
varying flat vec2 kind;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = mat3(MODEL_MATRIX) * NORMAL;
	kind = UV2;
}

vec3 all_round(vec3 p, vec3 r, float rough, vec2 w) {
	vec3 lo = vec3(room.x, 0.0, room.z);
	vec3 hi = vec3(room.y, high, room.w);
	vec3 a = (mix(lo, hi, step(0.0, r)) - clamp(p, lo, hi)) / (r + vec3(0.00001));
	float t = max(min(min(abs(a.x), abs(a.y)), abs(a.z)), 0.0);
	vec3 d = normalize(p + r * t - vec3((lo.x + hi.x) * 0.5, 1.5, (lo.z + hi.z) * 0.5));
	vec2 uv = vec2(atan(d.x, -d.z) * 0.15915494 + 0.5, acos(clamp(d.y, -1.0, 1.0)) * 0.31830989);
	vec3 c = textureLod(env0, uv, rough * 5.0).rgb;
	vec3 e = c * c * w.x;
	if (two > 0.5) {
		c = textureLod(env1, uv, rough * 5.0).rgb;
		e += c * c * w.y;
	}
	return e * 8.0;
}

void fragment() {
	vec3 n = normalize(wn);
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	vec3 v = normalize(eye - wp);
	int lay = int(kind.x + 0.5);
	float gloss = kind.y;
	vec3 t = abs(n.y) > 0.7 ? vec3(1.0, 0.0, 0.0) : normalize(cross(vec3(0.0, 1.0, 0.0), n));
	vec3 b = cross(n, t);
	vec2 uv = vec2(dot(wp, t), -dot(wp, b));
	vec3 alb = COLOR.rgb * COLOR.rgb;
	vec3 gn = n;
	float metal = 0.0;
	int pic = lay < 7 ? lay : (lay == 10 ? 5 : -1);
	if (pic >= 0) {
		vec3 tuv = vec3(uv / TILE[pic], float(pic));
		alb *= lin(texture(albedo_arr, tuv).rgb) * 1.6;
		vec2 nm = texture(normal_arr, tuv).xy * 2.0 - 1.0;
		n = normalize(n + (t * nm.x + b * -nm.y) * (lay == 10 ? 0.12 : 0.7));
		alb *= 0.62 + 0.95 * texture(albedo_arr, vec3(uv * 0.055, 3.0)).g;
	} else if (lay == 8) { // velvet: darker face on, lighter where it turns away
		float f = 1.0 - abs(dot(n, v));
		alb *= 0.55 + 1.5 * f * f;
		gloss *= 0.3;
	} else if (lay == 9) { // tiles, a hand wide, some of them older than others
		vec2 q = uv / 0.15;
		vec2 g = abs(fract(q) - 0.5);
		vec2 id = floor(q);
		float s = fract(sin(mod(id.x, 57.0) * 12.9 + mod(id.y, 61.0) * 4.1) * 43.7);
		float joint = smoothstep(0.455, 0.485, max(g.x, g.y));
		alb = mix(alb * (0.80 + 0.25 * s), alb * 0.28, joint);
		gloss *= 1.0 - 0.8 * joint;
		n = normalize(n + (t * (s - 0.5) + b * (fract(s * 7.3) - 0.5)) * 0.035);
		alb *= 0.55 + 0.9 * texture(albedo_arr, vec3(uv * 0.11, 3.0)).g;
	} else if (lay == 11) {
		metal = 1.0;
		alb *= 0.75 + 0.5 * texture(albedo_arr, vec3(uv * 0.6, 3.0)).g;
	} else if (lay == 12) { // buttoned leather
		vec2 q = uv * vec2(3.6, 3.6);
		q = vec2(q.x + q.y, q.x - q.y);
		vec2 g = fract(q) - 0.5;
		n = normalize(n + (t * (g.x + g.y) + b * (g.y - g.x)) * 0.55);
		alb *= 1.0 - 0.55 * smoothstep(0.40, 0.5, max(abs(g.x), abs(g.y)));
	} else if (lay == 13) { // figured paper
		vec2 q = uv * vec2(7.2, 4.8);
		q.x += 0.5 * mod(floor(q.y), 2.0);
		vec2 g = fract(q) * 2.0 - 1.0;
		float r = length(g * vec2(1.0, 0.8));
		float a = atan(g.x, g.y);
		float fig = smoothstep(0.06, -0.02, abs(r - 0.55 - 0.20 * cos(a * 5.0)) - 0.05) + smoothstep(0.03, -0.03, r - 0.20 - 0.07 * cos(a * 3.0));
		alb *= 0.62 + 1.0 * min(fig, 1.0);
		gloss += 0.25 * min(fig, 1.0);
		alb *= 0.45 + 1.1 * texture(albedo_arr, vec3(uv * 0.07, 3.0)).g;
	} else if (lay == 17) {
		alb = lin(texture(papers, COLOR.rg).rgb) * 0.85;
	} else if (lay == 16) { // black and white
		vec2 id = floor(uv / 0.32);
		alb *= mod(id.x + id.y, 2.0) < 0.5 ? 0.16 : 1.0;
		alb *= 0.45 + 1.1 * texture(albedo_arr, vec3(uv * 0.13, 3.0)).g;
	}
	vec2 w = club_state(wp + gn * 0.05);
	vec3 l0 = texture(light0, UV).rgb;
	vec3 light = l0 * l0 * w.x;
	if (two > 0.5) {
		vec3 l1 = texture(light1, UV).rgb;
		light += l1 * l1 * w.y;
	} else {
		light = l0 * l0 * w.x;
	}
	light *= 8.0 * 2.0;
	light *= clamp(1.0 + dot(n - gn, vec3(0.2, 0.9, 0.3)) * 1.1, 0.4, 1.7); // (the grain, lit from overhead)
	light += beams(wp, n) + 0.004;
	if (flash.w > 0.0) {
		vec3 l = flash.xyz - wp;
		light += vec3(1.0, 0.70, 0.40) * flash.w / (dot(l, l) + 0.1) * max(dot(n, normalize(l)), 0.0);
	}
	float dark = 1.0;
	if (gn.y > 0.7 && wp.y < 1.0) {
		for (int i = 0; i < 8; i++) {
			vec3 d = wp - folk[i].xyz;
			float r = dot(d.xz, d.xz);
			dark *= 1.0 - folk[i].w * smoothstep(0.5, 0.0, abs(d.y)) * (0.60 * exp(-r * 8.0) + 0.28 * exp(-r * 1.6));
		}
	}
	light *= dark;
	float nv = max(dot(n, v), 0.0);
	float fr = pow(1.0 - nv, 5.0);
	vec3 r = reflect(-v, n);
	vec3 col;
	if (lay == 14) { // glass, and looking glass: the room, and nobody in it
		vec3 e = all_round(wp, r, 0.12 + 0.35 * (1.0 - gloss), w);
		col = gloss > 0.97 && alb.r > 0.4 ? e * 0.85 * vec3(0.95, 1.0, 0.98) + 0.003 : alb * light * 1.2 + e * (0.10 + 0.7 * fr);
	} else if (metal > 0.5) {
		vec3 e = all_round(wp, r, 0.95 - gloss * 0.75, w);
		col = alb * (e * 1.5 * (0.7 + 0.6 * fr) + light * 0.45);
	} else {
		col = alb * light;
		float k = 0.035 * gloss + 0.55 * gloss * gloss * fr;
		if (k > 0.004) {
			col += all_round(wp, r, 1.0 - gloss * 0.85, w) * k * dark * 1.6;
		}
	}
	ALBEDO = show(with_haze(col, wp, eye));
}
