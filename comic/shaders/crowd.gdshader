shader_type spatial;
// The guests of The Lantern (make/club/crowd.py), many of one figure in one draw (scripts/crowd.gd). They have no bones:
// each corner knows what it hangs on, and here they dance, walk, stand and turn their heads.
// The colour of an instance only says how he is painted, by its alpha: 1 whole; 0.9 one of the many far off, black with a
// red edge; 0.8 one who stands with his back to the lens at the curtain, black with a pale cold edge.
// INSTANCE_CUSTOM: how far the head is turned; dancing 0..1, or below 0 how fast he walks; his own number; how much he stares.
render_mode unshaded, cull_back;
#include "res://shaders/club.gdshaderinc"
uniform vec3 neck = vec3(0.0, 1.46, 0.0);
uniform vec3 shoulder = vec3(0.18, 1.385, 0.0);
uniform vec3 eyes = vec3(0.034, 1.637, 0.095);
uniform vec3 elbow_l = vec3(0.24, 1.13, -0.01);
uniform vec3 elbow_r = vec3(-0.24, 1.13, -0.01);
uniform sampler2D paint : filter_linear_mipmap, repeat_enable; // g dry brush
uniform float cut = 0.0; // 0 a man; 1 a woman, her hair down; 2 hers up, and a collar round her neck
uniform float beat = 0.0; // of the music, counted on
uniform float close_up = 0.0; // 1: whoever stands before the lens stays (the picture at the curtain)
uniform vec2 gone = vec2(1.0, 1.75); // nearer to the lens than x he is not drawn, from y on he is whole
varying vec3 rest;
varying vec3 wn;
varying vec3 p;
varying vec4 is;
varying flat vec4 me;
varying flat float veil;
varying flat float how;
varying vec2 on_;
float e2(float a, float x) { float w = clamp(fwidth(x) * 0.8, 0.0002, 0.05); return smoothstep(a - w, a + w, x); }
float band(float x, float at_, float half_) { return e2(-half_, -abs(x - at_)); }
vec3 turn(vec3 a, vec3 axis, float t) { return a * cos(t) + cross(axis, a) * sin(t) + axis * dot(axis, a) * (1.0 - cos(t)); }
void vertex() {
	me = INSTANCE_CUSTOM;
	is = COLOR;
	how = COLOR.a;
	on_ = UV;
	rest = VERTEX;
	float own = me.z * 6.28318;
	float d = max(me.y, 0.0), w = max(-me.y, 0.0);
	float t = beat * 3.14159 + floor(me.z * 4.0) * 1.5708;
	float slow = beat * 1.5708 + own;
	vec3 v = VERTEX, n = NORMAL;
	if (COLOR.a > 0.5) {
		float arm = UV.y, much = abs(arm), s = sign(arm);
		// the elbows bend while he dances
		vec3 el = arm > 0.0 ? elbow_l : elbow_r;
		float bend = -UV2.x * d * (0.85 + 0.45 * sin(t + s * 0.9 + own));
		v = el + turn(v - el, vec3(1.0, 0.0, 0.0), bend);
		n = turn(n, vec3(1.0, 0.0, 0.0), bend);
		float up = smoothstep(0.35, 1.15, v.y);
		// the head
		float a = me.x * UV.x + 0.10 * sin(slow) * d * UV.x;
		v = neck + turn(v - neck, vec3(0.0, 1.0, 0.0), a);
		n = turn(n, vec3(0.0, 1.0, 0.0), a);
		// the arms swing, each its own way
		vec3 j = shoulder * vec3(s, 1.0, 1.0);
		float lift = much * (d * (0.30 + 0.30 * sin(t + s * 1.2 + own)) + 0.02 * sin(slow));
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
	veil = (1.0 - close_up) * smoothstep(gone.y, gone.x, length(off));
	if (COLOR.a < 0.5) { // the shadow lies on the floor, never in it
		wp += normalize(CAMERA_POSITION_WORLD - wp) * 0.02;
		VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
	}
}
void fragment() {
	if (veil > 0.01) {
		vec2 g = floor(mod(FRAGCOORD.xy, 4.0));
		float th = fract(dot(g, vec2(0.75487, 0.56984)) + 0.13);
		if (th < veil || veil > 0.99) { discard; }
	}
	if (is.a < 0.5) {
		ALBEDO = haze(INK, p, length(p + at - CAMERA_POSITION_WORLD));
	} else {
		vec3 n = normalize(wn);
		vec3 e = CAMERA_POSITION_WORLD - at;
		vec3 v = normalize(e - p);
		float far = length(e - p);
		float a = fract(me.z * 17.31), b = fract(me.z * 53.7);
		bool lady = cut > 0.5, up = cut > 1.5;
		vec3 q = rest - vec3(0.0, eyes.y, eyes.z);
		float ax = abs(rest.x), arm = abs(on_.y);
		float hair = 0.0, skin = 0.0, cloth = 0.0, collar = 0.0;
		if (is.g > 0.5) { // his head: where the hair ends
			float front;
			if (!lady) {
				front = min(e2(-0.092 - 0.35 * max(-q.y - 0.02, 0.0), q.z), e2(-0.070 + 0.013 * exp(-ax * ax * 5000.0) + 5.0 * ax * ax * ax * 14.0, -q.y));
				front = max(front, e2(0.072, -q.y));
			} else if (!up) {
				front = min(min(e2(-0.056, q.z), e2(-0.074 + 17.0 * ax * ax, -q.y)), e2(-0.058, -ax));
			} else {
				front = min(e2(-0.075 - 0.30 * max(-q.y - 0.02, 0.0), q.z), e2(-0.066 + 10.0 * ax * ax, -q.y));
				front = max(front, e2(0.083, -q.y));
			}
			skin = front;
			hair = 1.0 - front;
			if (up) { collar = band(rest.y, eyes.y - 0.128, 0.0085); }
		} else if (is.b > 0.5) {
			skin = 1.0;
		} else if (lady) { // the cut of her dress, smooth, wherever the corners are
			if (rest.y < 0.62) {
				cloth = is.r > 0.5 ? 1.0 : 0.0; // (below it, stockings)
			} else {
				float x2 = rest.x * rest.x, line, strap;
				bool back = rest.z < -0.01;
				if (!up) {
					line = back ? 1.17 + 1.5 * x2 : 1.232 + 0.010 * cos(min(ax, 0.1) * 52.0) - 0.018 * smoothstep(0.03, 0.0, ax);
					strap = band(ax, 0.088, 0.0095);
				} else {
					line = back ? 1.10 + 2.5 * x2 : 1.205 + 0.55 * max(0.07 - abs(ax - 0.07), 0.0);
					strap = band(ax, 0.052 + 0.36 * max(1.36 - rest.y, 0.0), 0.0115) * (back ? 0.0 : 1.0);
				}
				cloth = max(1.0 - e2(line, rest.y), strap) * (1.0 - e2(0.42, arm));
				skin = 1.0 - cloth;
			}
		} else {
			cloth = is.r > 0.5 ? 1.0 : 0.0;
		}
		vec3 c_hair = a < 0.42 ? vec3(0.045, 0.038, 0.050) : (a < 0.60 ? vec3(0.13, 0.060, 0.040) : (a < 0.76 ? vec3(0.34, 0.055, 0.035) : (a < 0.90 ? vec3(0.62, 0.50, 0.32) : vec3(0.46, 0.46, 0.50))));
		vec3 c_cloth = lady ? (b < 0.42 ? vec3(0.055, 0.045, 0.060) : (b < 0.80 ? vec3(0.42, 0.030, 0.050) : vec3(0.20, 0.050, 0.15))) : (b < 0.72 ? vec3(0.070, 0.062, 0.080) : (b < 0.88 ? vec3(0.13, 0.12, 0.15) : vec3(0.20, 0.030, 0.045)));
		vec3 c_skin = vec3(0.66, 0.61, 0.65);
		vec3 c = rest.y > 0.95 && !lady ? (b < 0.4 ? vec3(0.30, 0.030, 0.045) : (b < 0.6 ? vec3(0.42, 0.38, 0.42) : vec3(0.050, 0.042, 0.055))) : vec3(0.045, 0.038, 0.052);
		// strands, folds
		float ang = atan(rest.x, rest.z + 0.03);
		float strand = texture(paint, vec2(ang * 0.42 + rest.y * (lady && !up ? 0.15 : 0.9), rest.y * 0.35 + a)).g;
		c_hair = mix(c_hair * 0.75, c_hair * 1.5 + 0.035, edge(0.60, strand + 0.16 * n.y) * smoothstep(9.0, 4.0, far));
		if (lady) { c_cloth *= 0.82 + 0.50 * edge(0.80, 0.5 + 0.5 * sin(atan(rest.x, rest.z) * 11.0 + rest.y * 5.0)) * smoothstep(1.10, 0.85, rest.y); }
		else if (rest.y > 0.95 && is.r < 0.5 && b < 0.6) { c = mix(c, INK, band(rest.x, 0.0, 0.020) * step(rest.y, 1.42) * 0.85); } // (a tie)
		// his face
		float near = smoothstep(10.0, 6.0, far), eye_ = 0.0;
		if (is.g > 0.5 && q.z > -0.070) {
			float x = ax - eyes.x, k = lady ? 1.0 : 1.12;
			float shade = e2(0.0, 1.0 - length(vec2(x * 0.92, q.y - 0.007) / vec2(0.0225, 0.0150))); // the socket, deep under the brow
			shade = max(shade, e2(0.0135, -q.y) * e2(0.047 - 0.24 * (-q.y - 0.014), ax) * 0.80); // the hollow of the cheek
			shade = max(shade, e2(0.0, rest.x - 0.0015) * e2(0.0, 0.0125 + 0.10 * (-q.y - 0.02) - rest.x) * e2(-0.008, -q.y) * e2(-0.043, q.y) * 0.75); // one side of the nose
			shade = max(shade, band(q.y, -0.0835, 0.0040) * e2(-0.016, -ax) * 0.55); // under the lip
			shade = max(shade, e2(0.110 * k - 1.4 * ax * ax, -q.y)); // under the chin
			c_skin *= mix(vec3(1.0), vec3(0.50, 0.44, 0.54), shade);
			float ink_ = band(q.y, 0.0085 - 14.0 * x * x + 0.12 * x, 0.0022) * e2(-0.0185, -abs(x)); // the lid
			float arch = lady ? 0.026 + 0.24 * x - 10.0 * max(x, 0.0) * max(x, 0.0) : 0.0225 + 0.30 * x - 7.0 * max(x, 0.0) * max(x, 0.0);
			ink_ = max(ink_, band(q.y, arch, (lady ? 0.0026 : 0.0046) * (1.0 - 9.0 * max(x, 0.0))) * e2(-0.0235, -abs(x))); // the brow
			ink_ = max(ink_, band(q.y, -0.0455 + 0.25 * abs(ax - 0.008), 0.0020) * e2(-0.0120, -ax)); // the nostrils
			float ball = e2(0.0, 1.0 - length(vec2(x, q.y - 0.0005) / vec2(0.0150, 0.0062)));
			vec3 white = mix(vec3(0.80, 0.76, 0.78), INK, e2(-0.0056, -length(vec2(x + 0.001, q.y))));
			c_skin = mix(c_skin, white, ball * near);
			eye_ = ball;
			float lip = e2(0.0, 1.0 - length(vec2(ax, q.y + 0.0695) / (lady ? vec2(0.0215, 0.0098) : vec2(0.0230, 0.0050))));
			c_skin = mix(c_skin, lady ? vec3(0.36, 0.030, 0.050) : c_skin * 0.62, lip);
			ink_ = max(ink_, band(q.y, -0.0690 + 0.10 * ax, 0.0017) * e2(-0.0225, -ax));
			c_skin = mix(c_skin, INK, ink_ * mix(0.75, 1.0, near));
		}
		c = mix(c, c_hair, hair);
		c = mix(c, c_cloth, cloth);
		c = mix(c, c_skin, skin);
		c = mix(c, INK, collar);
		// light: the stage behind them red, the trusses cold from above, the floor from below; those off the floor stand in the dark
		float on = mix(0.34, 1.0, smoothstep(9.5, 5.5, length((p.xz - vec2(0.0, 11.5)) * vec2(1.0, 0.95)))) * mix(0.62, 1.0, dim);
		if (p.y > 3.6) { on = 0.24; }
		if (how < 0.95) { on = 0.0; }
		float front = clamp(dot(n, normalize(vec3(e.x - p.x, 1.6, e.z - p.z))), -1.0, 1.0);
		float k = edge(0.34, front) * 0.55 + edge(0.74, front) * 0.45;
		vec3 o = how < 0.95 ? INK : c * mix(vec3(0.19, 0.12, 0.20), vec3(1.05, 0.92, 1.0), k) * on;
		float back = dot(n, normalize(vec3(0.0, 5.0, 21.0) - p)), rim = 1.0 - max(dot(n, v), 0.0);
		o += RED * (0.10 + 0.75 * sqrt(c)) * edge(0.50, rim * smoothstep(-0.1, 0.5, back)) * 0.62 * hot;
		o += COLD * (0.10 + 0.60 * sqrt(c)) * edge(0.56, rim * smoothstep(0.0, 0.6, dot(n, normalize(vec3(sign(p.x) * 0.9, 0.6, -0.3))))) * 0.60;
		o += RED * c * edge(0.35, -n.y) * 0.5 * dim;
		if (how < 0.85) { o = INK + c * 0.10 + vec3(0.50, 0.62, 0.95) * (0.10 + 0.9 * sqrt(c)) * edge(0.60, rim * smoothstep(-0.35, 0.45, dot(n, normalize(vec3(sign(p.x) * -0.75, 0.75, 0.35))))) * 0.85; }
		else if (how < 0.95) { o = INK * 1.4 + RED * edge(0.62, rim * smoothstep(-0.2, 0.4, dot(n, vec3(0.0, 0.6, 0.8)))) * 0.42 * hot; }
		// and his eyes, when he stares
		if (is.g > 0.5 && me.w > 0.15 && q.z > -0.070 && how > 0.95) {
			vec2 at_ = vec2(ax - eyes.x, q.y);
			float big = min(0.0045 + 0.0011 * far, 0.017); // (seen from afar they are drawn larger)
			float r = max(e2(0.0, big - length(at_ * vec2(0.80, 1.15))) * mix(1.0, eye_, near), 0.0);
			o = mix(o, vec3(1.0, 0.10, 0.06) * 1.15, r);
			o += vec3(0.30, 0.02, 0.02) * skin * (1.0 - smoothstep(0.0, 0.022, length(at_)));
		}
		ALBEDO = haze(o, p, far);
	}
}
