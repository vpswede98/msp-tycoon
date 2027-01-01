shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
// What stands in the ruts, and what runs in the ditch. UV is (how deep, whether it runs). It is as brown as the ground, and has the sky and the wood in it.
#include "track_air.gdshaderinc"

uniform vec3 wood = vec3(0.020, 0.026, 0.018);      // the wood round about, as it is seen in water
uniform float light = 1.0;                          // how much of the day falls on the mud in it

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float runs = UV.y;
	float ragged = (wide_noise(p * 7.0) * 0.6 + wide_noise(p * 21.0) * 0.4 - 0.5) * 0.022;
	float deep = UV.x + ragged;
	vec3 eye = normalize((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz);
	vec2 flow = p * 5.0 + vec2(TIME * 0.9 * runs, 0.0);
	vec2 flow2 = p * 17.0 + vec2(TIME * 1.7 * runs, TIME * 0.23);
	vec2 ripple = (vec2(wide_noise(flow), wide_noise(flow.yx + 9.0)) - 0.5) * mix(0.020, 0.10, runs) + (vec2(wide_noise(flow2), wide_noise(flow2.yx + 3.0)) - 0.5) * mix(0.014, 0.085, runs);
	vec3 way = reflect(eye, normalize(vec3(ripple.x, 1.0, ripple.y)));
	way.y = max(way.y, 0.004);
	way = normalize(way);
	// Trees all round, with the points of the spruces against the sky, lower where they have felled.
	float side = atan(way.z, way.x);
	float line = 0.21 + 0.055 * wide_noise(vec2(side * 7.0, 2.0)) + 0.060 * wide_noise(vec2(side * 34.0, 5.0)) - 0.13 * smoothstep(2.55, 3.0, abs(side));
	vec3 seen = mix(wood, air_at(way), smoothstep(line - 0.02, line + 0.02, way.y));
	float glint = pow(max(dot(way, sun_way), 0.0), 900.0) * sun_round;
	float slant = 0.03 + 0.97 * pow(1.0 - clamp(-eye.y, 0.0, 1.0), 5.0);
	vec3 brown = mix(vec3(0.090, 0.064, 0.040), vec3(0.046, 0.034, 0.022), smoothstep(0.0, 0.12, deep)) * light;
	ALBEDO = mix(brown, seen, clamp(slant + 0.06, 0.0, 1.0)) + sun_shine * glint * 6.0;
	ALPHA = smoothstep(-0.002, 0.010, deep) * mix(0.93, 0.88, runs);
}
