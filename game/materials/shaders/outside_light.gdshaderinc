// What everything outside has in common: the light of the open sky, the haze between here and
// the wood, and the time of year. game/garage/season_light.gd sets all of it for the day and
// the hour. The bounced light of the room does not reach out here, so nothing else is added.

uniform vec3 sky_light = vec3(0.05, 0.10, 0.18); // from straight above, on something white
uniform vec3 haze = vec3(0.10, 0.25, 0.50);      // the colour of the sky at the horizon
uniform float haze_from = 24.0;
uniform float haze_reach = 70.0;
uniform float haze_most = 0.86;
uniform float melt = 0.0;    // 0 in January, 1 when the last of it lies in the heaps
uniform vec3 snow_colour : source_color = vec3(0.76, 0.81, 0.86);

float haze_at(float away) {
	return haze_most * (1.0 - exp(-max(away - haze_from, 0.0) / haze_reach));
}

// How much of a place is under snow. `hold` is how long snow lies there, `n` the unevenness.
float snow_at(float hold, float up, float n) {
	return step(0.02, hold) * smoothstep(0.22, 0.62, up) * smoothstep(-0.05, 0.05, hold - melt + (n - 0.5) * 0.45);
}

// The noise of the room breaks into dashes this far from the middle of the world, because it
// rests on the last digits of large numbers. This one counts in whole numbers.
float wide_hash(vec2 p) {
	uvec2 q = uvec2(ivec2(floor(p + 0.5)) + 32768);
	uint n = q.x * 374761393u + q.y * 668265263u;
	n = (n ^ (n >> 13u)) * 1274126177u;
	return float((n ^ (n >> 16u)) & 65535u) / 65535.0;
}

float wide_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(wide_hash(i), wide_hash(i + vec2(1.0, 0.0)), f.x),
			mix(wide_hash(i + vec2(0.0, 1.0)), wide_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float wide_fbm(vec2 p) {
	return (wide_noise(p) * 0.5 + wide_noise(p * 2.03 + vec2(17.1, 9.2)) * 0.25 + wide_noise(p * 4.12 + vec2(51.8, 27.9)) * 0.125) / 0.875;
}
