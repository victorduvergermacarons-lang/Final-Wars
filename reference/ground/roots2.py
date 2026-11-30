"""Roots round 2: tree root networks on an 8x8 wrapping field, cut into tiles, shown with trees."""
import sys, glob
sys.path.insert(0, "/home/claude/scripts")
from pathlib import Path
from PIL import Image
import ground_a as ga
out = Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
ga.N = 8
b = ga.BIOMES["tidereach_roots"]
ROOT = [(58, 42, 30), (86, 64, 44), (116, 88, 60), (146, 114, 80), (176, 142, 102)]
tree = Image.open(sorted(glob.glob("/home/claude/drafts/art/TR-03/TR-03-6_*.png"))[0]).convert("RGBA")
for n, trees in enumerate([[(2.5, 2.5), (6.5, 5.5)], [(2.5, 5.5), (5.5, 1.5), (6.5, 6.5)]]):
    f = ga.Field(b["base"], b["ramp"], 70 + n)
    ga.roots_tree(f, ROOT, trees)
    tiles = f.cut()
    d = out / f"v{n+1}"; d.mkdir(exist_ok=True)
    f.img.save(d / "field.png")
    for (i, j), t in tiles.items():
        t.save(d / f"tile_{i}_{j}.png")
    M = 16; W, H = 32 * M + 16, 16 * M + 40 + 120; ox = 16 + (M - 1) * 16
    chk = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for _, i, j in sorted((i + j, i, j) for i in range(M) for j in range(M)):
        chk.alpha_composite(tiles[(i % 8, j % 8)], (ox + (i - j) * 16, 120 + (i + j) * 8))
    chk.save(d / "check_plain.png")
    for (tu, tv) in trees:  # trees on their trunk tiles, every repeat, back to front
        pass
    spots = []
    for ri in range(2):
        for rj in range(2):
            for (tu, tv) in trees:
                u, v = tu + ri * 8, tv + rj * 8
                x, y = ox + 16 + (u - v) * 16, 120 + 8 + (u + v) * 8
                spots.append((u + v, x, y))
    for _, x, y in sorted(spots):
        chk.alpha_composite(tree, (int(x - tree.width / 2), int(y - tree.height + 6)))
    chk.save(d / "check.png")
