shader_type spatial;
// A red shadow of Dominic, where he was a moment ago (scripts/shades.gd): flat red with an inky edge, solid at first,
// then eaten away in slanting strokes. It is never drawn over anybody he fights.
render_mode unshaded, cull_back, shadows_disabled;
uniform float left = 1.0; // 1: just now, 0: gone
uniform vec3 him; // his own feet: none of it comes before him
uniform vec4 folk[4]; // the feet of the others, w: how tall (0: nobody)
varying vec3 wn;
varying vec3 wp;
void vertex() {
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 to = wp - CAMERA_POSITION_WORLD;
	float s = fract((FRAGCOORD.x + FRAGCOORD.y * 0.8) / max(VIEWPORT_SIZE.y / 72.0, 5.0));
	if (s > left * 1.55 || length(to) < 0.9) { discard; }
	vec2 look = normalize(to.xz), he = him.xz - CAMERA_POSITION_WORLD.xz;
	float deep = dot(he, look);
	if (length(to.xz) < deep + 0.10 && length(he - look * deep) < 0.42) { discard; }
	for (int i = 0; i < 4; i++) {
		if (folk[i].w > 0.0) {
			vec2 way = look, at = folk[i].xz - CAMERA_POSITION_WORLD.xz;
			float along = dot(at, way);
			float high = CAMERA_POSITION_WORLD.y + to.y * along / max(length(to.xz), 0.01) - folk[i].y;
			if (along > 0.0 && length(at - way * along) < 0.29 + 0.09 * s && high > -0.1 && high < folk[i].w) { discard; }
		}
	}
	float k = dot(normalize(wn), -normalize(to));
	float w = clamp(fwidth(k), 0.01, 0.3);
	vec3 c = mix(vec3(0.20, 0.006, 0.009), vec3(0.56, 0.022, 0.024), smoothstep(0.1, 0.85, left));
	ALBEDO = mix(vec3(0.030, 0.004, 0.006), c, smoothstep(0.44 - w, 0.44 + w, k));
}
