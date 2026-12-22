shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;
// What a car of the traffic does to the road: the dark under it, the light of its headlamps ahead and the red one
// behind. One MultiMesh of flat cards laid from 4 m behind the car to 17 m ahead. INSTANCE_CUSTOM: half its
// width, half its length, brake lights, how much of it is out of the haze.
#include "street_light.gdshaderinc"
uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap, repeat_enable;
varying vec2 q; // metres: across, ahead
varying vec3 wp;
varying flat vec4 car;

void vertex() {
	car = INSTANCE_CUSTOM;
	q = vec2(VERTEX.x * 11.0, mix(-car.y - 4.0, car.y + 17.0, VERTEX.z));
	VERTEX = vec3(q.x, 0.0, q.y);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float l = distance(INV_VIEW_MATRIX[3].xyz, wp);
	float clear = (1.0 - haze_amount(l, 0.0)) * car.w;
	vec2 a = abs(q);
	float dark = (1.0 - smoothstep(car.y - 0.35, car.y + 0.45, a.y)) * (1.0 - smoothstep(car.x - 0.35, car.x + 0.5, a.x));
	// two beams, wider and weaker the further they go
	float f = q.y - car.y;
	float wide = 0.45 + max(f, 0.0) * 0.16;
	vec2 off = (vec2(q.x - 0.62, q.x + 0.62) - vec2(0.02, -0.02) * f) / wide;
	float beam = (exp(-off.x * off.x) + exp(-off.y * off.y)) * smoothstep(0.1, 1.8, f) * exp(-max(f - 1.8, 0.0) * 0.19) * (1.0 - smoothstep(11.0, 16.5, f)) / (0.75 + wide * 0.35);
	float r = -q.y - car.y;
	float red = exp(-q.x * q.x * 0.8) * smoothstep(-0.1, 0.5, r) * exp(-max(r, 0.0) * 0.9) * (1.0 - smoothstep(2.6, 3.9, r));
	float grain = 0.35 + 5.0 * texture(albedo_arr, vec3(wp.xz / 3.0, 4.0)).g;
	vec3 light = (vec3(1.0, 0.84, 0.60) * beam * 0.30 + vec3(1.0, 0.05, 0.02) * red * (0.10 + 0.34 * car.z)) * grain;
	light = light / (1.0 + light);
	ALBEDO = light * clear;
	ALPHA = dark * 0.93 * clear;
}
