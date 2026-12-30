shader_type canvas_item;
// Two eyelids with lashes' shade along the edge. `open` 0 is shut, 1 is out of the way.

uniform float open : hint_range(0.0, 1.0) = 0.0;
uniform vec4 shut : source_color = vec4(0.043, 0.051, 0.063, 1.0);

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float bow = 1.0 - x * x;
	// The upper lid does nearly all of the way. Half open it sags at the outer corners.
	float reach = open * open * (3.0 - 2.0 * open);
	float top = mix(0.62, -0.75, reach) + (1.0 - bow) * 0.42 * open + x * 0.03 * (1.0 - open);
	float bottom = mix(0.62, 1.55, reach) - (1.0 - bow) * 0.30 * open;
	float soft = 0.05 + 0.22 * open;
	float seen = smoothstep(top, top + soft, UV.y) * (1.0 - smoothstep(bottom - soft * 0.7, bottom, UV.y));
	COLOR = vec4(shut.rgb, 1.0 - seen * smoothstep(0.0, 0.08, open));
}
