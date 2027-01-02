shader_type spatial;
// Wooden boards painted grey, and worn down to the wood where one man has walked for thirty years: in at the door, to his place at the
// table, along it, and to the shelves. World space, with the numbers of tools/godot/build_barometerboden.gd. `clean` is the square
// where the computer stood: the paint as it was the day somebody put it there, with the two planks it stood on.
#include "noise.gdshaderinc"

uniform vec3 paint : source_color = vec3(0.47, 0.48, 0.455);
uniform vec3 fresh : source_color = vec3(0.555, 0.575, 0.560);
uniform vec3 wood : source_color = vec3(0.415, 0.335, 0.245);
uniform vec3 dirt : source_color = vec3(0.23, 0.20, 0.165);
uniform vec3 lint : source_color = vec3(0.56, 0.54, 0.50);
uniform float clean = 0.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float to_line(vec2 p, vec2 a, vec2 b) {
	vec2 d = b - a;
	return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0));
}

void fragment() {
	vec2 p = wpos.xz;
	float px = max(length(dFdx(p)), length(dFdy(p)));
	const float wide = 0.142;
	float n = floor(p.x / wide);
	float x = fract(p.x / wide) * wide;
	float own = hash21(vec2(n, 5.0));
	float ends = fract((p.y + own * 5.3) / 3.1) * 3.1;
	float line = max(0.0026, px * 1.1);
	float gap = (1.0 - smoothstep(0.0, line, min(x, wide - x))) * min(1.0, 0.0026 / line + 0.15);
	gap = max(gap, (1.0 - smoothstep(0.0, line, ends)) * min(1.0, 0.0026 / line + 0.1));
	float grain = fbm(vec2(p.x * 95.0 + own * 50.0, p.y * 3.4 + own * 11.0));
	float big = fbm(p * 1.6);
	float mid = fbm(p * 7.0 + 3.0);
	// Two nails across each board.
	float row = floor(p.y / 0.62 + 0.5) * 0.62;
	float nail = 1.0 - smoothstep(0.0024, 0.0024 + px, length(vec2(min(abs(x - 0.026), abs(x - wide + 0.026)), p.y - row - 0.004 * sin(n * 5.0))));

	float path = min(to_line(p, vec2(0.62, 2.40), vec2(0.42, 1.35)), to_line(p, vec2(0.42, 1.35), vec2(-0.14, -0.55)));
	path = min(path, to_line(p, vec2(-0.16, -0.50), vec2(-0.12, -1.75)) - 0.05);
	float side = min(to_line(p, vec2(-0.05, -1.2), vec2(1.55, -0.9)) + 0.10, to_line(p, vec2(1.62, 0.7), vec2(1.62, -1.9)) + 0.08);
	side = min(side, to_line(p, vec2(0.0, 0.1), vec2(-1.85, 0.35)) + 0.13);
	path = min(path, side);
	float cup = 1.0 - pow(abs(x / wide * 2.0 - 1.0), 2.0) * 0.45;       // the middle of each board stands highest, and goes first
	// It goes along the boards: some have softer wood than their neighbours, and the paint lets go in long flakes.
	float flake = fbm(vec2(p.x * 34.0 + own * 31.0, p.y * 1.7 + own * 17.0));
	float worn = smoothstep(0.46, 0.06, path) * 0.92 + (mid - 0.5) * 0.26 + (flake - 0.5) * 0.85 + (grain - 0.5) * 0.45 + (cup - 0.8) * 0.55 + (own - 0.5) * 0.42;
	float bare = smoothstep(0.50, 0.68, worn);
	float thin = smoothstep(0.20, 0.50, worn);
	// Under the end of the table nobody has swept behind the carton.
	float under = smoothstep(0.06, 0.0, max(abs(p.x + 1.0) - 0.55, abs(p.y + 2.35) - 0.28) + (mid - 0.5) * 0.10);
	vec3 col = paint * (0.90 + 0.14 * big) * (0.96 + 0.08 * own);
	col = mix(col, paint * 0.80 + wood * 0.12, thin * 0.35);
	vec3 raw = wood * (0.62 + 0.62 * grain) * (0.86 + 0.24 * own);
	raw = mix(raw, raw * vec3(1.18, 1.14, 1.05), smoothstep(0.25, 0.05, path));
	col = mix(col, raw, bare);
	float edge = smoothstep(0.0, 0.5, bare) * (1.0 - smoothstep(0.5, 1.0, bare));
	col = mix(col, fresh * 0.9, edge * 0.25);
	float dust = under * (0.40 + 0.5 * mid);
	float rough = mix(0.40, 0.50 + 0.15 * grain, bare) + dust * 0.4;
	float skirt = smoothstep(0.14, 0.0, min(min(p.x + 2.4, 2.4 - p.x), min(p.y + 2.6, 2.3 - p.y)));
	if (clean > 0.5) {
		col = fresh * (0.95 + 0.06 * own);
		float plank = max(1.0 - smoothstep(0.036, 0.042, abs(p.x + 1.075)), 1.0 - smoothstep(0.036, 0.042, abs(p.x + 0.765)));
		col = mix(col, fresh * vec3(1.05, 1.06, 1.05), plank);
		rough = 0.24;
		dust = 0.0;
	} else {
		col = mix(col, lint, dust * 0.62);
		col = mix(col, dirt, skirt * 0.30);
		// Snow is carried in as far as the mat reaches, and dries to a pale edge.
		float wet = 1.0 - smoothstep(0.25, 0.60, length((p - vec2(0.62, 2.0)) * vec2(1.0, 0.8)) + (mid - 0.5) * 0.35);
		col *= 1.0 - wet * 0.16;
		rough -= wet * 0.12;
	}
	col = mix(col, dirt * 0.45, gap * 0.85);
	col = mix(col, vec3(0.10, 0.085, 0.07), nail * 0.7);
	ALBEDO = col;
	ROUGHNESS = clamp(rough + (big - 0.5) * 0.12, 0.15, 1.0);
	SPECULAR = 0.42;
	NORMAL = bump(-gap * 0.0022 - bare * 0.00045 + grain * 0.00022 * bare + cup * 0.0004, NORMAL, VERTEX, 1.0);
}
