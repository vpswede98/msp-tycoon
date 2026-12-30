shader_type spatial;
// Woven wallpaper, painted twice. Ten years of sun and smoke-free air have still changed it: where something hung it
// is paler, with the plugs left in. World space: the numbers are those of tools/godot/build_auction.gd.
#include "noise.gdshaderinc"

uniform vec3 paint : source_color = vec3(0.700, 0.692, 0.632);
uniform vec3 mark : source_color = vec3(0.33, 0.31, 0.27);
uniform float bare = 0.0;    // the little room: plaster, painted once

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	bool along_z = abs(wnrm.x) > 0.5;
	vec2 p = along_z ? wpos.zy : (abs(wnrm.y) > 0.5 ? wpos.xz : wpos.xy);
	vec2 t = p / 0.0052;
	float close = 1.0 - smoothstep(0.12, 0.34, max(length(dFdx(t)), length(dFdy(t))));
	vec2 cell = floor(t);
	vec2 f = fract(t) - 0.5;
	float thread = mix(1.0 - 4.0 * f.x * f.x, 1.0 - 4.0 * f.y * f.y, mod(cell.x + cell.y, 2.0)) * (0.7 + 0.6 * hash21(cell));
	float big = fbm(p * 0.9);
	float mid = fbm(p * 6.0);
	vec3 col = paint * (0.93 + 0.09 * big);
	float seam = 1.0 - smoothstep(0.0, 0.0020, abs(fract(p.x + 0.21) - 0.5));
	col *= 1.0 - seam * 0.07 * (1.0 - bare);
	float height = thread * 0.00016 * close * (1.0 - bare) + bare * fbm(p * 60.0) * 0.0004 * close;

	// Backs of chairs, bags, shoulders by the doors, and what the vacuum cleaner has done low down.
	float band = exp(-pow((p.y - 0.80) / 0.11, 2.0)) * smoothstep(0.42, 0.70, fbm(vec2(p.x * 1.6, p.y * 6.0) + 3.0));
	float low = 1.0 - smoothstep(0.04, 0.38, p.y + (big - 0.5) * 0.25);
	float scrape = smoothstep(0.79, 0.83, fbm(vec2(p.x * 2.2, p.y * 70.0) + 9.0)) * exp(-pow((p.y - 0.72) / 0.12, 2.0));
	float knock = smoothstep(0.80, 0.83, fbm(vec2(p.x * 3.1, p.y * 44.0) + 31.0)) * exp(-pow((p.y - 0.10) / 0.10, 2.0));
	col = mix(col, mark, clamp(band * 0.21 + low * 0.25 * (0.4 + mid) + scrape * 0.34 + knock * 0.40, 0.0, 0.75));

	// Something hung here. [middle, half its size] on each wall.
	vec4 hung[4] = { vec4(0.0), vec4(0.0), vec4(0.0), vec4(0.0) };
	if (bare < 0.5 && along_z && wnrm.x < 0.0) {        // the wall to the little room
		hung[0] = vec4(-0.34, 1.62, 0.30, 0.42);
		hung[1] = vec4(1.22, 1.55, 0.425, 0.30);
		hung[2] = vec4(2.13, 1.50, 0.105, 0.148);
	} else if (bare < 0.5 && !along_z && wnrm.z < 0.0) {  // the wall to the yard
		hung[0] = vec4(-1.55, 1.58, 0.60, 0.45);
		hung[1] = vec4(-0.52, 1.60, 0.105, 0.148);
		hung[2] = vec4(-0.27, 1.55, 0.105, 0.148);
		hung[3] = vec4(1.02, 1.62, 0.25, 0.35);
	} else if (bare < 0.5 && along_z) {                   // the wall to the stairs
		hung[0] = vec4(-2.86, 1.50, 0.148, 0.21);
	}
	for (int i = 0; i < 4; i++) {
		if (hung[i].z <= 0.0) {
			continue;
		}
		vec2 q = p - hung[i].xy;
		vec2 g = abs(q) - hung[i].zw;
		float d = max(g.x, g.y) + (mid - 0.5) * 0.004;
		float in_it = 1.0 - smoothstep(-0.002, 0.003, d);
		col = mix(col, paint * vec3(1.135, 1.145, 1.18), in_it * 0.95);
		col = mix(col, mark, exp(-abs(d) * 55.0) * (1.0 - in_it) * 0.24);
		// What held it: plugs for what was heavy, tape in the corners for what was not.
		if (hung[i].z > 0.2) {
			float hole = length(vec2(abs(q.x) - hung[i].z * 0.78, q.y - hung[i].w * 0.80));
			col = mix(col, vec3(0.55, 0.53, 0.48), 1.0 - smoothstep(0.0034, 0.0044, hole));
			col = mix(col, vec3(0.05), 1.0 - smoothstep(0.0014, 0.0024, hole));
		} else {
			vec2 c = abs(abs(q) - hung[i].zw + 0.004);
			col = mix(col, vec3(0.62, 0.52, 0.32), step(max(c.x, c.y), 0.011) * 0.6);
		}
	}
	ALBEDO = col;
	ROUGHNESS = 0.86 - 0.08 * mid;
	SPECULAR = 0.25;
	NORMAL = bump(height, NORMAL, VERTEX, 1.0);
}
