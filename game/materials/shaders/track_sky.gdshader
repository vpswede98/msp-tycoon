shader_type sky;
// Over the old gravel pit: fog, an April morning, and a low sun.
#include "track_air.gdshaderinc"

void sky() {
	vec3 col = with_clouds(air_at(EYEDIR), EYEDIR);
	if (!AT_CUBEMAP_PASS) {
		float d = acos(clamp(dot(EYEDIR, sun_way), -1.0, 1.0));
		col += sun_shine * 9.0 * (1.0 - smoothstep(0.0046, mix(0.030, 0.0062, sun_round), d)) * mix(0.10, 1.0, sun_round);
	}
	COLOR = col;
}
