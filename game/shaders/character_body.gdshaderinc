// People, lit by the same street light as the walls behind them, plus a rim from the glowing haze.
#include "street_light.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D orm_tex : filter_linear_mipmap, repeat_disable, hint_default_white;
uniform vec4 tint = vec4(1.0);
uniform float gloss = 0.35; // rain-damp cloth or leather
uniform float has_orm = 1.0;
uniform float rim = 1.0;
uniform float lift = 0.0; // the hero is easier to see than the street would have him: more light from all round, and an edge
uniform float metal = 0.0; // a blade: its light is what it mirrors (below 0: the orm map says where)
#ifdef PARTS
// a vampire's orm map says in blue what each place is, so that a crowd can wear other colours:
// 0.25 skin, 0.5 first cloth, 0.75 second cloth, 0.875 hair, 1 the eyes; 0 is left alone
uniform vec4 skin_tint = vec4(1.0);
uniform vec4 cloth1_tint = vec4(1.0);
uniform vec4 cloth2_tint = vec4(1.0);
uniform vec4 hair_tint = vec4(1.0);
uniform vec3 eye_tint = vec3(1.0); // (the living: not red)
uniform float eyes = 1.0; // how brightly they burn
#endif
#ifdef WOUNDS
uniform vec4 wound0 = vec4(0.0); // place in the world, w = how hot
uniform vec4 wound1 = vec4(0.0);
uniform vec3 wound_dir0 = vec3(0.0, 1.0, 0.0); // the way the cut runs
uniform vec3 wound_dir1 = vec3(0.0, 1.0, 0.0);

vec3 wound_light(vec3 p, vec4 w, vec3 dir) {
	if (w.w <= 0.0) {
		return vec3(0.0);
	}
	vec3 d = p - w.xyz;
	d -= dir * clamp(dot(d, dir), -0.17, 0.17);
	float r = length(d);
	float line = exp(-r * r * 900.0);
	float glow = exp(-r * r * 95.0);
	float hot = w.w * w.w;
	return (vec3(1.0, 0.96, 0.90) * line * 5.0 + vec3(1.0, 0.34, 0.07) * glow * 0.9) * hot + vec3(0.8, 0.10, 0.02) * line * w.w;
}
#endif
#ifdef BURNING
uniform vec3 burn_from = vec3(0.0);
uniform float burn = 0.0; // 0 whole .. 1.15 gone
uniform float veil = 0.0; // share of him left out, because he stands between the camera and the hero

#endif
#if defined(BURNING) || defined(GORE)
float grain(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	vec4 h;
	for (int k = 0; k < 4; k++) {
		vec3 q = fract(vec3(i.x + float(k & 1), i.y + float(k >> 1), i.x + float(k & 1)) * vec3(0.1031, 0.1030, 0.0973));
		q += dot(q, q.yzx + 33.33);
		h[k] = fract((q.x + q.y) * q.z);
	}
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}
#endif
#ifdef GORE
uniform float gore = 0.0; // how much of their blood is on him (rage.gd), 0..1
uniform float gore_size = 1.0; // finer on small things
uniform float veins = 0.0; // his face and hands in the rage
uniform float eyes_hot = 0.0;
#endif
uniform float wind = 0.0; // on the motorcycle: how far the wind shakes the back and the hem of his jacket, metres
varying vec3 wp;
#ifdef GORE
varying float floor_at; // where his boots are
#endif

void vertex() {
	if (wind > 0.0) {
		float cloth = smoothstep(0.86, 0.98, VERTEX.y) * (1.0 - smoothstep(1.22, 1.42, VERTEX.y)) * (1.0 - smoothstep(-0.12, 0.04, VERTEX.z));
		VERTEX += NORMAL * wind * cloth * (sin(VERTEX.y * 34.0 - TIME * 31.0) + 0.7 * sin(VERTEX.x * 29.0 + VERTEX.y * 19.0 - TIME * 43.0) + 0.5);
	}
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
#ifdef GORE
	floor_at = MODEL_MATRIX[3].y;
#endif
}

