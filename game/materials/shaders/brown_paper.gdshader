shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
// Brown paper off a roll, in front of a window. What light there is outside comes through it, less
// where two lengths lie over each other. The sun does the same through BACKLIGHT, with the
// shadows of what stands in the street. game/places/office_room.gd sets `through`.
#include "noise.gdshaderinc"

uniform vec3 paper : source_color = vec3(0.640, 0.480, 0.305);
uniform vec3 through = vec3(0.02, 0.03, 0.05);  // the light of the sky on the other side
uniform float sun_through = 0.45;
uniform float rolled_down_to = 100.0;           // nothing of it hangs above this, in metres over the floor

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// 1 between a and b, along the window.
float lap(float x, float a, float b) {
	return smoothstep(a - 0.006, a + 0.006, x) * (1.0 - smoothstep(b - 0.006, b + 0.006, x));
}

void fragment() {
	vec2 p = wpos.xy;
	if (p.y > rolled_down_to) {
		discard;
	}
	float away = 1.0 - smoothstep(1.5, 5.0, length(VERTEX));
	// Kraft paper has fine lines along the roll, and longer threads that go anywhere.
	float lines = vnoise(vec2(p.x * 520.0, p.y * 9.0));
	float pulp = fbm(vec2(p.x * 90.0, p.y * 34.0));
	float cloud = fbm(p * 5.0);
	vec3 col = paper * (0.90 + 0.12 * cloud + 0.10 * (lines - 0.5) * away + 0.10 * (pulp - 0.5));
	float twice = max(max(lap(p.x, -0.220, -0.130), lap(p.x, -0.880, -0.755)), lap(p.x, -1.505, -1.380));
	// Creases, from how it was folded under the arm on the way here.
	float fold = 1.0 - smoothstep(0.0, 0.004, abs(p.y - 1.46 - 0.016 * p.x));
	float fold_b = 1.0 - smoothstep(0.0, 0.004, abs(p.y - 1.93 + 0.021 * p.x));
	float crease = max(fold, fold_b * 0.7);
	float open = (0.72 + 0.45 * cloud + 0.18 * (pulp - 0.5)) * mix(1.0, 0.42, twice) * (1.0 + 0.25 * crease);
	ALBEDO = col;
	EMISSION = col * col * vec3(1.2, 1.15, 1.0) * through * open;
	BACKLIGHT = col * vec3(0.88, 1.0, 1.25) * sun_through * open;
	ROUGHNESS = 0.82;
	SPECULAR = 0.25;
	NORMAL = bump((pulp * 0.00016 + lines * 0.00004) * away - crease * 0.0009, NORMAL, VERTEX, 1.0);
}
