shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;
// Single glazing at -11 C: clear in the middle, frost growing in from the frame and up
// from the bottom. Positions are in the window model's own space (opening 1.0 x 0.6,
// one mullion in the middle).
#include "noise.gdshaderinc"

uniform vec3 frost : source_color = vec3(0.30, 0.37, 0.46);
uniform float amount = 1.0;

varying vec3 lpos;

void vertex() {
	lpos = VERTEX;
}

void fragment() {
	float dx = min(abs(lpos.x) - 0.022, 0.455 - abs(lpos.x));
	float dy = min((lpos.y - 0.045) * 0.55, 0.555 - lpos.y);
	float edge = min(dx, dy);
	float n = fbm(lpos.xy * 22.0) * 0.6 + fbm(lpos.xy * 90.0) * 0.4;
	float mask = 1.0 - smoothstep(0.0, 0.07, edge + (n - 0.5) * 0.09);
	float crystals = smoothstep(0.45, 0.75, fbm(lpos.xy * vec2(140.0, 60.0)));
	ALBEDO = frost * (0.8 + 0.4 * crystals);
	ALPHA = clamp(mask * amount * (0.50 + 0.35 * crystals) + 0.02, 0.0, 0.9);
}
