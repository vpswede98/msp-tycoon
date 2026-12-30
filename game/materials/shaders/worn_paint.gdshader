shader_type spatial;
render_mode ambient_light_disabled;
// Paint on iron that has stood out of doors for thirty years. It goes in chips, rust comes through where it went,
// and sawdust lies on everything that looks up. The colours are in the model's own measure, so chips stay put.
#include "noise.gdshaderinc"
#include "outside_light.gdshaderinc"

uniform vec3 albedo : source_color = vec3(0.25, 0.37, 0.45);
uniform vec3 rust : source_color = vec3(0.36, 0.19, 0.11);
uniform vec3 dust_colour : source_color = vec3(0.70, 0.56, 0.36);
uniform float roughness = 0.5;
uniform float metallic = 0.0;
uniform float wear = 0.4;   // how much of the paint is gone
uniform float dust = 0.5;
uniform float dirt = 0.4;   // how far up the mud has splashed

varying vec3 lpos;
varying vec3 wnrm;

void vertex() {
	lpos = VERTEX + vec3(20.0);
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float big = fbm3(lpos * 5.0);
	float mid = fbm3(lpos * 24.0 + 7.0);
	float fine = vnoise3(lpos * 170.0);
	float away = 1.0 - smoothstep(5.0, 14.0, length(VERTEX));
	float gone = big * 0.55 + mid * 0.45 + (fine - 0.5) * 0.10 * away;
	float edge = 0.74 - 0.26 * wear;
	float bare = smoothstep(edge, edge + 0.018, gone);
	float halo = smoothstep(edge - 0.07, edge, gone) * (1.0 - bare);
	// Faded where the sun gets at it, darker down where hands and oil have been.
	float up = wnrm.y;
	vec3 paint = albedo * (0.86 + 0.28 * big);
	paint = mix(paint, vec3(dot(paint, vec3(0.3, 0.5, 0.2))) * 1.25, 0.22 * smoothstep(0.2, 0.9, up));
	paint *= 1.0 - 0.10 * smoothstep(0.55, 0.75, mid);
	vec3 iron = rust * (0.55 + 0.9 * vnoise3(lpos * 60.0));
	vec3 col = mix(paint, mix(paint, rust, 0.45), halo);
	col = mix(col, iron, bare);
	float low = (1.0 - smoothstep(0.25, 1.0, lpos.y - 20.0 + (mid - 0.5) * 0.5)) * dirt;
	col = mix(col, dust_colour * 0.42, low * (0.5 + 0.5 * mid));
	float d = clamp(smoothstep(0.35, 0.95, up) * dust * (0.35 + 1.1 * fbm3(lpos * 11.0 + 4.0)), 0.0, 1.0);
	d *= 0.75 + 0.5 * fine;
	col = mix(col, dust_colour, clamp(d, 0.0, 0.92));
	float h = haze_at(length(VERTEX));
	ALBEDO = col * (1.0 - h);
	// Under the roof and in between the parts less of the sky is seen.
	EMISSION = max(col, vec3(0.025)) * sky_light * (0.62 + 0.38 * up) * (1.0 - h) + haze * h;
	METALLIC = metallic * (1.0 - bare) * (1.0 - d);
	ROUGHNESS = clamp(roughness + 0.35 * bare + 0.4 * d + 0.3 * low + (big - 0.5) * 0.25, 0.12, 1.0);
	SPECULAR = 0.4;
	NORMAL = bump((-bare * 0.0005 + fine * 0.0002 * (bare + d)) * away, NORMAL, VERTEX, 1.0);
}
