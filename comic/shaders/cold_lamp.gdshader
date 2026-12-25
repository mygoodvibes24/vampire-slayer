shader_type spatial;
// The three lamps of the cold room on their cords, all in one draw (INSTANCE_CUSTOM.x: how far each is lit). Right before the lens
// they are not drawn: no lamp hangs in the picture of a fight.
render_mode unshaded, cull_disabled;
#include "res://shaders/cold.gdshaderinc"
varying vec3 wn;
varying vec3 wp;
varying flat float kind;
varying flat float on;
void vertex() {
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	kind = floor(COLOR.a * 255.0 + 0.5);
	on = lamps[INSTANCE_ID % 3];
}
void fragment() {
	float far = length(wp - CAMERA_POSITION_WORLD);
	if (far < 1.8 && h2(floor(FRAGCOORD.xy)) > smoothstep(0.9, 1.8, far)) { discard; }
	vec3 n = normalize(wn) * (FRONT_FACING ? 1.0 : -1.0);
	vec3 o = vec3(0.045, 0.052, 0.066) + vec3(0.10, 0.12, 0.15) * edge(0.35, n.y * 0.5 + 0.5 * n.x);
	if (kind > 48.5 && kind < 49.5) { o = mix(vec3(0.05, 0.055, 0.07), vec3(0.93, 0.99, 1.0), on); }
	else if (!FRONT_FACING) { o = mix(o, vec3(0.62, 0.72, 0.78), on); }
	ALBEDO = mix(o, INK, night * (kind > 48.5 && kind < 49.5 ? 0.85 : 0.6));
}
