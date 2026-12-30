shader_type spatial;
render_mode ambient_light_disabled;
// A lacquered car that has been driven on gravel. The sky and the sand are seen in it, more the flatter one looks
// along it, and what the road threw up dries on it from below.
#include "noise.gdshaderinc"
#include "outside_light.gdshaderinc"

uniform vec3 albedo : source_color = vec3(0.3, 0.4, 0.5);
uniform vec3 mud : source_color = vec3(0.50, 0.41, 0.29);
uniform float roughness = 0.35;
uniform float metallic = 0.0;
uniform float shine = 0.8;
uniform float dust = 0.15;
uniform float dirt = 0.7;

varying vec3 lpos;
varying vec3 wnrm;

void vertex() {
	lpos = VERTEX;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 p = lpos + vec3(20.0);
	float big = fbm3(p * 3.0);
	float mid = fbm3(p * 21.0);
	vec3 up_w = normalize(wnrm);
	// Splashed: thick at the sills, gone at the handles, and pulled backwards along the car.
	float splash = fbm3(p * vec3(26.0, 9.0, 34.0));
	float low = (1.0 - smoothstep(0.20, 0.72, lpos.y + (big - 0.5) * 0.35)) * dirt;
	low = clamp(low * (0.35 + 1.1 * splash), 0.0, 1.0);
	float lie = clamp(smoothstep(0.55, 0.95, up_w.y) * dust * (0.6 + 0.8 * mid), 0.0, 1.0);
	float dull = clamp(low + lie, 0.0, 1.0);
	vec3 col = mix(albedo * (0.96 + 0.08 * big), mud * (0.75 + 0.4 * mid), dull);
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 r = reflect(-v, up_w);
	float edge = 0.045 + 0.90 * pow(1.0 - clamp(dot(v, up_w), 0.0, 1.0), 5.0);
	vec3 seen = mix(sky_light * vec3(0.62, 0.50, 0.36), mix(haze, sky_light, smoothstep(0.1, 0.9, r.y)), smoothstep(-0.05, 0.06, r.y));
	seen *= edge * shine * (1.0 - dull);
	float h = haze_at(length(VERTEX));
	ALBEDO = col * (1.0 - h);
	// Less of the sky is seen from low down and from below.
	float open = (0.60 + 0.40 * up_w.y) * mix(0.72, 1.0, smoothstep(0.15, 0.7, lpos.y));
	EMISSION = (max(col, vec3(0.012)) * sky_light * open + seen) * (1.0 - h) + haze * h;
	METALLIC = metallic * (1.0 - dull);
	ROUGHNESS = clamp(mix(roughness, 0.95, dull), 0.08, 1.0);
	SPECULAR = 0.5;
}
