// Every car. COLOR.rgb = paint; the ORM map's red channel marks paint. With DRIVES defined it is one of the
// traffic's (traffic.gd): its wheels turn, it dips on its springs and its lamps burn.
#include "street_light.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D orm_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 wp;
varying vec3 paint;
#ifdef DRIVES
uniform vec4 wheels; // z of the front axle, z of the rear one, height of both, half the car's length (the model's own metres)
uniform vec4 head; // x of the outer and the inner headlamp, their height, their radius
uniform vec4 tail; // the tail lights: from this x to that x, from this height to that height
varying vec3 at; // in the model
varying flat vec4 now; // turn of the wheels, dip of the nose, brake lights, how far the haze has him
varying float part; // 0 body, 1 front wheel, 2 rear wheel, 3 the driver
#endif

void vertex() {
#ifdef DRIVES
	now = INSTANCE_CUSTOM;
	part = UV2.x;
	at = VERTEX;
	if (part > 0.5 && part < 2.5) {
		float s = sin(now.x);
		float c = cos(now.x);
		mat2 r = mat2(vec2(c, s), vec2(-s, c)); // y, z about the axle: forward
		vec2 o = vec2(wheels.z, part < 1.5 ? wheels.x : wheels.y);
		VERTEX.yz = r * (VERTEX.yz - o) + o;
		NORMAL.yz = r * NORMAL.yz;
		TANGENT.yz = r * TANGENT.yz;
		BINORMAL.yz = r * BINORMAL.yz;
	} else {
		VERTEX.y -= now.y * VERTEX.z; // it leans on its springs, the wheels stay down
	}
#endif
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	paint = COLOR.rgb;
}

void fragment() {
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	vec3 v = normalize(eye - wp);
#ifdef DRIVES
	// it never stops the camera, so what is right before the lens melts away
	float gap = distance(eye, wp);
	if (gap < 1.0 && fract(dot(floor(FRAGCOORD.xy), vec2(0.7548777, 0.5698403))) > smoothstep(0.45, 1.0, gap)) {
		discard;
	}
#endif
	vec2 nm = texture(normal_tex, UV).xy * 2.0 - 1.0;
	vec3 vn = normalize(TANGENT * nm.x + BINORMAL * nm.y + NORMAL * sqrt(max(1.0 - dot(nm, nm), 0.05)));
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(vn, 0.0)).xyz);
	vec3 a = lin(texture(albedo_tex, UV).rgb);
	vec3 orm = texture(orm_tex, UV).rgb;
	float lum = dot(a, vec3(0.3, 0.59, 0.11));
	vec3 alb = mix(a, paint * clamp(lum / 0.18, 0.2, 1.5), orm.r);
	alb *= mix(0.45, 1.0, smoothstep(0.15, 0.8, wp.y)); // road dirt
#ifdef DRIVES
	if (part > 0.5 && part < 2.5) { // a tyre, a steel rim with holes, a hub cap
		vec2 d = at.zy - vec2(part < 1.5 ? wheels.x : wheels.y, wheels.z);
		float r = length(d) / wheels.z;
		float hole = smoothstep(0.55, 0.75, sin(atan(d.y, d.x) * 8.0)) * smoothstep(0.30, 0.33, r) * smoothstep(0.52, 0.48, r);
		float steel = smoothstep(0.655, 0.635, r) * step(UV.x, 0.01);
		alb = mix(vec3(0.016, 0.016, 0.017), mix(vec3(0.085, 0.08, 0.072), vec3(0.26), smoothstep(0.57, 0.6, r) + smoothstep(0.24, 0.22, r)) * (1.0 - 0.94 * hole), steel);
		orm = vec3(0.0, mix(0.85, 0.35, steel), steel * 0.6);
	} else if (part > 2.5) {
		alb = vec3(0.012);
		orm = vec3(0.0, 0.9, 0.0);
	}
#endif
	float g = clamp(mix(1.0 - orm.g, 0.72, orm.r), 0.1, 0.92);
	vec3 diff;
	vec3 spec;
	lamp_light(wp, n, v, g, vec4(0.0), diff, spec);
	vec4 sp = spill_at(wp);
	vec3 r = reflect(-v, n);
	float f = 0.06 + 0.94 * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 5.0);
	float beads = 0.75 + 0.5 * texture(albedo_arr, vec3(wp.xz * 0.9 + wp.y, 4.0)).g * 3.0;
	vec3 col = alb * (diff + ambient(n) + spill_light(wp, n, sp)) * mix(0.35, 1.0, smoothstep(0.1, 0.6, wp.y));
	col += (haze_color(vec3(r.x, abs(r.y), r.z)) * 2.6 + sp.rgb * 0.25 * max(-r.y + 0.4, 0.0)) * max(f, orm.b * 0.5) * g;
	col *= under_him(wp, n);
	col += spec * (0.05 + 0.3 * orm.b) * beads;
#ifdef DRIVES
	vec2 side = vec2(abs(at.x), at.y);
	if (at.z > wheels.w * 0.75 && n.y < 0.75) {
		float d = min(distance(side, head.xz), distance(side, head.yz));
		col += vec3(1.0, 0.86, 0.62) * (smoothstep(head.w * 1.15, head.w * 0.7, d) * 7.0 + 0.22 * smoothstep(head.w * 2.4, head.w, d));
	} else if (at.z < -wheels.w * 0.8 && n.y < 0.75) {
		vec2 e = smoothstep(vec2(tail.x, tail.z) - 0.015, vec2(tail.x, tail.z) + 0.015, side) * smoothstep(vec2(tail.y, tail.w) + 0.015, vec2(tail.y, tail.w) - 0.015, side);
		col += vec3(1.0, 0.045, 0.02) * e.x * e.y * (0.35 + 3.0 * lum) * (0.8 + 4.2 * now.z);
	}
	col = with_haze(col, wp, eye);
	ALBEDO = show(mix(col, haze_color(-v), now.w));
#else
	ALBEDO = show(with_haze(col, wp, eye));
#endif
}
