shader_type spatial;
// Wood with the grain running along UV.x (metres). Staves give a laminated worktop,
// knots give construction timber.
#include "noise.gdshaderinc"

uniform vec3 base : source_color = vec3(0.82, 0.69, 0.48);
uniform vec3 grain : source_color = vec3(0.55, 0.40, 0.24);
uniform float roughness = 0.6;
uniform float stave_width = 0.0; // 0.04 for a laminated worktop, 0 for plain boards
uniform float knots = 0.0;       // 0 to 1
uniform float varnish = 0.0;     // lowers roughness in streaks, like worn lacquer

void fragment() {
	vec2 uv = UV;
	float tint = 0.0;
	float seam = 0.0;
	float groove = 0.0; // how much of the joint is still seen as a dent
	if (stave_width > 0.0) {
		float stave = floor(uv.y / stave_width);
		float shift = hash21(vec2(stave, 3.0)) * 4.0;
		float piece = floor((uv.x + shift) / 0.42);
		tint = hash21(vec2(stave, piece)) - 0.5;
		float across = fract(uv.y / stave_width) * stave_width;
		float along = fract((uv.x + shift) / 0.42) * 0.42;
		// From further off a joint is thinner than a pixel. Then it is drawn one pixel wide and
		// that much fainter, or it breaks up into dots.
		vec2 pixel = max(fwidth(UV), vec2(0.0001));
		vec2 wide = max(vec2(0.0012), pixel.yx * 1.2);
		seam = max((1.0 - smoothstep(0.0, wide.x, min(across, stave_width - across))) * (0.0012 / wide.x),
				(1.0 - smoothstep(0.0, wide.y, min(along, 0.42 - along))) * (0.0012 / wide.y));
		groove = seam * (1.0 - smoothstep(0.0006, 0.0014, max(pixel.x, pixel.y)));
		uv.x += shift + piece * 1.7;
		uv.y += stave * 0.31;
	}
	float knot = 0.0;
	if (knots > 0.0) {
		vec2 cell = floor(vec2(uv.x / 0.38, uv.y / 0.10));
		vec2 centre = (cell + vec2(hash21(cell), hash21(cell + 7.0))) * vec2(0.38, 0.10);
		float present = step(1.0 - knots * 0.35, hash21(cell + 19.0));
		float d = length((uv - centre) * vec2(0.55, 1.0));
		knot = present * (1.0 - smoothstep(0.004, 0.012, d));
		uv.y += present * 0.006 * exp(-d * 60.0) * sign(uv.y - centre.y); // grain bends round the knot
	}
	float streak = fbm(vec2(uv.x * 2.2, uv.y * 110.0));
	float rings = 0.5 + 0.5 * sin((uv.y * 55.0 + fbm(vec2(uv.x * 0.9, uv.y * 7.0)) * 9.0) * 6.2831);
	float g = clamp(streak * 0.55 + rings * 0.30, 0.0, 1.0);
	vec3 col = mix(base, grain, g * 0.55);
	col *= 1.0 + tint * 0.22;
	col = mix(col, grain * 0.45, knot);
	col = mix(col, col * 0.72, seam * 0.6);
	ALBEDO = col;
	float wearv = fbm(UV * vec2(3.0, 9.0));
	ROUGHNESS = clamp(roughness - varnish * smoothstep(0.35, 0.7, wearv) * 0.3 + (streak - 0.5) * 0.15, 0.15, 1.0);
	NORMAL = bump(g * 0.00035 - groove * 0.0003, NORMAL, VERTEX, 1.0);
}
