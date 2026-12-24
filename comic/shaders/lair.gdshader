shader_type spatial;
// Dominic's cellar in ink (make/opening/lair.py, scripts/lair.gd). One lamp over the bench whose light ends at the rim of
// its shade and is stopped by the bench, by him and by the motorcycle; the red night through the barred window; the
// melting pot; and, when the door opens, the moon. Hard steps with strokes between them, as in the street.
render_mode unshaded, cull_back;
uniform sampler2D paint : filter_linear_mipmap, repeat_enable; // r washes, g dry brush, b spatter
uniform sampler2D papers : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 at = vec3(300.0, 0.0, 0.0); // where the cellar stands
uniform vec3 lamp = vec3(-1.45, 2.03, 2.05); // the bulb
uniform float on = 1.0;
uniform float ember = 1.0;
uniform float open = 0.0; // the door
uniform vec4 him = vec4(-1.0, 0.0, 1.9, 1.0); // his feet, w: he throws a shadow
uniform vec4 bike = vec4(2.1, 0.0, 0.0, 1.0); // where it stands, the way it points (sin, cos)
varying vec3 p;
varying vec3 wn;
varying vec3 tone;
varying flat float kind;
const vec3 WARM = vec3(1.0, 0.80, 0.54);
const vec3 HOT = vec3(0.84, 0.125, 0.115);
const vec3 POT = vec3(-2.42, 1.20, 2.80);

float edge(float a, float x) { float w = clamp(fwidth(x), 0.003, 0.3); return smoothstep(a - w, a + w, x); }
float h2(vec2 q) { vec3 a = fract(vec3(q.xyx) * 0.1031); a += dot(a, a.yzx + 33.33); return fract((a.x + a.y) * a.z); }
float hatch(float along, float t) {
	float w = fwidth(along);
	float s = abs(fract(along) - 0.5) * 2.0;
	return mix(smoothstep(1.0 - t - 1.4 * w, 1.0 - t + 1.4 * w, s), t, smoothstep(0.28, 0.6, w));
}
// what of the lamp gets past the bench, him and the machine: 1 all of it
float past(vec3 a, vec3 l) {
	vec3 d = l - a;
	float s = 1.0;
	if (a.y < 0.915) { // the bench
		vec2 q = a.xz + d.xz * ((0.915 - a.y) / d.y);
		s *= 1.0 - step(-3.64, q.x) * step(q.x, 0.12) * step(2.27, q.y) * step(q.y, 3.15);
	}
	vec2 to = him.xz - a.xz;
	float t = clamp(dot(to, d.xz) / dot(d.xz, d.xz), 0.0, 1.0);
	float off = length(to - d.xz * t), y = a.y + d.y * t - him.y;
	float leg = abs(off - 0.0);
	float r = y < 0.85 ? 0.105 + 0.05 * y : (y < 1.44 ? 0.205 + 0.05 * smoothstep(1.0, 1.35, y) : (y < 1.55 ? 0.07 : 0.105));
	s *= 1.0 - him.w * (1.0 - edge(r, leg)) * step(y, 1.83) * step(0.02, t);
	// the motorcycle, as a long body and two wheels
	mat2 m = mat2(vec2(bike.w, bike.z), vec2(-bike.z, bike.w)); // (across it, along it)
	vec2 b0 = m * (a.xz - bike.xy), b1 = m * d.xz;
	for (int i = 0; i < 3; i++) {
		vec3 c = i == 0 ? vec3(0.0, 0.66, 0.0) : vec3(0.0, 0.34, i == 1 ? 0.80 : -0.74);
		vec3 half_ = i == 0 ? vec3(0.19, 0.34, 0.86) : vec3(0.07, 0.345, 0.345);
		vec3 o = (vec3(b0.x, a.y, b0.y) - c) / half_, e = vec3(b1.x, d.y, b1.y) / half_;
		float u = clamp(-dot(o, e) / dot(e, e), 0.0, 1.0);
		s *= edge(1.0, length(o + e * u));
	}
	return s;
}

void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - at;
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	tone = COLOR.rgb;
	kind = floor(COLOR.a * 255.0 + 0.5);
}

