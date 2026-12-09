// The fire fluid, one pass at a time (fire physics phase 1). A port of the step() of
// fire-ability-reference.html: every per-cell loop there is a pass here.
// Each pass is a canvas_item shader on a SubViewport the size of the state atlas
// (4 x 2 slots of 128 x 128 cells, half floats); FireSim chains them in tree order,
// so a pass reads the textures of the passes before it in the same frame, and the
// first passes read the last passes' textures from the frame before.
// PASS is #defined by FireSim before this file is included.

const int SW = 128;          // cells per slot side (the reference W = H)
const float ZC = 13.0;       // chest height in reference px (heights x1.55 when drawn)

uniform sampler2D t_fa : filter_nearest;   // F, fu, fv, AG
uniform sampler2D t_fb : filter_nearest;   // D, B, Z0, AH
uniform sampler2D t_fc : filter_nearest;   // ZH, ZL (lift memory: tall pillars cool less, air physics)
uniform sampler2D t_fd : filter_nearest;   // the flame's side (air physics): OW owner, TS turned share, SF flung out of a spin, SH spin hold
uniform sampler2D t_w1 : filter_nearest;   // the air this step (air physics): wind u, v, lift, air left
uniform sampler2D t_w2 : filter_nearest;   // spin, cut, the side of the strongest wind, carry
uniform sampler2D t_air_el : filter_nearest; // per-slot air items (AirField.pack), 5 texels each (count prm(7).x)
uniform sampler2D t_air : filter_nearest;  // u, v (and pass data in z, w)
uniform sampler2D t_sol : filter_nearest;  // sol (0 open, 1 solid unit or wall, 2 slot border), edge factor
uniform sampler2D t_prm : filter_nearest;  // per-slot parameters, row = slot
uniform sampler2D t_src : filter_nearest;  // per-slot fluid sources, row = slot, 4 texels each (count prm(0).w)
uniform sampler2D t_gsrc : filter_nearest; // per-slot ground sources (patches, water on the ground; count prm(5).y)
uniform sampler2D t_wall : filter_nearest; // walls per cell (red > 0.5)
uniform sampler2D t_a : filter_nearest;    // generic inputs, named per pass
uniform sampler2D t_b : filter_nearest;
uniform sampler2D t_c : filter_nearest;
uniform sampler2D t_d : filter_nearest;
uniform sampler2D t_e : filter_nearest;
uniform sampler2D t_g : filter_nearest;
uniform int n_jac = 0;     // unused, kept for passes that may need a count
uniform float band_rows = 15.0;
uniform float height_scale = 1.55;
uniform int blue_ramp = 0;
// The shared air rules (air-physics-abilities.md, approved 2026-11-29; set from AirRulesDef).
uniform float r_fpush = 0.06;
uniform float r_blow_at = 3.5;
uniform float r_blow = 0.05;
uniform float r_fbreak = 0.2;
uniform float r_flift = 1.0;
uniform float r_spin_lift = 0.5;
uniform float r_starve = 0.10;
uniform float r_ally_push = 0.15;
uniform float r_heat_amt = 60.0;
uniform float r_enemy_mul = 2.5;
uniform float r_air_drag = 0.02;
uniform float r_spin_top = 12.0;
uniform float r_spin_wrap = 0.25;
uniform float r_spin_heat = 30.0;
uniform int side_outlines = 1; // ally green, enemy red, turned gold (FireSim.side_outlines)
// The fire's look (fire-splashback, 2026-12): 1 at High quality: no checker, smoothed colour,
// the darker shading only on the outline, cooler fire see-through, the burst drawn like the
// bench at first; 0 at Low: the dithered look as before (user choice).
uniform int new_look = 1;
// The verb rules (air physics phase 2; AirRulesDef, approved 2026-11-29).
uniform float r_turn_at = 0.4;
uniform float r_turn_speed = 2.6;
uniform float r_turn_heat = 1.6;
uniform float r_seek = 0.25;
uniform float r_turn_ahead = 6.0;
uniform float r_turn_chain = 25.0;
uniform float r_turn_air = 0.1;
uniform float r_turn_burn = 7.0;
uniform float r_turn_near = 9.0;
uniform float r_turn_fade = 0.22;
uniform float r_turn_min = 0.15;
uniform float r_turn_cool = 0.3;
uniform float r_turn_keep = 0.35;
uniform float r_turn_thin = 2.0;
uniform float r_spin_zone = 5.0;
uniform float r_spin_pull = 0.5;
uniform float r_spin_esc = 0.8;
uniform float r_spin_fling = 2.0;
uniform float r_spin_brake = 0.15;
uniform float r_spin_ring = 1.6;
uniform float r_spin_hold = 0.4;
uniform float r_spin_orbit = 0.8;
uniform float r_spin_keep = 0.25;
uniform float r_spin_flung_keep = 0.8;
uniform float r_neut_slow = 0.15;
uniform float r_lift_heat = 1.3;
uniform float r_suf_damp = 0.03;
uniform float r_starve_pull = 0.35;
uniform float r_starve_spin = 0.6;
uniform float r_starve_cool = 0.25;
uniform float r_fling_v = 1.6;
uniform float r_sphere_heat = 40.0;
uniform float r_tor_pull = 0.8;
uniform float r_tor_lift = 0.12;
uniform float r_tor_top = 20.0;
uniform float r_tor_heat = 0.7;
uniform float r_tor_src = 0.05;
uniform float r_tor_sources = 3.0;
uniform float r_vortex_heat = 2.0;
uniform float r_snare_enemy = 1.6;

struct Ctx { ivec2 cell; ivec2 so; ivec2 lc; int slot; };
// Godot shaders have no mutable globals: every helper takes the fragment's Ctx X.
#define LC X.lc
#define SO X.so
#define SLOT X.slot

Ctx locate(vec2 frag) {
	Ctx c;
	c.cell = ivec2(floor(frag));
	c.lc = c.cell % SW;
	c.so = c.cell - c.lc;
	c.slot = (c.so.x / SW) + (c.so.y / SW) * 4;
	return c;
}

#define at(t, p) texelFetch(t, X.so + clamp(p, ivec2(0), ivec2(SW - 1)), 0)
#define prm(k) texelFetch(t_prm, ivec2(k, X.slot), 0)
#define sol_at(p) (at(t_sol, p).x)
#define is_sol(p) (at(t_sol, p).x > 0.5)
#define is_unit(p) (at(t_sol, p).x > 0.5 && at(t_sol, p).x < 1.5)

float hash(ivec2 c, float frame, float salt) {
	uint h = uint(c.x) * 374761393u + uint(c.y) * 668265263u + uint(int(frame)) * 2246822519u + uint(int(salt * 977.0)) * 3266489917u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	h = h ^ (h >> 16u);
	return float(h & 16777215u) / 16777216.0;
}

// Bilinear sample of a texture at a local point (the reference's advP / adv inner part).
vec4 bil(Ctx X, sampler2D t, vec2 p) {
	vec2 q = clamp(p, vec2(0.5), vec2(float(SW) - 1.5));
	ivec2 a = ivec2(floor(q));
	vec2 s = q - vec2(a);
	vec4 d00 = at(t, a), d10 = at(t, a + ivec2(1, 0)), d01 = at(t, a + ivec2(0, 1)), d11 = at(t, a + ivec2(1, 1));
	return (1.0 - s.x) * ((1.0 - s.y) * d00 + s.y * d01) + s.x * ((1.0 - s.y) * d10 + s.y * d11);
}

#define STEPPING (prm(0).x > 0.5)
#define AIR_STEP (prm(0).x > 0.5 && prm(0).y > 0.5)

// The whole cell state, as the reference keeps it in its arrays.
struct Cell { float F; float fu; float fv; float AG; float D; float B; float Z0; float AH; float ZH; float u; float v;
	float ZL; float OW; float TS; float SF; float SH; };

// The air physics' state (ZL, OW, TS, SF, SH) is read from t_fd and fc.y.
Cell load(Ctx X, sampler2D fa, sampler2D fb, sampler2D fc, sampler2D air, ivec2 lc) {
	vec4 a = at(fa, lc), b = at(fb, lc), c = at(fc, lc), w = at(air, lc), d = at(t_fd, lc);
	Cell k;
	k.F = a.x; k.fu = a.y; k.fv = a.z; k.AG = a.w;
	k.D = b.x; k.B = b.y; k.Z0 = b.z; k.AH = b.w;
	k.ZH = c.x; k.u = w.x; k.v = w.y;
	k.ZL = c.y; k.OW = d.x; k.TS = d.y; k.SF = d.z; k.SH = d.w;
	return k;
}

// The bench's sides, from the owner relative to the air's caster (o = OW x side):
// ally 0.2..1.15, turned >= 1.15, enemy < -0.2 (and fire of neither side counts as enemy).
bool is_ally(float o) { return o > 0.2 && o < 1.15; }
bool is_turned(float o) { return o >= 1.15; }

// The air's special items (spins, spheres, starves, lifts, snares) come first in t_air_el:
// prm(7).w of them. Element: t0 (kind, x, y, amp) t1 (gam, q, rc, lift) t2 (reach, R or rv,
// th, ox) t3 (down, starve, vx, vy) t4 (carry, side, vis, flags).
// vis: 1 vortex, 2 tornado, 3 eye, 4 sphere, 5 updraft, 6 suffocate, 7 drain, 8 press, 11 snare.
// flags: 1 leaves allies alone, 2 smothers ally flame, 4 on an enemy (sphere), 8 lit by ally
// fire (lifts), 16 a fire tornado, 32 flinging (sphere).
vec4 ael(int slot, int i, int t) { return texelFetch(t_air_el, ivec2(i * 5 + t, slot), 0); }
bool has_flag(float flags, int b) { return (int(flags + 0.5) & b) != 0; }
// The side of a unit next to a cell (prm 8..15 .w: +1 the viewer's side, -1 hostile), 0 if none.
float unit_side(Ctx X, ivec2 p) {
	int nu = int(prm(3).w);
	for (int k = 0; k < 8; k++) {
		if (k >= nu) break;
		vec4 un = prm(8 + k);
		if (length(vec2(p) - un.xy) <= un.z + 0.5) return un.w;
	}
	return 0.0;
}
// The push this window feels (FireEffects): prm(16) = (turn mode: 1 a push, the cut's share,
// 0 none; target x, y; has a target), prm(17) = (push direction x, y; caster x, y),
// prm(18) = (the push's caster's side; its target staggered; air near lately (outlines); a vortex).

float z_of(float Z0, float ZH, float AH, float AG) {
	float z = Z0 + ZH;
	if (abs(AH) > 0.01) z += AH * (1.0 - pow(0.95, AG)) * 20.0;
	return max(z, -ZC + 1.0);
}

uniform sampler2D t_tile : filter_nearest;
uniform sampler2D t_occ : filter_nearest; // per slot, band and screen column: what can draw there (pass 35)
uniform int use_occ = 1; // FireSim.optimize
uniform sampler2D t_g1 : filter_nearest;
uniform sampler2D t_g2 : filter_nearest;

float vnoise(Ctx X, ivec2 lc, float cs, float salt) {
	vec2 f = vec2(lc) / cs;
	ivec2 i = ivec2(floor(f));
	vec2 s = f - vec2(i);
	vec2 u = s * s * (3.0 - 2.0 * s);
	float sd = float(X.slot) * 31.0 + salt;
	float a = hash(i, sd, 1.0), b = hash(i + ivec2(1, 0), sd, 1.0), c = hash(i + ivec2(0, 1), sd, 1.0), d = hash(i + ivec2(1, 1), sd, 1.0);
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}
vec4 tile_at(Ctx X, ivec2 lc) { return texelFetch(t_tile, ivec2(X.so / 16) + lc / 16, 0); }

#if PASS == 0
// ---- SOL: solids from the slot's units and walls, plus the open edge's fade ----
void fragment() {
	Ctx X = locate(FRAGCOORD.xy);
	float s = 0.0;
	if (LC.x == 0 || LC.y == 0 || LC.x == SW - 1 || LC.y == SW - 1) s = 2.0;
	else {
		if (texelFetch(t_wall, X.cell, 0).x > 0.5) s = 1.0;
		int nu = int(prm(3).w);
		for (int k = 0; k < 8; k++) {
			if (k >= nu) break;
			vec4 un = prm(8 + k);
			if (length(vec2(LC) - un.xy) <= un.z) s = 1.0;
		}
	}
	float m = float(min(min(LC.x, LC.y), min(SW - 1 - LC.x, SW - 1 - LC.y)));
	float edge = m < 8.0 ? 0.55 + 0.45 * m / 8.0 : 1.0;
	COLOR = vec4(s, edge, 0.0, 0.0);
}
#endif

