// The light in the cellar under The Lantern, in numbers: five groups of three candles, the lamp in the lift behind him, and pale
// light behind the iron gate, that comes through its bars. Places are from the cellar's side of the wall by the lift (cellar.gd AT).
uniform vec3 at = vec3(350.0, 0.0, 0.0);
uniform float candles[5]; // 0..1 each, more when they flare
uniform float cage = 0.0; // the lift's lamp
uniform float pale = 0.0; // behind the gate
uniform float lean = 0.0; // the flames bend toward the gate: the air goes there
uniform float amber = 0.0; // a small warm light far back on the steps, once
const vec3 AMBER = vec3(1.75, 1.62, 22.1);
uniform float swung = 0.0; // how far the gate stands open
uniform float flash = 0.0; // the sparks of a blow
uniform vec3 flash_at = vec3(0.0);
uniform vec4 win = vec4(0.0); // she is open to him: a round pool of light on the ground there (in here), w: how much
const vec3 CANDLE[5] = { vec3(6.35, 1.50, 3.0), vec3(-6.35, 1.50, 3.0), vec3(6.35, 1.50, 9.0), vec3(-6.35, 1.50, 9.0), vec3(0.62, 1.12, 11.42) };
const vec3 INK = vec3(0.010, 0.006, 0.008);
float edge(float a, float x) { float w = clamp(fwidth(x), 0.003, 0.3); return smoothstep(a - w, a + w, x); }
float h2(vec2 q) { vec3 a = fract(vec3(q.xyx) * 0.1031); a += dot(a, a.yzx + 33.33); return fract((a.x + a.y) * a.z); }
float from(vec3 l, vec3 p, vec3 n, float near) {
	vec3 d = l - p;
	float far = length(d);
	return clamp(dot(n, d / far) * 0.85 + 0.15, 0.0, 1.0) / (1.0 + far * far * near);
}
float by_candles(vec3 p, vec3 n) {
	float o = 0.0;
	if (p.z > -0.1 && p.z < 13.25) {
		for (int i = 0; i < 5; i++) { o += candles[i] * from(CANDLE[i], p, n, 0.36); }
	}
	return o * 2.3;
}
// white from the lift, out through its opening
float by_lift(vec3 p, vec3 n) {
	vec3 l = vec3(0.65, 2.40, -1.4);
	float in_ = p.z < 0.02 ? 1.0 : step(abs(l.x + (p.x - l.x) * (-l.z) / (p.z - l.z)), 1.06) * step(l.y + (p.y - l.y) * (-l.z) / (p.z - l.z), 2.5);
	return cage * in_ * from(l, p, n, 0.16) * 1.5;
}
// pale through the gate: only where the ray from behind it comes through, and its bars throw their shadows
float by_gate(vec3 p, vec3 n) {
	vec3 l = vec3(1.55, 2.05, 18.6);
	if (p.z > 13.1) { return pale * (0.35 + 0.65 * clamp(dot(n, normalize(l - p)), 0.0, 1.0)) * 1.1 / (1.0 + 0.03 * dot(l - p, l - p)); }
	if (p.z < -0.1) { return 0.0; }
	vec2 q = l.xy + (p.xy - l.xy) * (l.z - 13.0) / (l.z - p.z) - vec2(1.5, 0.0);
	float top = 1.9 + 1.1 * sqrt(max(1.0 - q.x * q.x / 1.69, 0.0));
	float in_ = edge(-1.26, q.x) * (1.0 - edge(1.26, q.x)) * (1.0 - edge(top, q.y));
	float bar = mix(edge(0.13, abs(fract((q.x + 1.25) / 0.277) - 0.5) * -1.0 + 0.5), 1.0, swung);
	return pale * in_ * bar * (0.30 + 0.70 * clamp(dot(n, normalize(l - p)) * 2.2, 0.0, 1.0)) / (1.0 + 0.010 * dot(l - p, l - p)) * 1.35;
}
// what is left where nothing burns: grey on black, less of it the fewer candles there are
float murk() { return 0.22 + 0.78 * min((candles[0] + candles[1] + candles[2] + candles[3]) * 0.25 + pale * 0.8 + cage * 0.15, 1.0); }
// it falls from straight above, 2.2 m wide, with a hard edge; what stands in it is lit to the hip and higher
float by_win(vec3 p, vec3 n) { return win.w > 0.0 ? win.w * (1.0 - edge(1.1, length(p.xz - win.xz))) * (0.45 + 0.55 * abs(n.y)) * (1.0 - smoothstep(0.6, 2.4, p.y)) : 0.0; }
// mist in the passage: the farther in, the more, and along the ground; it shines with the light that comes down the steps
vec3 misty(vec3 o, vec3 p, float hand) {
	if (p.z < 13.05 || pale <= 0.0) { return o; }
	float deep = smoothstep(13.6, 21.0, p.z + (hand - 0.5) * 1.6);
	float low = (1.0 - smoothstep(0.05, 0.9, p.y + (hand - 0.5) * 0.7)) * smoothstep(13.2, 16.0, p.z);
	float k = floor((0.20 * deep + 0.62 * deep * deep + 0.24 * low) * 9.0 + hand) / 9.0; // in steps, as washes are laid
	return mix(o, vec3(0.60, 0.68, 0.70) * (0.55 + 0.45 * smoothstep(0.2, 2.2, p.y)), clamp(k, 0.0, 0.86) * pale);
}
float warm(vec3 p, vec3 n) { return amber > 0.0 ? amber * from(AMBER, p, n, 3.2) * 2.4 * step(19.5, p.z) * (1.0 - smoothstep(0.45, 0.85, abs(p.x - AMBER.x))) : 0.0; }
float sparks(vec3 p, vec3 n) { return flash * from(flash_at - at, p, n, 0.35) * 2.2; }
