shader_type spatial;
// What one walks on in The Lantern: the tiles of the dance floor, a metre each, the ground round them, and the dark
// under everybody's feet.
render_mode unshaded, cull_back;
uniform vec4 folk[5]; // place of the feet, w: how dark
uniform vec3 at = vec3(450.0, 0.0, 0.0);
varying vec3 p;
varying flat float kind;
float edge(float a, float x) { float w = clamp(fwidth(x), 0.002, 0.3); return smoothstep(a - w, a + w, x); }
void vertex() { p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; kind = floor(COLOR.a * 255.0 + 0.5); }
void fragment() {
	vec2 q = p.xz - at.xz;
	vec3 c = vec3(0.30);
	if (kind == 28.0) {
		vec2 f = fract(q), w = fwidth(q);
		c = vec3(mix(0.40, 0.56, mod(floor(q.x) + floor(q.y), 2.0)));
		vec2 l = 1.0 - smoothstep(vec2(0.02), vec2(0.02) + 1.5 * w, min(f, 1.0 - f));
		c = mix(c, vec3(0.05), max(l.x, l.y) * (1.0 - smoothstep(0.2, 0.6, max(w.x, w.y))));
	}
	float dark = 0.0;
	for (int i = 0; i < 5; i++) {
		dark = max(dark, folk[i].w * (1.0 - edge(0.36, length(p.xz - folk[i].xz))) * step(abs(p.y - folk[i].y), 0.3));
	}
	ALBEDO = c * (1.0 - 0.75 * dark);
}
