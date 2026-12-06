shader_type canvas_item;
render_mode blend_disabled;
// The Water bench's wet and frozen tiles (tileOverlay), per pixel on the GPU. Each 32 x 17
// art-px cell of the atlas is one tile's top face; its data (4 texels in t_data) holds the
// wet time left on the tile and its 8 neighbours, its frost and where the frost spreads
// from. The output is the overlay to draw over the tile: the wet darkening with its
// shimmer, then the frost, as one premixed colour and alpha.

uniform sampler2D t_data : filter_nearest;
uniform int cols = 32;
uniform int cells = 512;
uniform int rows = 16;      // the atlas's rows (its viewport's height / 17)
uniform float f;             // the frame counter (shimmer)
uniform float dark = 0.3;    // WETT dark
uniform float shim = 0.35;   // WETT shim
uniform float fade = 1.5;    // WETT fade (s)
uniform float edge = 2.0;    // WETT edge
uniform float rnd_sz = 0.3;  // WETT round
uniform float op_w = 1.0;
uniform float frost = 0.6;   // FRZT frost
uniform float op_f = 1.0;
uniform vec4 c_wet : source_color = vec4(0.0863, 0.1961, 0.3059, 1.0);
uniform vec4 c_hi : source_color = vec4(0.6157, 0.7725, 0.9333, 1.0);
uniform vec4 c_ibody : source_color = vec4(0.7608, 0.8863, 0.9686, 1.0);
uniform vec4 c_ish : source_color = vec4(0.4902, 0.702, 0.8902, 1.0);
uniform vec4 c_ihi : source_color = vec4(0.9608, 0.9804, 0.9961, 1.0);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p, float cs) {
	vec2 q = p / cs;
	vec2 i = floor(q);
	vec2 s = fract(q);
	vec2 u = s * s * (3.0 - 2.0 * s);
	float a = hash(i), b = hash(i + vec2(1.0, 0.0)), c = hash(i + vec2(0.0, 1.0)), d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

vec4 texel(int cell, int k) {
	int w = textureSize(t_data, 0).x;
	int idx = cell * 4 + k;
	return texelFetch(t_data, ivec2(idx % w, idx / w), 0);
}

// Over-blend layer (c, a) onto premixed (P, A).
void over(inout vec3 P, inout float A, vec3 c, float a) {
	P = c * a + P * (1.0 - a);
	A = a + A * (1.0 - a);
}

vec4 overlay(vec2 uv) {
	// The atlas: cols x rows cells of 32 x 17.
	vec2 full = vec2(float(cols) * 32.0, float(rows) * 17.0);
	vec2 pxp = floor(uv * full);
	int cx = int(pxp.x) / 32;
	int cy = int(pxp.y) / 17;
	int cell = cx + cy * cols;
	if (cell >= cells) return vec4(0.0);
	vec4 d0 = texel(cell, 0);
	vec4 d1 = texel(cell, 1);
	vec4 d2 = texel(cell, 2);
	vec4 d3 = texel(cell, 3);
	vec2 tile = d3.xy;
	float lx = pxp.x - float(cx) * 32.0;
	float ly = pxp.y - float(cy) * 17.0;
	// The pixel's ground point: the tile's top vertex is at ground_of(tile - 0.5).
	vec2 tp = tile - vec2(0.5);
	vec2 topv = vec2((tp.x - tp.y) * 16.0, (tp.x + tp.y) * 8.0); // art px of the top vertex (flat)
	float sx = topv.x + lx - 16.0;
	float sy = topv.y + ly;
	float X = sx;
	float Y = sy * 2.0;
	vec2 p = vec2((X + Y) / 32.0, (Y - X) / 32.0);
	if (floor(p.x + 0.5) != tile.x || floor(p.y + 0.5) != tile.y) return vec4(0.0);
	vec2 key = vec2(sx, sy);
	float nz = hash(key);
	float nz3 = vnoise(key, 3.0);
	float nz5 = vnoise(key, 5.0);
	vec3 P = vec3(0.0);
	float A = 0.0;
	float wl[9] = float[9](d0.x, d0.y, d0.z, d0.w, d1.x, d1.y, d1.z, d1.w, d2.x);
	float U = p.x + 0.5;
	float V = p.y + 0.5;
	float sg = clamp(rnd_sz, 0.05, 0.48);
	float egK = edge * 0.035;
	float sm = 0.0;
	float sl = 0.0;
	bool any_wet = false;
	for (int k = 0; k < 9; k++) {
		if (wl[k] <= 0.0) continue;
		any_wet = true;
		float a = tile.x + 0.5 + float(k % 3 - 1) - 0.5; // bench tile index a: its span [a, a + 1] in bench u
		float b = tile.y + 0.5 + float(k / 3 - 1) - 0.5;
		float fu = clamp(min(U - a + sg, a + 1.0 - U + sg) / (2.0 * sg), 0.0, 1.0);
		if (fu <= 0.0) continue;
		float fv = clamp(min(V - b + sg, b + 1.0 - V + sg) / (2.0 * sg), 0.0, 1.0);
		if (fv <= 0.0) continue;
		float ww = fu * fv;
		sm += ww;
		sl += ww * wl[k];
	}
	if (any_wet && d2.w < 0.5 && sm > 0.52 + egK * nz5) {
		float life = min(1.0, sl / sm / max(0.01, fade));
		if (!(life < 1.0 && nz3 > life)) {
			over(P, A, c_wet.rgb, dark * op_w);
			float s = sin(sx * 0.5 + sy * 1.3 - f * 0.05 + nz5 * 7.0);
			if (s > 0.985 - shim * 0.02 && nz > 0.8) over(P, A, c_hi.rgb, shim * 0.7 * op_w);
		}
	}
	// Frost: d2.y = life (0..1), d2.z = how far it has spread (ground px); d3.zw: its origin
	// relative to the tile's centre (ground px).
	if (d2.y > 0.0) {
		vec2 cg = vec2((tile.x - tile.y) * 16.0, (tile.x + tile.y) * 16.0);
		float dd = length(vec2(X, Y) - (cg + d3.zw));
		float R = d2.z;
		if (dd <= R + nz5 * 6.0 && !(d2.y < 1.0 && nz3 > d2.y)) {
			over(P, A, nz5 > 0.55 ? c_ibody.rgb : c_ish.rgb, frost * op_f);
			if (dd > R - 2.0) over(P, A, c_ihi.rgb, 0.6 * op_f);
		}
	}
	return A > 0.0 ? vec4(P / A, A) : vec4(0.0);
}

void fragment() {
	COLOR = overlay(UV);
}
