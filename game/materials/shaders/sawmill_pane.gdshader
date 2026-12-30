shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, specular_schlick_ggx;
// A window nobody washes, with a hole wiped in it where he looks out at the yard. UV 0..1 over the pane.
#include "noise.gdshaderinc"

uniform vec3 dust : source_color = vec3(0.76, 0.66, 0.47);
uniform float thick = 0.24;
uniform vec4 wiped = vec4(0.44, 0.50, 0.30, 0.27);  // middle and how far, in UV
varying vec3 lpos;

void vertex() {
	lpos = VERTEX;
}

void fragment() {
	vec2 p = lpos.xy;
	float side = step(0.0, lpos.x);
	float big = fbm(p * 3.0 + side * 5.0);
	float fine = fbm(p * vec2(70.0, 46.0));
	// It gathers at the bottom and in the corners, and rain has pulled it down in lines from outside.
	vec2 edge = min(UV, 1.0 - UV);
	float rim = exp(-min(edge.x, edge.y * 0.7) * 11.0);
	float low = 1.0 - smoothstep(0.0, 0.34, UV.y);
	float runs = smoothstep(0.52, 0.78, fbm(vec2(p.x * 46.0, p.y * 2.6)));
	float a = thick * (0.24 + 0.42 * big + 0.95 * rim + 0.55 * low) * (0.72 + 0.56 * fine) + 0.055 * runs;
	// Only the left pane has been wiped, with a sleeve, back and forth. More than once.
	vec2 q = (UV - wiped.xy) / wiped.zw;
	q.y += 0.22 * sin(q.x * 2.2) + (big - 0.5) * 0.55;
	float inside = 1.0 - smoothstep(0.72, 1.04, length(q) + (fine - 0.5) * 0.25);
	float stroke = smoothstep(0.55, 0.80, fbm(vec2(q.x * 1.4 + q.y * 0.6, q.y * 13.0 + sin(q.x * 2.2) * 2.4)));
	a = mix(a, 0.030 + 0.10 * stroke, inside * (1.0 - side));
	// What was pushed aside lies in a rim round it.
	float pushed = exp(-pow((length(q) - 1.02) / 0.10, 2.0)) * (1.0 - side);
	a += pushed * 0.16 * big;
	ALBEDO = dust * (0.85 + 0.3 * fine);
	ALPHA = clamp(a, 0.0, 0.92);
	ROUGHNESS = mix(0.9, 0.14, inside * (1.0 - side));
	SPECULAR = 0.2;
	// Dust with the light behind it glows a little.
	BACKLIGHT = dust * 0.30;
}
