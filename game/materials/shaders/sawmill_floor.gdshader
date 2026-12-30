shader_type spatial;
// The hut's floor: a brown-green plastic mat, under what the boots bring in and the broom does not take.
// `concrete` is the saw house's own floor, where nobody sweeps. Mapped in the world.
#include "noise.gdshaderinc"

uniform vec3 mat_colour : source_color = vec3(0.34, 0.33, 0.26);
uniform vec3 mat_worn : source_color = vec3(0.45, 0.42, 0.34);
uniform vec3 dust : source_color = vec3(0.76, 0.67, 0.51);
uniform vec3 deep : source_color = vec3(0.55, 0.46, 0.33);
uniform float concrete = 0.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float to_segment(vec2 p, vec2 a, vec2 b) {
	vec2 d = b - a;
	return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0));
}

// The sole of a boot, 0.30 m long, its toe along +y. 1 where it pressed.
float sole(vec2 q) {
	float fore = length((q - vec2(0.004, 0.062)) * vec2(1.0, 0.62)) - 0.050;
	float heel = length((q - vec2(0.0, -0.100)) * vec2(1.0, 0.86)) - 0.036;
	float d = min(fore, heel);
	float tread = smoothstep(0.30, 0.42, abs(fract(q.y / 0.021 + abs(q.x) * 14.0) - 0.5) * 2.0);
	return (1.0 - smoothstep(-0.005, 0.003, d)) * mix(0.35, 1.0, tread);
}

