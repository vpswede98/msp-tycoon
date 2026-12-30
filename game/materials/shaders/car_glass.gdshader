shader_type spatial;
render_mode ambient_light_disabled, blend_mix, depth_draw_never, specular_schlick_ggx;
// The windows of a car. One sees in through them, and the sky in them when looking along. `swept` is the windscreen:
// dust all over but where the wipers have gone.
#include "noise.gdshaderinc"
#include "outside_light.gdshaderinc"

uniform float swept = 0.0;
uniform vec3 tint : source_color = vec3(0.09, 0.12, 0.12);
uniform vec3 dust : source_color = vec3(0.70, 0.62, 0.48);

varying vec3 lpos;
varying vec3 wnrm;

void vertex() {
	lpos = VERTEX;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float wiper(vec2 p, vec2 at) {
	vec2 d = p - at;
	float away = length(d);
	float turn = atan(d.y, d.x);
	float band = smoothstep(0.10, 0.115, away) * (1.0 - smoothstep(0.545, 0.56, away));
	return band * smoothstep(0.08, 0.10, turn) * (1.0 - smoothstep(2.25, 2.28, turn));
}

void fragment() {
	vec3 n = normalize(wnrm);
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 r = reflect(-v, n);
	float edge = 0.05 + 0.90 * pow(1.0 - clamp(dot(v, n), 0.0, 1.0), 5.0);
	vec3 seen = mix(sky_light * vec3(0.62, 0.50, 0.36), mix(haze, sky_light, smoothstep(0.1, 0.9, r.y)), smoothstep(-0.05, 0.06, r.y));
	float film = 0.05 + 0.10 * fbm3((lpos + vec3(20.0)) * 5.0);
	film += 0.16 * (1.0 - smoothstep(0.93, 1.02, lpos.y));
	// Along the glass, so that the arcs are round on it and not on the wall behind.
	vec2 on = vec2(lpos.x, (lpos.y - 0.94) * 1.65);
	float clean = max(wiper(on, vec2(-0.44, -0.02)), wiper(on, vec2(0.16, -0.02)));
	film = mix(film, mix(0.30 + 0.12 * fbm3((lpos + vec3(20.0)) * 14.0), 0.03, clean), swept);
	float a = clamp(0.20 + film, 0.0, 1.0);
	float all = 1.0 - (1.0 - a) * (1.0 - edge);
	vec3 col = mix(tint, dust, film / (0.20 + film));
	ALBEDO = col * a / all * (1.0 - edge);
	EMISSION = (col * a * (1.0 - edge) * sky_light * (0.62 + 0.38 * n.y) + seen * edge) / all;
	ALPHA = all;
	ROUGHNESS = mix(0.08, 0.8, film);
	SPECULAR = 0.5;
}
