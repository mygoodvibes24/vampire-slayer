shader_type spatial;
// The floor of the cellar: worn flags, and three wide puddles with an inked edge. In them everything that shines stands on its head:
// the candles, the gate, the lift, and eyes in the dark. Nothing is drawn twice for it: each is worked out where the eye's ray goes.
render_mode unshaded, cull_back;
#include "res://shaders/cellar.gdshaderinc"
uniform sampler2D paint : filter_linear_mipmap, repeat_enable;
uniform vec4 folk[5]; // place of the feet, w: how dark
uniform vec4 eyes = vec4(0.0); // where hers burn, w: how much
uniform vec4 steps_[3]; // a foot has gone in: x, z, seconds ago, how hard
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
// how deep in a puddle: above 0 it is one
float pool(vec2 q, vec2 c, vec2 r, float hand) { vec2 d = (q - c) / r; return 1.0 - length(d) + (hand - 0.5) * 0.55; }
void fragment() {
	vec3 p = wp - at;
	vec3 hand = texture(paint, p.xz * 0.23).rgb, big = texture(paint, p.xz * 0.061 + 0.3).rgb;
	vec2 size = vec2(0.95, 0.62), b = p.xz / size;
	b.x += 0.5 * step(0.5, fract(b.y * 0.5));
	vec2 f = fract(b), w = fwidth(b), id = floor(b);
	float seen = 1.0 - smoothstep(0.15, 0.5, max(w.x, w.y));
	vec3 c = vec3(0.34, 0.31, 0.31) * (1.0 - 0.30 * h2(id) * seen) * (0.84 + 0.28 * edge(0.52, hand.r));
	float wet = max(max(pool(p.xz, vec2(0.75, 11.2), vec2(3.2, 2.0), big.r * 0.6 + hand.r * 0.4), pool(p.xz, vec2(-0.9, 6.0), vec2(2.1, 1.7), big.r * 0.6 + hand.r * 0.4)), pool(p.xz, vec2(1.4, 1.9), vec2(1.9, 1.1), big.r * 0.6 + hand.r * 0.4));
	wet = max(wet, p.z > 13.3 ? pool(p.xz, vec2(1.4, 16.6), vec2(1.1, 2.2), hand.r) : -1.0);
	float r = by_candles(p, vec3(0.0, 1.0, 0.0)) * 1.25, w0 = by_lift(p, vec3(0.0, 1.0, 0.0)), g0 = by_gate(p, vec3(0.0, 1.0, 0.0));
	float wash = (hand.r - 0.5) * 0.13 + (big.r - 0.5) * 0.12;
	float red = r + wash * step(0.03, r), white = w0 + wash * step(0.03, w0), grey = g0 + wash * step(0.04, g0);
	vec3 o = c * vec3(0.180, 0.165, 0.185) * murk() * (0.5 + 0.6 * edge(0.5, big.r + 0.35 * (hand.r - 0.5)));
	o += c * (vec3(0.30, 0.022, 0.026) * edge(0.24, red) + vec3(0.60, 0.050, 0.050) * edge(0.62, red) + vec3(0.95, 0.20, 0.12) * edge(1.35, red));
	o += c * (vec3(0.10, 0.105, 0.115) * edge(0.10, white) + vec3(0.24, 0.25, 0.26) * edge(0.34, white) + vec3(0.36, 0.36, 0.34) * edge(0.72, white));
	o += c * (vec3(0.24, 0.27, 0.29) * edge(0.10, grey) + vec3(0.46, 0.50, 0.52) * edge(0.30, grey) + vec3(0.40, 0.42, 0.42) * edge(0.60, grey));
	vec2 j = 1.0 - smoothstep(vec2(0.018, 0.026), vec2(0.018, 0.026) + 1.4 * w, min(f, 1.0 - f));
	o = mix(o, INK, max(j.x, j.y) * seen * step(0.44, big.b * 0.5 + hand.g * 0.5) * 0.85);
	float in_ = edge(0.0, wet);
	if (in_ > 0.0) {
		vec3 v = normalize(wp - CAMERA_POSITION_WORLD);
		float ring = 0.0;
		for (int i = 0; i < 3; i++) {
			float d = length(p.xz - steps_[i].xy), t = steps_[i].z;
			if (t < 1.2) { ring += steps_[i].w * (1.0 - t / 1.2) * sin((d - t * 1.7) * 26.0) * smoothstep(0.30, 0.0, abs(d - t * 1.7)); }
		}
		vec3 m = normalize(vec3(v.x + (hand.g - 0.5) * 0.035 + ring * 0.10, -v.y, v.z + (hand.b - 0.5) * 0.03));
		vec3 deep = o * 0.30;
		for (int i = 0; i < 5; i++) { // the flames, drawn out toward him, and the red wall behind them
			vec3 d = CANDLE[i] - p;
			float far = length(d);
			vec2 off = vec2(length(cross(normalize(vec3(d.x, 0.0, d.z)), normalize(vec3(m.x, 0.0, m.z)))), abs(m.y - d.y / far)) * far;
			float ahead = step(0.0, dot(m.xz, d.xz));
			float is = candles[i] * ahead;
			deep = mix(deep, vec3(0.36, 0.030, 0.026), min(is, 1.0) * (1.0 - edge(1.25, length(off * vec2(1.0, 0.75)) + 0.5 * hand.r)));
			deep = mix(deep, vec3(1.0, 0.55, 0.20), min(is, 1.0) * (1.0 - edge(0.15, off.x + 0.06 * hand.r)) * (1.0 - edge(0.34, off.y)));
		}
		if (m.z > 0.01 && p.z < 13.0) { // the gate
			vec2 q = p.xy + m.xy * (13.0 - p.z) / m.z - vec2(1.5, 0.0);
			float top = 1.9 + 1.1 * sqrt(max(1.0 - q.x * q.x / 1.69, 0.0));
			float hole = (1.0 - edge(1.27, abs(q.x))) * (1.0 - edge(top, q.y));
			float bar = mix(edge(0.12, 0.5 - abs(fract((q.x + 1.25) / 0.277) - 0.5)), 1.0, swung);
			float at_ = (q.y / 3.0) * 0.55 + 0.45 * (1.0 - smoothstep(0.2, 1.25, abs(q.x))) + 0.45 * (hand.r - 0.5) + 0.25 * (texture(paint, vec2(p.x * 1.3, p.z * 0.10)).g - 0.5); // brightest in its middle, and torn by the wet
			vec3 glow = mix(vec3(0.13, 0.15, 0.16), vec3(0.34, 0.39, 0.41), edge(0.38, at_));
			glow = mix(glow, vec3(0.66, 0.73, 0.75), edge(0.74, at_));
			deep = mix(deep, mix(vec3(0.010, 0.007, 0.009), glow, pale * bar), hole);
		}
		if (m.z < -0.01 && p.z > 0.0) { // and the lift
			vec2 q = p.xy + m.xy * (0.0 - p.z) / m.z;
			deep = mix(deep, vec3(0.34, 0.35, 0.35), cage * step(abs(q.x), 1.1) * step(q.y, 2.5));
		}
		if (eyes.w > 0.0) {
			vec3 d = eyes.xyz - wp;
			float far = length(d);
			vec3 side = normalize(vec3(-d.z, 0.0, d.x));
			vec3 q = m * far - d;
			vec2 e = vec2(abs(dot(q, side)) - 0.035, q.y);
			float a = max(0.024, far * 0.004);
			deep = mix(deep, vec3(0.95, 0.10, 0.04), eyes.w * (1.0 - edge(a, length(e * vec2(1.0, 0.6)))) * step(0.0, dot(m, d)));
		}
		deep += vec3(0.20, 0.10, 0.10) * edge(0.35, ring);
		o = mix(o, deep, in_);
		o = mix(o, INK, (1.0 - smoothstep(0.012, 0.030 + fwidth(wet), abs(wet))) * 0.95); // its edge, in ink
		o += vec3(0.16, 0.06, 0.055) * (1.0 - smoothstep(0.004, 0.010 + fwidth(wet), abs(wet - 0.055))) * step(0.5, big.g + 0.3 * hand.r) * edge(0.06, red + grey + white);
	}
	o = mix(o, c * vec3(2.35, 1.95, 1.72) * (0.82 + 0.30 * edge(0.5, hand.r)), by_win(p, vec3(0.0, 1.0, 0.0)));
	float s = sparks(p, vec3(0.0, 1.0, 0.0));
	o += c * vec3(1.0, 0.34, 0.20) * (0.28 * edge(0.16, s) + 0.6 * edge(0.46, s)) * step(0.001, flash);
	o = misty(o, p, hand.r * 0.6 + big.g * 0.4);
	float dark = 0.0;
	for (int i = 0; i < 5; i++) {
		vec2 d = wp.xz - folk[i].xz;
		dark = max(dark, folk[i].w * (1.0 - edge(0.34, length(d) + 0.05 * hand.r)) * step(abs(wp.y - folk[i].y), 0.3));
	}
	ALBEDO = o * (1.0 - 0.88 * dark);
}
