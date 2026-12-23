shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Blood on the ground, all of it in one draw call (effects.gd stain()): dark and wet, it spreads for a moment, dries and
// the rain takes it. INSTANCE_CUSTOM: when it fell, how long it stays, its own shape (a number), how dark it is.
// Its light is worked out at the corners: the pieces are small.
#include "street_light.gdshaderinc"
uniform float now = 0.0;
varying vec4 own;
varying vec3 lit;
varying vec3 at;
varying vec3 glint; // it is wet: the lamps lie in it

void vertex() {
	own = INSTANCE_CUSTOM;
	float age = now - own.x;
	float grown = 0.55 + 0.45 * smoothstep(0.0, 0.6, age);
	at = (MODEL_MATRIX * vec4(VERTEX * vec3(grown, 1.0, grown), 1.0)).xyz;
	vec3 n = vec3(0.0, 1.0, 0.0);
	if (in_club(at)) {
		glint = club_mean(at) * 0.05;
		lit = club_mean(at) * 2.2 + beams(at, n) * 0.5 + 0.02;
	} else {
		vec3 eye = INV_VIEW_MATRIX[3].xyz;
		vec3 d;
		vec3 s;
		lamp_light(at, n, normalize(eye - at), 0.35, vec4(0.0), d, s);
		glint = s * 0.016 + spill_at(at).rgb * 0.02;
		lit = d + ambient(n) + spill_at(at).rgb * 1.3 + s * 0.05;
	}
	float left = 1.0 - smoothstep(own.y * 0.72, own.y, age);
	own.w *= left * step(0.0, age);
	own.x = age;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
}

float knot(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	vec4 h;
	for (int k = 0; k < 4; k++) {
		vec3 q = fract(vec3(i.x + float(k & 1), i.y + float(k >> 1), i.x + float(k & 1)) * vec3(0.1031, 0.1030, 0.0973));
		q += dot(q, q.yzx + 33.33);
		h[k] = fract((q.x + q.y) * q.z);
	}
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

void fragment() {
	vec2 u = UV * 2.0 - 1.0;
	float r = length(u);
	if (r > 1.0 || own.w <= 0.01) {
		discard;
	}
	float c = cos(own.z * 40.0);
	float s = sin(own.z * 40.0);
	vec2 q = mat2(vec2(c, s), vec2(-s, c)) * u; // (or the noise's own squares show)
	float n = knot(q * 2.6 + own.z * 37.0) * 0.55 + knot(q.yx * 6.5 + own.z * 91.0) * 0.45;
	float thick = n - r * r * 1.05;
	float body = smoothstep(0.03, 0.10, thick);
	float drops = smoothstep(0.70, 0.76, knot(q * 9.0 - own.z * 53.0)) * (1.0 - smoothstep(0.55, 1.0, r));
	float a = max(body, drops * 0.9);
	float dry = smoothstep(4.0, 30.0, own.x);
	float low = 1.0 - abs(normalize(INV_VIEW_MATRIX[3].xyz - at).y); // (seen flat, as he sees it, the wet road shines: it would be lost there)
	float edge = body * (1.0 - smoothstep(0.08, 0.26, thick));
	vec3 col = mix(vec3(0.034, 0.0017, 0.0015), vec3(0.018, 0.0021, 0.0017), dry) * (1.0 + 1.9 * low * low) * (1.0 - 0.45 * edge) * lit + glint * (1.0 - dry) * smoothstep(0.10, 0.30, thick) * (0.3 + n);
	ALBEDO = show_blood(with_haze(col, at, INV_VIEW_MATRIX[3].xyz), 0.9);
	ALPHA = a * own.w * 0.88;
}
