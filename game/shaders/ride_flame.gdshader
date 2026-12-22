shader_type spatial;
render_mode unshaded, cull_disabled;
// What glows in the cellar and in the yard: COLOR = colour, a = how bright / 10; UV.x: 4 a flame, else steady.
#include "street_light.gdshaderinc"
varying float on;

void vertex() {
	on = UV.x > 3.5 ? 0.85 + 0.15 * sin(TIME * 9.0 + UV.y * 5.0) * sin(TIME * 5.3 + UV.y * 11.0) : 1.0;
}

void fragment() {
	ALBEDO = show(COLOR.rgb * COLOR.a * 10.0 * on);
}
