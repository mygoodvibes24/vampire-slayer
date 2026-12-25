// A vampire in ink: the light of ink.gdshader, with a second picture for the front of his face (UV2.y = 1), another
// colour for coat, lining, waistcoat and hair (`wear` says which is where), eyes that need no light, and cuts that glow.
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D face_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D wear : filter_linear_mipmap; // r coat, g lapels and lining, b waistcoat and trousers, 1 - a hair
uniform vec4 coat : source_color = vec4(0.0); // a = how much of it
uniform vec4 lining : source_color = vec4(0.0);
uniform vec4 vest : source_color = vec4(0.0);
uniform vec4 hair : source_color = vec4(0.0);
uniform vec4 middles = vec4(0.0095, 0.026, 0.0060, 0.020); // how light each of the four is in the picture itself
uniform vec3 skin : source_color = vec3(1.0);
uniform vec3 key_dir = vec3(-0.72, 0.46, 0.52);
uniform vec3 red_dir = vec3(-0.95, 0.15, -0.35);
uniform vec3 blue_dir = vec3(0.95, 0.25, -0.30);
uniform vec3 red : source_color = vec3(0.86, 0.07, 0.06);
uniform vec3 blue : source_color = vec3(0.42, 0.60, 0.80);
uniform float gain = 1.25;
uniform float strokes = 62.0;
uniform float eyes = 1.0;
uniform float lids = 0.0; // 1: his eyes are shut
uniform vec4 lid_at = vec4(0.307, 0.691, 0.306, 0.10); // where they are on the picture of his face: x of each, y, how much their outer ends rise
uniform vec2 lid_size = vec2(0.086, 0.046);
uniform float smile = 0.0; // the ends of her mouth go up, one more than the other
uniform float woke = 0.0; // his eyes have just opened: they burn as in the dark, never smaller than a stroke of the pen
uniform float night = 0.0; // the lamps are out (cold.gd): black but for his edge and his eyes
uniform float cloak = 0.0; // in the dark, but her coat shows, flat and dark, and her face (vesper_fight.gd)
uniform float sear = 0.0; // the silver burns her: warm light round the last cut
uniform vec4 wound0 = vec4(0.0); // place in the world, w = how fresh
uniform vec4 wound1 = vec4(0.0);
uniform vec3 wound_dir0 = vec3(0.0);
uniform vec3 wound_dir1 = vec3(0.0);
varying vec3 wn;
varying vec3 wp;
varying vec3 mark;
varying float along;
varying float front;
varying float bare; // (Vesper's: below a half her hair is white here, her cloth bare skin)
void vertex() {
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	mark = COLOR.rgb;
	bare = COLOR.a;
	along = UV2.x * strokes;
	front = UV2.y;
}
float edge(float at, float x) { float w = clamp(fwidth(x), 0.004, 0.25); return smoothstep(at - w, at + w, x); }
// (the cloth's own drawing stays: how light it is against the middle of its kind)
// (from a softer copy of the picture: what is near black there would be a rash of specks in a light colour)
float pale_not(float b) { return edge(0.5, b); }
vec3 dyed(vec3 pic, float soft, vec4 to, float middle, float much) {
	return mix(pic, to.rgb * min(sqrt((soft + 0.35 * middle) / (1.35 * middle)), 1.5), to.a * much);
}
void cut(inout vec3 c, vec4 w, vec3 dir) {
	if (w.w <= 0.0) { return; }
	vec3 d = wp - w.xyz;
	float a = dot(d, dir);
	float open = (1.0 - a * a / 0.026) * w.w; // a slit, narrow at both ends
	float off = length(d - dir * a);
	c = mix(c, vec3(0.012, 0.003, 0.004), step(off, 0.034 * open));
	c = mix(c, vec3(0.85, 0.03, 0.02), step(off, 0.022 * open));
	c = mix(c, vec3(1.0, 0.62, 0.30), step(off, 0.009 * open));
}
void fragment() {
#ifdef BURNING
	if (sieve(FRAGCOORD.xy) < veil) { discard; }
	float n0 = grain(UV * mix(34.0, 5.0, step(0.5, front)));
	float left = still(wp, n0);
	if (burn > 0.001 && left < 0.0) { discard; }
#endif
	vec3 n = normalize(wn);
	vec3 v = normalize(CAMERA_POSITION_WORLD - wp);
	vec3 pic = texture(tex, UV).rgb;
	vec4 is = texture(wear, UV);
	float soft = dot(mix(pic, texture(tex, UV, 2.0).rgb, 0.75), vec3(0.333));
	pic = dyed(pic, soft, coat, middles.x, is.r);
	pic = dyed(pic, soft, lining, middles.y, is.g);
	pic = dyed(pic, soft, vest, middles.z, is.b);
	float strands = dot(texture(tex, UV).rgb, vec3(0.333)) / middles.w; // (hair keeps every line)
	pic = mix(pic, hair.rgb * clamp(sqrt(strands), 0.16, 1.6), hair.a * (1.0 - is.a));
	pic *= mix(skin, vec3(1.0), clamp(is.r + is.g + is.b + 1.0 - is.a, 0.0, 1.0));
	float pale = 1.0 - edge(0.5, bare);
	pic = mix(pic, mix(vec3(0.70, 0.71, 0.76) * clamp(sqrt(strands), 0.45, 1.25), vec3(0.72, 0.70, 0.72) * skin, step(0.5, is.a)), pale);
	vec2 on_face = UV;
	if (smile > 0.0 && front > 0.5) {
		vec2 a = (UV - vec2(0.385, 0.822)) / vec2(0.070, 0.050);
		vec2 b = (UV - vec2(0.617, 0.822)) / vec2(0.070, 0.050);
		float l = exp(-dot(a, a));
		float r = exp(-dot(b, b));
		on_face += smile * vec2(0.012 * (l - r), 0.016 * l + 0.030 * r);
	}
	vec3 face = texture(face_tex, on_face).rgb;
	float burns = front * smoothstep(0.18, 0.40, face.r - max(face.g, face.b) * 1.1); // (only his eyes are so red)
	if (lids > 0.0 && front > 0.5) {
		float side = UV.x < 0.5 ? -1.0 : 1.0;
		vec2 q = (UV - vec2(side < 0.0 ? lid_at.x : lid_at.y, lid_at.z)) / lid_size;
		q.y += q.x * side * lid_at.w * lid_size.x / lid_size.y;
		float open = 1.12 - q.x * q.x;
		if (open > 0.0 && abs(q.y) < open) {
			float low = mix(-open, 0.62 * open, lids); // the lid's own edge, with its lashes
			vec3 lid = vec3(0.40, 0.39, 0.41) * mix(0.55, 1.05, smoothstep(-open, 0.5 * open, q.y));
			float shut = max(step(q.y, low), step(0.98, lids));
			face = mix(face, lid, shut);
			face = mix(face, vec3(0.012), (1.0 - smoothstep(0.10, 0.16, abs(q.y - low))) * step(0.02, lids));
			burns *= 1.0 - shut;
		}
	}
	pic = mix(pic, face * mix(skin, vec3(1.0), burns), step(0.5, front));
	float k = dot(n, normalize((INV_VIEW_MATRIX * vec4(key_dir, 0.0)).xyz)) - (1.0 - smoothstep(0.15, 0.6, mark.b)) * 0.45;
	float lit = edge(0.12, k);
	float bright = edge(0.62, k);
	float w = fwidth(along);
	float s = abs(fract(along) - 0.5) * 2.0;
	float band = smoothstep(-0.16, 0.30, k);
	float drawn = smoothstep(1.0 - band - 1.4 * w, 1.0 - band + 1.4 * w, s);
	float cloth = smoothstep(0.70, 0.80, mark.g);
	float stroke = mix(1.0, mix(step(0.5, band), mix(drawn, band, smoothstep(0.30, 0.55, w)), cloth), step(k, 0.30) * step(-0.16, k));
	float light = max(lit * stroke, 0.42 * stroke * edge(-0.16, k) * (1.0 - lit));
	vec3 c = pic * gain * mix(vec3(0.24, 0.13, 0.15), mix(vec3(0.80, 0.70, 0.68), vec3(1.15, 1.05, 1.0), bright), light);
	float rim = 1.0 - max(dot(n, v), 0.0);
	// (a narrow edge, never a patch: only this near the outline, which a broad side half turned away is not; nor where a
	// limb lies close by. How near: what is left of the turn to the outline, by how fast it turns here)
	float off = 0.5 * (1.0 - rim) / max(fwidth(rim), 1e-5) * -VERTEX.z * 2.0 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	float thick = night * (1.0 - 0.95 * cloak);
	float may = rim * mark.r * smoothstep(0.42, 0.62, mark.b) * smoothstep(0.034 + 0.040 * thick, 0.024 + 0.030 * thick, off);
	float r1 = edge(0.66 - 0.20 * night, may * min(smoothstep(0.05, 0.55, dot(n, normalize(red_dir))) * 1.25, 1.06));
	float r2 = edge(0.69 - 0.20 * night, may * min(smoothstep(0.05, 0.55, dot(n, normalize(blue_dir))) * 1.25, 1.06));
	float ink = smoothstep(0.004, 0.05, dot(pic, vec3(0.33)));
	vec3 whole = c;
	c *= 1.0 - 0.985 * night;
	if (cloak > 0.0) { // her coat in one dark red with black folds, her skin pale
		float cloth_ = clamp(is.r + is.g, 0.0, 1.0) * pale_not(bare);
		vec3 flat_ = mix(pic * gain * vec3(0.44, 0.36, 0.36) * mix(0.16, 1.0, edge(0.17, light)), pic * gain * mix(0.62, 1.0, edge(0.3, light)), max(step(0.5, front), 1.0 - pale_not(bare)));
		c = mix(c, flat_, cloak * night * max(cloth_, max(step(0.5, front), 1.0 - pale_not(bare))));
	}
	c = mix(c, red * (0.22 + 1.2 * sqrt(pic)), r1 * max(ink, night));
	c = mix(c, blue * (0.18 + 1.1 * sqrt(pic)), r2 * max(ink, night) * 0.9);
	c = mix(c, face * 1.7 * eyes, burns);
	if (night + woke > 0.0 && front > 0.5) { // in the dark they are what one sees of him: never smaller than a stroke of the pen
		vec2 e = (UV - vec2(UV.x < 0.5 ? lid_at.x : lid_at.y, lid_at.z)) / lid_size;
		vec2 one = vec2(length(vec2(dFdx(e.x), dFdy(e.x))), length(vec2(dFdx(e.y), dFdy(e.y)))); // a pixel of the picture
		vec2 big = max(vec2(0.66, 0.60), 2.1 * VIEWPORT_SIZE.y / 390.0 * one); // (four pixels wide on a phone's picture, never less)
		float d = length(e / big);
		float on = (1.0 - lids) * max(night, woke) * eyes;
		c = mix(c, vec3(0.95, 0.05, 0.02), (1.0 - smoothstep(0.85, 1.05, d)) * on);
		c = mix(c, vec3(1.0, 0.62, 0.30), (1.0 - smoothstep(0.30, 0.50, d)) * on);
	}
	if (sear > 0.0) { c += vec3(0.80, 0.26, 0.05) * sear * step(0.001, wound0.w) * (0.55 * (1.0 - edge(0.26, distance(wp, wound0.xyz))) + 0.6 * (1.0 - edge(0.13, distance(wp, wound0.xyz)))); }
	cut(c, wound0, wound_dir0);
	cut(c, wound1, wound_dir1);
#ifdef BURNING
	if (burn > 0.001) { // in flat bands, as it would be drawn: black ahead of the fire, cracks, red, orange, yellow
		c = mix(c, vec3(0.012, 0.007, 0.007), step(left, 0.24 + 0.1 * n0));
		c = mix(c, vec3(0.75, 0.05, 0.02), step(left, 0.20) * step(abs(n0 - 0.5), 0.045));
		c = mix(c, vec3(0.80, 0.04, 0.02), step(left, 0.085));
		c = mix(c, vec3(1.0, 0.33, 0.04), step(left, 0.052));
		c = mix(c, vec3(1.0, 0.82, 0.42), step(left, 0.020));
	}
#endif
	ALBEDO = c;
}
