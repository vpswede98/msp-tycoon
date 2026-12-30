shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, specular_schlick_ggx;
// A strip of soft plastic in a doorway. It hangs from its upper edge, and somebody who walks through bends it aside.
// Scratched by planks along the middle, and dust sits on it where hands never push.
#include "noise.gdshaderinc"

uniform vec3 plastic : source_color = vec3(0.80, 0.73, 0.55);
uniform float cloud = 0.55;        // how much of what is behind is gone
uniform float hangs_from = 2.2;
instance uniform float push = 0.0;    // metres at the lower edge, toward the hall when it is positive
instance uniform float middle = 1000.0; // where its own middle is, so that it knows its edges
instance uniform float aside = 0.0;   // and to the side

varying vec3 lpos;

void vertex() {
	lpos = VERTEX;
	float t = clamp((hangs_from - VERTEX.y) / hangs_from, 0.0, 1.0);
	float bent = pow(t, 1.45);
	VERTEX.z -= push * bent;
	VERTEX.x += aside * bent;
	VERTEX.y += (push * push + aside * aside) * 0.30 * t;
	NORMAL = normalize(NORMAL + vec3(0.0, -push * 0.6 * t * sign(NORMAL.z), 0.0));
}

void fragment() {
	float low = 1.0 - smoothstep(0.1, 2.0, lpos.y);
	float scratch = smoothstep(0.58, 0.80, fbm(vec2(lpos.x * 60.0 + lpos.y * 5.0, lpos.y * 9.0)));
	float grime = fbm(lpos.xy * vec2(9.0, 3.0));
	// The cut edges are what tells that it is a strip of something: they gather the light. Without them, and as brown as
	// what is behind, it was taken for bands of light in the air.
	float edge = smoothstep(0.1120, 0.1255, abs(lpos.x - middle)) * step(abs(lpos.x - middle), 1.0);
	float knocks = smoothstep(0.60, 0.78, fbm(vec2(lpos.x * 9.0, lpos.y * 70.0))) * smoothstep(0.35, 0.60, lpos.y) * (1.0 - smoothstep(1.05, 1.35, lpos.y));
	ALBEDO = mix(plastic * (0.80 + 0.3 * grime), vec3(0.93, 0.92, 0.84), max(edge * 0.8, knocks * 0.35));
	ALPHA = clamp(cloud * (0.55 + 0.55 * grime) + 0.22 * low * grime + 0.20 * scratch * low, 0.0, 0.93);
	ALPHA = clamp(ALPHA + 0.42 * edge + 0.14 * knocks, 0.0, 0.95);
	ROUGHNESS = 0.18 + 0.50 * grime;
	SPECULAR = 0.5;
	BACKLIGHT = plastic * 0.30;
	// Soft plastic hangs in shallow waves, and the lamp slides in them.
	float wave = cos(lpos.y * 7.0 + middle * 9.0) * 0.10 + cos(lpos.y * 17.0 + lpos.x * 8.0) * 0.05;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(0.0, wave, 0.0, 0.0)).xyz);
}
