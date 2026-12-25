shader_type spatial;
// The rooms of The Lantern in ink (make/club/club.py): black, red, and one cold violet. The hall has three warm lamps; the
// room is lit from its stage, from behind its bottles and from the bright floor, all else is nearly black.
// Every wall is seen from inside only: a camera that has to stand behind one looks through it.
render_mode unshaded, cull_back;
#include "res://shaders/club.gdshaderinc"
uniform sampler2D paint : filter_linear_mipmap, repeat_enable; // r washes, g dry brush, b spatter
uniform float glow = 0.0; // behind Vesper, while she stands there
uniform vec3 staff_lamp = vec3(1.0, 0.10, 0.07);
varying vec3 wn;
varying vec3 p;
varying flat float kind;
varying vec3 tone;
varying vec3 own; // where it is on the thing itself
void vertex() {
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - at;
	own = VERTEX;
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
	vec3 eye = CAMERA_POSITION_WORLD - at;
	vec3 v = normalize(p - eye);
	float far = length(p - eye);
	int k = int(kind + 0.5);
	vec3 an = abs(n);
	vec2 u = an.x > 0.6 ? p.zy : (an.z > 0.6 ? p.xy : p.xz);
	vec3 hand = texture(paint, u * 0.31 + n.xz * 0.37).rgb;
	vec3 big = texture(paint, u * 0.071 + n.zx * 0.21).rgb;
	vec3 c = tone;
	float line = 0.0, self = 0.0, behind = 0.0;
	bool hall = p.z < -0.28;
	vec3 o = vec3(0.0);
	// ---- what it is
	if (k == 25 && !hall) { // brick, seen only where light falls
		vec2 b = vec2(u.x / 0.46 + 0.5 * mod(floor(u.y / 0.155), 2.0), u.y / 0.155);
		vec2 f = fract(b), w = fwidth(b);
		float seen = (1.0 - smoothstep(0.15, 0.6, w.y)) * step(0.46, big.r);
		c *= mix(1.0, 0.72 + 0.56 * h2(floor(b)), seen);
		line = max(1.0 - smoothstep(0.05, 0.05 + w.x * 1.5, f.x), 1.0 - smoothstep(0.11, 0.11 + w.y * 1.5, f.y)) * seen * 0.7;
	} else if (k == 24) {
		if (hall) { // a runner with a border, worn in the middle
			float side = abs(p.x);
			c = tone * (0.85 + 0.35 * edge(0.52, hand.g));
			c = mix(c, vec3(0.30, 0.20, 0.09), (1.0 - edge(0.03, abs(side - 1.28))) * 0.9);
			c *= side > 1.42 ? 0.35 : 1.0;
			vec2 q = abs(fract(p.xz * vec2(1.25, 1.25)) - 0.5);
			c *= 1.0 - 0.32 * (1.0 - edge(0.09, abs(q.x + q.y - 0.36))) * step(side, 1.2);
		} else {
			c *= 0.8 + 0.5 * edge(0.55, big.r);
		}
	} else if (k == 21) {
		float across = an.y > 0.6 ? p.x : (an.x > 0.6 ? p.z : p.x), along = an.y > 0.6 ? p.z : p.y;
		float g = texture(paint, vec2(across * 1.6, along * 0.15)).g;
		c *= 0.80 + 0.40 * edge(0.5, g);
	}
	// ---- the light
	if (hall) {
		float lit = 0.0;
		vec3 lamps[3] = {vec3(1.80, 2.12, -12.3), vec3(-1.80, 2.12, -8.6), vec3(1.80, 2.12, -3.6)};
		for (int i = 0; i < 3; i++) {
			vec3 l = lamps[i] - p;
			float d = length(l);
			float flat_ = (an.x > 0.6 && l.x * n.x < 0.3) ? 0.55 : clamp(dot(n, l / d), 0.0, 1.0) * 0.85 + 0.15 * step(0.0, dot(n, l));
			lit += flat_ * 1.25 / (1.0 + d * d * 0.55);
		}
		lit += (hand.r - 0.5) * 0.14 * step(0.02, lit);
		float s1 = edge(0.13, lit), s2 = edge(0.33, lit), s3 = edge(0.66, lit);
		float strokes = hatch((u.x * 0.8 + u.y) * 13.0 + hand.g * 0.3, smoothstep(0.06, 0.32, lit));
		o = c * vec3(1.0, 0.62, 0.42) * (0.10 + 0.55 * s1 * max(strokes, s2) + 0.65 * s2 + 0.85 * s3);
		// red comes in under the curtain
		o += c * RED * 0.9 * edge(0.35, smoothstep(-6.0, -0.6, p.z) + 0.2 * (hand.g - 0.5)) * (0.3 + 0.7 * step(0.5, n.y));
	} else {
		float lum = dot(c, vec3(0.4, 0.4, 0.2));
		// from the stage
		vec3 l = vec3(0.0, 5.6, 21.0) - p;
		float d = length(l);
		float st = (0.35 + 0.65 * clamp(dot(n, l / d), 0.0, 1.0)) * step(-0.15, dot(n, l / d)) * 3.4 / (1.0 + d * d * 0.050) * hot;
		// from the floor
		vec3 g = vec3(clamp(p.x, -5.0, 5.0), 0.0, clamp(p.z, 7.0, 17.0)) - p;
		float gd = length(g) + 0.01;
		float gl = clamp(dot(n, g / gd) + 0.15, 0.0, 1.0) * 1.7 / (1.0 + gd * gd * 0.075) * (0.35 + 0.65 * dim);
		// from behind the bottles
		vec3 b = vec3(11.75, 1.9, clamp(p.z, 4.4, 15.6)) - p;
		float bd = length(b) + 0.01;
		float br = clamp(dot(n, b / bd) + 0.25, 0.0, 1.0) * 1.35 / (1.0 + bd * bd * 0.42);
		float wash = (hand.r - 0.5) * 0.16 + (big.r - 0.5) * 0.20;
		float red = st + br + gl * 0.75 + wash * step(0.05, st + br + gl);
		float r1 = edge(0.20, red), r2 = edge(0.46, red), r3 = edge(0.95, red);
		float strokes = hatch((u.x * 0.8 + u.y) * 9.0 + hand.g * 0.35, smoothstep(0.12, 0.44, red));
		o = c * vec3(0.10, 0.085, 0.13);
		o += (0.10 + 2.0 * lum) * RED * (0.13 * r1 * max(strokes, r2) + 0.22 * r2 + 0.36 * r3);
		// the cold ones from the trusses, on what looks up
		float cold = clamp(n.y, 0.0, 1.0) * smoothstep(9.5, 4.0, length(p.xz - vec2(0.0, 12.0))) + 0.30 * step(0.6, -n.z) * smoothstep(3.0, 6.0, p.y) * smoothstep(16.0, 6.0, length(p.xy - vec2(0.0, 5.0)));
		o += c * COLD * 0.55 * edge(0.35, cold + wash) * dim;
		if (k != 0 || an.y < 0.6) { o += vec3(0.62, 0.40, 0.66) * spots(p, TIME) * 0.45 * dim * step(0.5, h2(floor(p.zy * 0.3)) + 0.3); }
	}
	// ---- cloth, brass, glass
	if (k == 26) {
		float fold = dot(n, normalize(vec3(0.55, 0.0, -0.83)));
		float soft = 0.5 + 0.5 * sin(own.x * 21.0 + hand.g);
		if (hall) {
			o = tone * mix(0.30, 1.0, edge(0.55, abs(n.z) * 0.7 + 0.35 * hand.r)) * (0.55 + 0.45 * edge(0.35, n.x * 0.5 + 0.5));
			if (own.x > 1.4 && p.x > 1.0) { o = tone * (0.5 + 2.2 * edge(0.3, n.z * 0.6 + 0.4) * edge(0.2, 1.0 / (1.0 + dot(p - vec3(1.8, 2.1, -8.6), p - vec3(1.8, 2.1, -8.6)) * 0.3))); }
		} else if (p.z > 21.0) {
			// folds of many widths, each lit on its one side, hung in swags above and drawn aside at the ends
			float side = abs(p.x);
			float hang = smoothstep(3.0, 4.6, side) * 0.55 * smoothstep(5.2, 2.2, p.y);
			float x = p.x + sign(p.x) * hang;
			float wob = texture(paint, vec2(x * 0.13, 0.3 + p.y * 0.003)).r;
			float w = x * 2.1 + 0.95 * sin(x * 1.3 + 0.6) + 0.5 * wob;
			float in_ = fract(w), own_ = h2(vec2(floor(w), 5.0));
			float shade = smoothstep(0.0, 0.30, in_) * (1.0 - smoothstep(0.45 + 0.35 * own_, 1.0, in_));
			vec2 sw = vec2(fract(p.x / 2.3 + 0.5) - 0.5, p.y);
			float arc = 4.35 + 2.4 * sw.x * sw.x;
			float swag = step(arc, p.y);
			shade = mix(shade, 0.5 + 0.5 * sin((p.y - arc) * 15.0 + hand.g), swag);
			float spot = 1.12 - length((p.xy - vec2(0.0, 2.6)) * vec2(0.25, 0.30));
			float lit = spot + 0.55 * (shade - 0.5) + (hand.g - 0.5) * 0.20 - 0.22 * smoothstep(3.4, 4.2, side) - 0.12 * swag;
			o = vec3(0.115, 0.010, 0.020) + vec3(0.25, 0.012, 0.028) * edge(0.10, lit) + vec3(0.36, 0.030, 0.050) * edge(0.46, lit) * hot + vec3(0.24, 0.105, 0.095) * edge(0.98, lit) * hot;
			behind = 1.0 - length((p.xy - vec2(0.0, 2.55)) * vec2(0.62, 0.50)) + (shade - 0.5) * 0.22 + (hand.g - 0.5) * 0.10;
			line = max(line, (1.0 - smoothstep(0.03, 0.05 + fwidth(w), min(in_, 1.0 - in_))) * (1.0 - swag) * 0.75);
			line = max(line, 1.0 - smoothstep(0.02, 0.035 + fwidth(p.y), abs(p.y - arc)));
		} else {
			o = tone * (0.40 + 0.75 * edge(0.25, n.x * 0.5 + 0.3 * hand.r)) + RED * 0.12 * step(0.0, n.z);
		}
	} else if (k == 29) {
		vec3 r = reflect(v, n);
		float s = 0.22 + 0.75 * edge(0.30, r.y) + 0.9 * edge(0.80, r.y + 0.06 * hand.r);
		o = tone * s * (hall ? vec3(1.0, 0.85, 0.7) : mix(vec3(0.75, 0.42, 0.42), vec3(1.0, 0.75, 0.6), 0.5)) * (hall ? 1.0 : 0.85);
	} else if (k == 27) {
		o = tone * 0.35 + RED * 0.30 * edge(0.35, an.z * 0.6 + 0.3 * hand.r) + vec3(0.95, 0.55, 0.45) * edge(0.80, fract(own.y * 3.1 + own.z * 7.0)) * 0.35;
		line = 0.0;
	} else if (k == 31) { // the ball
		vec2 q = vec2(atan(own.x, own.z) * 5.1, asin(clamp(own.y / 0.7, -1.0, 1.0)) * 5.1);
		vec2 f = fract(q), w = fwidth(q);
		float one = h2(floor(q) + floor(TIME * 1.6 + h2(floor(q)) * 5.0) * 0.37);
		vec3 r = reflect(v, n);
		o = mix(vec3(0.10, 0.085, 0.13), vec3(0.58, 0.55, 0.66), edge(0.35, 0.5 * r.y + 0.3 - 0.45 * n.x + 0.5 * one - 0.2));
		o = mix(o, vec3(0.80, 0.16, 0.22), step(0.80, one) * 0.8);
		o = mix(o, vec3(0.98, 0.97, 1.0), step(0.70, one * (0.62 + 0.5 * n.y)) );
		float gap = max(1.0 - smoothstep(0.08, 0.08 + 1.5 * w.x, f.x), 1.0 - smoothstep(0.08, 0.08 + 1.5 * w.y, f.y));
		o = mix(o, INK, gap * (1.0 - smoothstep(0.4, 0.9, w.y)));
		o = mix(o, INK, edge(0.76, 1.0 - abs(dot(n, v))) * step(length(own.xz), 0.69));
		if (length(own) > 0.72) { o = INK; }
		self = 1.0;
	} else if (k == 32) { // the guest book: names, each with a line through it
		vec2 f = vec2(fract(own.z * 5.5), fract(own.x * 24.0));
		float w = 0.55 + 0.35 * h2(vec2(floor(own.x * 24.0), 3.0));
		float ink_ = step(0.12, f.x) * step(f.x, w) * step(abs(f.y - 0.5 + 0.2 * (hand.g - 0.5)), 0.17) * step(0.30, h2(floor(own.xz * vec2(120.0, 90.0))));
		float stroke = step(0.08, f.x) * step(f.x, w + 0.06) * step(abs(f.y - 0.5), 0.07);
		o = mix(tone * 0.92, INK, max(ink_, stroke));
		self = 1.0;
	} else if (k == 30) {
		bool door = p.z > 20.0;
		o = door ? staff_lamp * (0.75 + 0.35 * edge(0.4, own.y - 2.0)) : mix(tone, vec3(1.0, 0.86, 0.62), edge(0.45, abs(dot(n, v))));
		self = 1.0;
	}
	// a red strip under the shelves, and the lamp's own light round the staff door
	if (!hall && k == 25 && p.x > 11.9 && p.y > 1.0 && p.y < 2.45 && p.z > 4.2 && p.z < 15.8) {
		o = vec3(0.50, 0.030, 0.045) + vec3(0.42, 0.10, 0.08) * edge(0.62, 1.0 - fract((p.y - 1.15) / 0.47) + 0.25 * (hand.r - 0.5));
		line = 0.0;
	}
	if (!hall && p.z > 24.5 && k != 30) {
		float d = length(p - vec3(-6.6, 2.4, 25.8));
		o += staff_lamp * (0.05 + 0.5 * dot(c, vec3(0.33))) * (edge(0.45, 1.2 / (1.0 + d * d * 1.6)) * 0.8 + 0.5 * edge(0.18, 1.2 / (1.0 + d * d * 1.6)));
	}
	// ---- ink along the edges
	vec2 px = fwidth(UV);
	float p1 = max(px.x, px.y);
	if (UV2.x + UV2.y > 0.0 && self < 0.5) {
		vec2 m = min(UV, UV2 - UV);
		float wide = max(0.006, 0.80 * p1);
		vec2 is = vec2(step(0.001, UV2.x), step(0.001, UV2.y)) * (1.0 - smoothstep(0.16, 0.5, p1 / max(UV2.yx, vec2(0.001))));
		vec2 rim = (1.0 - smoothstep(vec2(wide), vec2(wide + 1.1 * p1), m)) * is;
		line = max(line, max(rim.x, rim.y));
	}
	o = mix(o, INK, clamp(line, 0.0, 1.0) * (1.0 - self));
	o = k == 31 ? o : haze(o, p, far);
	// the light behind Vesper lies in the haze, not under it: dark she stands before it
	float bright = (0.30 * edge(0.05, behind) + 0.30 * edge(0.36, behind) + 0.25 * edge(0.62, behind)) * glow * smoothstep(6.0, 12.0, far) * (1.0 - 0.6 * line);
	ALBEDO = mix(o, vec3(0.98, 0.36, 0.36), bright);
}
