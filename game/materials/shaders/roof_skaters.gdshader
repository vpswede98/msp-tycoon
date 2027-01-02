shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Six people on the ice, seen from sixty metres. Each goes round in curves of their own and strikes out with the legs when it goes fast.
// And one on a kick-sled, who comes along Storgatan, turns in at Smala gatan and is gone for a while.
// UV.x is ten times who it is, and which part: 0 all that is over the hips, 1 the left leg, 2 the right.
#include "roof_air.gdshaderinc"

const float ICE = -9.54;

varying vec3 at;
varying vec3 side;
varying flat float street;

vec2 way(float who, float t) {
	float a = who * 2.39;
	return vec2(9.2 * sin(0.27 * t + a) + 4.4 * sin(0.71 * t + a * 1.7), 3.7 * sin(0.46 * t + a * 2.3) + 2.0 * sin(0.93 * t + a * 0.6));
}

// Where the sled is after so many metres.
vec2 home(float far) {
	const float CORNER = 146.0;
	const float R = 7.0;
	float bend = clamp((far - CORNER) / R, 0.0, 1.5708);
	vec2 p = vec2(30.0 - min(far, CORNER), 11.5 + 0.5 * sin(min(far, CORNER) * 0.06));
	p += R * vec2(-sin(bend), 1.0 - cos(bend));
	return p + vec2(0.0, max(far - CORNER - R * 1.5708, 0.0));
}

void vertex() {
	float who = floor(UV.x / 10.0 + 0.01);
	float part = UV.x - who * 10.0;
	vec3 v = VERTEX - vec3(RINK.x, 0.0, RINK.y);
	street = who > 5.5 ? 1.0 : 0.0;
	if (street > 0.5) {
		// A kick, and then it glides on its own for a second.
		float kick = 6.2832 * TIME / 1.45;
		float far = 2.7 * mod(TIME + 9.0, 128.0) + 0.22 * sin(kick - 1.2);
		vec2 p = home(far);
		vec2 ahead = normalize(home(far + 0.4) - home(far - 0.4));
		vec2 right = vec2(-ahead.y, ahead.x);
		float up = v.y - ICE;
		if (part > 1.5) {
			float down = clamp((0.88 - up) / 0.88, 0.0, 1.0);
			v.z += (0.10 - 0.52 * sin(kick)) * down;
			v.y += 0.16 * max(cos(kick + 3.3), 0.0) * down;
		} else if (v.z < 0.0 && up > 0.7) {
			v.z += (up - 0.7) * (0.10 + 0.07 * sin(kick));
		}
		VERTEX = vec3(p.x + right.x * v.x + ahead.x * v.z, far > 205.0 ? -60.0 : -9.57 + up, p.y + right.y * v.x + ahead.y * v.z);
		side = vec3(right.x * NORMAL.x + ahead.x * NORMAL.z, NORMAL.y, right.y * NORMAL.x + ahead.y * NORMAL.z);
		NORMAL = side;
		at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	} else {
	float t = TIME * 0.95 + who * 41.0;
	vec2 p = way(who, t);
	vec2 speed = (way(who, t + 0.05) - way(who, t - 0.05)) * 10.0;
	vec2 turn = way(who, t + 0.4) + way(who, t - 0.4) - 2.0 * p;
	float fast = length(speed);
	vec2 ahead = speed / max(fast, 0.05);
	vec2 right = vec2(-ahead.y, ahead.x);
	float push = clamp(fast / 3.5, 0.10, 1.0);
	if (part > 0.5) {
		float which = part < 1.5 ? 1.0 : -1.0;
		float swing = sin(t * 5.2 + who * 2.0) * which;
		float down = clamp((0.86 - (v.y - ICE)) / 0.86, 0.0, 1.0);
		v.z += -0.42 * swing * down * push;
		v.x += -which * max(swing, 0.0) * 0.30 * down * push;
		v.y += 0.10 * max(swing, 0.0) * down * push;
	}
	// Bent forward for speed, and into the curve.
	float up = v.y - ICE;
	v.z += up * 0.14 * push;
	v.x += up * clamp(dot(turn, right) * 0.9, -0.30, 0.30);
	vec3 there = vec3(RINK.x + p.x + right.x * v.x + ahead.x * v.z, v.y, RINK.y + p.y + right.y * v.x + ahead.y * v.z);
	vec3 n = NORMAL;
	side = vec3(right.x * n.x + ahead.x * n.z, n.y, right.y * n.x + ahead.y * n.z);
	VERTEX = there;
	NORMAL = side;
	at = (MODEL_MATRIX * vec4(there, 1.0)).xyz;
	}
}

void fragment() {
	vec3 to_eye = CAMERA_POSITION_WORLD - at;
	float away = length(to_eye);
	to_eye /= away;
	vec3 n = normalize(side);
	n = dot(n, to_eye) < 0.0 ? -n : n;
	vec3 own = COLOR.rgb * COLOR.rgb * 2.0;
	vec3 light = from_sky(n, 0.95) + lamp_light(RINK, 0.55 + 0.45 * n.y);
	light += sun_light * max(dot(n, sun_way), 0.0) * sun_seen(2.4) * 0.8;
	if (street > 0.5) {
		// The houses on the south side keep the sun off the street; the lamps stand where roof_town.py puts them.
		float lamp = 0.0;
		vec2 posts[4] = vec2[4](vec2(-2.5, 7.8), vec2(-31.0, 14.2), vec2(-64.0, 7.8), vec2(-97.0, 14.6));
		for (int i = 0; i < 4; i++) {
			vec3 d = vec3(posts[i].x, -3.5, posts[i].y) - at;
			lamp += max(dot(n, normalize(d)), 0.0) * 16.0 / (dot(d, d) + 6.0);
		}
		light = from_sky(n, 0.70) + lamp_light(at.xz, lamp);
	}
	ALBEDO = mix(own * light, air(normalize(vec3(-to_eye.x, 0.015, -to_eye.z))), roof_haze(away, at.y));
}
