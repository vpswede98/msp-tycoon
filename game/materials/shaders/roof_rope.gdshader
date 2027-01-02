shader_type spatial;
render_mode cull_back;
// The rope from the belt to the hook. The mesh is a straight tube of 1 m along z, 1 thick; here it hangs from `from` to `to` in
// the room, `sag` lower in the middle than a straight line.
#include "roof_air.gdshaderinc"

uniform vec3 from = vec3(0.0);
uniform vec3 to = vec3(0.0, 0.0, 1.0);
uniform float sag = 0.4;
uniform float thick = 0.0055;

varying vec2 on;
varying float off_hook;

vec3 way(float t) {
	return mix(from, to, t) - vec3(0.0, sag * 4.0 * t * (1.0 - t), 0.0);
}

void vertex() {
	float t = VERTEX.z;
	vec3 along = normalize(way(t + 0.01) - way(t - 0.01));
	vec3 across = normalize(cross(vec3(0.0, 1.0, 0.0), along));
	vec3 up = cross(along, across);
	vec3 out_way = across * VERTEX.x + up * VERTEX.y;
	on = vec2(atan(VERTEX.y, VERTEX.x) / 6.2832, t * max(distance(from, to), 0.9 * sag * 2.0));
	off_hook = t;
	VERTEX = way(t) + out_way * thick * (1.0 + 0.9 * smoothstep(0.95, 0.955, t));
	NORMAL = normalize(out_way);
}

void fragment() {
	// Woven: white with a red and a dark thread that go round, one each way.
	float a = fract(on.x * 2.0 + on.y * 38.0);
	float b = fract(-on.x * 2.0 + on.y * 38.0);
	vec3 own = vec3(0.50, 0.47, 0.41);
	own = mix(own, vec3(0.36, 0.055, 0.035), smoothstep(0.14, 0.10, abs(a - 0.5)));
	own = mix(own, vec3(0.03, 0.035, 0.05), smoothstep(0.10, 0.07, abs(b - 0.5)));
	own *= 0.72 + 0.42 * abs(sin((on.x * 8.0 + on.y * 150.0) * 3.1416));
	own = mix(own, vec3(0.02), smoothstep(0.945, 0.95, off_hook) * 0.92);
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	ALBEDO = own * mix(0.7, 1.0, snow_on);
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
	IRRADIANCE = vec4(from_sky(n, 0.9), 1.0);
	RADIANCE = vec4(sky_light * 0.4, 1.0);
}
