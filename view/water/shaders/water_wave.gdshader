shader_type canvas_item;
render_mode blend_disabled;
// The Water bench's height-field wave (waveProfile, linWave, waveItems), per pixel on the
// GPU. Pass A (pass = 0 colour, 1 data) finds, for each art pixel of the window, the
// front-most ground point whose column of water covers it (the bench draws columns back to
// front, so the last one wins) and writes its colour, or its data (tile diagonal band, how
// far it has turned into wet ground, film or wave, the film's soft edge). Pass B (pass = 2)
// cuts the window into one strip per tile diagonal for the back-to-front pass: the outline
// where the wave meets nothing, the blend into wet ground and the opacity.

uniform int pass = 0;
uniform vec2 win;          // the window's top left (art px, absolute)
uniform vec2 win_size = vec2(256.0, 128.0);
uniform float h_art;       // the ground the wave stands on (art px)
uniform vec2 front;        // the crest's middle (ground px, absolute)
uniform vec2 gdir;         // its direction (unit, ground px)
uniform float H;
uniform float w;
uniform float ep = 2.6;
uniform float Lb;
uniform float F;
uniform float lip;
uniform float trail;
uniform float bow;
uniform float film;
uniform float t;           // the frame counter
uniform float done_k;      // behindK's "done": how far the whole wave has gone to wet ground
uniform int diag0;         // the tile diagonal of band 0
uniform int bands = 16;
uniform float op = 1.0;
uniform vec4 c_out : source_color;
uniform vec4 c_body : source_color;
uniform vec4 c_hi : source_color;
uniform vec4 c_wet : source_color;
uniform sampler2D t_col : filter_nearest;  // pass B: pass A's colour
uniform sampler2D t_dat : filter_nearest;  // pass B: pass A's data

const vec3 WHITE = vec3(0.9569, 0.9804, 1.0); // #F4FAFF

vec3 mixc(vec3 a, vec3 b, float k) { return a + (b - a) * k; }

struct Prof { int n; vec2 s0; vec2 s1; float foam; bool film; bool glint; float a; float tail; float env; bool ok; };

Prof profile(float a, float h, float nz) {
	Prof r; r.n = 0; r.s0 = vec2(0.0); r.s1 = vec2(0.0); r.foam = 0.0; r.film = false; r.glint = false; r.a = a; r.tail = 1.0; r.env = 1.0; r.ok = false;
	if (a > F + lip) return r;
	if (a >= 0.0) {
		float k = a / F;
		if (k < 1.0) { r.s0 = vec2(0.0, h * pow(1.0 - k, 1.35)); r.n = 1; }
		if (a <= lip && h > 2.5) {
			float q = a / max(0.5, lip);
			vec2 s = vec2(h * (0.78 - 0.3 * q * q), h * (1.02 - 0.22 * q));
			if (r.n == 0) { r.s0 = s; r.n = 1; } else { r.s1 = s; r.n = 2; }
		}
		if (r.n == 0) return r;
		r.foam = 0.15 + 0.2 * nz;
	} else if (a >= -Lb) {
		float k = (a + Lb) / Lb;
		r.s0 = vec2(0.0, h * pow(k, 1.6) + film); r.n = 1;
		r.foam = k > 0.88 ? 0.25 + (k - 0.88) * 4.0 + 0.15 * nz : (k > 0.5 ? max(0.0, nz - 0.72) * 1.6 : 0.0);
	} else if (a >= -Lb - trail) {
		if (film <= 0.05) return r;
		float k = 1.0 - (-a - Lb) / max(1.0, trail);
		r.s0 = vec2(0.0, film * (0.45 + 0.55 * k)); r.n = 1;
		r.film = true; r.foam = 0.0; r.tail = k; r.ok = true;
		return r;
	} else {
		return r;
	}
	r.glint = !r.film && a < -1.0 && a > -Lb * 0.5 && nz > 0.9;
	r.ok = true;
	return r;
}

// linWave at ground point g.
Prof wave_at(vec2 g) {
	vec2 pd = vec2(-gdir.y, gdir.x);
	vec2 d = g - front;
	float a = dot(d, gdir);
	float l = dot(d, pd);
	float u = 2.0 * l / w;
	Prof none; none.ok = false; none.n = 0;
	if (abs(u) >= 1.0) return none;
	float env = sqrt(max(0.0, 1.0 - pow(abs(u), ep)));
	float a2 = a - bow * (1.0 - u * u);
	float wob = 1.0 + 0.09 * sin(l * 0.45 + t * 0.21) + 0.05 * sin(l * 1.1 - t * 0.33);
	float nz = sin(a * 0.9 + l * 0.37 - t * 0.15) * sin(l * 0.61 - a * 0.4 + t * 0.11);
	Prof r = profile(a2, H * env * wob, nz);
	if (r.ok) {
		r.env = env;
		if (r.film) r.s0.y *= min(1.0, env * 1.6);
	}
	return r;
}

float top_at(vec2 g) {
	Prof r = wave_at(g);
	return r.ok ? r.s0.y : 0.0;
}

