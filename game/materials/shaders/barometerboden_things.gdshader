shader_type spatial;
// Everything in the packing room that is not house: clocks, cartons, the table, the lamp, the coats. One material, so that one thing is
// one draw. Its colours come with the corners of the model (tools/blender/baro_kit.py): red, green and blue as the eye counts them,
// and in the fourth number what it is made of.
//   0 paper, card, cloth   1 satin paint, plastic   2 bakelite, enamel   3 plain wood   4 varnished wood   5 brass   6 iron, steel   7 enamel in `tint`, as also 4 is
#include "noise.gdshaderinc"

instance uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 dust_colour : source_color = vec3(0.60, 0.57, 0.51);
uniform float dust = 0.16;

varying vec3 lpos;
varying vec3 wnrm;

void vertex() {
	lpos = VERTEX;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	int kind = int(COLOR.a * 8.0);
	float away = length(VERTEX);
	float n = fbm3(lpos * 13.0);
	float rough = 0.88;
	float metal = 0.0;
	float height = 0.0;
	vec3 col = base * (0.92 + 0.15 * n);
	if (kind == 0) {
		float fibre = away < 2.5 ? vnoise3(lpos * vec3(520.0, 260.0, 520.0)) : 0.5;
		col *= 0.93 + 0.14 * fibre;
	} else if (kind == 1) {
		rough = 0.50 + (n - 0.5) * 0.30;
	} else if (kind == 2 || kind == 7) {
		rough = 0.17 + n * 0.16;
		if (kind == 7) {
			col *= tint;
		}
	} else if (kind <= 4) {
		float streak = fbm(vec2(UV.x * 2.4, UV.y * 120.0));
		float ring = 0.5 + 0.5 * sin((UV.y * 60.0 + fbm(vec2(UV.x * 1.1, UV.y * 8.0)) * 9.0) * 6.2831);
		float g = clamp(streak * 0.62 + ring * 0.26, 0.0, 1.0);
		col = base * mix(1.24, 0.58, g);
		if (kind == 4) {
			col *= tint;
		}
		rough = kind == 3 ? 0.74 + streak * 0.12 : 0.27 + streak * 0.20;
		height = kind == 3 ? g * 0.00022 : g * 0.00005;
	} else {
		metal = kind == 5 ? 0.92 : 0.80;
		// Brass that somebody rubs once a month, and does not get into the corners of.
		float old = smoothstep(0.42, 0.72, n);
		rough = (kind == 5 ? 0.24 : 0.38) + old * 0.22;
		col = mix(base, base * vec3(0.62, 0.52, 0.42), old * 0.45);
	}
	float up = smoothstep(0.60, 0.98, wnrm.y) * dust * (0.4 + 0.9 * n);
	ALBEDO = mix(col, dust_colour, up);
	METALLIC = metal * (1.0 - up);
	ROUGHNESS = clamp(rough + up * 0.6, 0.10, 1.0);
	// Never inside an `if`: bump() asks how much the height changes from one point to the next, and where only some of four neighbours
	// come in here, the answer is anything at all.
	NORMAL = bump(height, NORMAL, VERTEX, 1.0);
}
