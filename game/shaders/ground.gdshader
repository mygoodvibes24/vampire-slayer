shader_type spatial;
render_mode unshaded, cull_back;
// The wet street. UV.x: 0 road, 1 sidewalk. The reflection comes from a second small camera under the
// street (scripts/reflection.gd); on water it is sharp, on damp asphalt it smears downward.
#include "street_light.gdshaderinc"
uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray normal_arr : filter_linear_mipmap, repeat_enable;
uniform sampler2D reflection : source_color, filter_linear, repeat_disable, hint_default_black;
uniform float reflect_gain = 1.0;
uniform vec4 hero = vec4(0.0);
uniform vec4 folk[6];
varying vec3 wp;
varying float walk;

void vertex() {
	wp = VERTEX;
	walk = UV.x;
}

float stripe(float x, float at, float half_w) {
	float w = fwidth(x) + 0.004;
	return 1.0 - smoothstep(half_w - w, half_w + w, abs(x - at));
}

void fragment() {
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	vec3 toe = eye - wp;
	float dist = length(toe);
	vec3 v = toe / dist;
	bool side = walk > 0.5;
	bool cross_st = abs(wp.x) > 9.0 && !side;
	vec2 uv = wp.xz;
	float lay = side ? 3.0 : 4.0;
	vec3 alb = lin(texture(albedo_arr, vec3(uv / (side ? 3.4 : 3.0), lay)).rgb);
	vec3 big = texture(albedo_arr, vec3(uv * 0.043 + 0.31, 3.0)).rgb;
	vec3 mid = texture(albedo_arr, vec3(uv * 0.121, 2.0)).rgb;
	vec2 nm = texture(normal_arr, vec3(uv / (side ? 3.4 : 3.0), lay)).xy * 2.0 - 1.0;
	// where the water stands: low spots, the gutters
	float low = big.g * 1.7 + (mid.g - 0.72) * 0.9;
	float gutter = side ? 0.0 : (1.0 - smoothstep(0.0, 1.3, 9.0 - abs(wp.x))) * (cross_st ? 0.0 : 1.0);
	float water = smoothstep(0.80, 1.06, low + gutter * 0.42 - (side ? 0.20 : 0.0));
	if (side) {
		vec2 g = abs(fract(wp.xz / 1.333 + vec2(0.25, 0.0)) - 0.5) * 1.333; // slabs
		float j = min(0.6667 - g.x, 0.6667 - g.y);
		float w = fwidth(wp.x) + fwidth(wp.z);
		alb *= mix(0.45, 1.0, smoothstep(0.004, 0.014 + w, j));
		alb *= 0.55 * (0.8 + 0.4 * mid.g);
	} else {
		alb *= 0.85;
		// paint: double yellow, lane dashes, parking line, crosswalks, stop lines
		vec2 q = wp.xz;
		float zc = q.y + 14.0; // the cross street's middle
		vec3 paint = vec3(0.0);
		float m = 0.0;
		float wear = smoothstep(0.30, 0.62, texture(albedo_arr, vec3(uv * 0.41, 3.0)).g + (mid.g - 0.7) * 0.6);
		if (abs(zc) > 17.5 && !cross_st) {
			m = max(stripe(abs(q.x), 0.13, 0.055), 0.0);
			paint = vec3(0.50, 0.33, 0.05);
			float dash = step(fract(q.y / 9.0), 0.34);
			float white = max(stripe(abs(q.x), 3.3, 0.055) * dash, stripe(abs(q.x), 6.6, 0.05) * step(0.5, fract(q.y / 6.0 + 0.02) + 0.46));
			paint = mix(paint, vec3(0.52), step(m, white));
			m = max(m, white);
		}
		if (!cross_st) {
			float az = abs(zc);
			float cw = smoothstep(10.2, 10.3, az) * (1.0 - smoothstep(13.3, 13.4, az)); // ladder crosswalk
			cw *= step(0.5, fract(q.x / 1.2)) * step(abs(q.x), 8.6);
			float halt = stripe(az, 15.0, 0.2) * step(0.3, zc > 0.0 ? q.x : -q.x) * step(abs(q.x), 8.6);
			cw = max(cw, halt);
			paint = mix(paint, vec3(0.55), step(m, cw));
			m = max(m, cw);
		} else if (abs(q.x) > 17.5) {
			m = stripe(abs(zc), 0.13, 0.055);
			paint = vec3(0.50, 0.33, 0.05);
		}
		alb = mix(alb, paint * (0.6 + 0.6 * alb.g / 0.05), m * wear * 0.85);
	}
	alb *= mix(1.0, 0.45, water); // wet is dark
	vec3 n = normalize(vec3(nm.x * 0.35, 1.0, nm.y * 0.35) * vec3(1.0 - water * 0.93, 1.0, 1.0 - water * 0.93));
	// nearest person throws the shadow
	vec4 who = hero;
	float best = distance(hero.xz, wp.xz);
	float foot = 1.0 - 0.75 * exp(-best * best * 9.0);
	for (int i = 0; i < 6; i++) {
		float d = distance(folk[i].xz, wp.xz);
		if (d < best) {
			best = d;
			who = folk[i];
		}
		foot *= 1.0 - 0.75 * exp(-d * d * 7.0);
	}
	vec3 diff;
	vec3 spec;
	float gloss = mix(0.42, 0.95, water);
	lamp_light(wp, n, v, gloss, who, diff, spec);
	vec4 sp = spill_at(wp);
	float open = (1.0 - sp.a) * foot;
	vec3 col = alb * (diff * (1.0 - sp.a * 0.9) * foot + ambient(vec3(0.0, 1.0, 0.0)) * open + sp.rgb * 1.6 * foot);
	col += spec * 0.028 * open;
	// the mirror
	float ndv = clamp(v.y, 0.0, 1.0);
	float fres = 0.05 + 0.95 * pow(1.0 - ndv, 4.0);
	vec2 suv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y);
	suv += nm * vec2(0.010, 0.022) * (1.0 - water * 0.85);
	float smear = mix(0.085, 0.006, water) * clamp(6.0 / dist, 0.25, 1.0);
	float jit = texture(albedo_arr, vec3(FRAGCOORD.xy / 97.0, 4.0)).g * 2.5;
	vec3 refl = vec3(0.0);
	for (int i = 0; i < 5; i++) {
		float o = (float(i) - 2.0 + (fract(jit * 7.0) - 0.5) * 1.6) * 0.5;
		refl += lin(texture(reflection, suv + vec2(o * smear * 0.10, o * smear)).rgb);
	}
	refl *= 0.2;
	refl *= 1.0 + 4.0 * max(refl.r, max(refl.g, refl.b)); // lamps and neon are brighter than a picture can hold
	col += refl * fres * mix(0.55, 1.0, water) * (side ? 0.5 : 1.0) * reflect_gain * mix(1.0, open, 0.6);
	ALBEDO = show(with_haze(col, wp, eye));
}
