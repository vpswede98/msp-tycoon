shader_type sky;
// The whole sky over the sawmill on the days after the thunder. game/places/sawmill_room.gd sets it.
#include "outside_light.gdshaderinc"
#include "storm_sky.gdshaderinc"

uniform vec3 below = vec3(0.10, 0.09, 0.07);

void sky() {
	COLOR = EYEDIR.y > 0.0 ? storm_sky(EYEDIR) : mix(sky_edge, below, smoothstep(0.0, 0.10, -EYEDIR.y));
}
