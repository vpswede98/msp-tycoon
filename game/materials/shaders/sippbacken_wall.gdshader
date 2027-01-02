shader_type spatial;
// Glass-fibre weave painted yellow in 1996, over what was there since 1971. World space, with the numbers of
// tools/godot/build_sippbacken.gd. Under the handrail it has taken what goes past on wheels: the arms of a wheelchair at one
// height, its footrests at another, always worst before a door. `border`: the strip of paper with leaves under the ceiling.
// `wash` is a darker paint up to one metre. `concrete` is a wall that nobody could drill in, painted without weave.
#include "noise.gdshaderinc"

uniform vec3 paint : source_color = vec3(0.835, 0.768, 0.585);
uniform vec3 lower : source_color = vec3(0.735, 0.655, 0.455);
uniform vec3 mark : source_color = vec3(0.34, 0.31, 0.26);
uniform float wear = 1.0;
uniform float wash = 0.0;
uniform float border = 0.0;     // the height of its lower edge, 0 for none
uniform float concrete = 0.0;
uniform float shabby = 0.0;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float leaf(vec2 q, float a, float len) {
	q = mat2(vec2(cos(a), -sin(a)), vec2(sin(a), cos(a))) * q;
	float x = q.x / len;
	return step(0.0, x) * step(x, 1.0) * (1.0 - smoothstep(0.0, 0.0012, abs(q.y) - len * 0.22 * sin(3.1416 * pow(clamp(x, 0.0, 1.0), 0.75))));
}

// Blue anemones on a stalk that goes up and down: cut by hand at the joints, where it never meets.
vec4 paper_strip(vec2 p, float low) {
	float y = p.y - low;
	const float high = 0.105;
	float there = step(0.0, y) * step(y, high);
	float roll = floor(p.x / 5.2);
	float x = p.x + roll * 0.043;
	float unit = 0.186;
	float cell = floor(x / unit);
	vec2 q = vec2(x - (cell + 0.5) * unit, y - high * 0.5);
	float side = mod(cell, 2.0) * 2.0 - 1.0;
	vec3 col = vec3(0.60, 0.53, 0.37);
	float stalk = 1.0 - smoothstep(0.0009, 0.0020, abs(q.y - 0.013 * side * cos(q.x / unit * 3.1416)));
	float green = max(stalk, max(leaf(q - vec2(-0.030, 0.008 * side), 2.3 * side, 0.034), leaf(q - vec2(0.036, 0.006 * side), 0.75 * side, 0.030)));
	col = mix(col, vec3(0.095, 0.135, 0.055), green * 0.85);
	vec2 f = q - vec2(0.004, -0.019 * side);
	float a = atan(f.y, f.x) + cell;
	float r = length(f) / (0.0165 * (0.72 + 0.28 * cos(a * 7.0)));
	col = mix(col, mix(vec3(0.062, 0.100, 0.240), vec3(0.150, 0.200, 0.340), clamp(r, 0.0, 1.0)), 1.0 - smoothstep(0.92, 1.05, r));
	col = mix(col, vec3(0.62, 0.58, 0.38), 1.0 - smoothstep(0.24, 0.32, r));
	float rim = min(y, high - y);
	col = mix(col, vec3(0.170, 0.110, 0.045), 1.0 - smoothstep(0.0022, 0.0034, abs(rim - 0.0085)));
	float seam = 1.0 - smoothstep(0.0, 0.0012, abs(fract(p.x / 5.2) * 5.2 - 0.002));
	col *= 1.0 - seam * 0.35;
	return vec4(col, there);
}

