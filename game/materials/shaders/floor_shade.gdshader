shader_type spatial;
// The shade under a piece of furniture: a window gives light from everywhere, so what stands on a floor has no sharp shadow but a dark
// place under it that thins out. Laid flat a millimetre over the floor, on a quad that is `soft` larger than the thing on every side.
render_mode unshaded, blend_mul, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec2 thing = vec2(0.6, 0.6);     // how large it is, in metres
uniform float soft = 0.22;
uniform float deep = 0.5;                // 0 nothing, 1 black

void fragment() {
	vec2 half_size = thing * 0.5;
	vec2 p = abs(UV - 0.5) * (thing + 2.0 * soft);
	vec2 q = p - half_size + 0.10;
	float away = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - 0.10;
	float dark = 1.0 - smoothstep(-0.12, soft, away);
	ALBEDO = vec3(1.0) - deep * dark * vec3(0.96, 1.0, 1.03);
}
