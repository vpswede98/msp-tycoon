shader_type spatial;
// Linoleum in long sheets since 1962, polished every summer. Rows of filled holes show where the desks
// of the geography room were screwed down, and they do not agree with the rows of today. `stone` is the
// corridor: polished stone in squares, with brass between. World space.
#include "noise.gdshaderinc"

uniform vec3 base : source_color = vec3(0.445, 0.375, 0.290);
uniform vec3 vein : source_color = vec3(0.330, 0.265, 0.200);
uniform float stone = 0.0;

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
	float len = 0.012 + 0.035 * hash21(c + 3.0);
	return step(hash21(c + 4.0), chance) * (1.0 - smoothstep(0.0012, 0.0030, abs(q.y))) * (1.0 - smoothstep(len * 0.6, len, abs(q.x))) * (0.5 + 0.5 * hash21(c + 6.0));
}

void fragment() {
	vec2 p = wpos.xz;
	float away = length(VERTEX);
	float near = 1.0 - smoothstep(2.0, 5.5, away);
	float big = fbm(p * 1.1);
	float mid = fbm(p * 6.0 + 2.0);
	vec3 col;
	float rough;
	float height = 0.0;
	if (stone > 0.5) {
		vec2 grain = p * 130.0;
		float bits = mix(0.5, vnoise(grain), near);
		col = mix(vec3(0.50, 0.48, 0.43), vec3(0.24, 0.23, 0.21), smoothstep(0.55, 0.75, bits));
		col = mix(col, vec3(0.62, 0.58, 0.50), smoothstep(0.45, 0.25, bits) * 0.6);
		vec2 g = abs(fract(p / 1.2) - 0.5) * 1.2;
		float brass = 1.0 - smoothstep(0.0015, 0.0030, 0.6 - max(g.x, g.y));
		col = mix(col, vec3(0.42, 0.33, 0.17), brass);
		col *= 0.9 + 0.16 * big;
		rough = 0.24 + 0.22 * mid;
	} else {
		float marble = fbm(vec2(p.x * 26.0 + fbm(p * 17.0) * 7.0, p.y * 52.0 + fbm(p * 12.0 + 5.0) * 8.0));
		col = mix(base, vein, smoothstep(0.44, 0.74, marble) * 0.16);
		col = mix(col, vec3(0.56, 0.48, 0.38), smoothstep(0.52, 0.26, marble) * 0.10);
		col *= 0.92 + 0.14 * big;
		// Sheets of two metres, along the room.
		float seam = abs(fract((p.y + 3.3) / 2.0) - 0.0) * 2.0;
		seam = 1.0 - smoothstep(0.0008, 0.0022, min(seam, 2.0 - seam));
		col = mix(col, vec3(0.11, 0.09, 0.07), seam * 0.75);

		// The way in from the door, along the wall, and down between the rows.
		float path = min(to_line(p, vec2(-3.1, -3.3), vec2(-3.0, -1.9)), to_line(p, vec2(-3.0, -2.2), vec2(3.4, -2.1)));
		path = min(path, min(to_line(p, vec2(-1.27, -2.0), vec2(-1.25, 2.4)), to_line(p, vec2(0.35, -2.0), vec2(0.36, 2.3))));
		path = min(path, min(to_line(p, vec2(2.35, -2.0), vec2(2.5, 2.3)), to_line(p, vec2(-3.0, -1.9), vec2(-3.75, 1.1))));
		float worn = 1.0 - smoothstep(0.02, 0.62, path + (mid - 0.5) * 0.16);
		col = mix(col, vec3(0.53, 0.455, 0.36), worn * 0.34);

		// Where four legs stood, twice eight times, until 2001: plugs in the wrong colour.
		vec2 cell = vec2(1.31, 1.62);
		vec2 q = p - vec2(-1.62, -2.05);
		vec2 n = floor(q / cell);
		if (n.x >= 0.0 && n.x < 4.0 && n.y >= 0.0 && n.y < 3.0) {
			vec2 f = abs(fract(q / cell) - 0.5) * cell;
			float d = length(f - vec2(0.27, 0.52));
			float ring = 1.0 - smoothstep(0.030, 0.034, d);
			col = mix(col, base * 1.18, ring * 0.55);
			col = mix(col, vec3(0.52, 0.40, 0.25), 1.0 - smoothstep(0.0055, 0.0070, d));
			col = mix(col, vec3(0.14, 0.11, 0.08), (1.0 - smoothstep(0.0006, 0.0016, abs(d - 0.0066))) * 0.8);
		}
		col = mix(col, vec3(0.08, 0.07, 0.06), heels(p, 0.23, 0.34) * 0.55 * near);
		col = mix(col, vec3(0.08, 0.07, 0.06), heels(p + 4.7, 0.37, 0.5) * 0.45);
		// Old wax goes brown where the machine does not reach.
		float wall = min(min(p.x + 4.5, 4.5 - p.x), min(3.3 - p.y, p.y + 3.3));
		float edge = 1.0 - smoothstep(0.02, 0.16, wall + (mid - 0.5) * 0.08);
		col = mix(col, vec3(0.17, 0.12, 0.08), edge * 0.55);
		rough = mix(0.30 + 0.16 * mid, 0.52, worn * 0.8);
		rough = mix(rough, 0.7, edge * 0.5);
		height = marble * 0.00012 - seam * 0.0006;
	}
	ALBEDO = col;
	ROUGHNESS = clamp(rough, 0.12, 1.0);
	SPECULAR = 0.42;
	NORMAL = bump(height + big * 0.0012, NORMAL, VERTEX, 1.0);
}
