shader_type spatial;
// Wallpaper from 1974, hung by the family: medallions in two browns gone pale. The rolls are 53 cm wide,
// one of them hangs four millimetres too low, and one joint has let go a little. Where a poster hung it
// is as it was new. Positions are the room's own, not the world's.
#include "noise.gdshaderinc"

uniform vec3 ground : source_color = vec3(0.62, 0.58, 0.47);
uniform vec3 figure : source_color = vec3(0.45, 0.36, 0.25);
uniform vec3 heart : source_color = vec3(0.52, 0.30, 0.17);

// The middle of this piece of wall, so that the pattern goes on from one to the next.
instance uniform vec3 middle = vec3(0.0);

varying vec3 at;
varying vec3 facing;

void vertex() {
	at = VERTEX + middle;
	facing = NORMAL;
}

float line(float d, float wide, float aa) {
	return 1.0 - smoothstep(wide - aa, wide + aa, abs(d));
}

void fragment() {
	bool along_x = abs(facing.z) > 0.5;
	vec2 p = vec2(along_x ? at.x : at.z + 0.21, at.y);
	float roll = floor(p.x / 0.53);
	p.y += (hash21(vec2(roll, 3.0)) - 0.5) * 0.0035;
	vec2 size = vec2(0.1325, 0.186);
	vec2 cell = p / size;
	float odd = mod(floor(cell.x), 2.0);
	cell.y += odd * 0.5;
	vec2 q = fract(cell) - 0.5;
	float aa = max(fwidth(cell.x), fwidth(p.y / size.y)) * 1.2;
	// An ogee: round in the middle, pointed above and below.
	float wide = 0.44 * cos(q.y * 3.14159) * (1.0 - 0.22 * cos(q.y * 6.28318));
	float d = abs(q.x) - wide;
	float m = line(d, 0.030, aa);
	m = max(m, line(abs(q.x) - wide * 0.72, 0.012, aa) * 0.8);
	float inner = length(q * vec2(1.0, 0.72));
	float petals = 0.115 + 0.045 * cos(atan(q.y, q.x) * 8.0);
	float flower = 1.0 - smoothstep(petals - aa, petals + aa, inner);
	float ring = line(inner - 0.205, 0.012, aa);
	vec3 col = ground;
	// Which part has been in the sun, and where somebody's hand and a bed have been.
	float aged = fbm(p * 2.3);
	float detail = 1.0 - smoothstep(0.15, 0.55, aa);
	col = mix(col, figure, clamp(m + ring, 0.0, 1.0) * 0.62 * mix(0.6, 1.0, detail));
	col = mix(col, heart, flower * 0.60);
	// 70 by 50 cm of it has not been in the sun, on the wall with the window.
	vec2 off = abs(at.zy - vec2(1.10, 1.60)) - vec2(0.225, 0.30);
	float poster = along_x || at.x < 0.0 ? 0.0 : 1.0 - smoothstep(0.0, 0.006, max(off.x, off.y));
	col = mix(col, ground, (0.20 + 0.18 * aged) * (1.0 - poster));
	col *= 1.0 + 0.10 * (1.0 - poster);
	float seam = abs(fract(p.x / 0.53) - 0.5) * 0.53;
	seam = 0.265 - seam;
	float open = 1.0 - smoothstep(0.0, 0.0012 + fwidth(p.x), seam);
	col *= 1.0 - open * 0.25;
	col *= 0.93 + 0.10 * aged;
	col *= mix(0.86, 1.0, smoothstep(0.05, 0.75, p.y));
	ALBEDO = col;
	ROUGHNESS = 0.82;
	SPECULAR = 0.35;
	NORMAL = bump((m * 0.5 + flower) * 0.00022 - open * 0.0004 + fbm(p * 170.0) * 0.00010, NORMAL, VERTEX, 1.0);
}
