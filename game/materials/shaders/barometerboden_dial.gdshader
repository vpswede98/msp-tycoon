shader_type spatial;
// Every dial in the packing room at Barometerboden: one material, so that thirty clocks and nine glasses share it. Which dial it is
// comes in the red of the corners of the model, eight steps for each (tools/blender/baro_kit.py, `dial`). The figures are strokes, as
// whoever painted them made them, and they are sharp from any distance.
//   0 station  1 regulator  2 cuckoo  3 kitchen  4 ship  5 electric  6 painted wood  7 mantel  8 paper, eight sides  9 tall
//   10 barometer  11 hygrometer
#include "noise.gdshaderinc"

instance uniform vec3 tint : source_color = vec3(1.0);     // the colour of a kitchen clock, on its ring
instance uniform float age = 0.35;                         // how yellow it has gone
varying flat int style;

const float TURN = 6.2831853;
// I is 1, V is 2, X is 3. Four signs for each hour, and four is IIII as on a clock.
const int ROMAN[48] = { 1,0,0,0, 1,1,0,0, 1,1,1,0, 1,1,1,1, 2,0,0,0, 2,1,0,0, 2,1,1,0, 2,1,1,1, 1,3,0,0, 3,0,0,0, 3,1,0,0, 3,1,1,0 };
const float WIDE[4] = { 0.0, 0.27, 0.62, 0.62 };

void vertex() {
	style = int(COLOR.r * 255.0 / 8.0 + 0.5);
}

float line_to(vec2 p, vec2 a, vec2 b) {
	vec2 d = b - a;
	return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0));
}

// How far it is to the ink of a Roman number of height 1, with its foot at y 0 and its middle at x 0.
float roman(int hour, vec2 q, float bold) {
	int first = (hour - 1) * 4;
	float all = 0.0;
	for (int i = 0; i < 4; i++) {
		all += WIDE[ROMAN[first + i]];
	}
	float x = -all * 0.5;
	float d = 1.0;
	for (int i = 0; i < 4; i++) {
		int sign_is = ROMAN[first + i];
		float w = WIDE[sign_is];
		float m = x + w * 0.5;
		if (sign_is == 1) {
			d = min(d, line_to(q, vec2(m, 0.02), vec2(m, 0.98)) - 0.060 * bold);
		} else if (sign_is == 2) {
			d = min(d, min(line_to(q, vec2(m - 0.21, 0.98), vec2(m, 0.02)) - 0.060 * bold, line_to(q, vec2(m + 0.21, 0.98), vec2(m, 0.02)) - 0.022 * bold));
		} else if (sign_is == 3) {
			d = min(d, min(line_to(q, vec2(m - 0.21, 0.98), vec2(m + 0.21, 0.02)) - 0.060 * bold, line_to(q, vec2(m + 0.21, 0.98), vec2(m - 0.21, 0.02)) - 0.022 * bold));
		}
		x += w;
	}
	// The small feet, above and below.
	d = min(d, max(abs(q.x) - all * 0.5 + 0.02, min(abs(q.y), abs(q.y - 1.0)) - 0.018 * bold));
	return d;
}

float bow(vec2 p, vec2 c, float r) {
	return abs(length(p - c) - r);
}

// The middle line of a figure, 0.6 wide and 1 high.
float figure(int n, vec2 p) {
	float d = 1.0;
	if (n == 0) { d = abs(line_to(p, vec2(0.3, 0.29), vec2(0.3, 0.71)) - 0.27); }
	else if (n == 1) { d = min(line_to(p, vec2(0.34, 0.0), vec2(0.34, 1.0)), line_to(p, vec2(0.34, 1.0), vec2(0.13, 0.80))); }
	else if (n == 2) {
		d = p.y > 0.72 - 0.35 * (p.x - 0.30) || (p.x > 0.5 && p.y > 0.5) ? bow(p, vec2(0.30, 0.72), 0.26) : 1.0;
		d = min(d, min(line_to(p, vec2(0.525, 0.60), vec2(0.04, 0.0)), line_to(p, vec2(0.04, 0.0), vec2(0.58, 0.0))));
	}
	else if (n == 3) { d = min(p.x > 0.20 || p.y > 0.86 ? bow(p, vec2(0.27, 0.76), 0.235) : 1.0, p.x > 0.20 || p.y < 0.16 ? bow(p, vec2(0.27, 0.27), 0.27) : 1.0); }
	else if (n == 4) { d = min(line_to(p, vec2(0.43, 0.0), vec2(0.43, 1.0)), min(line_to(p, vec2(0.43, 1.0), vec2(0.02, 0.28)), line_to(p, vec2(0.02, 0.28), vec2(0.60, 0.28)))); }
	else if (n == 5) {
		d = min(line_to(p, vec2(0.12, 1.0), vec2(0.53, 1.0)), line_to(p, vec2(0.12, 1.0), vec2(0.09, 0.54)));
		d = min(d, p.x > 0.10 || p.y < 0.16 ? bow(p, vec2(0.28, 0.31), 0.30) : 1.0);
	}
	else if (n == 6) { d = min(bow(p, vec2(0.30, 0.28), 0.27), line_to(p, vec2(0.045, 0.36), vec2(0.42, 1.0))); }
	else if (n == 7) { d = min(line_to(p, vec2(0.03, 1.0), vec2(0.57, 1.0)), line_to(p, vec2(0.57, 1.0), vec2(0.20, 0.0))); }
	else if (n == 8) { d = min(bow(p, vec2(0.30, 0.76), 0.225), bow(p, vec2(0.30, 0.27), 0.265)); }
	else if (n == 9) { d = min(bow(p, vec2(0.30, 0.72), 0.27), line_to(p, vec2(0.555, 0.64), vec2(0.18, 0.0))); }
	return d;
}

