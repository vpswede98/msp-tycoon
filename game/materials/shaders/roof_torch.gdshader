shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
// A light so far away that it is only a point. It never gets smaller than a few dots of the screen. The mesh is a quad of 1 x 1.
uniform float level = 0.0;
uniform vec3 colour = vec3(1.0, 0.93, 0.78);
uniform float core = 0.10;        // metres
uniform float least = 2.1;        // dots, at a height of 1080

void vertex() {
	vec4 middle = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	float dots = VIEWPORT_SIZE.y / 1080.0;
	float dot_wide = 2.0 * -middle.z / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float wide = max(core, least * dots * dot_wide) * 14.0;
	middle.xy += VERTEX.xy * wide;
	POSITION = PROJECTION_MATRIX * middle;
}

void fragment() {
	vec2 p = (UV - 0.5) * 14.0;
	float r = length(p);
	// The lamp itself, the air round it, and what the eye makes of a light that points right at it.
	float shape = smoothstep(1.05, 0.45, r) * 22.0 + 1.5 * exp(-r * 0.85) + 0.40 * exp(-abs(p.y) * 3.0) * exp(-abs(p.x) * 0.50) + 0.22 * exp(-abs(p.x) * 3.0) * exp(-abs(p.y) * 0.62);
	ALBEDO = colour * level * shape * smoothstep(7.0, 4.0, r);
}