void fragment() {
#ifdef BURNING
	ivec2 cell = ivec2(FRAGCOORD.xy) & ivec2(3);
	int c2 = cell.x ^ cell.y;
	float sieve = (float(((c2 & 1) << 3) | ((cell.y & 1) << 2) | (c2 & 2) | ((cell.y & 2) >> 1)) + 0.5) / 16.0;
	if (sieve < veil) {
		discard;
	}
	float n0 = grain(UV * 34.0) * 0.65 + grain(UV * 95.0) * 0.35;
	float when = n0 * 0.35 + clamp(distance(wp, burn_from) * 0.85, 0.0, 1.0) * 0.65; // from the wound outwards
	float left = when - burn;
	if (burn > 0.001 && left < 0.0) {
		discard;
	}
#endif
#ifdef HAIR
	// thinner where the skin turns away, and never a clean cut: the edge of the hair stays soft
	float turned = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	ivec2 hc = ivec2(FRAGCOORD.xy) & ivec2(1);
	float speck = (float((hc.x ^ hc.y) * 2 + hc.y) - 1.5) * 0.11;
	if (texture(albedo_tex, UV).a < 0.40 + 0.34 * turned * turned + speck) {
		discard;
	}
#endif
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	vec3 v = normalize(eye - wp);
	vec2 nm = texture(normal_tex, UV).xy * 2.0 - 1.0;
	vec3 vn = normalize(TANGENT * nm.x + BINORMAL * nm.y + NORMAL * sqrt(max(1.0 - dot(nm, nm), 0.05)));
	if (!FRONT_FACING) {
		vn = -vn;
	}
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(vn, 0.0)).xyz);
	vec3 alb = lin(texture(albedo_tex, UV).rgb) * tint.rgb;
#ifdef PARTS
	alb *= mix(vec3(1.0), eye_tint, smoothstep(0.94, 0.98, texture(orm_tex, UV).b));
#endif
	vec3 orm = texture(orm_tex, UV).rgb;
#ifdef GORE
	float wet = 0.0;
	if (gore > 0.0) { // thrown on: drops first, then more of them, thickest above
		float g1 = grain(UV * 74.0 * gore_size);
		float g2 = grain(UV * 210.0 * gore_size + 7.0);
		float much = gore * mix(0.55, 1.0, smoothstep(0.35, 1.25, wp.y - floor_at));
		wet = smoothstep(0.0, 0.05, g1 * 0.52 + g2 * 0.48 - mix(0.86, 0.60, much));
		alb = mix(alb, vec3(0.066, 0.0030, 0.0028), wet * 0.92);
	}
	if (veins > 0.0) {
		float w = abs(grain(UV * 21.0 + grain(UV * 9.0) * 1.6) - 0.5);
		alb *= 1.0 - veins * 0.62 * (1.0 - smoothstep(0.012, 0.050, w)) * vec3(0.80, 1.0, 0.92);
	}
#endif
#ifdef PARTS
	vec4 is = 1.0 - smoothstep(vec4(0.035), vec4(0.06), abs(orm.bbbb - vec4(0.25, 0.5, 0.75, 0.875)));
	alb *= mix(vec3(1.0), skin_tint.rgb, is.x) * mix(vec3(1.0), cloth1_tint.rgb, is.y) * mix(vec3(1.0), cloth2_tint.rgb, is.z) * mix(vec3(1.0), hair_tint.rgb, is.w);
#endif
	float ao = mix(1.0, orm.r, has_orm);
	float g = clamp(mix(gloss, 1.0 - orm.g, has_orm * 0.6) + 0.10, 0.05, 0.62);
#ifdef GORE
	g = mix(g, 0.62, wet * 0.8);
#endif
	vec3 diff;
	vec3 spec;
	float low = smoothstep(-0.1, 0.9, wp.y);
	vec4 sp;
	vec3 light;
	bool club = in_club(wp);
	vec3 mean = vec3(0.0);
	if (club) {
		mean = club_mean(wp) * 1.9;
		vec3 way = club_way(wp);
		float much = min(length(way), 1.0);
		vec3 l = normalize(way + vec3(0.0, 0.05, 0.0));
		diff = mean * max(1.0 + dot(way, n) * 1.25, 0.06) + beams(wp, n);
		float shin = exp2(3.0 + g * 6.5);
		spec = mean * much * pow(max(dot(n, normalize(l + v)), 0.0001), shin) * (shin + 8.0) * 0.10;
		if (flash.w > 0.0) {
			vec3 to = flash.xyz - wp;
			diff += vec3(1.0, 0.70, 0.40) * flash.w / (dot(to, to) + 0.1) * (max(dot(n, normalize(to)), 0.0) * 0.9 + 0.1);
		}
		sp = vec4(mean, 1.0);
		light = diff * (1.0 + 0.55 * lift) + mean * 0.12 + 0.012 + 0.020 * lift;
	} else {
		lamp_light(wp, n, v, g, vec4(0.0), diff, spec);
		sp = spill_at(wp);
		light = diff + ambient(n) * (1.25 + 1.3 * lift) + spill_light(wp, n, sp);
	}
