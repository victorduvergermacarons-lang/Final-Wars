"""Pairs Water bench frames with the game's (tests/visual/water_bench_shots.gd):
for each <name>_f<n>_bench.png beside <name>_f<n>_game.png, writes <name>_f<n>.png (bench
left, game right, x3), and one sheet per shot name with its frames in rows.
    python3 tools/bench/side_by_side.py <dir> [<out dir>]"""
import os, re, sys
from PIL import Image, ImageDraw

src = sys.argv[1]
out = sys.argv[2] if len(sys.argv) > 2 else src
os.makedirs(out, exist_ok=True)
K = 3
pairs = {}
for f in sorted(os.listdir(src)):
    m = re.match(r'(.+)_f(\d+)_bench\.png$', f)
    if m and os.path.exists(os.path.join(src, f'{m.group(1)}_f{m.group(2)}_game.png')):
        pairs.setdefault(m.group(1), []).append(int(m.group(2)))
for name, frames in pairs.items():
    frames.sort()
    rows = []
    for n in frames:
        b = Image.open(os.path.join(src, f'{name}_f{n}_bench.png')).convert('RGB')
        g = Image.open(os.path.join(src, f'{name}_f{n}_game.png')).convert('RGB').resize(b.size, Image.NEAREST)
        w, h = b.size
        im = Image.new('RGB', (w * 2 * K + 6, h * K + 14), (16, 19, 20))
        im.paste(b.resize((w * K, h * K), Image.NEAREST), (0, 14))
        im.paste(g.resize((w * K, h * K), Image.NEAREST), (w * K + 6, 14))
        d = ImageDraw.Draw(im)
        d.text((4, 1), f'{name}  frame {n}  ·  bench', fill=(200, 210, 220))
        d.text((w * K + 10, 1), 'game', fill=(200, 210, 220))
        rows.append(im)
    sheet = Image.new('RGB', (rows[0].width, sum(r.height for r in rows)), (0, 0, 0))
    y = 0
    for r in rows:
        sheet.paste(r, (0, y))
        y += r.height
    sheet.save(os.path.join(out, f'{name}.png'))
    print('sheet', name, len(rows))
