shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// The asphalt behind the house a wet morning in November: patched, worn down to the stones where the lorries turn, with
// water in the hollows that has the grey sky in it. Under the first snow it is white, with what wheels have pressed.
#include "noise.gdshaderinc"
#include "outside_light.gdshaderinc"

uniform float wet = 1.0;

varying vec3 wpos;

float to_line(vec2 p, vec2 a, vec2 b) {
	vec2 along = b - a;
	return length(p - a - along * clamp(dot(p - a, along) / dot(along, along), 0.0, 1.0));
}

// How much something that stands on its wheels here takes of the sky: its middle, its turn and half its size.
float under_a(vec2 p, vec2 middle, float turn, vec2 half_size) {
	float a = radians(turn);
	vec2 q = p - middle;
	q = abs(vec2(q.x * cos(a) - q.y * sin(a), q.x * sin(a) + q.y * cos(a))) - half_size;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
	return 1.0 - smoothstep(-0.28, 0.42, d);
}

// One walk from a to b: left, right, left, each a little out of line.
float soles(vec2 p, vec2 a, vec2 b, float beside, float stride) {
	vec2 way = normalize(b - a);
	float along = dot(p - a, way);
	float across = dot(p - a, vec2(-way.y, way.x)) - beside;
	float id = floor(along / stride);
	float jolt = wide_hash(vec2(id, 40.0 + beside * 50.0)) - 0.5;
	float side = mod(id, 2.0) * 2.0 - 1.0;
	vec2 q = vec2(along - (id + 0.5) * stride - jolt * 0.07, across - side * 0.10 - jolt * 0.05);
	q.y += side * q.x * 0.16;                  // toes point out
	float broad = 0.050 - 0.012 * (1.0 - smoothstep(0.0, 0.05, abs(q.x + 0.03)));
	return (1.0 - smoothstep(0.78, 1.12, length(q / vec2(0.148, broad)))) * step(0.0, along) * step(along, length(b - a));
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float away = length(VERTEX);
	float px = max(length(dFdx(p)), length(dFdy(p)));
	float close = (1.0 - smoothstep(4.0, 12.0, away)) * (1.0 - smoothstep(0.005, 0.016, px));
	float big = wide_fbm(p * 0.33 + 7.0);
	float mid = wide_fbm(p * 2.3 + 3.0);
	float stones = mix(0.5, wide_noise(p * 95.0) * 0.6 + wide_noise(p * 47.0) * 0.4, close);
	vec3 col = mix(vec3(0.115, 0.118, 0.120), vec3(0.185, 0.182, 0.172), clamp(big * 1.2 - 0.1, 0.0, 1.0));
	col *= 0.66 + 0.68 * stones;
	// Where they dug for the fibre in 2001: a strip from the house to the gate, blacker and with a seam of tar.
	float dig = abs(p.x - 1.15 - 0.03 * p.y - 0.03 * mid);
	col = mix(col, col * vec3(0.66, 0.67, 0.70), (1.0 - smoothstep(0.30, 0.32, dig)) * 0.8);
	col = mix(col, vec3(0.035), (1.0 - smoothstep(0.010, 0.028, abs(dig - 0.31))) * 0.8);
	// Cracks across it, and moss in the ones by the wall.
	float line = abs(p.y - 8.6 + 0.5 * sin(p.x * 0.7) + (wide_noise(p * 3.0) - 0.5) * 0.45);
	float crack = 1.0 - smoothstep(0.004, 0.018 + px, line);
	crack = max(crack, (1.0 - smoothstep(0.003, 0.014 + px, abs(p.x + 1.9 + 0.3 * sin(p.y * 0.9) + (wide_noise(p * 4.0) - 0.5) * 0.3))) * step(5.2, p.y));
	col = mix(col, vec3(0.040, 0.042, 0.030), crack * 0.85);
	// The yellow lines of the loading bay, three times painted and nearly gone.
	float bay = min(abs(p.x - 5.25), abs(p.x - 9.55));
	float paint = (1.0 - smoothstep(0.045, 0.055, bay)) * step(5.45, p.y) * step(p.y, 9.4) * smoothstep(0.40, 0.62, mid * 0.6 + stones * 0.45);
	col = mix(col, vec3(0.40, 0.31, 0.08), paint * 0.62);
	// Wet leaves along the kerb and the wall.
	vec2 leaf_cell = floor(p * 9.0);
	vec2 q = fract(p * 9.0) - 0.5 - 0.5 * (vec2(wide_hash(leaf_cell), wide_hash(leaf_cell + 9.0)) - 0.5);
	float corner = max(1.0 - smoothstep(0.1, 0.9, p.y - 3.8), smoothstep(12.2, 13.4, p.y + 0.5 * mid));
	float leaf = step(1.0 - 0.32 * corner - 0.03, wide_hash(leaf_cell + 31.0)) * (1.0 - smoothstep(0.16, 0.20, length(q * vec2(1.0, 1.4 + wide_hash(leaf_cell + 3.0)))));
	col = mix(col, mix(vec3(0.17, 0.10, 0.035), vec3(0.10, 0.055, 0.025), wide_hash(leaf_cell + 77.0)), leaf * 0.9);

	float hollow = wide_fbm(p * vec2(0.42, 0.55) + vec2(3.1, 8.7)) + 0.10 * (mid - 0.5);
	float damp = wet * smoothstep(0.30, 0.50, hollow + 0.18);
	float pool = wet * smoothstep(0.605, 0.625, hollow);
	col *= mix(1.0, 0.58, damp);

	// The first snow: thin, and pressed grey where the cars have come in and out this morning.
	float tracks = min(abs(abs(p.x - 0.193 - 0.2126 * p.y) - 0.75), abs(abs(p.x + 1.80 + 0.105 * p.y) - 0.82));
	tracks = length(vec2(tracks, max(6.0 - p.y, 0.0)));      // backed in this far, and nobody has driven up to the wall
	float driven = 1.0 - smoothstep(0.07, 0.17, tracks + (mid - 0.5) * 0.06);
	float walked = min(to_line(p, vec2(3.76, 4.1), vec2(1.7, 5.5)), to_line(p, vec2(3.3, 4.5), vec2(-2.3, 5.75)));
	float trod = 1.0 - smoothstep(0.02, 0.62, walked + (mid - 0.5) * 0.4);
	// Each of them has gone their own way, with shoes that let the asphalt through.
	float shoes = max(max(soles(p, vec2(3.76, 4.1), vec2(1.7, 5.5), 0.16, 0.37), soles(p, vec2(3.80, 4.1), vec2(1.1, 5.9), -0.22, 0.33)),
			max(soles(p, vec2(3.3, 4.5), vec2(-2.3, 5.75), 0.10, 0.39), soles(p, vec2(3.4, 4.3), vec2(-1.7, 6.6), -0.05, 0.35)));
	float grit = mid * 0.30 + wide_noise(p * 11.0) * 0.32 + wide_noise(p * 31.0) * 0.38;
	float gone = max(max(driven, trod * 0.74), shoes * 0.86);
	float snow = snow_at(0.62, 1.0, grit) * (1.0 - smoothstep(0.30, 0.95, gone + (grit - 0.5) * 0.75));
	col = mix(col, snow_colour * (0.88 + 0.14 * big) * (1.0 - 0.26 * driven) * (1.0 - 0.18 * trod), snow);
	// Under the car and the trailer there is hardly any sky.
	float shade = max(under_a(p, vec2(2.0, 8.5), 12.0, vec2(0.82, 2.10)), 0.8 * under_a(p, vec2(-2.56, 7.10), -6.0, vec2(0.78, 1.45)));
	col *= 1.0 - 0.72 * shade;
	pool *= 1.0 - snow;
	damp *= 1.0 - snow;

	vec3 eye = normalize((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz);
	float slant = pow(1.0 - clamp(-eye.y, 0.0, 1.0), 5.0);
	// In the water: the sky, and the dark of the houses along its lower edge.
	vec3 way = reflect(eye, normalize(vec3((wide_noise(p * 6.0) - 0.5) * 0.03, 1.0, (wide_noise(p * 6.0 + 40.0) - 0.5) * 0.03)));
	float roofs = 0.20 + 0.10 * wide_noise(vec2(atan(way.z, way.x) * 5.0, 1.0));
	vec3 mirrored = mix(sky_light * 0.10, haze * 1.05, smoothstep(roofs - 0.03, roofs + 0.03, way.y));
	float h = haze_at(away);
	vec3 shine = mirrored * (0.05 + 0.95 * slant) * (pool + damp * 0.16 * (0.4 + stones));
	ALBEDO = col * (1.0 - h) * mix(1.0, 0.4, pool);
	ROUGHNESS = 1.0;
	float under = 0.35 + 0.65 * smoothstep(0.0, 1.3, p.y - 3.75);     // close to the wall there is only half a sky
	EMISSION = (col * mix(1.0, 0.4, pool) * sky_light * under * COLOR.a + shine) * (1.0 - h) + haze * h;
	NORMAL = bump((stones * 0.0022 * (1.0 - snow) + mid * 0.006) * close * (1.0 - pool), NORMAL, VERTEX, 1.0);
}