// A number up to 999 round its middle.
float number(int n, vec2 q, float gap) {
	int many = n > 99 ? 3 : (n > 9 ? 2 : 1);
	float all = float(many) * 0.6 + float(many - 1) * gap;
	float d = 1.0;
	int rest = n;
	for (int i = many - 1; i >= 0; i--) {
		float x = q.x + all * 0.5 - float(i) * (0.6 + gap);
		d = min(d, figure(rest % 10, vec2(x, q.y + 0.5)));
		rest /= 10;
	}
	return d;
}

// How far round it is to the nearest of `many` marks, in the same measure as r.
float mark(float a, float r, float many) {
	return abs(fract(a * many + 0.5) - 0.5) / many * TURN * r;
}

void fragment() {
	vec2 p = vec2(UV.x - 0.5, 0.5 - UV.y) * 2.0;
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	float r = length(p);
	float a = fract(atan(p.x, p.y) / TURN + 1.0);       // 0 at twelve, and round with the clock
	int hour = int(floor(a * 12.0 + 0.5));
	hour = hour == 0 ? 12 : hour;
	float at_hour = float(hour) / 12.0 * TURN;
	vec2 way = vec2(sin(at_hour), cos(at_hour));
	vec3 face = vec3(0.78, 0.76, 0.69);
	vec3 ink = vec3(0.022, 0.020, 0.018);
	float dark = 1.0;       // how far it is to what is printed
	float red = 1.0;
	float rough = 0.13;
	float metal = 0.0;
	vec3 second_ink = vec3(0.42, 0.045, 0.030);

	if (style == 0) {
		float five = mark(a, r, 12.0);
		dark = max(five - 0.030, max(0.66 - r, r - 0.90));
		dark = min(dark, max(mark(a, r, 4.0) - 0.040, max(0.58 - r, r - 0.90)));
		dark = min(dark, max(mark(a, r, 60.0) - 0.010, max(0.83 - r, r - 0.90)));
	} else if (style == 1 || style == 8 || style == 9 || style == 6) {
		float foot = style == 8 ? 0.55 : 0.56;
		float high = style == 8 ? 0.27 : 0.24;
		// Romans stand with their feet to the middle.
		vec2 q = vec2(dot(p, vec2(way.y, -way.x)), dot(p, way));
		dark = roman(hour, vec2(q.x, q.y - foot) / high, style == 8 ? 1.35 : 1.05) * high;
		dark = min(dark, max(mark(a, r, 60.0) - 0.006, max(0.865 - r, r - 0.915)));
		dark = min(dark, abs(r - 0.865) - 0.003);
		dark = min(dark, abs(r - 0.915) - 0.003);
		if (style == 9) {
			int minute = hour * 5;
			dark = min(dark, number(minute, (p - way * 0.955) / 0.052, 0.25) * 0.052 - 0.0060);
		}
		if (style == 1) {
			dark = min(dark, abs(r - 0.47) - 0.004);
			face = r < 0.47 ? vec3(0.74, 0.715, 0.64) : vec3(0.79, 0.77, 0.70);
		}
		if (style == 6) {
			// Two sprays of roses under the middle, by somebody who had done four hundred of them.
			vec2 f = vec2(abs(p.x) - 0.17, p.y + 0.20);
			red = length(f) - 0.050;
			red = min(red, length(f - vec2(0.075, 0.045)) - 0.030);
			red = min(red, length(f - vec2(-0.072, -0.040)) - 0.034);
		}
		if (style == 8) {
			face = vec3(0.70, 0.66, 0.53);
			rough = 0.20;
		}
	} else if (style == 2) {
		face = vec3(0.060, 0.032, 0.017) * (0.7 + 0.6 * fbm(p * vec2(3.0, 40.0)));
		ink = vec3(0.66, 0.61, 0.48);
		vec2 q = vec2(dot(p, vec2(way.y, -way.x)), dot(p, way));
		dark = roman(hour, vec2(q.x, q.y - 0.60) / 0.27, 1.25) * 0.27;
		rough = 0.5;
	} else if (style == 3) {
		face = vec3(0.77, 0.745, 0.655);
		dark = number(hour, (p - way * 0.655) / 0.205, 0.18) * 0.205 - 0.018;
		dark = min(dark, max(mark(a, r, 60.0) - 0.006, max(0.855 - r, r - 0.895)));
		dark = min(dark, max(mark(a, r, 12.0) - 0.013, max(0.845 - r, r - 0.90)));
		ink = mix(vec3(0.030, 0.028, 0.026), tint * 0.35, 0.55);
	} else if (style == 4) {
		dark = number(hour, (p - way * 0.625) / 0.175, 0.16) * 0.175 - 0.0175;
		dark = min(dark, max(mark(a, r, 60.0) - 0.005, max(0.85 - r, r - 0.93)));
		dark = min(dark, max(mark(a, r, 12.0) - 0.014, max(0.82 - r, r - 0.93)));
		dark = min(dark, number(hour + 12, (p - way * 0.415) / 0.070, 0.18) * 0.070 - 0.0065);
		// Three minutes twice an hour when a ship is to be silent and listen, and three more for the telephone.
		float fan = max(0.05 - r, r - 0.85);
		float quiet = min(abs(a - 0.275), abs(a - 0.775));
		float phone = min(abs(fract(a + 0.475) - 0.5), abs(a - 0.525));
		if (age > 0.5) {
			face = mix(face, vec3(0.62, 0.23, 0.18), step(quiet, 0.025) * step(fan, 0.0) * 0.75);
			face = mix(face, vec3(0.25, 0.42, 0.28), step(phone, 0.025) * step(fan, 0.0) * 0.70);
		}
	} else if (style == 5) {
		face = vec3(0.74, 0.74, 0.70);
		dark = max(mark(a, r, 12.0) - 0.011, max(0.68 - r, r - 0.90));
		dark = min(dark, max(mark(a, r, 4.0) - 0.019, max(0.64 - r, r - 0.90)));
		dark = min(dark, max(mark(a, r, 60.0) - 0.0045, max(0.86 - r, r - 0.90)));
	} else if (style == 7) {
		face = vec3(0.66, 0.60, 0.44) * (0.90 + 0.10 * sin(r * 230.0) * (1.0 - smoothstep(0.004, 0.012, px)));
		metal = 0.35;
		rough = 0.30;
		dark = number(hour, (p - way * 0.70) / 0.185, 0.14) * 0.185 - 0.012;
		dark = min(dark, abs(r - 0.52) - 0.004);
		dark = min(dark, max(mark(a, r, 60.0) - 0.006, max(0.88 - r, r - 0.93)));
	} else if (style == 10) {
		// 720 to 790 millimetres, seven eighths of the way round.
		face = vec3(0.72, 0.70, 0.62);
		rough = 0.18;
		float along = fract(a + 0.5) - 0.0625;
		float on = step(0.0, along) * step(along, 0.875);
		float mm = along / 0.875 * 70.0;
		dark = max(abs(fract(mm + 0.5) - 0.5) / 70.0 * 0.875 * TURN * r - 0.005, max(0.80 - r, r - 0.86));
		dark = min(dark, max(abs(fract(mm / 10.0 + 0.5) - 0.5) / 7.0 * 0.875 * TURN * r - 0.011, max(0.76 - r, r - 0.88)));
		int ten = int(floor(mm / 10.0 + 0.5));
		float at = (float(ten) / 7.0 * 0.875 + 0.0625 - 0.5) * TURN;
		dark = min(dark, number(72 + ten, (p - vec2(sin(at), cos(at)) * 0.655) / 0.115, 0.16) * 0.115 - 0.0105);
		dark = min(dark, abs(r - 0.83) - 0.003);
		dark = on > 0.5 ? dark : 1.0;
	} else {
		face = vec3(0.70, 0.71, 0.67);
		float along = fract(a + 0.5) - 0.125;
		float on = step(0.0, along) * step(along, 0.75);
		float part = along / 0.75 * 100.0;
		dark = max(abs(fract(part / 2.0 + 0.5) - 0.5) / 50.0 * 0.75 * TURN * r - 0.005, max(0.80 - r, r - 0.87));
		dark = min(dark, max(abs(fract(part / 10.0 + 0.5) - 0.5) / 10.0 * 0.75 * TURN * r - 0.012, max(0.74 - r, r - 0.88)));
		int twenty = int(floor(part / 20.0 + 0.5));
		float at = (float(twenty) / 5.0 * 0.75 + 0.125 - 0.5) * TURN;
		dark = min(dark, number(twenty * 20, (p - vec2(sin(at), cos(at)) * 0.60) / 0.15, 0.14) * 0.15 - 0.014);
		dark = on > 0.5 ? dark : 1.0;
	}
	float old = age * (0.55 + 0.6 * fbm(p * 2.3 + float(style) * 5.0)) + smoothstep(0.75, 1.0, r) * age * 0.6;
	if (style != 2) {
		face *= mix(vec3(1.0), vec3(0.93, 0.83, 0.62), clamp(old, 0.0, 1.0));
	}
	// The shade of the case on the outer edge, so that a dial lies in something.
	face *= 1.0 - 0.30 * smoothstep(0.90, 1.0, r) - 0.14 * smoothstep(0.72, 1.0, dot(p, vec2(-0.25, 0.97)));
	vec3 col = mix(face, second_ink, 1.0 - smoothstep(-px, px, red));
	col = mix(col, ink, 1.0 - smoothstep(-px, px, dark));
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.5;
}
