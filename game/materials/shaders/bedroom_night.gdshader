shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
// What is outside the bedroom in the middle of a night in May this far north: the sky is never black.
// The spruces behind the neighbours and one roof stand against it. Not a lamp is lit.
#include "noise.gdshaderinc"

uniform vec3 high_up : source_color = vec3(0.055, 0.095, 0.180);
uniform vec3 low_down : source_color = vec3(0.150, 0.215, 0.300);
uniform float strength = 0.60;

float spruces(float x) {
	float top = 0.0;
	for (int i = 0; i < 2; i++) {
		float wide = i == 0 ? 0.30 : 0.47;
		float n = floor(x / wide);
		for (float k = -1.0; k <= 1.0; k += 1.0) {
			float who = n + k;
			float middle = (who + 0.5 + (hash21(vec2(who, float(i))) - 0.5) * 0.8) * wide;
			float tall = 0.55 + 0.62 * hash21(vec2(who, 5.0 + float(i)));
			float off = abs(x - middle) / (wide * (0.42 + 0.3 * hash21(vec2(who, 9.0))));
			// Branches: the edge goes in and out on the way up.
			top = max(top, tall * (1.0 - off) + 0.035 * abs(fract(off * 5.0) - 0.5));
		}
	}
	return top;
}

void fragment() {
	vec2 p = vec2(UV.x * 9.0, (1.0 - UV.y) * 4.5);
	float up = clamp((p.y - 1.4) / 3.0, 0.0, 1.0);
	vec3 sky = mix(low_down, high_up, sqrt(up));
	sky *= 0.86 + 0.30 * fbm(p * vec2(0.6, 1.9));
	float aa = 0.012;
	float trees = 1.0 - smoothstep(-aa, aa, p.y - 1.42 - spruces(p.x) * 0.85);
	float slope = 1.92 - abs(p.x - 5.35) * 0.42;
	float roof = (1.0 - smoothstep(-aa, aa, p.y - slope)) * step(3.6, p.x) * step(p.x, 7.1);
	float chimney = step(5.75, p.x) * step(p.x, 5.98) * (1.0 - smoothstep(-aa, aa, p.y - 2.12));
	vec3 col = mix(sky, sky * vec3(0.16, 0.18, 0.20), trees);
	col = mix(col, vec3(0.010, 0.013, 0.018), max(roof, chimney));
	ALBEDO = col * strength;
}
