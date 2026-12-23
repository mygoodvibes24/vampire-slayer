shader_type spatial;
// The stand-in street: black asphalt, puddles that hold the red sky, flagged pavements, and the dark under everybody's feet.
render_mode unshaded;
uniform vec4 folk[5]; // place of the feet, w: how dark
varying vec3 p;
void vertex() { p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float h(vec2 q) { vec3 a = fract(vec3(q.xyx) * 0.1031); a += dot(a, a.yzx + 33.33); return fract((a.x + a.y) * a.z); }
float ns(vec2 q) { vec2 i = floor(q), f = fract(q); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	float far = length(CAMERA_POSITION_WORLD - p);
	vec2 q = p.xz + 200.0;
	float pud = smoothstep(0.50, 0.54, ns(q * vec2(1.0, 0.35)) * 0.55 + ns(q * vec2(3.4, 1.6)) * 0.45);
	float walk = step(9.0, abs(p.x));
	vec3 c = mix(vec3(0.026, 0.020, 0.024), mix(vec3(0.075, 0.018, 0.020), vec3(0.46, 0.030, 0.026), exp(-abs(p.x + ns(q * vec2(0.5, 0.2)) * 2.0 - 1.0) * 0.55)), pud * smoothstep(1.0, 12.0, far));
	c = mix(c, vec3(0.050, 0.040, 0.044) * (1.0 - 0.8 * max(step(fract(q.y / 1.5), 0.02), step(fract(q.x / 1.5), 0.02)) * (1.0 - smoothstep(8.0, 30.0, far))), walk);
	c = mix(c, vec3(0.004), step(abs(abs(p.x) - 9.0), 0.06));
	c = mix(c, vec3(0.30, 0.10, 0.09), step(abs(p.x), 0.06) * step(fract(q.y / 6.0), 0.5) * (1.0 - pud));
	c = mix(c, vec3(0.42, 0.02, 0.02), smoothstep(14.0, 80.0, far) * 0.9);
	for (int i = 0; i < 5; i++) c *= mix(1.0, 0.15, folk[i].w * smoothstep(0.52, 0.30, length(p.xz - folk[i].xz)) * step(abs(p.y - folk[i].y), 0.3));
	ALBEDO = c;
}
