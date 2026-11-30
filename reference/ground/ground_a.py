"""Ground method A: a feature drawn by code across a whole field, then cut into tiles.

The plain ground comes from the game's own iso_basic tiles recoloured onto a biome ramp.
The feature (roots, sulfur crust, crystals) is drawn once over a 6x6 field in ground
space, so it crosses tile edges and always joins. Each tile is then cut out (its top
face over the original block sides) and the 36 tiles are written out, plus a 12x12
check field built from the cut tiles (the 6x6 block repeated 2x2).

usage: ground_a.py OUT_DIR
"""
import sys, math, random, json
from pathlib import Path
from PIL import Image

TILES = Path("/home/claude/final-wars/assets/tiles/iso_basic")
N = 6

def lum(c):
    return 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]

def recolour(im, ramp):
    """Map each pixel's brightness rank onto the ramp (keeps the artist's texture)."""
    px = im.load()
    cols = sorted({px[x, y][:3] for y in range(im.height) for x in range(im.width) if px[x, y][3]}, key=lum)
    lo, hi = lum(cols[0]), lum(cols[-1])
    out = im.copy(); o = out.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a:
                t = (lum((r, g, b)) - lo) / max(1, hi - lo)
                o[x, y] = ramp[min(len(ramp) - 1, int(t * len(ramp)))] + (a,)
    return out

def top_mask():
    """Pixels of a tile picture that belong to its top face (32x32 tile, top face y 8..24)."""
    m = set()
    for y in range(8, 25):
        for x in range(32):
            if abs(x - 15.5) / 16 + abs(y - 16) / 8 <= 1.0:
                m.add((x, y))
    return m

TOP = top_mask()

class Field:
    def __init__(self, base_ids, ramp, seed, base_imgs=None):
        self.rnd = random.Random(seed)
        self.base = base_imgs or [recolour(Image.open(TILES / f"tile_{i:03d}.png").convert("RGBA"), ramp) for i in base_ids]
        self.ox, self.oy = 16 + (N - 1) * 16, 8
        self.W, self.H = 32 * N + 16, 16 * N + 40
        self.pick = [[self.rnd.randrange(len(self.base)) for _ in range(N)] for _ in range(N)]
        self.img = Image.new("RGBA", (self.W, self.H), (0, 0, 0, 0))
        self.owner = {}
        for _, i, j in sorted((i + j, i, j) for i in range(N) for j in range(N)):
            t = self.base[self.pick[i][j]]; px, py = self.pos(i, j)
            self.img.alpha_composite(t, (px, py))
            tp = t.load()
            for y in range(32):
                for x in range(32):
                    if tp[x, y][3]:
                        self.owner[(px + x, py + y)] = (i, j)
        self.plane = set()
        for y in range(self.H):
            for x in range(self.W):
                u, v = self.ground(x, y)
                if 0 <= u < N and 0 <= v < N:
                    self.plane.add((x, y))

    def ground(self, x, y):
        a = (x + 0.5 - self.ox - 16) / 16; b = (y + 0.5 - self.oy - 8) / 8
        return (a + b) / 2, (b - a) / 2

    def pos(self, i, j):
        return self.ox + (i - j) * 16, self.oy + (i + j) * 8

    def screen(self, u, v):
        """Ground point (u, v) in tile units to field pixels (top face plane)."""
        return self.ox + 16 + (u - v) * 16, self.oy + 8 + (u + v) * 8

    def paint_mask(self, mask, ramp, lit=True, shadow=0.55, on_plane=True):
        """Shade a mask: top edge light, bottom edge dark, a soft shadow under it."""
        px = self.img.load()
        if shadow:
            for (x, y) in mask:
                for dy in (1, 2):
                    p = (x, y + dy)
                    if p not in mask and p in self.plane and 0 <= p[0] < self.W and 0 <= p[1] < self.H:
                        r, g, b, a = px[p]
                        f = shadow if dy == 1 else (1 + shadow) / 2
                        px[p] = (int(r * f), int(g * f), int(b * f), a)
        for (x, y) in mask:
            if on_plane and (x, y) not in self.plane:
                continue
            if not (0 <= x < self.W and 0 <= y < self.H):
                continue
            k = 2
            if lit and (x, y - 1) not in mask: k = 4
            elif (x, y + 1) not in mask: k = 0
            elif (x - 1, y) not in mask: k = 3
            elif (x + 1, y) not in mask: k = 1
            px[x, y] = ramp[k] + (255,)

    def cut(self):
        tiles = {}
        for i in range(N):
            for j in range(N):
                t = self.base[self.pick[i][j]].copy(); tp = t.load()
                px, py = self.pos(i, j); fp = self.img.load()
                for y in range(32):
                    for x in range(32):
                        if self.owner.get((px + x, py + y)) == (i, j):
                            tp[x, y] = fp[px + x, py + y]
                tiles[(i, j)] = t
        return tiles

