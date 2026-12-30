shader_type spatial;
render_mode cull_disabled;
// Curtains bought for the film projector in 1974, to make the room dark. The sun has taken the colour
// where the folds stood out towards the glass, and it comes through the thin places. UV is in metres of
// cloth: x along it, y up from the hem.
#include "noise.gdshaderinc"

uniform vec3 cloth : source_color = vec3(0.560, 0.400, 0.170);
uniform vec3 faded : source_color = vec3(0.700, 0.610, 0.430);
uniform vec3 figure : source_color = vec3(0.365, 0.215, 0.105);
uniform float through = 0.34;  // how much of the sun comes through

uniform float lit = 0.0;       // the sun stands on the windows behind it

varying float out_there;
varying vec3 wpos;

// The light that stands in the cloth where there is glass behind it: three windows of 2.0 x 1.5 m with a
// post in each. The sun is high and to the left, so the bright patch lies a little lower than the glass.
float glass(vec2 p) {
	p += vec2(-0.09, 0.15);
	float x = p.x - clamp(round(p.x / 2.75), -1.0, 1.0) * 2.75;
	float inside = smoothstep(0.98, 0.84, abs(x)) * smoothstep(1.00, 1.12, p.y) * smoothstep(2.42, 2.30, p.y);
	return 0.10 + inside * (1.0 - 0.62 * smoothstep(0.085, 0.025, abs(x + 0.42)));
}

void vertex() {
	out_there = VERTEX.z;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = UV;
	float away = length(VERTEX);
	float weave = mix(0.5, vnoise(vec2(p.x * 900.0, p.y * 300.0)), 1.0 - smoothstep(0.8, 2.5, away));
	float mid = fbm(p * vec2(5.0, 2.0));
	// Rings within rings, printed a little beside each other, as cloth was then.
	vec2 cell = vec2(0.22, 0.26);
	vec2 n = floor(p / cell);
	vec2 f = p - (n + 0.5) * cell;
	f.x += (mod(n.y, 2.0) - 0.5) * 0.04;
	float r = length(f * vec2(1.0, 0.86));
	float rings = (1.0 - smoothstep(0.080, 0.082, r)) - (1.0 - smoothstep(0.056, 0.058, r)) + (1.0 - smoothstep(0.030, 0.032, r));
	vec3 col = mix(cloth, figure, clamp(rings, 0.0, 1.0) * 0.55);
	// The folds nearest the glass have been in the sun for thirty summers.
	float sun = smoothstep(0.045, 0.005, out_there + (mid - 0.5) * 0.02) * smoothstep(0.0, 0.5, p.y) ;
	col = mix(col, faded, sun * 0.62);
	col *= 0.90 + 0.12 * weave + 0.08 * (mid - 0.5);
	// The hem has been stepped on, and the edge pulled by many hands.
	col = mix(col, vec3(0.20, 0.15, 0.10), (1.0 - smoothstep(0.0, 0.10, p.y)) * 0.35);
	float hem = 1.0 - smoothstep(0.0006, 0.0018, abs(p.y - 0.055));
	col *= 1.0 - hem * 0.3;
	ALBEDO = col;
	BACKLIGHT = col * vec3(1.0, 0.86, 0.62) * through * (0.75 + 0.5 * weave);
	// Where the folds lie double, half as much comes through.
	float fold = 0.55 + 0.75 * smoothstep(0.055, 0.015, abs(out_there - 0.045));
	EMISSION = col * col * vec3(2.9, 2.3, 1.5) * lit * fold * (0.80 + 0.35 * weave) * glass(wpos.xy);
	ROUGHNESS = 0.96;
	SPECULAR = 0.15;
}
