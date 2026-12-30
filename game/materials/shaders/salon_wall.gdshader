shader_type spatial;
// Wallpaper from 1991: a sponge dipped in peach, with a border. Mapped in world space, for the
// premises alone: the four places along the left wall are in here, and the door that was papered over.
// Where the mirrors hung it has its first colour. Everywhere else 17 years of light and hair spray.
#include "noise.gdshaderinc"

uniform vec3 ground : source_color = vec3(0.885, 0.830, 0.735);
uniform vec3 sponge : source_color = vec3(0.835, 0.625, 0.520);
uniform vec3 border : source_color = vec3(0.265, 0.385, 0.375);
uniform vec3 above : source_color = vec3(0.800, 0.765, 0.690);
uniform vec3 mark : source_color = vec3(0.360, 0.290, 0.200);
uniform vec4 places = vec4(1.95, 0.80, -0.38, -1.52);

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// One press of the sponge after another: a round, uneven edge and the holes in it. The roll repeats every
// seven presses, as a printed one does. `finest` is how small a hole can still be seen from here.
float dabs_at(vec2 q, float grid, float seed, float finest) {
	vec2 c = floor(q / grid);
	float most = 0.0;
	float rough = (vnoise(q * 62.0 + seed) - 0.5) * 0.62 + (vnoise(q * 150.0) - 0.5) * 0.34;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 n = c + vec2(float(i), float(j));
			vec2 k = mod(n, 7.0) + seed;
			vec2 at = (n + 0.5 + 0.75 * (vec2(hash21(k), hash21(k + 31.0)) - 0.5)) * grid;
			vec2 d = q - at;
			float turn = hash21(k + 57.0) * 6.2831;
			d = vec2(d.x * cos(turn) + d.y * sin(turn), (d.y * cos(turn) - d.x * sin(turn)) * 1.35);
			float edge = rough + 0.07 * sin(atan(d.y, d.x) * 3.0 + turn * 3.0);
			float size = grid * (0.40 + 0.22 * hash21(k + 83.0));
			float press = (1.0 - smoothstep(0.70, 1.06, length(d) / size + edge)) * (0.45 + 0.55 * hash21(k + 11.0));
			most = max(most, press);
		}
	}
	float holes = mix(0.72, smoothstep(0.30, 0.52, vnoise(q * 330.0) * 0.55 + vnoise(q * 140.0 + 7.0) * 0.45), finest);
	return most * holes;
}