# ---------------------------------------------------------------- features
def roots(f, ramp, count=3, length=(4, 6), wrap=True):
    r = f.rnd; mask = set()
    def grow(u, v, ang, length, width):
        steps = int(length * 14)
        for s in range(steps):
            ang += r.uniform(-0.18, 0.18)
            u += math.cos(ang) / 14; v += math.sin(ang) / 14
            w = max(1.0, width * (1 - s / steps * 0.6))
            offs = (-N, 0, N) if wrap else (0,)
            if not wrap and not (-0.2 < u < N + 0.2 and -0.2 < v < N + 0.2):
                return
            for ou in offs:          # wrap, so the field repeats without a seam
                for ov in offs:
                    x, y = f.screen(((u % N) if wrap else u) + ou, ((v % N) if wrap else v) + ov)
                    for dx in range(-2, 3):
                        for dy in range(-1, 2):
                            if dx * dx / (w * w) + dy * dy / max(0.5, (w / 2) ** 2) <= 1:
                                mask.add((int(round(x + dx)), int(round(y + dy))))
            if r.random() < 0.02 and width > 1.8:
                grow(u, v, ang + r.choice((-1, 1)) * r.uniform(0.5, 1.1), length * 0.45, width * 0.7)
    for _ in range(count):
        edge = r.randrange(4)
        u, v = [(0, r.uniform(0, N)), (N, r.uniform(0, N)), (r.uniform(0, N), 0), (r.uniform(0, N), N)][edge]
        ang = [0, math.pi, math.pi / 2, -math.pi / 2][edge] + r.uniform(-0.5, 0.5)
        grow(u, v, ang, r.uniform(*length), r.uniform(3.0, 3.8))
    f.paint_mask(mask, ramp)
    # a few moss specks on the roots
    px = f.img.load()
    for (x, y) in list(mask)[::23]:
        if (x, y) in f.plane:
            px[x, y] = (88, 124, 54, 255)

