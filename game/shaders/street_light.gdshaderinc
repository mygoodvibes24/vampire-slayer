// The street's own light, worked out in the shader so a phone pays for no engine lights.
//  - the 9 m street lamps stand every LAMP_GAP metres on both sides, so a point finds the four near
//    it by arithmetic;
//  - everything else that shines (shops, signs, car lights) is painted into `spill_map`, a top-down
//    picture of the light on the ground (rgb) with the dark under vehicles in alpha;
//  - haze is one function, so near, middle and far separate the same way on everything.
// street.gd lays the lamps and paints the map; keep the constants equal to world_scale.gd.
const float LAMP_GAP = 28.0;
const float LAMP_X = 8.0;
const float LAMP_Y = 8.75;
const float LAMP_REACH = 114.0; // the last lamp's |z|
const vec3 LAMP_COL = vec3(1.0, 0.74, 0.44);
const vec4 SPILL_RECT = vec4(-48.0, -132.0, 96.0, 264.0); // x, z, width, length

uniform sampler2D spill_map : filter_linear, repeat_disable, hint_default_black;
uniform float lamp_power = 120.0;

vec3 haze_color(vec3 dir) {
	float up = clamp(dir.y, 0.0, 1.0);
	vec3 c = mix(vec3(0.150, 0.138, 0.122), vec3(0.036, 0.038, 0.044), smoothstep(0.0, 0.62, up));
	// the glow of the city at the ends of the street
	float along = abs(dir.z);
	c += vec3(0.100, 0.078, 0.052) * along * along * along * along * (1.0 - smoothstep(0.02, 0.42, up));
	return c;
}

float haze_amount(float dist, float y) {
	float dens = 0.0105 * mix(1.0, 0.45, clamp(y / 70.0, 0.0, 1.0));
	return 1.0 - exp(-max(dist - 3.0, 0.0) * dens);
}

vec3 with_haze(vec3 col, vec3 p, vec3 eye) {
	vec3 d = p - eye;
	float l = length(d);
	return mix(col, haze_color(d / max(l, 0.001)), haze_amount(l, p.y));
}

vec4 spill_at(vec3 p) {
	return texture(spill_map, (p.xz - SPILL_RECT.xy) / SPILL_RECT.zw);
}

// Light on a matt surface (diff) and the glint of a wet one (spec) from the four nearest lamps.
// `who` (xyz = a person's feet, w = his height, 0 = none) throws his soft shadow away from each lamp.
void lamp_light(vec3 p, vec3 n, vec3 v, float gloss, vec4 who, out vec3 diff, out vec3 spec) {
	float d = 0.0;
	float s = 0.0;
	float shin = exp2(3.0 + gloss * 6.5);
	float norm = (shin + 8.0) * 0.04;
	float k0 = floor(p.z / LAMP_GAP) * LAMP_GAP;
	for (int i = 0; i < 4; i++) {
		vec3 lp = vec3((i & 1) == 0 ? LAMP_X : -LAMP_X, LAMP_Y, k0 + ((i & 2) == 0 ? 0.0 : LAMP_GAP));
		if (abs(lp.z) > LAMP_REACH) {
			continue;
		}
		vec3 l = lp - p;
		float zz = l.z / LAMP_GAP;
		float win = 1.0 - zz * zz;
		float d2 = dot(l, l) + 1.5;
		float att = win * win / d2;
		l /= sqrt(d2);
		att *= 0.30 + 0.70 * smoothstep(-0.1, 0.55, l.y); // a hood: less goes up the walls
		if (who.w > 0.0) {
			vec2 to = who.xz - p.xz;
			vec2 dir = l.xz;
			float len2 = max(dot(dir, dir), 0.0004);
			float t = clamp(dot(to, dir) / len2, 0.0, 6.0);
			float h = p.y + l.y * t - who.y;
			float r = mix(0.13, 0.24, smoothstep(0.5, 1.2, h)) * (1.0 - smoothstep(who.w - 0.22, who.w + 0.05, h) * 0.75);
			float miss = length(to - dir * t);
			float soft = 0.05 + t * 0.075;
			float hit = (1.0 - smoothstep(r - soft, r + soft, miss)) * (1.0 - smoothstep(who.w, who.w + 0.25, h));
			att *= 1.0 - 0.8 * hit;
		}
		d += att * max(dot(n, l), 0.0);
		vec3 hv = normalize(l + v);
		s += att * pow(max(dot(n, hv), 0.0001), shin) * norm;
	}
	diff = LAMP_COL * d * lamp_power;
	spec = LAMP_COL * s * lamp_power;
}

// The dim light from everywhere: sky above, wet street below, glowing haze from the street's ends.
vec3 ambient(vec3 n) {
	vec3 c = mix(vec3(0.075, 0.068, 0.060), vec3(0.120, 0.128, 0.145), n.y * 0.5 + 0.5);
	return c + vec3(0.090, 0.075, 0.055) * n.z * n.z;
}

// Shop and sign light near the ground, fading up the walls.
vec3 spill_light(vec3 p, vec3 n, vec4 sp) {
	float h = max(p.y, 0.0);
	return sp.rgb * 1.8 * exp(-h * 0.34) * (0.72 - 0.28 * n.y);
}
