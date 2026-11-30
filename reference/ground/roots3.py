"""Roots round 3: thicker, more branching, rounded roots with moss, coloured like each tree's
trunk; Tidereach trees 3, 4 and 5 (TR-03-8, -9 without its green tile, -10); two muds."""
import sys, glob
sys.path.insert(0, "/home/claude/scripts")
from pathlib import Path
from PIL import Image
import ground_a as ga
out = Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
D = Path("/home/claude/drafts")

def lum(c): return 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]

def tree(n, strip_tile=False):
    im = Image.open(D / f"art/TR-03/TR-03-{n}_2026-11-29.png").convert("RGBA")
    if strip_tile:   # remove the green ground tile under tree 4
        px = im.load()
        for y in range(im.height - 18, im.height):
            for x in range(im.width):
                r, g, b, a = px[x, y]
                if a and (g > r + 8 or (b > r and g > r) or lum((r, g, b)) < 40):
                    px[x, y] = (0, 0, 0, 0)
    bb = im.getbbox(); im = im.crop((0, 0, im.width, bb[3]))
    return im

def trunk_ramp(im):
    px = im.load(); cols = []
    for y in range(int(im.height * 0.55), im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a > 200 and not (g > r + 6 and g > b) and 30 < lum((r, g, b)) < 220:
                cols.append((r, g, b))
    cols.sort(key=lum)
    n = len(cols); ramp = []
    for k in range(5):
        part = cols[int(n * k / 5): max(int(n * (k + 1) / 5), int(n * k / 5) + 1)]
        ramp.append(tuple(sum(c[i] for c in part) // len(part) for i in range(3)))
    return ramp

TREES = [(8, tree(8)), (9, tree(9, strip_tile=True)), (10, tree(10))]
SPOTS = [(2.5, 2.5), (6.5, 4.5), (3.5, 6.5)]

# muds: PixelLab rainforest mud (TR-01-1 tiles 2-4) and the method A mud
sheet = Image.open(D / "art/TR-01/TR-01-1_2026-11-29_1.png").convert("RGBA")
pl_mud = [sheet.crop(((q % 2) * 32, (q // 2) * 32, (q % 2) * 32 + 32, (q // 2) * 32 + 32)) for q in (1, 2, 3)]
b = ga.BIOMES["tidereach_roots"]
ga.N = 8
for name, base in (("pixellab_mud", pl_mud), ("mud_A", None)):
    f = ga.Field(b["base"], b["ramp"], 91, base_imgs=base)
    ga.roots_tree(f, [(u, v, trunk_ramp(im)) for (u, v), (_, im) in zip(SPOTS, TREES)])
    tiles = f.cut()
    d = out / name; d.mkdir(exist_ok=True)
    f.img.save(d / "field.png")
    for (i, j), t in tiles.items():
        t.save(d / f"tile_{i}_{j}.png")
    M = 16; W, H = 32 * M + 16, 16 * M + 40 + 130; ox = 16 + (M - 1) * 16
    chk = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for _, i, j in sorted((i + j, i, j) for i in range(M) for j in range(M)):
        chk.alpha_composite(tiles[(i % 8, j % 8)], (ox + (i - j) * 16, 130 + (i + j) * 8))
    chk.save(d / "check_plain.png")
    spots = []
    for ri in range(2):
        for rj in range(2):
            for (tu, tv), (_, im) in zip(SPOTS, TREES):
                u, v = tu + ri * 8, tv + rj * 8
                spots.append((u + v, ox + 16 + (u - v) * 16, 130 + 8 + (u + v) * 8, im))
    for _, x, y, im in sorted(spots, key=lambda s: s[0]):
        chk.alpha_composite(im, (int(x - im.width / 2), int(y - im.height + 4)))
    chk.save(d / "check.png")
for n, im in TREES:
    im.save(out / f"tree_{n}.png")