def sulfur(f, ramp_crust, ramp_pool, npts=34, prob=0.42, pools=3):
    r = f.rnd
    pts = [(r.uniform(0, N), r.uniform(0, N)) for _ in range(npts)]
    crust = [r.random() < prob for _ in pts]
    mask = set()
    for (x, y) in f.plane:
        # back to ground space
        u, v = f.ground(x, y)
        wd = lambda a, b: min(abs(a - b), N - abs(a - b))
        d = sorted((wd(u, p[0]) ** 2 + wd(v, p[1]) ** 2, k) for k, p in enumerate(pts))
        k = d[0][1]
        if crust[k] and math.sqrt(d[1][0]) - math.sqrt(d[0][0]) > 0.05:   # leave cracks between cells
            mask.add((x, y))
    f.paint_mask(mask, ramp_crust, shadow=0.7)
    pool = set()
    for _ in range(pools):
        cu, cv, rad = r.uniform(0.5, N - 0.5), r.uniform(0.5, N - 0.5), r.uniform(0.22, 0.4)
        for (x, y) in f.plane:
            u, v = f.ground(x, y)
            if (u - cu) ** 2 + (v - cv) ** 2 < rad * rad:
                pool.add((x, y))
    px = f.img.load()
    for (x, y) in pool:
        edge = any((x + dx, y + dy) not in pool for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
        px[x, y] = (ramp_pool[4] if edge else ramp_pool[2 if (x + y) % 5 else 3]) + (255,)

def crystals(f, ramp, chance=0.3):
    r = f.rnd; px = f.img.load()
    for i in range(N):
        for j in range(N):
            for _ in range(1 if r.random() < chance else 0):
                u, v = i + r.uniform(0.25, 0.75), j + r.uniform(0.25, 0.75)
                bx, by = f.screen(u, v)
                for c in range(r.randint(3, 6)):
                    x0 = int(bx + r.randint(-6, 6)); y0 = int(by + r.randint(-3, 3))
                    h = r.randint(6, 15); w = r.randint(1, 2); lean = r.choice((-1, 0, 1))
                    # shadow on the floor
                    for dx in range(-w - 1, w + 3):
                        p = (x0 + dx, y0 + 1)
                        if p in f.plane:
                            q = px[p]; px[p] = (int(q[0] * .6), int(q[1] * .6), int(q[2] * .6), q[3])
                    for t in range(h):
                        sx = x0 + int(lean * t / 4)
                        for dx in range(-w, w + 1):
                            k = 4 if dx < 0 else (2 if dx == 0 else 1)
                            if t >= h - 2: k = 5 if dx <= 0 else 3
                            p = (sx + dx, y0 - t)
                            if 0 <= p[0] < f.W and 0 <= p[1] < f.H:
                                px[p] = ramp[k] + (255,)

BIOMES = {
    "tidereach_roots": dict(base=[21, 17, 18], ramp=[(30, 24, 20), (44, 34, 27), (58, 44, 33), (72, 55, 40), (88, 68, 49), (104, 82, 58)],
                            feature=lambda f: roots(f, [(46, 34, 24), (66, 50, 34), (92, 70, 46), (118, 92, 62), (142, 114, 78)])),
    "ashkara_sulfur": dict(base=[17, 18, 2], ramp=[(46, 44, 46), (62, 60, 62), (80, 77, 78), (98, 94, 94), (118, 112, 110), (138, 132, 128)],
                           feature=lambda f: sulfur(f, [(128, 112, 54), (164, 146, 70), (196, 176, 92), (220, 202, 120), (238, 226, 160)],
                                                    [(70, 90, 30), (96, 120, 36), (128, 150, 46), (164, 182, 70), (204, 214, 120)])),
    "underground_crystals": dict(base=[11, 12, 13], ramp=[(30, 27, 36), (42, 38, 50), (56, 50, 64), (70, 63, 78), (86, 78, 94), (102, 94, 110)],
                                 feature=lambda f: crystals(f, [(40, 70, 92), (52, 110, 132), (70, 152, 170), (110, 196, 206), (160, 226, 230), (220, 250, 250)])),
}

if __name__ == "__main__":
    out = Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
    for n, (name, b) in enumerate(BIOMES.items()):
        f = Field(b["base"], b["ramp"], 40 + n)
        plain = f.img.copy()
        b["feature"](f)
        tiles = f.cut()
        d = out / name; d.mkdir(exist_ok=True)
        f.img.save(d / "field.png"); plain.save(d / "plain.png")
        for (i, j), t in tiles.items():
            t.save(d / f"tile_{i}_{j}.png")
        # 12x12 check field from the cut tiles (the 6x6 block repeated)
        M = 12; W, H = 32 * M + 16, 16 * M + 40; ox = 16 + (M - 1) * 16
        chk = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        for _, i, j in sorted((i + j, i, j) for i in range(M) for j in range(M)):
            chk.alpha_composite(tiles[(i % N, j % N)], (ox + (i - j) * 16, 8 + (i + j) * 8))
        chk.save(d / "check.png")

# ---------------------------------------------------------------- roots from a tree (round 2)
def roots_tree(f, trees, moss=((70, 104, 40), (96, 136, 52), (128, 166, 70))):
    """Surface roots the way rainforest trees grow them (round 3).

    trees: [(u, v, ramp)] with ramp = 5 colours dark..light taken from that tree's trunk.
    - 6-8 main roots leave the trunk in a ring; next to the trunk they are thick buttress
      flanges (raised, long shadow) that flatten and thin out with distance.
    - They snake along the surface with smooth, correlated turns.
    - They fork often; the two branches share the parent's thickness (w^2 = a^2 + b^2),
      at 25-50 degrees, down to fine rootlets.
    - Further out they dip under the mud and come back up (a low mound marks it).
    - Shading is rounded across each root (light on top, dark underneath) so roots read
      as round; moss grows in patches along their tops; the field wraps with no seam.
    """
    r = f.rnd
    owner, height = {}, {}
    mounds = set()

    def stamp(u, v, w, raised, t):
        for ou in (-N, 0, N):
            for ov in (-N, 0, N):
                x, y = f.screen((u % N) + ou, (v % N) + ov)
                rw = max(0.6, w / 2)
                for dx in range(-int(rw) - 1, int(rw) + 2):
                    for dy in range(-int(rw * 0.6) - 1, int(rw * 0.6) + 2):
                        if dx * dx / (rw * rw) + dy * dy / max(0.35, (rw * 0.6) ** 2) <= 1:
                            p = (int(round(x + dx)), int(round(y + dy)))
                            if height.get(p, -1) <= raised:
                                owner[p] = t; height[p] = raised

    def mound(u, v, w):
        for ou in (-N, 0, N):
            for ov in (-N, 0, N):
                x, y = f.screen((u % N) + ou, (v % N) + ov)
                for dx in range(-int(w / 2), int(w / 2) + 1):
                    mounds.add((int(round(x + dx)), int(round(y))))

    def grow(u, v, ang, w0, dist, depth, L, t):
        turn = 0.0; buried = False; left = 0
        w = w0
        while w > 0.9 and depth < 6 and dist < L:
            step = 1 / 16
            turn = turn * 0.85 + r.uniform(-0.07, 0.07)
            ang += turn
            u += math.cos(ang) * step; v += math.sin(ang) * step
            dist += step
            w = w0 * (1 - dist / L) ** 0.9
            if dist < 0.45:
                w *= 1.0 + (0.45 - dist) * 1.6          # buttress flare at the trunk
            if not buried and dist > 1.0 and r.random() < 0.01 * dist:
                buried = True; left = r.uniform(0.12, 0.35)
            if buried:
                mound(u, v, w); left -= step
                if left <= 0:
                    buried = False
                continue
            raised = 3 if dist < 0.45 else (2 if dist < 1.1 else 1)
            stamp(u, v, w, raised, t)
            if dist > 0.35 and r.random() < 0.06 and w > 1.6:
                split = r.uniform(0.55, 0.75)
                da = r.uniform(0.45, 0.85) * r.choice((-1, 1))
                cw = w * math.sqrt(1 - split)
                cl = dist + (L - dist) * r.uniform(0.6, 0.9)
                grow(u, v, ang + da, cw / max(0.15, (1 - dist / cl) ** 0.9), dist, depth + 1, cl, t)
                w0 *= math.sqrt(split); ang -= da * 0.25
    for t, (tu, tv, _) in enumerate(trees):
        n = r.randint(6, 8)
        base = r.uniform(0, math.tau)
        for k in range(n):
            ang = base + k * math.tau / n + r.uniform(-0.2, 0.2)
            grow(tu + math.cos(ang) * 0.2, tv + math.sin(ang) * 0.2, ang, r.uniform(7.0, 9.0), 0.0, 0, r.uniform(2.6, 3.8), t)
    px = f.img.load()
    mask = owner
    for p in mounds:
        if p in f.plane and p not in mask:
            q = px[p]; px[p] = (int(q[0] * 0.8), int(q[1] * 0.8), int(q[2] * 0.8), q[3])
    for p in mask:
        for dy in range(1, 2 + height[p]):
            s2 = (p[0] + (1 if dy > 1 else 0), p[1] + dy)
            if s2 not in mask and s2 in f.plane:
                q = px[s2]; k = 0.5 if dy == 1 else 0.7
                px[s2] = (int(q[0] * k), int(q[1] * k), int(q[2] * k), q[3])
    for (x, y), t in mask.items():
        if (x, y) not in f.plane:
            continue
        ramp = trees[t][2]
        up = 0
        while (x, y - up - 1) in mask and up < 6: up += 1
        dn = 0
        while (x, y + dn + 1) in mask and dn < 6: dn += 1
        th = up + dn + 1
        frac = up / max(1, th - 1) if th > 1 else 0.5      # 0 on the top edge, 1 on the bottom edge
        k = 4 - int(round(frac * 4))
        if th <= 2: k = 3 if up == 0 else 1
        if (x - 1, y) not in mask and k > 0: k = min(4, k + 1)   # light from the left
        if (x + 1, y) not in mask and k > 0: k -= 1
        px[x, y] = ramp[max(0, min(4, k))] + (255,)
    # moss on the tops of the roots, in patches
    patches = [(r.uniform(0, f.W), r.uniform(0, f.H), r.uniform(5, 12)) for _ in range(int(f.W * f.H / 700))]
    for (x, y), t in mask.items():
        if (x, y) in f.plane and (x, y - 1) not in mask:
            for cx, cy, rad in patches:
                if (x - cx) ** 2 + ((y - cy) * 2) ** 2 < rad * rad:
                    px[x, y] = moss[2] + (255,)
                    if (x, y + 1) in mask and (x + y) % 3:
                        px[x, y + 1] = moss[1] + (255,)
                    if (x, y + 2) in mask and (x * 7 + y) % 5 == 0:
                        px[x, y + 2] = moss[0] + (255,)
                    break
