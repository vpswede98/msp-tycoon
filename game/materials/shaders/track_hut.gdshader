shader_type spatial;
render_mode cull_disabled;
// What is inside the club's hut, and its door. The colour is in the corners (as its square root). From 8 in UV.x it is wood and the two numbers are a place on it in metres
// (20 + across, along), else UV.y is how rough it is and from 1 on it is metal. See tools/blender/make_track_hut.py.
#include "outside_light.gdshaderinc"

void fragment() {
	vec3 col = COLOR.rgb * COLOR.rgb * 2.0;
	float rough = clamp(UV.y, 0.0, 1.0);
	float metal = 0.0;
	if (UV.x > 8.0) {
		vec2 q = vec2(UV.x - 20.0, UV.y);
		float px = max(fwidth(q.x), fwidth(q.y) * 0.05);
		float fine = 1.0 - smoothstep(0.0012, 0.005, px);
		vec2 cell = floor(vec2(q.x / 0.10, q.y / 0.61));
		vec2 knot = (cell + 0.25 + 0.5 * vec2(wide_hash(cell), wide_hash(cell + 7.0))) * vec2(0.10, 0.61);
		float there = step(0.58, wide_hash(cell + 19.0));
		float d = length((q - knot) * vec2(1.0, 0.62));
		float bend = there * 0.012 * exp(-d * 45.0) * sign(q.x - knot.x);
		float streak = wide_noise(vec2((q.x + bend) * 240.0, q.y * 2.2)) * 0.55 + wide_noise(vec2((q.x + bend) * 70.0, q.y * 0.8 + 5.0)) * 0.45;
		col *= mix(1.0, 0.76 + 0.42 * streak, fine);
		col = mix(col, col * vec3(0.46, 0.33, 0.24), there * (1.0 - smoothstep(0.006, 0.012, d)) * (1.0 - smoothstep(0.004, 0.012, px)));
		rough = 0.52 + 0.24 * streak;
	} else if (UV.y >= 1.02) {
		rough = clamp(UV.y - 1.0, 0.05, 1.0);
		metal = 1.0;
	} else {
		col *= 0.93 + 0.14 * wide_noise(UV * 3.0 + VERTEX.xy * 0.01);
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.35;
	AO = COLOR.a;
}