void fragment() {
	vec2 p = wpos.xz;
	float away = length(VERTEX);
	float close = 1.0 - smoothstep(1.2, 3.6, away);
	float big = fbm(p * 1.4);
	float mid = fbm(p * 7.0);
	float fine = fbm(p * 38.0);
	float grain = mix(0.5, vnoise(p * vec2(420.0, 300.0)) * 0.55 + vnoise(p.yx * vec2(760.0, 210.0) + 3.0) * 0.45, close);

	vec3 col;
	float lies;
	float press = 0.0;
	float gloss = 0.0;
	if (concrete < 0.5) {
		// Where he walks: from the door through the opening, to the chair, to the coffee, the printer and the box.
		float way = to_segment(p, vec2(-0.80, -0.15), vec2(-0.55, -0.72));
		way = min(way, to_segment(p, vec2(-0.55, -0.72), vec2(0.5, -0.80)));
		way = min(way, to_segment(p, vec2(0.5, -0.80), vec2(1.85, -1.18)));
		way = min(way, to_segment(p, vec2(1.85, -1.18), vec2(3.3, -1.05)) + 0.06);
		way = min(way, to_segment(p, vec2(3.3, -1.05), vec2(4.1, -1.75)) + 0.10);
		way = min(way, to_segment(p, vec2(1.0, -0.90), vec2(1.65, -0.70)) + 0.05);
		way = min(way, length(p - vec2(1.93, -1.62)) - 0.08);   // the chair's wheels
		float trodden = 1.0 - smoothstep(0.10, 0.46, way + (mid - 0.5) * 0.26 + (big - 0.5) * 0.18);
		vec2 flecks = floor(p * 90.0);
		col = mix(mat_colour, mat_worn, clamp(trodden * 0.75 + 0.25 * mid, 0.0, 1.0));
		col *= 0.93 + 0.14 * step(0.82, hash21(flecks)) + 0.08 * fine;
		// A seam between two lengths of mat, lifted at one end.
		col *= 1.0 - 0.35 * (1.0 - smoothstep(0.001, 0.004, abs(p.y + 1.42)));
		float wall = min(min(p.y + 2.80, -p.y), min(abs(p.x - 4.80), min(abs(p.x + 0.05) - 0.05 + 2.0 * step(abs(p.y + 0.76), 0.51), p.x + 1.50)));
		// The broom went this way, in arcs, and left the lines of its bristles.
		vec2 c = p - vec2(1.4, 1.2);
		float sweep = fbm(vec2(atan(c.y, c.x) * 3.0, length(c) * 62.0));
		lies = 0.33 + 0.40 * big + 0.55 * exp(-max(wall, 0.0) * 5.5) + 0.22 * (sweep - 0.5);
		lies *= 1.0 - 0.88 * trodden;
		lies += 0.10 * trodden * mid;
		gloss = trodden * 0.22;
		// Boots, coming in from the yard and going to the desk and back.
		const vec4 step_at[9] = {vec4(-0.90, -0.62, 1.25, 1.0), vec4(-0.62, -0.98, 1.50, -1.0), vec4(0.36, -0.62, 1.62, 1.0), vec4(0.62, -1.06, 1.45, -1.0),
				vec4(1.12, -1.36, 1.10, -1.0), vec4(2.62, -1.42, 1.72, 1.0), vec4(3.10, -1.55, 1.95, -1.0), vec4(3.72, -1.66, 2.10, 1.0), vec4(3.86, -2.02, 1.65, 1.0)};
		for (int i = 0; i < 9; i++) {
			float a = step_at[i].z;
			vec2 d = p - step_at[i].xy;
			vec2 q = vec2(d.x * cos(a) - d.y * -sin(a), -d.x * -sin(a) - d.y * cos(a));
			q = vec2(dot(d, vec2(cos(a), sin(a))), dot(d, vec2(sin(a), -cos(a))));
			q.x *= step_at[i].w;
			press = max(press, sole(q) * (0.55 + 0.45 * fine));
		}
	} else {
		col = vec3(0.40, 0.38, 0.33) * (0.75 + 0.4 * mid);
		float trodden = 1.0 - smoothstep(0.12, 0.50, to_segment(p, vec2(35.85, -46.9), vec2(36.25, -48.1)) + (mid - 0.5) * 0.3);
		lies = 0.62 + 0.45 * big - 0.62 * trodden;
		if (p.y < -49.3 || p.x < 34.9) {
			// The hall. They walk from the opening past the desk, along the edger and over to the strips, and the
			// lad goes round behind the saw with the slabs. What they walk on is bare, and the rest lies as it fell.
			float path = to_segment(p, vec2(18.5, -46.0), vec2(18.7, -47.9));
			path = min(path, to_segment(p, vec2(18.7, -47.9), vec2(20.4, -48.55)));
			path = min(path, to_segment(p, vec2(20.4, -48.55), vec2(31.2, -48.95)));
			path = min(path, to_segment(p, vec2(31.2, -48.95), vec2(33.4, -50.7)));
			path = min(path, to_segment(p, vec2(33.4, -50.7), vec2(35.9, -51.3)));
			float round_it = min(to_segment(p, vec2(33.0, -50.4), vec2(32.3, -53.2)), to_segment(p, vec2(32.3, -53.2), vec2(23.8, -53.8)));
			round_it = min(round_it, to_segment(p, vec2(23.8, -53.8), vec2(11.2, -53.0)) + 0.12);
			round_it = min(round_it, to_segment(p, vec2(11.2, -53.0), vec2(10.4, -49.6)) + 0.12);
			path = min(path, round_it + 0.14) + (mid - 0.5) * 0.16 + (fine - 0.5) * 0.10;
			trodden = 1.0 - smoothstep(0.30, 0.62, path);
			// Boards are dragged along the tables, and logs that miss the deck scrape in beside it.
			float along = smoothstep(0.52, 0.72, fbm(vec2(p.x * 0.9, p.y * 34.0))) * step(19.3, p.x) * (1.0 - smoothstep(30.6, 31.4, p.x));
			along *= max(1.0 - smoothstep(0.10, 0.42, abs(p.y + 49.05)), 1.0 - smoothstep(0.10, 0.50, abs(p.y + 51.0)));
			float in_from_yard = smoothstep(0.50, 0.70, fbm(vec2(p.x * 30.0, p.y * 0.8))) * (1.0 - smoothstep(0.12, 0.50, abs(p.x - 17.75))) * smoothstep(-49.6, -49.0, p.y);
			float scraped = max(along, in_from_yard);
			// Cast in lengths, and the edges have chipped. Small stones show where the skin of it is gone.
			float cast_at = abs(fract(p.x / 4.8 + 0.31) - 0.5) * 4.8 + (fine - 0.5) * 0.012;
			float stones = step(0.80, hash21(floor(p * 170.0))) * close;
			col = vec3(0.43, 0.375, 0.285) * (0.90 + 0.10 * mid + 0.12 * fine);
			col = mix(col, vec3(0.33, 0.265, 0.18), 0.6 * trodden * (0.6 + 0.4 * fine));
			col = mix(col, vec3(0.56, 0.50, 0.40), 0.55 * scraped);
			col *= 1.0 + 0.22 * stones * (0.4 + trodden);
			col *= 1.0 - 0.60 * (1.0 - smoothstep(0.004, 0.012, cast_at));
			lies = 0.66 + 0.18 * (big - 0.5) + 0.12 * (fine - 0.5) - 0.62 * trodden - 0.38 * scraped;
			// Oil that has dripped by the saw and the engine, and never quite goes.
			float oil = smoothstep(0.55, 0.75, big + 0.5 * mid - 0.35 * min(min(length(p - vec2(18.3, -49.6)), length(p - vec2(10.8, -47.7))), length(p - vec2(24.4, -49.2))));
			col *= 1.0 - 0.45 * oil;
		}
		for (int i = 0; i < 4; i++) {
			vec2 at = vec2(35.75 + 0.18 * mod(float(i), 2.0), -47.20 - 0.33 * float(i));
			vec2 d = (p - at) * vec2(mod(float(i), 2.0) * 2.0 - 1.0, -1.0);
			press = max(press, sole(d) * 0.9);
		}
	}
	lies *= 1.0 - 0.72 * press;
	float cover = smoothstep(0.16, 0.74, lies + (grain - 0.5) * 0.36 + (fine - 0.5) * 0.30);
	vec3 saw = mix(deep, dust, clamp(0.25 + 0.55 * grain + 0.4 * (fine - 0.3), 0.0, 1.0));
	// Wet boots have made a dark porridge of it just inside the door.
	float wet = concrete < 0.5 ? exp(-length((p - vec2(-0.80, -0.30)) * vec2(1.2, 1.7)) * 2.6) * smoothstep(0.3, 0.6, mid) : 0.0;
	saw *= 1.0 - 0.45 * wet;
	ALBEDO = mix(col, saw, cover * 0.95);
	ROUGHNESS = clamp(mix(0.62 - gloss + (mid - 0.5) * 0.2 + 0.24 * concrete, 1.0, cover) - 0.3 * wet, 0.2, 1.0);
	SPECULAR = mix(0.4 - 0.28 * concrete, 0.05, cover);
	NORMAL = bump(cover * (0.0022 + 0.0014 * grain) + fine * 0.0006 - press * 0.0010, NORMAL, VERTEX, 1.0);
}
