shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Every pane in the town. UV.x is when its lamp is lit, as a share of the afternoon (above 1.5: nobody is at home).
// UV.y is what is lit in there: 0 a room, 1 a television, 2 the tubes of a shop, 3 the glass of a street lamp,
// 4 a lamp over the ice, 5 a candle in a heap of snowballs, 6 a star or a candlestick, that hang there until the middle of January.
#include "roof_air.gdshaderinc"

varying vec3 at;
varying vec3 side;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	side = mat3(MODEL_MATRIX) * NORMAL;
}

void fragment() {
	vec3 to_eye = CAMERA_POSITION_WORLD - at;
	float away = length(to_eye);
	to_eye /= away;
	vec3 n = normalize(side);
	n = dot(n, to_eye) < 0.0 ? -n : n;
	float kind = floor(UV.y + 0.5);
	if (kind > 4.5 && snow_on < 0.5) {
		discard;
	}
	vec3 own = COLOR.rgb * COLOR.rgb * 2.0;
	float on = smoothstep(UV.x, UV.x + 0.004, amount) * step(UV.x, 1.5);
	vec3 there = reflect(-to_eye, n);
	float glance = pow(1.0 - max(dot(n, to_eye), 0.0), 5.0);
	// From up here one sees the yard and the house across in most of them, and the sky only in those far off.
	vec3 yard = from_sky(vec3(0.0, 1.0, 0.0), 0.55) * mix(0.10, 0.62, snow_on);
	vec3 mirrored = mix(yard, air(vec3(there.x, max(there.y, 0.02), there.z)), smoothstep(-0.10, 0.02, there.y));
	vec3 dark = vec3(0.004, 0.005, 0.007) + mirrored * (0.17 + 0.8 * glance);
	dark += sun_light * smoothstep(0.985, 0.9995, dot(there, sun_way)) * sun_seen(-1.0) * 3.0;
	vec3 lit = own * 0.95;
	if (kind == 1.0) {
		// Everybody watches the same ski race, but not on the same channel.
		float own_time = TIME + UV.x * 700.0;
		float now = mix(soft(vec2(floor(own_time * 0.9), 4.0)), soft(vec2(own_time * 2.3, 9.0)), 0.35);
		lit *= 0.45 + 1.0 * now;
	} else if (kind == 3.0) {
		// Cold it is nearly dark and pink. It needs some minutes before it is yellow.
		on = step(UV.x, amount);
		float warm = smoothstep(UV.x, UV.x + 0.07, amount);
		lit = mix(vec3(0.42, 0.13, 0.10), vec3(4.6, 2.35, 0.70), warm * warm);
		dark = vec3(0.35, 0.36, 0.36) * sky_light;
	} else if (kind == 4.0) {
		on = step(UV.x, amount);
		lit = mix(vec3(0.5, 0.55, 0.62), vec3(5.2, 6.0, 6.1), smoothstep(UV.x, UV.x + 0.06, amount));
		dark = vec3(0.35, 0.36, 0.36) * sky_light;
	} else if (kind == 5.0) {
		lit *= 0.80 + 0.35 * soft(vec2(TIME * 5.0, UV.x * 900.0));
		dark = vec3(0.62, 0.66, 0.70) * sky_light;
	}
	vec3 c = mix(dark, lit + dark * 0.5, on);
	// Light carries farther through the haze than a wall does.
	float h = roof_haze(away, at.y) * mix(1.0, 0.45, on);
	ALBEDO = mix(c, air(normalize(vec3(-to_eye.x, 0.015, -to_eye.z))), h);
}
