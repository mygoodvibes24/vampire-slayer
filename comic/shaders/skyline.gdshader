shader_type spatial;
// The city far off, black before the red sky, a few windows lit. It stays round whoever looks (scripts/ride.gd).
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float near = 0.0; // 0 when he sets out .. 1 when he is in it
varying vec3 at;
varying float kind;
varying vec3 tone;
float h2(vec2 q) { vec3 a = fract(vec3(q.xyx) * 0.1031); a += dot(a, a.yzx + 33.33); return fract((a.x + a.y) * a.z); }
void vertex() { at = VERTEX; kind = floor(COLOR.a * 255.0 + 0.5); tone = COLOR.rgb; }
void fragment() {
	float deep = smoothstep(105.0, 96.0, at.z);
	vec3 c = mix(vec3(0.120, 0.036, 0.042), vec3(0.045, 0.018, 0.024), deep);
	c = mix(c, vec3(0.200, 0.055, 0.060), smoothstep(6.0, -1.0, at.y) * 0.8);
	if (kind < 9.5 && kind > 8.5) {
		vec2 g = at.xy / vec2(0.42, 0.55), f = fract(g);
		float win = step(0.3, f.x) * step(f.x, 0.75) * step(0.35, f.y) * step(f.y, 0.75) * step(0.88, h2(floor(g) + floor(at.z)));
		c = mix(c, vec3(0.75, 0.24, 0.14), win * (1.0 - smoothstep(0.35, 0.9, fwidth(g.x))));
	} else if (kind > 4.5 && kind < 5.5) {
		c = tone;
	}
	ALBEDO = c;
}
