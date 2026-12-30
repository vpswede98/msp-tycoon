shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
// Where the summer tyres stood every winter: a dark ring for each year they were stacked a
// little to one side of the last time, clean paint in the middle, and the dust that
// gathered round them. Lies on the floor as a flat square. UV 0 to 1.
#include "noise.gdshaderinc"

uniform float size = 1.0;                 // metres along one side
uniform vec3 rubber : source_color = vec3(0.075, 0.07, 0.065);
uniform vec3 dust : source_color = vec3(0.30, 0.275, 0.235);
uniform vec3 clean : source_color = vec3(0.50, 0.515, 0.48);
uniform vec3 rust : source_color = vec3(0.42, 0.21, 0.10);
uniform vec2 year_1 = vec2(0.0, 0.0);     // the last one, and the darkest
uniform vec2 year_2 = vec2(0.058, 0.031);
uniform vec2 year_3 = vec2(-0.028, 0.066);
uniform vec2 year_4 = vec2(0.090, -0.034);

// The sidewall touches the floor in a band. It never presses evenly all the way round.
float ring(vec2 p, float width, float seed) {
	float r = length(p);
	float a = atan(p.y, p.x);
	float uneven = 0.12 + 1.05 * smoothstep(0.30, 0.68, fbm(vec2(cos(a), sin(a)) * 2.1 + seed));
	float grain = 0.55 + 0.6 * fbm(p * 38.0 + seed);
	float edge = r + (fbm(p * 24.0 + seed * 3.0) - 0.5) * 0.022;
	float band = smoothstep(0.262 - width, 0.262 - width * 0.35, edge) * (1.0 - smoothstep(0.262 + width * 0.3, 0.262 + width, edge));
	return clamp(band * uneven * grain * 1.35, 0.0, 1.0);
}

void fragment() {
	vec2 p = (UV - 0.5) * size;
	float marks = ring(p - year_1, 0.026, 1.0) * 0.86;
	marks = max(marks, ring(p - year_2, 0.021, 7.0) * 0.78);
	marks = max(marks, ring(p - year_3, 0.019, 13.0) * 0.66);
	marks = max(marks, ring(p - year_4, 0.017, 21.0) * 0.52);

	float r = length(p - year_1);
	float a = atan(p.y - year_1.y, p.x - year_1.x);
	float mid = fbm(p * 7.0 + 5.0);
	float inside = (1.0 - smoothstep(0.225, 0.262, r + (mid - 0.5) * 0.03)) * 0.62;
	// Dust and grit swept up against the rubber, most of it on the side of the wall.
	float side = 0.45 + 0.55 * smoothstep(-0.4, 0.9, -cos(a));
	float gather = smoothstep(0.285, 0.312, r) * (1.0 - smoothstep(0.325, 0.43, r + (mid - 0.5) * 0.12)) * side * (0.35 + 0.65 * mid);
	// Water ran off the rims the first autumn.
	float drip = (1.0 - smoothstep(0.008, 0.030, length((p - year_1 - vec2(0.086, 0.118)) * vec2(1.0, 0.7)) + (mid - 0.5) * 0.03)) * 0.55;
	drip = max(drip, (1.0 - smoothstep(0.004, 0.016, length(p - year_1 - vec2(0.061, 0.150)) + (mid - 0.5) * 0.02)) * 0.4);

	vec3 col = clean;
	float alpha = inside;
	col = mix(col, dust, gather / max(gather + alpha, 0.001));
	alpha = max(alpha, gather * 0.85);
	col = mix(col, rust, drip);
	alpha = max(alpha, drip);
	col = mix(col, rubber, marks);
	alpha = max(alpha, marks);
	ALBEDO = col;
	ROUGHNESS = mix(0.9, 0.7, marks);
	SPECULAR = 0.3;
	ALPHA = alpha * (1.0 - smoothstep(0.42, 0.49, max(abs(UV.x - 0.5), abs(UV.y - 0.5))));
}
