shader_type spatial;
// Green linoleum from 1971 that is polished every day between twelve and two. The window at the end of the corridor lies
// in it: that picture is worked out here, because the corridor is straight and nothing stands in the way of it. World
// space: the numbers are those of tools/godot/build_sippbacken.gd. `kitchen` is the washable floor from 1996.
#include "noise.gdshaderinc"

uniform vec3 base : source_color = vec3(0.392, 0.427, 0.357);
uniform vec3 vein : source_color = vec3(0.275, 0.310, 0.262);
uniform float kitchen = 0.0;
uniform float shabby = 0.0;
// What the end window shows, and where it is: middle x, half its width, lowest and highest y, and its z.
uniform vec3 window_light = vec3(0.0);
uniform vec4 window_at = vec4(0.0, 0.66, 0.74, 2.12);
uniform float window_z = -14.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float to_line(vec2 p, vec2 a, vec2 b) {
	vec2 d = b - a;
	return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0));
}

// Rubber from a heel or a small wheel: a short bent stroke, none like another.
float heels(vec2 p, float grid, float chance) {
	vec2 c = floor(p / grid);
	float a = hash21(c + 5.0) * 6.2831;
	vec2 at = (c + 0.25 + 0.5 * vec2(hash21(c + 1.0), hash21(c + 2.0))) * grid;
	vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * (p - at);
	q.y += q.x * q.x * 5.0;
	float len = 0.012 + 0.045 * hash21(c + 3.0);
	return step(hash21(c + 4.0), chance) * (1.0 - smoothstep(0.0012, 0.0030, abs(q.y))) * (1.0 - smoothstep(len * 0.6, len, abs(q.x))) * (0.5 + 0.5 * hash21(c + 6.0));
}

// The machine goes in half circles from side to side, and they overlap.
float swirl(vec2 p) {
	float lane = p.y / 0.31;
	float sum = 0.0;
	for (int i = 0; i < 2; i++) {
		float row = floor(lane) + float(i);
		vec2 mid = vec2(0.22 * (mod(row, 2.0) * 2.0 - 1.0) + 0.10 * (hash21(vec2(row, 3.0)) - 0.5), row * 0.31);
		float r = length(p - mid);
		sum += (0.5 + 0.5 * sin(r * 190.0 + 7.0 * hash21(vec2(row, 8.0)))) * smoothstep(0.55, 0.40, r) * smoothstep(0.02, 0.10, r);
	}
	return sum * 0.5;
}

