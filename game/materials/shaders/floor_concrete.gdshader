shader_type spatial;
// Painted garage floor. The paint is worn off where the car wheels ran and where
// someone stands at the bench. Meltwater has left salt marks. Mapped in world space.
#include "noise.gdshaderinc"

uniform vec3 paint : source_color = vec3(0.43, 0.44, 0.41);
uniform vec3 bare : source_color = vec3(0.55, 0.54, 0.50);
uniform vec3 salt : source_color = vec3(0.80, 0.80, 0.76);
uniform float track_x = 0.72;      // wheel tracks at +-track_x from the centre line
uniform float track_centre = 0.15; // the car stood a little to one side
uniform vec2 stand_pos = vec2(-0.9, -1.9); // where feet wear the floor at the bench
uniform vec2 oil_pos = vec2(0.25, 0.9);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float big = fbm(p * 0.9);
	float mid = fbm(p * 5.0 + 3.0);
	float fine = fbm(p * 42.0);

	float tracks = 1.0 - smoothstep(0.10, 0.34, min(abs(p.x - track_centre - track_x), abs(p.x - track_centre + track_x)));
	tracks *= smoothstep(-2.3, -1.2, p.y);
	float stand = 1.0 - smoothstep(0.25, 0.75, length((p - stand_pos) * vec2(0.6, 1.0)));
	float wear = clamp(max(tracks, stand * 0.8) * 1.5 - mid * 0.9, 0.0, 1.0);
	wear = max(wear, smoothstep(0.80, 0.86, mid) * 0.8); // chips in the paint

	// Where the car dripped off. A dried puddle has a sharp outer edge and fades inwards, and the edge is never whole.
	float ragged = (mid - 0.5) * 0.11 + (fine - 0.5) * 0.045;
	float inside = fbm(p * 1.15 + 11.0) + ragged + tracks * 0.07 + smoothstep(0.2, 2.8, p.y) * 0.08 - 0.60;
	float crust = smoothstep(-0.004, 0.010, inside) * exp(-max(inside, 0.0) * 26.0);
	float left_over = smoothstep(0.44, 0.66, fbm(p * 2.7 + 5.0)) * smoothstep(0.34, 0.62, fine);
	float near_car = smoothstep(-1.6, 0.4, p.y);
	float salt_mark = crust * left_over * 0.42 + smoothstep(0.02, 0.16, inside) * (0.05 + 0.07 * fine);
	salt_mark *= near_car;

	float oil = 1.0 - smoothstep(0.10, 0.36, length(p - oil_pos) + (mid - 0.5) * 0.25);

	vec3 col = mix(paint, bare, wear);
	col *= 0.80 + 0.30 * big + 0.10 * fine;
	col = mix(col, salt, clamp(salt_mark, 0.0, 1.0));
	col = mix(col, col * 0.35, oil * 0.8);
	ALBEDO = col;
	ROUGHNESS = clamp(mix(0.62, 0.92, wear) + (fine - 0.5) * 0.2 - oil * 0.35, 0.2, 1.0);
	float height = fine * 0.0012 + wear * -0.0006 + mid * 0.0010;
	NORMAL = bump(height, NORMAL, VERTEX, 1.0);
}
