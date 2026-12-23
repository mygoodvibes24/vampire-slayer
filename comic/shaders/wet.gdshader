shader_type spatial;
// The ground of Merrow Street after rain: dark asphalt with puddles that hold the moon, the lit windows, the lamps and
// whoever stands there; flagged pavements; pools of light under the lamps; the shadows people throw away from the moon.
render_mode unshaded;
#include "res://shaders/street.gdshaderinc"
uniform vec4 folk[5]; // place of the feet, w: how dark
uniform vec4 autos[8]; // cars that drive: x, z, which way (+1, -1), 1 if there
varying vec3 p;
void vertex() { p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

// what a mirror lying there would show
vec3 mirrored(vec3 r, vec3 hand, float blur) {
	float s = sign(r.x);
	float t = (s * 13.0 - p.x) / (abs(r.x) < 1e-4 ? 1e-4 * s : r.x);
	float y = p.y + r.y * t, z = p.z + r.z * t;
	float az = dot(normalize(r.xz), normalize(MOON.xz));
	// the sky: a broad red road of light under the moon
	vec3 c = mix(vec3(0.105, 0.045, 0.052), vec3(0.300, 0.078, 0.082), smoothstep(-0.2, 0.9, az));
	float road = edge(0.9925, az + (hand.g - 0.5) * 0.010);
	c = mix(c, vec3(0.52, 0.115, 0.115), edge(0.972, az + (hand.r - 0.5) * 0.030));
	c = mix(c, vec3(0.86, 0.330, 0.310), road * edge(0.30, hand.g));
	// or a house before it (its black front, its lit panes)
	float roof = 16.5 + 5.0 * step(0.5, fract(sin(floor(z / 11.0) * 12.7 + s) * 43.7));
	float house = step(y, roof) * step(abs(z), 400.0) * smoothstep(240.0, 120.0, t);
	// Canal Street, open to the sky: its edge torn and drawn out by the wet, the more the farther the wall
	float torn = 1.4 + 0.16 * min(t, 60.0);
	float open = abs(z + 56.0) - 9.0 + torn * (1.5 * (hand.g - 0.5) + 1.1 * (hand.r - 0.5));
	house *= 0.45 * smoothstep(-0.9 * torn, 0.2 * torn, open) + 0.55 * smoothstep(-0.25 * torn, 0.9 * torn, open);
	vec3 l = light_at(s > 0.0 ? 0.0 : 1.0, y * (1.0 - 0.0 * blur), z);
	vec3 w = vec3(0.070, 0.050, 0.058) + HOT * 0.66 * edge(0.28, l.b) + HOT * 0.10 * l.g;
	w = mix(w, vec3(0.270, 0.080, 0.085), smoothstep(30.0, 120.0, t) * 0.85);
	c = mix(c, w, house);
	// the lamps, drawn long
	float t2 = (s * 7.9 - p.x) / (abs(r.x) < 1e-4 ? 1e-4 * s : r.x);
	if (t2 > 0.0) {
		float z2 = p.z + r.z * t2, y2 = p.y + r.y * t2;
		float first = s > 0.0 ? -84.0 : -98.0;
		float at = first + 28.0 * floor((z2 - first) / 28.0 + 0.5);
		float off = abs(z2 - at) + (hand.g - 0.5) * 0.5;
		float on = step(1.0, abs(at + 56.0)) * step(abs(at + 14.0), 85.0);
		c += vec3(0.80, 0.64, 0.52) * on * (1.0 - edge(0.34, off)) * smoothstep(5.0, 7.6, y2) * (1.0 - smoothstep(9.4, 12.5, y2));
	}
	// whoever stands there
	for (int i = 0; i < 5; i++) {
		vec2 d = folk[i].xz - p.xz;
		float k = dot(d, r.xz) / max(dot(r.xz, r.xz), 1e-5);
		float off = length(d - r.xz * k);
		float high = r.y * k;
		if (k > 0.0 && folk[i].w > 0.05) {
			c = mix(c, vec3(0.032, 0.020, 0.026), (1.0 - edge(0.23 + 0.05 * hand.g - 0.10 * step(1.45, high), off)) * step(high, 1.78));
		}
	}
	return c;
}

// somebody's shadow, thrown toward the walker by the moon behind: legs, coat, head
float thrown(vec2 at, vec2 feet) {
	vec2 way = -normalize(MOON.xz + vec2(0.10, 0.0));
	vec2 d = at - feet;
	float a = dot(d, way) / 1.55, b = abs(dot(d, vec2(-way.y, way.x)));
	float s = (1.0 - edge(0.085, abs(b - 0.11))) * step(-0.05, a) * step(a, 0.62);
	s = max(s, (1.0 - edge(mix(0.34, 0.17, smoothstep(0.35, 1.0, a)), b)) * step(0.36, a) * step(a, 1.02));
	s = max(s, (1.0 - edge(mix(0.17, 0.30, smoothstep(1.0, 1.12, a)), b)) * step(1.0, a) * step(a, 1.44));
	return max(s, 1.0 - edge(0.135, length(vec2(b, (a - 1.60) * 1.0))));
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	float far = length(eye - p);
	vec2 q = p.xz;
	vec3 hand = texture(paint, q * 0.23).rgb;
	vec3 big = texture(paint, q * vec2(0.047, 0.031)).rgb;
	vec3 streaks = texture(paint, q.yx * vec2(0.06, 0.24)).rgb;
	bool cross_ = abs(p.z + 56.0) < 9.0;
	bool walk = abs(p.x) > 9.0 && !cross_;
	vec3 l = light_at(2.0, clamp(p.x, -12.6, 12.6) + 12.8, p.z);
	l.b *= step(abs(p.x), 12.9);
	if (abs(p.x) > 13.0) { l.rg *= smoothstep(24.0, 13.0, abs(p.x)); }
	vec3 v = normalize(p - eye);
	if (abs(dFdx(p.y)) + abs(dFdy(p.y)) > 0.0005) { // the kerb's face
		float e = fract((abs(p.x) < 9.1 ? p.z : p.x) / 1.1);
		ALBEDO = night(mix(vec3(0.115, 0.105, 0.115) * (0.6 + 1.4 * l.r) + HOT * 0.10 * l.g, vec3(0.02), step(e, 0.02) * step(far, 12.0)), p, eye);
	} else {
	// --- how dark the ground is
	float lamp = l.r + (hand.r - 0.5) * 0.10;
	float s1 = edge(0.24, lamp), s2 = edge(0.46, lamp), s3 = edge(0.70, lamp);
	float strokes = hatch((q.x * 0.55 + q.y) * 5.0 + hand.g * 0.8, smoothstep(0.14, 0.46, lamp));
	float lit = 0.40 + 0.26 * s1 * max(strokes, s2) + 0.32 * s2 + 0.30 * s3;
	vec3 lightc = mix(vec3(0.86, 0.94, 1.15), vec3(1.03, 1.02, 1.00), s2);
	vec3 base;
	float line = 0.0, wet;
	if (walk) {
		base = vec3(0.245, 0.225, 0.240);
		vec2 g = vec2(abs(p.x) - 9.32, p.z) / vec2(1.84, 1.6), f = fract(g), w = fwidth(g);
		float one = texture(paint, floor(g) * 0.137).r;
		base *= 0.80 + 0.40 * one;
		line = max(1.0 - smoothstep(0.010, 0.010 + 1.6 * w.x, f.x), 1.0 - smoothstep(0.011, 0.011 + 1.6 * w.y, f.y)) * (1.0 - smoothstep(0.1, 0.4, max(w.x, w.y)));
		float kerb = abs(p.x) - 9.0; // its edge stone
		if (kerb < 0.32) {
			base = vec3(0.285, 0.262, 0.276);
			float e = fract(p.z / 1.1), ew = fwidth(p.z / 1.1);
			line = (1.0 - smoothstep(0.018, 0.018 + 1.6 * ew, e)) * (1.0 - smoothstep(0.1, 0.4, ew));
		}
		float kw = fwidth(p.x);
		line = max(line, 1.0 - smoothstep(0.018, 0.018 + 1.5 * kw, abs(kerb - 0.32)));
		// cracks
		float crack = abs(texture(paint, q * 0.085 + 0.37).r - 0.5 + 0.05 * (hand.b - 0.5));
		line = max(line, (1.0 - smoothstep(0.0035, 0.0035 + fwidth(crack), crack)) * step(0.55, big.r) * (1.0 - smoothstep(9.0, 20.0, far)) * 0.8);
		wet = edge(0.66, hand.r * 0.45 + big.r * 0.55);
	} else {
		base = vec3(0.106, 0.098, 0.112);
		float ax = abs(p.x);
		float worn = step(0.30, hand.b * 0.5 + hand.g * 0.5);
		vec3 white = vec3(0.300, 0.275, 0.275);
		if (!cross_) {
			float dash = step(fract(p.z / 9.0), 0.36);
			float px = fwidth(p.x);
			float m = (1.0 - smoothstep(0.06, 0.06 + px, abs(ax - 0.13))) + (1.0 - smoothstep(0.055, 0.055 + px, abs(ax - 3.3))) * dash;
			// the crossing for people at Canal Street
			float d = abs(p.z + 56.0) - 9.0;
			m = d < 4.6 ? 0.0 : m;
			m = max(m, step(1.2, d) * step(d, 3.8) * step(fract(p.x / 1.1), 0.5) * step(ax, 8.4));
			m = max(m, step(4.4, d) * step(d, 4.75) * step(ax, 8.6));
			base = mix(base, white, clamp(m, 0.0, 1.0) * worn);
		}
		// gutters, an iron lid, a drain at the kerb
		float gutter = 9.0 - ax;
		if (!cross_) {
			line = max(line, 1.0 - smoothstep(0.02, 0.02 + fwidth(ax) * 1.5, abs(gutter - 0.03)));
			vec2 dr = vec2(gutter - 0.34, abs(fract((p.z + 6.0 * sign(p.x)) / 34.0 + 0.5) - 0.5) * 34.0);
			if (abs(dr.x) < 0.27 && dr.y < 0.48) {
				base = vec3(0.165, 0.155, 0.170);
				float t = fract(dr.y / 0.12);
				line = max(line, step(0.42, t) * step(abs(dr.x), 0.21) * step(dr.y, 0.42));
				line = max(line, step(0.25, abs(dr.x)));
			}
			line = max(line, step(dr.y, 0.50) * step(0.48, dr.y) * step(abs(dr.x), 0.29));
			vec2 lid = vec2(p.x + 1.9 * sign(p.x), (fract(p.z / 21.0 + 0.27 + 0.4 * step(0.0, p.x)) - 0.5) * 21.0);
			lid.x = ax - 5.6;
			float r = length(lid);
			if (r < 0.42) {
				base = vec3(0.130, 0.122, 0.135);
				line = max(line, step(0.55, fract(r / 0.105)) * step(r, 0.36));
				line = max(line, step(0.385, r));
			}
		}
		float crack = abs(texture(paint, q * 0.055 + 0.11).r - 0.48 + 0.06 * (hand.b - 0.5));
		line = max(line, (1.0 - smoothstep(0.003, 0.003 + fwidth(crack), crack)) * step(0.45, big.r) * (1.0 - smoothstep(9.0, 24.0, far)) * 0.7);
		wet = edge(0.535, big.r * 0.62 + hand.r * 0.24 + streaks.g * 0.14 + 0.10 * smoothstep(1.2, 0.2, gutter));
	}
	float wash = 0.78 + 0.26 * edge(0.46, hand.r) + 0.18 * edge(0.76, hand.r) - 0.18 * edge(0.68, streaks.g);
	vec3 c = base * wash * lit * lightc * 1.55;
	float redl = l.g * (0.8 + 0.4 * hand.r);
	vec3 redlight = HOT * (0.10 * edge(0.18, redl) + 0.20 * edge(0.36, redl) + 0.34 * edge(0.62, redl));
	c += redlight * (0.25 + 2.2 * base.r) * (walk ? 0.45 : 1.2);

	// --- the wet: whole mirrors in puddles, a drawn-out shine on the rest
	vec3 n = normalize(vec3((hand.r - 0.5) * 0.016, 1.0, (big.g - 0.5) * 0.02));
	vec3 r = reflect(v, n);
	r.y = max(r.y, 0.004);
	float graz = pow(1.0 - clamp(-v.y, 0.0, 1.0), 4.0);
	vec3 m = mirrored(r, vec3(hand.r, streaks.g, hand.b), wet);
	float how = mix(walk ? 0.06 : 0.24, walk ? 0.30 : 0.92, wet) * mix(0.22, 1.0, graz);
	c = mix(c * (1.0 - 0.45 * wet), max(c * 0.4, m * 1.05), how);
	// the puddle's edge catches light
	float shore = big.r;
	c = mix(c, vec3(0.020, 0.013, 0.018), clamp(line, 0.0, 1.0) * (1.0 - 0.55 * wet * (walk ? 0.0 : 1.0)));

	// --- what stands on it
	float under = max(l.b, 0.0);
	c *= 1.0 - 0.80 * edge(0.55, under + 0.10 * (hand.g - 0.5)) - 0.12 * edge(0.25, under);
	float dark = 0.0;
	for (int i = 0; i < 5; i++) {
		float near = step(abs(p.y - folk[i].y), 0.3) * folk[i].w;
		dark = max(dark, near * (1.0 - edge(0.34, length(q - folk[i].xz) + 0.05 * hand.g)));
		dark = max(dark, near * 0.86 * thrown(q + (hand.rg - 0.5) * 0.03, folk[i].xz));
	}
	for (int i = 0; i < 8; i++) {
		if (autos[i].w > 0.5) {
			vec2 d = (q - autos[i].xy) * vec2(1.0, autos[i].z);
			dark = max(dark, (1.0 - edge(0.92, abs(d.x))) * (1.0 - edge(2.45, abs(d.y))));
			// its lamps on the wet road before it
			float a = d.y - 2.3;
			if (a > 0.0 && a < 17.0) {
				float b = min(abs(d.x - 0.65), abs(d.x + 0.65)) - a * 0.085;
				float beam = (1.0 - edge(0.42, b + 0.25 * hand.g)) * smoothstep(17.0, 3.0, a);
				c += vec3(0.27, 0.235, 0.19) * floor(beam * 3.0 + 0.55 * hand.r + 0.2) / 3.0 * (0.4 + 0.9 * wash * 0.6);
			}
			a = -d.y - 2.45;
			if (a > 0.0 && a < 7.0) {
				c += HOT * 0.22 * (1.0 - edge(0.30, min(abs(d.x - 0.6), abs(d.x + 0.6)) + 0.25 * hand.g)) * smoothstep(7.0, 0.0, a);
			}
		}
	}
	c *= 1.0 - 0.93 * dark;
	ALBEDO = night(c, p, eye);
	}
}
