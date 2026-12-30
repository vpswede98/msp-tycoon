shader_type spatial;
// Lightweight block wall, painted white a long time ago. The joints show through the
// paint, dirt rises from the floor, and one place was patched and never painted.
#include "noise.gdshaderinc"

uniform vec3 paint : source_color = vec3(0.79, 0.78, 0.74);
uniform vec3 dirt : source_color = vec3(0.36, 0.34, 0.30);
uniform vec3 filler : source_color = vec3(0.83, 0.83, 0.81);
uniform vec3 patch_pos = vec3(0.9, 1.35, -3.0);
uniform float patch_size = 0.17;
uniform float blocks = 1.0; // 0 for a plain painted surface such as the ceiling

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 p = abs(wnrm.x) > 0.5 ? vec2(wpos.z, wpos.y) : (abs(wnrm.y) > 0.5 ? wpos.xz : vec2(wpos.x, wpos.y));
	float row = floor(p.y / 0.2);
	vec2 q = vec2(p.x + mod(row, 2.0) * 0.3, p.y);
	vec2 cell = vec2(fract(q.x / 0.6) * 0.6, fract(q.y / 0.2) * 0.2);
	float joint_d = min(min(cell.x, 0.6 - cell.x), min(cell.y, 0.2 - cell.y));
	float joint = (1.0 - smoothstep(0.004, 0.011, joint_d)) * blocks;
	float block_tint = hash21(vec2(floor(q.x / 0.6), row)) * blocks;

	float big = fbm(p * 1.3);
	float fine = fbm(p * 34.0);
	float rise = (1.0 - smoothstep(0.0, 0.55, wpos.y + (big - 0.5) * 0.5)) * blocks;

	float patch_d = length((wpos - patch_pos) * vec3(1.0, 1.5, 1.0)) + (fbm(p * 7.0) - 0.5) * 0.22;
	float patch_mask = 1.0 - smoothstep(patch_size * 0.94, patch_size, patch_d);

	vec3 col = paint * (0.90 + 0.10 * big + 0.05 * block_tint);
	col = mix(col, col * 0.90, joint * 0.45);
	col = mix(col, dirt, rise * 0.55);
	col = mix(col, filler * (0.9 + 0.2 * fine), patch_mask);
	ALBEDO = col;
	ROUGHNESS = mix(0.88, 0.72, patch_mask);
	float height = fine * 0.0005 * (1.0 - patch_mask) - joint * 0.0009 * (1.0 - patch_mask);
	NORMAL = bump(height, NORMAL, VERTEX, 1.0);
}
