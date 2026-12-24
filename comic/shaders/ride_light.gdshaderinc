// The light on his way into the city (scripts/ride.gd). Nothing is worked out beforehand here: the lamps stand at even
// distances along the road, so where the nearest is follows from how far along one is; and his own headlamp.
// The road has three parts: out of the harbour (one lamp in a while), the bridge, the city.
uniform vec2 parts = vec2(390.0, 750.0); // metres along the road where the bridge begins and ends
uniform vec4 beam = vec4(0.0, -99.0, 0.0, 0.0); // his headlamp, w: how bright
uniform vec3 beam_way = vec3(0.0, 0.0, 1.0);
varying vec2 way; // metres across the road (his left is +) and along it
varying vec3 lp; // where it is on the thing itself
varying vec3 ln;

// how far one is, along the road, from the nearest lamp of that side: x; y: 1 if there are lamps
float to_lamp(float s, float side) {
	float gap = s < parts.x ? 64.0 : 36.0;
	float first = s < parts.x ? 20.0 : 24.0;
	first += side > 0.0 ? 0.0 : (s < parts.x ? 32.0 : 18.0);
	return s - first - gap * floor((s - first) / gap + 0.5);
}
vec3 lamps_at(vec2 q, float y, vec3 n) { // as light_at() of the street: r the lamps, g red, b windows and what stands there
	float l = 0.0;
	for (int i = 0; i < 2; i++) {
		float side = i == 0 ? 1.0 : -1.0;
		float d = to_lamp(q.y, side);
		vec2 o = vec2(q.x - side * 6.3, d);
		l = max(l, exp(-dot(o, o) / 74.0) * smoothstep(10.5, 8.0, y) * (0.75 + 0.25 * smoothstep(0.0, 6.0, y)));
	}
	return vec3(l * (q.y < parts.x ? 0.80 : 0.92), 0.10, 0.0);
}
vec3 headlight(vec3 p, vec3 n) {
	vec3 d = p - beam.xyz;
	float a = dot(d, beam_way);
	float r = length(d - beam_way * a) / max(a * 0.26 + 0.35, 0.1);
	float k = (1.0 - smoothstep(0.55, 1.0, r)) * smoothstep(46.0, 9.0, a) * smoothstep(1.2, 7.0, a) * beam.w * clamp(0.35 - dot(n, normalize(d)) * 1.3, 0.0, 1.0);
	return vec3(1.0, 0.93, 0.76) * (0.35 * smoothstep(0.10, 0.13, k) + 0.45 * smoothstep(0.38, 0.41, k) + 0.4 * smoothstep(0.70, 0.73, k));
}
