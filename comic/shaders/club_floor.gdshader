shader_type spatial;
// The dance floor of The Lantern: tiles a metre each, lit from below, red and violet and here and there a pale one; the
// spots of the ball run over them. Under everybody's feet it is dark, away from the stage. In a fight they are dimmer.
render_mode unshaded, cull_back;
#include "res://shaders/club.gdshaderinc"
uniform sampler2D paint : filter_linear_mipmap, repeat_enable;
uniform vec4 folk[5]; // place of the feet, w: how dark
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 p = wp - at;
	vec2 q = p.xz, f = fract(q), w = fwidth(q);
	vec2 id = floor(q);
	float a = h2(id + 1.7), b = h2(id + 9.1);
	float beat = floor(TIME * 1.05 + b * 3.0);
	float now = h2(id + beat * 0.71);
	vec3 c = a < 0.44 ? vec3(0.62, 0.050, 0.075) : (a < 0.62 ? vec3(0.34, 0.075, 0.42) : (a < 0.76 ? vec3(0.17, 0.045, 0.13) : (a < 0.91 ? vec3(0.80, 0.14, 0.17) : vec3(0.92, 0.50, 0.46))));
	c *= mix(0.62, 1.12, step(0.42, now));
	vec3 hand = texture(paint, q * 0.37 + a).rgb;
	c *= 0.86 + 0.22 * edge(0.52, hand.r);
	// brighter in the middle of each, toward the stage a long sheen of it
	c *= 0.82 + 0.30 * edge(0.30, 0.5 - length(f - 0.5) + 0.10 * hand.g);
	vec3 v = normalize(wp - CAMERA_POSITION_WORLD);
	float sheen = smoothstep(4.5, 0.4, abs(p.x - 0.5 * (CAMERA_POSITION_WORLD.x - at.x) * (1.0 - smoothstep(4.0, 20.0, p.z)))) * smoothstep(-0.34, -0.06, v.y) * hot;
	c += vec3(0.46, 0.050, 0.070) * sheen * edge(0.46, hand.g * 0.6 + 0.3);
	c *= mix(0.40, 1.0, dim);
	c += vec3(0.75, 0.52, 0.72) * spots(p, TIME) * mix(0.22, 0.75, dim);
	// scratches, and the lead between them
	float scr = abs(texture(paint, q * 0.23 + 0.4).r - 0.5);
	c *= 1.0 - 0.35 * (1.0 - smoothstep(0.004, 0.004 + fwidth(scr), scr)) * step(0.5, hand.g);
	vec2 l = 1.0 - smoothstep(vec2(0.016), vec2(0.016) + 1.5 * w, min(f, 1.0 - f));
	c = mix(c, INK, max(l.x, l.y) * (1.0 - smoothstep(0.2, 0.6, max(w.x, w.y))));
	float dark = 0.0;
	for (int i = 0; i < 5; i++) {
		vec2 d = wp.xz - folk[i].xz;
		d.y = d.y > 0.0 ? d.y * 1.0 : d.y * 0.50;
		dark = max(dark, folk[i].w * (1.0 - edge(0.34, length(d) + 0.05 * hand.r)) * step(abs(wp.y - folk[i].y), 0.3));
	}
	c *= 1.0 - 0.92 * dark;
	ALBEDO = haze(c, p, length(wp - CAMERA_POSITION_WORLD) * 0.8);
}
