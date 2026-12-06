"""Checks the Stone Skin shader against the stone skin bench's look 3, ported here
line for line from earth-stone-skin-code.html (buildShader with LOOK 'warm', then
composite with every band of a row on, no flash or glint).
    python3 tools/stone_skin_check.py <shots dir> [idle|run ...]
Reads stone_raw_<anim>.png (the hero's 8 facings) and stone_grid_<anim>.png (the
shader's output, rows 0-3 stacks) from tests/visual/stone_skin_shots.tscn; prints
how many pixels differ by more than 2 per channel, and writes stone_ref_<anim>.png
and stone_diff_<anim>.png beside them.
"""
import math
import sys
from PIL import Image

W = 48
TINT = 0.85
PLATE = 5
OUTL1 = (26, 13, 28)
GR = [(36, 21, 39), (47, 34, 49), (74, 54, 49), (91, 68, 51), (105, 82, 62), (121, 96, 72), (137, 119, 98),
      (153, 134, 109), (166, 146, 120), (178, 160, 134)]
M32 = 0xFFFFFFFF


def bench_hash(x, y, s):
    return ((((x + 4000) * 73856093) & M32) ^ (((y + 4000) * 19349663) & M32) ^ ((s * 83492791) & M32)) % 1000 / 1000


def band_of(dy):
    return 1 if dy >= -10 else 2 if dy >= -21 else 3


def plate_id(dx, dy):
    ph = PLATE
    pv = max(3, round(ph * 0.8))
    ry = (dy + 400) // pv
    cx = (dx + 400 + (ry & 1) * (ph >> 1)) // ph
    return band_of(dy) * 100000 + ry * 300 + cx


def lum(c):
    return c[0] * 0.3 + c[1] * 0.59 + c[2] * 0.11


def lerp(c, d, a):
    return tuple(c[i] + (d[i] - c[i]) * a for i in range(3))


def grad_w(l):
    t = min(1, max(0, (l - 12) / (230 - 12)))
    x = t * (len(GR) - 1)
    i = min(len(GR) - 2, math.floor(x))
    return lerp(GR[i], GR[i + 1], x - i)


def build(F):
    """F: dict (dx, dy) -> (r, g, b) in y-major order. Returns (dx, dy) -> (colour, band)."""
    avg = {}
    for (dx, dy), c in F.items():
        l = lum(c)
        if l < 12:
            continue
        p = plate_id(dx, dy)
        a = avg.setdefault(p, [0, 0])
        a[0] += l
        a[1] += 1
    px = {}
    for (dx, dy), c in F.items():
        l = lum(c)
        p = plate_id(dx, dy)
        if l < 12:
            col = c
        else:
            a = avg[p]
            m = 0.4 * a[0] / a[1] + 0.6 * l
            col = grad_w(m)
            v = (bench_hash(p, 7, 3) - 0.5) * 0.08
            col = tuple(x * (1 + v) for x in col)
            sr = plate_id(dx + 1, dy) != p and (dx + 1, dy) in F
            sd = plate_id(dx, dy + 1) != p and (dx, dy + 1) in F
            su = plate_id(dx, dy - 1) != p and (dx, dy - 1) in F
            sl = plate_id(dx - 1, dy) != p and (dx - 1, dy) in F
            if sr or sd:
                col = tuple(x * 0.72 for x in col)
            elif su or sl:
                col = tuple(min(255, x * 1.07) for x in col)
            col = lerp(c, col, TINT)
        px[(dx, dy)] = (col, band_of(dy))
    for (dx, dy) in F:
        for a, b in ((1, 0), (-1, 0), (0, -1)):
            k = (dx + a, dy + b)
            if k in F or k in px or k[1] > 0:
                continue
            px[k] = (OUTL1, band_of(dy))
    return px


def clamp8(x):
    return 0 if x < 0 else 255 if x > 255 else int(x)


def main():
    d = sys.argv[1]
    anims = sys.argv[2:] or ["idle", "run"]
    worst = 0
    for anim in anims:
        raw = Image.open("%s/stone_raw_%s.png" % (d, anim)).convert("RGBA")
        got = Image.open("%s/stone_grid_%s.png" % (d, anim)).convert("RGBA")
        ref = Image.new("RGBA", got.size, (0, 0, 0, 0))
        diff = Image.new("RGB", got.size, (0, 0, 0))
        bad = 0
        total = 0
        for col in range(8):
            F = {}
            for y in range(W):
                for x in range(W):
                    p = raw.getpixel((col * W + x, y))
                    if p[3] > 8:
                        F[(x - 24, y - 39)] = p[:3]
            px = build(F)
            for n in range(4):
                for y in range(W):
                    for x in range(W):
                        k = (x - 24, y - 39)
                        if k in px and px[k][1] <= n:
                            c = tuple(clamp8(v) for v in px[k][0]) + (255,)
                        elif k in F:
                            c = F[k] + (255,)
                        else:
                            c = (0, 0, 0, 0)
                        X, Y = col * W + x, n * W + y
                        ref.putpixel((X, Y), c)
                        g = got.getpixel((X, Y))
                        if c[3] == 0 and g[3] == 0:
                            continue
                        total += 1
                        e = max(abs(c[i] - g[i]) for i in range(4))
                        worst = max(worst, e)
                        if e > 2:
                            bad += 1
                            diff.putpixel((X, Y), (255, 0, 255))
                        else:
                            diff.putpixel((X, Y), (60, 60, 60))
        ref.save("%s/stone_ref_%s.png" % (d, anim))
        diff.save("%s/stone_diff_%s.png" % (d, anim))
        print("%s: %d of %d pixels differ by more than 2 (largest difference %d)" % (anim, bad, total, worst))


main()
