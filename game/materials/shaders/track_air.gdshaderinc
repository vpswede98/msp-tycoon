// The sky over the race track, for the sky itself and for what stands in the ruts. game/places/track_room.gd sets all of it, from the fog in the morning to the evening.
#include "outside_light.gdshaderinc"

uniform vec3 sky_high = vec3(0.20, 0.36, 0.66);
uniform vec3 sky_low = vec3(0.55, 0.66, 0.78);
uniform vec3 sun_way = vec3(0.4, 0.55, 0.72);     // toward the sun
uniform vec3 sun_shine = vec3(1.0, 0.85, 0.62);
uniform float sun_round = 1.0;                    // how sharp its edge is: through fog there is none
uniform float cloud = 0.4;

vec3 air_at(vec3 way) {
	float up = max(way.y, 0.0);
	vec3 col = mix(sky_low, sky_high, pow(up, 0.55));
	float to_sun = max(dot(way, sun_way), 0.0);
	// It is lighter toward the sun, and most of all low down.
	col += sun_shine * (0.10 * pow(to_sun, 5.0) + 0.28 * pow(to_sun, 38.0)) * (1.0 - 0.55 * up);
	return col;
}

// Thin and torn, high up. They come from the west and take their light from the side.
vec3 with_clouds(vec3 col, vec3 way) {
	if (way.y < 0.015 || cloud <= 0.0) {
		return col;
	}
	vec2 p = way.xz / (way.y + 0.16) * vec2(0.62, 1.15);
	float torn = wide_fbm(p * 1.4 + vec2(3.0, 40.0)) * 0.62 + wide_fbm(p * vec2(3.1, 5.2) + 11.0) * 0.38;
	float there = smoothstep(0.56 - 0.20 * cloud, 0.86 - 0.12 * cloud, torn) * smoothstep(0.015, 0.16, way.y);
	float shine = 0.5 + 0.5 * dot(way, sun_way);
	return mix(col, mix(sky_low * 1.12, sky_low + sun_shine * 0.42, shine * shine), there * 0.72);
}
