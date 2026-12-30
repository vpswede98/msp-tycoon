shader_type spatial;
render_mode cull_back;
// Fan-fold printer paper: pale green bars, holes along both edges, and lines of print too small to read from
// where one stands. UV is 0 to 1 across the paper and one for each page along it, as tools/blender/make_log_paper.py
// lays it. What stands on the pages can be read on the LogSheet.
#include "noise.gdshaderinc"

uniform vec3 sheet : source_color = vec3(0.945, 0.930, 0.880);
uniform vec3 bar : source_color = vec3(0.820, 0.868, 0.770);
uniform vec3 ink : source_color = vec3(0.270, 0.265, 0.300);
const float ROWS = 13.0;
const float HEAD = 0.150;
const float FOOT = 0.030;

float hash_of(vec2 p) {
	return fract(sin(dot(p, vec2(41.31, 289.17))) * 43758.5453);
}

void fragment() {
	float page = floor(UV.y);
	vec2 at = vec2(UV.x, fract(UV.y));
	vec2 far = max(fwidth(vec2(UV.x, UV.y)), vec2(1e-5));
	vec3 col = sheet * (0.97 + 0.05 * vnoise(UV * vec2(60.0, 70.0)));
	float body = step(HEAD, at.y) * step(at.y, 1.0 - FOOT);
	float row = (at.y - HEAD) / (1.0 - HEAD - FOOT) * ROWS;
	float inside = smoothstep(0.045, 0.045 + far.x, at.x) * (1.0 - smoothstep(0.955 - far.x, 0.955, at.x));
	float striped = body * inside * step(mod(floor(row), 2.0), 0.5);
	col = mix(col, bar, striped);
	// The print: a row of columns, with gaps where a word ends.
	float column = floor(at.x * 92.0);
	float letter = step(0.30, hash_of(vec2(column, floor(row) + page * 31.0)));
	float gap = step(0.5, abs(at.x - 0.245) / 0.012) * step(0.5, abs(at.x - 0.425) / 0.014) * step(0.5, abs(at.x - 0.595) / 0.012) * step(0.5, abs(at.x - 0.735) / 0.020);
	float line = smoothstep(0.30, 0.36, fract(row)) * (1.0 - smoothstep(0.66, 0.72, fract(row)));
	float words = body * line * letter * gap * step(0.075, at.x) * step(at.x, 0.915);
	float title = step(0.040, at.y) * step(at.y, 0.062) * step(0.075, at.x) * step(at.x, 0.520) * step(0.22, hash_of(vec2(column, 7.0)));
	// Close to, it is letters. From further off it is only grey.
	float sharp = 1.0 - smoothstep(0.25, 1.1, far.x * 92.0);
	float grey = body * line * 0.42 * step(0.075, at.x) * step(at.x, 0.880);
	col = mix(col, ink, 0.78 * mix(grey, max(words, title), sharp));
	// The holes the printer pulls it by, and the cuts between two pages.
	vec2 hole = vec2((min(at.x, 1.0 - at.x) - 0.022) * 0.240, (fract(at.y * 18.0) - 0.5) * 0.2794 / 18.0);
	float holes = 1.0 - smoothstep(0.0019, 0.0019 + far.x * 0.24, length(hole));
	col = mix(col, vec3(0.075, 0.070, 0.066), holes);
	float cut = 1.0 - smoothstep(0.0, 0.0022 + far.y, min(at.y, 1.0 - at.y));
	col *= 1.0 - 0.30 * cut;
	ALBEDO = col;
	ROUGHNESS = 0.86;
	SPECULAR = 0.25;
}
