"""Tidereach look (2026-12-09): the approved draft's water and undergrowth in iso_basic
(run once; kept for the record).

Usage: python3 tools/once/tidereach_draft_tiles.py <draft tiles.png> <draft plants.png>
The two pictures are the "Tidereach look draft" (claude.ai Design artifact
LvcWy8kxxeLthJcRN8vNrq) assets /_blob/fca0ee39… (ground and water tiles, 700 x 304)
and /_blob/02a1cbb2… (undergrowth pieces, 451 x 60).

- Water: the draft draws its water flat (32 x 20, the surface 4 px under a ground
  block's top: iso_basic's "drop": 4), with small pale glints that blink. Each draft
  tile becomes 4 frames (glints on and off) and the frames of every variant make one
  loop, so each water tile cycles through the variants slowly, glinting.
  - black_water: the draft's black river water (its "water" row, the three dark ones)
  - channel: the same row's two olive shallows (walkable: the fleet's lane)
  - white_water: the draft's silty river (its "silt" row: three deep, two shallow);
    Amazon-style white water is the milky tan of silt
- Undergrowth: the draft's ferns, leafy plants, reeds, lily pads and bromeliad as
  props (halved and recoloured in the draft already), bottom 4 px under the block's
  centre like iso_basic's own props.
- Terrains: moss without the white "pale moss" (163), swamp_grass is the draft's lit
  moss (no lime grass, 167), swamp_moss is the draft's moss mix (was a flat lime top,
  151), marsh is the draft's mud and moss (the octopus-root tiles 152-154 aren't in
  the draft).
"""
import json, os, sys
from PIL import Image

TILES, PLANTS = sys.argv[1], sys.argv[2]
TS = os.path.join(os.path.dirname(__file__), "../../assets/tiles/iso_basic")
cat = json.load(open(os.path.join(TS, "tileset.json")))
ids = {t["id"] for t in cat["tiles"]}
assert max(ids) == 206, "already added?"
nid = [207]
sheet = Image.open(TILES).convert("RGBA")
plants = Image.open(PLANTS).convert("RGBA")


def hh(x, y, s):
    """The draft's hash (Math.imul based), 0..1."""
    def imul(a, b):
        return ((a & 0xFFFFFFFF) * (b & 0xFFFFFFFF)) & 0xFFFFFFFF
    h = (imul(x, 374761393) + imul(y, 668265263) + imul(s, 982451653)) & 0xFFFFFFFF
    h = imul(h ^ (h >> 13), 1274126177)
    h ^= h >> 16
    return h / 4294967296.0


def add(img, name, category, kind, walk, extra=None):
    i = nid[0]; nid[0] += 1
    img.save(os.path.join(TS, "tile_%03d.png" % i))
    t = {"id": i, "name": name, "category": category, "kind": kind, "walkable": walk, "blocks_sight": False}
    if extra:
        t.update(extra)
    cat["tiles"].append(t)
    return i


def water_cell(rect):
    x, y, w, h = rect
    cell = Image.new("RGBA", (32, 32))
    cell.alpha_composite(sheet.crop((x, y, x + w, y + h)), (0, 32 - h))
    return cell


def glint(cell, seed, colour, alpha):
    """Two 3 x 1 pale dashes on the surface (the draft's water glints)."""
    out = cell.copy()
    px = out.load()
    for k in range(2):
        a = hh(seed, k, 30 + k)
        gx = int(round(16 + (a - 0.5) * 18))
        gy = int(round(20 + (hh(seed, k, 40 + k) - 0.5) * 8))
        for dx in range(3):
            X = gx - 1 + dx
            if abs(X + 0.5 - 16) / 16 + abs(gy + 0.5 - 20) / 8 > 0.85 or px[X, gy][3] == 0:
                continue
            r, g, b, al = px[X, gy]
            px[X, gy] = (int(r + (colour[0] - r) * alpha), int(g + (colour[1] - g) * alpha),
                         int(b + (colour[2] - b) * alpha), al)
    return out


def water(rects, label, walk, colour, alpha):
    """Each variant: plain, glints A, plain, glints B (4 frames)."""
    frames = []
    for n, r in enumerate(rects):
        base = water_cell(r)
        for f, img in enumerate([base, glint(base, n * 7 + 1, colour, alpha), base, glint(base, n * 7 + 4, colour, alpha)]):
            frames.append(add(img, "%s %d, frame %d (Tidereach draft)" % (label, n + 1, f + 1), "water", "block", walk, {"drop": 4}))
    return frames


