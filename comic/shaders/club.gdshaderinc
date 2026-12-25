// The air of The Lantern, the same for its walls, its floor and its guests: red haze over the dance floor, cold beams, the
// spots the mirror ball throws. Places are from the middle of the curtain (club.gd AT).
uniform vec3 at = vec3(450.0, 0.0, 0.0);
uniform float dim = 1.0; // the lights: 1 while they dance, less in a fight
uniform float hot = 1.0; // the stage's own light
const vec3 INK = vec3(0.014, 0.008, 0.014);
const vec3 RED = vec3(0.86, 0.055, 0.075);
const vec3 COLD = vec3(0.34, 0.30, 0.86);
float edge(float a, float x) { float w = clamp(fwidth(x), 0.003, 0.3); return smoothstep(a - w, a + w, x); }
float h2(vec2 q) { vec3 a = fract(vec3(q.xyx) * 0.1031); a += dot(a, a.yzx + 33.33); return fract((a.x + a.y) * a.z); }
// what hangs in the air between one and `p`: nothing near, and thickest over the floor, red toward the stage
vec3 haze(vec3 c, vec3 p, float far) {
	if (p.z < -0.4) { return c; }
	float much = smoothstep(5.0, 24.0, far) * mix(0.70, 0.30, smoothstep(1.0, 6.5, p.y)) * (0.75 + 0.25 * dim);
	vec3 of = mix(vec3(0.190, 0.048, 0.150), vec3(0.38, 0.035, 0.070), smoothstep(12.0, 24.0, p.z) * smoothstep(9.0, 2.0, abs(p.x)) * hot);
	c = mix(c, of, much);
	// and a band of it at the height of their heads, before the far walls: whoever fights stands out against it
	float low = exp(-pow((p.y - 1.5) / 1.5, 2.0));
	return mix(c, vec3(0.42, 0.075, 0.27), smoothstep(7.0, 17.0, far) * low * 0.42 * (1.35 - 0.60 * dim));
}
// the spots of the mirror ball: a grid on the sphere of ways out of it, one spot in most cells, turning
float spots(vec3 p, float t) {
	vec3 d = normalize(p - vec3(0.0, 4.85, 12.0));
	float lat = asin(clamp(d.y, -1.0, 1.0)) * 6.5;
	float row = floor(lat);
	float many = floor(9.0 + 32.0 * sqrt(max(1.0 - pow((row + 0.5) / 6.5 * 0.62, 2.0), 0.02)));
	float lon = (atan(d.x, d.z) / 6.28318 + 0.5 + t * 0.012) * many;
	vec2 cell = vec2(mod(floor(lon), many), row);
	float one = h2(cell + 7.0);
	vec2 f = vec2(fract(lon), fract(lat)) - 0.5 - (vec2(h2(cell + 3.0), h2(cell + 11.0)) - 0.5) * 0.45;
	return step(0.50, one) * (1.0 - smoothstep(0.13, 0.17 + 0.5 * fwidth(lat), length(f * vec2(0.9, 1.0)))) * step(abs(row), 9.0);
}
