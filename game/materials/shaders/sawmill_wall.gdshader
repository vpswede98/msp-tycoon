shader_type spatial;
// The walls of a site hut: boards 1.2 m wide with a printed cloth on them, straw-coloured since 1979. Sawdust
// hangs in the cloth, more of it low down and near the hole. Mapped in the world.
#include "noise.gdshaderinc"

uniform vec3 paper : source_color = vec3(0.70, 0.70, 0.64);
uniform vec3 thread : source_color = vec3(0.57, 0.56, 0.49);
uniform vec3 dust : source_color = vec3(0.75, 0.67, 0.52);
uniform vec3 mark : source_color = vec3(0.36, 0.29, 0.20);
uniform vec3 hole = vec3(4.80, 1.945, -2.56);

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	bool on_z = abs(wnrm.x) > 0.5;
	vec2 p = on_z ? vec2(wpos.z, wpos.y) : vec2(wpos.x, wpos.y);
	if (abs(wnrm.y) > 0.5) {
		p = wpos.xz;
	}
	float board = floor((p.x + 0.65) / 1.2);
	float tone = hash21(vec2(board, on_z ? 3.0 : 8.0)) - 0.5;
	float big = fbm(p * 1.3 + board * 3.0);
	float mid = fbm(p * 8.0);
	// Coarse cloth: uneven threads up and down, finer ones across.
	vec2 t = p * vec2(340.0, 250.0);
	float close = 1.0 - smoothstep(0.25, 0.75, max(length(dFdx(t)), length(dFdy(t))));
	float slub = vnoise(vec2(p.x * 330.0, p.y * 9.0)) * 0.65 + vnoise(vec2(p.x * 16.0, p.y * 260.0)) * 0.35;
	slub = mix(0.5, slub, close);
	vec3 col = mix(thread, paper, 0.35 + 0.65 * slub);
	col *= 0.95 + 0.10 * big + 0.05 * tone;

	// The sun has bleached what faces the window. Behind the shelf and the boards it is as it was.
	// Hands and shoulders by the opening and the door, at two heights.
	float hands = exp(-pow((p.y - 1.10) / 0.17, 2.0)) * smoothstep(0.50, 0.74, mid);
	float shoulders = exp(-pow((p.y - 1.38) / 0.13, 2.0)) * smoothstep(0.55, 0.76, fbm(p * vec2(2.0, 5.0) + 2.0));
	float near_door = on_z ? smoothstep(1.2, 0.2, abs(wpos.x + 0.05)) : smoothstep(1.4, 0.2, abs(wpos.x + 0.6));
	col = mix(col, mark, (hands * 0.32 + shoulders * 0.20) * (0.25 + 0.75 * near_door));

	// Damp has come up behind the boards at the window, and dried.
	float damp = smoothstep(0.03, 0.0, abs(p.y - 0.42 - 0.18 * fbm(vec2(p.x * 2.2, 1.0)))) * smoothstep(0.45, 0.65, fbm(vec2(p.x * 1.1, 6.0)));
	col = mix(col, mark, damp * 0.13);

	// Sawdust in the cloth.
	float low = exp(-max(p.y, 0.0) * 2.6);
	float round_hole = exp(-length((wpos - hole) * vec3(1.0, wpos.y < hole.y ? 0.55 : 1.6, 1.0)) * 2.4);
	float hangs = clamp(0.10 + 0.55 * low + 0.75 * round_hole, 0.0, 1.0) * (0.45 + 0.8 * mid) * mix(1.0, 0.6 + 0.8 * (1.0 - slub), close);
	col = mix(col, dust, clamp(hangs, 0.0, 0.85));
	ALBEDO = col;
	ROUGHNESS = clamp(0.82 + 0.15 * hangs - 0.12 * hands * near_door, 0.3, 1.0);
	NORMAL = bump(slub * 0.00022 * close + mid * 0.0004, NORMAL, VERTEX, 1.0);
}
