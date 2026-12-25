// The light behind the staff door of The Lantern, in numbers: three tubes in the kitchen, three hanging lamps in the cold room,
// one in the lift, a green one over the staff door, a blue line under the cold room's door. All of it can go out (`night`), and
// a blow that lands throws sparks (`flash`). Places are from the cold room's side of the wall between the two (cold.gd AT).
uniform vec3 at = vec3(550.0, 0.0, 0.0);
uniform vec3 tubes = vec3(1.0); // 0..1 each
uniform vec3 lamps = vec3(1.0);
uniform float cage = 1.0; // the lift's
uniform float line_on = 1.0; // the blue one
uniform float night = 0.0;
uniform float flash = 0.0;
uniform vec3 flash_at = vec3(0.0);
const vec3 INK = vec3(0.010, 0.012, 0.018);
float edge(float a, float x) { float w = clamp(fwidth(x), 0.003, 0.3); return smoothstep(a - w, a + w, x); }
float h2(vec2 q) { vec3 a = fract(vec3(q.xyx) * 0.1031); a += dot(a, a.yzx + 33.33); return fract((a.x + a.y) * a.z); }
float from(vec3 l, vec3 p, vec3 n, float near) {
	vec3 d = l - p;
	float far = length(d);
	return clamp(dot(n, d / far) * 0.85 + 0.15, 0.0, 1.0) / (1.0 + far * far * near);
}
// how light it is at `p` on a face that looks along `n`: x white, y green, z blue
vec3 lit_at(vec3 p, vec3 n) {
	vec3 o = vec3(0.0);
	if (p.z < -0.15) {
		o.x = tubes.x * from(vec3(0.0, 3.0, -9.2), p, n, 0.16) * 1.9;
		o.x += tubes.y * (from(vec3(1.9, 3.0, -5.2), p, n, 0.16) + from(vec3(-1.9, 3.0, -5.2), p, n, 0.16)) * 1.25;
		o.x += tubes.z * from(vec3(0.0, 3.0, -1.5), p, n, 0.16) * 1.9;
		o.y = from(vec3(1.7, 2.45, -11.0), p, n, 0.22) * 1.5;
		vec3 q = vec3(clamp(p.x, 0.45, 1.95), 0.03, -0.42);
		o.z = line_on * from(q, p, n, 1.3) * 1.5;
		return o;
	}
	for (int i = 0; i < 3; i++) {
		vec3 l = vec3(1.9, 2.72, 1.6 + 2.7 * float(i));
		vec3 d = p - l;
		float far = length(d);
		float cone = smoothstep(0.20, 0.42, -d.y / far); // (what the shade lets out)
		o.x += lamps[i] * cone * clamp(dot(n, -d / far) * 0.8 + 0.2, 0.0, 1.0) * 2.1 / (1.0 + far * far * 0.13);
	}
	o.x += cage * from(vec3(1.2, 2.3, 10.4), p, n, 0.45) * (p.z > 9.15 ? 1.7 : 1.1 * step(abs(p.x - 1.2), 2.25 + (9.0 - p.z) * 0.6));
	return o;
}
// the little red lamp on the switch's box in the kitchen: half a metre of it
float red_lamp(vec3 p, vec3 n) { return p.z < -0.15 ? from(vec3(-0.23, 1.68, -0.62), p, n, 7.0) * (1.0 - 0.75 * tubes.z) : 0.0; }
// and by the sparks of a blow
float sparks(vec3 p, vec3 n) { return flash * from(flash_at - at, p, n, 0.35) * 2.2; }
