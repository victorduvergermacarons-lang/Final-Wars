"""Edge strip shapes for PixelLab (map-edge kit).

A strip is 4 tiles in a row along one map edge, one tile deep, drawn on a 128x128 canvas
in the game's 2:1 projection (32 px tiles, 8 px per level). Each tile edge has a whole-number
height (2..6); neighbours differ by at most one. The shape is shaded with top-left light and
coloured by material, as a guide for PixelLab to paint over. Also writes an owner mask
(which tile each pixel belongs to) for cutting the painted strip back into tiles.

usage: edges.py OUT_DIR   (writes <key>.png, <key>_owner.png, <key>_preview.png per strip)
"""
import sys, math, random, json
from pathlib import Path
from PIL import Image

RAMPS = {
    "rock":  [(46,39,36),(70,59,52),(96,83,72),(124,108,94),(152,136,117),(180,166,144)],
    "grass": [(38,62,30),(56,88,38),(78,116,46),(104,142,56),(134,170,70),(166,196,92)],
    "leaf":  [(28,50,30),(40,70,38),(56,94,46),(76,120,56),(100,146,66),(130,172,84)],
    "bark":  [(34,26,22),(50,38,30),(68,52,40),(88,68,52),(108,86,66),(128,104,80)],
    "ivy":   [(30,58,34),(44,80,42),(60,104,50),(82,128,60),(106,150,72),(136,176,92)],
    "water": [(70,110,140),(96,140,170),(126,170,196),(160,198,218),(196,224,236),(230,244,250)],
    "dark":  [(22,18,18),(30,25,24),(40,33,31),(52,44,40),(64,54,49),(76,64,58)],
}

def smooth(t):
    return t * t * (3 - 2 * t)

