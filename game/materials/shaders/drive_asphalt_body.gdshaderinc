// What drive_asphalt.gdshader and drive_asphalt_pit.gdshader have in common.
#include "noise.gdshaderinc"
#include "outside_light.gdshaderinc"

uniform vec3 worn : source_color = vec3(0.30, 0.30, 0.295);
uniform vec3 tar : source_color = vec3(0.13, 0.135, 0.14);
uniform vec3 grit : source_color = vec3(0.50, 0.48, 0.44);
uniform float track_x = 0.72;      // the same car as on the floor inside
uniform float track_centre = 0.15;
#ifdef PIT
uniform vec4 pit = vec4(0.0, 0.0, 0.0, 0.0);  // the middle of the hole and half its size, x and z
#endif
uniform float drive_end = 16.2;    // past this it is the street, and cars go across

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Distance to the nearest border between cells, and a number for the cell.
vec2 cells(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float first = 9.0;
	float second = 9.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = vec2(float(x), float(y));
			vec2 at = c + vec2(wide_hash(i + c), wide_hash(i + c + vec2(317.0, 91.0))) - f;
			float d = dot(at, at);
			if (d < first) {
				second = first;
				first = d;
				id = wide_hash(i + c + vec2(73.0, 811.0));
			} else if (d < second) {
				second = d;
			}
		}
	}
	return vec2(sqrt(second) - sqrt(first), id);
}

void fragment() {
	vec2 p = wpos.xz;
#ifdef PIT
	if (all(lessThan(abs(p - pit.xy), pit.zw))) {
		discard;
	}
#endif
	float away = length(VERTEX);
	// Each stone is only drawn where it is larger than a dot on the screen. Further off it is an even tone.
	float dot_size = max(length(dFdx(p)), length(dFdy(p)));
	float close = (1.0 - smoothstep(5.0, 14.0, away)) * (1.0 - smoothstep(0.006, 0.018, dot_size));
	float big = wide_fbm(p * 0.55);
	float mid = wide_fbm(p * 3.1 + 5.0);
	float fine = wide_noise(p * 70.0);

	bool street = p.y > drive_end;
	float across = street ? abs(abs(p.y - 19.4) - 1.45) : min(abs(p.x - track_centre - track_x), abs(p.x - track_centre + track_x));
	float tracks = 1.0 - smoothstep(0.08, street ? 0.75 : 0.30, across + (mid - 0.5) * 0.12);

	// Cracks follow the cells of the frost, but only where the ground is bad.
	float ground = wide_fbm(p * 0.45 + 21.0);
	float crack = 0.0;
	if (ground > 0.42) {
		vec2 bent = p + 0.35 * vec2(wide_noise(p * 2.3), wide_noise(p * 2.3 + 40.0)) + 0.06 * vec2(wide_noise(p * 14.0), wide_noise(p * 14.0 + 9.0));
		crack = (1.0 - smoothstep(0.004, 0.022, cells(bent * 0.62).x)) * smoothstep(0.42, 0.62, ground);
		if (ground > 0.60) {
			crack = max(crack, (1.0 - smoothstep(0.01, 0.05, cells(bent * 2.6 + 11.0).x)) * smoothstep(0.60, 0.74, ground));
		}
	}
	// One long one, straight across, where the pipe was put down.
	float trench = p.y - 8.35 - 0.10 * p.x - 0.05 * mid;
	float patch_mask = (street ? 0.0 : 1.0) * smoothstep(0.0, 0.03, trench) * (1.0 - smoothstep(0.62, 0.65, trench));
	crack = max(crack * (1.0 - patch_mask), (street ? 0.0 : 1.0) * (1.0 - smoothstep(0.008, 0.02, min(abs(trench), abs(trench - 0.64)))) * 0.8);

	vec3 col = mix(worn, tar, clamp(0.25 + 0.45 * big + patch_mask * 0.45 - 0.2 * mid, 0.0, 1.0));
	// The stones in it show where the tar has gone.
	col *= 0.80 + 0.42 * mix(fine, 0.5, 1.0 - close);

	// Loose grit gathers where no wheel goes.
	float lie = (1.0 - tracks) * smoothstep(0.35, 0.75, mid + big * 0.35) ;
	float grain = lie * 0.22;
	if (close > 0.0 && lie > 0.0) {
		vec2 stone = cells(p * 52.0);
		grain = mix(grain, step(1.0 - 0.34 * lie, stone.y) * smoothstep(0.10, 0.35, stone.x), close);
	}
	col = mix(col, grit * (0.35 + 0.8 * wide_hash(floor(p * 52.0))), grain * 0.7);

	// Meltwater runs from the heaps and stands in the wheel tracks and the hollows.
	float hollow = wide_fbm(p * vec2(0.9, 0.55) + 3.0) + tracks * 0.13;
	float wet = smoothstep(0.44, 0.60, hollow);
	float pool = smoothstep(0.645, 0.685, hollow) * (1.0 - grain * 0.6);
	col *= 1.0 - 0.50 * wet;
	col *= 1.0 - 0.75 * crack;

	// In January it is packed snow, with the asphalt through in the tracks.
	float snow = snow_at(0.42 - tracks * 0.30, 1.0, mid * 0.6 + big * 0.4);
	col = mix(col, snow_colour * (0.72 + 0.25 * mid), snow);
	wet *= 1.0 - snow;
	pool *= 1.0 - snow;

	float h = haze_at(away);
	ALBEDO = col * (1.0 - h);
	ROUGHNESS = mix(mix(0.93, 0.62, wet), 0.24, pool);
	SPECULAR = 0.5;
	float height = (fine * 0.0016 + grain * 0.004) * close * (1.0 - pool) + mid * 0.004 * (1.0 - pool) - crack * 0.006;
	vec3 flat_normal = NORMAL;
	NORMAL = bump(height, NORMAL, VERTEX, 1.0);
	// The sky in the water. There is nothing else to mirror it with out here.
	float glance = pow(1.0 - clamp(dot(flat_normal, VIEW), 0.0, 1.0), 5.0);
	EMISSION = (col * sky_light + haze * (0.03 + 0.75 * glance) * (pool * 0.9 + wet * 0.12)) * (1.0 - h) + haze * h;
}
