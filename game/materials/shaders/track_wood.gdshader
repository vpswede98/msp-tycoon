shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
// Trees, stones and straws at the race track. Each stands there in hundreds: its shade is in INSTANCE_CUSTOM, how much the wind moves it in UV.x.
#include "outside_light.gdshaderinc"

uniform vec3 from_below = vec3(0.10, 0.08, 0.06);   // what the ground gives back
uniform float wind = 0.35;
uniform float through = 0.0;                          // how much of a low sun comes through needles and straws

varying float own;

void vertex() {
	vec3 stands = MODEL_MATRIX[3].xyz;
	own = INSTANCE_CUSTOM.x > 0.0 ? INSTANCE_CUSTOM.x : 1.0;
	float high = max(VERTEX.y, 0.0);
	float gust = sin(TIME * 0.9 + stands.x * 0.13 + stands.z * 0.09) * 0.6 + sin(TIME * 2.3 + stands.x * 0.7 + high * 0.4) * 0.4;
	vec3 sway = vec3(1.0, 0.0, 0.35) * gust * wind * (0.0011 * high * high + UV.x * 0.028);
	VERTEX += (inverse(MODEL_MATRIX) * vec4(sway, 0.0)).xyz;
}

void fragment() {
	vec3 col = COLOR.rgb * COLOR.rgb * 2.0 * own;
	// The normals are those of a round tree, and count from both sides.
	vec3 up = normalize((INV_VIEW_MATRIX * vec4(FRONT_FACING ? NORMAL : -NORMAL, 0.0)).xyz);
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ALBEDO = col * mix(0.55, 1.0, COLOR.a);
	ROUGHNESS = 1.0;
	BACKLIGHT = col * through * COLOR.a;
	EMISSION = col * COLOR.a * mix(from_below, sky_light, 0.5 + 0.5 * up.y);
}
