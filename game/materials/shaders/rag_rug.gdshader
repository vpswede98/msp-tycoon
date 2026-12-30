shader_type spatial;
// A rug woven of cut-up clothes. Every row across is whatever came next out of the bag. UV is metres.
#include "noise.gdshaderinc"

void fragment() {
	float row = floor(UV.y / 0.011);
	float piece = floor((UV.x + hash21(vec2(row, 1.0)) * 1.3) / 0.55);
	// The same cloth lasts for some rows.
	float lot = floor(row / 5.0 + hash21(vec2(floor(row / 9.0), 4.0)) * 2.0);
	float pick = hash21(vec2(lot, 7.0));
	vec3 col = pick < 0.28 ? vec3(0.33, 0.34, 0.36) : pick < 0.5 ? vec3(0.46, 0.41, 0.33) : pick < 0.68 ? vec3(0.13, 0.17, 0.24) : pick < 0.84 ? vec3(0.30, 0.10, 0.08) : vec3(0.50, 0.48, 0.42);
	col *= 0.82 + 0.36 * hash21(vec2(row, piece));
	float across = fract(UV.y / 0.011);
	float over = sin(UV.x * 520.0 + row * 3.14159);
	float high = sin(across * 3.14159) * (0.7 + 0.3 * over);
	ALBEDO = col * (0.55 + 0.45 * high) * (0.85 + 0.3 * fbm(UV * 40.0));
	ROUGHNESS = 0.97;
	SPECULAR = 0.2;
	NORMAL = bump(high * 0.0022, NORMAL, VERTEX, 1.0);
}
