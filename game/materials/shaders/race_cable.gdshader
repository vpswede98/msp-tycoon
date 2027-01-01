shader_type spatial;
render_mode cull_back, shadows_disabled;
// A cable on the ground, six millimetres thick. Far away that is less than a dot on the screen, so it is drawn as thick as nearly one: whoever stands at one
// end of it can see where it goes.
uniform vec3 colour : source_color = vec3(0.03, 0.03, 0.032);
uniform vec3 dirt : source_color = vec3(0.20, 0.155, 0.11);
uniform float mud : hint_range(0.0, 1.0) = 0.2;
uniform float radius = 0.0055;
uniform float least = 0.72;
varying vec3 there;

void vertex() {
	there = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float dot_wide = 2.0 * distance(there, CAMERA_POSITION_WORLD) / max(abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y, 1.0);
	VERTEX += NORMAL * max(0.0, dot_wide * least - radius);
}

void fragment() {
	float patches = 0.5 + 0.5 * sin(there.x * 3.1 + sin(there.z * 2.3) * 1.7) * sin(there.z * 2.7 + there.x * 0.9);
	float worn = smoothstep(1.0 - mud, 1.35 - mud, patches);
	ALBEDO = mix(colour, dirt, worn);
	ROUGHNESS = mix(0.42, 0.95, worn);
	SPECULAR = 0.35;
}
