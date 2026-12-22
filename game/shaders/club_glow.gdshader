shader_type spatial;
render_mode unshaded, cull_back;
// What shines in The Lantern. COLOR = colour, a = how bright / 10; UV = its picture; UV2 = how it burns
// (tools/club/kit.py: 0 steady, 1 on the mains, 2 on the beat, 3 flickers, 4 a flame, 5 the dance floor, 6 the wall
// of lights, 7 a tube that is going, 8 a tank) and its own moment.
#include "street_light.gdshaderinc"
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
varying vec3 wp;
varying flat float on;
varying flat float how;

float rnd(float a) {
	return fract(sin(mod(a, 311.0) * 12.9898) * 437.585);
}

void vertex() {
	wp = VERTEX;
	how = UV2.x;
	float ph = UV2.y;
	float go = club_main.z;
	float beat = club_main.w;
	vec2 w = club_state(wp);
	bool big = wp.x > -11.0 && wp.x < 11.0 && wp.z > 310.4;
	on = 1.0;
	if (how == 1.0) {
		on = 0.03 + 0.97 * w.y;
	} else if (how == 2.0) {
		on = 0.35 + go * (0.25 + 0.9 * exp(-fract(beat + ph) * 3.5));
	} else if (how == 4.0) {
		on = 0.85 + 0.15 * sin(TIME * 9.0 + ph * 5.0) * sin(TIME * 5.3 + ph * 11.0);
	} else if (how == 5.0) {
		float turn = floor(beat);
		float lit = rnd(ph * 97.0 + turn * 3.7 + floor(wp.x) * 0.0) > 0.45 ? 1.0 : 0.10;
		on = mix(0.05, lit * (0.45 + 0.55 * exp(-fract(beat) * 2.0)), go);
	} else if (how == 6.0) {
		on = 1.0;
	} else if (how == 7.0) {
		float s = sin(TIME * 31.0) + sin(TIME * 47.3 + 1.0) + sin(TIME * 13.1) + sin(TIME * 2.1) * 1.4;
		on = (s > 0.9 ? 0.06 : (s > 0.3 ? 0.4 : 1.0)) * (wp.x < -11.2 ? w.y : 1.0) + 0.02;
	}
	if (big && how != 4.0) {
		on *= 0.12 + 0.88 * max(w.x, w.y); // (when the lights go, they all go)
	}
}

void fragment() {
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	vec3 c = lin(texture(atlas, UV).rgb) * COLOR.rgb * COLOR.a * 10.0 * on;
	if (how == 6.0) { // bars that jump with the music; without it, one row of red
		float col = floor(wp.x * 3.33 + 40.0);
		float h = (0.25 + 0.75 * rnd(col * 1.7 + floor(club_main.w * 2.0) * 5.3)) * (1.0 - 0.45 * fract(club_main.w * 2.0));
		float y = (wp.y - 2.2) / 3.4;
		c *= mix(step(y, 0.09), step(abs(y - 0.5) * 2.0, h) * 1.25 + 0.03, club_main.z);
		c = mix(vec3(c.r + c.b * 0.3, 0.0, 0.0), c, club_main.z);
	} else if (how == 5.0) {
		vec2 g = abs(fract(wp.xz) - 0.5);
		c *= 0.35 + 0.65 * smoothstep(0.5, 0.1, max(g.x, g.y)) + 0.5 * smoothstep(0.42, 0.46, max(g.x, g.y));
		c += club_mean(wp) * 0.06;
	} else if (how == 8.0) {
		float top = 1.35 + 0.02 * sin(TIME * 1.3 + wp.x * 9.0);
		float bub = sin(wp.y * 40.0 - TIME * 3.0 + sin(wp.x * 31.0) * 6.0) * sin(wp.x * 57.0 + wp.z * 43.0);
		c *= wp.y > top ? 0.10 : 0.35 + 0.8 * smoothstep(0.3, top, wp.y) + 0.5 * smoothstep(0.92, 1.0, bub);
	}
	vec3 d = wp - eye;
	float l = length(d);
	ALBEDO = show(mix(c, with_haze(c, wp, eye), 0.7));
}
