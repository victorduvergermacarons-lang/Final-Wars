"""Cuts the Giant Hornet and the Hornet Nest (art-drafts, AN-07, 2026-12-08) into sheets.

Usage: python3 tools/once/make_hornet_sheets.py <dir holding art/ from origin/art-drafts>
(for example: git archive -o /tmp/an07.tar origin/art-drafts art/AN-07, then untar).

Frames are art/AN-07/AN-07-<n>_2026-12-08_<k>.png, 9 per action, no drawn shadow
(the hit flash uses the same sheets). Rows sw, se, nw, ne like the other Tidereach
creatures (make_tidereach_sheets.py):
- the hornet (32x32): AN-07-19 hover, 20 sting dive, 21 death are drawn heading
  left, so they are the sw row and se is them mirrored (the user's Animations page
  shows south-east mirrored too); 22, 23, 24 likewise give nw, and ne mirrored.
- the nest (48x64): one view, AN-07-30 idle sway, 31 struck (hornets pour out),
  32 burning apart (death), the same frames in all four rows.
"""
import os, sys
from PIL import Image, ImageOps

SRC = sys.argv[1]
OUT = os.path.join(os.path.dirname(__file__), "../../assets/creatures")


def frames(n):
    return [Image.open(os.path.join(SRC, "art", "AN-07", "AN-07-%d_2026-12-08_%d.png" % (n, k))).convert("RGBA")
            for k in range(1, 10)]


def sheet(rows, path):
    w, h = rows[0][0].size
    out = Image.new("RGBA", (w * len(rows[0]), h * len(rows)))
    for r, row in enumerate(rows):
        for i, f in enumerate(row):
            out.paste(f, (i * w, r * h))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    out.save(path)
    print(path, out.size)


for anim, (left_low, left_high) in {"idle": (19, 22), "sting": (20, 23), "death": (21, 24)}.items():
    sw, nw = frames(left_low), frames(left_high)
    mirror = lambda fs: [ImageOps.mirror(f) for f in fs]
    sheet([sw, mirror(sw), nw, mirror(nw)], os.path.join(OUT, "giant_hornet", "giant_hornet-%s.png" % anim))

for anim, n in {"idle": 30, "swarm": 31, "death": 32}.items():
    fs = frames(n)
    sheet([fs, fs, fs, fs], os.path.join(OUT, "hornet_nest", "hornet_nest-%s.png" % anim))
