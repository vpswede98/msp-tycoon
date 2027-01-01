shader_type spatial;
// Everything that was carried or driven to the race: cars, the caravan, the horse box, the kiosk, poles and planks. One material, so
// that a car is one draw. Its colours come with the corners of the model (tools/blender/race_kit.py): red, green and blue as the
// eye counts them, and in the fourth number what it is made of.
// Veneer is wood too, with a smaller fraction after the 3.
//   0 cloth, card, dirt   1 satin paint, plastic   2 car paint, times `paint`   3 wood   4 rubber   5 bare steel   6 rusty iron   7 a lamp, times `glow`
// UV is the grain of wood, or else how high over the ground it is and whether mud gets there.
// `mud` is how much of the day has been driven: 0 washed yesterday, 1 after the final.
#include "noise.gdshaderinc"

instance uniform vec3 paint : source_color = vec3(1.0);
instance uniform float mud : hint_range(0.0, 1.0) = 0.0;
instance uniform float glow : hint_range(0.0, 4.0) = 0.0;
uniform vec3 mud_wet : source_color = vec3(0.265, 0.205, 0.140);
uniform vec3 mud_dry : source_color = vec3(0.520, 0.440, 0.320);
uniform vec3 rust : source_color = vec3(0.36, 0.19, 0.11);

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
	float big = fbm3(lpos * 3.1 + 11.0);
	float mid = away < 14.0 ? fbm3(lpos * 19.0) : 0.47;
	float fine = away < 5.0 ? vnoise3(lpos * 160.0) : 0.5;
	float rough = 0.90;
	float metal = 0.0;
	float height = 0.0;
	float high = UV.x;
	float dirty = 1.0 - UV.y;       // on its way here the picture is turned over
	// How much of the thing one point of the picture covers. Whatever is drawn finer than that is drawn softer instead.
	float px = max(length(dFdx(lpos)), length(dFdy(lpos)));
	vec3 col = base * (0.92 + 0.16 * big);
	if (kind == 0) {
		col *= 0.90 + 0.20 * fine;
	} else if (kind == 1) {
		rough = 0.52 + (mid - 0.5) * 0.35;
	} else if (kind == 2) {
		col *= paint;
		// Paint that has stood outside: dull on top, and gone in chips along what it drives into.
		float dull = 0.35 * smoothstep(0.35, 0.65, big) + 0.35 * smoothstep(0.2, 0.9, wnrm.y);
		col = mix(col, vec3(dot(col, vec3(0.3, 0.5, 0.2))) * 1.15, dull * 0.28);
		rough = 0.27 + dull * 0.40 + mid * 0.10;
		float chip = smoothstep(0.700, 0.715 + px * 14.0, mid * 0.72 + fine * 0.16 + 0.14 * (1.0 - smoothstep(0.25, 0.75, high)));
		col = mix(col, rust * (0.6 + 0.8 * fine), chip);
		rough = mix(rough, 0.9, chip);
	} else if (kind == 3) {
		high = lpos.y;
		dirty = 1.0;
		float g;
		if (fract(COLOR.a * 8.0) < 0.35) {
			// Veneer: straight, fine and quiet, with a darker band here and there, and varnish over it.
			float line_ = fbm(vec2(UV.x * 1.3, UV.y * 170.0));
			float band = vnoise(vec2(UV.x * 0.45, UV.y * 13.0));
			g = mix(0.5, line_ * 0.62 + band * 0.38, 1.0 - smoothstep(3.0, 8.0, away));
			col = base * mix(1.17, 0.80, g);
			rough = 0.44 + 0.16 * mid;
		} else {
			float streak = fbm(vec2(UV.x * 2.2, UV.y * 95.0));
			float ring = 0.5 + 0.5 * sin((UV.y * 42.0 + fbm(vec2(UV.x * 1.1, UV.y * 7.0)) * 9.0) * 6.2831);
			g = clamp(streak * 0.62 + ring * 0.26, 0.0, 1.0);
			col = base * mix(1.22, 0.62, away < 9.0 ? g : 0.5);
			rough = 0.80;
			height = away < 4.0 ? g * 0.0004 : 0.0;
		}
	} else if (kind == 4) {
		rough = 0.86;
		col *= 0.8 + 0.4 * mid;
	} else if (kind == 5) {
		metal = 0.75;
		float old = smoothstep(0.42, 0.70, mid);
		rough = 0.34 + old * 0.26;
		col = mix(base, base * vec3(0.66, 0.60, 0.55), old * 0.5);
	} else if (kind == 6) {
		col = mix(base, rust * (0.5 + 0.9 * fine), smoothstep(0.40, 0.52, mid));
		rough = 0.88;
		height = fine * 0.0002;
	} else {
		rough = 0.22;
		EMISSION = base * glow * 2.2;
	}
	// What the wheels threw up: a film of dust as high as the car has driven, thick along the sills, and between them drops, fewer and
	// fewer the higher one looks and drawn out along the car, since it was moving.
	if (kind == 4) {
		high = 0.12 + 0.10 * mid;       // a tyre is as dirty all the way round
	}
	float line = mix(0.0, 1.05, mud);
	float on = smoothstep(0.02, 0.25, mud);
	float film = 1.0 - smoothstep(line * 0.35, line + 0.30, high + (big - 0.5) * 0.45);
	float thick = 1.0 - smoothstep(line * 0.46 - 0.05, line * 0.46 + 0.16, high + (big - 0.5) * 0.30 + (mid - 0.5) * 0.22);
	float share = clamp(1.0 - high / (line + 0.42), 0.0, 1.0);
	float drops = 0.22 * share * share;
	if (away < 16.0) {
		float small = vnoise3(lpos * vec3(83.0, 71.0, 36.0));
		float large = vnoise3(lpos * vec3(29.0, 25.0, 12.0) + 7.0);
		float seen = max(smoothstep(0.0, 0.10 + px * 60.0, small - mix(0.96, 0.66, share)), smoothstep(0.0, 0.07 + px * 22.0, large - mix(1.02, 0.74, share)));
		drops = mix(seen, drops, smoothstep(9.0, 16.0, away));
	}
	float over = max(max(film * 0.42, thick * 0.93), drops * 0.88) * on * dirty;
	if (kind == 3) {
		// Wood drinks it. Trodden in along the grain and worn thin again, with no edge to it.
		float along = away < 9.0 ? fbm(vec2(UV.x * 5.0, UV.y * 30.0)) : 0.47;
		over = smoothstep(0.30, 0.95, (0.30 * film + 0.70 * thick) * (0.25 + 0.65 * big + 0.45 * along)) * 0.86 * on;
	}
	// Dust that has come down on what lies flat.
	over = max(over, smoothstep(0.60, 0.98, wnrm.y) * (0.06 + 0.26 * mud) * (0.7 + 0.6 * big) * dirty);
	float dry = clamp(1.0 - thick * 0.75 + (big - 0.5) * 0.5, 0.0, 1.0);
	vec3 clay = mix(mud_wet, mud_dry, dry) * (0.86 + 0.28 * fine);
	ALBEDO = mix(col, clay, over);
	EMISSION *= 1.0 - 0.7 * over;
	METALLIC = metal * (1.0 - over);
	ROUGHNESS = clamp(mix(rough, mix(0.52, 0.95, dry), over), 0.12, 1.0);
	// The drops only stand out from the paint when one is close to it, and what is far off lies flat, a little at a time.
	float clod = max(thick * 0.93, drops * (1.0 - smoothstep(1.2, 2.6, away)));
	height += clod * on * dirty * (0.4 + mid) * 0.0011 * (1.0 - smoothstep(3.5, 6.0, away));
	// Never inside an `if`: bump() asks how much the height changes from one point to the next, and where only some of four neighbours
	// come in here, the answer is anything at all. That drew a black line round every drop.
	NORMAL = bump(height, NORMAL, VERTEX, 1.0);
}
