"""Ground method B: features as overlay pieces placed on plain ground.

Draws rough overlay pieces by code (the same feature drawing as method A, on a small
2x2-tile patch, keeping only what the feature added) and lays four of them out on a
128x128 sheet, one per 64x64 quarter, as the start picture for a PixelLab edit.

usage: ground_b.py OUT_DIR
"""
import sys, random
from pathlib import Path
from PIL import Image
sys.path.insert(0, "/home/claude/scripts")
import ground_a as ga

def piece(biome, seed, tweak):
    ga.N = 2
    b = ga.BIOMES[biome]
    f = ga.Field(b["base"], b["ramp"], seed)
    plain = f.img.copy()
    tweak(f)
    out = Image.new("RGBA", f.img.size, (0, 0, 0, 0))
    po, pf, pp = out.load(), f.img.load(), plain.load()
    for y in range(f.H):
        for x in range(f.W):
            if pf[x, y] != pp[x, y] and (x, y) in f.plane or (pf[x, y] != pp[x, y] and y < f.oy + 8):
                po[x, y] = pf[x, y]
    bb = out.getbbox()
    return out.crop(bb) if bb else out

R_ROOT = [(46, 34, 24), (66, 50, 34), (92, 70, 46), (118, 92, 62), (142, 114, 78)]
R_CRUST = [(128, 112, 54), (164, 146, 70), (196, 176, 92), (220, 202, 120), (238, 226, 160)]
R_POOL = [(70, 90, 30), (96, 120, 36), (128, 150, 46), (164, 182, 70), (204, 214, 120)]
R_CRYS = [(40, 70, 92), (52, 110, 132), (70, 152, 170), (110, 196, 206), (160, 226, 230), (220, 250, 250)]
TWEAKS = {
    "tidereach_roots": lambda f, k: ga.roots(f, R_ROOT, count=1 + k % 2, length=(1.6, 2.4), wrap=False),
    "ashkara_sulfur": lambda f, k: ga.sulfur(f, R_CRUST, R_POOL, npts=10, prob=0.45, pools=k % 2),
    "underground_crystals": lambda f, k: ga.crystals(f, R_CRYS, chance=0.55 + 0.1 * k),
}

if __name__ == "__main__":
    out = Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
    for biome in ga.BIOMES:
        sheet = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
        n = 0; seed = 300
        while n < 4 and seed < 400:
            k = n; p = piece(biome, seed, lambda f: TWEAKS[biome](f, k)); seed += 1
            if p.width < 10 or p.height < 6:
                continue
            if p.width > 62 or p.height > 62:
                p = p.crop((0, 0, min(62, p.width), min(62, p.height)))
            qx, qy = (n % 2) * 64, (n // 2) * 64
            sheet.alpha_composite(p, (qx + (64 - p.width) // 2, qy + (64 - p.height) // 2))
            n += 1
        sheet.save(out / f"{biome}_base.png")
        bg = Image.new("RGBA", sheet.size, (43, 47, 58, 255)); bg.alpha_composite(sheet)
        bg.resize((512, 512), Image.NEAREST).save(out / f"{biome}_preview.png")