void fragment() {
	vec3 n = normalize(wn);
	vec3 eye = CAMERA_POSITION_WORLD - at;
	vec3 v = normalize(p - eye);
	int k = int(kind + 0.5);
	vec3 an = abs(n);
	vec2 u = an.x > 0.6 ? p.zy : (an.z > 0.6 ? p.xy : p.xz);
	vec3 hand = texture(paint, u * 0.31 + n.xz * 0.37).rgb;
	vec3 fine = texture(paint, u * 0.93 + n.zx * 0.13).rgb;
	vec3 big = texture(paint, u * 0.083 + n.zx * 0.21).rgb;
	vec3 c = tone;
	float line = 0.0, gloss = 0.0;
	vec3 own = vec3(0.0);
	float self = 0.0;

	// ---- what it is
	bool brick = k == 1;
	if (k == 24) { // plaster, and the bricks where it has come off
		float bare = big.r * 0.62 + hand.r * 0.30 + 0.42 * smoothstep(0.95, 0.1, p.y) + 0.24 * smoothstep(1.35, 0.4, abs(p.x - 2.1)) + 0.25 * smoothstep(-3.1, -4.1, p.x) + 0.20 * smoothstep(2.4, 2.9, p.y);
		brick = bare > 0.70;
		float rim = abs(bare - 0.70);
		line = (1.0 - smoothstep(0.006, 0.006 + fwidth(bare) * 1.5, rim)) * 0.85;
		c *= 0.90 + 0.20 * edge(0.50, hand.r);
		c = mix(c, c * vec3(0.80, 0.78, 0.76), edge(0.64, big.g * 0.6 + hand.g * 0.4));
		float crack = abs(texture(paint, u * 0.135 + 0.27).r - 0.5 + 0.05 * (fine.g - 0.5));
		line = max(line, (1.0 - smoothstep(0.003, 0.003 + fwidth(crack), crack)) * step(0.46, hand.r) * 0.7);
		if (brick) { c = vec3(0.38, 0.185, 0.145); }
	}
	if (brick) {
		vec2 b = vec2(u.x / 0.30 + 0.5 * mod(floor(u.y / 0.105), 2.0), u.y / 0.105);
		vec2 f = fract(b), w = fwidth(b);
		float one = h2(floor(b));
		float seen = 1.0 - smoothstep(0.15, 0.6, w.y);
		float wob = 0.035 * (fine.r - 0.5);
		float joint = max(1.0 - smoothstep(0.055, 0.055 + w.x * 1.5, f.x + wob), 1.0 - smoothstep(0.13, 0.13 + w.y * 1.5, f.y + wob));
		c *= mix(1.0, 0.66 + 0.68 * one, seen);
		line = max(line, joint * seen * 0.9);
		c *= 1.0 - 0.35 * edge(0.55, fine.g) * step(0.5, one);
	} else if (k == 26) { // flags on the floor
		vec2 g = vec2(p.x / 0.92 + 0.5 * mod(floor(p.z / 0.62), 2.0), p.z / 0.62), f = fract(g), w = fwidth(g);
		c *= 0.80 + 0.36 * h2(floor(g));
		line = max(1.0 - smoothstep(0.016, 0.016 + 1.6 * w.x, f.x), 1.0 - smoothstep(0.024, 0.024 + 1.6 * w.y, f.y));
		float crack = abs(texture(paint, u * 0.11 + 0.37).r - 0.5 + 0.05 * (hand.b - 0.5));
		line = max(line, (1.0 - smoothstep(0.003, 0.003 + fwidth(crack), crack)) * step(0.5, big.g) * 0.8);
	} else if (k == 21) { // wood: long strokes with the grain, whichever way it is longest
		float across = UV2.x > UV2.y ? UV.y : UV.x, along = UV2.x > UV2.y ? UV.x : UV.y;
		if (UV2.x * UV2.y == 0.0) { across = an.y > 0.6 ? p.x : u.x; along = an.y > 0.6 ? p.z : u.y; }
		float g = texture(paint, vec2(across * 2.6 + tone.r * 7.0, along * 0.22 + tone.g * 5.0)).g;
		float t = across * 42.0 + (g - 0.5) * 2.4;
		float w = fwidth(t);
		line = (1.0 - smoothstep(0.10, 0.10 + 1.6 * w, abs(fract(t) - 0.5))) * step(0.50, g) * (1.0 - smoothstep(0.25, 0.7, w)) * 0.75;
		c *= 0.82 + 0.36 * edge(0.5, g);
	} else if (k == 8) {
		c *= 0.85 + 0.3 * edge(0.5, hand.r);
	} else if (k == 22) {
		c *= 0.8 + 0.4 * edge(0.5, hand.g);
	} else if (k == 25) {
		c = texture(papers, UV).rgb * vec3(0.80, 0.80, 0.86);
		c *= 0.93 + 0.12 * hand.r;
	} else if (k == 27) {
		gloss = 1.0;
	} else if (k == 19) {
		gloss = 0.8;
	} else if (k == 14) {
		gloss = 0.5;
	}
	if (k != 25) { c *= 1.0 - 0.45 * edge(0.93, fine.b) * step(0.45, hand.g); }

	// ---- the lamp
	vec3 l = lamp - p;
	float d = length(l);
	float ndl = dot(n, l / d);
	float cone = edge(-0.13, l.y / d + 0.03 * (hand.r - 0.5)); // the rim of its shade
	float shade = ndl > 0.0 && on > 0.01 ? past(p + n * 0.02, lamp) : 0.0;
	float k1 = (0.30 + 0.70 * clamp(ndl, 0.0, 1.0)) * step(0.0, ndl) * 1.62 / (1.0 + d * d * 0.30);
	k1 = k1 * shade * mix(0.22, 1.0, cone) * on + (hand.r - 0.5) * 0.09 * step(0.001, k1);
	float s1 = edge(0.16, k1), s2 = edge(0.36, k1), s3 = edge(0.66, k1);
	float strokes = hatch((u.x * 0.8 + u.y) * 15.0 + hand.g * 0.30, smoothstep(0.10, 0.36, k1));
	float lit = 0.30 * s1 * max(strokes, s2) + 0.34 * s2 + 0.42 * s3;
	vec3 o = c * mix(WARM, vec3(1.0, 0.88, 0.70), s3) * lit * 1.12;
	// the small lamp by the door
	vec3 dl = vec3(0.42, 2.02, -4.36) - p;
	float dd = length(dl);
	float dk = (0.25 + 0.75 * clamp(dot(n, dl / dd), 0.0, 1.0)) * step(0.0, dot(n, dl)) * 1.05 / (1.0 + dd * dd * 0.42) + (hand.r - 0.5) * 0.08;
	float d1 = edge(0.13, dk), d2 = edge(0.34, dk);
	o += c * vec3(1.0, 0.66, 0.38) * (0.30 * d1 * max(hatch((u.x * 0.8 + u.y) * 15.0 + hand.g * 0.30, smoothstep(0.07, 0.34, dk)), d2) + 0.40 * d2);
	// what comes back from the walls: cold and hardly there; corners stay black
	float corner = smoothstep(0.0, 0.55, p.y) * smoothstep(3.0, 2.3, p.y);
	o += c * vec3(0.300, 0.255, 0.265) * (0.45 + 0.55 * corner) * (0.8 + 0.4 * edge(0.52, big.r)) * (0.35 + 0.65 * on);
	// ---- the red window
	vec3 win = vec3(2.15, 1.72, 6.42);
	vec3 rl = win - p;
	float rd = length(rl);
	float through = 1.0;
	if (p.z < 3.2) { // only what the arch lets by
		vec2 q = p.xy + rl.xy * ((3.2 - p.z) / rl.z);
		float x = (q.x - 2.15) / 1.10;
		through = edge(0.0, 1.15 + 1.05 * sqrt(max(1.0 - x * x, 0.0)) - q.y) * step(abs(x), 1.0);
	}
	float rk = clamp(dot(n, rl / rd) * 0.8 + 0.2, 0.0, 1.0) * through * 1.9 / (1.0 + rd * rd * 0.17) * smoothstep(0.02, 0.30, -rl.z * 0.0 + 1.0) + (hand.g - 0.5) * 0.10;
	if (p.z > 6.3 && abs(p.x - 2.15) < 1.3) { rk = 0.40 * (1.0 - smoothstep(0.55, 1.2, length((p.xy - win.xy) * vec2(0.8, 1.0)))) + (hand.g - 0.5) * 0.14; }
	float value = dot(c, vec3(0.4, 0.4, 0.2));
	o += HOT * (0.16 * edge(0.13, rk) + 0.26 * edge(0.30, rk) + 0.34 * edge(0.55, rk)) * (0.12 + 1.5 * value);
	// ---- the moon, once the door stands open
	if (open > 0.0) {
		vec3 ml = normalize(vec3(-0.12, 0.30, -1.0));
		vec2 q = p.xy + ml.xy * ((-4.6 - p.z) / ml.z);
		float gate = step(0.85, q.x) * step(q.x, 0.85 + 2.6 * open) * step(q.y, 2.45) * step(-4.6, p.z);
		gate = max(gate, step(p.z, -4.61) * 0.7);
		float mk = gate * clamp(dot(n, ml) * 0.9 + 0.12, 0.0, 1.0) + (hand.g - 0.5) * 0.10 * gate;
		o += HOT * (0.30 * edge(0.12, mk) + 0.40 * edge(0.34, mk)) * (0.15 + 1.6 * value) * open;
	}
	// ---- the melting pot
	vec3 pl = POT - p;
	float pd = length(pl);
	float pk = clamp(dot(n, pl / pd) * 0.7 + 0.3, 0.0, 1.0) * ember / (1.0 + pd * pd * 9.0) + (hand.r - 0.5) * 0.06;
	o += vec3(1.0, 0.36, 0.09) * (0.20 * edge(0.16, pk) + 0.34 * edge(0.40, pk)) * (0.15 + value * 1.4) * step(0.02, dot(n, pl / pd) + 0.3);

	// ---- metal
	if (gloss > 0.0) {
		vec3 r = reflect(v, n);
		float up = r.y + 0.05 * (fine.r - 0.5);
		float hor = edge(-0.05, up) * (1.0 - edge(0.35, up)), top = edge(0.62, up);
		float spark = edge(0.93, dot(r, normalize(lamp - p)));
		vec3 face_ = k == 27 ? vec3(0.98, 0.99, 1.04) * (0.62 + 0.38 * edge(0.35, abs(n.y) + 0.4 * n.x)) : c * 1.5;
		vec3 m = face_ * (0.16 + 0.34 * hor + 0.62 * top + 0.22 * edge(0.45, hand.r)) * mix(vec3(0.34, 0.33, 0.36), vec3(1.0, 0.92, 0.80), clamp(s1 + 0.1, 0.0, 1.0)) * (0.50 + 0.85 * lit);
		m += vec3(1.0, 0.93, 0.80) * spark * max(shade, 0.25) * 0.85 * on;
		m += HOT * 0.30 * edge(0.80, dot(r, normalize(win - p))) * through;
		o = mix(o, m, gloss);
	}
	// ---- what shines
	if (k == 30) { // the pane
		float dirt = texture(paint, UV * 0.55 + 0.2).r * 0.6 + texture(paint, UV * 1.7).r * 0.4;
		o = mix(vec3(0.50, 0.050, 0.050), vec3(0.86, 0.130, 0.110), edge(0.42, dirt + 0.18 * (1.0 - length(UV - vec2(0.55, 0.32)))));
		o = mix(o, vec3(0.97, 0.30, 0.24), edge(0.78, 1.0 - length((UV - vec2(0.60, 0.33)) * vec2(1.0, 1.3)) * 0.9 + 0.08 * dirt));
		self = 1.0;
	} else if (k == 28) { // melted silver, red hot at its rim
		vec2 q = UV - 2.0;
		float r = length(q) + 0.18 * (texture(paint, q * 0.4 + 0.013 * TIME).r - 0.5);
		o = mix(vec3(1.0, 0.86, 0.52), vec3(1.0, 0.40, 0.08), edge(0.52, r));
		o = mix(o, vec3(0.62, 0.10, 0.03), edge(0.86, r));
		o *= 0.85 + 0.15 * ember;
		self = 1.0;
	} else if (k == 29) {
		o = tone * mix(0.16, 1.0, on) * mix(0.72, 1.0, edge(0.1, n.y + 0.55));
		if (tone.b > 0.6) { o = tone * mix(0.25, 1.06, on); }
		self = 1.0;
	} else if (k == 5) {
		o = tone * (0.35 + 0.8 * s1);
	} else if (k == 20) {
		o = vec3(0.012, 0.009, 0.012);
		self = 1.0;
	}
	// ---- ink along the edges
	vec2 px = fwidth(UV);
	float p1 = max(px.x, px.y);
	if (UV2.x + UV2.y > 0.0 && self < 0.5) {
		vec2 m = min(UV, UV2 - UV);
		float wide = max(0.0055, 0.80 * p1);
		vec2 is = vec2(step(0.001, UV2.x), step(0.001, UV2.y)) * (1.0 - smoothstep(0.16, 0.5, p1 / max(UV2.yx, vec2(0.001)))) * (1.0 - smoothstep(0.15, 0.45, vec2(wide) / max(UV2, vec2(0.001))));
		vec2 rim = (1.0 - smoothstep(vec2(wide), vec2(wide + 1.1 * p1), m)) * is;
		line = max(line, max(rim.x, rim.y));
	}
	o = mix(o, vec3(0.018, 0.012, 0.015), clamp(line, 0.0, 1.0) * (1.0 - self));
	ALBEDO = o;
}
