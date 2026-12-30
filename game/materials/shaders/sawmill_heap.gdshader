shader_type spatial;
render_mode specular_disabled, cull_disabled;
// Sawdust where there is so much of it that it is a thing: coarse, and paler where it is new.
#include "noise.gdshaderinc"

uniform vec3 pale : source_color = vec3(0.82, 0.73, 0.57);
uniform vec3 deep : source_color = vec3(0.56, 0.46, 0.32);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float close = 1.0 - smoothstep(0.8, 3.0, length(VERTEX));
	vec3 p = wpos;
	float big = fbm3(p * 9.0);
	float lump = fbm3(p * 55.0);
	float grain = mix(0.5, vnoise3(p * vec3(520.0, 700.0, 340.0)), close);
	float chip = mix(0.0, smoothstep(0.72, 0.86, vnoise3(p * vec3(150.0, 260.0, 110.0) + 7.0)), close);
	ALBEDO = mix(deep, pale, clamp(0.25 + 0.45 * lump + 0.40 * grain + 0.3 * (big - 0.5) + 0.35 * chip, 0.0, 1.0));
	ROUGHNESS = 1.0;
	NORMAL = bump((fbm3(p * 26.0) * 0.016 + lump * 0.0060) + grain * 0.0016 * close + chip * 0.0012, NORMAL, VERTEX, 1.0);
}