void fragment() {
	vec2 p = wpos.xz;
	float away = length(VERTEX);
	float near = 1.0 - smoothstep(1.8, 5.0, away);
	float big = fbm(p * 1.1);
	float mid = fbm(p * 5.5 + 2.0);
	// The marbling runs along the sheet, and the sheets run along the corridor.
	float marble = fbm(vec2(p.x * 46.0 + fbm(p * 17.0) * 8.0, p.y * 19.0 + fbm(p * 11.0 + 5.0) * 6.0));
	float fine = mix(0.5, fbm(p * 120.0), near);
	vec3 col = mix(base, vein, smoothstep(0.44, 0.74, marble) * 0.55);
	col = mix(col, base * 1.42 + vec3(0.03, 0.03, 0.01), smoothstep(0.52, 0.24, marble) * 0.30);
	if (kitchen > 0.5) {
		float chip = mix(0.5, vnoise(p * 170.0), near);
		col = mix(base, mix(vein, vec3(0.45, 0.40, 0.31), step(0.5, hash21(floor(p * 170.0)))), smoothstep(0.60, 0.80, chip) * 0.6);
	}
	col *= 0.90 + 0.16 * big + 0.06 * fine;

	// Where they walk. The wax is gone at each door, and there is a way down the middle that is wider than a person.
	float path = min(to_line(p, vec2(0.0, 6.2), vec2(0.0, -13.2)) - 0.10, to_line(p, vec2(0.1, 5.0), vec2(-2.4, 5.0)));
	path = min(path, min(to_line(p, vec2(0.2, 3.2), vec2(3.9, 2.8)), to_line(p, vec2(3.9, 2.8), vec2(4.2, 0.2))));
	path = min(path, min(to_line(p, vec2(0.1, 1.4), vec2(-2.4, 1.4)), to_line(p, vec2(0.3, 3.4), vec2(2.55, 2.1))));
	path = min(path, min(to_line(p, vec2(-2.4, 5.0), vec2(-4.8, 5.2)), to_line(p, vec2(-2.4, 5.0), vec2(-3.6, 7.2))));
	float worn = (1.0 - smoothstep(0.12, 0.62, path + (mid - 0.5) * 0.34)) * (1.0 - shabby);
	col = mix(col, col * 1.10 + vec3(0.030, 0.028, 0.020), worn * 0.55);

	// The sheets are two metres wide and welded. The thread has gone darker than the rest.
	float weld = 1.0 - smoothstep(0.0014, 0.0032, min(abs(p.x - 0.86), abs(abs(p.x - 0.86) - 2.0)));
	col = mix(col, vein * 0.60, weld * 0.55 * (1.0 - kitchen));
	float marks = clamp(heels(p, 0.29, 0.12 + worn * 0.24) + heels(p + 7.7, 0.23, 0.08 + worn * 0.20), 0.0, 1.0);
	col = mix(col, vec3(0.018, 0.016, 0.014), marks * 0.45);
	// Old wax goes brown along the walls of the corridor, where the machine does not reach.
	float edge = 0.0;
	if (p.y < 2.1 && abs(p.x) < 1.12) {
		edge = 1.0 - smoothstep(0.012, 0.10, 1.10 - abs(p.x) + (mid - 0.5) * 0.06);
		col = mix(col, vec3(0.050, 0.036, 0.017), edge * 0.42);
	}
	if (shabby > 0.0) {
		float stain = smoothstep(0.48, 0.60, fbm(p * 4.0 + 9.0));
		col = mix(col, col * 0.55, stain * 0.6);
		col = mix(col, vec3(0.20, 0.185, 0.155), smoothstep(0.35, 0.8, big) * 0.5);
	}

	// How shiny: the swirls of the machine, less where feet go, nothing at all where a door scrapes.
	float machine = swirl(p) * (1.0 - kitchen) * (1.0 - shabby);
	float rough = 0.21 + 0.10 * mid + 0.10 * machine * near + worn * 0.10 + edge * 0.25 + kitchen * 0.16 + shabby * 0.45 + marks * 0.15;
	ALBEDO = col;
	ROUGHNESS = clamp(rough, 0.12, 1.0);
	SPECULAR = 0.45;
	float height = big * 0.0008 + marble * 0.00006 - weld * 0.0004 + machine * 0.00003 * near;
	vec3 n = bump(height, NORMAL, VERTEX, 1.0);
	NORMAL = n;

	// The window. The eye is thrown back up from here and meets the end wall somewhere: how much of what it sees there is glass?
	vec3 to_eye = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 way = reflect(-to_eye, normalize(mix(vec3(0.0, 1.0, 0.0), wn, 0.6)));
	if (way.z < -0.02 && wpos.z > window_z) {
		float far = (window_z - wpos.z) / way.z;
		vec3 hit = wpos + way * far;
		// It is thrown out more up and down than sideways, the longer the farther away it is.
		float soft_y = 0.05 + far * (0.03 + 0.22 * rough);
		float soft_x = 0.03 + far * (0.008 + 0.055 * rough);
		float in_y = smoothstep(window_at.z - soft_y, window_at.z + soft_y, hit.y) * (1.0 - smoothstep(window_at.w - soft_y, window_at.w + soft_y, hit.y));
		float in_x = smoothstep(-soft_x, soft_x, window_at.y - abs(hit.x - window_at.x));
		// Two casements and a post between them, as long as it is near enough to tell.
		float post = 1.0 - (1.0 - smoothstep(0.03, 0.03 + soft_x, abs(hit.x - window_at.x))) * 0.8 * exp(-soft_x * 9.0);
		float grazing = pow(1.0 - clamp(to_eye.y, 0.0, 1.0), 5.0);
		float gives = 0.035 + 0.75 * grazing;
		EMISSION = window_light * in_y * in_x * post * gives * (1.0 - 0.45 * worn * mid * 1.6) * (0.82 + 0.36 * machine) * (1.0 - edge * 0.7) * (1.0 - shabby);
	}
}