#if (PASS >= 1 && PASS <= 4) || PASS == 38
// ---- INJECT: wind, then this step's sources ----
Cell inject(Ctx X) {
	// A window that moved (FireSim.shift, 2026-12-04): last step's state is read where it
	// now lies; what comes in over the edge starts empty.
	ivec2 sh = ivec2(prm(19).xy);
	ivec2 from = LC + sh;
	bool outside = from.x < 0 || from.y < 0 || from.x >= SW || from.y >= SW;
	Cell k = load(X, t_fa, t_fb, t_fc, t_air, from);
	if (prm(5).x > 0.5 || outside) { // a slot taken anew starts empty
		k.F = 0.0; k.fu = 0.0; k.fv = 0.0; k.AG = 0.0; k.D = 0.0; k.B = 0.0; k.Z0 = 0.0; k.AH = 0.0; k.ZH = 0.0; k.u = 0.0; k.v = 0.0;
		k.ZL = 0.0; k.OW = 0.0; k.TS = 0.0; k.SF = 0.0; k.SH = 0.0;
	}
	if (!STEPPING || is_sol(LC)) return k;
	float own0 = prm(5).w; // the slot's flames' side (+1 the viewer's side, -1 hostile to the viewer)
	float oxy = at(t_w1, LC).w; // the air left here (air physics: fire needs air)
	bool edge2 = LC.x < 2 || LC.y < 2 || LC.x > SW - 3 || LC.y > SW - 3;
	vec4 p3 = prm(3), p4 = prm(4), p2 = prm(2);
	float fr = prm(0).z;
	float ax = p4.x, ay = p4.y;
	if (p4.z != 0.0) { k.u += (-p4.z - k.u) * 0.03; }
	// The contact explosion (boom) runs after this step's forces now: the BOOM passes (42-45).
	int ns = int(prm(0).w);
	vec2 P = vec2(LC);
	for (int s = 0; s < 64; s++) {
		if (s >= ns) break;
		vec4 a = texelFetch(t_src, ivec2(s * 4, SLOT), 0);
		vec4 b = texelFetch(t_src, ivec2(s * 4 + 1, SLOT), 0);
		vec4 c = texelFetch(t_src, ivec2(s * 4 + 2, SLOT), 0);
		vec4 e = texelFetch(t_src, ivec2(s * 4 + 3, SLOT), 0);
		int type = int(a.x + 0.5);
		float own = e.y != 0.0 ? e.y : own0; // a source's side (float 13), else the slot's
		if (type == 1) {
			// emit(sx, sy, ax, ay, rad, temp, launch, wob, zz, ah, d0, bt)
			vec2 sp = a.yz; vec2 dir = vec2(a.w, b.x); float rad = b.y;
			if (LC.x < 1 || LC.y < 1 || LC.x > SW - 2 || LC.y > SW - 2) continue;
			vec2 lo = floor(sp) - vec2(ceil(rad) + 1.0), hi = floor(sp) + vec2(ceil(rad) + 2.0);
			if (P.x < lo.x || P.y < lo.y || P.x > hi.x || P.y > hi.y) continue;
			float d = length(P - sp);
			if (d > rad) continue;
			float w = 1.0 - d / (rad + 0.35);
			k.F = max(k.F, b.z * min(1.0, 0.3 + w * 1.2) * max(0.15, oxy));
			k.AG = 0.0; k.D = c.w; k.B = e.x; k.ZH = 0.0; k.Z0 = c.y; k.AH = c.z;
			k.OW = own; k.TS = 0.0;
			float wob = c.x, launch = b.w;
			k.fu = (dir.x - dir.y * wob) * launch; k.fv = (dir.y + dir.x * wob) * launch;
		} else if (type == 2) {
			// pburst(cx, cy, R, T, S, zz, ring): a dome, or a ring
			if (edge2) continue;
			vec2 cp = a.yz; float R = a.w, T = b.x, S = b.y, zz = b.z, ring = b.w;
			vec2 xy = P - round(cp);
			float d = length(xy);
			if (d > R) continue;
			float q = d / R, w = 1.0 - q;
			vec2 n = d > 0.0 ? xy / d : vec2(0.0);
			float jit = 0.8 + 0.4 * hash(LC, fr, 11.0 + float(s));
			float rw = ring > 0.5 ? pow(q, 1.5) : 1.0;
			if (rw < 0.2) continue;
			float dh = R * 0.35;
			k.F = max(k.F, ring > 0.5 ? T * jit * rw : T * min(1.0, 0.35 + w) * jit);
			k.B = max(k.B, 0.6 + 0.4 * w); k.AG = 0.0; k.ZH = 0.0;
			k.Z0 = zz + (ring > 0.5 ? 0.0 : dh * sqrt(max(0.0, 1.0 - q * q))); k.AH = 0.0;
			k.OW = own; k.TS = 0.0;
			k.D = max(k.D, 0.5);
			float spd = S * (0.25 + 0.75 * q) * jit;
			k.fu = n.x * spd; k.fv = n.y * spd;
			k.u += n.x * S * 0.5 * w; k.v += n.y * S * 0.5 * w;
		} else if (type == 3) {
			// a single flame cell (lick, burnUnit): sets F (max), B, D, Z0, and its speed
			if (edge2) continue;
			if (any(notEqual(LC, ivec2(round(a.yz))))) continue;
			k.F = max(k.F, a.w); k.B = b.x; k.AG = 0.0; k.D = b.y; k.ZH = 0.0; k.Z0 = b.z; k.AH = 0.0;
			k.OW = own; k.TS = 0.0;
			k.fu = b.w; k.fv = c.x;
		} else if (type == 4) {
			// air: 0 radial push (jet), 1 swirl toward a vortex (inferno), 2 a uniform push in a square
			vec2 cp = a.yz; float r = a.w; int mode = int(b.x + 0.5); float kk = b.y;
			vec2 xy = P - round(cp);
			if (mode == 2) {
				if (abs(xy.x) <= r && abs(xy.y) <= r && !edge2) { k.u += b.z * kk; k.v += b.w * kk; }
				continue;
			}
			vec2 rel = P - cp; float d = length(xy);
			if (mode == 0) {
				if (d < 1.0 || d > r) continue;
				k.u += xy.x / d * kk * (1.0 - d / r); k.v += xy.y / d * kk * (1.0 - d / r);
			} else {
				if (d < 2.0 || d > r || edge2) continue;
				float w = kk * 20.0 * (1.0 - d / r);
				float tu = (-xy.y / d) * w - xy.x / d * w * 0.15, tv = (xy.x / d) * w - xy.y / d * w * 0.15;
				k.u += (tu - k.u) * 0.05; k.v += (tv - k.v) * 0.05;
			}
		} else if (type == 6 || type == 7) {
			// water: 7 in the air cools the flame cells it passes (F x (1 - k)); 6 on the
			// ground puts out the flames near the floor (the ground pass zeroes its heat and wets it)
			float d = length(P - a.yz);
			if (d > a.w) continue;
			if (type == 7) k.F *= 1.0 - clamp(b.x, 0.0, 1.0);
			else if (z_of(k.Z0, k.ZH, k.AH, k.AG) < -ZC + 8.0) k.F = 0.0;
		}
	}
	return k;
}
void fragment() {
	Ctx X = locate(FRAGCOORD.xy);
	Cell k = inject(X);
#if PASS == 1
	COLOR = vec4(k.F, k.fu, k.fv, k.AG);
#elif PASS == 2
	COLOR = vec4(k.D, k.B, k.Z0, k.AH);
#elif PASS == 3
	COLOR = vec4(k.ZH, k.ZL, 0.0, 0.0);
#elif PASS == 38
	COLOR = vec4(k.OW, k.TS, k.SF, k.SH);
#else
	COLOR = vec4(k.u, k.v, 0.0, 0.0);
#endif
}
#endif

