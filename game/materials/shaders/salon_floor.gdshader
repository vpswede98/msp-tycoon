shader_type spatial;
// Dark green lino from 1977. At each of the four places somebody walked half round a chair for 31
// years: there it is worn through the colour, and by the first place down to the jute. World space.
#include "noise.gdshaderinc"

uniform vec3 base : source_color = vec3(0.345, 0.400, 0.330);
uniform vec3 vein : source_color = vec3(0.240, 0.290, 0.240);
uniform vec3 fleck : source_color = vec3(0.520, 0.520, 0.420);
uniform vec3 worn_through : source_color = vec3(0.600, 0.560, 0.440);
uniform vec3 jute : source_color = vec3(0.500, 0.430, 0.320);
uniform vec4 places = vec4(1.95, 0.80, -0.38, -1.52);
uniform float chairs_at = -1.36;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float to_line(vec2 p, vec2 a, vec2 b) {
	vec2 d = b - a;
	return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0));
}

float heels(vec2 p, float grid, float chance) {
	vec2 c = floor(p / grid);
	float a = hash21(c + 5.0) * 6.2831;
	vec2 at = (c + 0.25 + 0.5 * vec2(hash21(c + 1.0), hash21(c + 2.0))) * grid;
	vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * (p - at);
	q.y += q.x * q.x * 6.0;
	float len = 0.012 + 0.030 * hash21(c + 3.0);
	return step(hash21(c + 4.0), chance) * (1.0 - smoothstep(0.0012, 0.0030, abs(q.y))) * (1.0 - smoothstep(len * 0.6, len, abs(q.x))) * (0.5 + 0.5 * hash21(c + 6.0));
}

void fragment() {
	vec2 p = wpos.xz;
	float away = length(VERTEX);
	float big = fbm(p * 1.2);
	float mid = fbm(p * 6.0 + 2.0);
	float marble = fbm(vec2(p.x * 30.0 + fbm(p * 13.0 + 5.0) * 7.0, p.y * 58.0 + fbm(p * 19.0) * 9.0));
	float fine = mix(0.5, fbm(p * 120.0), 1.0 - smoothstep(2.0, 5.0, away));
	vec3 col = mix(base, vein, smoothstep(0.46, 0.74, marble) * 0.62);
	col = mix(col, fleck, smoothstep(0.40, 0.24, marble) * 0.34);
	col *= 0.90 + 0.16 * big + 0.06 * fine;

	// Half round each chair, never on the wall's side of it. The nearest place had most customers.
	float worn = 0.0;
	float deep = 0.0;
	float shield = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 g = p - vec2(chairs_at + 0.02 * float(i % 2), places[i]);
		float r = length(g);
		float turn = atan(g.y, g.x);  // 0 is into the room
		float strong = i == 0 ? 1.0 : (i == 1 ? 0.92 : (i == 2 ? 0.78 : 0.62));
		float ring = 1.0 - smoothstep(0.03, 0.25, abs(r - 0.50 + 0.02 * sin(turn * 3.0 + float(i))) + (mid - 0.5) * 0.22 + (marble - 0.5) * 0.10);
		// She was right-handed: more to one side.
		float half_way = smoothstep(1.95, 0.75, abs(turn + 0.22));
		worn = max(worn, ring * half_way * strong);
		deep = max(deep, ring * smoothstep(1.0, 0.35, abs(turn + 0.40)) * strong);
		// Under the foot of the chair it is as it was, with a rim of old wax.
		shield = max(shield, 1.0 - smoothstep(0.283, 0.291, r));
		col = mix(col, vec3(0.13, 0.12, 0.09), exp(-pow((r - 0.292) / 0.007, 2.0)) * 0.50);
	}
	float path = min(to_line(p, vec2(1.40, 3.4), vec2(1.02, 1.5)), to_line(p, vec2(1.02, 1.5), vec2(0.20, -0.6)));
	path = min(path, to_line(p, vec2(0.20, -0.6), vec2(-1.05, -2.72)));
	path = min(path, to_line(p, vec2(1.10, 1.7), vec2(-0.45, 1.75)) + 0.06);
	float walked = 1.0 - smoothstep(0.08, 0.50, path + (mid - 0.5) * 0.30);
	float sink = 1.0 - smoothstep(0.10, 0.34, length((p - vec2(-1.18, -2.62)) * vec2(0.8, 1.2)) + (mid - 0.5) * 0.15);
	worn = max(worn, max(walked * 0.26, sink * 0.70)) * (1.0 - shield);
	deep *= 1.0 - shield;

	col = mix(col, mix(worn_through, col, 0.12 + 0.30 * marble), worn * 0.74);
	float bare = smoothstep(0.84, 1.06, deep * 0.58 + fbm(p * 21.0) * 0.50 + mid * 0.20);
	float weave = 0.5 + 0.5 * sin(p.x * 1900.0) * sin(p.y * 1900.0) * (1.0 - smoothstep(0.7, 1.8, away));
	col = mix(col, jute * (0.78 + 0.35 * weave * fine + 0.2 * mid), bare * 0.75);

	// Wax goes brown where the mop turns: along the walls and round what always stood there.
	float wall = min(min(p.x + 2.1, 2.1 - p.x), min(3.4 - p.y, p.y + 3.4));
	float edge = 1.0 - smoothstep(0.015, 0.13, wall + (mid - 0.5) * 0.07);
	col = mix(col, vec3(0.115, 0.095, 0.060), edge * 0.45);
	// Three sheets. The joints have opened as much as a hair.
	float joint = min(abs(p.x + 0.62), abs(p.x - 1.36));
	float wide = max(0.0014, fwidth(p.x));
	float gap = (1.0 - smoothstep(0.0, wide, joint)) * min(1.0, 0.0014 / wide);
	col *= 1.0 - gap * 0.55;

	float marks = clamp(heels(p, 0.31, 0.18 + walked * 0.35) + heels(p + 7.7, 0.23, 0.08 + worn * 0.18), 0.0, 1.0);
	col = mix(col, vec3(0.07, 0.065, 0.06), marks * 0.55);
	// Rings of peroxide, that no soap takes, by the second place and by the basin.
	float drops = min(abs(length(p - vec2(-0.86, 0.37)) - 0.030), min(length(p - vec2(-0.77, 0.44)) - 0.010, length(p - vec2(-0.70, -2.55)) - 0.017));
	col = mix(col, vec3(0.62, 0.58, 0.44), (1.0 - smoothstep(0.002, 0.006, drops)) * 0.62);

	ALBEDO = col;
	ROUGHNESS = clamp(0.36 + worn * 0.24 + bare * 0.34 + (mid - 0.5) * 0.18 + edge * 0.12, 0.2, 1.0);
	SPECULAR = mix(0.45, 0.2, bare);
	NORMAL = bump(big * 0.0010 + marble * 0.00012 - gap * 0.0006 - bare * 0.0010, NORMAL, VERTEX, 1.0);
}
