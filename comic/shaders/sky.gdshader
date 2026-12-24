shader_type sky;
// The red sky over Merrow Street and its moon (make/sky.py). The picture holds only where clouds and spots lie, as smooth
// hills; the edges are cut here, for every point of the screen, so that they are sharp however near one looks.
uniform sampler2D hills : filter_linear, repeat_enable; // r clouds, g the spots of the moon
uniform vec3 moon_at = vec3(-0.085, 0.262, 1.0);
uniform float size = 0.088; // radians from its middle to its edge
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
void sky() {
	vec3 d = EYEDIR;
	vec3 m = normalize(moon_at);
	float a = acos(clamp(dot(d, m), -1.0, 1.0));
	float toward = 0.5 + 0.5 * dot(normalize(d.xz + 1e-5), normalize(m.xz));
	vec3 c = mix(mix(vec3(0.050, 0.013, 0.016), vec3(0.155, 0.015, 0.017), toward * toward), vec3(0.022, 0.005, 0.007), smoothstep(0.02, 0.50, d.y));
	vec2 at = vec2(atan(d.x, d.z) / TAU, acos(clamp(d.y, -1.0, 1.0)) / PI);
	float cloud = smooth_at(at * vec2(1.5, 1.9) + vec2(0.13, 0.08)).r * 0.78 + smooth_at(at * vec2(5.0, 6.0)).g * 0.22;
	if (at.x < -0.36) { // (right behind him the picture would meet itself: there both sides grow alike)
		vec2 o = vec2(-at.x, at.y);
		cloud = mix(cloud, smooth_at(o * vec2(1.5, 1.9) + vec2(0.13, 0.08)).r * 0.78 + smooth_at(o * vec2(5.0, 6.0)).g * 0.22, smoothstep(-0.37, -0.49, at.x));
	}
	c += vec3(0.44, 0.026, 0.024) * exp(-a * 5.6) * mix(1.0, 0.35, smoothstep(0.40, 0.62, cloud));
	c *= mix(1.15, 0.36, smoothstep(0.34, 0.66, cloud) * 0.8 + smoothstep(0.54, 0.62, cloud) * 0.2);
	if (a < size + 0.004) {
		vec3 r = normalize(cross(m, vec3(0.0, 1.0, 0.0)));
		vec3 u = cross(r, m);
		vec2 q = vec2(dot(d, r), dot(d, u)) / size; // -1 to 1
		float big = smooth_at(q * vec2(0.115, 0.23) + vec2(0.5)).g, fine = smooth_at(q * vec2(0.55, 1.1) + vec2(0.21, 0.4)).r;
		float s = big * 0.72 + fine * 0.28;
		vec3 mc = mix(vec3(0.65, 0.044, 0.041), vec3(0.47, 0.026, 0.025), smoothstep(0.36, 0.54, s));
		mc = mix(mc, vec3(0.34, 0.017, 0.017), smoothstep(0.55, 0.68, s));
		mc *= 0.80 + 0.35 * smoothstep(-0.9, 0.7, dot(q, normalize(vec2(0.5, 0.8))));
		mc = mix(mc, mc * 0.55, smoothstep(0.60, 0.70, smooth_at(at * vec2(4.0, 9.0) + 0.3).g) * smoothstep(0.2, -0.6, q.y));
		c = mix(c, mc, 1.0 - smoothstep(size - 0.0009, size + 0.0009, a));
	}
	COLOR = mix(c * 12.92, 1.055 * pow(max(c, vec3(1e-5)), vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c)); // (this renderer shows a sky's numbers as they are)
}
