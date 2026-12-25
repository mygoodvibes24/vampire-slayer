shader_type spatial;
// Cold air, drawn in flat torn wisps: along the floor, most of it out through the door as it opens, and his breath (cold.gd).
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://shaders/cold.gdshaderinc"
uniform sampler2D paint : filter_linear_mipmap, repeat_enable;
uniform float much = 0.0; // of the floor's
varying vec3 wp;
varying flat vec4 own; // x: 0 the floor, 1 a breath; y: how old it is, 0..1; z: its own number
varying float far;
void vertex() {
	own = INSTANCE_CUSTOM;
	if (own.x > 0.5) { // (it always turns its face to the lens)
		vec3 c = MODEL_MATRIX[3].xyz;
		vec3 q = c + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.z) * length(MODEL_MATRIX[0].xyz);
		wp = q;
		POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(q, 1.0);
	} else {
		wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wp, 1.0);
	}
	far = length(wp - CAMERA_POSITION_WORLD);
}
void fragment() {
	vec3 p = wp - at;
	float a;
	vec2 m = UV * 2.0 - 1.0;
	if (own.x > 0.5) {
		float n = texture(paint, UV * 0.22 + own.z * 0.37 + own.y * 0.05).r;
		a = edge(0.40 + 0.55 * own.y, (1.0 - length(m)) * 0.75 + (n - 0.35) * 0.9) * (1.0 - smoothstep(0.55, 1.0, own.y)) * 0.42;
	} else {
		float n = texture(paint, p.xz * 0.085 + vec2(0.012, -0.055) * TIME).r * 0.6 + texture(paint, p.xz * 0.19 + vec2(-0.02, -0.09) * TIME).g * 0.4;
		float at_door = 1.0 - smoothstep(0.6, 3.4, length((p.xz - vec2(1.2, -0.3)) * vec2(1.0, 0.8)));
		float rim = smoothstep(1.0, 0.7, max(abs(m.x), abs(m.y)));
		a = edge(0.555, n + 0.16 * at_door * much + 0.05 * much) * rim * (0.13 + 0.36 * much * at_door);
		a *= smoothstep(0.8, 2.0, far) * step(p.z, 9.0) * (p.z < -0.15 ? much : 1.0);
	}
	ALBEDO = vec3(0.66, 0.78, 0.88);
	ALPHA = a * (1.0 - night);
}
