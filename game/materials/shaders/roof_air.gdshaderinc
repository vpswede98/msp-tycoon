// The air over the town on the afternoon on the roof: one sky for everything that shows it, fades into it or is lit by it.
// game/places/roof_room.gd sets all of this for the hour. +y is up, the sun goes down over the street.

uniform vec3 sun_way = vec3(-0.21, 0.05, 0.98);
uniform float sun_up = 3.0;                       // degrees over the edge of the world
uniform vec3 sun_light = vec3(1.9, 1.25, 0.66);   // on what is turned straight at it
uniform vec3 sky_light = vec3(0.30, 0.36, 0.46);  // from the whole sky, on what lies flat
uniform vec3 glow_light = vec3(0.2, 0.12, 0.06);  // more of it from where the sun is or went
uniform vec3 top = vec3(0.16, 0.27, 0.46);
uniform vec3 middle = vec3(0.34, 0.45, 0.60);
uniform vec3 pale = vec3(0.9, 0.85, 0.7);         // over the fire, before the blue
uniform vec3 edge_warm = vec3(1.55, 1.10, 0.66);
uniform vec3 edge_cold = vec3(0.62, 0.66, 0.70);
uniform vec3 belt = vec3(0.0);                    // the band opposite the sunset, over the earth's own shadow
uniform float cloud = 0.0;                        // 1 the later month: a wet grey sky
uniform float snow_on = 1.0;
uniform float lamps_on = 0.0;                     // the street lamps, that need some minutes to get warm
uniform float haze_reach = 1450.0;
uniform float amount = 0.0;                       // of the afternoon, 0 to 1

const vec3 SODIUM = vec3(1.0, 0.47, 0.13);
const vec3 FLOOD = vec3(0.86, 1.0, 1.02);         // the lamps over the ice
const vec2 RINK = vec2(-69.0, -21.5);
const float STREET = -9.64;

// The sky one sees that way.
vec3 air(vec3 way) {
	float up = max(way.y, 0.0);
	vec2 flat_way = way.xz / max(length(way.xz), 0.0001);
	float toward = dot(flat_way, sun_way.xz / max(length(sun_way.xz), 0.0001));
	float near = smoothstep(-0.45, 1.0, toward);
	near = near * near * (1.0 - 0.75 * cloud);
	vec3 low = mix(edge_cold, edge_warm, near);
	vec3 above = mix(middle, pale, near * exp(-up * 5.0));
	vec3 c = mix(low, above, 1.0 - exp(-up / mix(0.17, 0.085, near)));
	c = mix(c, top, 1.0 - exp(-pow(up * 1.55, 1.5)));
	// Opposite: a blue-grey shadow at the bottom and a dull rose over it.
	float far_side = smoothstep(0.35, -0.85, toward);
	c += belt * far_side * exp(-pow((up - 0.135) / 0.075, 2.0));
	c *= 1.0 - 0.28 * far_side * smoothstep(0.10, 0.0, up) * step(0.0001, belt.r);
	return c;
}

// What the sky gives a surface that is turned this way. The snow below gives some of it back.
vec3 from_sky(vec3 n, float seen) {
	float up = 0.5 + 0.5 * n.y;
	vec3 back = sky_light * mix(0.16, 0.52, snow_on);
	vec3 c = mix(back, sky_light, up) * seen;
	c += glow_light * pow(max(dot(n, normalize(vec3(sun_way.x, 0.25, sun_way.z))) * 0.5 + 0.5, 0.0), 2.0) * seen;
	return c;
}

// Whether the sun reaches a place: `need` is how high it has to stand to get over what is in the way.
float sun_seen(float need) {
	// The last hill takes it a little before the world does.
	return smoothstep(-0.35, 0.40, sun_up - max(need, 0.85)) * (1.0 - cloud);
}

float roof_haze(float away, float height) {
	// The smoke of the town lies low when it is this cold and quite still.
	float low = exp(-max(height - STREET, 0.0) / 34.0);
	return 0.86 * (1.0 - exp(-away / haze_reach * (0.55 + 1.1 * low) * (1.0 + 1.3 * cloud)));
}

// The light of the lamps out there: yellow in the streets, white over the ice, where the caretaker has a switch of his own.
vec3 lamp_light(vec2 at, float lamp) {
	float ice = 1.0 - smoothstep(20.0, 26.0, length((at - RINK) * vec2(1.0, 1.7)));
	return lamp * mix(SODIUM * 0.62 * lamps_on, FLOOD * 0.50 * step(0.50, amount) * (0.55 + 0.45 * smoothstep(0.50, 0.56, amount)), ice);
}

float hash_wide(vec2 p) {
	uvec2 q = uvec2(ivec2(floor(p + 0.5)) + 32768);
	uint n = q.x * 374761393u + q.y * 668265263u;
	n = (n ^ (n >> 13u)) * 1274126177u;
	return float((n ^ (n >> 16u)) & 65535u) / 65535.0;
}

float soft(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash_wide(i), hash_wide(i + vec2(1.0, 0.0)), f.x), mix(hash_wide(i + vec2(0.0, 1.0)), hash_wide(i + vec2(1.0, 1.0)), f.x), f.y);
}

float soft3(vec2 p) {
	return (soft(p) * 0.5 + soft(p * 2.03 + vec2(17.1, 9.2)) * 0.25 + soft(p * 4.12 + vec2(51.8, 27.9)) * 0.125) / 0.875;
}
