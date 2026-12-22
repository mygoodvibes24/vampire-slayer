shader_type spatial;
render_mode unshaded, cull_back;
// The wet road into the city (ride.gd). UV.x: metres to the left of its middle, UV.y: metres along it; COLOR.r: 1 where
// it has earth beside it, 0 on the bridge. Mirror and water as in ground.gdshader.
#include "street_light.gdshaderinc"
uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray normal_arr : filter_linear_mipmap, repeat_enable;
uniform sampler2D reflection : source_color, filter_linear, repeat_disable, hint_default_black;
uniform vec4 under[4]; // what stands on it: where, and how dark below it
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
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
	float lat = UV.x;
	float off = smoothstep(4.45, 4.75, abs(lat) + 0.0);
	vec2 uv = vec2(lat, UV.y);
	vec3 big = texture(albedo_arr, vec3(uv * 0.043 + 0.31, 3.0)).rgb;
	vec3 mid = texture(albedo_arr, vec3(uv * 0.121, 2.0)).rgb;
	off = clamp(off + (mid.g - 0.72) * 2.0 * off * (1.0 - off) * 4.0, 0.0, 1.0) * COLOR.r;
	vec3 alb = lin(texture(albedo_arr, vec3(uv / 3.0, 4.0)).rgb) * 0.85;
	vec2 nm = texture(normal_arr, vec3(uv / 3.0, 4.0)).xy * 2.0 - 1.0;
	vec3 earth = lin(texture(albedo_arr, vec3(uv / 2.3, 2.0)).rgb) * vec3(0.17, 0.155, 0.115) * (0.5 + big.g);
	vec2 en = texture(normal_arr, vec3(uv / 1.3, 0.0)).xy * 2.0 - 1.0;
	float low = big.g * 1.7 + (mid.g - 0.72) * 0.9;
	float rut = exp(-pow(abs(abs(lat) - 2.0) - 0.72, 2.0) * 9.0); // the wheels' tracks hold water
	float water = smoothstep(0.86, 1.10, low + rut * 0.16 + (1.0 - smoothstep(0.0, 0.7, abs(4.4 - abs(lat)))) * 0.28);
	// paint: double yellow, white edges
	float wear = smoothstep(0.30, 0.62, texture(albedo_arr, vec3(uv * 0.41, 3.0)).g + (mid.g - 0.7) * 0.6);
	float m = stripe(abs(lat), 0.13, 0.055);
	float e = stripe(abs(lat), 3.95, 0.055);
	vec3 paint = mix(vec3(0.50, 0.33, 0.05), vec3(0.55), step(m, e));
	alb = mix(alb, paint * (0.6 + 0.6 * alb.g / 0.05), max(m, e) * wear * 0.9);
	alb = mix(alb, earth, off);
	water *= 1.0 - 0.55 * off;
	nm = mix(nm, en * 2.2, off);
	alb *= mix(1.0, 0.45, water);
	vec3 n = normalize(vec3(nm.x * 0.35 * (1.0 - water * 0.93), 1.0, nm.y * 0.35 * (1.0 - water * 0.93)));
	vec3 diff;
	vec3 spec;
	float gloss = mix(mix(0.46, 0.2, off), 0.93, water);
	lamp_light(wp, n, v, gloss, vec4(0.0), diff, spec);
	float open = 1.0;
	for (int i = 0; i < 4; i++) {
		vec3 d = wp - under[i].xyz;
		open *= 1.0 - under[i].w * exp(-dot(d.xz, d.xz) * 3.0);
	}
	vec3 col = alb * (diff + ambient(vec3(0.0, 1.0, 0.0))) * open + min(spec * 0.020, vec3(3.0)) * open * (1.0 - 0.7 * off);
	float ndv = clamp(v.y, 0.0, 1.0);
	float fres = 0.05 + 0.95 * pow(1.0 - ndv, 4.0);
	vec2 suv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + nm * vec2(0.010, 0.022) * (1.0 - water * 0.85);
	float smear = mix(0.085, 0.006, water) * clamp(6.0 / dist, 0.25, 1.0);
	float jit = texture(albedo_arr, vec3(FRAGCOORD.xy / 97.0, 4.0)).g * 2.5;
	vec3 refl = vec3(0.0);
	for (int i = 0; i < 5; i++) {
		float o = (float(i) - 2.0 + (fract(jit * 7.0) - 0.5) * 1.6) * 0.5;
		refl += lin(texture(reflection, suv + vec2(o * smear * 0.10, o * smear)).rgb);
	}
	refl *= 0.2;
	refl *= 1.0 + 4.0 * max(refl.r, max(refl.g, refl.b));
	col += refl * fres * mix(0.55, 1.0, water) * (1.0 - 0.85 * off) * mix(1.0, open, 0.6);
	ALBEDO = show(with_haze(col, wp, eye));
}
