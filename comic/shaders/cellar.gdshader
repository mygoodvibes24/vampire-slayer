shader_type spatial;
// The cellar in ink (make/cellar/cellar.py): black brick with a few stones drawn, red where a candle reaches, grey dressed stone,
// and behind the gate grey-white. Every wall is seen from inside only: a camera that has to stand behind one looks through it.
render_mode unshaded, cull_back;
#include "res://shaders/cellar.gdshaderinc"
uniform sampler2D paint : filter_linear_mipmap, repeat_enable; // r washes, g dry brush, b spatter
uniform vec4 away = vec4(0.0); // how far each of the four pillars is not drawn: it stands between the lens and him (cellar.gd)
uniform vec3 him = vec3(0.0, -99.0, 0.0); // where he stands: what else hangs between the lens and him is cut away
varying vec3 wn;
varying vec3 p;
varying flat float kind;
varying flat float which;
varying vec3 tone;
varying float tall; // of a candle: 0 its foot, 1 its wick
void vertex() {
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - at;
	kind = floor(COLOR.a * 255.0 + 0.5);
	which = float(INSTANCE_ID % 5);
	tone = COLOR.rgb;
	tall = VERTEX.y / (VERTEX.x < -0.09 ? 0.20 : (VERTEX.x > 0.09 ? 0.27 : 0.36));
	if (kind == 46.0) { // the flames lean and tremble
		float t = TIME * 7.0 + which * 2.1 + floor(VERTEX.x * 8.0 + 0.5);
		float up = clamp((VERTEX.y - (VERTEX.x < -0.09 ? 0.215 : (VERTEX.x > 0.09 ? 0.285 : 0.375))) / 0.13, 0.0, 1.0);
		VERTEX.x += (sin(t) + 0.5 * sin(t * 2.3)) * 0.006 * up;
		if (lean > 0.0) {
			vec3 to = vec3(1.5, 1.4, 14.0) - (p - vec3(0.0));
			vec3 l = normalize(transpose(mat3(MODEL_MATRIX)) * vec3(to.x, 0.0, to.z));
			VERTEX += l * lean * 0.085 * up * up * (1.0 + 0.25 * sin(t * 1.7)) / 1.25;
			VERTEX.y -= lean * 0.030 * up;
		}
	}
}
float hatch(float along, float t) {
	float w = fwidth(along);
	float s = abs(fract(along) - 0.5) * 2.0;
	return mix(smoothstep(1.0 - t - 1.4 * w, 1.0 - t + 1.4 * w, s), t, smoothstep(0.28, 0.6, w));
}
void fragment() {
	int k = int(kind + 0.5);
	if (k == 45 || k == 46) { // the candles do not stand huge before the lens
		ivec2 q = ivec2(FRAGCOORD.xy) & ivec2(3);
		float grid = (float((q.x * 5 + q.y * 9 + (q.x ^ q.y) * 3) & 15) + 0.5) / 16.0;
		if (grid > smoothstep(1.20, 1.70, distance(CAMERA_POSITION_WORLD, p + at))) { discard; }
	}
	vec3 n = normalize(wn);
	float burns = candles[int(which + 0.5)];
	if (k == 46) {
		if (burns < 0.05) { discard; }
		ALBEDO = mix(vec3(1.0, 0.42, 0.10), vec3(1.0, 0.93, 0.66), smoothstep(0.35, 0.8, dot(n, normalize(CAMERA_POSITION_WORLD - p - at)))) * min(0.6 + 0.4 * burns, 1.0);
	} else {
	bool pillar = k == 58 || k == 59;
	vec3 an = abs(n);
	vec2 u = an.x > 0.6 ? p.zy : (an.z > 0.6 ? p.xy : p.xz);
	vec3 hand = texture(paint, u * 0.31 + n.xz * 0.37).rgb;
	vec3 big = texture(paint, u * 0.071 + n.zx * 0.21).rgb;
	if (pillar) {
		float g = p.z < 6.5 ? (p.x > 0.0 ? away.x : away.y) : (p.x > 0.0 ? away.z : away.w);
		if (p.y > 0.17 && g > 0.0 && hand.r * 0.6 + hand.g * 0.4 < g * 1.02) { discard; }
	} else if (him.y > -9.0 && p.y > 0.7 && p.z < 12.9 && (p.z > 0.05 || p.z < him.z - 0.4) && abs(p.x) < 6.4) {
		vec2 eye = CAMERA_POSITION_WORLD.xz - at.xz, d = him.xz - eye, q = p.xz - eye;
		float far = length(d), along = dot(q, d) / max(far, 0.01);
		float high = mix(CAMERA_POSITION_WORLD.y, 1.4, clamp(along / max(far, 0.01), 0.0, 1.0));
		if (along > -0.5 && along < far - 0.45 && abs(q.x * d.y - q.y * d.x) / max(far, 0.01) < 0.95 && abs(p.y - high) < 1.1) { discard; }
	}
	vec3 c = tone;
	float line = 0.0;
	bool own = false;
	if (k == 43) { // the cage of the lift: nothing between its wires
		vec2 q = vec2(u.x + u.y, u.x - u.y) * 7.0;
		vec2 w = fwidth(q), f = abs(fract(q) - 0.5);
		if (min(f.x - w.x * 0.6, f.y - w.y * 0.6) > 0.07) { discard; }
	}
	bool vault = k >= 48 && k < 56;
	if (k == 40 || k == 58 || vault || k == 56) { // courses of brick: here and there a stretch of them drawn, a few whole stones, the rest black
		vec2 size = k == 56 ? vec2(0.62, 0.31) : vec2(0.46, 0.19);
		if (vault) { u = vec2(p.z, atan(p.x * 0.35, max(p.y - 2.2, 0.1)) * 3.4); }
		vec2 b = u / size;
		b.x += 0.5 * step(0.5, fract(b.y * 0.5)) + 0.13 * (hand.r - 0.5);
		vec2 f = fract(b), w = fwidth(b), id = floor(b);
		float seen = 1.0 - smoothstep(0.14, 0.45, max(w.x, w.y));
		float one = h2(id + 7.0);
		c *= 1.0 - (0.34 * one - 0.10 - 0.55 * step(0.93, one)) * seen;
		c *= 0.80 + 0.36 * edge(0.52, big.g * 0.4 + hand.r * 0.6);
		vec2 j = 1.0 - smoothstep(vec2(0.045, 0.09), vec2(0.045, 0.09) + 1.4 * w, min(f, 1.0 - f));
		line = max(j.x, j.y) * seen * max(step(0.56, big.r + 0.22 * (hand.g - 0.5)), step(0.86, one)) * 0.92;
	} else if (k == 41 || k == 59 || k == 57) {
		c *= 0.82 + 0.30 * edge(0.50, hand.r * 0.7 + big.g * 0.3);
		c = mix(c, c * 0.45, edge(0.72, hand.b));
	} else if (k == 42 || k == 44 || k == 62) {
		float g = texture(paint, u * vec2(1.7, 0.12)).g;
		c *= 0.80 + 0.35 * edge(0.52, g);
	}
	float wash = (hand.r - 0.5) * 0.13 + (big.r - 0.5) * 0.14;
	float r = by_candles(p, n) * (abs(p.z - 13.0) < 0.02 ? 0.72 : 1.0), w0 = by_lift(p, n), g0 = by_gate(p, n);
	float red = r + wash * step(0.03, r), white = w0 + wash * step(0.03, w0), grey = g0 + wash * step(0.04, g0);
	float strokes = hatch((u.x * 0.8 + u.y) * 10.0 + hand.g * 0.35, smoothstep(0.20, 0.55, red));
	// a red pool with a hard edge and a hot middle; round it black
	vec3 o = c * vec3(0.180, 0.165, 0.185) * murk() * (0.45 + 0.75 * edge(0.50, big.r + 0.35 * (hand.r - 0.5)));
	o += c * (vec3(0.30, 0.022, 0.026) * edge(0.24, red) * max(strokes, edge(0.52, red)) + vec3(0.62, 0.050, 0.050) * edge(0.62, red) + vec3(1.05, 0.22, 0.14) * edge(1.35, red));
	o += c * (vec3(0.10, 0.105, 0.115) * edge(0.10, white) + vec3(0.24, 0.25, 0.26) * edge(0.30, white) + vec3(0.42, 0.42, 0.40) * edge(0.60, white));
	o += c * (vec3(0.22, 0.25, 0.27) * edge(0.10, grey) + vec3(0.42, 0.46, 0.48) * edge(0.30, grey) + vec3(0.46, 0.48, 0.48) * edge(0.62, grey));
	if (k == 60) {
		o = mix(vec3(0.06), vec3(0.93, 0.95, 0.92), min(cage * 1.3, 1.0));
		own = true;
	} else if (k == 47) {
		o = vec3(0.004);
		own = true;
	} else if (k == 45) { // wax: light goes through it, the more the nearer the flame
		float high = tall, drip = texture(paint, vec2(p.x * 1.9 + p.z * 1.9, p.y * 0.22)).g;
		o = tone * (vec3(0.05, 0.03, 0.03) + burns * mix(vec3(0.20, 0.055, 0.045), mix(vec3(0.52, 0.22, 0.17), vec3(1.05, 0.72, 0.48), edge(0.70, high + 0.35 * (drip - 0.5))), edge(0.20, high + 0.5 * (drip - 0.5))));
	}
	vec2 px = fwidth(UV);
	float p1 = max(px.x, px.y);
	if (UV2.x + UV2.y > 0.0 && !own) { // ink along the edges
		vec2 m = min(UV, UV2 - UV);
		float wide = max(0.006, 0.8 * p1);
		vec2 is = vec2(step(0.001, UV2.x), step(0.001, UV2.y)) * (1.0 - smoothstep(0.16, 0.5, p1 / max(UV2.yx, vec2(0.001))));
		vec2 rim = (1.0 - smoothstep(vec2(wide), vec2(wide + 1.1 * p1), m)) * is;
		line = max(line, max(rim.x, rim.y));
	}
	o = mix(o, c * vec3(2.35, 1.95, 1.72) * (0.82 + 0.30 * edge(0.5, hand.r)), by_win(p, n));
	float s = sparks(p, n);
	o += c * vec3(1.0, 0.34, 0.20) * (0.28 * edge(0.16, s) + 0.6 * edge(0.46, s)) * step(0.001, flash);
	o = mix(o, INK, own ? 0.0 : clamp(line, 0.0, 1.0));
	if (k != 44) { o = misty(o, p, hand.r * 0.6 + big.g * 0.4); }
	float a0 = warm(p, n);
	if (a0 > 0.0) { o += c * vec3(1.0, 0.46, 0.12) * (0.5 * edge(0.18, a0 + wash) + 0.9 * edge(0.5, a0 + wash)); }
	if (amber > 0.0 && p.z > 20.0) { // the point itself: where the eye's ray goes by it
		vec3 e = CAMERA_POSITION_WORLD - at, d = normalize(p - e), q = AMBER - e;
		float by = dot(q, d) < length(p - e) + 0.05 ? length(q - d * dot(q, d)) : 9.0;
		float px = length(q) * 0.0022;
		o = mix(o, vec3(1.0, 0.42, 0.08), amber * 0.55 * (1.0 - smoothstep(0.02, 0.20, by)) * step(0.0, dot(q, d)));
		o = mix(o, vec3(1.0, 0.86, 0.50), amber * (1.0 - edge(max(0.040, px * 2.0), by)));
	}
	ALBEDO = o;
	}
}
