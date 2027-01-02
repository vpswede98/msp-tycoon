shader_type spatial;
render_mode cull_disabled;
// A bed sheet with a projector behind it. `picture` is what the computer shows, as one reads it from the ramp; from behind it is
// the other way round. `lit` is the projector's lamp, 0 while it is off. The middle is brighter: there the lamp shines through.
#include "noise.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap, hint_default_black;
instance uniform float lit : hint_range(0.0, 2.0) = 0.0;
uniform vec3 cloth : source_color = vec3(0.84, 0.83, 0.79);
uniform vec4 field = vec4(0.09, 0.13, 0.91, 0.90);   // the picture on the sheet: left, top, right, bottom

varying vec3 lpos;

void vertex() {
	lpos = VERTEX;
}

void fragment() {
	vec2 at = UV;
	float fold = smoothstep(0.012, 0.0, abs(fract(at.x * 4.0 + 0.5) - 0.5)) + smoothstep(0.016, 0.0, abs(fract(at.y * 3.0 + 0.5) - 0.5));
	float n = fbm3(lpos * 5.0);
	ALBEDO = cloth * (0.90 + 0.12 * n) * (1.0 - 0.07 * min(fold, 1.0));
	// The projector stands a little crooked, as they do.
	vec2 q = (at - field.xy) / (field.zw - field.xy);
	q.x += (q.y - 0.5) * 0.030 * (q.x - 0.5);
	float inside = step(0.0, q.x) * step(q.x, 1.0) * step(0.0, q.y) * step(q.y, 1.0);
	vec3 seen = texture(picture, clamp(q, vec2(0.001), vec2(0.999))).rgb + 0.012;
	float hot = 0.72 + 0.55 * exp(-dot(q - 0.5, q - 0.5) * 5.0);
	EMISSION = seen * inside * hot * lit * (1.0 - 0.10 * min(fold, 1.0));
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