#if (PASS >= 5 && PASS <= 9) || PASS == 39 || PASS == 40
// ---- FORCES: thrust, heating, widening, jet push, drag, contact with units ----
// Reads the inject outputs as t_fa, t_fb, t_fc, t_air.
float J(Ctx X, ivec2 lc) { vec4 a = at(t_fa, lc); vec4 b = at(t_fb, lc); return a.x * (1.0 - b.y); }
void fragment() {
	Ctx X = locate(FRAGCOORD.xy);
	Cell k = load(X, t_fa, t_fb, t_fc, t_air, LC);
	vec4 ct1 = vec4(0.0), ct2 = vec4(0.0);
	float fl = k.F;
	// ---- the air (air physics): its wind drives the fire's air; air with neither wind nor
	// flame in it slows down (only in windows the air has reached lately: prm(7).y) ----
	vec4 w1 = at(t_w1, LC), w2 = at(t_w2, LC);
	bool aired = prm(7).y > 0.5;
	if (STEPPING && !is_sol(LC) && aired) {
		if (abs(w1.x) + abs(w1.y) > 0.04) { k.u += 0.15 * (w1.x - k.u); k.v += 0.15 * (w1.y - k.v); }
		else if (k.F < 0.02) { k.u *= 1.0 - r_air_drag; k.v *= 1.0 - r_air_drag; }
		// carry (the bench's carryFlame): fronts and elements with carry drag the flame they pass
		if (fl >= 0.02 && w2.w > 0.0 && abs(k.OW) < 1.15) {
			float wm = length(w1.xy);
			if (wm >= 0.05) {
				float kc = w2.w * (is_ally(k.OW * w2.z) ? r_ally_push : 1.0);
				vec2 n = w1.xy / wm;
				float al = k.fu * n.x + k.fv * n.y;
				if (al < wm) { k.fu += kc * (wm - al) * n.x; k.fv += kc * (wm - al) * n.y; k.D = max(k.D, 0.5); }
			}
		}
	}
	// lifts fed by ally fire (Updraft, Tornado, the eye; the CPU judges "fed"): a source of heat
	// at the centre, or, for a Tornado, sources of fire circling inside it (air physics)
	if (STEPPING && !is_sol(LC) && aired) {
		int nsp = int(prm(7).w);
		float temp = prm(7).z;
		vec2 P = vec2(LC);
		for (int i = 0; i < 12; i++) {
			if (i >= nsp) break;
			vec4 t0 = ael(SLOT, i, 0), t1 = ael(SLOT, i, 1), t4 = ael(SLOT, i, 4);
			int vis = int(t4.z + 0.5);
			if (t0.w <= 0.0 || !has_flag(t4.w, 8) || !(vis == 2 || vis == 3 || vis == 5)) continue;
			float a = t0.w, rc = t1.z, side = t4.y;
			if (vis == 2) { // a fire tornado: n sources turning at 0.55 core radii
				int n = int(r_tor_sources + 0.5);
				for (int s2 = 0; s2 < 6; s2++) {
					if (s2 >= n) break;
					float ang = prm(0).z * 0.12 * sign(t1.x + 1e-6) + float(s2) * 6.2832 / float(n);
					vec2 c = t0.yz + vec2(cos(ang), sin(ang)) * rc * 0.55;
					if (any(notEqual(LC, ivec2(round(c))))) continue;
					float t = temp * r_tor_heat * a;
					if (k.F < t && !(k.OW * side < -0.2 && k.F > 0.2)) {
						float add = r_tor_src * (t - k.F);
						k.OW = (k.OW * k.F + add * side) / (k.F + add);
						if (is_ally(k.OW * side)) k.OW = side * max(k.OW * side, 1.0);
						k.TS = 0.0; k.F += add;
						k.fu = -sin(ang) * abs(t1.x) * 0.6; k.fv = cos(ang) * abs(t1.x) * 0.6;
						k.ZH = max(k.ZH, 12.0 + 8.0 * float(s2) / float(n)); k.ZL = 1.0;
					}
				}
				continue;
			}
			float rr = max(1.5, rc * 0.7), d = length(P - t0.yz);
			if (d > rr) continue;
			float t = temp * r_lift_heat * a * (1.0 - 0.5 * d / rr);
			if (k.F < t && !(k.OW * side < -0.2 && k.F > 0.2)) {
				float add = 0.08 * (t - k.F);
				k.OW = (k.OW * k.F + add * side) / (k.F + add);
				if (is_ally(k.OW * side)) k.OW = side * max(k.OW * side, 1.0);
				k.TS = 0.0; k.F += add; k.fu *= 0.9; k.fv *= 0.9;
				k.ZH = max(k.ZH, 6.0 + 10.0 * (1.0 - d / rr)); k.ZL = 1.0;
			}
		}
		fl = k.F;
	}
	if (STEPPING && !is_sol(LC) && fl >= 0.02) {
		vec4 p1 = prm(1), p2 = prm(2), p3 = prm(3);
		float fr = prm(0).z;
		float heat = p1.x, hts = p1.y, thrust = p1.z, tts = p1.w;
		float widen = p2.y, push = p2.z, brk = p3.x;
		float s = length(vec2(k.fu, k.fv));
		if (k.AG < tts && s > 0.05) { k.fu += k.fu / s * thrust; k.fv += k.fv / s * thrust; }
		if (k.AG < hts && k.B < 0.3) k.F = min(5.0, k.F + heat * w1.w);
		float ag = min(1.0, k.AG / 25.0), kw = widen * ag;
		k.fu -= kw * 0.5 * (at(t_fa, LC + ivec2(1, 0)).x - at(t_fa, LC - ivec2(1, 0)).x);
		k.fv -= kw * 0.5 * (at(t_fa, LC + ivec2(0, 1)).x - at(t_fa, LC - ivec2(0, 1)).x);
		if (k.B > 0.3 && push > 0.0) {
			float gx = 0.5 * (J(X, LC + ivec2(1, 0)) - J(X, LC - ivec2(1, 0))), gy = 0.5 * (J(X, LC + ivec2(0, 1)) - J(X, LC - ivec2(0, 1)));
			float kp = 0.25 * push;
			k.fu -= kp * gx; k.fv -= kp * gy; k.u -= kp * 0.4 * gx; k.v -= kp * 0.4 * gy;
			k.D = min(1.0, k.D + 0.1 * min(1.0, length(vec2(gx, gy))));
		}
		k.fu *= 0.992; k.fv *= 0.992;
		float opp = s > 0.05 ? -(k.fu * k.u + k.fv * k.v) / s : 0.0;
		k.D = min(1.0, k.D + 0.2 * max(0.0, opp - 0.25));
		// ---- the air's verb rules by side (the bench's fireStep, air physics phases 1 and 2) ----
		if (aired) {
			float o = k.OW * w2.z; // the owner as the air's caster sees it
			bool tu = abs(k.OW) >= 1.15; // turned flame, whoever turned it
			bool al = !tu && is_ally(o), en = !al && !tu;
			float temp = prm(7).z;
			int nsp = int(prm(7).w);
			int step_n = int(prm(0).z);
			vec4 p16 = prm(16), p17 = prm(17), p18 = prm(18);
			vec2 P = vec2(LC);
			bool capd = false;
			// spheres (the bench's SPH) and spins (SPE): enemy flame braked, held on the ring, flung
			for (int i = 0; i < 12; i++) {
				if (i >= nsp || capd) break;
				vec4 t0 = ael(SLOT, i, 0), t1 = ael(SLOT, i, 1), t2 = ael(SLOT, i, 2), t4 = ael(SLOT, i, 4);
				int vis = int(t4.z + 0.5);
				if (t0.w <= 0.0 || !(vis == 1 || vis == 2 || vis == 3 || vis == 4)) continue;
				float esd = t4.y, oe = k.OW * esd; // the owner as this element's caster sees it
				float sg = t1.x < 0.0 ? -1.0 : 1.0, sp = abs(t1.x);
				vec2 dd = P - t0.yz;
				if (vis == 4) {
					float R = t2.y, d = length(dd);
					if (d > R + 3.0 || d < 1.0) continue;
					vec2 u = dd / d;
					if (has_flag(t4.w, 4)) { // on an enemy: his flame is spun round and flung out
						if (oe < -0.2 && fl > 0.03) capd = true; else continue;
					} else {
						capd = true;
						if (has_flag(t4.w, 32)) { // flinging: everything out all round
							if (oe > 0.2) { k.fu = u.x * r_fling_v; k.fv = u.y * r_fling_v; k.u += 0.3 * (k.fu - k.u); k.v += 0.3 * (k.fv - k.v); k.D = 0.0; k.B = 0.0; }
							break;
						}
						if (fl <= 0.04) break;
						if (oe < 0.2 || oe >= 1.15) { k.OW = esd; k.TS = 0.0; } // caught: turned to the caster's side
						float cap = temp * (1.0 + r_sphere_heat / 100.0);
						if (k.F < cap) k.F = min(cap, k.F + 0.02 * r_sphere_heat / 100.0 + 0.004);
					}
					// spun round the bubble (the bench's spinCell, ring = R)
					float vr = k.fu * u.x + k.fv * u.y;
					if (vr > r_spin_esc && (k.SF > 0.15 || d > R * 1.5)) break;
					if (d > R * 1.5) break;
					int per = max(2, int(round(r_spin_hold * 60.0)));
					k.SH += 1.0;
					if ((step_n % per) < 2 && k.SH >= 3.0) {
						vec2 t = vec2(u.x * r_spin_fling - u.y * sg * sp * 0.3, u.y * r_spin_fling + u.x * sg * sp * 0.3);
						k.fu = t.x; k.fv = t.y; k.u += 0.2 * (t.x - k.u); k.v += 0.2 * (t.y - k.v);
						k.SF = 1.0; k.SH = 0.0; k.D = 0.0; k.B = 0.0;
					} else {
						float vt = max(0.6, sp * r_spin_orbit), rr = (R - d) * 0.2;
						vec2 t = vec2(-u.y * sg * vt + u.x * rr, u.x * sg * vt + u.y * rr);
						k.fu += 0.6 * (t.x - k.fu); k.fv += 0.6 * (t.y - k.fv); k.u += 0.2 * (t.x - k.u); k.v += 0.2 * (t.y - k.v);
						k.D = min(k.D, 0.3); k.ZH *= 0.95;
					}
					break;
				}
				// vortex, tornado, eye: enemy flame only
				if (!(oe < -0.2 && fl > 0.03)) continue;
				bool tor = vis == 2;
				float d = length(dd) + 0.3, rc = t1.z, Rz = rc * (tor ? 4.0 : r_spin_zone);
				if (d > Rz) continue;
				vec2 u = dd / d;
				float kk = 1.0 - d / Rz, ring = rc * r_spin_ring;
				capd = true;
				float vr = k.fu * u.x + k.fv * u.y;
				if (vr > r_spin_esc && (k.SF > 0.15 || d > ring * 1.5)) { if (tor) k.ZH = max(0.0, k.ZH - 0.4); break; } // flung out: let go
				if (d > ring * 1.5) { // brake and draw it round into the ring
					float b = 1.0 - r_spin_brake * kk;
					k.fu *= b; k.fv *= b;
					float pp = tor ? r_tor_pull : r_spin_pull;
					vec2 t = vec2(-u.x * pp - u.y * sg * sp * 0.8, -u.y * pp + u.x * sg * sp * 0.8);
					k.fu += 0.3 * kk * (t.x - k.fu); k.fv += 0.3 * kk * (t.y - k.fv);
					k.u += 0.15 * kk * (t.x - k.u); k.v += 0.15 * kk * (t.y - k.v);
				} else {
					int per = max(2, int(round(r_spin_hold * 60.0)));
					k.SH += 1.0;
					if ((step_n % per) < 2 && k.SH >= 3.0) { // a pulse: flung out from where it is
						vec2 t = vec2(u.x * r_spin_fling - u.y * sg * sp * 0.3, u.y * r_spin_fling + u.x * sg * sp * 0.3);
						k.fu = t.x; k.fv = t.y; k.u += 0.2 * (t.x - k.u); k.v += 0.2 * (t.y - k.v);
						k.SF = 1.0; k.SH = 0.0; k.D = 0.0; k.B = 0.0;
						break;
					}
					float vt = max(0.6, sp * r_spin_orbit), rr = (ring - d) * 0.2;
					vec2 t = vec2(-u.y * sg * vt + u.x * rr, u.x * sg * vt + u.y * rr);
					k.fu += 0.6 * (t.x - k.fu); k.fv += 0.6 * (t.y - k.fv); k.u += 0.2 * (t.x - k.u); k.v += 0.2 * (t.y - k.v);
					k.D = min(k.D, 0.3); k.ZH *= 0.95;
				}
				if (tor) { k.ZH = min(k.ZH + r_tor_lift * kk * 2.0, r_tor_top); k.ZL = max(k.ZL, kk); }
				break;
			}
			if (!capd && k.SH > 0.0) k.SH *= 0.8;
			if (abs(k.OW) <= 0.2) { k.fu *= 1.0 - r_neut_slow; k.fv *= 1.0 - r_neut_slow; } // fire of neither side slows down fast
			// Wind Snare's gusts: flame spun a full turn round them (ally hotter, enemy cooler)
			for (int i = 0; i < 12; i++) {
				if (i >= nsp) break;
				vec4 t0 = ael(SLOT, i, 0), t1 = ael(SLOT, i, 1), t3 = ael(SLOT, i, 3), t4 = ael(SLOT, i, 4);
				if (int(t4.z + 0.5) != 11 || k.F < 0.04) continue;
				vec2 dd = P - t0.yz;
				float d = length(dd), R = t1.z;
				if (d > R * 1.6 || d < 0.3) continue;
				float oe = k.OW * t4.y;
				bool ene = oe < -0.2;
				float spn = t1.x * (ene ? r_snare_enemy : 1.0), bk = ene ? 0.6 : 0.5;
				vec2 t = vec2(-dd.y / d * spn + t3.z * 0.5, dd.x / d * spn + t3.w * 0.5);
				k.fu += bk * (t.x - k.fu); k.fv += bk * (t.y - k.fv); k.u += 0.25 * (t.x - k.u); k.v += 0.25 * (t.y - k.v);
				if (is_ally(oe)) { float cap = temp * (1.0 + t1.y / 100.0); if (k.F < cap) k.F = min(cap, k.F * (1.0 + t1.y / 100.0 * 0.08) + 0.01); }
				else if (ene) k.F *= 1.0 - t1.w;
			}
			if (!capd) {
				float wu = w1.x, wv = w1.y, ws = abs(wu) + abs(wv);
				// starve (voids and the press): enemy flame spun into the centre and cooled out
				float best_w = 0.0; vec2 sd = vec2(0.0); float s_ins = 0.0, s_r = 1.0;
				bool in_na = false; bool damp = false;
				for (int i = 0; i < 12; i++) {
					if (i >= nsp) break;
					vec4 t0 = ael(SLOT, i, 0), t2 = ael(SLOT, i, 2), t3 = ael(SLOT, i, 3), t4 = ael(SLOT, i, 4);
					int kind = int(t0.x + 0.5);
					if (t0.w <= 0.0) continue;
					vec2 dd = t0.yz - P;
					float r = length(dd), rv = t2.y;
					if (has_flag(t4.w, 1) && r < rv * 1.6 + 2.0) in_na = true;
					if (has_flag(t4.w, 2) && r < rv * 1.6 + 2.0) damp = true;
					if (kind != 4 && !(kind == 5 && t3.y > 0.0)) continue;
					float oe = k.OW * t4.y;
					if (is_ally(oe)) continue;
					float w = clamp((rv * 1.5 - r) / (rv * 0.5), 0.0, 1.0) * t0.w;
					if (w > best_w) { best_w = w; sd = dd; s_r = r; s_ins = clamp((rv - r) / 1.5 + 0.5, 0.0, 1.0) * t0.w; }
				}
				if (best_w > 0.0 && (en || tu) && fl > 0.02) {
					float d = s_r + 0.5;
					vec2 t = vec2(sd.x / d * r_starve_pull - sd.y / d * r_starve_spin, sd.y / d * r_starve_pull + sd.x / d * r_starve_spin);
					k.fu += 0.3 * best_w * (t.x - k.fu); k.fv += 0.3 * best_w * (t.y - k.fv);
					k.u += 0.15 * best_w * (t.x - k.u); k.v += 0.15 * best_w * (t.y - k.v);
					k.D = max(k.D, 0.5);
					k.F *= 1.0 - r_starve_cool * max(s_ins, best_w * 0.4);
				} else if (ws > 0.03) {
					float wm = length(w1.xy);
					vec2 n = w1.xy / wm;
					float along = k.fu * n.x + k.fv * n.y, e = wm - max(0.0, along);
					float tm = p16.x;
					vec2 caster = p17.zw;
					if (en && tm > 0.0 && wm > r_turn_at && fl > r_turn_min && length(P - caster) > r_turn_near
							&& (tm >= 1.0 || (w2.y < 0.02 && hash(LC, prm(0).z, 21.0) < tm))) {
						// turned to the caster's side and hurled back at the push's target
						vec2 tg = p16.w > 0.5 ? p16.yz : caster + p17.xy * 80.0;
						vec2 dv = tg - P; float dl = length(dv) + 1.0;
						k.OW = 4.0 * p18.x; k.TS = p18.x;
						k.fu = dv.x / dl * r_turn_speed; k.fv = dv.y / dl * r_turn_speed;
						k.u += r_turn_air * (k.fu - k.u); k.v += r_turn_air * (k.fv - k.v);
						k.F = max(k.F, min(r_turn_heat, fl * 1.6 + 0.2));
						k.D = 0.0; k.B = 0.0; k.AG = tm >= 1.0 ? 0.0 : r_turn_chain; k.ZH = min(k.ZH, 2.0);
						tu = true; en = false;
					} else if (en) {
						if (e > 0.0) { float kp = r_fpush * (0.5 + k.D + k.B); k.fu += kp * e * n.x; k.fv += kp * e * n.y; }
						float ba = r_blow_at / r_enemy_mul;
						if (e > ba) { k.F -= r_blow * r_enemy_mul * (e - ba) * min(1.0, k.F); k.D = min(1.0, k.D + r_fbreak * (e - ba)); }
					} else if (al && !in_na) {
						if (e > 0.0) { float kp = r_fpush * r_ally_push * (0.5 + k.D); k.fu += kp * e * n.x; k.fv += kp * e * n.y; } // barely moved...
						if (wm > 0.15 && fl > 0.08) { // ...kept whole, and heated
							k.D = max(0.0, k.D - 0.08);
							float cap = temp * (1.0 + r_heat_amt / 100.0);
							if (fl > 0.3 && k.F < cap) k.F = min(cap, k.F + 0.02 * (r_heat_amt / 100.0) * min(2.0, wm));
						}
					}
				}
				// the push also turns the enemy flame just ahead of the wind (gathered: a turnable wind behind it)
				if (en && p16.x >= 1.0 && k.F > 0.06) {
					for (int j = 1; j <= 16; j++) {
						if (float(j) > r_turn_ahead) break;
						ivec2 q = ivec2(round(P - p17.xy * float(j)));
						vec4 wq = at(t_w1, q);
						if (length(wq.xy) > r_turn_at && length(vec2(q) - p17.zw) > r_turn_near) {
							vec2 tg = p16.w > 0.5 ? p16.yz : p17.zw + p17.xy * 80.0;
							vec2 dv = tg - P; float dl = length(dv) + 1.0;
							k.OW = 4.0 * p18.x; k.TS = p18.x;
							k.fu = dv.x / dl * r_turn_speed; k.fv = dv.y / dl * r_turn_speed;
							k.F = max(k.F, min(r_turn_heat, k.F * 1.6 + 0.2));
							k.D = 0.0; k.B = 0.0; k.AG = 0.0; k.ZH = min(k.ZH, 2.0);
							tu = true; en = false;
							break;
						}
					}
				}
				// turned flame turns the enemy flame beside it for a while after the push (the chain)
				if (en && k.F > 0.04) {
					ivec2 nb[4] = ivec2[4](ivec2(-1, 0), ivec2(1, 0), ivec2(0, -1), ivec2(0, 1));
					for (int j = 0; j < 4; j++) {
						ivec2 q = LC + nb[j];
						vec4 fq = at(t_fa, q), dq = at(t_fd, q);
						if (abs(dq.x) < 1.15 || fq.w >= r_turn_chain || fq.x <= 0.12) continue;
						vec2 tg = p16.w > 0.5 ? p16.yz : vec2(q) + fq.yz * 40.0;
						if (length(tg - vec2(q)) <= 10.0) continue;
						vec2 dv = tg - P; float dl = length(dv) + 1.0;
						k.OW = dq.x; k.TS = sign(dq.x);
						k.fu = dv.x / dl * r_turn_speed; k.fv = dv.y / dl * r_turn_speed;
						k.F = max(k.F, min(r_turn_heat, k.F * 1.6 + 0.2));
						k.D = 0.0; k.B = 0.0; k.AG = fq.w; k.ZH = min(k.ZH, 2.0);
						tu = true; en = false;
						break;
					}
				}
				float spn = w2.x;
				if (spn > 0.4) { // spin: picked up and whirled round with the wind (not cooled by height)
					float sp = min(spn - 0.4, 1.0);
					k.ZH = min(k.ZH + sp * r_spin_lift * 0.12, max(k.ZH, r_spin_top));
					k.ZL = max(k.ZL, sp);
					float ww = r_spin_wrap * sp * (al ? 0.2 : 1.0);
					k.fu += ww * (w1.x - k.fu); k.fv += ww * (w1.y - k.fv);
					if (al && fl > 0.3 && !in_na) {
						float h = r_spin_heat * (p18.w > 0.5 ? r_vortex_heat : 1.0), cap = temp * (1.0 + h / 100.0);
						if (k.F < cap) k.F = min(cap, k.F + 0.02 * (h / 100.0) * sp + 0.002);
					}
				}
				if (w2.y > 0.0 && en) { k.F *= 1.0 - min(1.0, w2.y * r_enemy_mul); k.D = 1.0; } // cut: enemy flame only
				if (w1.w < 0.999 && en && best_w <= 0.0) k.F -= r_starve * r_enemy_mul * (1.0 - w1.w) * min(1.0, k.F + 0.3); // starve: enemy flame only
				if (al && damp) { k.F *= 1.0 - r_suf_damp; k.ZH *= 0.85; k.B *= 0.85; } // Suffocate: ally flame smothered
				float wl = (al && p18.w > 0.5) ? 0.0 : w1.z; // ally flame isn't lifted by a vortex
				if (wl > 0.02) { k.ZH += wl * r_flift; k.ZL = max(k.ZL, wl); } // lift
				else if (wl < -0.02 && !al) { k.ZH = max(0.0, k.ZH + wl * r_flift * 2.0); k.B *= 0.96; } // pressed down: flattened
				if (tu) { // turned flame flies back at the push's target and burns out near it
					vec2 tg = p16.w > 0.5 ? p16.yz : P + vec2(k.fu, k.fv);
					vec2 dv = tg - P; float d = length(dv) + 1.0;
					vec2 t = dv / d * r_turn_speed;
					k.fu += r_seek * (t.x - k.fu); k.fv += r_seek * (t.y - k.fv);
					if (d < r_turn_burn) k.F *= 0.8;
					if (k.F < r_turn_fade) k.F *= 0.8;
				}
			}
			k.F = max(k.F, 0.0);
		}
		float hitS = 0.0;
		bool sxp = is_unit(LC + ivec2(1, 0)), sxm = is_unit(LC - ivec2(1, 0));
		bool syp = is_unit(LC + ivec2(0, 1)), sym = is_unit(LC - ivec2(0, 1));
		if (sxp && k.fu > 0.0) { hitS = k.fu; k.fu *= -0.15; }
		if (sxm && k.fu < 0.0) { hitS = -k.fu; k.fu *= -0.15; }
		if (syp && k.fv > 0.0) { hitS = max(hitS, k.fv); k.fv *= -0.15; }
		if (sym && k.fv < 0.0) { hitS = max(hitS, -k.fv); k.fv *= -0.15; }
		if (hitS > 0.0) {
			k.D = min(1.0, k.D + brk);
			float mode = p3.z;
			// flame never bursts on its own side: it glances off a unit of its side (air physics)
			ivec2 hp = sxp ? LC + ivec2(1, 0) : sxm ? LC - ivec2(1, 0) : syp ? LC + ivec2(0, 1) : LC - ivec2(0, 1);
			float us = unit_side(X, hp);
			bool own_side = abs(k.OW) > 0.2 && us != 0.0 && sign(k.OW) == us;
			if (mode > 0.5 && !(mode > 1.5 && k.B > 0.5) && !own_side) {
				float w = min(4.0, hitS) * min(1.0, fl);
				vec2 rel = vec2(LC) - vec2(64.0);
				ct1 = vec4(w, rel.x * w, rel.y * w, fl * w);
				ct2 = vec4(z_of(k.Z0, k.ZH, k.AH, k.AG) * w, k.OW * w, 0.0, 0.0);
				k.B = 1.0;
			}
			float r = (hash(LC, fr, 3.0) - 0.5) * hitS * 1.6;
			if (sxp || sxm) k.fv += r; else k.fu += r;
		}
		if (fl < 0.5) k.D = min(1.0, k.D + 0.035 * (0.5 - fl));
		float e = (1.0 - min(1.0, fl)) * 0.08;
		k.fu += (hash(LC, fr, 5.0) - 0.5) * e; k.fv += (hash(LC, fr, 7.0) - 0.5) * e;
		bool turned = abs(k.OW) >= 1.15; // turned flame keeps its own speed and barely drags the air
		float kd = turned ? 0.35 * k.B : 0.005 + 0.3 * k.D + 0.35 * k.B;
		k.fu += kd * (k.u - k.fu); k.fv += kd * (k.v - k.fv);
		float q = length(vec2(k.fu, k.fv));
		if (q > 16.0) { k.fu *= 16.0 / q; k.fv *= 16.0 / q; }
		float cq = (turned ? 0.02 : 0.06) * min(1.0, fl);
		k.u += cq * (k.fu - k.u); k.v += cq * (k.fv - k.v);
	}
#if PASS == 5
	COLOR = vec4(k.F, k.fu, k.fv, k.AG);
#elif PASS == 6
	COLOR = vec4(k.D, k.B, k.Z0, k.AH);
#elif PASS == 7
	COLOR = vec4(k.u, k.v, 0.0, 0.0);
#elif PASS == 8
	COLOR = ct1;
#elif PASS == 39
	COLOR = vec4(k.ZH, k.ZL, 0.0, 0.0);
#elif PASS == 40
	COLOR = vec4(k.OW, k.TS, k.SF, k.SH);
#else
	COLOR = ct2;
#endif
}
#endif

