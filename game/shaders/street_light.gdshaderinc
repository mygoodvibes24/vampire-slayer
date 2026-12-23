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
const vec3 LAMP_COL = vec3(1.0, 0.80, 0.55);
const vec4 SPILL_RECT = vec4(-48.0, -132.0, 96.0, 264.0); // x, z, width, length

uniform sampler2D spill_map : filter_linear, repeat_disable, hint_default_black;
uniform float lamp_power = 95.0;

uniform float exposure = 1.0;

// his rage (rage.gd, main.gd): how far every colour but red has gone out of the world
global uniform float fury;

// a shot going off: where, and how bright (0: none). One light for the whole street, put there by effects.gd
global uniform vec4 flash;
// which street lamps burn (street.gd lamps()): x: every one with less z is out; y, z: the pair at z = y burns at that
// power; w: the blackout, 0 to 1: how dark the windows over the street and the high-rises are
global uniform vec4 lamps;
// where Dominic's feet are when he is up on a car or the bus (xyz), and how dark his shadow there is (w); main.gd
global uniform vec4 on_top;

// ---- inside The Lantern (everything beyond z 200, club.gd): its light was worked out beforehand (tools/club). People
// read theirs from one picture of the whole club: how much comes there (left: as it is, right: with the other lights),
// and below each, which way it comes from.
global uniform sampler2D people_light : filter_linear, repeat_disable;
global uniform vec4 club_main; // the big room: its two states of light, how hard the music goes (0: stopped), beats so far
global uniform vec4 club_back; // the rooms behind it: battery light, mains, and how dark the cellar is
global uniform vec4 beam0; // four lamps over the dance floor: which way each looks, how bright
global uniform vec4 beam1;
global uniform vec4 beam2;
global uniform vec4 beam3;

// ---- the ride (ride.gd): Dominic's cellar and the road to the city, a film's own light. `ride_air`: rgb the haze low over
// the ground, a: how thick (below 0: we are not there, the street's own light holds); `ride_sky`: rgb what comes from
// all round, a: how much the city's fires show at the end of the road (+z). Two lamps the film places, the sword's
// distance off or a moon's: where and how strong, and their colour (a: 0 a lamp, 1 far away: no falling off). And the
// headlamp of the motorcycle, which burns in the street too.
global uniform vec4 ride_air;
global uniform vec4 ride_sky;
global uniform vec4 ride_key;
global uniform vec4 ride_key_col;
global uniform vec4 ride_fill;
global uniform vec4 ride_fill_col;
global uniform vec4 ride_beam; // the headlamp: where, how strong (0: out)
global uniform vec4 ride_way; // and which way it looks
global uniform vec4 ride_room; // the cellar's two states of light (as club_state())

bool riding() {
	return ride_air.a >= 0.0;
}

bool in_club(vec3 p) {
	return p.z > 200.0;
}

vec2 club_state(vec3 p) {
	if (p.z < -300.0) {
		return ride_room.xy;
	}
	if (p.x < -11.2) {
		return club_back.xy;
	}
	if (p.x > 12.0 && p.z > 315.0) { // the cellar
		return vec2(1.0 - club_back.z, 0.0);
	}
	return p.z < 310.2 || p.x > 12.0 ? vec2(1.0, 0.0) : club_main.xy;
}

vec3 club_mean(vec3 p) {
	vec2 u = clamp((p.xz - vec2(-32.0, 300.0)) / 128.0, vec2(0.002), vec2(0.498));
	vec2 w = club_state(p);
	vec3 a = texture(people_light, u).rgb;
	vec3 b = texture(people_light, u + vec2(0.5, 0.0)).rgb;
	return (a * a * w.x + b * b * w.y) * 4.0;
}

vec3 club_way(vec3 p) {
	vec2 u = clamp((p.xz - vec2(-32.0, 300.0)) / 128.0, vec2(0.002), vec2(0.498)) + vec2(0.0, 0.5);
	vec2 w = club_state(p);
	return ((texture(people_light, u).rgb - 0.5) * w.x + (texture(people_light, u + vec2(0.5, 0.0)).rgb - 0.5) * w.y) * 4.0 / max(w.x + w.y, 0.01);
}

vec3 one_beam(vec3 p, vec3 n, vec3 at, vec4 b, vec3 col) {
	vec3 d = p - at;
	float l2 = dot(d, d);
	d /= sqrt(l2);
	float c = smoothstep(0.955, 0.985, dot(d, b.xyz));
	return col * (c * b.w * 26.0 / l2 * (0.25 + 0.75 * max(-dot(n, d), 0.0)));
}

