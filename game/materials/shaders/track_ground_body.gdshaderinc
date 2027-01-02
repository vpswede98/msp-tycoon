// The ground of the race track. What a corner says is written in tools/blender/track_kit.py.
#include "noise.gdshaderinc"
#include "outside_light.gdshaderinc"

uniform float wet = 1.0;             // 1 in the morning, less when the sun has been at it
uniform vec3 sheen = vec3(0.4);      // the sky low down, which wet ground gives back against the light
uniform vec3 pipe_a = vec3(0.0);
uniform vec3 pipe_b = vec3(1.0, 0.0, 0.0);
uniform float pipe_r = 0.29;

varying vec3 wpos;
varying vec3 wnrm;

// Noise by slopes, not by heights. The other kind has a level spot in every corner of its net, and low sun shows the net.
float grain(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	vec4 a = vec4(wide_hash(i), wide_hash(i + vec2(1.0, 0.0)), wide_hash(i + vec2(0.0, 1.0)), wide_hash(i + vec2(1.0, 1.0))) * TAU;
	vec4 c = cos(a) * vec4(f.x, f.x - 1.0, f.x, f.x - 1.0) + sin(a) * vec4(f.y, f.y, f.y - 1.0, f.y - 1.0);
	return clamp(0.5 + 0.85 * mix(mix(c.x, c.y, u.x), mix(c.z, c.w, u.x), u.y), 0.0, 1.0);
}

