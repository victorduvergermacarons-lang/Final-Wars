"""Tidereach look (2026-12-09): the canopy shade stamps of the Tidereach trees (run
again after adding a tree; kept for the record).

Usage: python3 tools/once/tidereach_canopy_shade.py
For each tree sprite in assets/props/tidereach/ this writes
assets/props/tidereach/shade/<name>.png and <name>_flip.png: its canopy's outline
squashed to half height and dithered (4 x 4 Bayer) as the Tidereach look draft lays
each tree's shade on the ground (canopy width x 1.05, height x 0.55, black where the
squashed canopy covers more than the Bayer threshold), and shade.json with, per stamp,
where its top-left goes relative to the sprite's top-left (art px), and the canopy's
box in the sprite (for "under the canopy").

The draft splits each tree into trunk and canopy layers; our sprites are whole, so the
canopy is the sprite's opaque pixels above the trunk: rows down to where the sprite
narrows below 35 % of its widest row (in its lower half).
"""
import json, os
from PIL import Image

HERE = os.path.dirname(__file__)
SRC = os.path.join(HERE, "../../assets/props/tidereach")
OUT = os.path.join(SRC, "shade")
TREES = ["JT-05-3", "JT-13-1", "TR-03-6", "TR-03-7", "TR-03-8", "TR-03-10", "TR-04-1", "TR-04-2", "TR-04-3",
         "TR-04-4", "TR-04-5", "TR-04-6", "TR-04-7", "TR-04-8", "ZR-02-9", "ZR-02-10"]
# The tall glowing trees (TR-04-1 to 4) flare at the base, so the narrowing test
# misses their crowns: the crown's last row by eye.
CROWN = {"TR-04-1": 70, "TR-04-2": 32, "TR-04-3": 62, "TR-04-4": 46}
B = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]


def bay(x, y):
    return (B[(y & 3) * 4 + (x & 3)] + 0.5) / 16


def canopy_box(im, crown=None):
    w, h = im.size
    a = im.split()[3].load()
    rows = [sum(1 for x in range(w) if a[x, y] > 0) for y in range(h)]
    xs = [[x for x in range(w) if a[x, y] > 0] for y in range(h)]
    top = next(y for y in range(h) if rows[y])
    bottom = max(y for y in range(h) if rows[y])
    widest = max(rows)
    cut = bottom
    for y in range(top + (bottom - top) // 2, bottom + 1):
        if rows[y] < 0.35 * widest:
            cut = y
            break
    if crown is not None:
        cut = crown
    left = min(min(r) for r in xs[top:cut] if r)
    right = max(max(r) for r in xs[top:cut] if r) + 1
    return left, top, right, cut, bottom


os.makedirs(OUT, exist_ok=True)
meta = {}
for name in TREES:
    im = Image.open(os.path.join(SRC, name + ".png")).convert("RGBA")
    entry = {}
    for flip in (False, True):
        src = im.transpose(Image.FLIP_LEFT_RIGHT) if flip else im
        l, t, r, cut, bottom = canopy_box(src, CROWN.get(name))
        cw, ch = r - l, cut - t
        alpha = src.split()[3].crop((l, t, r, cut)).point(lambda v: 255 if v > 0 else 0)
        w2, h2 = max(1, round(cw * 1.05)), max(1, round(ch * 0.55))
        small = alpha.resize((w2, h2), Image.BILINEAR)
        sp = small.load()
        stamp = Image.new("RGBA", (w2, h2))
        px = stamp.load()
        for y in range(h2):
            for x in range(w2):
                if sp[x, y] / 255.0 > bay(x, y):
                    px[x, y] = (0, 0, 0, 255)
        stamp.save(os.path.join(OUT, name + ("_flip" if flip else "") + ".png"))
        # The draft: x = foot + canopy centre - w2 / 2 + 14, y = foot - h2 * 0.55 + 6, the
        # foot being the sprite's bottom (the trunk's base).
        mx = (l + r) / 2.0
        key = "flip" if flip else "plain"
        entry[key] = {"x": round(mx - w2 / 2 + 14), "y": round(bottom - h2 * 0.55 + 6),
                      "canopy": [l, t, r, cut]}
    meta[name] = entry
    print(name, entry["plain"])
json.dump(meta, open(os.path.join(OUT, "shade.json"), "w"), indent=1)
