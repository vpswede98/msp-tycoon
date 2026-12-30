shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// The outside of the house from 1978: brown brick in half bond, 25 cm to a stone with its joint and 7.5 cm to a course.
// Lit by the open sky like everything else outside. COLOR.a is how much of the sky a place sees.
#include "noise.gdshaderinc"
#include "outside_light.gdshaderinc"

uniform vec3 stone : source_color = vec3(0.440, 0.330, 0.270);
uniform vec3 joint : source_color = vec3(0.50, 0.475, 0.43);

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 p = vec2(abs(wnrm.x) > 0.5 ? wpos.z : wpos.x, wpos.y + 0.17);
	float away = length(VERTEX);
	vec2 size = vec2(0.25, 0.075);
	float row = floor(p.y / size.y);
	vec2 q = vec2(p.x + 0.5 * size.x * mod(row, 2.0), p.y);
	vec2 cell = floor(q / size);
	vec2 f = (fract(q / size) - 0.5) * size;
	float px = max(length(dFdx(p)), length(dFdy(p)));
	vec2 e = size * 0.5 - abs(f);
	float in_joint = 1.0 - smoothstep(0.0050, 0.0075 + px, min(e.x, e.y));
	float own = hash21(cell + 11.0);
	float grain = mix(0.5, fbm(p * 140.0), 1.0 - smoothstep(1.5, 5.0, away));
	vec3 col = stone * (0.82 + 0.34 * own) * (0.72 + 0.56 * grain);
	col = mix(col, vec3(0.20, 0.165, 0.155), step(0.93, hash21(cell + 3.0)) * 0.5);
	col = mix(col, joint * (0.62 + 0.3 * grain), in_joint);
	// Rain comes under the roof's edge in the middle, and splashes up from the ground.
	float splash = 1.0 - smoothstep(0.0, 0.55, p.y + 0.35 * (fbm(vec2(p.x * 2.0, 1.0)) - 0.5));
	col *= 1.0 - 0.42 * splash;
	col = mix(col, vec3(0.10, 0.115, 0.075), splash * 0.35 * smoothstep(0.45, 0.7, fbm(p * 9.0)));
	float runs = smoothstep(0.58, 0.78, fbm(vec2(p.x * 3.0, p.y * 0.35)));
	col *= 1.0 - 0.25 * runs;
	float h = haze_at(away);
	ALBEDO = col * (1.0 - h);
	ROUGHNESS = 1.0;
	EMISSION = col * sky_light * 0.60 * COLOR.a * (1.0 - h) + haze * h;
	NORMAL = bump((grain * 0.0012 - in_joint * 0.006) * (1.0 - smoothstep(3.0, 9.0, away)), NORMAL, VERTEX, 1.0);
}
