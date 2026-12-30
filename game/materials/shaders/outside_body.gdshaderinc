// What outside.gdshader draws, and with WET what outside_wet.gdshader draws.
#include "noise.gdshaderinc"
#include "outside_light.gdshaderinc"

uniform float green = 0.0;   // how far the grass has come
uniform float leaves = 0.0;  // how many of the leaves are out
uniform float autumn = 0.0;  // how far they have turned
uniform float bounce = 0.0;  // how much the ground gives back to what stands on it, when the sun lies on sand
uniform float lift = 0.0;     // what a deep shade gives back of its own colour, where a wood or a wall stands close by
uniform vec3 grass : source_color = vec3(0.36, 0.39, 0.23);

#ifdef WET
#include "storm_sky.gdshaderinc"
uniform float wet = 1.0;           // 1 just after the rain, 0 when the yard is dry again
uniform float water_level = -0.60; // where the ruts and hollows begin to fill
// What stands beside the puddles and is seen in them: the hut, the shed and the saw house, as boxes.
const vec3 HOUSE_LOW[3] = { vec3(-1.72, -0.6, -3.02), vec3(14.0, -0.6, -22.0), vec3(8.5, -0.6, -57.0) };
const vec3 HOUSE_HIGH[3] = { vec3(5.02, 2.45, 0.22), vec3(26.0, 3.6, -14.0), vec3(37.6, 5.4, -46.76) };
const vec3 HOUSE_COLOUR[3] = { vec3(0.26, 0.26, 0.17), vec3(0.17, 0.028, 0.020), vec3(0.15, 0.035, 0.025) };

// What lies in still water, from a place on it and the way the eye is thrown back up.
vec3 in_the_water(vec3 from, vec3 way) {
	float line = 0.16 + 0.10 * wide_noise(vec2(atan(way.z, way.x) * 9.0, 2.0)) + 0.05 * wide_noise(vec2(atan(way.z, way.x) * 41.0, 5.0));
	vec3 seen = mix(vec3(0.030, 0.040, 0.026) * sky_light * 3.0 + haze * 0.10, storm_sky(way) * haze_scale, smoothstep(line - 0.012, line + 0.012, way.y));
	float nearest = 1e6;
	for (int i = 0; i < 3; i++) {
		vec3 a = (HOUSE_LOW[i] - from) / way;
		vec3 b = (HOUSE_HIGH[i] - from) / way;
		vec3 lo = min(a, b);
		vec3 hi = max(a, b);
		float enter = max(max(lo.x, lo.y), lo.z);
		float leave = min(min(hi.x, hi.y), hi.z);
		if (enter < leave && enter > 0.0 && enter < nearest) {
			nearest = enter;
			// A house does not end with an edge in water that is never quite still.
			seen = mix(seen, HOUSE_COLOUR[i] * sky_light * 1.1, smoothstep(0.0, 1.6, leave - enter));
		}
	}
	return seen;
}
#endif

varying vec3 wpos;
varying vec3 wnrm;

