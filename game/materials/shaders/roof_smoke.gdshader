shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_mix, depth_draw_never;
// Smoke from the chimneys, straight up in the still cold. Each is a ribbon that turns round its own middle to whoever looks.
// COLOR.r is a tenth of how wide it is there, g its own number, b how much they have on the fire. UV.y is how high up.
#include "roof_air.gdshaderinc"

varying vec3 at;
varying vec3 own;
varying float across;
varying float v_up;

void vertex() {
	own = COLOR.rgb * COLOR.rgb * 2.0;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 look = CAMERA_POSITION_WORLD - at;
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), look));
	across = UV.x * 2.0 - 1.0;
	v_up = UV.y * 31.0;
	float sway = (soft(vec2(UV.y * 5.0 - TIME * 0.10, own.g * 90.0)) - 0.5) * own.r * 10.0 * 0.9 * UV.y;
	at += right * (across * own.r * 10.0 * 0.62 + sway);
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	float wide = own.r * 10.0;
	float v = at.y;
	float t = clamp(UV.y, 0.0, 1.0);
	// Puffs that grow on the way up: as many of them in a metre as there is room for.
	float climb = log(1.0 + v_up * 0.55) * 3.4 - TIME * 0.42;
	vec2 p = vec2(across * 1.5 + own.g * 200.0, climb);
	float puff = soft3(p * 1.25) * 0.65 + 0.35 * soft(p * vec2(3.4, 3.0) + 50.0);
	float side_way = across + (soft(vec2(climb * 0.55, own.g * 70.0 + 3.0)) - 0.5) * 0.55 * smoothstep(0.03, 0.4, t);
	float edge = 1.0 - smoothstep(0.0, 0.86, abs(side_way) + (0.5 - puff) * 0.72);
	float a = edge * mix(1.0, 0.45 + 0.55 * smoothstep(0.25, 0.70, puff), smoothstep(0.02, 0.30, t));
	a *= smoothstep(0.0, 0.015, t) * pow(1.0 - t, 1.25) * 0.66 * (0.45 + 0.55 * own.b);
	vec3 look = normalize(at - CAMERA_POSITION_WORLD);
	float through = pow(max(dot(look, sun_way), 0.0), 4.0);
	vec3 light = sky_light * 0.95 + glow_light * 0.8;
	// It rises out of the town's shadow and into the last sun.
	light += sun_light * smoothstep(-0.7, 0.7, sun_up - 0.9 + (v - STREET - 9.0) * 0.045) * (1.0 - cloud) * (0.20 + 0.50 * (0.5 - 0.5 * dot(normalize(cross(look, vec3(0.0, 1.0, 0.0))), sun_way) * across) + 0.9 * through);
	vec3 c = vec3(0.86, 0.87, 0.90) * light * (0.72 + 0.4 * puff);
	float away = distance(at, CAMERA_POSITION_WORLD);
	ALBEDO = mix(c, air(normalize(vec3(look.x, max(look.y, 0.015), look.z))), roof_haze(away, v) * 0.9);
	ALPHA = clamp(a, 0.0, 1.0);
}
