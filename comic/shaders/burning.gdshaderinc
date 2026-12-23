// A vampire turning to ash from his last cut outwards, and the sieve he is seen through when he stands between the
// camera and the hero. For his ink and for the line round him, so that both go together.
uniform vec3 burn_from = vec3(0.0);
uniform float burn = 0.0; // 0 whole .. 1.15 gone
uniform float veil = 0.0;
float grain(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1.0, 0.0), vec2(127.1, 311.7)), dot(i + vec2(0.0, 1.0), vec2(127.1, 311.7)), dot(i + vec2(1.0, 1.0), vec2(127.1, 311.7)))) * 43758.5453);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}
float sieve(vec2 at) {
	ivec2 c = ivec2(at) & ivec2(3);
	int x = c.x ^ c.y;
	return (float(((x & 1) << 3) | ((c.y & 1) << 2) | (x & 2) | ((c.y & 2) >> 1)) + 0.5) / 16.0;
}
// how much of the fire's way is left before it is here: below 0 there is nothing any more
float still(vec3 p, float n) {
	return n * 0.35 + clamp(distance(p, burn_from) * 0.85, 0.0, 1.0) * 0.65 - burn;
}
