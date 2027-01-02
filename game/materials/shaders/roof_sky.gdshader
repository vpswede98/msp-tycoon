shader_type sky;
// The sky over the roof. The colours are the air's own (roof_air.gdshaderinc), so that what is far away goes into it without an edge.
#include "roof_air.gdshaderinc"

uniform vec3 moon_way = vec3(0.4, 0.05, -0.9);
uniform vec3 moon_light = vec3(0.0);
uniform vec3 moon_right = vec3(1.0, 0.0, 0.0);
uniform vec3 star_way = vec3(-0.5, 0.35, 0.8);
uniform float star_light = 0.0;
uniform vec3 far_wood = vec3(0.03, 0.05, 0.06);

void sky() {
	vec3 way = EYEDIR;
	vec3 c = air(way);
	if (cloud > 0.0) {
		vec2 p = way.xz / (abs(way.y) + 0.22);
		c *= mix(1.0, 0.72 + 0.62 * soft3(p * 1.5 + 9.0), cloud * smoothstep(0.0, 0.12, way.y));
	}
	if (!AT_CUBEMAP_PASS) {
		// Thin bands of ice high up, lit from below for as long as there is sun up there.
		vec2 p = way.xz / (way.y + 0.10);
		float veil = soft3(vec2(p.x * 0.55 + p.y * 0.25, p.y * 2.4 - p.x * 0.5) + 31.0);
		veil = smoothstep(0.52, 0.86, veil) * smoothstep(0.05, 0.20, way.y) * smoothstep(0.75, 0.25, way.y) * (1.0 - cloud);
		float toward = max(dot(way, normalize(vec3(sun_way.x, 0.12, sun_way.z))), 0.0);
		c += veil * (edge_warm * 0.42 * pow(toward, 3.0) + (edge_cold - middle * 0.55) * 0.20);
		// The sun: larger than it is and redder at the bottom, as one sees it over a cold town.
		float a = degrees(acos(clamp(dot(way, sun_way), -1.0, 1.0)));
		float out_there = 1.0 - cloud;
		c += sun_light * out_there * (exp(-a / 1.5) * 0.9 + exp(-a / 7.0) * 0.30) * smoothstep(-2.6, 0.6, sun_up);
		c += sun_light * out_there * smoothstep(0.42, 0.36, a) * 14.0 * smoothstep(-0.004, 0.012, way.y);
		// The moon, one day before it is full.
		vec3 to = way - moon_way;
		vec2 on = vec2(dot(to, moon_right), dot(to, normalize(cross(moon_right, moon_way)))) / 0.0088;
		float r = length(on);
		if (r < 1.6) {
			float seas = 0.70 + 0.42 * soft3(on * 1.6 + 5.0);
			float shade = smoothstep(1.06, 0.90, length(vec2(on.x * 1.03 + 0.05, on.y)));
			c = mix(c, c * 0.55 + moon_light * seas, smoothstep(1.04, 0.92, r) * mix(0.45, 1.0, shade));
		}
		c += moon_light * 0.035 * exp(-r / 5.0);
		// The evening star, and the first others.
		float s = distance(way, star_way);
		c += vec3(1.0, 0.95, 0.82) * star_light * (smoothstep(0.0022, 0.0004, s) * 5.0 + exp(-s / 0.004) * 0.25);
		if (star_light > 0.4 && way.y > 0.16) {
			vec3 q = way * 105.0;
			vec3 cell = floor(q);
			float has = hash_wide(cell.xz + cell.y * 37.0);
			vec3 mid = cell + 0.3 + 0.4 * vec3(hash_wide(cell.xy + 3.0), hash_wide(cell.yz + 7.0), hash_wide(cell.zx + 11.0));
			c += vec3(0.8, 0.88, 1.0) * step(0.984, has) * smoothstep(0.13, 0.03, distance(q, mid)) * (star_light - 0.4) * (0.25 + 0.9 * fract(has * 971.0));
		}
	}
	// The last hill, behind everything that has been built.
	float round_the = atan(way.x, way.z);
	float ridge = 0.010 + 0.013 * soft(vec2(round_the * 3.1 + 40.0, 1.0)) + 0.004 * soft(vec2(round_the * 17.0 + 80.0, 2.0)) + 0.0018 * soft(vec2(round_the * 210.0 + 900.0, 3.0));
	vec3 hill = mix(far_wood, air(normalize(vec3(way.x, 0.012, way.z))), 0.70 + 0.12 * cloud);
	COLOR = mix(c, hill, smoothstep(0.0008, -0.0008, way.y - ridge));
}
