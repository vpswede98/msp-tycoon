shader_type spatial;
// The packing room at Barometerboden. Boards stained brown up to a metre, and over them a paper from the forties that nobody has had
// a reason to change. World space, with the numbers of tools/godot/build_barometerboden.gd. Where a clock hung for years and was sold,
// the paper has kept its colour. `boards` is the ceiling: painted boards that have gone yellow.
#include "noise.gdshaderinc"

uniform vec3 paper : source_color = vec3(0.60, 0.55, 0.40);
uniform vec3 print_ink : source_color = vec3(0.45, 0.42, 0.27);
uniform vec3 fresh : source_color = vec3(0.62, 0.62, 0.47);
uniform vec3 stain : source_color = vec3(0.33, 0.215, 0.135);
uniform vec3 smoke : source_color = vec3(0.36, 0.28, 0.17);
uniform float boards = 0.0;

varying vec3 wpos;
varying vec3 wnrm;

// What has hung here: which wall (0 north, 1 west, 2 south), where along it, how high, half its width, half its height. A round one has no height.
const int COUNT = 11;
const float WALL[11] = { 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 1.0, 1.0, 2.0, 2.0, 2.0 };
const vec4 HUNG[11] = {
	vec4(-0.93, 1.965, 0.205, 0.235), vec4(-0.93, 1.36, 0.140, 0.385),      // the tall clock that stood here before the computer did
	vec4(0.355, 1.300, 0.120, 0.0), vec4(-1.770, 1.250, 0.095, 0.0), vec4(-0.185, 1.180, 0.085, 0.140),
	vec4(1.420, 1.200, 0.150, 0.0), vec4(1.985, 1.330, 0.120, 0.200), vec4(-1.840, 1.300, 0.100, 0.0),
	vec4(-0.180, 1.420, 0.110, 0.180), vec4(-1.120, 1.330, 0.130, 0.0), vec4(-0.860, 2.560, 0.085, 0.0)
};

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float to_thing(vec2 p, vec4 thing) {
	vec2 q = abs(p - thing.xy) - vec2(thing.z, thing.w);
	return thing.w > 0.0 ? max(q.x, q.y) : length(p - thing.xy) - thing.z;
}