// the lamps that swing over the dance floor (club.gd turns them)
vec3 beams(vec3 p, vec3 n) {
	if (p.z < 310.4 || p.x < -11.0 || p.x > 11.0) {
		return vec3(0.0);
	}
	return one_beam(p, n, vec3(-5.6, 5.3, 315.2), beam0, vec3(1.0, 0.10, 0.25)) + one_beam(p, n, vec3(5.6, 5.3, 315.2), beam1, vec3(0.45, 0.15, 1.0))
		+ one_beam(p, n, vec3(-5.6, 5.3, 322.8), beam2, vec3(0.15, 0.35, 1.0)) + one_beam(p, n, vec3(5.6, 5.3, 322.8), beam3, vec3(1.0, 0.20, 0.55));
}

float under_him(vec3 p, vec3 n) {
	vec3 d = p - on_top.xyz;
	float r = dot(d.xz, d.xz);
	return 1.0 - on_top.w * step(0.4, n.y) * smoothstep(0.35, 0.1, abs(d.y)) * min(0.62 * exp(-r * 9.0) + 0.30 * exp(-r * 1.8), 1.0);
}

float lamp_on(float z) {
	return step(lamps.x, z) * (abs(z - lamps.y) < 1.0 ? lamps.z : 1.0);
}

// The Compatibility renderer hands textures over as stored (sRGB) and turns ALBEDO from sRGB to linear
// after this code, with a cubic that crushes the darks. The street's light is worked out in linear, so
// pictures go through lin() on the way in and every result through show() on the way out: a soft
// shoulder for the lamps, then the exact inverse of the engine's own step.
vec3 lin(vec3 c) {
	return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878);
}

vec3 show_blood(vec3 c, float blood) { // (blood: 1 is what stays red in his rage whatever happens)
	c = max(c, vec3(0.0)) * exposure;
	c = c * (1.0 + c / 12.0) / (1.0 + c);
	c = min(c, vec3(1.0));
	if (fury > 0.0) {
		float red = smoothstep(0.42, 0.80, (c.r - max(c.g, c.b)) / (c.r + 0.004));
		float l = dot(c, vec3(0.34, 0.52, 0.14));
		float f = fury;
		if (f > 1.0) { // in The Lantern, which is red from end to end: there its light goes too, and only blood stays
			f -= 1.0;
			red *= 0.12;
			l *= 1.35;
		}
		c = mix(c, vec3(l) * vec3(1.03, 0.97, 0.95), f * (1.0 - max(red, blood)));
	}
	vec3 a = 0.682171111 + 0.305306011 * sqrt(c);
	return (sqrt(vec3(0.000156822) + 4.0 * a * c) - 0.012522878) / (2.0 * a);
}

vec3 show(vec3 c) {
	return show_blood(c, 0.0);
}

vec3 haze_color(vec3 dir) {
	if (riding()) {
		float high = clamp(dir.y, 0.0, 1.0);
		float to_city = max(dir.z, 0.0);
		to_city *= to_city;
		vec3 night = ride_air.rgb * mix(1.0, 0.16, smoothstep(0.0, 0.55, high));
		return night + vec3(0.115, 0.044, 0.014) * ride_sky.a * to_city * to_city * (1.0 - smoothstep(0.0, 0.30, high));
	}
	float up = clamp(dir.y, 0.0, 1.0);
	vec3 c = mix(vec3(0.074, 0.069, 0.062), vec3(0.017, 0.0185, 0.022), smoothstep(0.0, 0.62, up));
	// the glow of the city at the ends of the street
	float along = abs(dir.z);
	c += vec3(0.060, 0.049, 0.036) * along * along * along * along * (1.0 - smoothstep(0.02, 0.42, up));
	return c;
}

float haze_amount(float dist, float y) {
	if (riding()) {
		return 1.0 - exp(-max(dist - 2.0, 0.0) * ride_air.a * mix(1.0, 0.35, clamp(y / 90.0, 0.0, 1.0)));
	}
	float dens = 0.0105 * mix(1.0, 0.45, clamp(y / 70.0, 0.0, 1.0));
	return 1.0 - exp(-max(dist - 3.0, 0.0) * dens);
}

