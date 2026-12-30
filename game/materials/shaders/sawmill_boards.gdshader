shader_type spatial;
// The inside of the saw house: rough boards nailed up on end, black between them, sawdust on every hair of them.
#include "noise.gdshaderinc"

uniform vec3 wood : source_color = vec3(0.47, 0.38, 0.26);
uniform vec3 grey : source_color = vec3(0.36, 0.33, 0.28);
uniform vec3 dust : source_color = vec3(0.78, 0.64, 0.42);

// Where something has stood against the wall for years: a place (z, y) on a wall across x, and half its size. No sun and no dust has got there.
uniform vec2 kept_at = vec2(0.0);
uniform vec2 kept_size = vec2(0.0);

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 p = abs(wnrm.x) > 0.5 ? vec2(wpos.z, wpos.y) : (abs(wnrm.y) > 0.5 ? wpos.xz : vec2(wpos.x, wpos.y));
	// Uneven boards: the joint wanders a little from an even 145 mm.
	float n = p.x / 0.145;
	float i = floor(n);
	float shift = (hash21(vec2(i, 5.0)) - 0.5) * 0.24;
	float next = (hash21(vec2(i + 1.0, 5.0)) - 0.5) * 0.24;
	float f = fract(n);
	float board = i;
	float edge;
	if (f < 0.12 + shift) {
		board = i - 1.0;
		edge = (0.12 + shift - f) * 0.145;
	} else {
		edge = min(f - 0.12 - shift, 1.12 + next - f) * 0.145;
	}
	float tint = hash21(vec2(board, 11.0));
	vec2 u = vec2(p.y + tint * 7.0, p.x + board * 0.31);
	// Whatever is finer than a few pixels is left out, or it swims, and the roof seen from the yard is all dots.
	float px = max(fwidth(p.x), fwidth(p.y));
	float streak = mix(fbm(vec2(u.x * 2.0, u.y * 95.0)), 0.47, smoothstep(0.0022, 0.0060, px));
	float ring_at = u.y * 46.0 + fbm(vec2(u.x * 0.8, u.y * 6.0)) * 8.0;
	float rings = 0.5 + 0.5 * sin(ring_at * 6.2831) * (1.0 - smoothstep(0.12, 0.35, fwidth(ring_at)));
	// The circular saw's own marks: shallow arcs across every board.
	float across = (f - 0.5) * 0.145;
	float arc_at = (u.x + 1.6 * across * across + tint) * 52.0;
	float arcs = 0.5 + 0.5 * sin(arc_at * 6.2831) * (1.0 - smoothstep(0.12, 0.35, fwidth(p.y) * 52.0));
	float close = 1.0 - smoothstep(1.0, 3.0, length(VERTEX));
	// An arm's length away one sees the fibres the saw has torn up, and the dark lines between them.
	float near = 1.0 - smoothstep(0.6, 2.2, length(VERTEX));
	float fibre = near > 0.0 ? mix(0.5, vnoise(vec2(u.x * 9.0 + tint * 31.0, u.y * 520.0)) * 0.6 + vnoise(vec2(u.x * 26.0, u.y * 1150.0)) * 0.4, near) : 0.5;
	vec3 col = mix(wood, grey, smoothstep(0.3, 0.9, tint + 0.3 * fbm(p * 1.5)));
	col *= 0.72 + 0.35 * streak + 0.16 * rings + 0.06 * arcs * close;
	col *= 0.62 + 0.76 * fibre;
	vec2 cell = floor(vec2(u.x / 0.46, 0.0));
	float knot = 1.0 - smoothstep(0.008, 0.017, length((vec2(fract(u.x / 0.46), edge / 0.145) - vec2(0.2 + 0.6 * hash21(cell + board), 0.25 + 0.25 * tint)) * vec2(0.40, 0.145)));
	col = mix(col, vec3(0.10, 0.07, 0.045), knot * step(0.45, hash21(cell + board * 2.0)));
	float gap = (1.0 - smoothstep(0.0016, 0.0042 + px, edge)) * 0.0040 / (0.0040 + 0.5 * px);
	float hair = streak * 0.6 + 0.4 * fbm(p * 160.0) * close + 0.2 * (1.0 - close) + 0.55 * (fibre - 0.5);
	float low = exp(-max(p.y + 0.40, 0.0) * 0.9);
	col = mix(col, dust, clamp((0.20 + 0.45 * low) * smoothstep(0.30, 0.75, hair + 0.15 * fbm(p * 4.0)), 0.0, 0.8));
	col = mix(col, vec3(0.018, 0.014, 0.010), gap);
	if (kept_size.x > 0.0 && wnrm.x > 0.5) {
		vec2 from_it = abs(p - kept_at + vec2(0.0, 0.02 * (p.x - kept_at.x))) - kept_size;
		float kept = 1.0 - smoothstep(-0.016, 0.012, max(from_it.x, from_it.y) + 0.010 * (fbm(p * 22.0) - 0.5));
		col = mix(col, col * vec3(1.75, 1.62, 1.38) + vec3(0.030, 0.020, 0.008) * (1.0 - gap), 0.85 * kept);
	}
	ALBEDO = col;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	NORMAL = bump(streak * 0.0006 + fibre * 0.0005 * near + arcs * 0.00025 * close - gap * 0.004 + (tint - 0.5) * 0.002, NORMAL, VERTEX, 1.0);
}