#if PASS == 10
// ---- SMOOTH: fire velocity coherence (t_a = forces FA, t_b = forces FB) ----
void fragment() {
	Ctx X = locate(FRAGCOORD.xy);
	vec4 a = at(t_a, LC);
	if (STEPPING && a.x >= 0.02 && !is_sol(LC) && abs(at(t_fd, LC).x) < 1.15) { // turned flame keeps its own course
		vec2 su = vec2(0.0); float n = 0.0;
		ivec2 nb[4] = ivec2[4](ivec2(-1, 0), ivec2(1, 0), ivec2(0, -1), ivec2(0, 1));
		for (int e = 0; e < 4; e++) {
			ivec2 j = LC + nb[e];
			vec4 o = at(t_a, j);
			if (o.x > 0.02 && !is_sol(j)) { su += o.yz; n += 1.0; }
		}
		if (n > 0.0) { float al = 0.3 * (1.0 - at(t_b, LC).x); a.yz += (su / n - a.yz) * al; }
	}
	COLOR = a;
}
#endif

#if PASS == 11
// ---- EXTEND, start: the mask of fire cells (t_a = smoothed FA) ----
void fragment() {
	Ctx X = locate(FRAGCOORD.xy);
	vec4 a = at(t_a, LC);
	bool m = a.x >= 0.02 && !is_sol(LC);
	COLOR = vec4(m ? a.yz : vec2(0.0), m ? 1.0 : 0.0, 0.0);
}
#endif

#if PASS == 12
// ---- EXTEND, one ring: an empty cell next to masked cells takes their average (t_a = last ring) ----
// The bench runs min(18, ceil(fastest flame) + 1) rings a step: a ring past that for this window
// passes its input through (t_g = the window's fastest flame, from the FASTEST passes, 46).
// With always 12, the flames' speed spread further into the air and the fire reached further.
uniform int ring = 1;
void fragment() {
	Ctx X = locate(FRAGCOORD.xy);
	vec4 a = at(t_a, LC);
	float ms = texelFetch(t_g, ivec2(X.slot % 4, X.slot / 4), 0).x;
	bool on = ring <= min(18, int(ceil(ms - 1e-4)) + 1);
	if (on && a.z < 0.5 && !is_sol(LC)) {
		vec2 su = vec2(0.0); float n = 0.0;
		for (int dy = -1; dy <= 1; dy++) for (int dx = -1; dx <= 1; dx++) {
			if (dx == 0 && dy == 0) continue;
			vec4 o = at(t_a, LC + ivec2(dx, dy));
			if (o.z > 0.5) { su += o.xy; n += 1.0; }
		}
		if (n > 0.0) a = vec4(su / n, 1.0, 0.0);
	}
	COLOR = a;
}
#endif

