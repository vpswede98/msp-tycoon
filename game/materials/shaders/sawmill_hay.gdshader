shader_type spatial;
render_mode specular_disabled;
// Hay that has lain for years: stalks across each other in every direction, pale on top of dark. From a distance it goes
// together into tufts, so it does not shimmer.
#include "noise.gdshaderinc"

uniform vec3 pale : source_color = vec3(0.70, 0.62, 0.40);
uniform vec3 straw : source_color = vec3(0.55, 0.46, 0.26);
uniform vec3 deep : source_color = vec3(0.17, 0.13, 0.07);

varying vec3 lpos;
varying vec3 lnrm;

void vertex() {
	lpos = VERTEX;
	lnrm = NORMAL;
}

// One layer of stalks. In every patch they lie another way. x: how high this stalk lies, y: which it is.
vec2 stalks(vec2 p, float wide, float seed) {
	vec2 patch_at = p * 6.0 + vec2(vnoise(p * 9.0 + seed), vnoise(p * 9.0 + seed + 31.0)) * 1.4;
	float turn = hash21(floor(patch_at) + seed) * 6.2832;
	vec2 q = vec2(cos(turn) * p.x + sin(turn) * p.y, cos(turn) * p.y - sin(turn) * p.x);
	q.y += (vnoise(q * vec2(14.0, 3.0) + seed) - 0.5) * 0.030;
	float row = q.y / wide;
	float which = hash21(vec2(floor(row), floor(q.x * 7.0 + hash21(vec2(floor(row), seed)) * 7.0)) + seed);
	float across = abs(fract(row) - 0.5) * 2.0;
	return vec2((1.0 - across * across) * step(0.38, which), which);
}

void fragment() {
	vec3 n = abs(normalize(lnrm));
	vec2 p = n.y > max(n.x, n.z) ? lpos.xz : (n.x > n.z ? lpos.zy : lpos.xy);
	float far = smoothstep(1.6, 5.5, length(VERTEX));
	vec2 a = stalks(p, 0.0042, 3.0);
	vec2 b = stalks(p + 0.37, 0.0055, 17.0);
	vec2 c = stalks(p * 1.07 + 1.9, 0.0075, 41.0);
	float high = max(a.x * 0.45, max(b.x * (0.55 + 0.25 * b.y), c.x * (0.70 + 0.30 * c.y)));
	float which = c.x > 0.05 ? c.y : (b.x > 0.05 ? b.y : a.y);
	float tuft = fbm3(lpos * 5.5);
	float small = fbm3(lpos * 26.0);
	float shown = mix(high, 0.42 + 0.5 * (small - 0.5), far);
	vec3 col = mix(deep, mix(straw, pale, mix(which, 0.45, far)), smoothstep(0.02, 0.75, shown));
	col *= 0.62 + 0.75 * tuft;
	ALBEDO = col;
	ROUGHNESS = 1.0;
	NORMAL = bump(high * 0.0022 * (1.0 - far) + small * 0.012 + tuft * 0.020, NORMAL, VERTEX, 1.0);
}
