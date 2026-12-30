shader_type spatial;
// Plaster over brick, 1962. Oil paint up to the shoulder of a pupil, a line, and lime colour above.
// Mapped in world space. `corridor` is the same wall on the other side of the door.
#include "noise.gdshaderinc"

uniform vec3 paint : source_color = vec3(0.800, 0.780, 0.700);
uniform vec3 dado : source_color = vec3(0.505, 0.560, 0.505);
uniform vec3 line : source_color = vec3(0.285, 0.315, 0.290);
uniform vec3 mark : source_color = vec3(0.29, 0.27, 0.23);
uniform float dado_high = 1.22;
uniform float corridor = 0.0;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	bool on_x = abs(wnrm.x) > 0.5;
	vec2 p = on_x ? vec2(wpos.z + wnrm.x * 11.3, wpos.y) : (abs(wnrm.y) > 0.5 ? wpos.xz : vec2(wpos.x + wnrm.z * 23.7, wpos.y));
	float away = length(VERTEX);
	float near = 1.0 - smoothstep(2.0, 6.0, away);
	float big = fbm(p * 0.9);
	float mid = fbm(p * 6.0);
	float grain = mix(0.5, fbm(p * 85.0), near);

	// The line was drawn with a ruler and a tired hand.
	float edge = dado_high + (vnoise(vec2(p.x * 2.1, 4.0)) - 0.5) * 0.004;
	float low = 1.0 - smoothstep(-0.0012, 0.0012, p.y - edge);
	float band = 1.0 - smoothstep(0.0060, 0.0075, abs(p.y - edge));

	vec3 col = paint * (0.93 + 0.10 * big);
	// Warm air leaves its dust above the radiators and in the corners of the ceiling.
	float soot = smoothstep(2.2, 2.85, p.y + (mid - 0.5) * 0.5) * 0.16;
	col = mix(col, mark, soot);
	// The roller stopped here and there in 1988.
	col *= 1.0 - 0.025 * smoothstep(0.55, 0.6, fbm(vec2(p.x * 1.3, p.y * 0.35) + 8.0));

	vec3 oil = dado * (0.90 + 0.16 * big);
	// Hands, bags, and the backs of chairs.
	float hands = exp(-pow((p.y - 1.05) / 0.16, 2.0)) * smoothstep(0.52, 0.80, mid);
	float backs = exp(-pow((p.y - 0.74) / 0.035, 2.0)) * smoothstep(0.50, 0.72, fbm(vec2(p.x * 3.0, p.y * 30.0)));
	float floor_dirt = 1.0 - smoothstep(0.08, 0.36, p.y + (big - 0.5) * 0.3);
	oil = mix(oil, mark, hands * 0.16 + backs * 0.30 + floor_dirt * 0.20 * (0.4 + mid));
	// A chip shows the paint from before: it was a blue room once.
	float chip = smoothstep(0.755, 0.775, fbm(p * vec2(9.0, 7.0) + 40.0)) * smoothstep(1.15, 0.3, p.y);
	oil = mix(oil, vec3(0.33, 0.43, 0.50), chip * 0.8);
	col = mix(col, oil, low);
	col = mix(col, line, band * 0.85);

	// Four corners of tape where a poster hung, some of them, and the paint it saved.
	if (corridor < 0.5) {
		vec2 cell = floor(vec2(p.x / 1.7, 0.0));
		float is_there = step(0.45, hash21(cell + 7.0));
		vec2 middle = vec2((cell.x + 0.5) * 1.7 + (hash21(cell) - 0.5) * 0.5, 1.78 + 0.16 * hash21(cell + 2.0));
		vec2 half_size = vec2(0.21 + 0.12 * hash21(cell + 3.0), 0.29);
		vec2 q = abs(p - middle) - half_size;
		float inside = 1.0 - smoothstep(-0.004, 0.004, max(q.x, q.y));
		col = mix(col, paint * 1.03, inside * is_there * 0.38);
		float tape = 1.0 - smoothstep(0.008, 0.010, max(abs(q.x + 0.004), abs(q.y + 0.004) * 0.55));
		col = mix(col, vec3(0.62, 0.53, 0.34), tape * is_there * 0.55);
	}
	ALBEDO = col;
	ROUGHNESS = clamp(mix(0.92, 0.40 + 0.14 * mid + hands * 0.1, low), 0.2, 1.0);
	SPECULAR = mix(0.3, 0.5, low);
	NORMAL = bump(grain * 0.0006 + mid * 0.0016 + chip * low * -0.0004, NORMAL, VERTEX, 1.0);
}
