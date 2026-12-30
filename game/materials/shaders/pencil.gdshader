shader_type canvas_item;
// What is drawn with a pencil: the graphite stays on the high places of the paper and leaves the low ones white.

uniform sampler2D tooth : repeat_enable, filter_linear;
uniform float coarse = 0.0;  // a coloured pencil is softer and leaves more white

varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float grain = texture(tooth, at / 211.0).r * 0.62 + texture(tooth, at.yx / 83.0 + 0.37).r * 0.38;
	float slow = texture(tooth, at / 1700.0).r;
	COLOR.a *= mix(0.62 - coarse * 0.10, 1.0, smoothstep(0.34 + coarse * 0.05, 0.56 + coarse * 0.06, grain + (slow - 0.5) * 0.22));
}
