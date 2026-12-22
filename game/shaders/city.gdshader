shader_type spatial;
render_mode unshaded, cull_back;
// Every solid thing in the street in one material. Meshes are built in world space
// (scripts/mesh_kit.gd): COLOR.rgb = tint, COLOR.a = how open to light the spot is,
// UV.x = surface (0 brick 1 stone 2 stucco 3 concrete 4 asphalt 5 planks 6 rust, 7 plain paint, 8 dark glass),
// UV.y = gloss.
#include "street_light.gdshaderinc"
uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray normal_arr : filter_linear_mipmap, repeat_enable;
const float TILE[7] = float[7](1.72, 2.8, 4.2, 3.4, 3.0, 1.5, 2.0); // metres per picture (a brick course is 7 cm)
varying vec3 wp;
varying vec3 wn;
varying flat vec2 kind;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = mat3(MODEL_MATRIX) * NORMAL;
	kind = UV;
}

void fragment() {
	vec3 n = normalize(wn);
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	vec3 v = normalize(eye - wp);
	int lay = int(kind.x + 0.5);
	vec3 t = abs(n.y) > 0.7 ? vec3(1.0, 0.0, 0.0) : normalize(cross(vec3(0.0, 1.0, 0.0), n));
	vec3 b = cross(n, t);
	vec2 uv = vec2(dot(wp, t), -dot(wp, b));
	float gloss = kind.y;
	vec3 alb = COLOR.rgb;
	if (lay >= 7) {
		alb *= sqrt(alb) * 1.2; // paint: deeper, so it never looks chalky under the lamps
	}
	float open = COLOR.a;
	vec3 col;
	if (lay == 8) {
		// dark glass: the hazy sky in it, a little uneven
		vec3 r = reflect(-v, normalize(n + vec3(sin(wp.y * 2.1 + wp.z), 0.0, cos(wp.y * 1.7 + wp.x)) * 0.03));
		float f = 0.10 + 0.9 * pow(1.0 - max(dot(n, v), 0.0), 4.0);
		vec3 diff;
		vec3 spec;
		lamp_light(wp, n, v, 0.75, vec4(0.0), diff, spec);
		vec4 sp = spill_at(wp + n * 3.0);
		col = (haze_color(vec3(r.x, abs(r.y), r.z)) * 1.6 + spill_light(wp, n, sp) * 0.35) * f * 1.6 + spec * 0.06 + alb * (diff * 0.4 + 0.03);
		col *= open;
	} else {
		if (lay < 7) {
			vec3 tuv = vec3(uv / TILE[lay], float(lay));
			alb *= lin(texture(albedo_arr, tuv).rgb);
			vec2 nm = texture(normal_arr, tuv).xy * 2.0 - 1.0;
			n = normalize(n + (t * nm.x + b * -nm.y) * 0.75);
			// big soft stains so a wall is never one flat tone
			alb *= 0.62 + 0.76 * texture(albedo_arr, vec3(uv * 0.055, 3.0)).g * 1.25;
		}
		vec3 diff;
		vec3 spec;
		lamp_light(wp, n, v, gloss, vec4(0.0), diff, spec);
		vec4 sp = spill_at(wp + normalize(wn) * 0.6);
		vec3 light = diff + ambient(n) + spill_light(wp, n, sp);
		float fr = 0.04 + 0.5 * gloss * pow(1.0 - max(dot(n, v), 0.0), 5.0);
		col = alb * light * open * under_him(wp, n) + (spec * (0.03 + 0.10 * gloss) + haze_color(reflect(-v, n)) * fr * gloss) * open;
	}
	ALBEDO = show(with_haze(col, wp, eye));
}
