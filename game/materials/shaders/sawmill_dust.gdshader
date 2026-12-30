shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_disabled;
// Fine sawdust, drawn as a last thin layer over everything in the sawmill's rooms that looks up. It lies
// on what is flat, hangs on a little at the edges, and is gone where hands go.
#include "noise.gdshaderinc"

uniform vec3 pale : source_color = vec3(0.80, 0.72, 0.57);
uniform vec3 deep : source_color = vec3(0.62, 0.53, 0.38);
uniform float amount = 0.8;
uniform vec4 hands[16];         // where hands go: middle and how far
uniform float hands_clean[16];
uniform int hand_count = 0;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float up = smoothstep(0.42, 0.93, clamp(wnrm.y, -1.0, 1.0));
	// A breath of it on what stands upright, low down and in the grain of things.
	float on_side = 0.10 * (1.0 - up) * step(-0.3, wnrm.y);
	if (up + on_side < 0.02) {
		discard;
	}
	vec2 p = wpos.xz + wpos.y * vec2(0.37, 0.21);
	float away = length(VERTEX);
	float big = fbm(p * 5.0);
	float mid = fbm(p * 26.0 + 4.0);
	// The grains themselves are only seen from close by.
	float close = 1.0 - smoothstep(0.5, 1.7, away);
	float grain = mix(0.5, vnoise(p * vec2(900.0, 620.0)) * 0.6 + vnoise(p.yx * vec2(1500.0, 410.0) + 9.0) * 0.4, close);
	float lies = up * amount * (0.52 + 0.75 * big) + on_side * amount * (0.4 + mid);

	float bare = 0.0;
	for (int i = 0; i < hand_count; i++) {
		vec3 d = wpos - hands[i].xyz;
		float r = length(d * vec3(1.0, 0.8, 1.0)) / hands[i].w;
		// The edge of it is smeared, not drawn with a compass.
		r += (big - 0.5) * 0.55 + (mid - 0.5) * 0.30;
		bare = max(bare, (1.0 - smoothstep(0.62, 1.05, r)) * hands_clean[i]);
	}
	// In a wiped place some is left in lines, the way a hand went.
	float line = smoothstep(0.60, 0.85, fbm(vec2(p.x * 9.0 + p.y * 5.0, p.y * 70.0 - p.x * 30.0)));
	lies *= 1.0 - bare * (1.0 - 0.22 * line);

	float cover = smoothstep(0.10, 0.80, lies + (grain - 0.5) * 0.42 + (mid - 0.5) * 0.25);
	ALBEDO = mix(deep, pale, clamp(0.35 + 0.5 * grain + 0.35 * (big - 0.5), 0.0, 1.0));
	ALPHA = clamp(cover * 0.93, 0.0, 0.93) * step(0.001, lies);
	ROUGHNESS = 1.0;
}