float behind_k(Prof r) {
	float b = clamp((-r.a - Lb - 10.0) / max(6.0, trail * 0.95 - 10.0), 0.0, 1.0);
	float sm = b * b * b * (b * (b * 6.0 - 15.0) + 10.0);
	return max(sm, done_k);
}

// The column covering art pixel (sx, sy): the front-most ground Y. Returns found, and
// writes the colour and data.
bool column(float sx, float sy, out vec3 col, out vec4 dat) {
	float hmax = H * 1.1 + film + 2.0;
	float ytop = 2.0 * (sy + h_art + hmax + 1.0);
	float ybot = 2.0 * (sy + h_art - 1.0);
	float X = sx;
	vec3 sideC = mixc(c_body.rgb, c_out.rgb, 0.28);
	vec3 lowC = mixc(c_body.rgb, c_out.rgb, 0.5);
	vec3 dimC = mixc(c_body.rgb, c_out.rgb, 0.4);
	vec3 liteC = mixc(c_body.rgb, c_hi.rgb, 0.45);
	vec3 foamC = mixc(c_hi.rgb, WHITE, 0.55);
	for (int i = 0; i < 160; i++) {
		float Y = ytop - float(i) * 0.5;
		if (Y < ybot) break;
		vec2 g = vec2(X, Y);
		Prof r = wave_at(g);
		if (!r.ok) continue;
		float base = Y * 0.5 - h_art;
		for (int si = 0; si < 2; si++) {
			if (si >= r.n) break;
			vec2 s = si == 0 ? r.s0 : r.s1;
			float y0 = floor(base - s.y + 0.5);
			float y1 = floor(base - s.x + 0.5);
			if (sy < y0 || sy > y1) continue;
			vec3 c;
			if (sy == y0) {
				if (si == 0) {
					float dX = (top_at(g + vec2(0.8, 0.0)) - top_at(g - vec2(0.8, 0.0))) / 1.6;
					float dY = (top_at(g + vec2(0.0, 0.8)) - top_at(g - vec2(0.0, 0.8))) / 1.6;
					float nl = (0.6 * dX + 0.6 * dY + 0.53) / sqrt(dX * dX + dY * dY + 1.0);
					vec3 tc = nl > 0.8 ? c_hi.rgb : (nl > 0.55 ? liteC : (nl > 0.25 ? c_body.rgb : (nl > 0.0 ? dimC : sideC)));
					if (r.foam > 0.55) tc = foamC; else if (r.foam > 0.3) tc = nl > 0.4 ? foamC : c_hi.rgb;
					if (r.glint) tc = c_hi.rgb;
					c = tc;
				} else {
					c = r.foam > 0.3 ? foamC : c_hi.rgb;
				}
			} else if (sy == y1 && s.x > 0.5) {
				c = lowC;
			} else {
				c = sideC;
			}
			col = c;
			vec2 p = vec2((g.x + g.y) / 32.0, (g.y - g.x) / 32.0);
			int dg = int(floor(p.x + 0.5)) + int(floor(p.y + 0.5)) - diag0;
			float k = behind_k(r);
			if (r.film) k = min(1.0, k + 0.0);
			float se = clamp(r.env * 2.4, 0.0, 1.0);
			float st = clamp(r.tail * 3.0, 0.0, 1.0);
			float soft = r.film ? se * se * (3.0 - 2.0 * se) * st * st * (3.0 - 2.0 * st) : 1.0;
			dat = vec4(float(dg) / 255.0, k, r.film ? 1.0 : 0.5, soft);
			return true;
		}
	}
	return false;
}

vec4 shade_px(vec2 uv) {
	if (pass < 2) {
		vec2 lp = floor(uv * win_size);
		vec2 sp = win + lp;
		vec3 c;
		vec4 d;
		if (column(sp.x, sp.y, c, d)) {
			return pass == 0 ? vec4(c, 1.0) : d;
		}
		return vec4(0.0);
	} else {
		// uv over this slot's band strips: bands stacked down.
		float row = uv.y * float(bands);
		int b = int(floor(row));
		vec2 lp = vec2(uv.x, fract(row));
		vec2 px1 = 1.0 / win_size;
		vec4 col = texture(t_col, lp);
		vec4 d = texture(t_dat, lp);
		if (col.a < 0.5) return vec4(0.0);
		int band = int(round(d.r * 255.0));
		if (band != b) return vec4(0.0);
		bool is_film = d.b > 0.75;
		float k = d.g;
		vec3 c = col.rgb;
		if (!is_film && k < 0.12) {
			if (texture(t_col, lp + vec2(px1.x, 0.0)).a < 0.5 || texture(t_col, lp - vec2(px1.x, 0.0)).a < 0.5
					|| texture(t_col, lp + vec2(0.0, px1.y)).a < 0.5 || texture(t_col, lp - vec2(0.0, px1.y)).a < 0.5
					|| lp.x < px1.x || lp.x > 1.0 - px1.x)
				c = c_out.rgb;
		}
		if (k > 0.0) c = mixc(c, c_wet.rgb, min(0.85, k * 0.85));
		float a0 = is_film ? 0.6 : 0.94;
		return vec4(c, a0 * op * pow(1.0 - min(1.0, k), 1.3) * d.a);
	}
}

void fragment() {
	COLOR = shade_px(UV);
}
