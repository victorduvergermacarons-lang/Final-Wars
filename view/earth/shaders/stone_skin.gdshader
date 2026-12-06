// Stone Skin (the stone skin bench's look 3, "shader toward stone sprite colours",
// with the extra outline): the hero's own frame cut into 5 x 4 brick plates, each
// pixel's brightness 40% its plate's average and 60% its own, mapped through the
// stone ramp, seams darker, top and left edges lighter, 85% stone over 15% the
// hero's colour, black outline kept, and a 1 px dark rim round each covered
// section (left, right and top, never below the feet). Bands: 1 the legs (rows 0
// to -10 above the feet), 2 the torso (-11 to -21), 3 the head (-22 and up).
//
// mode 0: a hero's frame (the cell it samples), drawn into the Earth atlas. Each
//   band shows once its plates have arrived (band_t frames since it began forming;
//   each plate waits its own share of the stagger), with the arrival flash, the
//   crack on a hit and the glint at 3 stacks; elsewhere the hero's own pixels.
// mode 1: one plate (a piece flying on or dropping off): COLOR = (band, brick row,
//   brick column) / 255; only that plate's pixels and its rim pixels are kept.
shader_type canvas_item;
render_mode blend_disabled;

#include "earth_hash.gdshaderinc"

uniform int mode = 0;
uniform int cell = 48;
uniform int feet_x = 24;
uniform int feet_y = 39; // the bench's dy = y - 39
uniform int plate_w = 5;
uniform float tint = 0.85;
uniform float stagger = 0.45;
uniform float form_span = 21.0; // frames (0.35 s)
uniform vec3 band_t = vec3(-1.0); // frames since each band began forming (< 0: none)
uniform vec3 band_seed = vec3(0.0);
uniform int crack_band = 0; // the band cracking on a hit (0: none)
uniform float crack_t = 0.0;
uniform float glint_ph = -1.0; // frames into the glint's sweep (< 0: none)

varying vec4 code;

const vec3 OUTL1 = vec3(26.0, 13.0, 28.0);
const vec3 SPARK = vec3(236.0, 222.0, 192.0);

void vertex() {
	code = COLOR;
}

// Pixel (dx, dy) of the frame (feet at 0, 0), transparent outside its cell. A macro
// read in fragment(): the built-in TEXTURE can't be passed to a function on every
// renderer.
#define AT(DX, DY) ((DX) + feet_x < 0 || (DY) + feet_y < 0 || (DX) + feet_x >= cell || (DY) + feet_y >= cell \
		? vec4(0.0) : texelFetch(TEXTURE, base + ivec2((DX) + feet_x, (DY) + feet_y), 0))

bool opaque(vec4 c) { return c.a > 8.0 / 255.0; }
float lum(vec3 c) { return dot(c * 255.0, vec3(0.3, 0.59, 0.11)); }
int band_of(int dy) { return dy >= -10 ? 1 : (dy >= -21 ? 2 : 3); }
int plate_v() { return max(3, int(round(float(plate_w) * 0.8))); }
int brick_row(int dy) { return (dy + 400) / plate_v(); }
int brick_col(int dx, int dy) { return (dx + 400 + (brick_row(dy) & 1) * (plate_w >> 1)) / plate_w; }
int plate_id(int dx, int dy) { return band_of(dy) * 100000 + brick_row(dy) * 300 + brick_col(dx, dy); }

vec3 ramp(float l) {
	vec3 GR[10] = vec3[](vec3(36, 21, 39), vec3(47, 34, 49), vec3(74, 54, 49), vec3(91, 68, 51), vec3(105, 82, 62),
			vec3(121, 96, 72), vec3(137, 119, 98), vec3(153, 134, 109), vec3(166, 146, 120), vec3(178, 160, 134));
	float t = clamp((l - 12.0) / (230.0 - 12.0), 0.0, 1.0);
	float x = t * 9.0;
	int i = min(8, int(floor(x)));
	return mix(GR[i], GR[i + 1], x - float(i));
}

// How far plate p of a band that began forming `t` frames ago has flown (0 to 1).
float arrived(int p, float seed, float t) {
	float dl = earth_hash(float(p), seed, 1.0) * stagger;
	float g = t / max(1.0, form_span);
	return clamp((g - dl) / (1.0 - dl + 1e-6), 0.0, 1.0);
}

float band_val(vec3 v, int b) { return b == 1 ? v.x : (b == 2 ? v.y : v.z); }