class Strip:
    def __init__(self, key, facing, bounds, kind, seed):
        assert len(bounds) == 5 and all(abs(a - b) <= 1 for a, b in zip(bounds, bounds[1:]))  # road ends may reach 0
        self.key, self.facing, self.bounds, self.kind = key, facing, bounds, kind
        self.rnd = random.Random(seed)
        r = self.rnd
        # boulder bulges on the face: (U, V, radius, height)
        self.bumps = [(r.uniform(0, 4), r.uniform(0.3, 0.8), r.uniform(0.16, 0.26), r.uniform(0.3, 0.55))
                      for _ in range(9)]
        # rounded crowns for bushes and canopies
        self.crowns = [(r.uniform(-0.1, 4.1), r.uniform(0.15, 0.75), r.uniform(0.28, 0.42)) for _ in range(16)]
        self.ivy = [(r.uniform(0, 4), r.uniform(0.04, 0.09), r.uniform(0.25, 0.75)) for _ in range(10)]
        self.notch = 2.0  # waterfall notch centre (U)

    def top(self, U):
        """Ridge-line height at U, passing exactly through the whole-number boundary heights."""
        i = min(3, max(0, int(U)))
        t = smooth(U - i)
        return self.bounds[i] * (1 - t) + self.bounds[i + 1] * t

    def plant_part(self, U):
        """For mixed strips: True where the strip has turned into plants."""
        return self.kind.startswith("mix_") and U > 2.0 + 0.25 * math.sin(U * 3.0)

    def height(self, U, V):
        """Height in levels at strip coordinate U (0..4 along the edge) and V (0 back .. 1 front)."""
        H = self.top(U)
        k = self.kind
        if k.startswith("mix_"):
            k = ("bush" if k == "mix_bush" else "canopy") if self.plant_part(U) else "rock"
        if k in ("bush", "canopy"):
            h = 0.0
            for cu, cv, r in self.crowns:
                d = ((U - cu) ** 2 + ((V - cv) * 1.3) ** 2) / (r * r)
                if d < 1:
                    h = max(h, H * (0.82 + 0.18 * math.sqrt(1 - d)) * min(1, (1 - V) * 3))
            if V < 0.2:
                h = max(h, H * 0.9)
            return min(h, H + 0.3)
        topdepth = 0.22 + 0.05 * math.sin(U * 2.1 + 0.7)
        if V < topdepth:
            h = H - 0.3 * V / topdepth
        else:
            t = (V - topdepth) / (1 - topdepth)
            h = (H - 0.3) * (1 - t ** 1.15)
        for cu, cv, r, a in self.bumps:
            d = ((U - cu) ** 2 + (V - cv) ** 2) / (r * r)
            if d < 1:
                h += a * math.sqrt(1 - d) * (1 - V * 0.4)
        if k == "waterfall" and abs(U - self.notch) < 0.35 and V < 0.5:
            h -= 0.9 * (1 - (abs(U - self.notch) / 0.35) ** 2)
        # the foot ends cleanly at the ground; separate scree props hide the join
        return max(0.0, min(H + 0.6, h))

    def material(self, U, V, h, nz, y_from_ground):
        k = self.kind
        if k.startswith("mix_"):
            k = ("bush" if k == "mix_bush" else "canopy") if self.plant_part(U) else "rock"
        if k == "bush":
            return "leaf"
        if k == "canopy":
            return "bark" if y_from_ground < 1.6 else "leaf"
        if k == "waterfall" and abs(U - self.notch) < 0.22 and V < 0.95:
            return "water"
        if k == "ivy":
            for cu, w, length in self.ivy:
                if abs(U - cu) < w and V < 0.25 + length:
                    return "ivy"
        if k == "carved" and 0.55 < V < 0.82 and y_from_ground < 2.2:
            return "dark"
        if nz > 0.80 and V < 0.4:
            return "grass"
        return "rock"

    def screen(self, U, V, h):
        X0, Y0 = (40, 84) if self.facing == "L" else (88, 84)
        if self.facing == "L":   # tiles along u, slope faces front-left (+v)
            u, v = U, V
        else:                    # tiles along v, slope faces front-right (+u)
            u, v = V, U
        return X0 + (u - v) * 16, Y0 + (u + v) * 8 - h * 8, Y0 + (u + v) * 8

    def render(self):
        N_U, N_V = 640, 160
        Hs = [[self.height(i / (N_U - 1) * 4, j / (N_V - 1)) for j in range(N_V)] for i in range(N_U)]
        img = Image.new("RGBA", (128, 128), (0, 0, 0, 0)); px = img.load()
        own = Image.new("L", (128, 128), 0); op = own.load()
        # light from the top-left of the screen, in (U, V) terms for each facing
        L = (-0.75, -0.15, 0.65) if self.facing == "L" else (-0.15, -0.4, 0.9)
        ln = math.sqrt(sum(c * c for c in L)); L = [c / ln for c in L]
        cells = []
        for i in range(N_U):
            for j in range(N_V):
                U, V = i / (N_U - 1) * 4, j / (N_V - 1)
                u, v = (U, V) if self.facing == "L" else (V, U)
                cells.append((u + v, i, j))
        cells.sort()
        for _, i, j in cells:
            h = Hs[i][j]
            if h <= 0.05:
                continue
            U, V = i / (N_U - 1) * 4, j / (N_V - 1)
            dU = (Hs[min(i + 1, N_U - 1)][j] - Hs[max(i - 1, 0)][j]) * (N_U - 1) / 8 * 0.5
            dV = (Hs[i][min(j + 1, N_V - 1)] - Hs[i][max(j - 1, 0)]) * (N_V - 1) / 2 * 0.5
            nx, ny, nz = -dU, -dV, 1.0
            nl = math.sqrt(nx * nx + ny * ny + nz * nz)
            s = (nx * L[0] + ny * L[1] + nz * L[2]) / nl
            k = max(0, min(5, int((s * 0.6 + 0.55) * 6)))
            x, yt, yg = self.screen(U, V, h)
            xi = int(round(x))
            if not 0 <= xi < 128:
                continue
            for y in range(int(round(yt)), int(round(yg)) + 1):
                if 0 <= y < 128:
                    lev = (yg - y) / 8
                    mat = self.material(U, V, h, nz / nl, lev)
                    c = k if y == int(round(yt)) else max(0, k - 1)
                    px[xi, y] = RAMPS[mat][c] + (255,)
                    op[xi, y] = 1 + min(3, int(U))
        return img, own

STRIPS = [
    # key, facing, boundary heights, kind
    ("carved_R",    "R", [3, 4, 4, 4, 3], "carved"),
    ("bush_R",      "R", [2, 3, 3, 2, 2], "bush"),
    ("canopy_R",    "R", [5, 5, 6, 5, 4], "canopy"),
    ("ivy_R",       "R", [4, 4, 5, 5, 4], "ivy"),
    ("fall_R",      "R", [4, 5, 5, 5, 4], "waterfall"),
    ("mixbush_L",   "L", [3, 4, 3, 3, 2], "mix_bush"),
    ("mixcanopy_R", "R", [4, 5, 5, 5, 5], "mix_canopy"),
    ("roadend_L",   "L", [4, 3, 2, 1, 0], "rock"),
    ("roadend_R",   "R", [0, 1, 2, 3, 4], "rock"),
]

if __name__ == "__main__":
    out = Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
    meta = {}
    for n, (key, facing, bounds, kind) in enumerate(STRIPS):
        img, own = Strip(key, facing, bounds, kind, 100 + n * 7).render()
        img.save(out / f"{key}.png"); own.save(out / f"{key}_owner.png")
        bg = Image.new("RGBA", img.size, (98, 140, 82, 255)); bg.alpha_composite(img)
        bg.resize((384, 384), Image.NEAREST).save(out / f"{key}_preview.png")
        meta[key] = {"facing": facing, "bounds": bounds, "kind": kind}
    (out / "strips.json").write_text(json.dumps(meta, indent=1))
