shader_type spatial;
render_mode unshaded, cull_disabled;
// What is behind a lit pane across the garden. `lamp` is the switch over there.
#include "outside_light.gdshaderinc"

uniform float lamp = 2.2;

void fragment() {
	float h = haze_at(length(VERTEX)) * 0.6;
	ALBEDO = COLOR.rgb * COLOR.rgb * 2.0 * lamp * (1.0 - h) + haze * h + vec3(0.004) * sky_light;
}
