shader_type spatial;
// The drawn picture of him, lit in hard steps: a key light that goes with whoever looks, solid black shadow with
// hatching at its edge, a red and a blue edge light that stand still in the street.
// The strokes lie on the body as it stands at rest (UV2.x, build/rig.py), so they go with the cloth and never swim.
// COLOR (body): r = may edge light fall there (none inside the face, in armpits, under the chin), b = how open it lies.
render_mode unshaded, cull_back;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float body = 1.0;
uniform vec3 key_dir = vec3(-0.72, 0.46, 0.52); // from the viewer
uniform vec3 red_dir = vec3(-0.95, 0.15, -0.35); // in the street
uniform vec3 blue_dir = vec3(0.95, 0.25, -0.30);
uniform vec3 red : source_color = vec3(0.86, 0.07, 0.06);
uniform vec3 blue : source_color = vec3(0.42, 0.60, 0.80);
uniform float gain = 1.25;
uniform float strokes = 62.0; // to a metre
uniform float night = 0.0; // the lamps are out (cold.gd): black but for his edge
uniform vec3 bars = vec3(0.0); // going down in the lift (cold_fight.gd): how much lies in shadow, how far the bars of light ran down him, how bright
global uniform float fury;
varying vec3 wn;
varying vec3 wp;
varying vec3 mark;
varying float along;
void vertex() {
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	mark = mix(vec3(0.62, 1.0, 1.0), COLOR.rgb, body); // (a flat blade seen from its edge must not turn red all over)
	along = mix((VERTEX.z + VERTEX.y * 0.8), UV2.x, body) * strokes;
}
float edge(float at, float x) { float w = clamp(fwidth(x), 0.004, 0.25); return smoothstep(at - w, at + w, x); }
void fragment() {
	vec3 n = normalize(wn);
	vec3 v = normalize(CAMERA_POSITION_WORLD - wp);
	vec3 pic = texture(tex, UV).rgb;
	float k = dot(n, normalize((INV_VIEW_MATRIX * vec4(key_dir, 0.0)).xyz)) - (1.0 - smoothstep(0.15, 0.6, mark.b)) * 0.45;
	float lit = edge(0.12, k);
	float bright = edge(0.62, k);
	float w = fwidth(along); // strokes to a pixel: too fine to draw, they become their mean tone
	float s = abs(fract(along) - 0.5) * 2.0;
	float band = smoothstep(-0.16, 0.30, k);
	float drawn = smoothstep(1.0 - band - 1.4 * w, 1.0 - band + 1.4 * w, s);
	// (none on skin, where strokes would look like scars: one more hard step there instead)
	float cloth = smoothstep(0.70, 0.80, mark.g);
	float stroke = mix(1.0, mix(step(0.5, band), mix(drawn, band, smoothstep(0.30, 0.55, w)), cloth), step(k, 0.30) * step(-0.16, k));
	float light = max(lit * stroke, 0.42 * stroke * edge(-0.16, k) * (1.0 - lit));
	vec3 c = pic * gain * mix(vec3(0.24, 0.13, 0.15), mix(vec3(0.80, 0.70, 0.68), vec3(1.15, 1.05, 1.0), bright), light);
	if (bars.x > 0.0) {
		float in_it = edge(0.60, abs(fract((wp.y + bars.y) / 0.62 + 0.10 * n.x) - 0.5) * 2.0) * bars.z;
		c *= mix(1.0, 0.34 + 0.92 * in_it, bars.x);
	}
	float rim = 1.0 - max(dot(n, v), 0.0);
	// (a narrow edge, never a patch: only this near the outline, which a broad side half turned away is not; nor where a
	// limb lies close by. How near: what is left of the turn to the outline, by how fast it turns here)
	float off = 0.5 * (1.0 - rim) / max(fwidth(rim), 1e-5) * -VERTEX.z * 2.0 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	float may = rim * mark.r * smoothstep(0.42, 0.62, mark.b) * smoothstep(0.034 + 0.016 * night, 0.024 + 0.012 * night, off);
	float r1 = edge(0.66 - 0.10 * night, may * min(smoothstep(0.05, 0.55, dot(n, normalize(red_dir))) * 1.25, 1.06));
	float r2 = edge(0.69 - 0.10 * night, may * min(smoothstep(0.05, 0.55, dot(n, normalize(blue_dir))) * 1.25, 1.06));
	float ink = smoothstep(0.004, 0.05, dot(pic, vec3(0.33)));
	c *= 1.0 - 0.985 * night;
	ink = max(ink, night);
	c = mix(c, red * (0.22 + 1.2 * sqrt(pic)), r1 * ink);
	c = mix(c, mix(blue, red, fury) * (0.18 + 1.1 * sqrt(pic)), r2 * ink * 0.9);
	// (and his blade: what is bright steel in the picture catches what light there is)
	c += vec3(0.42, 0.55, 0.66) * night * (1.0 - body) * smoothstep(0.28, 0.55, dot(pic, vec3(0.33)));
	ALBEDO = c;
}
