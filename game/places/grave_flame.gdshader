shader_type spatial;
render_mode unshaded, shadows_disabled;
// The flame of a grave candle, and the plastic round it that it shines through. Sixty of them are one MultiMesh: each burns
// in its own time, slowly and never quite evenly. COLOR.r is how bright a part of it is (1 the flame itself), COLOR.g how
// far up in the flame. INSTANCE_CUSTOM.x is how much is left of this one.

uniform vec3 flame : source_color = vec3(1.0, 0.62, 0.24);
uniform vec3 shell : source_color = vec3(1.0, 0.40, 0.12);
uniform float strength = 4.2;
uniform float level = 0.0;     // for one that stands by itself, and is lit now
uniform float phase = 0.0;

varying float bright;

void vertex() {
	float own = float(INSTANCE_ID) * 2.399 + phase;
	float pace = 1.0 + 0.35 * fract(own * 0.731);
	float t = TIME * pace;
	float wave = 0.50 * sin(t * 1.7 + own) + 0.30 * sin(t * 3.1 + own * 2.7) + 0.20 * sin(t * 6.7 + own * 5.1);
	float left = INSTANCE_CUSTOM.x + level;
	bright = left * (1.0 + 0.12 * wave);
	// It leans and stretches a little. The plastic does not.
	VERTEX.x += COLOR.g * 0.0022 * sin(t * 1.3 + own * 1.9);
	VERTEX.y += COLOR.g * 0.0030 * wave - COLOR.g * 0.010 * (1.0 - clamp(left, 0.0, 1.0));
}

void fragment() {
	ALBEDO = mix(shell, flame, COLOR.r) * COLOR.r * strength * bright;
}
