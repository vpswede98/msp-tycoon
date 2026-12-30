shader_type spatial;
// Mineral-fibre tiles in a white metal grid, 60 by 60 cm. The grid lies on whole multiples of 0.6 in world space, so the
// lamps and the hole of tools/godot/build_auction.gd fit into it. Some tiles have been up and down more often than others.
#include "noise.gdshaderinc"

uniform vec3 paint : source_color = vec3(0.735, 0.725, 0.675);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float away = length(VERTEX);
	vec2 tile = floor(p / 0.6);
	vec2 f = fract(p / 0.6) * 0.6;
	vec2 to_edge = min(f, 0.6 - f);
	float edge = min(to_edge.x, to_edge.y);
	float px = max(length(dFdx(p)), length(dFdy(p)));
	float bar = 1.0 - smoothstep(0.0115, 0.0125 + px, edge);
	float gap = smoothstep(0.0115 - px, 0.0125, edge) * (1.0 - smoothstep(0.0150, 0.0165 + px, edge));
	float own = hash21(tile + 3.0);
	float big = fbm(p * 1.2);
	vec3 col = paint * (0.93 + 0.05 * big + 0.12 * (own - 0.5));
	// Two came out of a newer box, whiter and with nothing on them.
	float newer = float((tile.x == 3.0 && tile.y == -1.0) || (tile.x == -4.0 && tile.y == 0.0));
	col = mix(col, vec3(0.80, 0.80, 0.775), newer * 0.8);
	// Worm holes and pin holes, pressed in no order.
	float fine = 1.0 - smoothstep(0.0012, 0.0050, px);
	float worms = smoothstep(0.66, 0.74, vnoise(vec2(p.x * 85.0 + own * 40.0, p.y * 210.0)) * 0.6 + vnoise(p * 150.0 + own * 9.0) * 0.4);
	col = mix(col, vec3(0.30, 0.29, 0.26), worms * fine * 0.55 * (1.0 - bar));
	col *= mix(0.965, 1.0, fine);
	// Fingers, where somebody has pushed it up to pull a cable.
	float often = step(0.80, own);
	float hands = often * smoothstep(0.055, 0.0, abs(edge - 0.05)) * smoothstep(0.50, 0.72, fbm(p * 14.0));
	col = mix(col, vec3(0.42, 0.38, 0.31), hands * 0.40);
	// One was never put back straight: it lies on the bar at one end, and the dark above shows along the other.
	float crooked = float(tile.x == 1.0 && tile.y == -2.0);
	float open_side = crooked * (1.0 - bar) * (1.0 - smoothstep(0.0, 0.004 + px, f.x - 0.014 - 0.085 * f.y));
	col *= 1.0 - crooked * 0.10 * smoothstep(0.6, 0.0, f.x);
	// The pipe over the sink dripped in 2004.
	float stain = length(p - vec2(-3.02, 2.74)) + (fbm(p * 5.0) - 0.5) * 0.30;
	col = mix(col, vec3(0.50, 0.39, 0.22), (1.0 - smoothstep(0.20, 0.25, stain)) * 0.25 + (1.0 - smoothstep(0.0, 0.022, abs(stain - 0.225))) * 0.42);
	col = mix(col, vec3(0.74, 0.735, 0.70), bar);
	col = mix(col, vec3(0.16, 0.155, 0.14), gap * 0.75);
	col = mix(col, vec3(0.022, 0.021, 0.019), open_side);
	ALBEDO = col;
	ROUGHNESS = mix(0.96, 0.5, bar);
	SPECULAR = 0.2;
	NORMAL = bump(bar * 0.004 - worms * fine * 0.0012, NORMAL, VERTEX, 1.0);
}