#if PASS == 13
// ---- EXTEND, end: cells the rings never reached move with the air (t_a = last ring, t_b = forces AIR) ----
void fragment() {
	Ctx X = locate(FRAGCOORD.xy);
	vec4 a = at(t_a, LC);
	if (a.z < 0.5) a.xy = at(t_b, LC).xy;
	COLOR = a;
}
#endif

#if PASS >= 14 && PASS <= 19
// ---- AIR, every other step: curl, vorticity, self-advection, divergence, pressure, gradient ----
// A pass that is not an air step copies its input's u, v (and so everything after it).
void fragment() {
	Ctx X = locate(FRAGCOORD.xy);
	vec4 a = at(t_a, LC);
	bool on = AIR_STEP;
#if PASS == 14
	// curl (t_a = forces AIR)
	float cu = 0.5 * ((at(t_a, LC + ivec2(1, 0)).y - at(t_a, LC - ivec2(1, 0)).y) - (at(t_a, LC + ivec2(0, 1)).x - at(t_a, LC - ivec2(0, 1)).x));
	COLOR = vec4(a.xy, on ? cu : 0.0, 0.0);
#elif PASS == 15
	// vorticity confinement (t_a = curl, t_b = forces FB, t_c = smoothed FA)
	if (on && !is_sol(LC) && LC.x >= 2 && LC.y >= 2 && LC.x < SW - 2 && LC.y < SW - 2) {
		float F = at(t_c, LC).x;
		vec4 b = at(t_b, LC);
		float e = 0.5 * b.x + 0.6 * b.y * min(F, 1.0);
		if (e >= 0.01) {
			float gx = 0.5 * (abs(at(t_a, LC + ivec2(1, 0)).z) - abs(at(t_a, LC - ivec2(1, 0)).z));
			float gy = 0.5 * (abs(at(t_a, LC + ivec2(0, 1)).z) - abs(at(t_a, LC - ivec2(0, 1)).z));
			float l = length(vec2(gx, gy)) + 1e-5;
			a.x += e * gy / l * a.z; a.y -= e * gx / l * a.z;
		}
	}
	COLOR = vec4(a.xy, 0.0, 0.0);
#elif PASS == 16
	// self-advection (t_a = after vorticity)
	if (on) {
		if (is_sol(LC)) a.xy = vec2(0.0);
		else a.xy = bil(X, t_a, vec2(LC) - a.xy).xy;
	}
	COLOR = vec4(a.xy, 0.0, 0.0);
#elif PASS == 17
	// divergence (t_a = advected)
	float dv = -0.5 * (at(t_a, LC + ivec2(1, 0)).x - at(t_a, LC - ivec2(1, 0)).x + at(t_a, LC + ivec2(0, 1)).y - at(t_a, LC - ivec2(0, 1)).y);
	COLOR = vec4(a.xy, on ? dv : 0.0, 0.0);
#elif PASS == 18
	// one Jacobi pass of the pressure (t_a = last pass: u, v, dv, p)
	if (on && !is_sol(LC)) {
		float s = a.z;
		ivec2 nb[4] = ivec2[4](ivec2(-1, 0), ivec2(1, 0), ivec2(0, -1), ivec2(0, 1));
		for (int e = 0; e < 4; e++) { ivec2 j = LC + nb[e]; s += is_sol(j) ? a.w : at(t_a, j).w; }
		a.w = s / 4.0;
	}
	COLOR = a;
#else
	// subtract the pressure gradient (t_a = last Jacobi pass)
	if (on) {
		if (is_sol(LC)) a.xy = vec2(0.0);
		else {
			a.x -= 0.5 * (at(t_a, LC + ivec2(1, 0)).w - at(t_a, LC - ivec2(1, 0)).w);
			a.y -= 0.5 * (at(t_a, LC + ivec2(0, 1)).w - at(t_a, LC - ivec2(0, 1)).w);
		}
	}
	COLOR = vec4(a.xy, 0.0, 0.0);
#endif
}
#endif

#if PASS == 20
// ---- TRACE: where each cell's fire came from (P) and goes to (R), stopping at units and walls ----
// t_a = extended velocity (fu, fv, mask). Stored as offsets from the cell.
vec2 trace_one(Ctx X, vec2 f, float sg, bool masked) {
	vec2 d = -f * sg;
	vec2 x = vec2(LC);
	vec2 q;
	if (!masked) q = x + d;
	else {
		float n = max(1.0, ceil(max(abs(d.x), abs(d.y))));
		q = x;
		for (int k = 1; k <= 17; k++) {
			if (float(k) > n) break;
			vec2 nx = x + d * float(k) / n;
			ivec2 ix = clamp(ivec2(floor(nx + 0.5)), ivec2(0), ivec2(SW - 1));
			float s = sol_at(ix);
			if (s > 0.5 && s < 1.5) break;
			q = nx;
		}
	}
	q = clamp(q, vec2(0.5), vec2(float(SW) - 1.5));
	return q - x;
}
void fragment() {
	Ctx X = locate(FRAGCOORD.xy);
	vec4 a = at(t_a, LC);
	if (is_sol(LC)) { COLOR = vec4(0.0); }
	else COLOR = vec4(trace_one(X, a.xy, 1.0, a.z > 0.5), trace_one(X, a.xy, -1.0, a.z > 0.5));
}
#endif

#if (PASS >= 21 && PASS <= 26) || PASS == 41
// ---- ADVECTION (BFECC for F) and the step's end ----
// t_a = smoothed FA (F0, AG), t_b = extended velocity, t_c = forces FB (D, B, Z0, AH),
// t_d = inject FC (ZH), t_e = trace offsets, t_g = P1 out (or P3 out for the last passes)
float adv1(Ctx X, sampler2D t, int ch, vec2 off) {
	vec4 v = bil(X, t, vec2(LC) + off);
	return ch == 0 ? v.x : ch == 1 ? v.y : ch == 2 ? v.z : v.w;
}
// Bilinear of F0 * something at P (the flame-weighted advection of AG, Z0, AH).
float advw(Ctx X, sampler2D tf, sampler2D t, int ch, vec2 off) {
	vec2 q = clamp(vec2(LC) + off, vec2(0.5), vec2(float(SW) - 1.5));
	ivec2 a = ivec2(floor(q)); vec2 s = q - vec2(a);
	float r = 0.0;
	for (int j = 0; j < 4; j++) {
		ivec2 o = ivec2(j & 1, j >> 1);
		vec4 v = at(t, a + o);
		float val = ch == 0 ? v.x : ch == 1 ? v.y : ch == 2 ? v.z : v.w;
		float w = (o.x == 1 ? s.x : 1.0 - s.x) * (o.y == 1 ? s.y : 1.0 - s.y);
		r += w * at(tf, a + o).x * val;
	}
	return r;
}
#if PASS == 24 || PASS == 26 || PASS == 41
struct Post { float F; float AG; float ZH; float ZL; };
// F after BFECC and its clamp, then the reference's per-cell end of step.
// t_g = P3 out (ZH', corrected F), t_c = forces FB, and P1 (FA forward) is t_e's partner: passed as t_d here.
Post post(Ctx X, sampler2D p1, sampler2D p2, sampler2D p3) {
	Post o;
	vec4 tr = at(t_e, LC);
	vec4 a1 = at(p1, LC);
	float Ffwd = a1.x;
	float F = 0.0;
	if (!is_sol(LC)) {
		F = bil(X, p3, vec2(LC) + tr.xy).y;
		vec2 q = clamp(vec2(LC) + tr.xy, vec2(0.5), vec2(float(SW) - 1.5));
		ivec2 b = ivec2(floor(q));
		float f00 = at(t_a, b).x, f10 = at(t_a, b + ivec2(1, 0)).x, f01 = at(t_a, b + ivec2(0, 1)).x, f11 = at(t_a, b + ivec2(1, 1)).x;
		float lo = min(min(f00, f10), min(f01, f11)), hi = max(max(f00, f10), max(f01, f11));
		if (F < lo || F > hi) F = Ffwd;
	}
	float AG = Ffwd > 1e-4 ? a1.w / Ffwd : 0.0;
	if (F > 0.02) AG = min(AG + 1.0, 1000.0); else AG = 0.0;
	float ZH = at(p3, LC).x;
	float ZL = at(p3, LC).z * 0.97;
	if (is_sol(LC)) { o.F = 0.0; o.AG = AG; o.ZH = ZH; o.ZL = ZL; return o; }
	vec4 s = at(t_sol, LC);
	if (s.y < 1.0) F *= s.y;
	float B = at(p2, LC).w * 0.995;
	// lifted flame cools with height above 8 px, a pillar (ZL) less; spun flame isn't cooled (air physics)
	if (F > 0.02) {
		ZH += 0.35 * B * min(1.0, F);
		if (at(t_w2, LC).x > 0.4) {}
		else if (ZH > 5.0 + 40.0 * min(1.0, ZL)) F *= 0.8;
		else if (ZH > 8.0) F *= 1.0 - 0.0035 * (ZH - 8.0);
	} else { ZH = 0.0; ZL = 0.0; }
	vec4 p2p = prm(2);
	// the flame's side as it lands here (t_fd = forces FD): turned flame cools slowly on its way
	// back (3x once its target is staggered), spun fire held or flung cools less (air physics)
	float km = 1.0;
	if (Ffwd > 1e-4) {
		float ow = advw(X, t_a, t_fd, 0, tr.xy) / Ffwd;
		vec4 dq = bil(X, t_fd, vec2(LC) + tr.xy);
		if (abs(ow) >= 1.15) km *= prm(18).y > 0.5 ? 3.0 : (F > r_turn_keep ? r_turn_cool : r_turn_thin);
		km *= dq.w > 2.0 ? r_spin_keep : (dq.z > 0.15 ? r_spin_flung_keep : 1.0);
	}
	float c = min(F, (p2p.x + p2p.w * B + (F < 0.15 ? 0.012 : 0.0)) * (0.4 + F) * km);
	F = min(5.0, F - c);
	o.F = F; o.AG = AG; o.ZH = ZH; o.ZL = ZL;
	return o;
}
#endif
void fragment() {
	Ctx X = locate(FRAGCOORD.xy);
	vec4 tr = at(t_e, LC);
	bool sol = is_sol(LC);
#if PASS == 21
	// P1: F forward, fu, fv, F*AG
	if (sol) { COLOR = vec4(0.0); }
	else {
		vec2 P = tr.xy;
		COLOR = vec4(adv1(X, t_a, 0, P), adv1(X, t_b, 0, P), adv1(X, t_b, 1, P), advw(X, t_a, t_a, 3, P));
	}
#elif PASS == 22
	// P2: F*Z0, F*AH, D, B
	if (sol) { COLOR = vec4(0.0); }
	else {
		vec2 P = tr.xy;
		COLOR = vec4(advw(X, t_a, t_c, 2, P), advw(X, t_a, t_c, 3, P), adv1(X, t_c, 0, P), adv1(X, t_c, 1, P));
	}
#elif PASS == 23
	// P3: ZH advected, and BFECC's corrected F: F0 + 0.5 (F0 - back(forward))  (t_g = P1)
	float zh = sol ? 0.0 : adv1(X, t_d, 0, tr.xy);
	float zl = sol ? 0.0 : adv1(X, t_d, 1, tr.xy);
	float f0 = at(t_a, LC).x;
	float back = sol ? 0.0 : bil(X, t_g, vec2(LC) + tr.zw).x;
	COLOR = vec4(zh, f0 + 0.5 * (f0 - back), zl, 0.0);
#elif PASS == 24
	// P4: the new FA (t_d = P1, t_c = P2 is read through t_b here, t_g = P3); off-step: inject FA
	if (!STEPPING) { COLOR = at(t_b, LC); }
	else {
		Post o = post(X, t_d, t_c, t_g);
		vec4 a1 = at(t_d, LC);
		COLOR = vec4(o.F, a1.y, a1.z, o.AG);
	}
#elif PASS == 25
	// P5: the new FB: D x0.96, B x0.995, Z0 and AH divided by the forward F (t_d = P1, t_c = P2, t_b = inject FB)
	if (!STEPPING) { COLOR = at(t_b, LC); }
	else {
		vec4 a1 = at(t_d, LC), a2 = at(t_c, LC);
		float Ff = a1.x;
		float z0 = Ff > 1e-4 ? a2.x / Ff : 0.0, ah = Ff > 1e-4 ? a2.y / Ff : 0.0;
		COLOR = vec4(a2.z * 0.96, a2.w * 0.995, z0, ah);
	}
#elif PASS == 26
	// P6: the new FC (ZH, ZL)
	if (!STEPPING) { COLOR = at(t_b, LC); }
	else {
		Post o = post(X, t_d, t_c, t_g);
		COLOR = vec4(o.ZH, o.ZL, 0.0, 0.0);
	}
#elif PASS == 41
	// FD: the flame's side, advected with the flame (t_b = forces FD, t_d = P1: F forward):
	// OW and TS weighted by the flame, SF and SH as they are; a cell mostly of turned
	// flame stays turned, a mix of turned and enemy flame counts as whichever has more.
	if (!STEPPING) { COLOR = at(t_b, LC); }
	else if (sol) { COLOR = vec4(0.0); }
	else {
		vec2 P = tr.xy;
		float Ff = at(t_d, LC).x;
		vec4 d;
		if (Ff > 1e-4) {
			d.x = advw(X, t_a, t_b, 0, P) / Ff;
			d.y = advw(X, t_a, t_b, 1, P) / Ff;
			// TS is signed: + turned to the viewer's side (OW 4), - turned against it (OW -4)
			float ts = abs(d.y), sg = d.y < 0.0 ? -1.0 : 1.0, ow = d.x * sg;
			if (ts > 0.12 && ow < 1.15 && ow > -0.2) {
				if (ts > 0.5) d.x = 4.0 * sg;
				else { d.x = -sg; d.y = 0.0; }
			}
		} else { d.x = 0.0; d.y = 0.0; }
		d.z = adv1(X, t_b, 2, P) * 0.97;
		d.w = adv1(X, t_b, 3, P);
		COLOR = d;
	}
#endif
}
#endif