// Straws that lie in tufts, each tuft its own way: what combed grass does and cloth does not. The first number is how light it is, the second how far in under others.
vec2 tufts(vec2 p, float scale, vec2 shift) {
	vec2 q = p * scale + shift + 0.55 * vec2(wide_noise(p * scale * 1.7 + shift), wide_noise(p * scale * 1.7 + shift + 40.0));
	vec2 cell = floor(q);
	vec2 f = fract(q) - 0.5;
	// One way for the whole tuft, and turned round its own middle: turned round the middle of the pit it would lie in rings.
	float turn = (wide_hash(cell + shift) - 0.5) * 2.4 + 2.2 * wide_noise(cell * 0.12 + 9.0);
	vec2 own = p - cell / scale;
	own += 0.055 * vec2(wide_noise(p * 6.1 + shift), wide_noise(p * 6.1 + shift + 20.0));    // no straw is straight
	vec2 lie = vec2(own.x * cos(turn) - own.y * sin(turn), own.x * sin(turn) + own.y * cos(turn)) + 7.0 * vec2(wide_hash(cell + 3.0), wide_hash(cell + 5.0));
	float strands = wide_noise(vec2(lie.x * 62.0 + 40.0 * wide_hash(cell), lie.y * 4.2)) * 0.62 + wide_noise(vec2(lie.x * 27.0, lie.y * 2.1 + 9.0)) * 0.38;
	return vec2(strands, 1.0 - smoothstep(0.22, 0.62, length(f)));
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
#ifdef PIPE
	// The bank has a hole where the pipe goes in.
	vec3 through = pipe_b - pipe_a;
	float t = clamp(dot(wpos - pipe_a, through) / dot(through, through), 0.0, 1.0);
	if (length(wpos - pipe_a - through * t) < pipe_r) {
		discard;
	}
#endif
	vec3 up = normalize(wnrm);
	float steep = 1.0 - smoothstep(0.55, 0.86, up.y);
	vec2 p = wpos.xz;
	float away = length(VERTEX);
	float px = max(length(dFdx(wpos)), length(dFdy(wpos)));
	float close = 1.0 - smoothstep(0.006, 0.026, px);
	float fine = 1.0 - smoothstep(0.0022, 0.0070, px);      // what is as thin as a straw or a grain is not there further off: it would only flicker
	float nearer = 1.0 - smoothstep(0.02, 0.11, px);
	float grass = max(UV.x, 0.0);
	float mud = max(-UV.x, 0.0);
	float big = wide_noise(p * 0.37);
	float mid = wide_noise(p * 2.3 + 7.0);
	float small = mix(0.5, grain(vec2(p.x * 7.4 + p.y * 5.6, p.y * 7.4 - p.x * 5.6)) * 0.58 + grain(vec2(p.x * 11.7 - p.y * 20.3, p.y * 11.7 + p.x * 20.3)) * 0.42, nearer);

	vec3 col = COLOR.rgb * COLOR.rgb * 2.0;
	// Gravel: stones of every size, a few of them pale. On mud they are pressed down until only some show.
	float grit = 0.5;
	float bed = (1.0 - grass) * (1.0 - 0.72 * smoothstep(0.25, 0.75, mud));
	float near_bump = 1.0 - smoothstep(0.005, 0.020, px);
	float bumpy = small * 0.016 * near_bump + mid * 0.03;
	if (close > 0.0) {
		vec2 q = vec2(p.x + wpos.y * steep, p.y + wpos.y * steep * 0.7);
		vec2 cell = floor(q * 23.0);
		vec2 off = (vec2(wide_hash(cell), wide_hash(cell + 31.0)) - 0.5) * 0.55;
		float r = 0.16 + 0.32 * wide_hash(cell + 57.0) * wide_hash(cell + 91.0);
		float d = length((fract(q * 23.0) - 0.5 - off) * vec2(1.0, 1.25));
		float pebble = 1.0 - smoothstep(r * 0.75, r, d);
		grit = mix(0.5, wide_noise(q * 74.0), fine);
		float tone = wide_hash(cell + 13.0);
		vec3 stone = mix(vec3(0.125, 0.112, 0.098), vec3(0.29, 0.268, 0.234), tone * tone);
		stone = mix(stone, vec3(0.21, 0.125, 0.092), step(0.88, wide_hash(cell + 71.0)));    // a red one now and then
		col = mix(col, stone * (0.8 + 0.4 * grit), pebble * close * bed * 0.75);
		float dome = max(0.0, 1.0 - d * d / max(r * r, 0.0001));
		bumpy += dome * r * 0.022 * bed * (1.0 - smoothstep(0.0020, 0.0060, px)) + grit * 0.0022 * fine;
	}
	col *= 0.80 + 0.28 * small + 0.14 * grit;
	col *= 0.90 + 0.22 * big;

	// The wall: how it was laid down at the end of the ice, and what the rain has done since.
	if (steep > 0.0) {
		float level = wpos.y + 0.9 * wide_noise(p * 0.07) + 0.12 * wide_noise(p * 0.8);
		float layer = wide_noise(vec2(level * 2.6, 3.0)) * 0.6 + wide_noise(vec2(level * 7.5, 9.0)) * 0.4;
		vec3 dark = col * vec3(0.66, 0.60, 0.54);
		vec3 pale = col * vec3(1.26, 1.20, 1.08);
		vec3 rusty = col * vec3(1.16, 0.88, 0.62);
		vec3 wall = mix(dark, pale, smoothstep(0.32, 0.68, layer));
		wall = mix(wall, rusty, smoothstep(0.70, 0.86, wide_noise(vec2(level * 1.7, 21.0))) * 0.8);
		float along = wide_noise(vec2((p.x * up.z - p.y * up.x) * 1.9 + 0.35 * mid, wpos.y * 0.22));
		wall *= 0.80 + 0.36 * along;
		col = mix(col, wall, steep);
		bumpy += steep * (along * 0.10 + layer * 0.06);
	}

	// Last year's grass lies down in all directions. The first green is under it where the sun gets at it.
	if (grass > 0.02) {
		vec2 over = tufts(p, 2.1, vec2(0.0));
		vec2 under = tufts(p, 1.5, vec2(17.3, 5.1));
		float strands = mix(under.x * 0.80, over.x, over.y);
		strands = mix(0.47 + 0.10 * (small - 0.5), strands, 1.0 - smoothstep(0.0040, 0.0130, px));
		vec3 lain = col * (0.78 + 0.50 * strands);
		lain = mix(lain, vec3(0.080, 0.105, 0.034) * (0.7 + 0.6 * strands), 0.55 * smoothstep(0.52, 0.80, mid * 0.5 + big * 0.5));
		float cover = smoothstep(0.25, 0.60, grass + 0.45 * (small - 0.5) + 0.25 * (mid - 0.5));
		col = mix(col, lain, cover);
		bumpy += smoothstep(0.10, 0.80, grass) * (strands * 0.0055 * fine + mid * 0.03 - small * 0.009 * near_bump);
	}

	// Mud that somebody has driven or walked in
	float shine = 0.0;
	if (mud > 0.02) {
		float across = UV2.x;
		float along = UV2.y;
		float churn = small * 0.55 + mid * 0.45;
		if (abs(across) < 20.0) {
			float streak = wide_noise(vec2(across * 8.0 + 0.5 * wide_noise(vec2(along * 0.6, 2.0)), along * 0.42));
			float finer = mix(0.5, wide_noise(vec2(across * 34.0, along * 1.1)), nearer);
			churn = streak * 0.55 + finer * 0.25 + small * 0.20;
			// The blocks of a tyre, where one has gone last and nobody after
			float lane = across + 0.35 * sin(along * 0.11);
			float in_lane = 1.0 - smoothstep(0.085, 0.115, abs(abs(lane) - 0.72));
#ifdef PIPE
			// Nobody has driven down in the ditch. Only the crossing over the pipe has their tracks.
			in_lane *= smoothstep(0.38, 0.55, wpos.y - min(pipe_a.y, pipe_b.y));
#endif
			float blocks = smoothstep(-0.15, 0.25, sin(along * 46.0 + abs(fract(lane * 9.0) - 0.5) * 7.0));
			float left = in_lane * smoothstep(0.45, 0.62, wide_noise(vec2(along * 0.16, 5.0)));
			bumpy += blocks * left * 0.012 * close;
			col *= 1.0 - 0.16 * blocks * left * close;
		} else {
			// Boots: heels and soles, one over the other
			float dents = smoothstep(0.50, 0.72, wide_noise(p * vec2(4.6, 5.3) + 3.0 * wide_noise(p * 1.3)));
			bumpy -= dents * 0.015 * near_bump * mud;
			col *= 1.0 - 0.20 * dents * mud * nearer;
		}
		col *= mix(1.0, 0.70 + 0.62 * churn, mud);
		bumpy += churn * 0.035 * mud * smoothstep(0.02, 0.30, mud) * mix(0.35, 1.0, near_bump);
		shine = mud * smoothstep(0.42, 0.80, wet - 0.62 * churn + 0.22 * (1.0 - big)) * mix(0.55, 1.0, close);
	}
	float damp = clamp(wet * (0.45 + 0.65 * mud) * (1.0 - 0.6 * grass) * (1.0 - 0.45 * steep), 0.0, 1.0);
	// A light, dry crust comes where the sun has been, first on what stands up.
	col *= mix(1.22, 0.62, damp);

	// Old snow
	float hold = UV.y;
	float old = 0.0;
	if (hold > 1.5) {
		float dirty = clamp(hold - 2.0, 0.0, 1.0);
		float crumbs = small * 0.5 + grit * 0.5;
		vec3 ice = vec3(0.63, 0.665, 0.70) * (0.86 + 0.2 * mid);
		ice = mix(ice, vec3(0.115, 0.098, 0.078), smoothstep(0.52, 0.92, dirty * 0.62 + crumbs * 0.32 + 0.16 * mid));
		// The gravel that was ploughed up with it comes to the top as it melts.
		ice = mix(ice, vec3(0.105, 0.092, 0.076), smoothstep(0.64, 0.76, grain(p * 41.0 + wpos.y * 29.0)) * smoothstep(0.35, 0.70, mid + 0.4 * dirty - 0.2) * 0.75 * near_bump);
		old = smoothstep(0.02, 0.10, COLOR.a - 0.5);
		col = ice;
		shine = 0.35 * (1.0 - dirty);
		bumpy = small * 0.030 + mid * 0.07;
		damp = 0.4;
	} else if (hold > 0.3) {
		old = smoothstep(0.47, 0.53, hold + 0.55 * (big - 0.5) + 0.30 * (mid - 0.5) + 0.10 * (small - 0.5));
		vec3 snow = mix(vec3(0.55, 0.60, 0.66), vec3(0.24, 0.215, 0.18), smoothstep(0.52, 0.80, small * 0.6 + mid * 0.4));
		col = mix(col, snow, old);
		shine *= 1.0 - old;
		bumpy = mix(bumpy, small * 0.012 + mid * 0.05, old);
	}

	ALBEDO = col * mix(1.0, COLOR.a, 0.35);
	ROUGHNESS = mix(0.95, 0.30, shine * close);
	SPECULAR = mix(0.12, 0.5, shine);
	NORMAL = normalize(mix(NORMAL, bump(bumpy, NORMAL, VERTEX, 1.0), clamp(1.2 - away / 60.0, 0.0, 1.0)));
	vec3 bent = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 eye = normalize((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz);
	float graze = pow(1.0 - clamp(dot(-eye, bent), 0.0, 1.0), 4.0);
	EMISSION = col * sky_light * (0.60 + 0.40 * bent.y) * COLOR.a + sheen * (0.03 * shine + (0.06 * damp + 0.46 * shine) * graze) * COLOR.a;
}
