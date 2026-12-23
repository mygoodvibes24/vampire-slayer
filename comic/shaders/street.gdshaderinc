// What everything in Merrow Street shares: the light of the lamps and the red signs as it was worked out beforehand
// (make/street/bake.py), the painter's hand (make/street/paint.py), the haze, and lines and strokes that stay sharp.
uniform sampler2D paint : filter_linear_mipmap, repeat_enable; // r washes, g dry brush, b spatter
uniform sampler2D lights : filter_linear, repeat_disable; // three strips: his left wall, his right wall, the ground
const vec3 MOON = vec3(-0.085, 0.262, 1.0); // where it stands (street.gd MOON)
const vec3 HOT = vec3(0.84, 0.125, 0.115);

float edge(float at, float x) { float w = clamp(fwidth(x), 0.002, 0.3); return smoothstep(at - w, at + w, x); }

vec3 light_at(float strip, float across, float z) { // (across: height on a wall, x + 12.8 on the ground; metres)
	vec3 l = texture(lights, vec2((z + 128.0) / 204.0, (clamp(across, 0.15, 25.4) / 25.6 + strip) / 3.0)).rgb;
	l.rg *= smoothstep(-128.0, -118.0, z) * smoothstep(76.0, 66.0, z);
	return l;
}

vec3 night(vec3 c, vec3 p, vec3 eye) { // haze: red toward the moon, thicker near the ground
	vec3 d = p - eye;
	float far = length(d);
	float toward = 0.5 + 0.5 * dot(normalize(d.xz), normalize(MOON.xz));
	vec3 mist = mix(vec3(0.165, 0.070, 0.080), vec3(0.350, 0.088, 0.092), toward * toward);
	float a = 1.0 - exp(-pow(far / 122.0, 1.6));
	a *= mix(1.0, 0.62, smoothstep(6.0, 45.0, p.y));
	float low = (1.0 - exp(-far / 42.0)) * exp(-max(p.y, 0.0) / 2.6) * smoothstep(6.0, 22.0, far);
	c = mix(c, mist, a);
	return mix(c, mix(vec3(0.245, 0.172, 0.186), mist * 1.28, smoothstep(30.0, 110.0, far)), low * 0.74);
}

// (every colour here is as one sees it: this renderer shows a shader's numbers as they are)
// strokes of a pen, thicker where it is darker; too fine to draw they become their mean tone
float hatch(float along, float tone) {
	float w = fwidth(along);
	float s = abs(fract(along) - 0.5) * 2.0;
	return mix(smoothstep(1.0 - tone - 1.4 * w, 1.0 - tone + 1.4 * w, s), tone, smoothstep(0.28, 0.6, w));
}
