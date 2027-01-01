shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// The town as it is seen from the roof. How much light each corner can get was worked out in tools/blender/roof_town.py:
//   COLOR  the colour as a root of its half, and how much of the sky is seen
//   UV     how much it shines when it is wet, and how long snow stays on it
//   UV2    how high the sun has to be, and how much the street lamps give
#include "roof_air.gdshaderinc"

uniform vec3 snow_colour = vec3(0.82, 0.86, 0.90);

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
	vec3 own = COLOR.rgb * COLOR.rgb * 2.0;
	float lamp = UV2.y * UV2.y * 4.0;
	float need = UV2.x * 10.0 - 2.0;
	float shine = UV.x;
	float grain = soft3(at.xz * 0.8 + at.y * 1.7);
	float lies = snow_on * step(0.02, UV.y) * smoothstep(0.22, 0.62, n.y) * smoothstep(-0.05, 0.10, UV.y + (grain - 0.5) * 0.45);
	own = mix(own, snow_colour * (0.93 + 0.14 * grain), lies);
	// Without snow the road is asphalt again.
	own = mix(own, vec3(0.085, 0.086, 0.092) * (0.8 + 0.4 * grain), step(0.95, UV.x) * (1.0 - snow_on));
	// What was painted as snow is the grit that lay under it all winter.
	float grit = smoothstep(0.24, 0.42, dot(own, vec3(0.3, 0.5, 0.2))) * smoothstep(0.3, 0.6, n.y) * step(shine, 0.9);
	own = mix(own, vec3(0.150, 0.132, 0.108) * (0.75 + 0.5 * grain), grit * (1.0 - snow_on));
	own *= mix(0.60, 1.0, snow_on);
	vec3 light = from_sky(n, 0.14 + 0.86 * COLOR.a);
	float facing = dot(n, sun_way);
	light += sun_light * max(facing + 0.06 * lies, 0.0) / (1.0 + 0.06 * lies) * sun_seen(need);
	vec3 lamps = lamp_light(at.xz, lamp);
	light += lamps;
	vec3 c = own * light;
	float glance = pow(1.0 - max(dot(n, to_eye), 0.0), 5.0);
	float gloss = mix(0.16 * n.y * n.y + 0.72 * shine, 0.25 * shine, snow_on) * (1.0 - lies);
	vec3 there = reflect(-to_eye, n);
	c += air(vec3(there.x, abs(there.y), there.z)) * gloss * (0.05 + 0.95 * glance) * COLOR.a;
	c += lamps * (1.0 - snow_on) * gloss * 0.55;
	float h = roof_haze(away, at.y);
	ALBEDO = mix(c, air(normalize(vec3(-to_eye.x, 0.015, -to_eye.z))), h);
}