void fragment() {
	bool along_z = abs(wnrm.x) > 0.5;
	vec2 p = along_z ? vec2(wpos.z, wpos.y) : (abs(wnrm.y) > 0.5 ? wpos.xz : vec2(wpos.x, wpos.y));
	float wall = along_z ? 1.0 : (wnrm.z > 0.0 ? 0.0 : 2.0);
	float px = max(length(dFdx(p)), length(dFdy(p)));
	float big = fbm(p * 1.3 + wall * 7.0);
	vec3 col;
	float rough;
	float height = 0.0;
	if (boards > 0.5 || (wpos.y < 1.0 && abs(wnrm.y) < 0.5)) {
		float wide = boards > 0.5 ? 0.118 : 0.092;
		float n = floor(p.x / wide);
		float x = fract(p.x / wide) * wide;
		float own = hash21(vec2(n, wall + 3.0));
		float line = max(0.0022, px * 1.2);
		float groove = (1.0 - smoothstep(0.0, line, min(x, wide - x))) * min(1.0, 0.0022 / line + 0.25);
		float bead = (1.0 - smoothstep(0.0, line, abs(x - 0.0085))) * min(1.0, 0.0022 / line + 0.1);
		float grain = fbm(vec2(p.x * 75.0 + own * 40.0, p.y * 2.6 + own * 17.0));
		if (boards > 0.5) {
			col = paper * (0.93 + 0.10 * own) * (0.95 + 0.10 * grain);
			col = mix(col, smoke, smoothstep(0.45, 0.85, big) * 0.20 + groove * 0.45);
			// The brown ring over the lamp.
			col = mix(col, smoke, 0.24 * (1.0 - smoothstep(0.05, 0.42, length(p - vec2(-1.0, -1.18)))));
			rough = 0.62;
		} else {
			col = stain * (0.80 + 0.34 * own) * (0.72 + 0.56 * grain);
			// Rubbed pale where people pass, and dark at the foot.
			float knees = smoothstep(0.50, 0.74, fbm(vec2(p.x * 2.4, p.y * 5.0))) * smoothstep(0.35, 0.7, p.y);
			col = mix(col, stain * 1.75 + 0.02, knees * 0.38);
			col *= mix(0.62, 1.0, smoothstep(0.02, 0.30, p.y));
			col *= 1.0 - groove * 0.72 - bead * 0.35;
			rough = 0.42 + 0.20 * grain + knees * 0.12;
		}
		height = -groove * 0.0016 - bead * 0.0007 + grain * 0.00025;
	} else {
		// Two thin stripes and a sprig between them, printed a little beside where it should be.
		float roll = floor((p.x + 0.13) / 0.50);
		float x = p.x + 0.13 - roll * 0.50;
		float y = p.y + hash21(vec2(roll, wall)) * 0.006;
		float unit = 0.100;
		float cx = fract(x / unit) * unit - unit * 0.5;
		float soft = max(0.0008, px * 0.8);
		float thin = clamp(0.0016 / soft, 0.0, 1.0);
		float ink = (1.0 - smoothstep(0.0008, 0.0008 + soft, abs(abs(cx) - 0.041))) * thin * 0.8;
		float drop = 0.132;
		float row = floor(y / drop + mod(floor(x / unit), 2.0) * 0.5);
		vec2 q = vec2(cx, (fract(y / drop + mod(floor(x / unit), 2.0) * 0.5) - 0.5) * drop);
		float stem = (1.0 - smoothstep(0.0007, 0.0007 + soft, abs(q.x - 0.004 * sin(q.y * 70.0)))) * step(abs(q.y), 0.024);
		vec2 leaf = vec2(abs(q.x - 0.004 * sin(q.y * 70.0)), q.y - 0.55 * abs(q.x));
		float leaves = (1.0 - smoothstep(0.0, soft, abs(fract(leaf.y / 0.012) - 0.5) * 0.012 - 0.0026 * smoothstep(0.016, 0.002, leaf.x))) * step(leaf.x, 0.013) * step(abs(q.y), 0.020);
		float head = 1.0 - smoothstep(0.0050, 0.0050 + soft, length((q - vec2(0.0, 0.029)) * vec2(1.0, 0.8)));
		ink = max(ink, max(max(stem * 0.7, leaves), head) * 0.95);
		float kept = 0.0;
		float rim = 0.0;
		for (int i = 0; i < COUNT; i++) {
			if (abs(WALL[i] - wall) < 0.5) {
				float d = to_thing(p, HUNG[i]) + (vnoise(p * 60.0) - 0.5) * 0.003;
				kept = max(kept, 1.0 - smoothstep(-0.006, 0.006, d));
				rim = max(rim, (1.0 - smoothstep(0.0, 0.030, d)) * smoothstep(-0.004, 0.004, d) * step(0.3, big + 0.1));
			}
		}
		float high = smoothstep(1.7, 2.8, p.y);
		col = paper * (0.90 + 0.16 * big);
		col = mix(col, smoke, high * 0.16 + smoothstep(0.55, 0.85, fbm(p * vec2(1.1, 0.7) + 9.0)) * 0.14);
		col = mix(col, print_ink, ink * 0.42);
		col = mix(col, mix(fresh, print_ink, ink * 0.70), kept * 0.62);
		col = mix(col, smoke, rim * 0.16);
		float seam = (1.0 - smoothstep(0.0, max(0.0014, px), min(x, 0.50 - x))) * min(1.0, 0.0014 / max(0.0014, px) + 0.2);
		col *= 1.0 - seam * 0.16;
		// It has let go a little under the ceiling, and hands have been at the edge of the boards.
		col = mix(col, smoke, 0.14 * (1.0 - smoothstep(1.0, 1.12, p.y)));
		rough = 0.86;
		height = fbm(p * 90.0) * 0.00012 + seam * 0.00025 + (vnoise(p * 5.0) - 0.5) * 0.0010;
	}
	ALBEDO = col;
	ROUGHNESS = clamp(rough, 0.2, 1.0);
	SPECULAR = 0.4;
	NORMAL = bump(height, NORMAL, VERTEX, 1.0);
}
