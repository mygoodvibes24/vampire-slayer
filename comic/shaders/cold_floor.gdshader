shader_type spatial;
// The floor behind the staff door: tiles with thin broken joints, wet here and there; the pools of the lamps; under everybody's
// feet it is dark.
render_mode unshaded, cull_back;
#include "res://shaders/cold.gdshaderinc"
uniform sampler2D paint : filter_linear_mipmap, repeat_enable;
uniform vec4 folk[5]; // place of the feet, w: how dark
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 p = wp - at;
	bool cold = p.z > -0.15;
	vec2 b = p.xz / (cold ? 0.90 : 0.50), f = fract(b), w = fwidth(b), id = floor(b);
	vec3 hand = texture(paint, p.xz * 0.23).rgb, big = texture(paint, p.xz * 0.061 + 0.3).rgb;
	float seen = 1.0 - smoothstep(0.15, 0.5, max(w.x, w.y));
	vec3 c = (cold ? vec3(0.50, 0.56, 0.61) : vec3(0.36, 0.38, 0.40)) * (1.0 - 0.14 * h2(id) * seen);
	if (!cold) { c *= 1.0 - 0.45 * step(0.5, fract((id.x + id.y) * 0.5)); }
	float wet = edge(0.57, big.r * 0.7 + 0.3 * hand.r);
	c *= 1.0 - 0.30 * wet;
	vec3 l = lit_at(p, vec3(0.0, 1.0, 0.0));
	float lit = l.x + (hand.r - 0.5) * 0.10 + (big.r - 0.5) * 0.10;
	vec3 o = c * (vec3(0.060, 0.072, 0.105) + vec3(0.19, 0.225, 0.28) * edge(0.13, lit) + vec3(0.27, 0.31, 0.35) * edge(0.40, lit) + vec3(0.34, 0.36, 0.36) * edge(0.80, lit));
	// the lamps again in what is wet
	vec3 v = normalize(wp - CAMERA_POSITION_WORLD);
	vec3 r = vec3(v.x, -v.y, v.z);
	if (cold) {
		for (int i = 0; i < 3; i++) {
			vec3 to = normalize(vec3(1.9, 2.72, 1.6 + 2.7 * float(i)) - p);
			o += vec3(0.42, 0.52, 0.60) * lamps[i] * edge(0.966, dot(r, to) + 0.025 * (hand.g - 0.5)) * (0.25 + 0.75 * wet);
		}
	}
	o += c * vec3(0.10, 1.0, 0.42) * (0.20 * edge(0.10, l.y) + 0.35 * edge(0.30, l.y));
	o += c * vec3(0.25, 0.62, 1.0) * (0.25 * edge(0.10, l.z) + 0.60 * edge(0.34, l.z) + 0.8 * edge(0.9, l.z));
	vec2 j = 1.0 - smoothstep(vec2(0.012), vec2(0.012) + 1.4 * w, min(f, 1.0 - f));
	o = mix(o, INK, max(j.x, j.y) * seen * step(cold ? 0.56 : 0.48, hand.g * 0.5 + big.b * 0.5 + 0.1) * 0.70);
	o = mix(o, vec3(0.012, 0.016, 0.024), night);
	float s = sparks(p, vec3(0.0, 1.0, 0.0));
	o += c * vec3(1.0, 0.72, 0.40) * (0.35 * edge(0.10, s) + 0.6 * edge(0.40, s)) * step(0.001, flash);
	float dark = 0.0;
	for (int i = 0; i < 5; i++) {
		vec2 d = wp.xz - folk[i].xz;
		dark = max(dark, folk[i].w * (1.0 - edge(0.34, length(d) + 0.05 * hand.r)) * step(abs(wp.y - folk[i].y), 0.3));
	}
	ALBEDO = o * (1.0 - 0.88 * dark);
}
