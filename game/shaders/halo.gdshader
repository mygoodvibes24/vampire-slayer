shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// The glow round a light in wet air. One MultiMesh of cards; INSTANCE_CUSTOM.x = size in metres,
// COLOR = light (a = strength).
#include "street_light.gdshaderinc"
varying float fade;

void vertex() {
	vec3 c = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	float l = distance(c, eye);
	float size = INSTANCE_CUSTOM.x;
	vec3 to = (eye - c) / max(l, 0.001);
	vec3 p = c + to * min(size * 0.2, l * 0.4) + (right * VERTEX.x + up * VERTEX.y) * size;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
	fade = exp(-l * 0.0075) * smoothstep(size * 0.15, size * 0.7, l);
	if (abs(abs(c.x) - LAMP_X) < 0.4 && abs(c.y - LAMP_Y) < 0.6) { // a street lamp's own
		fade *= lamp_on(c.z);
	}
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float g = max(1.0 - r, 0.0);
	float a = g * g * g * 0.42 + exp(-r * r * 90.0) * 0.8;
	ALBEDO = COLOR.rgb * COLOR.a * a * fade; // added on top of the finished picture
}
