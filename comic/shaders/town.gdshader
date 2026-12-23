shader_type spatial;
// Stand-in houses: brick in dark reds, black windows, a few of them lit, the far ones sunk in red haze.
render_mode unshaded;
varying vec3 p;
varying vec3 n;
void vertex() { p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; n = NORMAL; }
float h(vec2 q) { vec3 a = fract(vec3(q.xyx) * 0.1031); a += dot(a, a.yzx + 33.33); return fract((a.x + a.y) * a.z); }
void fragment() {
	vec2 u = vec2(abs(n.x) > 0.5 ? p.z : p.x, p.y) + 200.0;
	float y = p.y;
	vec2 g = vec2(u.x / 2.4, (y - 4.5) / 3.5 + 20.0), i = floor(g), f = fract(g);
	float up = step(4.6, y);
	float in_w = step(0.27, f.x) * step(f.x, 0.73) * step(0.18, f.y) * step(f.y, 0.78) * up;
	float fr = step(0.21, f.x) * step(f.x, 0.79) * step(0.12, f.y) * step(f.y, 0.84) * up;
	float bar = max(step(abs(f.x - 0.5), 0.012), step(abs(f.y - 0.48), 0.012));
	vec2 b = vec2(u.x / 0.42 + 0.5 * mod(floor(u.y / 0.14), 2.0), u.y / 0.14);
	float line = max(step(fract(b.x), 0.07), step(fract(b.y), 0.16)) * step(0.55, h(floor(b / vec2(3.0, 5.0)))) * (1.0 - smoothstep(0.1, 0.5, fwidth(b.y)));
	float lit = abs(n.x) > 0.5 ? 1.0 : 0.25;
	vec3 c = mix(vec3(0.080, 0.034, 0.035), vec3(0.012, 0.004, 0.006), line) * lit;
	// ground floor: black shop fronts between piers
	float shop = step(0.55, y) * step(y, 2.75) * step(0.12, fract(u.x / 4.8)) * step(fract(u.x / 4.8), 0.88);
	c = mix(c, vec3(0.012, 0.004, 0.006), shop);
	c = mix(c, vec3(0.01, 0.003, 0.005), fr);
	c = mix(c, h(i) > 0.80 ? vec3(0.75, 0.07, 0.045) * (1.0 - 0.8 * bar) : vec3(0.035, 0.008, 0.012), in_w);
	c = mix(c, vec3(0.008, 0.003, 0.004), max(step(abs(y - 4.3), 0.16), step(3.0, y) * step(y, 3.1)));
	c = mix(c, vec3(0.42, 0.02, 0.02), smoothstep(12.0, 80.0, length(CAMERA_POSITION_WORLD - p)) * smoothstep(20.0, 0.0, y) * 0.85);
	ALBEDO = c;
}