void fragment() {
	bool along_z = abs(wnrm.x) > 0.5;
	vec2 p = along_z ? vec2(wpos.z, wpos.y) : (abs(wnrm.y) > 0.5 ? wpos.xz : vec2(wpos.x, wpos.y));
	vec2 t = p / 0.0044;
	float close = 1.0 - smoothstep(0.12, 0.34, max(length(dFdx(t)), length(dFdy(t))));
	vec2 cell = floor(t);
	vec2 f = fract(t) - 0.5;
	float thread = mix(1.0 - 4.0 * f.x * f.x, 1.0 - 4.0 * f.y * f.y, mod(cell.x + cell.y, 2.0)) * (0.75 + 0.5 * hash21(cell));

	float big = fbm(p * 1.0);
	float mid = fbm(p * 6.5);
	vec3 own = paint;
	float line = 0.0;
	if (wash > 0.5) {
		float edge = p.y - 1.005 - 0.0025 * (fbm(vec2(p.x * 13.0, 4.0)) - 0.5);
		own = mix(lower, paint, smoothstep(-0.0008, 0.0008, edge));
		line = 1.0 - smoothstep(0.0, 0.010, abs(edge));
	}
	vec3 col = own * (0.950 + 0.075 * big);
	float seam = 1.0 - smoothstep(0.0, 0.0022, abs(fract(p.x + 0.37) - 0.5));
	col *= 1.0 - seam * 0.05 * (1.0 - concrete);

	// On wheels: two heights, in long thin strokes. By hand: round the switches and along the rail.
	float where = smoothstep(0.46, 0.70, fbm(vec2(p.x * 0.8 + 11.0, along_z ? 2.0 : 7.0)));
	float jump = (vnoise(vec2(p.x * 0.9, 3.0)) - 0.5) * 0.11;     // no two chairs are equally high
	float arms = exp(-pow((p.y - 0.690 - jump) / 0.020, 2.0)) * smoothstep(0.52, 0.64, fbm(vec2(p.x * 2.1 + wpos.x + wpos.z * 0.3, p.y * 120.0)));
	float feet = exp(-pow((p.y - 0.200) / 0.045, 2.0)) * smoothstep(0.52, 0.66, fbm(vec2(p.x * 3.8 + 4.0, p.y * 70.0)));
	float hands = exp(-pow((p.y - 1.00) / 0.13, 2.0)) * smoothstep(0.46, 0.80, mid);
	float low = 1.0 - smoothstep(0.03, 0.30, p.y + (big - 0.5) * 0.2);
	float dirt = (arms * 0.62 * where + feet * 0.45 * where + hands * 0.13 + low * 0.15 * (0.5 + mid)) * wear;
	col = mix(col, mark, clamp(dirt, 0.0, 0.75));
	float rough = 0.70 + (mid - 0.5) * 0.14 - hands * 0.18 * wear - (wash > 0.5 && p.y < 1.0 ? 0.24 : 0.0);
	float height = thread * 0.00011 * close * (1.0 - concrete) * (1.0 - shabby);

	if (concrete > 0.5) {
		// The boards it was cast against can still be counted, and there are three holes where somebody gave up.
		float board = fract(p.y / 0.118);
		float ridge = 1.0 - smoothstep(0.0, 0.03, min(board, 1.0 - board));
		float pores = smoothstep(0.84, 0.92, vnoise(p * 96.0)) * smoothstep(0.50, 0.75, mid);
		col *= 1.0 - ridge * 0.07 - pores * 0.16;
		height = ridge * 0.0010 - pores * 0.0008 + fbm(p * 34.0) * 0.0005;
		rough += 0.08;
	}
	if (shabby > 0.5) {
		float roller = fbm(vec2(p.x * 5.0, p.y * 0.8));
		col *= 0.80 + 0.28 * roller;
		col = mix(col, mark, low * 0.35 + smoothstep(0.62, 0.8, mid) * 0.12);
		height += fbm(p * 60.0) * 0.0005;
	}
	if (border > 0.0 && abs(wnrm.y) < 0.5) {
		vec4 strip = paper_strip(p, border);
		col = mix(col, strip.rgb * (0.94 + 0.08 * big), strip.a);
		height = mix(height, 0.0, strip.a);
		rough = mix(rough, 0.82, strip.a);
	}
	ALBEDO = col;
	ROUGHNESS = clamp(rough, 0.2, 1.0);
	NORMAL = bump(height, NORMAL, VERTEX, 1.0);
}