vec3 with_haze(vec3 col, vec3 p, vec3 eye) {
	vec3 d = p - eye;
	float l = length(d);
	if (in_club(p)) { // smoke, lit by what is lit there
		return mix(col, (club_mean(p - d * 0.35) * vec3(0.17, 0.15, 0.19) + 0.002), 1.0 - exp(-max(l - 1.5, 0.0) * 0.026));
	}
	return mix(col, haze_color(d / max(l, 0.001)), haze_amount(l, p.y));
}

vec4 spill_at(vec3 p) {
	return texture(spill_map, (p.xz - SPILL_RECT.xy) / SPILL_RECT.zw);
}

void one_lamp(vec3 p, vec3 n, vec3 v, float shin, vec4 at, vec4 col, inout vec3 diff, inout vec3 spec) {
	vec3 l = at.xyz - p;
	float d2 = dot(l, l);
	l /= sqrt(max(d2, 0.0001));
	float att = at.w * (col.a > 0.5 ? 1.0 : 1.0 / (d2 + 0.12));
	diff += col.rgb * att * max(dot(n, l) * 0.94 + 0.06, 0.0);
	spec += col.rgb * att * pow(max(dot(n, normalize(l + v)), 0.0001), shin) * (shin + 8.0) * 0.04;
}

// the headlamp: a hot middle, a flat cut at the top as headlamps have, and spill close by
void headlamp(vec3 p, vec3 n, vec3 v, float shin, inout vec3 diff, inout vec3 spec) {
	vec3 l = ride_beam.xyz - p;
	float d2 = dot(l, l);
	l /= sqrt(max(d2, 0.0001));
	float c = dot(-l, ride_way.xyz);
	float cone = smoothstep(0.86, 0.975, c) * 0.35 + smoothstep(0.965, 0.997, c) + smoothstep(0.2, 1.0, c) * 0.012;
	float att = ride_beam.w * cone / (d2 + 1.0) * (1.0 + sqrt(d2) * 0.10);
	diff += vec3(1.0, 0.84, 0.60) * att * max(dot(n, l) * 0.9 + 0.1, 0.0);
	spec += vec3(1.0, 0.86, 0.64) * att * pow(max(dot(n, normalize(l + v)), 0.0001), shin) * (shin + 8.0) * 0.04;
}

// Light on a matt surface (diff) and the glint of a wet one (spec) from the four nearest lamps.
// `who` (xyz = a person's feet, w = his height, 0 = none) throws his soft shadow away from each lamp.
void lamp_light(vec3 p, vec3 n, vec3 v, float gloss, vec4 who, out vec3 diff, out vec3 spec) {
	float d = 0.0;
	float s = 0.0;
	float shin = exp2(3.0 + gloss * 6.5);
	float norm = (shin + 8.0) * 0.04;
	if (riding()) {
		diff = vec3(0.0);
		spec = vec3(0.0);
		one_lamp(p, n, v, shin, ride_key, ride_key_col, diff, spec);
		one_lamp(p, n, v, shin, ride_fill, ride_fill_col, diff, spec);
		if (ride_beam.w > 0.0) {
			headlamp(p, n, v, shin, diff, spec);
		}
		return;
	}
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
		att *= lamp_on(lp.z);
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
	if (ride_beam.w > 0.0) {
		headlamp(p, n, v, shin, diff, spec);
	}
	if (flash.w > 0.0) {
		vec3 l = flash.xyz - p;
		float d2 = dot(l, l) + 0.10;
		l /= sqrt(d2);
		float att = flash.w / d2;
		vec3 hv = normalize(l + v);
		diff += vec3(1.0, 0.70, 0.40) * att * (max(dot(n, l), 0.0) * 0.9 + 0.1);
		spec += vec3(1.0, 0.75, 0.45) * att * pow(max(dot(n, hv), 0.0001), shin) * norm * 0.7;
	}
}

// The dim light from everywhere: sky above, wet street below, glowing haze from the street's ends.
vec3 ambient(vec3 n) {
	if (riding()) {
		return ride_sky.rgb * (0.55 + 0.45 * n.y);
	}
	vec3 c = mix(vec3(0.045, 0.041, 0.037), vec3(0.070, 0.076, 0.088), n.y * 0.5 + 0.5);
	return c + vec3(0.060, 0.050, 0.038) * n.z * n.z;
}

// Shop and sign light near the ground, fading up the walls.
vec3 spill_light(vec3 p, vec3 n, vec4 sp) {
	float h = max(p.y, 0.0);
	return sp.rgb * 1.8 * exp(-h * 0.34) * (0.72 - 0.28 * n.y);
}