T = cat["terrains"]; A = cat["animations"]; P = cat["props"]
DARK = [[0, 76, 32, 20], [32, 76, 32, 20], [64, 76, 32, 20]]
SHALLOW = [[96, 76, 32, 20], [128, 76, 32, 20]]
SILT = [[0, 130, 32, 20], [32, 130, 32, 20], [64, 130, 32, 20], [96, 130, 32, 20], [128, 130, 32, 20]]
dull, silty = (150, 150, 110), (250, 214, 160)
bw = water(DARK, "Black water", False, dull, 0.35)
ch = water(SHALLOW, "Shallow channel", True, dull, 0.35)
ww = water(SILT[:3], "White (silty) water", False, silty, 0.45) + water(SILT[3:], "White (silty) shallows", False, silty, 0.45)
T["black_water"] = {"tiles": bw[::4], "animation": "black_ripple", "sparkle": False}
T["channel"] = {"tiles": ch[::4], "walkable": True, "animation": "channel_ripple", "sparkle": False}
T["white_water"] = {"tiles": ww[::4], "animation": "white_ripple", "sparkle": False}
A["black_ripple"] = {"frames": bw, "fps": 2.5}
A["channel_ripple"] = {"frames": ch, "fps": 2.5}
A["white_ripple"] = {"frames": ww, "fps": 2.5}

# Undergrowth: the draft's PL list (x, y, w, h) and its weights (ferns four times,
# the TR leafy plants twice, the world map's bromeliad once).
PL = {"fern1": [0, 0, 23, 19], "fern2": [25, 0, 22, 20], "leafy1": [49, 0, 24, 23], "reed": [75, 0, 25, 22],
      "leafy2": [102, 0, 21, 24], "lily1": [125, 0, 26, 20], "fern3": [199, 0, 25, 22], "brom": [226, 0, 26, 21],
      "lily2": [254, 0, 25, 16]}
NAMES = {"fern1": "Fern (TR-07-1)", "fern2": "Fern (TR-07-2)", "leafy1": "Leafy plant (TR-07-4)",
         "reed": "Reeds (TR-07-5)", "leafy2": "Leafy plant (TR-07-3)", "lily1": "Lily pads (TR-07-7)",
         "fern3": "Fern (world map plants 0)", "brom": "Bromeliad (world map plants 3)",
         "lily2": "Lily pad (world map plants 2)"}
pid = {}
for k, (x, y, w, h) in PL.items():
    cell = Image.new("RGBA", (32, 32))
    piece = plants.crop((x, y, x + w, y + h))
    if k.startswith("lily"):
        # Flat on the water: centred on the surface (4 px under the block's centre).
        cell.alpha_composite(piece, ((32 - w) // 2, 24 + 4 - h // 2 - 2))
    else:
        cell.alpha_composite(piece, ((32 - w) // 2, 28 - h))
    pid[k] = add(cell, NAMES[k] + " (Tidereach draft)", "prop", "prop", True)
P["undergrowth"] = {"tiles": [[pid["fern1"], 4], [pid["fern2"], 4], [pid["fern3"], 4], [pid["leafy1"], 2],
                              [pid["leafy2"], 2], [pid["brom"], 1]]}
P["bank_reeds"] = {"tiles": [pid["reed"]]}
P["lilies"] = {"tiles": [pid["lily1"], pid["lily2"]]}

T["moss"] = {"tiles": [164, 165, 166], "fill": "mud"}
T["swamp_grass"] = {"tiles": [168, 169, 170], "fill": "mud"}
T["swamp_moss"] = {"tiles": [164, 165, 166, [168, 0.5], [169, 0.5], [170, 0.5]], "fill": "mud"}
T["marsh"] = {"tiles": [148, 149, 150, [164, 0.7], [165, 0.7], [166, 0.7]], "fill": "mud"}


# Same writer as tools/once/tidereach_tiles.py (keeps the file's layout).
def dumps(d):
    out = ["{"]
    keys = list(d)
    for k in keys:
        v = d[k]
        end = "," if k != keys[-1] else ""
        if isinstance(v, list):
            if all(isinstance(x, int) for x in v):
                out.append(' "%s": %s%s' % (k, json.dumps(v), end)); continue
            out.append(' "%s": [' % k)
            out += ["  " + json.dumps(x) + ("," if j < len(v) - 1 else "") for j, x in enumerate(v)]
            out.append(" ]" + end)
        elif isinstance(v, dict):
            out.append(' "%s": {' % k)
            ks = list(v)
            out += ['  "%s": %s%s' % (a, json.dumps(v[a]), "," if a != ks[-1] else "") for a in ks]
            out.append(" }" + end)
        else:
            out.append(' "%s": %s%s' % (k, json.dumps(v), end))
    return "\n".join(out + ["}"]) + "\n"


open(os.path.join(TS, "tileset.json"), "w").write(dumps(cat))
print("added", 207, "to", nid[0] - 1)