// Wood seen close. From 8 in UV.x the two numbers are a place in metres: 10 is the end of a board or a log, counted
// from its heart, 20 is along the grain (across, along), 30 is bark (around, along). See tools/blender/mill_timber.py.
vec3 timber(vec3 col, vec2 uv, float px, float own) {
	float kind = floor(uv.x / 10.0 + 0.5);
	vec2 q = vec2(uv.x - kind * 10.0, uv.y);
	if (kind < 1.5) {
		float r = length(q) * (1.0 + 0.10 * (wide_noise(normalize(q + 0.0001) * 3.0 + 40.0) - 0.5));
		float fine = 1.0 - smoothstep(0.0012, 0.0032, px);
		float ring = pow(0.5 + 0.5 * sin(r * 1250.0 + 5.0 * wide_noise(vec2(r * 60.0, 3.0))), 2.0);
		col = mix(col, col * vec3(0.66, 0.55, 0.43), ring * 0.62 * fine);
		col *= mix(vec3(0.80, 0.66, 0.52), vec3(1.06), smoothstep(0.050, 0.066, r));
		// The marks of the saw blade, and a crack from the heart where it has dried.
		col *= 1.0 - 0.10 * fine * wide_noise(vec2((q.x * 0.5 + q.y) * 420.0, 7.0));
		float turn = atan(q.y, q.x);
		float crack = abs(turn - (fract(own * 97.0) * 6.0 - 3.0)) * r;
		col *= 1.0 - 0.75 * (1.0 - smoothstep(0.0008, 0.0022, crack + r * 0.012)) * fine;
	} else if (kind < 2.5) {
		float fine = 1.0 - smoothstep(0.0015, 0.006, px);
		vec2 cell = floor(vec2(q.x / 0.09, q.y / 0.55));
		vec2 knot = (cell + 0.2 + 0.6 * vec2(wide_hash(cell), wide_hash(cell + 7.0))) * vec2(0.09, 0.55);
		float there = step(0.52, wide_hash(cell + 19.0));
		float d = length((q - knot) * vec2(1.0, 0.7));
		float bend = there * 0.012 * exp(-d * 45.0) * sign(q.x - knot.x);
		float streak = wide_noise(vec2((q.x + bend) * 260.0, q.y * 2.6)) * 0.6 + wide_noise(vec2((q.x + bend) * 75.0, q.y * 0.9 + 5.0)) * 0.4;
		col *= mix(1.0, 0.70 + 0.52 * streak, fine);
		col = mix(col, col * vec3(0.42, 0.30, 0.22), there * (1.0 - smoothstep(0.006, 0.011, d)) * (1.0 - smoothstep(0.004, 0.012, px)));
	} else {
		float fine = 1.0 - smoothstep(0.004, 0.016, px);
		float wave = 0.02 * wide_noise(vec2(q.x * 20.0, q.y * 14.0));
		// Plates about as long as a hand, with cracks between them that are not deep enough to be lines from afar.
		float plate = wide_noise(vec2((q.x + wave) * 38.0, q.y * 13.0)) * 0.55 + wide_noise(vec2((q.x - wave) * 85.0, q.y * 47.0)) * 0.45;
		float crack = 1.0 - smoothstep(0.22, 0.44, plate);
		col *= mix(0.97, mix(1.08, 0.62, crack), fine);
		col = mix(col, col * vec3(1.16, 1.02, 0.90), smoothstep(0.58, 0.8, plate) * fine);
	}
	return col;
}

