shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
// Dust on top of a box, thicker toward the back. `heel` is a shoe that came down on it, and
// `fingers` is where somebody lifted it once. UV 0..1 over the top, `size` in metres.
#include "noise.gdshaderinc"

uniform vec3 colour : source_color = vec3(0.56, 0.54, 0.49);
uniform vec2 size = vec2(0.15, 0.10);
uniform float amount = 0.5;
uniform float heel = 0.0;
uniform float fingers = 0.0;
uniform float seed = 1.0;

void fragment() {
	vec2 p = (UV - 0.5) * size;
	float n = fbm(p * 60.0 + seed * 7.3) * 0.6 + fbm(p * 240.0 + seed) * 0.4;
	float a = amount * (0.35 + 0.9 * n) * mix(1.0, 0.7, UV.y);
	float bare = 0.0;
	if (heel > 0.0) {
		// The edge of a heel: a horseshoe, 58 mm across, pressed in from one side.
		vec2 q = mat2(vec2(0.85, 0.53), vec2(-0.53, 0.85)) * (p - vec2(0.018, 0.004));
		float d = q.y > 0.0 ? abs(q.x) - 0.029 : length(q) - 0.029;
		float ends = 1.0 - smoothstep(0.016, 0.022, q.y);
		float sole = (1.0 - smoothstep(-0.003, 0.001, d)) * ends;
		float tread = step(0.35, fract(q.y / 0.0065));
		bare = sole * mix(0.45, 1.0, tread) * smoothstep(0.15, 0.45, n + 0.12);
	}
	if (fingers > 0.0) {
		for (int i = 0; i < 4; i++) {
			vec2 at = vec2(-size.x * 0.5 + 0.012, -0.030 + float(i) * 0.019 + 0.004 * hash21(vec2(float(i), seed)));
			vec2 q = (p - at) * vec2(0.62, 1.0);
			bare = max(bare, 1.0 - smoothstep(0.0045, 0.0075, length(q)));
		}
	}
	ALBEDO = colour * (0.85 + 0.3 * n);
	ALPHA = clamp(a * (1.0 - bare * 0.85), 0.0, 0.9);
	ROUGHNESS = 1.0;
	SPECULAR = 0.05;
}