void fragment() {
	ivec2 texel = ivec2(floor(UV / TEXTURE_PIXEL_SIZE));
	ivec2 base = (texel / cell) * cell;
	ivec2 l = texel - base;
	int dx = l.x - feet_x;
	int dy = l.y - feet_y;
	vec4 c = AT(dx, dy);
	// The pixel's owner: itself if opaque, else the opaque neighbour whose rim it is.
	int ox = dx;
	int oy = dy;
	bool rim = false;
	if (!opaque(c)) {
		if (dy > 0) {
			ox = 9999;
		} else if (opaque(AT(dx - 1, dy))) {
			ox = dx - 1;
		} else if (opaque(AT(dx + 1, dy))) {
			ox = dx + 1;
		} else if (opaque(AT(dx, dy + 1))) {
			oy = dy + 1;
		} else {
			ox = 9999;
		}
		rim = ox != 9999;
	}
	// The stone colour (0-255) of an opaque pixel: 40% its plate's average brightness
	// and 60% its own through the ramp, the plate's shade, seams and lit edges, tint.
	vec3 st = c.rgb * 255.0;
	float lc = lum(c.rgb);
	if (opaque(c) && lc >= 12.0) {
		int p0 = plate_id(dx, dy);
		int pv = plate_v();
		int ry = brick_row(dy);
		int y0 = ry * pv - 400;
		int x0 = brick_col(dx, dy) * plate_w - 400 - (ry & 1) * (plate_w >> 1);
		int b0 = band_of(dy);
		float sum = 0.0;
		float n = 0.0;
		for (int j = 0; j < 8; j++) {
			if (j >= pv) break;
			int yy = y0 + j;
			if (band_of(yy) != b0) continue;
			for (int i = 0; i < 8; i++) {
				if (i >= plate_w) break;
				vec4 q = AT(x0 + i, yy);
				float lq = lum(q.rgb);
				if (opaque(q) && lq >= 12.0) {
					sum += lq;
					n += 1.0;
				}
			}
		}
		float m = 0.4 * sum / max(n, 1.0) + 0.6 * lc;
		vec3 col0 = ramp(m) * (1.0 + (earth_hash(float(p0), 7.0, 3.0) - 0.5) * 0.08);
		bool sr = plate_id(dx + 1, dy) != p0 && opaque(AT(dx + 1, dy));
		bool sd = plate_id(dx, dy + 1) != p0 && opaque(AT(dx, dy + 1));
		bool su = plate_id(dx, dy - 1) != p0 && opaque(AT(dx, dy - 1));
		bool sl = plate_id(dx - 1, dy) != p0 && opaque(AT(dx - 1, dy));
		if (sr || sd) col0 *= 0.72;
		else if (su || sl) col0 = min(col0 * 1.07, vec3(255.0));
		st = mix(st, col0, tint);
	}
	if (mode == 1) {
		int want = int(round(code.r * 255.0)) * 100000 + int(round(code.g * 255.0)) * 300 + int(round(code.b * 255.0));
		if ((!opaque(c) && !rim) || plate_id(ox, oy) != want) discard;
		COLOR = vec4((rim ? OUTL1 : st) / 255.0, 1.0);
	} else {
		COLOR = c;
		if (!opaque(c) && !rim) {
			COLOR = vec4(0.0);
		} else {
			int b = band_of(oy);
			float t = band_val(band_t, b);
			int p = plate_id(ox, oy);
			if (t >= 0.0 && arrived(p, band_val(band_seed, b), t) >= 1.0) {
				vec3 col = rim ? OUTL1 : st;
				if (!rim && crack_band == b && earth_hash(float(dx), float(dy), 9.0 + float((int(crack_t) >> 2) & 1)) < 0.28) {
					col = OUTL1;
				}
				if (arrived(p, band_val(band_seed, b), t - 3.0) < 1.0) {
					col = mix(col, SPARK, 0.55);
				} else if (glint_ph >= 0.0 && glint_ph <= 30.0) {
					float d = float(dx) - float(dy) * 0.6 - (glint_ph * 1.6 - 20.0);
					if (d >= 0.0 && d < 3.0) col = mix(col, SPARK, 0.5);
				}
				COLOR = vec4(clamp(col, 0.0, 255.0) / 255.0, 1.0);
			} else if (rim) {
				COLOR = vec4(0.0);
			}
		}
	}
}
