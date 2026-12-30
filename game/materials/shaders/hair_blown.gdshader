shader_type spatial;
// Hair in the wind from a drying hood. Otherwise as surface.gdshader.
#include "noise.gdshaderinc"

uniform vec3 albedo : source_color = vec3(0.7, 0.7, 0.65);
uniform float roughness = 0.5;
uniform float metallic = 0.0;
uniform float rough_var = 0.18;
uniform float speckle = 0.0;     // chipboard, cardboard fibres
uniform float grain_scale = 600.0; // moulded plastic texture
uniform float grain_depth = 0.0;
uniform float dust = 0.35;
uniform vec3 dust_colour : source_color = vec3(0.62, 0.60, 0.56);

// The head's own metres: where the hair begins, and how much it is blown about.
uniform float blown = 0.0;
uniform float roots = 0.06;

varying vec3 lpos;
varying vec3 wnrm;

void vertex() {
	lpos = VERTEX;
	// The tips move most. Warm air from above, never twice the same.
	float free = clamp((VERTEX.y - roots) / 0.16, 0.0, 1.0) + clamp(-VERTEX.z - 0.06, 0.0, 0.1) * 5.0;
	vec3 p = VERTEX * 9.0;
	vec3 wind = vec3(sin(TIME * 13.0 + p.x * 2.0 + p.z) + 0.6 * sin(TIME * 21.7 + p.z * 2.3),
			-1.3 + 0.8 * sin(TIME * 16.1 + p.x * 1.7), 0.7 * sin(TIME * 11.3 + p.x) + 0.5 * sin(TIME * 24.1 + p.y * 2.0));
	VERTEX += wind * 0.0085 * free * blown;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float n = fbm3(lpos * 14.0);
	float fine = vnoise3(lpos * grain_scale);
	float up = smoothstep(0.55, 0.98, wnrm.y);
	float d = clamp(up * dust * (0.45 + 0.9 * fbm3(lpos * 6.0 + 4.0)), 0.0, 1.0);
	vec3 col = albedo * (0.94 + 0.12 * n);
	col *= 1.0 - speckle * (0.5 - vnoise3(lpos * 900.0)) * 0.8 - speckle * (0.5 - vnoise3(lpos * 260.0)) * 0.5;
	col = mix(col, dust_colour, d * 0.55);
	ALBEDO = col;
	METALLIC = metallic * (1.0 - d * 0.7);
	ROUGHNESS = clamp(roughness + (n - 0.5) * rough_var * 2.0 + d * 0.35, 0.08, 1.0);
	if (grain_depth > 0.0) {
		NORMAL = bump(fine * grain_depth, NORMAL, VERTEX, 1.0);
	}
}
