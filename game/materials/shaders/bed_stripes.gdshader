shader_type spatial;
// A duvet cover washed two hundred times: a wide dusty stripe with a thin one on each side of it, woven
// in, so that every fold bends them. UV is metres of cloth.
#include "noise.gdshaderinc"

uniform vec3 ground : source_color = vec3(0.70, 0.69, 0.65);
uniform vec3 stripe : source_color = vec3(0.36, 0.43, 0.49);
uniform vec3 thin : source_color = vec3(0.52, 0.34, 0.27);
uniform float every = 0.125;

float band(float at, float middle, float wide) {
	float aa = max(fwidth(at), 0.0004);
	return smoothstep(middle - wide - aa, middle - wide + aa, at) * (1.0 - smoothstep(middle + wide - aa, middle + wide + aa, at));
}

void fragment() {
	float at = fract(UV.x / every) * every;
	float weave = vnoise(UV * 900.0);
	float washed = fbm(UV * 5.0);
	vec3 col = ground;
	col = mix(col, stripe, band(at, every * 0.5, 0.020) * (0.72 + 0.25 * washed));
	col = mix(col, thin, (band(at, every * 0.5 - 0.0285, 0.0016) + band(at, every * 0.5 + 0.0285, 0.0016)) * 0.75);
	col *= 0.93 + 0.10 * weave + 0.05 * washed;
	ALBEDO = col;
	ROUGHNESS = 0.95;
	SPECULAR = 0.25;
	// Small creases that are too fine for the mesh.
	float crease = 1.0 - abs(fbm(UV * vec2(11.0, 15.0) + 3.0) * 2.0 - 1.0);
	NORMAL = bump(crease * crease * 0.0030 + weave * 0.00006, NORMAL, VERTEX, 1.0);
}
