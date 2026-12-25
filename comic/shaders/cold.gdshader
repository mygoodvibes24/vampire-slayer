shader_type spatial;
// The kitchen, the cold room and the lift in ink (make/cold/cold.py): blue-grey steel, pale tile, black shadow, ice.
// Every wall is seen from inside only: a camera that has to stand behind one looks through it.
render_mode unshaded, cull_back;
#include "res://shaders/cold.gdshaderinc"
uniform sampler2D paint : filter_linear_mipmap, repeat_enable; // r washes, g dry brush, b spatter
uniform float opened = 0.0; // so near the lens nothing of the coffins is drawn: it stands among them (cold.gd opened())
uniform vec3 him = vec3(0.0, -99.0, 0.0); // where he stands: what is drawn between the lens and him, above his belt, is cut away
uniform float gone = 0.0; // metres the lift has gone down
uniform float deep = 23.0; // and how far it goes
uniform vec3 bars = vec3(0.0); // the shaft's lamps through the gate: how much, how far they ran, how bright (ink.gdshader)
varying vec3 wn;
varying vec3 p;
varying flat float kind;
varying vec3 tone;
void vertex() {
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - at;
	kind = floor(COLOR.a * 255.0 + 0.5);
	tone = COLOR.rgb;
}
float hatch(float along, float t) {
	float w = fwidth(along);
	float s = abs(fract(along) - 0.5) * 2.0;
	return mix(smoothstep(1.0 - t - 1.4 * w, 1.0 - t + 1.4 * w, s), t, smoothstep(0.28, 0.6, w));
}
void fragment() {
	vec3 n = normalize(wn);
	vec3 v = normalize(p + at - CAMERA_POSITION_WORLD);
	if (p.x > 3.88 && distance(p + at, CAMERA_POSITION_WORLD) < opened) { discard; }
	if (p.y > 1.0 && p.z < 9.1 && him.y > -9.0) {
		vec2 eye = CAMERA_POSITION_WORLD.xz - at.xz, d = him.xz - eye, q = p.xz - eye;
		float far = length(d), along = dot(q, d) / max(far, 0.01);
		if (along > 0.0 && along < far - 0.45 && abs(q.x * d.y - q.y * d.x) / max(far, 0.01) < 0.42) { discard; }
	}
	int k = int(kind + 0.5);
	vec3 an = abs(n);
	vec2 u = an.x > 0.6 ? p.zy : (an.z > 0.6 ? p.xy : p.xz);
	vec3 hand = texture(paint, u * 0.31 + n.xz * 0.37).rgb;
	vec3 big = texture(paint, u * 0.071 + n.zx * 0.21).rgb;
	vec3 c = tone;
	float line = 0.0;
	bool own = false; // it shines by itself
	if (k == 47) { // the cage of the lift: nothing between its wires
		vec2 q = vec2(u.x + u.y, u.x - u.y) * 7.0;
		vec2 w = fwidth(q), f = abs(fract(q) - 0.5);
		if (min(f.x - w.x * 0.6, f.y - w.y * 0.6) > 0.07) { discard; }
	}
	if (k == 56) { // the shaft runs up past him: raw wall, a beam at every four metres
		float y = p.y - gone;
		if (an.z > 0.6 && (y > -0.02 || y < 2.45 - deep)) { discard; } // (the cold room above, and the way out below)
		if (gone <= 0.0) { discard; }
		vec2 q = vec2(u.x, y);
		hand = texture(paint, q * vec2(0.31, 0.12)).rgb;
		c *= 0.55 + 0.55 * edge(0.50, hand.r) - 0.25 * edge(0.6, hand.g);
		float at_beam = abs(fract(y / 4.0) - 0.5) * 4.0;
		c = mix(c, tone * 0.35, step(at_beam, 0.16));
		vec2 b = vec2(u.x / 0.42 + 0.5 * step(0.5, fract(y / 0.44)), y / 0.22);
		vec2 bf = min(fract(b), 1.0 - fract(b)), bw = fwidth(b);
		vec2 j = 1.0 - smoothstep(vec2(0.03), vec2(0.03) + 1.4 * bw, bf);
		line = max(max(j.x, j.y) * step(0.5, hand.b + 0.2 * hand.g) * step(0.16, at_beam), 1.0 - smoothstep(0.02, 0.03 + fwidth(y), abs(at_beam - 0.16)));
	}
	if (k == 40) { // tile: thin joints, here and there none; a dirty one, a cracked one
		bool cold = p.z > -0.15;
		vec2 b = u / (cold ? 0.50 : 0.40);
		vec2 f = fract(b), w = fwidth(b);
		vec2 id = floor(b);
		float seen = 1.0 - smoothstep(0.12, 0.45, max(w.x, w.y));
		c *= 1.0 - (0.10 * h2(id) + 0.22 * step(0.94, h2(id + 5.0))) * seen;
		vec2 j = 1.0 - smoothstep(vec2(0.022), vec2(0.022) + 1.4 * w, min(f, 1.0 - f));
		line = max(j.x, j.y) * seen * step(cold ? 0.62 : 0.55, big.r + 0.25 * hand.g) * 0.66; // (here and there a stretch of it, no net)
		float worn = edge(0.60, big.b * 0.5 + 0.5 * hand.r - 0.12 * p.y);
		if (cold) { c = mix(c, vec3(0.80, 0.90, 0.97), 0.62 * edge(0.60, big.b * 0.45 + 0.35 * hand.r + 0.05 * p.y)); } // frost
		else { c *= 1.0 - 0.40 * worn; } // (wet and worn lower down)
	} else if (k == 41 || k == 55) { // steel: brushed, with a long gleam
		float g = texture(paint, an.y > 0.6 ? u * vec2(0.12, 1.7) : u * vec2(1.7, 0.12)).g;
		c *= 0.82 + 0.30 * edge(0.52, g);
	} else if (k == 44) {
		c = mix(tone, vec3(0.55, 0.70, 0.82), edge(0.55, hand.r));
	}
	vec3 l = lit_at(p, n);
	float wash = (hand.r - 0.5) * 0.10 + (big.r - 0.5) * 0.12;
	float lit = l.x * (1.0 + 0.0 * wash) + wash * step(0.03, l.x);
	if (k == 40 && p.z < -0.15) { lit = lit * 0.66 - 0.30 * smoothstep(1.7, 2.35, p.y + 0.35 * (hand.r - 0.5)); } // (the upper part of the kitchen's walls lies in shadow)
	float s1 = edge(0.14, lit), s2 = edge(0.34, lit), s3 = edge(0.66, lit);
	float strokes = hatch((u.x * 0.8 + u.y) * 11.0 + hand.g * 0.35, smoothstep(0.08, 0.34, lit));
	vec3 o = c * (vec3(0.060, 0.072, 0.105) + vec3(0.20, 0.235, 0.29) * s1 * max(strokes, s2) + vec3(0.27, 0.31, 0.35) * s2 + vec3(0.36, 0.38, 0.38) * s3);
	if (k == 41 || k == 48) { // the lamps in it
		vec3 r = reflect(v, n);
		o += vec3(0.30, 0.36, 0.42) * edge(0.72, r.y + 0.10 * (hand.g - 0.5)) * s1 * 0.8;
	}
	if (k == 40 && p.z < -0.15) { o *= 0.68; }
	if (k == 55) { o = o * 0.80 + c * 0.05; } // the lining of a coffin: grey steel, that a dark coat stands out from it
	if (k == 42) { o = tone * (0.10 + 0.55 * s2 + 0.30 * s3); } // the inside of a coffin, a pot: black, that a face stands out
	o += c * vec3(0.10, 1.0, 0.42) * (0.22 * edge(0.12, l.y) + 0.35 * edge(0.38, l.y));
	o += c * vec3(0.25, 0.62, 1.0) * (0.20 * edge(0.10, l.z) + 0.55 * edge(0.34, l.z) + 0.6 * edge(0.8, l.z));
	if (k == 43) { // a tube
		float is = p.z > 9.0 ? cage : (p.z < -7.0 ? tubes.x : (p.z < -3.0 ? tubes.y : tubes.z));
		o = mix(vec3(0.07, 0.08, 0.10), vec3(0.88, 0.97, 1.0), is);
		own = true;
	} else if (k == 45) { // the way out: a sign with a running man's two strokes on it
		vec2 q = UV / max(UV2, vec2(0.001));
		o = vec3(0.16, 0.95, 0.45) * (n.z > 0.6 ? 1.0 : 0.5);
		own = true;
	} else if (k == 54) {
		o = mix(vec3(1.0, 0.13, 0.07), vec3(1.0, 0.55, 0.42), smoothstep(0.55, 0.95, dot(n, -v)));
		own = true;
	} else if (k == 46) {
		o = mix(vec3(0.02), vec3(0.55, 0.84, 1.0), line_on);
		own = true;
	}
	if (!own) {
		float r = red_lamp(p, n) * (1.0 + 0.55 * (hand.g - 0.5) + 0.35 * (hand.r - 0.5));
		o += c * (vec3(0.26, 0.022, 0.016) * edge(0.13, r) + vec3(0.42, 0.05, 0.03) * edge(0.27, r) + vec3(0.40, 0.10, 0.05) * edge(0.50, r));
		if (tone.r > tone.b * 2.0) { o += c * vec3(1.5, 1.15, 0.55) * edge(0.08, r) * (1.0 - tubes.z); } // (its box stays yellow)
	}
	if (bars.x > 0.0 && !own) {
		float is = edge(0.62, abs(fract((p.y + bars.y) / 0.62 + 0.12 * p.x) - 0.5) * 2.0) * bars.z;
		if (k == 56) { is = edge(0.55, abs(fract((p.y - gone) / 4.0) - 0.5) * 2.0 - 0.25 * hand.r + 0.15) * bars.z * 0.6; }
		o = mix(o, o * 0.30 + c * vec3(0.40, 0.44, 0.46) * is, bars.x);
	}
	if (k == 57) { o = tone; own = true; }
	vec2 px = fwidth(UV);
	float p1 = max(px.x, px.y);
	if (UV2.x + UV2.y > 0.0 && !own) { // ink along the edges
		vec2 m = min(UV, UV2 - UV);
		float wide = max(0.005, 0.75 * p1);
		vec2 is = vec2(step(0.001, UV2.x), step(0.001, UV2.y)) * (1.0 - smoothstep(0.16, 0.5, p1 / max(UV2.yx, vec2(0.001))));
		vec2 rim = (1.0 - smoothstep(vec2(wide), vec2(wide + 1.1 * p1), m)) * is;
		line = max(line, max(rim.x, rim.y));
	}
	// the dark: only the merest outline of things, till sparks fly
	vec3 dark = vec3(0.016, 0.020, 0.030) * (k == 40 ? 0.8 : 1.0);
	o = mix(o, dark, night);
	o += c * vec3(1.0, 0.72, 0.40) * (0.35 * edge(0.10, sparks(p, n)) + 0.6 * edge(0.40, sparks(p, n))) * step(0.001, flash);
	o = mix(o, INK, own ? 0.0 : clamp(line, 0.0, 1.0));
	ALBEDO = o;
}
