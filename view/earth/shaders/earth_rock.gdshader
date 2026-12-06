// A rock or chunk, one art pixel per pixel (EarthAtlas), in the colours and patchy
// light of the game's rock sprite (assets/effects/rock.png), as the earth bench's
// fillPoly: lit from the top left, mottling that turns with the rock, a dark plum
// outline. Per vertex: UV = the point's offset from the rock's centre (art px);
// COLOR = (angle / TAU, seed / 255, max radius / 32, 0: outline pass, 1: body).
shader_type canvas_item;
render_mode blend_disabled;
#include "earth_hash.gdshaderinc"

const vec3 HI = vec3(244.0, 230.0, 220.0) / 255.0;
const vec3 TAN = vec3(231.0, 196.0, 145.0) / 255.0;
const vec3 SAND = vec3(181.0, 139.0, 97.0) / 255.0;
const vec3 RED = vec3(149.0, 102.0, 89.0) / 255.0;
const vec3 PLUM = vec3(87.0, 60.0, 65.0) / 255.0;
const vec3 PLUM_D = vec3(66.0, 42.0, 47.0) / 255.0;
const vec3 OL = vec3(59.0, 34.0, 43.0) / 255.0;
const vec3 OL_D = vec3(38.0, 21.0, 26.0) / 255.0;

varying vec4 info;

void vertex() {
	info = COLOR;
}

void fragment() {
	vec2 l = UV;
	float ang = info.r * TAU;
	float seed = floor(info.g * 255.0 + 0.5);
	float rm = info.b * 32.0;
	float lt = (-l.x - l.y * 1.2) / (rm * 1.5 + 0.01);
	vec3 col;
	if (info.a < 0.5) {
		col = lt > 0.25 ? OL : OL_D;
	} else {
		float ic = cos(-ang), is = sin(-ang);
		float u = l.x * ic - l.y * is, w = l.x * is + l.y * ic;
		float m = 0.8 * earth_hash(floor((u + 40.0) / 3.2), floor((w + 40.0) / 3.2), seed)
				+ 0.2 * earth_hash(floor(u), floor(w), seed + 7.0);
		float l2 = lt + (m - 0.5) * 0.75;
		if (rm <= 1.6) col = lt > 0.0 ? RED : PLUM;
		else if (l2 > 0.42) col = (m > 0.9 && rm > 3.0) ? HI : TAN;
		else if (l2 > 0.26) col = SAND;
		else if (l2 > 0.08) col = RED;
		else if (l2 > -0.3) col = PLUM;
		else col = PLUM_D;
	}
	COLOR = vec4(col, 1.0);
}
