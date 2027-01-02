shader_type spatial;
// The television in the day room: curling, all morning. Two shots, the stones seen from above and the long sheet from behind.
// `at` is the time in seconds, from game/places/sippbacken_room.gd, which lights the room after the same clock.
#include "noise.gdshaderinc"

uniform float at = 0.0;
uniform float power = 1.5;

varying vec2 p;

void vertex() {
	p = vec2(VERTEX.x / 0.59, (VERTEX.y - 0.830) / 0.45);   // -0.5 .. 0.5 over the picture
}

vec3 over(vec3 under, vec3 colour, float there) {
	return mix(under, colour, clamp(there, 0.0, 1.0));
}

float disc(vec2 q, float r, float soft) {
	return 1.0 - smoothstep(r - soft, r + soft, length(q));
}

vec3 rings(vec3 col, vec2 q, float size, float soft) {
	col = over(col, vec3(0.055, 0.165, 0.420), disc(q, 0.360 * size, soft));
	col = over(col, vec3(0.700, 0.780, 0.830), disc(q, 0.240 * size, soft));
	col = over(col, vec3(0.500, 0.050, 0.045), disc(q, 0.120 * size, soft));
	return over(col, vec3(0.700, 0.780, 0.830), disc(q, 0.030 * size, soft));
}

vec3 stone(vec3 col, vec2 q, float r, vec3 handle, float turn) {
	col = over(col, col * 0.55, disc(q - vec2(0.16, -0.20) * r, r * 1.05, r * 0.25));
	col = over(col, vec3(0.175, 0.180, 0.190), disc(q, r, r * 0.10));
	col = over(col, vec3(0.330, 0.340, 0.350), disc(q - vec2(-0.15, 0.2) * r, r * 0.66, r * 0.20));
	vec2 h = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * q;
	return over(col, handle, step(abs(h.x), r * 0.62) * step(abs(h.y), r * 0.20));
}

vec3 from_above(vec2 q, float t) {
	q *= vec2(1.31, 1.0);
	q += vec2(0.02 * sin(t * 0.21), 0.05);
	vec3 ice = vec3(0.640, 0.740, 0.800) * (0.95 + 0.08 * vnoise(q * 90.0));
	vec3 col = rings(ice, q, 1.0, 0.006);
	col = over(col, vec3(0.10, 0.10, 0.12), 1.0 - smoothstep(0.0015, 0.004, min(abs(q.x), abs(q.y))));
	col = stone(col, q - vec2(-0.105, 0.075), 0.050, vec3(0.62, 0.45, 0.03), 0.7);
	col = stone(col, q - vec2(0.190, 0.160), 0.050, vec3(0.50, 0.03, 0.03), 2.1);
	col = stone(col, q - vec2(0.060, -0.190), 0.050, vec3(0.62, 0.45, 0.03), 1.4);
	float s = clamp(t / 7.0, 0.0, 1.0);
	float run = 1.0 - (1.0 - s) * (1.0 - s);
	vec2 moving = vec2(-0.34 + 0.30 * run * run, -0.78 + 0.84 * run);
	return stone(col, q - moving, 0.050, vec3(0.50, 0.03, 0.03), 3.0 * run);
}

vec3 from_behind(vec2 q, float t) {
	float far = 0.150;
	vec3 col = vec3(0.045, 0.055, 0.075) + 0.05 * step(0.6, hash21(floor(vec2(q.x * 46.0, q.y * 30.0 + floor(t * 2.0) * 0.0)))) * step(far + 0.05, q.y);
	col = over(col, vec3(0.10, 0.20, 0.36), step(far, q.y) * step(q.y, far + 0.055));
	if (q.y < far) {
		float depth = 0.085 / (far + 0.012 - q.y);          // how far away, 1 in front
		float x = q.x * depth * 1.6;
		vec3 ice = vec3(0.610, 0.710, 0.780) * (0.85 + 0.25 * smoothstep(0.0, 0.3, far - q.y));
		col = over(ice * 0.55, ice, step(abs(x), 0.30));
		col = over(col, vec3(0.10, 0.10, 0.12), step(abs(x), 0.004));
		vec2 house = vec2(q.x, (q.y - (far - 0.050)) * 4.2);
		col = rings(col, house, 0.34, 0.010);
		float s = clamp(t / 5.0, 0.0, 1.0);
		vec2 where = vec2(0.045 - 0.03 * s, mix(-0.22, far - 0.060, sqrt(s)));
		float size = mix(0.050, 0.013, sqrt(s));
		col = stone(col, (q - where) * vec2(1.0, 1.8), size, vec3(0.62, 0.45, 0.03), 0.4 + s * 5.0);
		// Two who sweep before it, bent double.
		for (int i = 0; i < 2; i++) {
			float side = float(i) * 2.0 - 1.0;
			vec2 body = (q - where - vec2(side * size * 1.9 + 0.2 * size * sin(t * 13.0 + side), size * 2.2)) / size;
			col = over(col, vec3(0.06, 0.07, 0.10), step(length(body * vec2(1.0, 0.55)), 1.0));
			col = over(col, vec3(0.50, 0.06, 0.05), step(length((body - vec2(0.0, 1.0)) * vec2(1.0, 0.8)), 0.9));
			col = over(col, vec3(0.45, 0.30, 0.22), step(length(body - vec2(-side * 0.6, 2.0)), 0.42));
		}
	}
	return col;
}

void fragment() {
	float round_it = mod(at, 12.0);
	vec3 col = round_it < 7.0 ? from_above(p, round_it) : from_behind(p, round_it - 7.0);
	// What the channel lays over it: the board with the ends, where nobody can read it from the sofa.
	vec2 board = p - vec2(-0.30, -0.385);
	col = over(col, vec3(0.02, 0.05, 0.13), step(abs(board.x), 0.135) * step(abs(board.y), 0.050));
	float cell = floor((board.x + 0.135) / 0.027);
	col = over(col, vec3(0.75), step(abs(board.x), 0.128) * step(0.35, fract((board.x + 0.135) / 0.027)) * step(abs(abs(board.y) - 0.022), 0.009) * step(0.30, hash21(vec2(cell, floor(board.y * 20.0)))));
	float line = 0.90 + 0.10 * sin(p.y * 576.0 * 3.1416);
	float close = 1.0 - smoothstep(0.3, 1.2, fwidth(p.y * 288.0));
	col *= mix(1.0, line, close) * (1.0 - 0.55 * dot(p, p)) * (0.97 + 0.03 * sin(at * 41.0));
	ALBEDO = vec3(0.012);
	ROUGHNESS = 0.10;
	SPECULAR = 0.5;
	EMISSION = col * power;
}
