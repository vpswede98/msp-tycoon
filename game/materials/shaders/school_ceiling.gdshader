shader_type spatial;
// Pressed board with holes in it, 60 by 60 cm, put up against the noise in 1974. Balls of wet paper
// have dried on it since. World space.
#include "noise.gdshaderinc"

uniform vec3 paint : source_color = vec3(0.770, 0.755, 0.690);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz + vec2(0.12, 0.05);
	float away = length(VERTEX);
	vec2 tile = floor(p / 0.6);
	vec2 f = fract(p / 0.6) * 0.6;
	vec2 to_edge = min(f, 0.6 - f);
	float joint = 1.0 - smoothstep(0.0015, 0.0040, min(to_edge.x, to_edge.y));
	float big = fbm(p * 1.3);
	vec3 col = paint * (0.93 + 0.08 * big + 0.05 * (hash21(tile) - 0.5));
	// Holes 5 mm wide, 20 mm apart, and none at the edge of a board.
	vec2 h = abs(fract(f / 0.02) - 0.5) * 0.02;
	float wide = max(length(dFdx(p)), length(dFdy(p)));
	float sharp = 1.0 - smoothstep(0.003, 0.009, wide);
	float in_field = step(0.022, min(to_edge.x, to_edge.y));
	float hole = (1.0 - smoothstep(0.0022, 0.0030 + wide, length(h))) * in_field;
	col = mix(col, vec3(0.10, 0.09, 0.08), mix(0.10 * in_field, hole, sharp));
	col = mix(col, vec3(0.30, 0.28, 0.24), joint * 0.7);
	// Three boards were taken down for a leak, and one came back with the stain.
	float stain = length(p - vec2(2.9, -1.3)) + (fbm(p * 5.0) - 0.5) * 0.35;
	col = mix(col, vec3(0.52, 0.41, 0.24), (1.0 - smoothstep(0.30, 0.34, stain)) * 0.22 + (1.0 - smoothstep(0.0, 0.025, abs(stain - 0.32))) * 0.35);
	// Paper, chewed first. More of it towards the back, where the teacher does not see.
	vec2 c = floor(p / 0.31);
	vec2 at = (c + 0.2 + 0.6 * vec2(hash21(c + 31.0), hash21(c + 47.0))) * 0.31;
	float spit = length(p - at) + (fbm(p * 90.0) - 0.5) * 0.010;
	float there = step(hash21(c + 5.0), 0.05 + 0.10 * smoothstep(-1.0, 4.0, p.x));
	float blob = (1.0 - smoothstep(0.007, 0.010, spit)) * there;
	col = mix(col, vec3(0.80, 0.79, 0.74), blob);
	ALBEDO = col;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	NORMAL = bump(blob * 0.004 - joint * 0.002 - hole * sharp * 0.002, NORMAL, VERTEX, 1.0);
}
