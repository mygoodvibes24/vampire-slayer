shader_type spatial;
// The guests of The Lantern (make/club/crowd.py), many of one figure in one draw (scripts/crowd.gd). They have no bones:
// each corner knows what it hangs on, and here they dance, walk, stand and turn their heads.
// INSTANCE_CUSTOM: how far the head is turned; dancing 0..1, or below 0 how fast he walks; his own number; how much he stares.
render_mode unshaded, cull_back;
#include "res://shaders/club.gdshaderinc"
uniform vec3 neck = vec3(0.0, 1.46, 0.0);
uniform vec3 shoulder = vec3(0.18, 1.385, 0.0);
uniform vec3 eyes = vec3(0.034, 1.637, 0.095);
uniform float woman = 0.0;
uniform float beat = 0.0; // of the music, counted on
uniform float close_up = 0.0; // 1: whoever stands before the lens stays (the picture at the curtain)
varying vec3 rest;
varying vec3 wn;
varying vec3 p;
varying vec4 is;
varying flat vec4 me;
varying flat float veil;
vec3 turn(vec3 a, vec3 axis, float t) { return a * cos(t) + cross(axis, a) * sin(t) + axis * dot(axis, a) * (1.0 - cos(t)); }
void vertex() {
	me = INSTANCE_CUSTOM;
	is = COLOR;
	rest = VERTEX;
	float own = me.z * 6.28318;
	float d = max(me.y, 0.0), w = max(-me.y, 0.0);
	float t = beat * 3.14159 + floor(me.z * 4.0) * 1.5708;
	float slow = beat * 1.5708 + own;
	vec3 v = VERTEX, n = NORMAL;
	if (COLOR.a > 0.5) {
		float up = smoothstep(0.35, 1.15, v.y);
		// the head
		float a = me.x * UV.x + 0.10 * sin(slow) * d * UV.x;
		v = neck + turn(v - neck, vec3(0.0, 1.0, 0.0), a);
		n = turn(n, vec3(0.0, 1.0, 0.0), a);
		// the arms swing, each its own way
		float arm = UV.y, much = abs(arm), s = sign(arm);
		vec3 j = shoulder * vec3(s, 1.0, 1.0);
		float lift = much * (d * (0.28 + 0.26 * sin(t + s * 1.2 + own)) + 0.02 * sin(slow));
		v = j + turn(v - j, vec3(0.0, 0.0, 1.0), lift * s);
		float sw = much * (d * 0.30 * cos(t * 1.0 + s * 1.7) + w * 0.42 * sin(beat * 7.5 + own + s * 1.57));
		v = j + turn(v - j, vec3(1.0, 0.0, 0.0), sw);
		// the legs, when he walks
		float leg = UV2.y * sign(rest.x) * w;
		vec3 hip = vec3(rest.x * 0.5, 0.92, 0.0);
		v = hip + turn(v - hip, vec3(1.0, 0.0, 0.0), leg * 0.42 * sin(beat * 7.5 + own));
		// hips one way, shoulders the other, a dip on each beat; and one who only stands breathes
		float tw = up * (d * 0.30 * sin(t) + 0.025 * sin(slow * 0.7));
		v = turn(v, vec3(0.0, 1.0, 0.0), tw);
		n = turn(n, vec3(0.0, 1.0, 0.0), tw);
		float low = smoothstep(0.0, 0.95, v.y);
		v.x += low * d * 0.075 * sin(t) - up * d * 0.05 * sin(t);
		v.y -= low * d * 0.045 * (0.5 - 0.5 * cos(t * 2.0));
	}
	VERTEX = v;
	vec3 wp = (MODEL_MATRIX * vec4(v, 1.0)).xyz;
	wn = (MODEL_MATRIX * vec4(n, 0.0)).xyz;
	p = wp - at;
	vec2 off = MODEL_MATRIX[3].xz - CAMERA_POSITION_WORLD.xz;
	veil = (1.0 - close_up) * smoothstep(1.75, 1.0, length(off));
	if (COLOR.a < 0.5) { // the shadow lies on the floor, never in it
		wp += normalize(CAMERA_POSITION_WORLD - wp) * 0.02;
		VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
	}
}
void fragment() {
	if (veil > 0.01) {
		vec2 g = floor(mod(FRAGCOORD.xy, 4.0));
		float th = fract(dot(g, vec2(0.75487, 0.56984)) + 0.13);
		if (th < veil) { discard; }
	}
	if (is.a < 0.5) {
		ALBEDO = haze(INK, p, length(p + at - CAMERA_POSITION_WORLD));
	} else {
		vec3 n = normalize(wn);
		vec3 e = CAMERA_POSITION_WORLD - at;
		vec3 v = normalize(e - p);
		float far = length(e - p);
		float a = fract(me.z * 17.31), b = fract(me.z * 53.7);
		bool hair = is.g > 0.5, skin = is.b > 0.5, cloth = is.r > 0.5;
		vec3 c;
		if (hair) { c = a < 0.42 ? vec3(0.045, 0.038, 0.050) : (a < 0.60 ? vec3(0.13, 0.060, 0.040) : (a < 0.76 ? vec3(0.34, 0.055, 0.035) : (a < 0.90 ? vec3(0.62, 0.50, 0.32) : vec3(0.46, 0.46, 0.50)))); }
		else if (skin) { c = vec3(0.64, 0.60, 0.64); }
		else if (cloth) { c = woman > 0.5 ? (b < 0.42 ? vec3(0.055, 0.045, 0.060) : (b < 0.80 ? vec3(0.42, 0.030, 0.050) : vec3(0.20, 0.050, 0.15))) : (b < 0.72 ? vec3(0.070, 0.062, 0.080) : (b < 0.88 ? vec3(0.13, 0.12, 0.15) : vec3(0.20, 0.030, 0.045))); }
		else { c = rest.y > 0.95 && woman < 0.5 ? (b < 0.4 ? vec3(0.30, 0.030, 0.045) : (b < 0.6 ? vec3(0.42, 0.38, 0.42) : vec3(0.050, 0.042, 0.055))) : vec3(0.045, 0.038, 0.052); }
		// his face, by where it is on him
		if (skin && rest.z > eyes.z - 0.06 && rest.y > eyes.y - 0.14) {
			vec2 q = vec2(abs(rest.x) - eyes.x, rest.y - eyes.y);
			float brow = step(abs(q.y - 0.022 - q.x * 0.35), 0.0075) * step(abs(q.x), 0.024);
			float pit = step(length(q * vec2(0.62, 1.05)), 0.0115);
			float mouth = step(abs(rest.y - (eyes.y - 0.068)), 0.0055) * step(abs(rest.x), 0.024);
			float nose = step(abs(rest.x - 0.010), 0.006) * step(abs(rest.y - (eyes.y - 0.028)), 0.024);
			c = mix(c, c * 0.45, max(nose, 0.0));
			c = mix(c, INK * 2.0, max(max(brow, pit), mouth) * smoothstep(16.0, 9.0, far));
		}
		// light: the stage behind them red, the trusses cold from above, the floor from below; those off the floor stand in the dark
		float on = mix(0.34, 1.0, smoothstep(9.5, 5.5, length((p.xz - vec2(0.0, 11.5)) * vec2(1.0, 0.95)))) * mix(0.62, 1.0, dim);
		if (p.y > 3.6) { on = 0.24; }
		float front = clamp(dot(n, normalize(vec3(e.x - p.x, 1.6, e.z - p.z))), -1.0, 1.0);
		float k = edge(0.34, front) * 0.55 + edge(0.74, front) * 0.45;
		vec3 o = c * mix(vec3(0.16, 0.10, 0.17), vec3(1.05, 0.92, 1.0), k) * on;
		float back = dot(n, normalize(vec3(0.0, 5.0, 21.0) - p)), rim = 1.0 - max(dot(n, v), 0.0);
		o += RED * (0.10 + 0.75 * sqrt(c)) * edge(0.50, rim * smoothstep(-0.1, 0.5, back)) * 0.62 * hot;
		o += COLD * (0.10 + 0.60 * sqrt(c)) * edge(0.56, rim * smoothstep(0.0, 0.6, dot(n, normalize(vec3(sign(p.x) * 0.9, 0.6, -0.3))))) * 0.60;
		o += RED * c * edge(0.35, -n.y) * 0.5 * dim;
		// and his eyes, when he stares
		if (skin && me.w > 0.01) {
			vec2 q = vec2(abs(rest.x) - eyes.x, rest.y - eyes.y);
			float big = min(0.0085 + 0.0010 * far, 0.018); // (seen from afar they are drawn larger)
			float r = step(length(q * vec2(0.75, 1.15)), big) * step(eyes.z - 0.075, rest.z);
			o = mix(o, vec3(1.0, 0.10, 0.06) * 1.15, r * step(0.15, me.w));
		}
		ALBEDO = haze(o, p, far);
	}
}
