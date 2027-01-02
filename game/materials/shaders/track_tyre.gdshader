shader_type spatial;
render_mode ambient_light_disabled;
// Old tyres. A shade of 2 is white paint and 3 is red, put on with a broad brush some springs ago.
#include "outside_light.gdshaderinc"

varying float own;
varying vec3 at;
varying float seed;

void vertex() {
	own = INSTANCE_CUSTOM.x > 0.0 ? INSTANCE_CUSTOM.x : 1.0;
	at = VERTEX;
	seed = fract(MODEL_MATRIX[3].x * 7.31 + MODEL_MATRIX[3].z * 3.17) * 40.0;
}

void fragment() {
	float turn = atan(at.z, at.x);
	float n = wide_noise(vec2(turn * 9.0 + seed, at.y * 40.0)) * 0.6 + wide_noise(vec2(turn * 30.0 + seed, at.y * 90.0)) * 0.4;
	vec3 col = COLOR.rgb * COLOR.rgb * 2.0 * (own > 1.5 ? 1.0 : own) * (0.8 + 0.4 * n);
	if (own > 1.5) {
		vec3 paint = own > 2.5 ? vec3(0.235, 0.050, 0.034) : vec3(0.47, 0.455, 0.40);
		col = mix(col, paint * (0.75 + 0.35 * n), smoothstep(0.34, 0.50, UV.x * 0.62 + n * 0.42 - 0.12));
	}
	vec3 up = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// What has splashed up on it, most of it low down and on what faces the sky
	float dirt = smoothstep(0.35, 0.80, 0.55 * n + 0.45 * (1.0 - smoothstep(0.0, 0.16, at.y)) + 0.20 * up.y);
	col = mix(col, vec3(0.105, 0.078, 0.052), dirt * 0.8);
	ALBEDO = col;
	ROUGHNESS = 0.82;
	SPECULAR = 0.3;
	EMISSION = col * sky_light * (0.60 + 0.40 * up.y) * COLOR.a;
}
