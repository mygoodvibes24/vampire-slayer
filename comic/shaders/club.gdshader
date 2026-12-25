shader_type spatial;
// The rooms of The Lantern (make/club/club.py), so far in plain grey: light from above, ink along every edge.
// Every wall is seen from inside only: a camera that has to stand behind one looks through it.
render_mode unshaded, cull_back;
varying vec3 wn;
varying vec3 wp;
varying flat float kind;
varying vec3 tone;
void vertex() {
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	kind = floor(COLOR.a * 255.0 + 0.5);
	tone = COLOR.rgb;
}
void fragment() {
	vec3 n = normalize(wn);
	float grey = 0.26 + 0.12 * n.y + 0.05 * n.x + 0.45 * dot(tone, vec3(0.33));
	if (kind == 30.0) { grey = 0.9; }
	vec2 px = fwidth(UV);
	float p1 = max(px.x, px.y);
	vec2 m = min(UV, UV2 - UV);
	vec2 on = vec2(step(0.001, UV2.x), step(0.001, UV2.y)) * (1.0 - smoothstep(0.10, 0.45, p1 / max(UV2.yx, vec2(0.001))));
	vec2 rim = (1.0 - smoothstep(vec2(0.01), vec2(0.01 + 1.2 * p1), m)) * on;
	ALBEDO = mix(vec3(grey), vec3(0.02), clamp(max(rim.x, rim.y), 0.0, 1.0));
}