void vertex() {
	if (UV.x > 1.5 && UV.x < 2.5) {
		VERTEX.y -= 0.12 * (1.0 - melt);  // the dry straws of the lawn lie under the snow
	}
	if (UV.x > 3.5 && UV.x < 8.0 && UV.y > leaves) {
		VERTEX = vec3(0.0, -1.0, 0.0);  // not out yet, or on the ground: all its corners in one point
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	bool wood = UV.x > 8.0;
	bool leaf = UV.x > 3.5 && !wood;
	bool cloth = UV.x > 2.5 && !leaf && !wood;
	bool straw = UV.x > 1.5 && UV.x < 2.5;
	float living = straw ? 0.45 : (cloth || leaf || wood ? 0.0 : UV.x);
	vec3 up = normalize(wnrm) * (FRONT_FACING ? 1.0 : -1.0);
	vec2 p = wpos.xz + wpos.y * 0.31;
	float away = length(VERTEX);
	float big = wide_noise(p * 1.1);
	float small = 0.5;
	if (away < 26.0 && !cloth) {
		small = mix(wide_noise(p * 13.0) * 0.6 + wide_noise(p * 41.0) * 0.4, 0.5, smoothstep(9.0, 26.0, away));
	}
	float n = big * 0.55 + small * 0.45;

	vec3 col = COLOR.rgb * COLOR.rgb * 2.0;
	col = mix(col, grass * (0.55 + 0.9 * n), living * green * 0.85 * smoothstep(0.30, 0.95, n + green * 0.40));
	if (wood) {
		vec2 px = fwidth(UV);
		col = timber(col, UV, max(px.x, px.y), COLOR.r);
	}
	if (leaf) {
		// New ones are light. In autumn some go yellow and some brown, each in its own week.
		col = mix(col * vec3(1.35, 1.35, 0.9), col, smoothstep(0.6, 1.0, leaves + autumn));
		vec3 turned = mix(vec3(0.36, 0.24, 0.05), vec3(0.20, 0.09, 0.035), fract(UV.y * 17.0));
		col = mix(col, turned * (0.6 + 0.6 * small), smoothstep(0.0, 0.35, autumn - (1.0 - UV.y) * 0.65));
	}
	col *= 0.86 + 0.28 * small;
	float snow = leaf ? 0.0 : snow_at(wood ? 0.4 : UV.y, up.y, n);
	// Late snow is coarse, and full of what blew onto it.
	if (snow > 0.0) {
		float dirt = melt * (0.22 + 0.55 * smoothstep(0.35, 0.8, small * 0.6 + wide_noise(p * 3.7) * 0.4));
		col = mix(col, snow_colour * (0.90 + 0.12 * big) * (1.0 - dirt), snow);
	}

	float h = haze_at(away);
#ifdef WET
	// Sand and wood go dark when they are wet, and what is under a roof stays as it was.
	float damp = wet * (1.0 - 0.55 * smoothstep(0.35, 0.65, big)  * (1.0 - wet)) * mix(0.45, 1.0, smoothstep(-0.1, 0.6, up.y));
	col *= mix(1.0, 0.56, damp);
	float hollow = clamp((water_level - wpos.y) * 9.0, -0.55, 0.75);
	float shore = wide_fbm(wpos.xz * 0.40 + vec2(3.7, 11.3)) + 0.035 * wide_noise(wpos.xz * 7.0) + 0.30 * hollow;
	float pool = straw || cloth || leaf || wood ? 0.0 : smoothstep(0.0, 0.020, shore - mix(1.05, 0.640, wet)) * smoothstep(0.90, 0.97, up.y) * step(wpos.y, -0.40);
	vec3 eye = normalize((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz);
	float slant = pow(1.0 - clamp(-eye.y, 0.0, 1.0), 5.0);
	vec3 shine = vec3(0.0);
	if (pool > 0.0) {
		vec2 ripple = (vec2(wide_noise(wpos.xz * 5.0), wide_noise(wpos.zx * 5.0 + 9.0)) - 0.5) * 0.05 + (vec2(wide_noise(wpos.xz * 19.0), wide_noise(wpos.zx * 19.0 + 3.0)) - 0.5) * 0.045;
		vec3 still = normalize(vec3(ripple.x, 1.0, ripple.y));
		vec3 way = reflect(eye, still);
		way.y = max(way.y, 0.004);
		shine = in_the_water(wpos, way) * (0.03 + 0.97 * slant) * pool;
		col *= mix(1.0, 0.42, pool);
	}
	// Tin, wet boards and the sand between the puddles: a dull shine against the light.
	float graze = pow(1.0 - clamp(dot(-eye, up), 0.0, 1.0), 4.0);
	shine += haze * graze * 0.15 * damp * smoothstep(0.55, 0.95, up.y) * (1.0 - living) * (1.0 - pool) * (0.5 + 0.5 * small);
#endif
	ALBEDO = col * (1.0 - h) * mix(1.0, COLOR.a, 0.5);
	ROUGHNESS = 1.0;
	// A straw is lit from all round, like the lawn it stands in.
	float open = straw ? 1.0 : 0.62 + 0.38 * up.y;
	// Nothing is so dark that the sky leaves it black: leaves shine a little.
	vec3 sand = vec3(1.18, 0.98, 0.72) * bounce * (0.5 - 0.5 * up.y);
	vec3 shade_of = col + lift * col / max(max(col.r, max(col.g, col.b)), 0.004);
	EMISSION = max(shade_of, vec3(0.032)) * sky_light * (open + sand) * COLOR.a * (1.0 - h) + haze * h;
#ifdef WET
	EMISSION += shine * (1.0 - h);
#endif
	float rough = smoothstep(0.2, 0.6, up.y) * clamp(1.0 - away / 24.0, 0.0, 1.0);
#ifdef WET
	rough *= 1.0 - pool;
#endif
	vec3 bumped = bump(big * 0.05 + small * mix(0.012, 0.006, snow), NORMAL, VERTEX, 1.0);
	NORMAL = normalize(mix(NORMAL, bumped, cloth ? 0.0 : rough));
	if (straw) {
		NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	}
}
