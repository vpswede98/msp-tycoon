shader_type spatial;
render_mode cull_back, depth_draw_opaque;
// The snow on our own roof: a crust the wind has combed, fine grains, and a glint here and there that moves when one does.
#include "roof_air.gdshaderinc"

varying vec3 at;
varying vec3 side;
varying float need;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	side = normalize(mat3(MODEL_MATRIX) * NORMAL);
	need = UV2.x * 10.0 - 2.0;
}

// How high the crust is, in metres.
float crust(vec2 p) {
	float waves = soft(vec2(p.x * 2.6 + p.y * 1.2, p.y * 9.0 - p.x * 2.0));
	return waves * 0.0070 + soft(p * 21.0) * 0.0026 + soft(p * 64.0 + 7.0) * 0.0011;
}

void fragment() {
	vec3 own = COLOR.rgb * COLOR.rgb * 2.0;
	float away = -VERTEX.z;
	vec2 p = at.xz + vec2(0.0, at.y * 0.4);
	float near = smoothstep(14.0, 2.0, away);
	float e = mix(0.030, 0.007, smoothstep(6.0, 1.2, away));
	float h = crust(p);
	vec3 slope = vec3(crust(p + vec2(e, 0.0)) - h, 0.0, crust(p + vec2(0.0, e)) - h) / e;
	vec3 n = normalize(normalize(side) - slope * (0.35 + 0.65 * near));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float grain = soft3(p * 6.0);
	ALBEDO = own * (0.95 + 0.08 * grain);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	float lamp = UV2.y * UV2.y * 4.0;
	// Light goes some way into it, so its hollows are bluer than its tops and never black.
	vec3 c = from_sky(n, mix(COLOR.a, 1.0, 0.12)) * mix(vec3(0.90, 0.97, 1.06), vec3(1.0), COLOR.a);
	IRRADIANCE = vec4(c + lamp_light(at.xz, lamp), 1.0);
	RADIANCE = vec4(0.0, 0.0, 0.0, 1.0);
	// One grain in many is turned so that it throws the sun, or the sky where it is brightest, right at the eye.
	vec3 look = normalize(at - CAMERA_POSITION_WORLD);
	float glint = 0.0;
	for (int i = 0; i < 4; i++) {
		// A grain is a grain however near one stands: finer ones take over from the coarse.
		float size = 95.0 * pow(2.3, float(i));
		vec2 cell = floor(p * size);
		vec2 in_cell = fract(p * size) - 0.5;
		float a = hash_wide(cell + float(i) * 91.0);
		float b = hash_wide(cell.yx + 47.0);
		vec3 facet = normalize(n + 1.1 * vec3(a - 0.5, 0.0, b - 0.5));
		float right = pow(max(dot(reflect(look, facet), normalize(sun_way + vec3(0.0, 0.03, 0.0))), 0.0), 420.0);
		float px = fwidth(p.x * size) + fwidth(p.y * size);
		glint += right * smoothstep(0.42, 0.18, length(in_cell)) * step(0.62, fract(a * 57.0)) * smoothstep(1.5, 0.45, px) * smoothstep(0.10, 0.24, px);
	}
	EMISSION = (sun_light * sun_seen(need) * 5.0 + glow_light * 1.6) * glint * COLOR.a;
}

void light() {
	float reach = ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) {
		reach *= sun_seen(need);
	}
	// It wraps a little round the edge of the shadow, and comes out redder there.
	float nl = dot(NORMAL, LIGHT);
	vec3 round_it = max((vec3(nl) + vec3(0.13, 0.09, 0.07)) / vec3(1.13, 1.09, 1.07), vec3(0.0));
	DIFFUSE_LIGHT += LIGHT_COLOR * reach * round_it / PI;
}
