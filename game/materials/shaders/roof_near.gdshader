shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
// What one stands beside on the roof. The corners carry the colour and how much sky is seen; UV.x is what it is made of
// (the whole number) and how rough it is (the rest); UV2 is the sun and the street lamps, as in roof_town.gdshader.
// 0 dull  1 painted tin  2 zinc  3 wood  4 brick  5 mortar  6 rubber and tar  7 the attic's own light  8 glass
#include "roof_air.gdshaderinc"
#include "noise.gdshaderinc"

uniform float attic = 1.0;

varying vec3 at;
varying vec3 side;
varying flat float code;
varying float need;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	side = normalize(mat3(MODEL_MATRIX) * NORMAL);
	code = UV.x;
	need = UV2.x * 10.0 - 2.0;
}

float three(vec3 p, vec3 n, float size) {
	vec3 w = abs(n);
	w /= w.x + w.y + w.z;
	return soft3(p.zy * size) * w.x + soft3(p.xz * size + 40.0) * w.y + soft3(p.xy * size + 80.0) * w.z;
}

void fragment() {
	float kind = floor(code + 0.01);
	float rough = code - kind;
	vec3 n = normalize(side);
	vec3 own = COLOR.rgb * COLOR.rgb * 2.0;
	float wet = 1.0 - snow_on;
	float seen = COLOR.a;
	float big = three(at, n, 3.0);
	float fine = three(at, n, 38.0);
	float metal = 0.0;
	float raise = 0.0;
	float frost = 0.0;
	if (kind == 1.0) {
		own *= 0.80 + 0.45 * big;
		rough = clamp(rough + (big - 0.5) * 0.35, 0.18, 0.9);
		float scratch = smoothstep(0.66, 0.80, three(at * vec3(1.0, 1.0, 0.22), n, 21.0));
		own = mix(own, own * 1.9 + 0.012, scratch * 0.5);
		frost = smoothstep(0.35, 0.85, n.y) * smoothstep(0.40, 0.75, big * 0.6 + fine * 0.5) * 0.30;
		raise = big * 0.0035;
	} else if (kind == 2.0) {
		// Zinc flowers: each its own way of catching the light.
		vec3 q = at * 55.0 + vec3(0.0, 0.0, 0.0);
		float flower = hash31(floor(q + 0.6 * vec3(vnoise3(q * 1.7), vnoise3(q * 1.7 + 9.0), vnoise3(q * 1.7 + 21.0))));
		own *= 0.80 + 0.30 * flower + 0.15 * (big - 0.5);
		rough = clamp(rough + (flower - 0.5) * 0.16 + (big - 0.5) * 0.10, 0.24, 0.9);
		metal = 0.80;
		frost = smoothstep(0.25, 0.9, n.y) * smoothstep(0.50, 0.78, fine * 0.75 + big * 0.30) * 0.42;
	} else if (kind == 3.0) {
		float along = soft3(vec2(dot(at, vec3(0.9, 0.35, 0.2)) * 4.0, dot(at, vec3(0.2, -0.7, 0.75)) * 110.0));
		own *= 0.66 + 0.62 * along;
		raise = along * 0.0016;
		frost = smoothstep(0.4, 0.95, n.y) * smoothstep(0.45, 0.72, fine) * 0.4;
	} else if (kind == 4.0) {
		own *= 0.72 + 0.34 * fine + 0.24 * big;
		float hole = smoothstep(0.30, 0.18, three(at, n, 95.0));
		own *= 1.0 - 0.45 * hole;
		raise = fine * 0.0022 - hole * 0.0014;
		frost = smoothstep(0.62, 0.86, fine * 0.7 + big * 0.35) * (0.10 + 0.5 * max(n.y, 0.0));
	} else if (kind == 5.0) {
		own *= 0.76 + 0.44 * fine;
		raise = fine * 0.003;
		frost = smoothstep(0.55, 0.8, big) * max(n.y, 0.0) * 0.3;
	} else if (kind == 6.0) {
		own *= 0.8 + 0.4 * big;
	} else if (kind == 0.0) {
		own *= 0.86 + 0.28 * fine;
	}
	own = mix(own, vec3(0.72, 0.77, 0.83), frost * snow_on);
	rough = mix(rough, 0.9, frost * snow_on);
	metal *= 1.0 - frost * snow_on;
	if (kind != 7.0 && kind != 8.0) {
		float film = wet * mix(1.0, 0.55, metal);
		own *= mix(1.0, kind == 1.0 ? 0.80 : 0.58, film);
		rough = mix(rough, 0.10 + 0.16 * big, film * step(kind, 2.5) + 0.35 * film * step(2.5, kind));
		raise *= 1.0 - 0.6 * film;
		// Water runs down it in strings, and between them it is only damp.
		if (kind == 1.0) {
			float strings = soft3(vec2(at.x * 17.0 + soft3(at.xz * 1.3) * 3.0, at.z * 0.55));
			rough = mix(rough, rough + 0.34 * smoothstep(0.62, 0.35, strings), wet);
		}
	}
	if (raise != 0.0) {
		// The screen's own slope, from the height.
		vec3 vx = dFdx(VERTEX);
		vec3 vy = dFdy(VERTEX);
		vec3 r1 = cross(vy, NORMAL);
		vec3 r2 = cross(NORMAL, vx);
		float det = dot(vx, r1);
		float near = smoothstep(9.0, 2.5, -VERTEX.z);
		vec3 slope = sign(det) * (dFdx(raise) * r1 + dFdy(raise) * r2) * near;
		NORMAL = normalize(max(abs(det), 0.0000001) * NORMAL - slope);
	}
	vec3 turned_n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 there = reflect(normalize(at - CAMERA_POSITION_WORLD), turned_n);
	vec3 shown = air(vec3(there.x, max(there.y, 0.0), there.z));
	vec3 below = from_sky(vec3(0.0, 1.0, 0.0), 1.0) * mix(0.10, 0.62, snow_on);
	shown = mix(below, shown, smoothstep(-0.25, 0.20, there.y));
	shown = mix(shown, sky_light, rough * rough * 0.7) * (kind == 1.0 ? 1.0 + 0.9 * wet : 1.0);
	float lamp = UV2.y * UV2.y * 4.0;
	ALBEDO = own;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = kind == 8.0 ? 0.6 : 0.5;
	IRRADIANCE = vec4(from_sky(turned_n, seen) + lamp_light(at.xz, lamp), 1.0);
	RADIANCE = vec4(shown * mix(0.35, 1.0, seen), 1.0);
	if (kind == 7.0) {
		// Down there it is an ordinary evening under a bulb.
		EMISSION = own * 0.95 * attic;
		ALBEDO = own * 0.2;
		SPECULAR = 0.0;
	}
}

void light() {
	float reach = ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) {
		reach *= sun_seen(need);
	}
	float nl = max(dot(NORMAL, LIGHT), 0.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * reach * nl / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float a = max(ROUGHNESS * ROUGHNESS, 0.02);
	float nh = max(dot(NORMAL, h), 0.0);
	float d = a / max(PI * pow(nh * nh * (a * a - 1.0) + 1.0, 2.0), 0.0001) * a;
	float nv = max(dot(NORMAL, VIEW), 0.02);
	float g = 0.5 / mix(2.0 * nl * nv, nl + nv, a);
	vec3 f0 = mix(vec3(0.04), ALBEDO, METALLIC);
	vec3 f = f0 + (1.0 - f0) * pow(1.0 - max(dot(h, VIEW), 0.0), 5.0);
	SPECULAR_LIGHT += LIGHT_COLOR * reach * nl * min(d * g, 40.0) * f;
}