void fragment() {
	bool side = abs(wnrm.x) > 0.5;
	vec2 p = side ? vec2(wpos.z, wpos.y) : vec2(wpos.x, wpos.y);
	bool left = side && wpos.x < -2.0;
	bool right = side && wpos.x > 2.0;
	float away = length(VERTEX);
	float near = 1.0 - smoothstep(2.5, 6.0, away);

	// Lengths of 53 cm. Two of them were hung a little off, so the dabs do not meet.
	float length_no = floor((p.x + 0.21) / 0.53);
	float across = fract((p.x + 0.21) / 0.53) * 0.53;
	vec2 q = vec2(across, p.y + 0.37 * hash21(vec2(length_no, 4.0)) + 4.0);
	float finest = 1.0 - smoothstep(0.0010, 0.0032, fwidth(p.x) + fwidth(p.y));
	float dabs = dabs_at(q, 0.53 / 7.0, 3.0, finest);
	float light_dab = dabs_at(q + vec2(0.0, 0.031), 0.53 / 7.0, 140.0, finest);
	vec3 col = mix(ground, sponge, dabs * 0.80);
	col = mix(col, vec3(0.86, 0.80, 0.70), light_dab * 0.42 * (1.0 - dabs * 0.6));

	float big = fbm(p * 1.1 + 3.0);
	float mid = fbm(p * 7.0);
	vec3 fresh = col;

	// The light from the window has gone over it, most by the street. The red goes first.
	float sunny = side ? smoothstep(-1.4, 3.3, wpos.z) : (wpos.z < 0.0 ? 0.25 : 0.0);
	vec3 bleached = mix(vec3(dot(col, vec3(0.35, 0.45, 0.20))) * vec3(1.10, 1.02, 0.86), col, 0.34);
	bleached = mix(bleached, ground * 0.93, 0.30);
	col = mix(col, bleached, 0.62 + 0.38 * sunny);
	col *= vec3(0.93, 0.89, 0.80) * (0.92 + 0.12 * big);
	// Spray, and hands, and the backs of those who waited.
	float grime = 0.0;
	grime += (1.0 - smoothstep(0.12, 0.62, p.y + (big - 0.5) * 0.3)) * 0.20;
	grime += smoothstep(1.9, 2.3, p.y) * 0.08;

	float hole = 0.0;
	if (left) {
		for (int i = 0; i < 4; i++) {
			float lean = 0.012 * (float(i) - 1.4);
			vec2 g = vec2(p.x - places[i], p.y - 1.42 - 0.006 * float(i % 3));
			g.x += g.y * lean;
			vec2 size = i == 2 ? vec2(0.250, 0.390) : vec2(0.270, 0.420);
			float r = length(g / size);
			float edge = (r - 1.0) * 0.32;
			float inside = 1.0 - smoothstep(-0.003, 0.005, edge + (mid - 0.5) * 0.005);
			// Dust from behind the frame has drawn a line round it, heaviest on top.
			float halo = exp(-abs(edge) * 95.0) * (0.45 + 0.55 * smoothstep(-0.3, 0.4, g.y));
			col = mix(col, fresh * 1.04, inside);
			grime += halo * 0.42 * (1.0 - inside * 0.6);
			// What splashed under it, where the customer's head was.
			float spray = exp(-dot((g + vec2(0.0, 0.52)) / vec2(0.42, 0.20), (g + vec2(0.0, 0.52)) / vec2(0.42, 0.20)));
			grime += spray * smoothstep(0.45, 0.75, fbm(p * 21.0)) * 0.22;
			// Four screws a mirror. The plugs are left, and the paper is torn round one of them.
			vec2 s = abs(vec2(g.x, g.y)) - vec2(0.151, 0.250);
			float d = length(s);
			hole = max(hole, 1.0 - smoothstep(0.0030, 0.0040, d));
			col = mix(col, vec3(0.62, 0.32, 0.22), (1.0 - smoothstep(0.0040, 0.0050, d)) * step(float(i % 2) - 0.5, sign(g.x) * 0.4));
			float torn = length((g - vec2(-0.151, 0.250)) * vec2(1.0, 0.7)) + (mid - 0.5) * 0.030;
			col = mix(col, vec3(0.74, 0.70, 0.62), (1.0 - smoothstep(0.012, 0.0135, torn)) * (i == 1 ? 1.0 : 0.0));
		}
	}

	// Frames that hung here: her diploma by the window, and at the back a poster of a haircut from 1986.
	bool back = !side && wpos.z < -3.0;
	if (left || back) {
		vec2 f = left ? (p - vec2(2.83, 1.52)) : (p - vec2(-0.27, 1.66));
		f.y += f.x * (left ? 0.012 : -0.020);
		vec2 half_size = left ? vec2(0.148, 0.210) : vec2(0.250, 0.350);
		float e = max(abs(f.x) - half_size.x, abs(f.y) - half_size.y);
		float inside = 1.0 - smoothstep(-0.003, 0.004, e + (mid - 0.5) * 0.004);
		col = mix(col, mix(col, fresh, 0.80), inside);
		grime += exp(-abs(e) * 100.0) * (0.35 + 0.65 * smoothstep(-half_size.y, half_size.y, f.y)) * 0.36 * (1.0 - inside * 0.6);
		hole = max(hole, 1.0 - smoothstep(0.0014, 0.0024, length(f - vec2(0.006, half_size.y - 0.035))));
	}

	float ridge = 0.0;
	if (right) {
		// A door was here, to the other half. It has been papered over, and is there anyway.
		vec2 d = abs(vec2(p.x + 2.04, p.y - 1.00)) - vec2(0.455, 1.06);
		float line = max(d.x, d.y);
		ridge = exp(-pow(line / 0.0045, 2.0)) * (0.5 + 0.5 * smoothstep(0.30, 0.55, fbm(p * 4.0)));
		grime += ridge * 0.22;
		// Fingers that looked for the switch in the dark.
		vec2 f = (p - vec2(3.10, 1.10)) / vec2(0.17, 0.20);
		grime += exp(-dot(f, f)) * smoothstep(0.35, 0.65, mid) * 0.42;
		// Where the hood stood against the wall, and warmed it.
		vec2 h = (p - vec2(0.05, 1.52)) / vec2(0.20, 0.24);
		grime += exp(-dot(h, h)) * 0.24;
	}

	// The joints: a hair of shadow, and here and there an edge that has let go.
	float seam_d = min(across, 0.53 - across);
	float loose = smoothstep(0.60, 0.72, fbm(vec2(length_no * 5.0, p.y * 2.1)));
	float wide = max(0.0009, fwidth(p.x));
	float seam = (1.0 - smoothstep(0.0, wide * 1.4, seam_d)) * min(1.0, 0.0011 / wide);
	col *= 1.0 - seam * (0.16 + 0.22 * loose) * step(p.y, 2.32);
	col *= 1.0 - 0.13 * exp(-across * 70.0) * loose * step(p.y, 2.32);

	// The border: teal, two thin lines, and a wave that a computer drew in 1991.
	// The border came on a roll of its own, five metres long. Where one ends the next is a little off.
	float strip = floor((p.x + 7.3) / 1.93);
	float b = p.y - 2.315 - 0.0065 * (hash21(vec2(strip, 71.0)) - 0.5) - 0.0018 * sin(p.x * 1.3 + strip);
	float joint = abs(fract((p.x + 7.3) / 1.93) - 0.5) * 1.93;
	joint = 0.965 - joint;
	if (b > 0.0) {
		float w = p.x + 0.137 * strip;
		float wave = 0.052 + 0.014 * sin(w * 23.7) + 0.005 * sin(w * 47.4 + 1.0) + 0.004 * sin(w * 71.1 + 2.2);
		vec3 band = mix(border, border * 1.45, smoothstep(0.45, 0.65, fbm(p * 24.0)) * 0.6);
		band = mix(band, vec3(0.76, 0.60, 0.46), (1.0 - smoothstep(0.0042, 0.0066, abs(b - wave) - 0.0022 * sin(w * 23.7 + 0.8))) * (0.72 + 0.28 * fbm(p * 60.0)));
		band = mix(band, vec3(0.74, 0.69, 0.58), max(1.0 - step(0.005, b), step(0.099, b)));
		band = mix(vec3(dot(band, vec3(0.33))) * vec3(1.08, 1.04, 0.92), band, 0.72 - 0.25 * sunny);
		band = mix(band, vec3(0.62, 0.57, 0.48), (1.0 - smoothstep(0.0008, 0.0022, joint)) * 0.7);
		col = mix(band, above * (0.93 + 0.08 * big), smoothstep(0.1030, 0.1042, b));
	}
	col = mix(col, mark, clamp(grime, 0.0, 0.7));
	col = mix(col, vec3(0.03), hole);

	ALBEDO = col;
	ROUGHNESS = clamp(0.80 + (mid - 0.5) * 0.12, 0.3, 1.0);
	SPECULAR = 0.3;
	NORMAL = bump(dabs * 0.00010 * near + mid * 0.0004 + ridge * 0.0032 - hole * 0.003 * near, NORMAL, VERTEX, 1.0);
}
