shader_type spatial;
// Carpet tiles, half a metre each, laid in 1998 with the pile turned every other way. It is grey where people went
// and as blue as it was where a desk has stood. World space: the numbers are those of tools/godot/build_auction.gd.
// `vinyl` is the little room with the rack: hard squares that lead static away.
#include "noise.gdshaderinc"

uniform vec3 clean : source_color = vec3(0.246, 0.284, 0.293);
uniform vec3 worn : source_color = vec3(0.365, 0.360, 0.325);
uniform vec3 dirt : source_color = vec3(0.225, 0.205, 0.175);
uniform float vinyl = 0.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float to_line(vec2 p, vec2 a, vec2 b) {
	vec2 d = b - a;
	return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0));
}

// How far inside a rectangle that is turned a little. Above 0 is inside.
float inside(vec2 p, vec2 at, vec2 half_size, float turn) {
	vec2 q = p - at;
	q = vec2(q.x * cos(turn) + q.y * sin(turn), q.y * cos(turn) - q.x * sin(turn));
	vec2 d = half_size - abs(q);
	return min(d.x, d.y);
}

// The four feet of a desk press the pile down for good.
float feet(vec2 p, vec2 at, vec2 half_size, float turn) {
	vec2 q = p - at;
	q = vec2(q.x * cos(turn) + q.y * sin(turn), q.y * cos(turn) - q.x * sin(turn));
	vec2 f = abs(q) - half_size;
	return 1.0 - smoothstep(0.019, 0.026, max(abs(f.x) - 0.012, abs(f.y)));
}

