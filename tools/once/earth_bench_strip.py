"""Rebuilds the earth bench's hero strip (its embedded art was removed): the SE row
(row 1) of these assets/heroes/pl01 sheets stacked in this order, 48 x 48 frames,
9 per row, 432 x 432: idle, earth_punch, earth_root, earth_hold, bend_taunt,
bend_press, bend_leap, bend_slam, earth_stance_2 (the bench's AN table).
Sheets drawn facing SE only use that row too (row 1 is SE in every sheet).

    python3 tools/once/earth_bench_strip.py <out.png>
"""
import sys
from PIL import Image

NAMES = ["idle", "earth_punch", "earth_root", "earth_hold", "bend_taunt", "bend_press", "bend_leap", "bend_slam",
         "earth_stance_2"]
out = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
for r, n in enumerate(NAMES):
    sheet = Image.open("assets/heroes/pl01/%s.png" % n).convert("RGBA")
    row = sheet.crop((0, 48, min(432, sheet.width), 96))
    out.paste(row, (0, r * 48))
out.save(sys.argv[1] if len(sys.argv) > 1 else "earth_bench_strip.png")
