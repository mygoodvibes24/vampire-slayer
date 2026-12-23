shader_type sky;
// The red sky and its two spotted moons (make/sky.py). The picture holds only where clouds and spots lie, as smooth hills;
// the hard edges are cut here, for every point of the screen, so that they are sharp however near one looks.
uniform sampler2D hills : filter_linear, repeat_enable; // r clouds, g the spots of the first moon, b of the second
uniform vec3 moon0 = vec3(0.1, 0.27, 1.0);
uniform vec3 moon1 = vec3(-0.16, 0.2, -1.0);
const float SIZE = 0.1295; // radians from a moon's middle to its edge
vec3 smooth_at(vec2 uv) { // (cubic, in four reads: straight ones show their squares)
	vec2 s = vec2(textureSize(hills, 0));
	vec2 p = uv * s - 0.5;
	vec2 f = fract(p);
	p -= f;
	vec2 w0 = (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0;
	vec2 w1 = (4.0 - 6.0 * f * f + 3.0 * f * f * f) / 6.0;
	vec2 w3 = f * f * f / 6.0;
	vec2 w2 = 1.0 - w0 - w1 - w3;
	vec2 a = (p - 0.5 + w1 / (w0 + w1)) / s;
	vec2 b = (p + 1.5 + w3 / (w2 + w3)) / s;
	vec2 g = w0 + w1;
	return mix(mix(textureLod(hills, vec2(b.x, b.y), 0.0).rgb, textureLod(hills, vec2(a.x, b.y), 0.0).rgb, g.x), mix(textureLod(hills, vec2(b.x, a.y), 0.0).rgb, textureLod(hills, vec2(a.x, a.y), 0.0).rgb, g.x), g.y);
}
vec3 moon(vec3 c, vec3 d, vec3 m, bool spots_of_first) {
	m = normalize(m);
	float a = acos(clamp(dot(d, m), -1.0, 1.0));
	c += vec3(0.55, 0.03, 0.02) * exp(-a * 6.0);
	if (a < SIZE + 0.004) {
		vec3 r = normalize(cross(m, vec3(0.0, 1.0, 0.0)));
		vec3 h = smooth_at(vec2(dot(d, r), d.y - m.y) / (2.0 * SIZE + 0.02) * vec2(0.25, 0.5) + vec2(0.5));
		float s = smoothstep(0.32, 0.68, spots_of_first ? h.g : h.b);
		c = mix(c, mix(vec3(0.95, 0.25, 0.18), vec3(0.62, 0.06, 0.05), s), 1.0 - smoothstep(SIZE - 0.0009, SIZE + 0.0009, a));
	}
	return c;
}
void sky() {
	vec3 d = EYEDIR * vec3(-1.0, 1.0, -1.0); // (the picture begins behind)
	vec3 c = mix(vec3(0.34, 0.012, 0.014), vec3(0.015, 0.002, 0.004), smoothstep(0.0, 0.75, d.y));
	float cloud = smooth_at(vec2(atan(d.x, -d.z) / TAU + 0.5, acos(clamp(d.y, -1.0, 1.0)) / PI)).r;
	c *= mix(1.3, 0.25, smoothstep(0.38, 0.62, cloud));
	c = moon(c, d, moon0, true);
	c = moon(c, d, moon1, false);
	COLOR = mix(c * 12.92, 1.055 * pow(max(c, vec3(1e-5)), vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c)); // (this renderer shows a sky's numbers as they are)
}
