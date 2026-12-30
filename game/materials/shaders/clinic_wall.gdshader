shader_type spatial;
// Glass-fibre weave, glued up and painted, and painted again. Mapped in world space. `shabby` is
// the cupboard: plaster, painted once with what was left, down to where the shelf hides it.
#include "noise.gdshaderinc"

uniform vec3 paint : source_color = vec3(0.855, 0.845, 0.805);
uniform vec3 mark : source_color = vec3(0.42, 0.40, 0.36);
uniform float wear = 1.0;   // chairs, bags and shoulders
uniform float gloss = 0.0;  // the treatment room's paint can be washed
uniform float shabby = 0.0;
// Where something hung for years: middle (z and height) and half its size, on the east wall.
uniform vec4 ghost = vec4(1.84, 1.56, 0.29, 0.21);
uniform float ghost_x = 2.3;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 p = abs(wnrm.x) > 0.5 ? vec2(wpos.z, wpos.y) : (abs(wnrm.y) > 0.5 ? wpos.xz : vec2(wpos.x, wpos.y));
	// Two threads one way, two the other, 4 mm apart.
	vec2 t = p / 0.0042;
	// It is gone before a thread is as small as the dots of the screen, or it would shimmer.
	float close = 1.0 - smoothstep(0.12, 0.34, max(length(dFdx(t)), length(dFdy(t))));
	vec2 cell = floor(t);
	vec2 f = fract(t) - 0.5;
	float over = mod(cell.x + cell.y, 2.0);
	float thread = mix(1.0 - 4.0 * f.x * f.x, 1.0 - 4.0 * f.y * f.y, over) * (0.75 + 0.5 * hash21(cell));

	float big = fbm(p * 1.1);
	float mid = fbm(p * 7.0);
	vec3 col = paint * (0.955 + 0.06 * big);
	// The lengths of weave are a metre wide. One seam shows in the right light.
	float seam = 1.0 - smoothstep(0.0, 0.0022, abs(fract(p.x + 0.37) - 0.5) );
	col *= 1.0 - seam * 0.05 * (1.0 - shabby);

	// Where backs, bags and hands have been: a band at the height of a chair, and up from the floor.
	float band = exp(-pow((p.y - 0.86) / 0.16, 2.0)) * smoothstep(0.42, 0.72, fbm(vec2(p.x * 1.7, p.y * 5.0) + 3.0));
	float hands = exp(-pow((p.y - 1.12) / 0.20, 2.0)) * smoothstep(0.58, 0.78, mid);
	float low = 1.0 - smoothstep(0.05, 0.42, p.y + (big - 0.5) * 0.25);
	float dirt = (band * 0.16 + hands * 0.10 + low * 0.14 * (0.5 + mid)) * wear;
	float line = smoothstep(0.80, 0.83, fbm(vec2(p.x * 2.4, p.y * 60.0))) * exp(-pow((p.y - 0.33) / 0.22, 2.0)) * wear;
	col = mix(col, mark, clamp(dirt + line * 0.25, 0.0, 0.7));
	// The wall behind it is as white as when it was painted, and the plugs are still in.
	if (abs(wpos.x - ghost_x) < 0.02 && shabby < 0.5 && gloss < 0.5) {
		vec2 g = abs(wpos.zy - ghost.xy) - ghost.zw;
		float inside = 1.0 - smoothstep(-0.004, 0.006, max(g.x, g.y) + (mid - 0.5) * 0.006);
		float sooty = exp(-abs(max(g.x, g.y)) * 60.0) * (1.0 - inside);
		col = mix(col, paint * 1.035, inside * 0.75);
		col = mix(col, mark, sooty * 0.10);
		vec2 plug = vec2(abs(wpos.z - ghost.x) - 0.21, wpos.y - ghost.y - 0.165);
		float hole = length(plug);
		col = mix(col, vec3(0.62, 0.30, 0.22), 1.0 - smoothstep(0.0032, 0.0042, hole));
		col = mix(col, vec3(0.05), 1.0 - smoothstep(0.0014, 0.0022, hole));
	}
	float height = thread * 0.00011 * close * (1.0 - shabby);

	if (shabby > 0.0) {
		float coat = smoothstep(0.0, 0.02, p.y - 1.30 - 0.05 * fbm(vec2(p.x * 9.0, 1.0)));
		vec3 bare = vec3(0.44, 0.41, 0.34) * (0.85 + 0.3 * mid);
		float roller = fbm(vec2(p.x * 5.0, p.y * 0.8));
		col = mix(bare, col * (0.80 + 0.28 * roller), max(coat, smoothstep(0.52, 0.60, roller + 0.1)));
		float drip = smoothstep(0.70, 0.85, fbm(vec2(p.x * 24.0, p.y * 1.4))) * (1.0 - smoothstep(0.6, 2.3, p.y));
		col = mix(col, mark * 0.7, drip * 0.45 + low * 0.45);
		height = fbm(p * 60.0) * 0.0007 + mid * 0.0012;
	}
	ALBEDO = col;
	ROUGHNESS = clamp(mix(0.78, 0.46, gloss) + (mid - 0.5) * 0.14 - band * 0.12 * wear, 0.2, 1.0);
	NORMAL = bump(height, NORMAL, VERTEX, 1.0);
}
