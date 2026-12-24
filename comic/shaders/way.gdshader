shader_type spatial;
// The road he rides on, wet: asphalt, then the steel plates and rails of the bridge, then the city's. It holds the red
// sky, the lamps, the cars' lights and his own. UV: metres across (his left is +) and along; NORMAL: which way it runs.
render_mode unshaded, cull_disabled;
#define OWN_LIGHT
#include "res://shaders/street.gdshaderinc"
#include "res://shaders/ride_light.gdshaderinc"
uniform vec4 autos[8]; // cars: across, along, which way (+1 as he), 1 if there (up to 2: how solid it is)
uniform vec4 him = vec4(0.0, 0.0, 0.0, 0.0); // across, along, lean, speed 0..1
varying vec3 p;
varying vec3 run;
void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	run = NORMAL;
	way = UV;
}

vec3 mirrored(vec3 r, vec3 hand, bool bridge, bool city) { // r: across, up, along
	float az = dot(normalize(r.xz * mat2(vec2(run.z, run.x), vec2(-run.x, run.z))), normalize(MOON.xz));
	vec3 c = mix(vec3(0.090, 0.040, 0.048), vec3(0.285, 0.070, 0.075), smoothstep(-0.2, 0.9, az));
	c = mix(c, vec3(0.50, 0.110, 0.110), edge(0.965, az + (hand.r - 0.5) * 0.030));
	c = mix(c, vec3(0.86, 0.300, 0.270), edge(0.9915, az + (hand.g - 0.5) * 0.012) * edge(0.34, hand.g));
	float s = sign(r.x), ax = max(abs(r.x), 1e-4);
	if (city) { // black fronts, lit panes
		float t = (11.5 - s * way.x) / ax;
		float y = r.y * t, z = way.y + r.z * t;
		float house = step(y, 14.0 + 5.0 * step(0.5, fract(floor(z / 12.0) * 0.37 + s * 0.2))) * smoothstep(200.0, 90.0, t);
		vec3 w = vec3(0.062, 0.044, 0.052);
		float low = step(y, 2.9) * step(0.35, fract(floor(z / 12.0) * 0.618 + s * 0.3));
		w += HOT * 0.62 * low * edge(0.2, hand.r) * step(0.12, fract(z / 4.0));
		c = mix(c, w, house);
	} else if (bridge) { // the ironwork: slanting bars
		float t = (7.6 - s * way.x) / ax;
		float y = r.y * t, z = way.y + r.z * t;
		float q = abs(fract(z / 12.0) - 0.5) * 2.0;
		float bar = step(abs(q - y / 7.5), 0.10) + step(0.90, q) + step(abs(y - 7.6), 0.35) + step(abs(y - 0.95), 0.16);
		c = mix(c, vec3(0.030, 0.022, 0.028), clamp(bar, 0.0, 1.0) * step(y, 8.0) * smoothstep(120.0, 40.0, t));
	}
	float t2 = (6.3 - s * way.x) / ax; // the lamps, drawn long
	float z2 = way.y + r.z * t2, y2 = r.y * t2;
	float off = abs(to_lamp(z2, s)) + (hand.g - 0.5) * 0.5;
	c += vec3(0.80, 0.64, 0.48) * (1.0 - edge(0.36, off)) * smoothstep(5.0, 7.6, y2) * (1.0 - smoothstep(9.4, 12.5, y2));
	return c;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	float far = length(eye - p);
	vec2 q = way;
	float ax = abs(q.x);
	bool bridge = q.y > parts.x && q.y < parts.y;
	bool city = q.y >= parts.y;
	float fast = him.w;
	vec3 hand = texture(paint, q * 0.23).rgb;
	vec3 big = texture(paint, q * vec2(0.047, 0.031)).rgb;
	vec3 streaks = texture(paint, q * vec2(0.42, 0.028)).rgb; // drawn out along it
	vec3 v = normalize(p - eye);
	vec3 l = lamps_at(q, 0.0, vec3(0.0, 1.0, 0.0));
	float lamp = l.r + (hand.r - 0.5) * 0.10;
	float s1 = edge(0.20, lamp), s2 = edge(0.42, lamp), s3 = edge(0.68, lamp);
	float strokes = hatch((q.x * 1.6 + q.y * 0.35) * 5.0 + hand.g * 0.4, smoothstep(0.12, 0.44, lamp));
	float lit = 0.42 + 0.26 * s1 * max(strokes, s2) + 0.32 * s2 + 0.28 * s3;
	vec3 lightc = mix(vec3(0.84, 0.92, 1.14), vec3(1.05, 1.02, 0.96), s2);
	vec3 base = vec3(0.106, 0.098, 0.112);
	float line = 0.0, wet;
	vec3 white = vec3(0.330, 0.300, 0.290);
	float px = fwidth(q.x), py = fwidth(q.y);
	float worn = step(0.26, hand.b * 0.5 + hand.g * 0.5);
	if (ax > 7.22) { // beside it
		if (city) { // pavement
			base = vec3(0.235, 0.215, 0.230);
			vec2 g = vec2(ax - 7.5, q.y) / vec2(1.7, 1.6), f = fract(g), w = fwidth(g);
			base *= 0.80 + 0.40 * texture(paint, floor(g) * 0.137).r;
			line = max(1.0 - smoothstep(0.012, 0.012 + 1.6 * w.x, f.x), 1.0 - smoothstep(0.012, 0.012 + 1.6 * w.y, f.y)) * (1.0 - smoothstep(0.1, 0.4, max(w.x, w.y)));
			line = max(line, 1.0 - smoothstep(0.05, 0.05 + 1.5 * px, abs(ax - 7.28)));
			wet = edge(0.62, hand.r * 0.45 + big.r * 0.55) * 0.5;
		} else { // stony ground with torn grass
			base = mix(vec3(0.085, 0.070, 0.072), vec3(0.125, 0.110, 0.095), edge(0.52, hand.r));
			base *= 0.7 + 0.6 * edge(0.45, streaks.g);
			float blade = texture(paint, q * vec2(0.9, 0.7)).g;
			line = edge(0.66, blade) * 0.8 * (1.0 - smoothstep(20.0, 50.0, far));
			wet = edge(0.70, big.r * 0.7 + hand.r * 0.3) * smoothstep(20.0, 9.0, ax);
		}
	} else if (bridge) { // plates across, two pairs of rails along
		base = vec3(0.128, 0.124, 0.142);
		vec2 g = vec2(q.x / 1.8 + 0.5, q.y / 3.0 + 0.5 * mod(floor(q.x / 1.8 + 0.5), 2.0)), f = fract(g), w = fwidth(g);
		base *= 0.72 + 0.55 * texture(paint, floor(g) * 0.173).r;
		line = max(1.0 - smoothstep(0.014, 0.014 + 1.5 * w.x, f.x), (1.0 - smoothstep(0.011, 0.011 + 1.5 * w.y, f.y)) * (1.0 - smoothstep(0.08, 0.35, w.y)));
		vec2 rv = (abs(f - 0.5) - vec2(0.44, 0.40)) * vec2(1.8, 3.0); // rivets
		line = max(line, (1.0 - smoothstep(0.022, 0.03, length(rv))) * (1.0 - smoothstep(6.0, 14.0, far)));
		for (int i = 0; i < 2; i++) {
			float r = abs(ax - (i == 0 ? 0.42 : 1.86));
			float rail = 1.0 - smoothstep(0.050, 0.050 + px, r);
			base = mix(base, vec3(0.42, 0.41, 0.44) * (0.6 + 0.6 * edge(0.45, streaks.g)), rail);
			line = max(line * (1.0 - rail), 1.0 - smoothstep(0.022, 0.022 + px, abs(r - 0.085)));
		}
		wet = edge(0.40, big.r * 0.45 + hand.r * 0.15 + streaks.g * 0.40);
	} else {
		float m = 1.0 - smoothstep(0.055, 0.055 + px, abs(ax - 0.13)); // two lines in the middle
		vec3 mark = vec3(0.40, 0.30, 0.13);
		float dash = step(fract(q.y / 9.0), 0.40);
		float side = (1.0 - smoothstep(0.055, 0.055 + px, abs(ax - 3.3))) * dash;
		side = max(side, 1.0 - smoothstep(0.06, 0.06 + px, abs(ax - 6.75)));
		base = mix(base, mark, m * worn);
		base = mix(base, white, side * worn);
		float crack = abs(texture(paint, q * 0.055 + 0.11).r - 0.48 + 0.06 * (hand.b - 0.5));
		line = max(line, (1.0 - smoothstep(0.003, 0.003 + fwidth(crack), crack)) * step(0.45, big.r) * (1.0 - smoothstep(9.0, 24.0, far)) * 0.7);
		wet = edge(0.50, big.r * 0.50 + hand.r * 0.16 + streaks.g * 0.34);
	}
	float wash = 0.78 + 0.26 * edge(0.46, hand.r) + 0.20 * edge(0.60, streaks.r) - 0.20 * edge(0.60, streaks.g);
	vec3 c = base * wash * lit * lightc * 1.5;
	vec3 side = vec3(run.z, 0.0, -run.x);
	vec3 n = normalize(vec3((streaks.r - 0.5) * 0.05, 1.0, (big.g - 0.5) * 0.02));
	vec3 r = reflect(vec3(dot(v, side), v.y, dot(v, run)), n);
	r.y = max(r.y, 0.004);
	float graz = pow(1.0 - clamp(-v.y, 0.0, 1.0), 4.0);
	vec3 m = mirrored(r, vec3(hand.r, streaks.g, hand.b), bridge, city);
	float how = mix(0.22, bridge ? 0.80 : 0.92, wet) * mix(0.20, 1.0, graz) * (ax > 7.22 ? 0.45 : 1.0);
	c = mix(c * (1.0 - 0.45 * wet), max(c * 0.4, m * 1.05), how);
	c = mix(c, vec3(0.020, 0.013, 0.018), clamp(line, 0.0, 1.0) * (1.0 - 0.45 * wet));
	// fast: strokes of ink and light run past, near him
	float run_ = texture(paint, vec2(q.x * 1.9, q.y * 0.012)).g;
	c *= 1.0 - 0.55 * fast * edge(0.60, run_) * smoothstep(26.0, 3.0, far);
	c += vec3(0.10, 0.085, 0.095) * fast * edge(0.70, texture(paint, vec2(q.x * 1.3 + 0.4, q.y * 0.010)).r) * smoothstep(24.0, 3.0, far);
	// his headlamp lies on it
	vec3 h = headlight(p, vec3(0.0, 1.0, 0.0));
	c += h * (0.16 + base * 0.9 + 0.25 * wet * edge(0.45, streaks.g)) * (0.55 + 0.45 * wash);
	float dark = 0.0;
	for (int i = 0; i < 8; i++) {
		if (autos[i].w > 0.5) {
			vec2 d = (q - autos[i].xy) * vec2(1.0, autos[i].z);
			dark = max(dark, (1.0 - edge(0.92, abs(d.x))) * (1.0 - edge(2.45, abs(d.y))) * max(autos[i].w - 1.0, smoothstep(3.4, 7.0, length(p - eye)))); // (it fades with the car)
			float a = d.y - 2.3;
			if (a > 0.0 && a < 24.0) {
				float b = min(abs(d.x - 0.65), abs(d.x + 0.65)) - a * 0.040;
				float on = (1.0 - edge(0.34, b + 0.25 * hand.g)) * smoothstep(24.0, 3.0, a);
				c += vec3(0.36, 0.30, 0.22) * floor(on * 3.0 + 0.55 * hand.r + 0.2) / 3.0 * (0.6 + 0.7 * wet);
			}
			a = -d.y - 2.45;
			if (a > 0.0 && a < 12.0) {
				c += HOT * 0.42 * (1.0 - edge(0.30, min(abs(d.x - 0.6), abs(d.x + 0.6)) + 0.25 * hand.g)) * smoothstep(12.0, 0.0, a) * (0.4 + 0.8 * wet);
			}
		}
	}
	vec2 o = (q - him.xy) * vec2(1.0, 1.0); // and he throws his shadow
	dark = max(dark, step(0.001, abs(him.y)) * (1.0 - smoothstep(0.72, 1.12, length(vec2((o.x + him.z * 0.5) / 0.33, o.y / 1.25)) + (hand.g - 0.5) * 0.25)) * 0.9);
	c *= 1.0 - 0.93 * dark;
	ALBEDO = night(c, p, eye);
}
