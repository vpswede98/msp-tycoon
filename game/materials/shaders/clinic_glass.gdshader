shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, specular_schlick_ggx;
// Clear glass that somebody wipes. A lamp shows in it as a soft spot and never as a white hole.
#include "noise.gdshaderinc"

uniform vec3 tint : source_color = vec3(0.70, 0.78, 0.77);
uniform float clear = 0.05;   // how much of the tint covers what is behind
uniform float shine = 0.12;  // how strongly a lamp shows in it
uniform float smears = 0.05;

varying vec3 lpos;

void vertex() {
	lpos = VERTEX;
}

void fragment() {
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float rim = pow(1.0 - facing, 4.0);
	float wiped = smoothstep(0.55, 0.85, fbm(vec2(lpos.x * 7.0 + lpos.z * 7.0 + lpos.y * 4.0, lpos.y * 11.0)));
	ALBEDO = tint;
	ALPHA = clamp(clear + rim * 0.22 + wiped * smears, 0.0, 1.0);
	ROUGHNESS = 0.16;
	SPECULAR = 0.25;
}

void light() {
	float straight = dot(normalize(NORMAL), normalize(VIEW + LIGHT));
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * shine * (smoothstep(0.9975, 0.9992, straight) * 0.10 + smoothstep(0.97, 0.999, straight) * 0.02);
}
