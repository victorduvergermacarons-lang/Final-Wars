"""Side-by-side sheets: the earth bench (left, its 200 x 138 art px canvas scaled up)
beside the game (right, the same window of the game's screen), per frame.
    python3 tools/earth_compare.py <shots dir> <game ability> <mastery> <frame,...> <out.png> [bench ability]
"""
import sys
from PIL import Image, ImageDraw

d, ab, m, frames, out = sys.argv[1:6]
bench = sys.argv[6] if len(sys.argv) > 6 else ("crush" if ab == "bench_crush" else ab)
rows = []
for f in frames.split(","):
    f = "%03d" % int(f)
    b = Image.open("%s/bench_%s_m%s_f%s.png" % (d, bench, m, f)).convert("RGB")
    g = Image.open("%s/earth_%s_m%s_f%s.png" % (d, ab, m, f)).convert("RGB")
    k = g.width // b.width
    b = b.resize((b.width * k, b.height * k), Image.NEAREST)
    row = Image.new("RGB", (b.width + g.width + 8, max(b.height, g.height) + 24), (28, 25, 21))
    row.paste(b, (0, 24))
    row.paste(g, (b.width + 8, 24))
    ImageDraw.Draw(row).text((6, 5), "%s, Earth Mastery %s, frame %s: bench (left), game (right)" % (ab, m, f),
                             fill=(236, 230, 220))
    rows.append(row)
sheet = Image.new("RGB", (rows[0].width, sum(r.height for r in rows)), (28, 25, 21))
y = 0
for r in rows:
    sheet.paste(r, (0, y))
    y += r.height
sheet.save(out)