#if PASS >= 42 && PASS <= 45
// ---- BOOM: this step's contact explosion, after the forces and before the smoothing, in the
// reference's order (it used to run at the next step's inject, where its fresh flames met the unit
// at once and kept setting off new explosions, so the fire never burned out like the bench's).
// Splash back (2026-12): the burst sprays back against the way its flames came and out to the
// sides, never on past the unit, and puts no new heat in the unit's shadow.
// t_a = the last contact sum level (r4: 2 texels per slot, slot % 4 * 2, slot / 4). ----
Cell boomed(Ctx X) {
	Cell k = load(X, t_fa, t_fb, t_fc, t_air, LC);
	if (!STEPPING || is_sol(LC)) return k;
	bool edge2 = LC.x < 2 || LC.y < 2 || LC.x > SW - 3 || LC.y > SW - 3;
	vec4 p3 = prm(3), p4 = prm(4);
	ivec2 src = ivec2((X.slot % 4) * 2, X.slot / 4);
	vec4 c1 = texelFetch(t_a, src, 0), c2 = texelFetch(t_a, src + ivec2(1, 0), 0);
	if (c1.x > 0.0 && p3.y > 0.0 && !edge2 && prm(5).x < 0.5) {
		float EE = c1.x;
		// the way the flames came in: from the caster (prm 19 .zw) to the middle of the unit
		// they hit (the one nearest where they touched), so a spin or a ring splashes back from
		// each enemy toward its caster; the cast's aim if there is no caster or unit
		vec2 c0 = vec2(c1.y, c1.z) / EE + vec2(64.0);
		vec2 org = prm(19).zw;
		vec2 aimv = vec2(p4.x, p4.y);
		int nu = int(p3.w);
		float best = 1e9;
		for (int u = 0; u < 8; u++) {
			if (u >= nu || org.x < -500.0) break;
			vec4 un = prm(8 + u);
			float dd = length(un.xy - c0);
			vec2 fo = un.xy - org;
			if (dd < best && length(fo) > 0.5) { best = dd; aimv = normalize(fo); }
		}
		float ax = aimv.x, ay = aimv.y;
		vec2 c = vec2(c1.y, c1.z) / EE + vec2(64.0) - aimv * 2.0;
		float En = min(EE, 30.0), Tin = c1.w / EE, zz = c2.x / EE, bm = p3.y;
		float amt = En * bm;
		float r = round(2.0 + bm * 4.0 + min(4.0, En * 0.25));
		// the unit (the hit point is the burst centre + 2 cells along the aim; a unit is about
		// 2.6 cells across its radius) and how deep a cell lies in its shadow
		vec2 dc = c + aimv * 5.1;
		vec2 rd = vec2(LC) - dc;
		float rl = length(rd);
		vec2 rn = rl > 0.0 ? rd / rl : aimv;
		float lee = smoothstep(0.3, 0.85, dot(rn, aimv)) * step(2.0, rl);
		// the reference rounds the centre plus each whole offset
		vec2 xy = vec2(LC) - round(c);
		float d = length(xy);
		if (d <= r) {
			float w = 1.0 - d / (r + 1.0);
			float wh = w * (1.0 - lee); // heat: none in the unit's shadow
			vec2 n = d > 0.0 ? xy / d : vec2(0.0);
			if (k.F < 0.05 && wh > 0.01) {
				k.Z0 = zz; k.AH = 0.0;
				// the burst's side (the bench's boom): a burst of turned fire is enemy fire again
				float own = c2.y / EE;
				bool tn = abs(own) >= 1.15;
				k.OW = tn ? -sign(own) : (own > 0.2 ? 1.0 : -1.0);
				k.TS = 0.0;
			}
			k.F = max(k.F, min(Tin, Tin * wh * 2.0));
			k.B = max(k.B, min(1.0, wh * 1.5));
			float side = n.x * -ay + n.y * ax, sg = side < 0.0 ? -1.0 : 1.0;
			vec2 ov = vec2(n.x * 0.6 - ay * sg * 0.5, n.y * 0.6 + ax * sg * 0.5);
			ov -= aimv * max(0.0, dot(ov, aimv)) * 1.4; // back and to the sides, never on past
			k.fu += ov.x * 0.08 * amt * w; k.fv += ov.y * 0.08 * amt * w;
			k.u += ov.x * 0.04 * amt * w; k.v += ov.y * 0.04 * amt * w;
			float sp = length(vec2(k.fu, k.fv));
			if (sp > 3.5) { k.fu *= 3.5 / sp; k.fv *= 3.5 / sp; }
			k.D = min(1.0, k.D + 0.015 * amt * w);
		}
	}
	return k;
}
void fragment() {
	Ctx X = locate(FRAGCOORD.xy);
	Cell k = boomed(X);
#if PASS == 42
	COLOR = vec4(k.F, k.fu, k.fv, k.AG);
#elif PASS == 43
	COLOR = vec4(k.D, k.B, k.Z0, k.AH);
#elif PASS == 44
	vec4 w = at(t_air, LC);
	COLOR = vec4(k.u, k.v, w.z, w.w);
#else
	COLOR = vec4(k.OW, k.TS, k.SF, k.SH);
#endif
}
#endif

#if PASS == 46
// ---- FASTEST FLAME, one level: each texel takes the max of 4 x 4 (2 x 2 at the last level) of
// the level below; the first level reads the smoothed FA (t_a) and the solids. r: the fastest
// flame's speed (the rings it needs); g: the hottest flame (FireSim.flames_left) ----
uniform int lvl_in = 128;
void fragment() {
	ivec2 c = ivec2(floor(FRAGCOORD.xy));
	int f = lvl_in == 2 ? 2 : 4;
	float m = 0.0, h = 0.0;
	for (int j = 0; j < 4; j++) for (int i = 0; i < 4; i++) {
		if (i >= f || j >= f) continue;
		ivec2 src = c * f + ivec2(i, j);
		if (lvl_in == 128) {
			vec4 a = texelFetch(t_a, src, 0);
			if (a.x >= 0.02 && texelFetch(t_sol, src, 0).x < 0.5) { m = max(m, max(abs(a.y), abs(a.z))); h = max(h, a.x); }
		} else { vec4 o = texelFetch(t_a, src, 0); m = max(m, o.x); h = max(h, o.y); }
	}
	COLOR = vec4(m, h, 0.0, 0.0);
}
#endif

#if PASS == 27
// ---- CONTACT SUMS, one level: each texel sums 4 x 4 of the level below ----
// The level below is t_a; ct2 sums sit right of ct1 sums in every level (each level is twice as wide).
uniform int lvl_in = 128; // the cell size of the input level per slot (128, 32, 8, 2)
void fragment() {
	ivec2 c = ivec2(floor(FRAGCOORD.xy));
	int f = lvl_in == 2 ? 2 : 4;
	int outs = lvl_in / f;
	int sx = c.x / (outs * 2), sy = c.y / outs;
	ivec2 lc = ivec2(c.x - sx * outs * 2, c.y - sy * outs);
	int half_ = lc.x >= outs ? 1 : 0;
	ivec2 lo = ivec2(lc.x - half_ * outs, lc.y);
	vec4 s = vec4(0.0);
	for (int j = 0; j < 4; j++) for (int i = 0; i < 4; i++) {
		if (i >= f || j >= f) continue;
		ivec2 src;
		if (lvl_in == 128) src = ivec2(sx * 128 + lo.x * 4 + i, sy * 128 + lo.y * 4 + j);
		else src = ivec2(sx * lvl_in * 2 + half_ * lvl_in + lo.x * f + i, sy * lvl_in + lo.y * f + j);
		if (lvl_in == 128) s += half_ == 0 ? texelFetch(t_a, src, 0) : texelFetch(t_b, src, 0);
		else s += texelFetch(t_a, src, 0);
	}
	COLOR = s;
}
#endif


