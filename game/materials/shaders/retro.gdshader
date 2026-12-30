shader_type spatial;
// A reflector or a number plate: dull until a lamp beside the eye shines on it, and then it
// sends the light straight back.
uniform vec3 albedo : source_color = vec3(0.6, 0.1, 0.1);
uniform float roughness : hint_range(0.0, 1.0) = 0.3;
uniform float back = 8.0;       // how much brighter than paint, seen from beside the lamp
uniform float narrow = 60.0;    // how close to the lamp the eye has to be

void fragment() {
	ALBEDO = albedo;
	ROUGHNESS = roughness;
	METALLIC = 0.0;
}

void light() {
	float lit = max(dot(NORMAL, LIGHT), 0.0);
	float home = pow(max(dot(LIGHT, VIEW), 0.0), narrow) * smoothstep(0.0, 0.35, lit);
	DIFFUSE_LIGHT += (lit + home * back) * ATTENUATION * LIGHT_COLOR / PI;
}