void fragment() {
	vec2 p = wpos.xz;
	float away = length(VERTEX);
	float big = fbm(p * 0.9);
	float mid = fbm(p * 5.0 + 2.0);
	vec3 col;
	float rough = 0.95;
	float height = 0.0;
	if (vinyl > 0.5) {
		vec2 t = p / 0.6 + vec2(0.13, 0.31);
		vec2 to_edge = abs(fract(t) - 0.5);
		float joint = smoothstep(0.4955, 0.4985, max(to_edge.x, to_edge.y));
		float chips = vnoise(p * 210.0) * 0.6 + vnoise(p * 90.0) * 0.4;
		col = vec3(0.41, 0.42, 0.40) * (0.90 + 0.10 * hash21(floor(t))) * (0.88 + 0.24 * mix(0.5, chips, 1.0 - smoothstep(1.5, 4.5, away)));
		col = mix(col, vec3(0.20, 0.19, 0.17), joint * 0.7);
		// The other two racks: what has blown in under them for ten years, and the squares they stood on.
		for (int i = 0; i < 2; i++) {
			float r = inside(p, vec2(6.98, i == 0 ? -1.62 : -3.02), vec2(0.42, 0.30), 0.0);
			float edge = smoothstep(-0.10, 0.0, r + (mid - 0.5) * 0.10) * (1.0 - smoothstep(0.0, 0.012, r));
			col = mix(col, vec3(0.23, 0.215, 0.19), edge * 0.75);
			col = mix(col, vec3(0.47, 0.475, 0.45), smoothstep(0.0, 0.010, r) * 0.55);
		}
		float trod = 1.0 - smoothstep(0.1, 0.6, to_line(p, vec2(4.6, -2.38), vec2(6.2, -2.3)) + (mid - 0.5) * 0.2);
		col *= 1.0 - trod * 0.14;
		rough = 0.42 + 0.25 * mid + trod * 0.15;
	} else {
		vec2 t = p / 0.5 + vec2(0.2, 0.0);
		vec2 tile = floor(t);
		vec2 f = fract(t);
		float turned = mod(tile.x + tile.y, 2.0);
		float own = hash21(tile + 17.0);
		// Loops in rows. Seen along the rows it is darker than across them.
		vec2 rib = turned > 0.5 ? p.xy : p.yx;
		float near = 1.0 - smoothstep(1.2, 4.2, away);
		float loops = mix(0.5, vnoise(vec2(rib.x * 230.0, rib.y * 420.0)), near);
		float joint = smoothstep(0.488, 0.497, max(abs(f.x - 0.5), abs(f.y - 0.5)));

		// The ways they went: door to coat stand, along the desks, to the coffee and to the little room. The coffee most of all.
		float path = min(to_line(p, vec2(-4.4, 1.6), vec2(-3.0, 1.35)), to_line(p, vec2(-3.0, 1.35), vec2(-3.55, 2.75)) - 0.10);
		path = min(path, min(to_line(p, vec2(-3.0, 1.35), vec2(0.2, 1.45)), to_line(p, vec2(0.2, 1.45), vec2(3.75, 2.9))));
		path = min(path, min(to_line(p, vec2(0.2, 1.45), vec2(2.75, -1.75)), to_line(p, vec2(2.75, -1.75), vec2(4.7, -2.38))));
		path = min(path, to_line(p, vec2(-3.0, 1.35), vec2(-3.3, -2.9)));
		float walked = 1.0 - smoothstep(0.05, 0.75, path + (mid - 0.5) * 0.30);
		float used = clamp(0.50 + 0.32 * (big - 0.4) + walked * 0.42, 0.0, 1.0);

		// Where a chair rolled, half a circle on one side of each desk.
		float roll = 0.0;
		vec2 seat[3] = { vec2(-2.05, -1.42), vec2(-1.75, 1.02), vec2(0.42, 0.35) };
		for (int i = 0; i < 3; i++) {
			float r = length((p - seat[i]) * vec2(1.0, 1.15)) + (mid - 0.5) * 0.10;
			roll = max(roll, (1.0 - smoothstep(0.26, 0.50, r)) * (0.75 + 0.25 * sin(r * 58.0 + mid * 9.0)));
		}
		used = clamp(used + roll * 0.42, 0.0, 1.0);

		// And where a desk stood nobody ever trod: two back to back, one by itself, the cabinets, the printer.
		float in_a = inside(p, vec2(-1.98, -0.62), vec2(0.80, 0.40), 0.012);
		float in_b = inside(p, vec2(-1.86, 0.21), vec2(0.80, 0.40), -0.010);
		float in_c = inside(p, vec2(1.22, 0.32), vec2(0.40, 0.80), 0.022);
		float in_d = inside(p, vec2(4.29, 0.10), vec2(0.31, 0.64), 0.0);
		float in_e = inside(p, vec2(2.05, -2.95), vec2(0.36, 0.33), -0.03);
		float stood = max(max(max(in_a, in_b), max(in_c, in_d)), in_e);
		float spared = smoothstep(-0.026, 0.022, stood + (mid - 0.5) * 0.050);
		// Dust and crumbs have gathered along the edge of it.
		float rim = exp(-abs(stood + 0.012) * 42.0) * (0.35 + 0.65 * smoothstep(0.35, 0.65, mid));
		used *= 1.0 - spared * (0.78 + 0.18 * big);

		col = mix(clean, worn, used);
		col = mix(col, dirt, clamp(walked * 0.34 * mid + roll * 0.16, 0.0, 0.5) * (1.0 - spared));
		col = mix(col, dirt, rim * 0.62);
		float legs = max(max(feet(p, vec2(-1.98, -0.62), vec2(0.66, 0.30), 0.012), feet(p, vec2(-1.86, 0.21), vec2(0.66, 0.30), -0.010)), feet(p, vec2(1.22, 0.32), vec2(0.30, 0.66), 0.022));
		col *= 1.0 - legs * 0.52;

		// Coffee, three times in the same place, and once where somebody was in a hurry.
		vec2 spill[4] = { vec2(-3.18, 2.32), vec2(-3.42, 2.05), vec2(-2.96, 2.50), vec2(-1.15, 1.32) };
		for (int i = 0; i < 4; i++) {
			float r = length(p - spill[i]) + (fbm(p * 11.0 + float(i) * 3.0) - 0.5) * 0.12;
			float wide = i == 3 ? 0.055 : 0.10 + 0.02 * float(i);
			col = mix(col, vec3(0.17, 0.125, 0.085), (1.0 - smoothstep(wide - 0.02, wide, r)) * 0.40 + (1.0 - smoothstep(0.0, 0.016, abs(r - wide))) * 0.30);
		}
		// Two tiles are from another box: somebody had to mend it by the wall of the little room.
		if ((tile.x == 8.0 && tile.y == -4.0) || (tile.x == 7.0 && tile.y == -4.0)) {
			col = mix(col, vec3(0.255, 0.285, 0.275), 0.65);
		}
		col *= (0.93 + 0.14 * own) * (turned > 0.5 ? 1.035 : 0.965);
		col *= 0.80 + 0.40 * loops;
		col *= 1.0 - joint * 0.30 * (1.0 - smoothstep(2.0, 7.0, away));
		height = loops * 0.0016 * near - joint * 0.0010 - legs * 0.004;
	}
	ALBEDO = col;
	ROUGHNESS = clamp(rough, 0.2, 1.0);
	SPECULAR = vinyl > 0.5 ? 0.45 : 0.15;
	NORMAL = bump(height, NORMAL, VERTEX, 1.0);
}
