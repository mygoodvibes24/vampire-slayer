shader_type spatial;
// What his wheels throw up from the wet road: torn grey puffs that stay behind, and drops of ink-white.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D paint : filter_linear_mipmap, repeat_enable;
uniform float much = 0.0; // 0..1
uniform float speed = 0.0; // m/s
uniform float red = 0.5;
varying float a;
varying float seed;
varying float drop;
void vertex() { // (the instance: x which wheel -1..1, y seed, z phase; the node sits at the motorcycle)
	vec3 q = INSTANCE_CUSTOM.xyz;
	float t = fract(TIME * 1.9 + q.z);
	seed = q.y + floor(TIME * 1.9 + q.z) * 0.37;
	drop = step(0.62, q.y);
	float r = fract(seed * 7.31), r2 = fract(seed * 3.77);
	float life = mix(0.34, 0.16, drop);
	vec3 p = vec3((r - 0.5) * 0.12 + (r - 0.5) * t * mix(0.9, 1.7, drop), 0.05 + t * mix(0.30, 1.0 * r2, drop) - drop * t * t * 0.7, (q.x > 0.0 ? 0.55 : -1.02) - t * life * speed * 0.55);
	vec3 w = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	vec3 to = normalize(CAMERA_POSITION_WORLD - w);
	vec3 x = normalize(cross(vec3(0.0, 1.0, 0.0), to)), y = cross(to, x);
	float size = mix(mix(0.18, 0.85, t), 0.020, drop);
	w += (x * VERTEX.x + y * VERTEX.y) * size;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
	a = much * (1.0 - t) * smoothstep(0.0, 0.08, t);
}
void fragment() {
	vec2 q = UV - 0.5;
	float n = texture(paint, UV * 0.35 + seed).r;
	float puff = smoothstep(0.02, 0.10, 0.34 + 0.40 * (n - 0.5) - length(q));
	float dot_ = step(length(q), 0.42);
	ALBEDO = mix(mix(vec3(0.27, 0.235, 0.26), vec3(0.50, 0.30, 0.30), red * step(0.5, n)), vec3(0.78, 0.70, 0.70), drop);
	ALPHA = a * mix(puff * 0.42, dot_ * 0.8, drop);
}
