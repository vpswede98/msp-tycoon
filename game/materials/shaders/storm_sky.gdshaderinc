// The sky on an evening when the thunder has gone by: torn cloud overhead, and the heavy bank it went away with standing
// over the wood on one side, lit from the other. Used by the sky itself and by the puddles, so that they show
// the same clouds. Needs outside_light.gdshaderinc.

uniform vec3 sky_top = vec3(0.12, 0.26, 0.50);
uniform vec3 sky_edge = vec3(0.45, 0.55, 0.62);
uniform float haze_scale = 1.0;                  // how much brighter the sky is drawn than its colours say
uniform float cloud = 1.0;                       // 0 is the clear sky of any other evening
uniform vec3 bank_way = vec3(0.86, 0.0, -0.51);  // where it stands: behind the shed, seen from the hut
uniform float flicker = 0.0;                     // light inside it, very far away

vec3 storm_sky(vec3 way) {
	float high = clamp(way.y, 0.0, 1.0);
	vec3 clear = mix(sky_edge, sky_top, 1.0 - pow(1.0 - high, 4.5));
	vec2 flat_way = normalize(way.xz + vec2(1e-5));
	// Torn cloud under a lighter sky. It runs together toward the horizon.
	vec2 p = way.xz / (high + 0.22);
	float torn = wide_fbm(p * vec2(1.1, 1.7) + vec2(4.0, 40.0));
	float over = smoothstep(0.28, 0.58, torn) * smoothstep(0.02, 0.16, high) * cloud;
	vec3 grey = mix(sky_edge * 0.86, sky_edge * vec3(0.40, 0.43, 0.48), smoothstep(0.50, 0.85, torn));
	vec3 seen = mix(clear, grey, over * 0.88);
	// The bank: heaped along its top edge, and hanging in grey threads underneath, where it still rains.
	float toward = dot(flat_way, normalize(bank_way.xz));
	vec2 along = vec2(atan(flat_way.y, flat_way.x) * 2.6, high * 5.5);
	float heaps = wide_fbm(along * 1.6 + vec2(30.0, 7.0));
	float top = mix(-0.10, 0.50, smoothstep(-0.35, 0.80, toward)) + (heaps - 0.5) * 0.26;
	float bank = smoothstep(top + 0.022, top - 0.030, high) * smoothstep(-0.55, -0.15, toward) * cloud;
	float inside = wide_fbm(along * vec2(2.4, 3.4) + vec2(3.0, 60.0));
	vec3 slate = mix(sky_edge * vec3(0.115, 0.135, 0.165), sky_edge * vec3(0.27, 0.29, 0.32), inside);
	// Where the sun gets at the heaps.
	slate = mix(slate, sky_edge * vec3(0.96, 0.84, 0.68), smoothstep(0.13, 0.0, top - high) * smoothstep(0.42, 0.68, inside) * 0.62);
	slate = mix(slate, sky_edge * vec3(0.34, 0.37, 0.40), smoothstep(0.16, 0.0, high) * (0.45 + 0.35 * wide_noise(vec2(along.x * 13.0, 0.0))));
	slate += vec3(0.50, 0.52, 0.66) * flicker * smoothstep(0.35, 0.75, inside) * smoothstep(0.55, 0.95, toward);
	return mix(seen, slate, bank);
}
