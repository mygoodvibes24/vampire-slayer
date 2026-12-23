shader_type spatial;
// The practice dummies: plain shapes in two inks, a hard shadow and a few strokes.
render_mode unshaded, cull_back;
uniform vec3 tone : source_color = vec3(0.42, 0.30, 0.22);
uniform vec3 band : source_color = vec3(0.45, 0.04, 0.035);
uniform float hurt = 0.0;
varying vec3 wn;
varying vec3 at;
void vertex() { wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz; at = VERTEX; }
void fragment() {
	float k = dot(normalize(wn), normalize((INV_VIEW_MATRIX * vec4(-0.72, 0.46, 0.52, 0.0)).xyz));
	float t = (at.y + (at.x + at.z) * 0.5) * 38.0, w = fwidth(t);
	float s = abs(fract(t) - 0.5) * 2.0, b = smoothstep(-0.16, 0.34, k);
	float light = mix(smoothstep(1.0 - b - 1.4 * w, 1.0 - b + 1.4 * w, s), b, smoothstep(0.3, 0.55, w)) * step(-0.16, k);
	light = mix(light, 1.0, step(0.34, k));
	vec3 c = COLOR.r > 0.5 ? tone : band;
	c = mix(c * 0.10, c * (k > 0.7 ? 1.35 : 0.9), light);
	ALBEDO = mix(c, vec3(0.95, 0.88, 0.78), hurt);
}
