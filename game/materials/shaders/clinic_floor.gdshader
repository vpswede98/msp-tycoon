shader_type spatial;
// Linoleum in sheets, waxed for decades. The wax is gone where everybody walks: in from the door,
// to the desk, to the chairs and up the passage. World space. `treatment` is the washable floor by
// the chair with the tracks of a stool; `shabby` is what is left in the cupboard.
#include "noise.gdshaderinc"

uniform vec3 base : source_color = vec3(0.545, 0.540, 0.495);
uniform vec3 vein : source_color = vec3(0.440, 0.445, 0.415);
uniform float treatment = 0.0;
uniform float shabby = 0.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float to_line(vec2 p, vec2 a, vec2 b) {
	vec2 d = b - a;
	return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0));
}

// Black rubber from a heel: a short bent stroke, some of them, none alike.
float heels(vec2 p, float grid, float chance) {
	float sum = 0.0;
	vec2 c = floor(p / grid);
	float a = hash21(c + 5.0) * 6.2831;
	vec2 at = (c + 0.25 + 0.5 * vec2(hash21(c + 1.0), hash21(c + 2.0))) * grid;
	vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * (p - at);
	q.y += q.x * q.x * 6.0;
	float len = 0.012 + 0.035 * hash21(c + 3.0);
	sum += step(hash21(c + 4.0), chance) * (1.0 - smoothstep(0.0012, 0.0030, abs(q.y))) * (1.0 - smoothstep(len * 0.6, len, abs(q.x)));
	return sum * (0.5 + 0.5 * hash21(c + 6.0));
}

void fragment() {
	vec2 p = wpos.xz;
	float away = length(VERTEX);
	float big = fbm(p * 1.2);
	float mid = fbm(p * 6.0 + 2.0);
	// The marbling runs along the sheet.
	float marble = fbm(vec2(p.x * 58.0 + fbm(p * 19.0) * 9.0, p.y * 30.0 + fbm(p * 13.0 + 5.0) * 7.0));
	float fine = mix(0.5, fbm(p * 120.0), 1.0 - smoothstep(2.0, 5.0, away));
	vec3 col = mix(base, vein, smoothstep(0.46, 0.74, marble) * 0.36);
	col = mix(col, vec3(0.64, 0.63, 0.575), smoothstep(0.54, 0.26, marble) * 0.17 * (1.0 - shabby));
	if (treatment > 0.0) {
		float chip = mix(0.5, vnoise(p * 190.0), 1.0 - smoothstep(2.0, 5.5, away));
		col = mix(base, mix(vein, vec3(0.80, 0.82, 0.80), step(0.5, hash21(floor(p * 190.0)))), smoothstep(0.62, 0.80, chip) * 0.7);
	}
	col *= 0.93 + 0.12 * big + 0.05 * fine;

	float path = min(to_line(p, vec2(1.50, 3.5), vec2(1.32, 1.1)), to_line(p, vec2(1.32, 1.1), vec2(1.38, -2.2)));
	path = min(path, min(to_line(p, vec2(1.42, 2.7), vec2(-0.55, 2.34)), to_line(p, vec2(1.36, -0.9), vec2(0.8, -1.4)) ));
	path = min(path, to_line(p, vec2(1.2, 0.95), vec2(-0.75, 0.80)));
	if (treatment > 0.0) {
		path = min(to_line(p, vec2(0.7, -1.45), vec2(-0.15, -1.7)), to_line(p, vec2(-0.15, -1.7), vec2(-0.25, -2.75)));
	}
	float worn = (1.0 - smoothstep(0.10, 0.52, path + (mid - 0.5) * 0.28)) * (1.0 - shabby);
	col = mix(col, mix(col, vec3(0.62, 0.60, 0.54), 0.5), worn * 0.55);

	// Old wax goes brown along the walls, where the machine does not reach.
	float wall = min(min(p.x + 2.3, 2.3 - p.x), min(3.8 - p.y, abs(p.y) + step(p.y, 0.0) * 9.0));
	if (treatment > 0.0) {
		wall = min(min(p.x + 2.3, 0.7 - p.x), min(-0.1 - p.y, p.y + 3.7));
	} else if (p.y < 0.0) {
		wall = min(p.x - 0.8, 2.0 - p.x);
	}
	float edge = 1.0 - smoothstep(0.015, 0.11, wall + (mid - 0.5) * 0.06);
	col = mix(col, vec3(0.27, 0.22, 0.15), edge * 0.35 * (1.0 - treatment * 0.6));

	// Sheets are two metres wide and welded. The thread has gone darker than the rest.
	float weld = 1.0 - smoothstep(0.0014, 0.0030, abs(p.x + 0.12 + treatment * 0.55));
	col = mix(col, vein * 0.62, weld * 0.6 * (1.0 - shabby));
	float marks = clamp(heels(p, 0.31, 0.20 + worn * 0.35) + heels(p + 7.7, 0.23, 0.10 + worn * 0.25), 0.0, 1.0);
	col = mix(col, vec3(0.13, 0.12, 0.11), marks * 0.55 * (1.0 - treatment * 0.5));
	// Four dents where the desk stood before 1998, and the stool's own rings in the other room.
	if (treatment > 0.0) {
		float ring = abs(length(p - vec2(-0.24, -2.04)) - 0.30 - 0.05 * mid);
		col = mix(col, vec3(0.45, 0.47, 0.45), (1.0 - smoothstep(0.02, 0.10, ring)) * 0.35);
	} else {
		float dent = min(min(length(p - vec2(0.33, 1.38)), length(p - vec2(0.35, 2.07))), min(length(p - vec2(-0.27, 1.34)), length(p - vec2(-0.25, 2.05))));
		col = mix(col, vein * 0.6, (1.0 - smoothstep(0.018, 0.024, dent)) * 0.6);
	}
	if (shabby > 0.0) {
		float stain = smoothstep(0.48, 0.60, fbm(p * 4.0 + 9.0));
		col = mix(col, col * 0.55, stain * 0.6);
		col = mix(col, vec3(0.50, 0.48, 0.43), smoothstep(0.35, 0.8, big) * 0.45);  // dust
	}
	ALBEDO = col;
	ROUGHNESS = clamp(0.40 + worn * 0.26 + (mid - 0.5) * 0.16 + edge * 0.1 + shabby * 0.4 + marks * 0.1, 0.2, 1.0);
	SPECULAR = 0.45;
	NORMAL = bump(big * 0.0010 + marble * 0.00012 - weld * 0.0004, NORMAL, VERTEX, 1.0);
}
