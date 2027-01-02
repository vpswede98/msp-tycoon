shader_type spatial;
render_mode cull_disabled;
// The tent over the kiosk: white cloth that has been folded wet. The light comes through it, and it is green along the hem.
#include "noise.gdshaderinc"

instance uniform vec3 cloth : source_color = vec3(0.80, 0.77, 0.67);
instance uniform vec3 stripe : source_color = vec3(0.80, 0.77, 0.67);

varying vec3 lpos;

void vertex() {
	lpos = VERTEX;
}

void fragment() {
	float big = fbm3(lpos * 2.3 + 3.0);
	float mid = fbm3(lpos * vec3(17.0, 9.0, 17.0));
	// COLOR.r says which of the two colours. The model gives it.
	vec3 col = mix(cloth, stripe, step(0.5, COLOR.r)) * (0.86 + 0.20 * big);
	float hem = 1.0 - smoothstep(0.02, 0.42 + big * 0.3, lpos.y);
	col = mix(col, vec3(0.30, 0.32, 0.20), hem * (0.15 + 0.55 * mid));
	// Where it was folded.
	vec2 fold = abs(fract(vec2(lpos.x + lpos.z * 0.98, lpos.y) * vec2(1.55, 1.75) + 0.31) - 0.5);
	float crease = 1.0 - smoothstep(0.004, 0.020, min(fold.x, fold.y));
	col *= 1.0 - 0.10 * crease;
	float weave = length(VERTEX) < 2.0 ? vnoise(vec2(lpos.x + lpos.z, lpos.y) * 900.0) : 0.5;
	ALBEDO = col * (0.95 + 0.10 * weave);
	BACKLIGHT = col * vec3(0.46, 0.42, 0.33);
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
	NORMAL = bump(crease * 0.002 + mid * 0.003, NORMAL, VERTEX, 1.0);
}