#ifdef PARTS
	// marble: skin takes more of a little light, cool, and never more than so much of a lamp's
	vec3 cool = light * vec3(1.62, 1.80, 2.05) + vec3(0.010, 0.013, 0.018);
	light = mix(light, cool / (1.0 + dot(cool, vec3(0.3, 0.5, 0.2)) * 1.05), is.x);
#endif
	vec3 col = alb * light * ao * mix(0.55, 1.0, low);
	float nv = dot(n, v);
	float f = nv > 0.0 ? pow(1.0 - min(nv, 1.0), 4.0) : 0.0; // folds that face away get no rim
	col += spec * (0.035 + 0.05 * g) * ao;
	col += ((club ? mean * 0.55 : haze_color(reflect(-v, n)) * 1.5) + sp.rgb * 0.10) * (0.05 + f * 0.7) * (0.35 + g) * ao * rim;
	if (lift > 0.0) { // the lit haze behind and above him catches his outline, strongest from above
		float e = 1.0 - clamp(nv, 0.0, 1.0);
		col += (club ? mean * 0.30 + 0.012 : haze_color(vec3(0.0, 0.10, 1.0)) * 0.5 + LAMP_COL * 0.035) * lift * (e * e * (0.45 + 0.55 * n.y) * 1.0 + 0.010) * mix(0.4, 1.0, ao) * step(0.0, nv);
	}
	float mt = metal < 0.0 ? orm.b : metal;
#ifdef GORE
	mt *= 1.0 - wet * 0.85;
#endif
	if (mt > 0.0) {
		vec3 r = reflect(-v, n);
		float edge = 0.55 + 0.45 * f;
		// silver shows what it faces: the glowing haze above, the dark wet street below
		vec3 sheen = club ? mean * mix(0.5, 2.2, smoothstep(-0.35, 0.75, r.y)) + 0.02 : haze_color(r) * mix(0.9, 8.0, smoothstep(-0.35, 0.55, r.y)) + sp.rgb * 0.45 + ambient(r) * 1.2 + LAMP_COL * 0.35 * smoothstep(0.35, 0.95, r.y);
		col = mix(col, (alb * 0.75 + 0.10) * (sheen + diff * 0.10 + spec * 0.55) * edge * mix(0.7, 1.0, ao), mt);
	}
#ifdef GORE
	if (eyes_hot > 0.0) { // (where the picture has the iris)
		float ir = length(UV - vec2(0.4378, 0.1033));
		col += vec3(1.6, 0.10, 0.02) * eyes_hot * (1.0 - smoothstep(0.022, 0.034, ir)) * smoothstep(0.006, 0.014, ir);
	}
#endif
#ifdef PARTS
	col += alb * vec3(3.4, 2.4, 2.4) * eyes * smoothstep(0.94, 0.98, orm.b);
#endif
#ifdef WOUNDS
	col += wound_light(wp, wound0, wound_dir0) + wound_light(wp, wound1, wound_dir1);
#endif
#ifdef BURNING
	float soon = burn > 0.001 ? 1.0 - smoothstep(0.0, 0.22, left) : 0.0;
	float ahead = burn > 0.001 ? 1.0 - smoothstep(0.0, 0.34, left) : 0.0;
	col = mix(col, vec3(0.012, 0.010, 0.009), max(soon * 0.95, ahead * 0.6)); // charred ahead of the fire
	// and the fire runs under the black skin before it breaks: glowing cracks, thickest where it will go next
	float crack = 1.0 - smoothstep(0.0, 0.035 + 0.05 * soon, abs(n0 - 0.5));
	col += vec3(1.9, 0.30, 0.045) * crack * ahead * ahead;
	float ember = burn > 0.001 ? 1.0 - smoothstep(0.0, 0.05, left) : 0.0;
	col += vec3(3.2, 0.85, 0.16) * ember * ember;
#endif
#ifdef GORE
	ALBEDO = show_blood(with_haze(col, wp, eye), wet * 0.9);
#else
	ALBEDO = show(with_haze(col, wp, eye));
#endif
}