#if PASS == 29
// ---- BANDS: the fire drawn as the reference draws it, one tile diagonal per band ----
// Every slot gets 15 bands of 260 x 128 art px (stacked); a band holds the cells of the slot's
// tiles with tx + ty = band, so WorldView can draw it in that row of its back-to-front pass.
// t_fa, t_fb, t_fc: the new state. Heights (z, ZC and the columns) x height_scale.
const int BW = 260;
const int BH = 128;
const int UP = 112; // art px above the band's ground kept
const vec3 RO[6] = vec3[6](vec3(255, 251, 230), vec3(255, 226, 122), vec3(255, 176, 48), vec3(242, 102, 28), vec3(200, 50, 26), vec3(110, 28, 22));
const vec3 RB[6] = vec3[6](vec3(244, 251, 255), vec3(191, 230, 255), vec3(108, 195, 255), vec3(47, 128, 232), vec3(29, 75, 176), vec3(20, 40, 94));
const float TH[6] = float[6](0.72, 0.52, 0.36, 0.22, 0.12, 0.05);
const int BAY[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
vec3 ramp(int q) { q = min(q, 5); return (blue_ramp == 1 ? RB[q] : RO[q]) / 255.0; }
void fragment() {
	ivec2 px = ivec2(floor(FRAGCOORD.xy));
	int sx = px.x / BW, by = px.y / BH;
	int slot_row = by / 15;
	int band = by - slot_row * 15;
	int slot = sx + slot_row * 4;
	Ctx X;
	X.cell = px; X.lc = ivec2(0);
	X.so = ivec2(sx * SW, slot_row * SW);
	X.slot = slot;
	int QX = px.x - sx * BW - 128;              // screen x relative to cell (0, 0)
	int QY = px.y - by * BH + band * 8 - UP;     // screen y relative to cell (0, 0)
	vec4 col = vec4(0.0);
	bool on_slot = prm(4).w > 0.5; // a slot not in use draws nothing
	bool ground_on = prm(6).z > 0.5;
	bool fluid_on = prm(5).z > 0.5; // a window whose flames are gone skips them (FireSim.FLUID_TAIL)
	// The occupancy pass (35) says which screen columns of this band hold a flame (r) or a
	// ground tongue (g): a pixel with neither near it draws nothing, so it skips the loops.
	if (on_slot && use_occ == 1) {
		bool near_ = false;
		int orow = slot_row * 15 + band;
		for (int d = -1; d <= 0; d++) {
			int k = QX + d;
			if (k >= -128 && k <= 127 && texelFetch(t_occ, ivec2(sx * 256 + k + 128, orow), 0).x > 0.5) near_ = true;
		}
		for (int d = -5; d <= 5; d++) {
			int k = QX + d;
			if (!near_ && k >= -128 && k <= 127 && texelFetch(t_occ, ivec2(sx * 256 + k + 128, orow), 0).y > 0.5) near_ = true;
		}
		on_slot = near_;
	}
	// A cell draws only at or above its ground row (s / 2), and at most UP px above it
	// (heights x1.55 included): only the diagonals that can reach this pixel are read.
	int s_lo = max(band * 16, 2 * QY - 1);
	int s_hi = min(band * 16 + 30, 2 * (QY + UP) + 1);
	for (int s = s_lo; on_slot && s <= s_hi; s++) {
		// the ground fire's tongues of this diagonal (the reference's gtongue), behind its flames
		for (int kt = -5; ground_on && kt <= 5; kt++) {
			int k = QX + kt;
			if (((s + k) & 1) != 0) continue;
			int gx = (s + k) / 2, gy = (s - k) / 2;
			if (gx < 0 || gy < 0 || gx >= SW || gy >= SW || (gx >> 4) + (gy >> 4) != band) continue;
			if (((gx * 5 + gy * 3) % 6) != 0) continue;
			ivec2 lc = ivec2(gx, gy);
			vec4 g1 = at(t_g1, lc);
			if (g1.w < 0.5 || g1.w > 1.5 || g1.z <= 0.08) continue;
			float fl = hash(lc, floor(prm(0).z / 4.0), 17.0);
			int h = int(round(prm(6).y * g1.z * (0.4 + 0.6 * fl) * height_scale));
			vec2 w = at(t_air, lc).xy;
			float lean = clamp(clamp((w.x - w.y) * 8.0, -3.0, 3.0) * float(h) * 0.18, -4.0, 4.0);
			int y0 = int(round(float(gx + gy) * 0.5));
			int kh = y0 - QY;
			if (kh < 0 || kh >= h) continue;
			float q = float(kh) / float(h);
			int xp = int(round(float(k) + lean * q * q));
			if (!(xp == QX || (q < 0.5 && xp + 1 == QX))) continue;
			if (new_look == 1) {
				if (q > 0.85) continue; // tips trimmed, not dithered
				col = vec4(ramp(q < 0.15 ? 1 : q < 0.4 ? 2 : q < 0.7 ? 3 : 4), q < 0.4 ? 1.0 : q < 0.7 ? 0.8 : 0.55);
				continue;
			}
			if (q > 0.65 && BAY[((QX + 4096) & 3) | (((QY + 4096) & 3) << 2)] > (q > 0.85 ? 6 : 10)) continue;
			col = vec4(ramp(q < 0.15 ? 1 : q < 0.4 ? 2 : q < 0.7 ? 3 : 4), 1.0);
		}
		for (int kk = 0; fluid_on && kk < 2; kk++) {
			int k = QX - 1 + kk;                    // gx - gy of the column (a column is 2 px wide)
			if (((s + k) & 1) != 0) continue;
			int gx = (s + k) / 2, gy = (s - k) / 2;
			if (gx < 0 || gy < 0 || gx >= SW || gy >= SW) continue;
			if ((gx >> 4) + (gy >> 4) != band) continue;
			ivec2 lc = ivec2(gx, gy);
			vec4 a = at(t_fa, lc);
			float t = a.x;
			if (t <= 0.05) continue;
			vec4 b = at(t_fb, lc);
			// new look: the colour from a 3 x 3 blend of the heat (diagonals too, so thin diagonal
			// streams keep their core), never below 85% of the cell's own
			float ts = t;
			if (new_look == 1) {
				float g3 = 4.0 * t;
				for (int oy = -1; oy <= 1; oy++) for (int ox = -1; ox <= 1; ox++) {
					if (ox == 0 && oy == 0) continue;
					g3 += ((ox == 0 || oy == 0) ? 2.0 : 1.0) * at(t_fa, lc + ivec2(ox, oy)).x;
				}
				ts = max(g3 / 16.0, 0.85 * t);
			}
			int bd = 5;
			for (int q = 0; q < 6; q++) if (ts >= TH[q]) { bd = q; break; }
			float tt = min(1.0, t / 1.2);
			int hh = 1 + int(round(b.y * tt * tt * 9.0 + b.x));
			if (hh > 6 && ((s & 1) == 1) && (((gx >> 1) & 1) == 1)) continue;
			float z = z_of(b.z, at(t_fc, lc).x, b.w, a.w);
			if (z < -ZC + float(hh) * 0.6) z = -ZC + float(hh) * 0.6;
			float y = float(s >> 1) + ((s & 1) == 1 ? 0.5 : 0.0);
			// new look: the burst (B high) for its first steps burning is drawn as the bench's mound,
			// its columns not stretched by the height scale (only their place is), easing to the
			// normal look over steps 20-40
			float mw = (new_look == 1 && b.y > 0.3) ? 1.0 - smoothstep(20.0, 40.0, a.w) : 0.0;
			int hs = max(1, int(round(float(hh) * mix(height_scale, 1.0, mw))));
			int yc = int(round(y - (ZC + z + (b.y > 0.3 ? float(hh) * 0.3 : 0.0)) * height_scale));
			int dz = QY - yc;
			if (dz < -hs || dz >= hs) continue;
			float kq = (dz < 0 ? float(-dz) - 0.5 : float(dz) + 0.5) / float(hs);
			// the flame's side (air physics): turned flame one shade brighter; the edge cells'
			// top and bottom rows outlined green (the viewer's side), red (hostile), gold (turned)
			float ow = at(t_fd, lc).x;
			if (ow >= 1.15 && bd > 0) bd--;
			bool near_air = prm(18).z > 0.5;
			if (side_outlines == 1 && (ow >= 1.15 || (near_air && abs(ow) > 0.2)) && (dz == -hs || dz == hs - 1)) {
				bool edge = at(t_fa, lc + ivec2(1, 0)).x <= 0.05 || at(t_fa, lc - ivec2(1, 0)).x <= 0.05
						|| at(t_fa, lc + ivec2(0, 1)).x <= 0.05 || at(t_fa, lc - ivec2(0, 1)).x <= 0.05;
				if (edge) {
					col = vec4(ow >= 1.15 ? vec3(1.0, 0.827, 0.42) : ow > 0.2 ? vec3(0.561, 0.89, 0.604) : vec3(1.0, 0.42, 0.369), 1.0);
					continue;
				}
			}
			if (new_look == 1) {
				// No Bayer holes. A column's darkest top or bottom only where no flame lies just
				// above or below it on screen (the fire's outline): inside a flat area those edges
				// lined up into a lattice of X's. Inside, one step darker from a height that differs
				// per column and changes every 4 steps (0.3-0.65 of the way out), so the bands break
				// into the bench's ragged streaks instead of lining up (and hot cores stay orange).
				bool open_side = at(t_fa, lc + (dz < 0 ? ivec2(-2) : ivec2(2))).x <= 0.05;
				float th = 0.3 + 0.35 * hash(lc, floor(prm(0).z / 4.0), 29.0);
				int q = bd + (open_side ? (kq > 0.7 ? 2 : kq > 0.4 ? 1 : 0) : (kq > th ? 1 : 0));
				// cooler fire is see-through (hot 1.0 down to 0.25, tips a little more); fresh
				// flames (lit a few steps ago, a.w = steps burning) and the burst's mound are solid
				float fresh = 1.0 - smoothstep(6.0, 24.0, a.w);
				float al = max(mw, max(max(0.25, smoothstep(0.03, 0.32, ts)) * (kq > 0.7 ? 0.8 : 1.0), fresh));
				col = vec4(ramp(q), al);
				continue;
			}
			int bx = (QX + 4096) & 3, byy = (QY + 4096) & 3;
			if (kq > 0.7 && BAY[bx | (byy << 2)] > 9) continue;
			int q = bd + (kq > 0.7 ? 2 : kq > 0.4 ? 1 : 0);
			col = vec4(ramp(q), 1.0);
		}
	}
	COLOR = col;
}
#endif

// ============================ GROUND FIRE (phase 2) ============================
// The spreading front of the reference's ground(): G1 = (fuel, fuel0, heat, state:
// 0 unlit, 1 burning, 2 burnt), G2 = (char, ember, wet). Fuel only where the host's
// tiles burn, and never for longer than they do: t_tile holds, per tile of a slot
// (8 x 8 texels), the steps its gameplay fire has left (r) and its char fade in steps (g).
#if PASS >= 30 && PASS <= 33
struct Ground { float GU; float GU0; float GH; float st; float GC; float GE; float wet; };
Ground gload(Ctx X, sampler2D g1, sampler2D g2, ivec2 lc) {
	vec4 a = at(g1, lc), b = at(g2, lc);
	Ground g; g.GU = a.x; g.GU0 = a.y; g.GH = a.z; g.st = a.w; g.GC = b.x; g.GE = b.y; g.wet = b.z;
	return g;
}
#endif

#if PASS == 30 || PASS == 31
// ---- GROUND INJECT: fuel and ignition (patches), water on the ground ----
Ground ginject(Ctx X) {
	ivec2 from = LC + ivec2(prm(19).xy); // a window that moved (FireSim.shift)
	bool outside = from.x < 0 || from.y < 0 || from.x >= SW || from.y >= SW;
	Ground g = gload(X, t_g1, t_g2, from);
	if (prm(5).x > 0.5 || outside) { g.GU = 0.0; g.GU0 = 0.0; g.GH = 0.0; g.st = 0.0; g.GC = 0.0; g.GE = 0.0; g.wet = 0.0; }
	if (!STEPPING) return g;
	float left = tile_at(X, LC).x; // steps the host's fire has left on this tile (0: not burning)
	bool edge2 = LC.x < 2 || LC.y < 2 || LC.x > SW - 3 || LC.y > SW - 3;
	int ns = int(prm(5).y);
	vec2 P = vec2(LC);
	for (int s = 0; s < 64; s++) {
		if (s >= ns) break;
		vec4 a = texelFetch(t_gsrc, ivec2(s * 4, SLOT), 0);
		vec4 b = texelFetch(t_gsrc, ivec2(s * 4 + 1, SLOT), 0);
		int type = int(a.x + 0.5);
		if (type == 5) {
			// gpatch(cx, cy, R, sec, ign): fuel in a noisy disc, lit within `ign`
			if (edge2 || is_sol(LC)) continue;
			vec2 xy = P - round(a.yz);
			float d = length(xy), R = a.w;
			if (R <= 0.0 || d > R * (0.75 + 0.45 * vnoise(X, LC, 9.0, 1.0))) continue;
			float steps = b.x * 60.0 * prm(6).w; // sec x 60 x the playback speed
			float v = steps * (0.55 + 0.9 * vnoise(X, LC, 5.0, 2.0));
			v = min(v, left);
			if (g.st < 0.5 || g.st > 1.5) {
				if (v > g.GU && g.wet < 0.3) { g.GU = v; g.GU0 = v; g.st = 0.0; }
			}
			if (b.y > 0.0 && d <= b.y && g.GU > 0.0 && g.st < 0.5) { g.st = 1.0; g.GH = 0.25; } // ign 0: fuel only
		} else if (type == 6) {
			// water on the ground: no heat, no flame, wet
			if (length(P - a.yz) > a.w) continue;
			if (g.st > 0.5 && g.st < 1.5) { g.st = 2.0; g.GC = max(g.GC, 0.6); }
			g.GU = 0.0; g.GH = 0.0; g.GE = 0.0; g.wet = 1.0;
		}
	}
	// the host's fire on this tile is over: what still burns runs out now
	if (g.GU > left) g.GU = left;
	return g;
}
void fragment() {
	Ctx X = locate(FRAGCOORD.xy);
	Ground g = ginject(X);
#if PASS == 30
	COLOR = vec4(g.GU, g.GU0, g.GH, g.st);
#else
	COLOR = vec4(g.GC, g.GE, g.wet, 0.0);
#endif
}
#endif

#if PASS == 32 || PASS == 33
// ---- GROUND STEP: burn, burn out, spread to fueled neighbours (wind-driven), char fades ----
// t_g1/t_g2 = the inject outputs, t_air = this frame's air.
void fragment() {
	Ctx X = locate(FRAGCOORD.xy);
	Ground g = gload(X, t_g1, t_g2, LC);
	if (STEPPING) {
		vec4 pg = prm(6); // p0 (spread a step), flame height, char fade steps fallback
		bool burnt_now = false;
		if (g.st > 1.5) { if (g.GE > 0.01) g.GE *= 0.985; }
		else if (g.st > 0.5) {
			g.GU -= 1.0;
			float life = g.GU0 > 0.0 ? g.GU / g.GU0 : 0.0, tg = life > 0.2 ? 1.0 : life / 0.2;
			g.GH += (tg - g.GH) * 0.12;
			if (g.GU <= 0.0) { g.st = 2.0; g.GC = 1.0; g.GE = 1.0; g.GH = 0.0; burnt_now = true; }
		} else if (g.GU > 0.0 && g.wet < 0.3) {
			// gathered from every burning neighbour: lit with 1 - prod(1 - p)
			float none = 1.0;
			for (int dy = -1; dy <= 1; dy++) for (int dx = -1; dx <= 1; dx++) {
				if (dx == 0 && dy == 0) continue;
				ivec2 j = LC + ivec2(dx, dy);
				vec4 n = at(t_g1, j);
				if (n.w < 0.5 || n.w > 1.5 || n.z <= 0.35) continue;
				vec2 w = at(t_air, j).xy * 4.0;
				float d = (dx != 0 && dy != 0) ? 1.414 : 1.0;
				float dot_ = clamp((float(-dx) * w.x + float(-dy) * w.y) / d, -1.0, 2.0);
				float pp = pg.x * n.z / d * max(0.05, 1.0 + 1.1 * dot_);
				none *= 1.0 - clamp(pp, 0.0, 1.0);
			}
			if (hash(LC, prm(0).z, 13.0) < 1.0 - none) { g.st = 1.0; g.GH = 0.2; }
		}
		// char fades: 5 s on stone, 30 s on grass and wood (the tile says how long)
		float fade = tile_at(X, LC).y;
		if (!burnt_now && g.st > 1.5 && g.GC > 0.0) g.GC = max(0.0, g.GC - 1.0 / max(fade, 1.0));
		if (g.st > 1.5 && g.GC <= 0.0 && g.GE <= 0.01) g.st = 0.0; // gone: the ground can burn again
		g.wet = max(0.0, g.wet - 1.0 / 600.0);
	}
#if PASS == 32
	COLOR = vec4(g.GU, g.GU0, g.GH, g.st);
#else
	COLOR = vec4(g.GC, g.GE, g.wet, 0.0);
#endif
}
#endif

#if PASS == 34
// ---- FLOOR: the burnt and burning ground, drawn under everything on it ----
// One 260 x 16 strip per band (the tiles of that diagonal), stacked 15 per slot.
const int FW = 260;
const int FH = 16;
const vec3 E4 = vec3(200, 50, 26) / 255.0;
const vec3 E5 = vec3(110, 28, 22) / 255.0;
const vec3 R3 = vec3(242, 102, 28) / 255.0;
const vec3 R4 = vec3(200, 50, 26) / 255.0;
const int BAYF[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
void fragment() {
	ivec2 px = ivec2(floor(FRAGCOORD.xy));
	int sx = px.x / FW, by = px.y / FH;
	int slot_row = by / 15, band = by - slot_row * 15;
	Ctx X;
	X.cell = px; X.lc = ivec2(0); X.so = ivec2(sx * SW, slot_row * SW); X.slot = sx + slot_row * 4;
	int QX = px.x - sx * FW - 128;
	int QY = px.y - by * FH + band * 8;
	vec4 col = vec4(0.0);
	if (prm(4).w > 0.5 && prm(6).z > 0.5) {
		// the floor cell under this pixel (the reference's cellOf)
		float a = float(QX), b = 2.0 * float(QY);
		ivec2 c = ivec2(floor(vec2((b + a) * 0.5, (b - a) * 0.5)));
		if (c.x >= 0 && c.y >= 0 && c.x < SW && c.y < SW && (c.x >> 4) + (c.y >> 4) == band) {
			vec4 g1 = at(t_g1, c), g2 = at(t_g2, c);
			float bay = float(BAYF[(QX & 3) | ((QY & 3) << 2)]) / 16.0;
			if (g2.x > 0.0) {
				col = vec4(0.0, 0.0, 0.0, 0.62 * g2.x);
				float e = g2.y * (0.6 + 0.4 * vnoise(X, c, 3.0, floor(prm(0).z / 8.0)));
				if (new_look == 1) { if (e > 0.25) col = vec4(e > 0.6 ? E4 : E5, 1.0); } // no checker
				else if (e > bay) col = vec4(e > 0.55 + bay * 0.3 ? E4 : E5, 1.0);
			}
			if (g1.w > 0.5 && g1.w < 1.5) {
				if (new_look == 1 ? g1.z > 0.2 : g1.z > bay * 0.9) col = vec4((new_look == 1 ? g1.z > 0.6 : g1.z > 0.7) ? R3 : R4, 1.0);
				else col = vec4(0.08, 0.0, 0.0, max(col.a, 0.35));
			}
			if (g2.z > 0.02 && col.a < 1.0) col = vec4(0.1, 0.16, 0.26, max(col.a, 0.35 * g2.z));
		}
	}
	COLOR = col;
}
#endif

#if PASS == 35
// ---- OCCUPANCY: per slot (256 x 15 texels), band and screen column k = gx - gy (+128):
// r = 1 if a flame cell of that band and column would be drawn (F > 0.05), g = 1 if a
// ground tongue would. The band pass reads it to skip the pixels with nothing near them.
void fragment() {
	ivec2 px = ivec2(floor(FRAGCOORD.xy));
	int sx = px.x / 256, slot_row = px.y / 15;
	int band = px.y - slot_row * 15;
	int k = px.x - sx * 256 - 128;
	Ctx X;
	X.cell = px; X.lc = ivec2(0); X.so = ivec2(sx * SW, slot_row * SW); X.slot = sx + slot_row * 4;
	float fl = 0.0, gr = 0.0;
	if (prm(4).w > 0.5) {
		bool fluid_on = prm(5).z > 0.5;
		bool ground_on = prm(6).z > 0.5;
		for (int s = band * 16; s <= band * 16 + 30; s++) {
			if (((s + k) & 1) != 0) continue;
			int gx = (s + k) / 2, gy = (s - k) / 2;
			if (gx < 0 || gy < 0 || gx >= SW || gy >= SW || (gx >> 4) + (gy >> 4) != band) continue;
			ivec2 lc = ivec2(gx, gy);
			if (fluid_on && at(t_fa, lc).x > 0.05) fl = 1.0;
			if (ground_on && ((gx * 5 + gy * 3) % 6) == 0) {
				vec4 g1 = at(t_g1, lc);
				if (g1.w > 0.5 && g1.w < 1.5 && g1.z > 0.08) gr = 1.0;
			}
		}
	}
	COLOR = vec4(fl, gr, 0.0, 1.0);
}
#endif

#if PASS == 36 || PASS == 37
// ---- AIR (air physics phase 1): the air's fronts and elements this step, per cell ----
// AirField.pack(): 5 texels an item in t_air_el's row of the slot, prm(7).x of them.
// Element: (kind, x, y, amp) (gam, q, rc, lift) (reach, R or rv, th, ox) (down, starve, vx, vy) (carry, side)
// Front:   (kind, ox, oy, r) (th, s, cos a, sin a) (span, spin, wake, carry) (cut, sign, hw, sign of c) (side)
// Out: 36 = (wind u, v, lift, air left), 37 = (spin, cut, side of the strongest wind, carry).
void fragment() {
	Ctx X = locate(FRAGCOORD.xy);
	vec2 W = vec2(0.0);
	float wl = 0.0, oxy = 1.0, spn = 0.0, cut = 0.0, side = 0.0, carry = 0.0;
	int n = int(prm(7).x);
	vec2 P = vec2(LC);
	for (int i = 0; i < 48; i++) {
		if (i >= n) break;
		vec4 t0 = ael(SLOT, i, 0), t1 = ael(SLOT, i, 1), t2 = ael(SLOT, i, 2), t3 = ael(SLOT, i, 3), t4 = ael(SLOT, i, 4);
		int kind = int(t0.x + 0.5);
		vec2 wv = vec2(0.0);
		float sd = 0.0, cy = 0.0;
		if (kind < 10) {
			float a = t0.w, gam = t1.x, q = t1.y, rc = t1.z, lift = t1.w, rm = t2.x;
			vec2 dd = P - t0.yz;
			float r2 = dot(dd, dd), r = sqrt(r2) + 1e-6;
			if (a <= 0.0 || r > rm) continue;
			float rc2 = rc * rc;
			if (kind == 1) { // vort
				float pr = 2.0 * r * rc / (r2 + rc2) * (1.0 - r / rm) * a;
				wv = vec2(-dd.y * gam + dd.x * q, dd.x * gam + dd.y * q) / r * pr;
				spn += abs(gam) * pr;
				if (lift != 0.0) wl += lift * a * exp(-r2 / rc2);
			} else if (kind == 2) { // blob (t3.zw = its velocity x strength)
				float w = a * exp(-r2 / rc2);
				wv = vec2(t3.z * w - dd.y / r * gam * w, t3.w * w + dd.x / r * gam * w);
				spn += abs(gam) * w;
				if (lift != 0.0) wl += lift * w;
			} else if (kind == 3) { // shell
				float R = t2.y, th = t2.z;
				float bl = exp(-pow((r - R) / th, 2.0)) * a;
				float qo = r > R ? q : -0.3 * q;
				wv = vec2(-dd.y * gam + dd.x * qo, dd.x * gam + dd.y * qo) / r * bl;
				spn += abs(gam) * bl;
				if (lift != 0.0) wl += lift * bl;
			} else if (kind == 4) { // void
				float rv = t2.y;
				float pr = 2.0 * r * rc / (r2 + rc2) * max(0.0, 1.0 - r / rm) * a;
				float qi = abs(q), sg = gam != 0.0 ? gam : qi * 1.5;
				wv = vec2(-dd.y * sg - dd.x * qi, dd.x * sg - dd.y * qi) / r * pr;
				spn += abs(sg) * pr * 0.5;
				float ins = clamp((rv - r) / 1.5 + 0.5, 0.0, 1.0);
				if (ins > 0.0) oxy *= 1.0 - (1.0 - t2.w) * ins * a;
			} else if (kind == 5) { // press
				float R = t2.y, th = t2.z;
				float ins = clamp((R - r) / 2.0 + 0.5, 0.0, 1.0);
				float bl = exp(-pow((r - R) / th, 2.0)) * a;
				wl -= t3.x * ins * a;
				oxy *= 1.0 - t3.y * ins * a;
				wv = dd / r * q * bl;
			}
			sd = t4.y; cy = t4.x;
		} else {
			float r = t0.w, th = t1.x, s = t1.y, ca = t1.z, sa = t1.w;
			float span = t2.x, spin = t2.y, wake = t2.z;
			vec2 dd = P - t0.yz;
			if (s == 0.0) continue;
			if (kind == 11) { // a straight wall
				float hw = t3.z;
				float d0 = max(0.0, r - th * (4.0 + 3.0 * wake)), d1 = r + th * 1.5;
				float d = dd.x * ca + dd.y * sa, l = abs(-dd.x * sa + dd.y * ca);
				if (d < d0 || d > d1) continue;
				float wa = clamp((hw - l) / 3.0 + 0.5, 0.0, 1.0);
				if (wa <= 0.0) continue;
				float qq = (d - r) / th;
				float w = qq > -1.2 ? exp(-qq * qq * 2.0) : 0.0;
				if (qq < -1.0) w += wake * 0.5 * max(0.0, 1.0 + (qq + 1.0) / 4.0);
				w *= wa;
				if (w < 0.01) continue;
				wv = vec2(ca, sa) * s * w;
			} else { // an arc, ring or blade
				float wr = th * (4.0 + 3.0 * wake), r0 = max(0.0, r - wr), r1 = r + th * 1.5;
				float d = length(dd);
				if (d < r0 || d > r1 || d < 0.5) continue;
				vec2 nn = dd / d;
				float wa = 1.0;
				if (span < 3.14159265) {
					float ang = acos(clamp(nn.x * ca + nn.y * sa, -1.0, 1.0));
					wa = clamp((span - ang) / 0.1 + 0.5, 0.0, 1.0);
					if (wa <= 0.0) continue;
				}
				float qq = (d - r) / th;
				float w = qq > -1.2 ? exp(-qq * qq * 2.0) : 0.0;
				if (t3.w > 0.0 && qq < -1.0) w += wake * 0.5 * max(0.0, 1.0 + (qq + 1.0) / 4.0);
				w *= wa;
				if (w < 0.01) continue;
				vec2 tt = vec2(-nn.y, nn.x);
				wv = (nn * t3.y + tt * spin) * s * w;
				if (spin != 0.0) spn += abs(spin) * s * w * 0.5;
				if (t3.x > 0.0 && abs(qq) < 0.7) cut = max(cut, t3.x * wa);
			}
			sd = t4.x; cy = t2.w;
		}
		W += wv;
		float m = abs(wv.x) + abs(wv.y);
		side += sd * m;
		if (cy > 0.0 && m > 0.0) carry = max(carry, cy);
	}
#if PASS == 36
	COLOR = vec4(W, wl, oxy);
#else
	COLOR = vec4(spn, cut, side >= 0.0 ? 1.0 : -1.0, carry);
#endif
}
#endif
