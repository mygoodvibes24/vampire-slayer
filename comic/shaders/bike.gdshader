shader_type spatial;
// The motorcycle in ink: gloss black, chrome and iron in hard steps, red and blue edges as on him (ink.gdshader), and
// strokes where the shade begins. What each face is made of comes with its colour (make/street/bike.py).
render_mode unshaded, cull_back;
uniform vec3 key_dir = vec3(-0.62, 0.62, 0.48); // from the viewer
uniform vec3 red_dir = vec3(-0.30, 0.45, 0.85); // in the world: the moon
uniform vec3 blue_dir = vec3(0.90, 0.30, -0.35);
uniform vec3 warm = vec3(1.0, 0.97, 0.95); // the light it stands in
uniform vec3 cold = vec3(0.36, 0.46, 0.60); // the light at its other edge
uniform float sky = 1.0; // how red what it mirrors is
uniform float lamp = 0.0; // the headlamp and the red one
varying vec3 wn;
varying vec3 wp;
varying vec3 at;
varying vec3 tone;
varying flat float kind;
void vertex() {
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	at = VERTEX;
	tone = COLOR.rgb;
	kind = floor(COLOR.a * 255.0 + 0.5);
}
float edge(float a, float x) { float w = clamp(fwidth(x), 0.003, 0.25); return smoothstep(a - w, a + w, x); }
void fragment() {
	vec3 n = normalize(wn);
	vec3 v = normalize(CAMERA_POSITION_WORLD - wp);
	int k = int(kind + 0.5);
	vec3 c;
	float gloss = k == 14 ? 1.0 : (k == 19 ? 2.0 : (k == 2 ? 1.5 : 0.0));
	float dk = dot(n, normalize((INV_VIEW_MATRIX * vec4(key_dir, 0.0)).xyz));
	float lit = edge(0.10, dk), bright = edge(0.66, dk);
	float along = (at.x * 0.6 + at.y + at.z * 0.8) * 95.0, w = fwidth(along);
	float s = abs(fract(along) - 0.5) * 2.0, band = smoothstep(-0.25, 0.22, dk);
	float stroke = mix(smoothstep(1.0 - band - 1.4 * w, 1.0 - band + 1.4 * w, s), band, smoothstep(0.28, 0.55, w)) * step(dk, 0.22);
	float shade = max(lit, 0.55 * stroke);
	vec3 base = tone * sqrt(tone) * 1.15;
	if (k == 20) { base = vec3(0.012, 0.010, 0.014); }
	if (k == 21) { base = vec3(0.045); float t = at.x * 260.0; base *= mix(1.0, 0.35 + 0.9 * step(0.5, fract(t)), 1.0 - smoothstep(0.3, 0.8, fwidth(t))); }
	if (k == 22) { base *= 0.62; float t = at.z * 26.0; float f = abs(fract(t) - 0.5) * 2.0; base *= 1.0 - 0.8 * (1.0 - smoothstep(0.06, 0.06 + fwidth(t) * 3.0, f)) * step(0.80, at.y); }
	if (k == 10) { float t = (at.y + at.z * 0.3) * 110.0; base *= mix(1.0, 0.25 + step(0.45, fract(t)), 1.0 - smoothstep(0.3, 0.8, fwidth(t))); }
	if (k == 15) { // the tyre: blocks where it meets the road
		base = vec3(0.060, 0.058, 0.068);
		vec2 t = vec2(UV.x * 10.0, UV.y * 13.0 + abs(UV.x * 10.0 - 5.0) * 0.45);
		float cut = (1.0 - smoothstep(0.13, 0.13 + 1.5 * fwidth(t.y), abs(fract(t.y) - 0.5))) * step(abs(t.x - 5.0), 2.6) * step(0.35, abs(t.x - 5.0));
		cut = max(cut, 1.0 - smoothstep(0.10, 0.10 + fwidth(t.x), abs(abs(t.x - 5.0) - 3.3)));
		base *= 1.0 - 0.85 * cut * (1.0 - smoothstep(0.25, 0.6, fwidth(t.y)));
	}
	c = base * mix(0.20, 1.0, shade) * mix(1.0, 1.9, bright) * warm;
	vec3 r = reflect(-v, n);
	if (gloss > 0.0) { // it mirrors: dark road, a hard horizon, red sky, and one white streak of a lamp
		float up = r.y;
		float torn = 0.05 * sin(at.z * 23.0 + at.y * 17.0);
		float hor = edge(0.02 + torn, up) * (1.0 - edge(0.30 + torn, up));
		float top = edge(0.72 + torn, up);
		float moon = edge(0.925, dot(r, normalize(red_dir)));
		if (gloss < 1.4) {
			c = vec3(0.020, 0.018, 0.024) + vec3(0.085, 0.090, 0.115) * hor * (0.45 + 0.55 * shade) * warm + vec3(0.115, 0.120, 0.145) * top * shade * warm;
			c += vec3(0.62, 0.060, 0.050) * moon * sky;
			c += vec3(0.95, 0.92, 0.88) * warm * edge(0.955, dot(n, normalize(normalize((INV_VIEW_MATRIX * vec4(-0.35, 0.85, 0.40, 0.0)).xyz)))) * 0.62;
		} else if (gloss < 1.8) {
			c = vec3(0.05, 0.05, 0.06) + vec3(0.40, 0.055, 0.050) * edge(0.1, r.y) * sky + vec3(0.16) * edge(0.5, fract((UV.x + UV.y * 0.6) * 1.1));
		} else {
			c = mix(vec3(0.060, 0.056, 0.068), vec3(0.30, 0.29, 0.32), hor) * (0.55 + 0.6 * shade) * tone * 1.9;
			c = mix(c, vec3(0.74, 0.72, 0.72) * warm, max(top * shade, edge(0.86, dk)));
			c = mix(c, vec3(0.70, 0.085, 0.070), moon * 0.85 * sky);
		}
	}
	if (k == 17) { // the headlamp's glass
		float q = length(at.xy - vec2(0.0, -0.095));
		float ridge = 0.86 + 0.14 * step(0.5, fract(at.x * 70.0));
		c = mix(mix(vec3(0.34, 0.33, 0.34), vec3(0.62, 0.60, 0.58), edge(0.5, fract((at.x + at.y * 0.7) * 9.0))) * ridge * warm, vec3(1.0, 0.95, 0.80) * mix(1.0, 0.93, step(0.052, q)), lamp);
	} else if (k == 18) {
		c = mix(vec3(0.26, 0.018, 0.016), vec3(1.0, 0.16, 0.10), lamp);
	} else if (k == 5) {
		c = tone * mix(0.55, 1.25, lit);
	} else if (k == 23) { // a clock's face: strokes round it, a needle
		vec2 q = (UV - 2.0);
		float a = atan(q.y, q.x), f = length(q);
		c = vec3(0.60, 0.58, 0.53) * mix(0.55, 1.0, max(lit, lamp));
		float tick = step(0.62, f) * step(f, 0.88) * step(0.72, fract(a * 12.0 / 6.2831853 + 0.36));
		float hand = step(f, 0.72) * (1.0 - smoothstep(0.05, 0.10, abs(q.x * 0.6 + q.y * 0.8))) * step(0.0, q.x * 0.8 - q.y * 0.6);
		c = mix(c, vec3(0.03), max(max(tick, hand), step(0.92, f)));
	}
	float rim = 1.0 - max(dot(n, v), 0.0);
	if (k != 17 && k != 18 && k != 23) {
		float off = 0.5 * (1.0 - rim) / max(fwidth(rim), 1e-5) * -VERTEX.z * 2.0 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
		float near = smoothstep(0.024, 0.014, off);
		float r1 = edge(0.62, rim * near * clamp(smoothstep(0.0, 0.5, dot(n, normalize(red_dir))) * 1.3, 0.0, 1.1));
		float r2 = edge(0.70, rim * near * clamp(smoothstep(0.1, 0.6, dot(n, normalize(blue_dir))) * 1.25, 0.0, 1.06));
		float deep = k == 20 ? 0.25 : 1.0;
		c = mix(c, vec3(0.70, 0.075, 0.062) * (0.55 + sqrt(base.g)), r1 * deep * mix(0.6, 1.0, sky));
		c = mix(c, cold * (0.5 + sqrt(base.g)), r2 * 0.85 * deep);
	}
	ALBEDO = c;
}
