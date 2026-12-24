// The houses and all that stands about, in ink: every face knows its size (make/street/kit.py), so its edges are drawn as
// lines; light in hard steps with strokes between them; bricks, glass, signs by `kind`.
#include "res://shaders/street.gdshaderinc"
uniform sampler2D signs : filter_linear_mipmap_anisotropic, repeat_disable;
#ifdef OWN_LIGHT
#include "res://shaders/ride_light.gdshaderinc"
uniform sampler2D papers : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
#endif
varying vec3 wp;
varying vec3 wn;
varying vec3 tone;
varying flat float kind;

float h2(vec2 q) { vec3 a = fract(vec3(q.xyx) * 0.1031); a += dot(a, a.yzx + 33.33); return fract((a.x + a.y) * a.z); }

vec3 drawn(vec2 uv, vec2 size, vec3 eye) {
	vec3 n = normalize(wn);
	int k = int(kind + 0.5);
#ifdef OWN_LIGHT
	vec3 at = abs(normalize(ln)); // (as the thing itself stands: the road turns)
	vec2 u = at.x > 0.6 ? lp.zy : (at.z > 0.6 ? lp.xy : lp.xz);
#else
	vec3 at = abs(n);
	vec2 u = at.x > 0.6 ? wp.zy : (at.z > 0.6 ? wp.xy : wp.xz); // metres along it
#endif
	float far = length(eye - wp);
	vec3 hand = texture(paint, u * vec2(0.21, 0.21) + n.xz * 0.37).rgb;
	vec3 big = texture(paint, u * 0.052 + n.zx * 0.21).rgb;
	vec3 c = tone * sqrt(tone) * 0.92;
	float gone = 0.0; // how much of the light does not matter to it
	vec3 own = vec3(0.0); // and what shines by itself

	// --- the light
#ifdef OWN_LIGHT
	float at_wall = 0.0;
	vec3 l = lamps_at(way, wp.y, n);
#else
	float at_wall = step(11.0, abs(wp.x));
	vec3 l = at_wall > 0.5 ? light_at(wp.x > 0.0 ? 0.0 : 1.0, wp.y, wp.z) : light_at(2.0, wp.x + 12.8, wp.z);
	if (abs(wp.x) > 15.5 || abs(wp.z + 56.0) < 8.6 && at_wall > 0.5) { l *= vec3(0.55, 0.5, 1.0) * smoothstep(36.0, 13.0, abs(wp.x)); }
#endif
	float up = n.y;
	float turned = 0.62 + 0.38 * n.y + 0.22 * at.x;
	float lamp = l.r * turned + (hand.r - 0.5) * 0.20;
	float s1 = edge(0.17, lamp), s2 = edge(0.36, lamp), s3 = edge(0.62, lamp);
	float strokes = hatch((u.x * 0.8 + u.y) * 9.0 + hand.g * 1.2, smoothstep(0.10, 0.40, lamp));
	float lit = 0.36 + 0.17 * s1 * max(strokes, s2) + 0.26 * s2 + 0.40 * s3;
	vec3 lightc = mix(vec3(0.96, 0.98, 1.06), vec3(1.12, 1.04, 0.98), s2);
	// cold light on what faces away from the moon, red on what faces it
	lit += 0.10 * smoothstep(0.5, 0.8, -n.z) * step(0.38, big.r);
	lit *= mix(1.0, 0.30, smoothstep(-0.4, -0.8, up));
	float redl = l.g * (0.75 + 0.5 * hand.r);
	vec3 redlight = HOT * (0.30 * edge(0.20, redl) + 0.45 * edge(0.42, redl) + 0.65 * edge(0.72, redl));
	float moon = smoothstep(0.35, 0.75, dot(n, normalize(MOON)));
	redlight += HOT * 0.85 * moon * edge(0.36, big.r + 0.25 * hand.g);
	// the moon lies along the walls: torn patches of it
	float graze = at.x * edge(0.70, big.r * 0.72 + hand.g * 0.20 + 0.16 * smoothstep(3.0, 12.0, wp.y) + 0.0022 * wp.z);
	redlight += HOT * 0.42 * graze;

	// --- what it is made of
	float line = 0.0;
	if (k == 1) { // bricks
		vec2 b = vec2(u.x / 0.42 + 0.5 * mod(floor(u.y / 0.14), 2.0), u.y / 0.14);
		vec2 f = fract(b), w = fwidth(b);
		float some = texture(paint, floor(b / vec2(2.0, 3.0)) * 0.043).r;
		float seen = 1.0 - smoothstep(0.12, 0.55, w.y);
		float joint = max(1.0 - smoothstep(0.05, 0.05 + w.x * 1.5, f.x), 1.0 - smoothstep(0.13, 0.13 + w.y * 1.5, f.y));
		float one = h2(floor(b));
		c *= mix(1.0, 0.72 + 0.6 * one, seen * step(0.45, some));
		line = joint * seen * step(0.40, some + 0.25 * hand.r) * 0.80;
	} else if (k == 21) { // boards
		float t = u.x * 9.0;
		line = (1.0 - smoothstep(0.03, 0.03 + fwidth(t) * 1.5, fract(t))) * (1.0 - smoothstep(0.2, 0.6, fwidth(t))) * 0.6;
	}
	if (k == 20) { // ink
		return night(vec3(0.020, 0.013, 0.018), wp, eye);
	}
	if (k == 5) { // it shines
		return mix(night(c * 1.35, wp, eye), c * 1.35, 0.75);
	}
	if (k == 9) { // towers far off: black, a few windows
		vec2 g = vec2(u.x / 3.0, wp.y / 3.6), f = fract(g);
		float win = step(0.25, f.x) * step(f.x, 0.75) * step(0.3, f.y) * step(f.y, 0.75) * step(0.93, h2(floor(g)));
		c = mix(vec3(0.075, 0.032, 0.040), vec3(0.62, 0.13, 0.11), win * (1.0 - smoothstep(0.4, 1.0, fwidth(g.x))));
		return night(c, wp, eye);
	}
	bool pane = k == 2 || k == 3 || k == 6 || k == 7;
	if (pane) {
		vec2 q = size.x > 0.01 && size.y > 0.01 ? uv / size : fract(u);
		vec3 v = normalize(wp - eye);
		if (k == 3 || k == 7) { // somebody has the light on: red, dirty, uneven
			float dirt = texture(paint, u * 0.23 + tone.gb).r * 0.66 + texture(paint, u * vec2(0.62, 0.9) + tone.gb * 3.0).r * 0.34;
			float s = 0.55 + 0.45 * edge(0.36, dirt) - 0.25 * edge(0.62, dirt + 0.45 * q.y * step(tone.b, 0.5));
			own = mix(vec3(0.36, 0.050, 0.054), vec3(0.74, 0.135, 0.120), s) * (0.40 + 0.75 * tone.r);
			own = mix(own, vec3(0.92, 0.30, 0.22) * tone.r, edge(0.80, 1.0 - length((q - vec2(0.3 + 0.4 * tone.g, 0.62)) * vec2(1.0, 1.0)) + 0.22 * dirt) * step(0.55, tone.r) * 0.55);
			if (k == 3 && tone.g > 0.72 && size.y > 1.2 && size.y < 2.5) { // and stands at the window
				vec2 m = (q - vec2(0.5, 0.0)) * size;
				float he = step(length((m - vec2(0.0, 1.12)) * vec2(1.25, 1.0)), 0.135);
				he = max(he, step(abs(m.x), 0.27 * smoothstep(1.02, 0.80, m.y) + 0.05) * step(m.y, 1.0));
				own *= 1.0 - 0.94 * he;
			}
			if (k == 3 && tone.b > 0.6) { own *= mix(0.25, 1.0, edge(0.55 - 0.3 * tone.g, 1.0 - q.y + 0.02 * sin(u.x * 40.0))); } // a blind half down
			float blot = edge(0.27, texture(paint, u * vec2(0.5, 0.33) + 0.31).r * 0.45 + dirt * 0.55 + 0.10 * q.y);
			own *= 0.16 + 0.84 * blot;
		} else { // black, with a pale slanting shine and the sky in it
			float s = fract((u.x + u.y * 0.7) * 0.55 + tone.g * 3.0);
			float shine = edge(0.62, s) * (1.0 - edge(0.80, s)) + edge(0.86, s) * (1.0 - edge(0.90, s));
			vec3 r = reflect(v, n);
			own = vec3(0.048, 0.045, 0.055) + vec3(0.050, 0.054, 0.068) * shine * (0.5 + 1.6 * l.r);
			own += vec3(0.30, 0.036, 0.040) * edge(0.62, texture(paint, u * 0.12 + r.xz * 0.08 + tone.gb).r + 0.25 * r.z * step(0.0, r.z)) * (0.35 + 0.4 * step(0.6, tone.b));
			own += redlight * 0.05;
		}
		if (k == 2 || k == 3) { // sash and glazing bars
			vec2 m = min(uv, size - uv);
			float px = max(fwidth(uv.x), fwidth(uv.y));
			float bar = max(1.0 - smoothstep(0.05, 0.05 + px, min(m.x, m.y)), 1.0 - smoothstep(0.035, 0.035 + px, abs(uv.y - size.y * 0.5)));
			if (size.x > 0.8) { bar = max(bar, 1.0 - smoothstep(0.018, 0.018 + px, abs(uv.x - size.x * 0.5))); }
			own = mix(own, vec3(0.030, 0.020, 0.026), bar * step(0.01, size.x) * (1.0 - smoothstep(0.2, 0.5, px)));
		}
		c = vec3(0.0);
		gone = 1.0;
	} else if (k == 8) { // big squared stones
		vec2 b = vec2(u.x / 0.95 + 0.5 * mod(floor(u.y / 0.44), 2.0), u.y / 0.44);
		vec2 f = fract(b), w = fwidth(b);
		line = max(1.0 - smoothstep(0.022, 0.022 + w.x * 1.5, f.x), 1.0 - smoothstep(0.045, 0.045 + w.y * 1.5, f.y)) * (1.0 - smoothstep(0.15, 0.5, w.y));
		c *= 0.82 + 0.36 * h2(floor(b));
	} else if (k == 10) { // slats
		float t = u.y / 0.11, w = fwidth(t);
		line = (1.0 - smoothstep(0.22, 0.22 + 1.5 * w, fract(t))) * (1.0 - smoothstep(0.3, 0.9, w));
		c *= mix(1.0, 0.75, smoothstep(0.3, 0.9, w));
	} else if (k == 12) { // a grating one sees through
		vec2 t = u / 0.09, w = fwidth(t);
		line = (1.0 - smoothstep(0.45, 0.45 + 1.5 * w.x, fract(t.x))) * (1.0 - smoothstep(0.3, 0.9, w.x));
	} else if (k == 13) { // red and pale, slanting
		float t = (uv.x + uv.y) / 0.36;
		c = mix(vec3(0.46, 0.43, 0.41), vec3(0.42, 0.080, 0.075), edge(0.5, abs(fract(t) - 0.5) * 2.0));
	} else if (k == 22) { // striped cloth
		float t = u.x / 0.62;
		c = mix(c, vec3(0.30, 0.285, 0.28), edge(0.5, abs(fract(t) - 0.5) * 2.0) * 0.85);
#ifdef OWN_LIGHT
	} else if (k == 40) { // the board before the city
		c = texture(papers, uv).rgb * 0.55;
#endif
	} else if (k >= 64) { // letters
		vec2 q = uv / max(size, vec2(0.01));
		float a = texture(signs, vec2(q.x, (float(k - 64) + 1.0 - clamp(q.y, 0.02, 0.98)) / 16.0)).r;
		a = smoothstep(0.35, 0.65, a);
		if (k == 68 || k == 73) { // red tubes
			own = vec3(1.0, 0.30, 0.24) * a * 1.1;
			own += vec3(0.22, 0.030, 0.030);
			c *= 1.0 - a;
		} else if (k == 72 || k == 75) {
			own = vec3(0.74, 0.58, 0.48) * a * 0.75;
		} else {
			c = mix(c, vec3(0.58, 0.53, 0.51), a * step(0.16, hand.b + 0.2 * hand.g));
		}
	}
	// --- the painter's hand: washes, a dry brush, spatter
	float wash = 0.74 + 0.30 * edge(0.44, hand.r) + 0.20 * edge(0.74, hand.r) - 0.16 * edge(0.70, hand.g);
	c *= mix(wash, 1.0, smoothstep(60.0, 130.0, far));
	float spot = edge(0.93, hand.b) * (1.0 - smoothstep(6.0, 22.0, far));
	c *= 1.0 - 0.7 * spot;
	float grime = 1.0 - 0.45 * edge(0.55, big.g * 0.35 + hand.r * 0.35 + smoothstep(1.3, 0.0, wp.y) * 0.55) * at_wall;
	c *= grime;
	if (k == 4) { c *= 0.75; }
	if (k == 14 || k == 19) { // paint and chrome of cars: a hard streak of the sky, red below
		vec3 r = reflect(normalize(wp - eye), n);
		float sky = edge(0.10, r.y) * (1.0 - edge(0.62, r.y));
		c = c * (0.55 + 0.75 * edge(0.05, up + 0.12 * hand.r));
		own += (k == 19 ? vec3(0.22, 0.21, 0.23) : c * 0.45 + vec3(0.040, 0.036, 0.042)) * sky * (0.4 + 1.2 * l.r);
		own += HOT * (0.07 + (k == 19 ? 0.10 : 0.0)) * edge(0.80, dot(normalize(r.xz + 0.0001), normalize(MOON.xz)) - 0.35 * abs(r.y - 0.2)) * smoothstep(-0.3, 0.1, r.y);
	}
	float value = dot(c, vec3(0.40, 0.42, 0.18));
	vec3 o = c * lit * lightc * 1.9 * (1.0 - gone) + redlight * (0.05 + 0.95 * value + 0.10 * sqrt(value)) * (1.0 - gone) + own;

#ifdef OWN_LIGHT
	o += headlight(wp, n) * (c * 2.1 + 0.02) * (1.0 - gone * 0.7);
#endif
	// --- ink
	vec2 px = fwidth(uv);
	float p1 = max(px.x, px.y);
	vec2 m = min(uv, size - uv);
	vec2 wide = vec2(max(0.010, 0.85 * p1));
	vec2 on = vec2(step(0.001, size.x), step(0.001, size.y)) * (1.0 - smoothstep(0.10, 0.45, p1 / max(size.yx, vec2(0.001))));
	on *= 1.0 - smoothstep(0.12, 0.40, wide / max(size, vec2(0.001)));
	vec2 rim = (1.0 - smoothstep(wide, wide + 1.1 * p1, m)) * on;
	line = max(line * 0.85, max(rim.x, rim.y));
	o = mix(o, vec3(0.020, 0.013, 0.018), clamp(line, 0.0, 1.0));
	vec3 out_ = night(o, wp, eye);
	return pane || k >= 64 ? mix(out_, o, 0.35 * step(0.02, own.r)) : out_;
}

// What comes between the camera and Dominic (`who`) is not drawn, and round that only in strokes.
bool between(vec3 who, vec3 cam, vec2 pixel) {
	vec3 to = who - cam, at = wp - cam;
	float t = dot(at, to) / dot(to, to);
	float beside = length(at - to * t);
	float left = max(smoothstep(0.60, 1.00, beside), smoothstep(0.70, 0.90, t)) * smoothstep(0.5, 1.3, length(at));
	return fract((pixel.x + pixel.y) / 9.0) >= left * 1.02;
}
