shader_type canvas_item;
// An X-ray picture of back teeth, upper and lower, as a dentist looks at it: enamel is nearly white, the bone is grey and
// grained, and air is black. With `pale` at 1 the machine is set wrong: nothing in it is black any more.

uniform float pale : hint_range(0.0, 1.0) = 0.0;
uniform float number = 0.0;      // which of the pictures
uniform float aspect = 1.4;

float rnd(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7)) + number * 17.3) * 43758.5453);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(rnd(i), rnd(i + vec2(1, 0)), f.x), mix(rnd(i + vec2(0, 1)), rnd(i + vec2(1, 1)), f.x), f.y);
}

// Thin bright walls with darker rooms between them, as the bone has. Each layer is turned, so that no grid shows.
float web(vec2 p, float turn) {
	vec2 q = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * p;
	q += 0.55 * vec2(vn(q * 0.7 + 9.1), vn(q * 0.7 + 31.7));
	return 1.0 - abs(2.0 * vn(q) - 1.0);
}

float box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

float near(float a, float b, float k) {
	float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
	return mix(b, a, h) - k * h * (1.0 - h);
}

// One tooth with its crown towards y = 0 and its roots upwards. Returns how light it is, or -1 beside it.
float tooth(vec2 p, float wide, float roots, float seed, float filled, float hole) {
	float bite = 0.010 * sin(p.x / wide * 7.0 + seed);
	float crown = box(p - vec2(0.0, 0.105), vec2(wide * (0.88 + 0.12 * smoothstep(0.02, 0.10, p.y)), 0.085 + bite), 0.035);
	float d = crown;
	for (float i = 0.0; i < 2.0; i += 1.0) {
		if (i >= roots) {
			break;
		}
		float side = roots > 1.5 ? i * 2.0 - 1.0 : 0.0;
		float lean = side * (wide * 0.50 + 0.05 * (p.y - 0.18)) + 0.02 * sin(seed * 3.0 + p.y * 9.0);
		float thick = mix(wide * (roots > 1.5 ? 0.42 : 0.66), 0.012, smoothstep(0.15, 0.50, p.y));
		float root = max(abs(p.x - lean) - thick, max(0.14 - p.y, p.y - 0.47));
		d = near(d, root, 0.03);
	}
	if (d > 0.006) {
		return -1.0;
	}
	float edge = 1.0 - smoothstep(-0.006, 0.006, d);
	// The cap of enamel is thick over the bite and thins out at the neck.
	float cap = (1.0 - smoothstep(0.14, 0.20, p.y)) * smoothstep(-0.030, -0.012, d + 0.014 * smoothstep(0.05, 0.16, p.y));
	float light = 0.50 + 0.10 * smoothstep(0.0, -0.05, d) + 0.30 * cap;
	// The room for the nerve, and the thin way down each root.
	float pulp = box(p - vec2(0.0, 0.135), vec2(wide * 0.34, 0.022), 0.018);
	for (float i = 0.0; i < 2.0; i += 1.0) {
		if (i >= roots) {
			break;
		}
		float side = roots > 1.5 ? i * 2.0 - 1.0 : 0.0;
		float lean = side * (wide * 0.50 + 0.05 * (p.y - 0.18)) * smoothstep(0.12, 0.20, p.y) + 0.02 * sin(seed * 3.0 + p.y * 9.0);
		pulp = min(pulp, max(abs(p.x - lean) - 0.007, max(0.13 - p.y, p.y - 0.44)));
	}
	light -= 0.24 * (1.0 - smoothstep(-0.004, 0.008, pulp));
	if (filled > 0.5) {
		float metal = box(p - vec2(wide * 0.12, 0.052), vec2(wide * 0.44, 0.026 + 0.008 * sin(p.x * 60.0 + seed)), 0.012);
		light = mix(light, 0.99, 1.0 - smoothstep(-0.003, 0.004, metal));
	}
	if (hole > 0.5) {
		float decay = length((p - vec2(wide * 0.80, 0.112)) * vec2(1.0, 0.85)) - 0.030 - 0.008 * vn(p * 60.0);
		light -= 0.30 * (1.0 - smoothstep(-0.012, 0.012, decay));
	}
	return light * edge;
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * aspect, UV.y - 0.5);
	float turn = 0.03 * sin(number * 2.1);
	p = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * p;
	p.x += 0.06 * sin(number * 5.3);
	float bent = 0.03 * p.x * p.x;
	float light = 0.0;
	for (int row = 0; row < 2; row++) {
		float way = row == 0 ? -1.0 : 1.0;
		vec2 q = vec2(p.x + 0.045 * way, p.y * way - 0.012 - bent * way);
		// Bone begins under the necks, higher between two teeth.
		float line = 0.235 + 0.014 * sin(q.x * 22.0 + number) + 0.010 * vn(vec2(q.x * 14.0, number));
		float spongy = 0.27 + 0.10 * web(q * vec2(40.0, 27.0), 0.5) + 0.08 * web(q * vec2(66.0, 49.0), 1.9) + 0.05 * web(q * 118.0, 2.7) + 0.05 * vn(q * 9.0);
		light = max(light, smoothstep(line, line + 0.025, q.y) * spongy);
		light = max(light, 0.075 * smoothstep(0.10, 0.30, q.y));
		float at = -0.78;
		for (int i = 0; i < 6; i++) {
			float seed = float(i) + number * 7.0 + float(row) * 3.0;
			float wide = (i < 2 ? 0.088 : 0.138) * (0.94 + 0.12 * fract(sin(seed * 12.9) * 437.5));
			at += wide;
			float filled = step(0.58, fract(sin(seed * 78.2) * 911.3));
			float hole = (row == 1 && i == 3 && mod(number, 4.0) < 0.5) ? 1.0 : 0.0;
			float one = tooth(q - vec2(at, 0.006 * sin(seed * 4.0)), wide, i < 2 ? 1.0 : 2.0, seed, filled, hole);
			light = max(light, one);
			at += wide + 0.004;
		}
	}
	// The film's own grain, and a corner that was bent in the mouth.
	light += (vn(UV * vec2(420.0, 300.0)) - 0.5) * 0.035;
	light *= 1.0 - 0.25 * smoothstep(0.42, 0.56, length(vec2(UV.x - 0.02, UV.y - 0.98)) < 0.10 ? 0.5 : 0.0);
	light = clamp(light, 0.0, 1.0);
	light = mix(pow(light, 1.15), 0.47 + 0.24 * light, pale);
	COLOR = vec4(vec3(0.965, 0.985, 1.0) * light, 1.0);
}
