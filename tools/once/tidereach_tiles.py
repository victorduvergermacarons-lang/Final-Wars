"""Adds the Tidereach tiles to iso_basic (run once; kept for the record).

Usage: python3 tools/once/tidereach_tiles.py <dir holding art/ from origin/art-drafts>
Each source picture is 64x64: four 32x32 tiles (top-left, top-right, bottom-left,
bottom-right), already in iso_basic's format (top at y 8, 8 px a level).
Take 1 of every picture. White water is a recolour of tiles 86-89 (no art yet).
"""
import json, sys, os
from PIL import Image

SRC = sys.argv[1]
TS = os.path.join(os.path.dirname(__file__), "../../assets/tiles/iso_basic")
cat = json.load(open(os.path.join(TS, "tileset.json")))
ids = {t["id"] for t in cat["tiles"]}
assert max(ids) == 146, "already added?"
nid = [147]

def add(img, name, category, kind, walk, sight=False, extra=None):
    i = nid[0]; nid[0] += 1
    img.save(os.path.join(TS, "tile_%03d.png" % i))
    t = {"id": i, "name": name, "category": category, "kind": kind,
         "walkable": walk, "blocks_sight": sight}
    if extra: t.update(extra)
    cat["tiles"].append(t)
    return i

def quads(path):
    a = Image.open(os.path.join(SRC, path)).convert("RGBA")
    return [a.crop((x, y, x + 32, y + 32)) for y in (0, 32) for x in (0, 32)]

def sheet(path, names, category, kind, walk, extra=None):
    q = quads(path)
    return [add(q[i], n + " (%s)" % path.split("/")[-1].split("_")[0].replace(".png", ""), category, kind, walk, extra=extra)
            for i, n in enumerate(names) if n]

T = cat["terrains"]; P = cat["props"]
m = sheet("art/TR-01/TR-01-1_2026-11-29_1.png", ["Pale mud", "Mud 1", "Mud 2", "Mud 3"], "ground", "block", True)
T["pale_mud"] = {"tiles": [m[0]], "fill": "mud"}
T["mud"] = {"tiles": m[1:]}
g = sheet("art/TR-01/TR-01-2_2026-11-29_1.png", ["Swamp moss", "Marsh 1", "Marsh 2", "Marsh 3"], "ground", "block", True)
T["swamp_moss"] = {"tiles": [g[0]], "fill": "mud"}
T["marsh"] = {"tiles": g[1:], "fill": "mud"}
w = sheet("art/TR-01/TR-01-3_2026-11-29_1.png", ["Black water 1", "Black water 2", "Black water 3", "Black water 4"], "water", "block", False, {"drop": 4})
T["black_water"] = {"tiles": w}
T["channel"] = {"tiles": w, "walkable": True}  # the shallow lane boats sail down (2-01)
c = sheet("art/TR-01/TR-01-4_2026-11-29_1.png", ["Clay bank", "Clay bank, dark", "Boardwalk on stilts 1", "Boardwalk on stilts 2"], "ground", "block", True)
T["clay"] = {"tiles": c[:2], "fill": "mud"}
T["boardwalk"] = {"tiles": c[2:]}
s = sheet("art/TR-03/TR-03-2_2026-11-29_1.png", ["Moss, pale", "Moss 1", "Moss 2", "Moss 3"], "ground", "block", True)
T["moss"] = {"tiles": s[1:] + [[s[0], 0.2]], "fill": "mud"}
s = sheet("art/TR-03/TR-03-3_2026-11-29_1.png", ["Swamp grass, light", "Swamp grass 1", "Swamp grass 2", "Swamp grass 3"], "ground", "block", True)
T["swamp_grass"] = {"tiles": s[1:] + [[s[0], 0.3]], "fill": "mud"}
s = sheet("art/ZR-02/ZR-02-8_2026-11-29_1.png", ["Roots, pale", "Roots 1", "Roots 2", "Roots 3"], "ground", "block", True)
T["roots"] = {"tiles": s[1:] + [[s[0], 0.2]], "fill": "mud"}
s = sheet("approved/TR-09-1.png", ["Town stone", "Torn earth 1", "Torn earth 2", "Torn earth 3"], "ground", "block", True)
T["torn_earth"] = {"tiles": s[1:], "fill": "mud"}
t = sheet("art/TR-09/TR-09-2_2026-12-09_1.png", ["Lunhaven paving 1", "Lunhaven paving 2", "Lunhaven paving 3", "Lunhaven paving 4"], "rock", "block", True)
T["lunhaven_stone"] = {"tiles": t + [[s[0], 0.3]]}
p = sheet("art/TR-03/TR-03-4_2026-11-29_1.png", ["Reeds", "Cattails", "Swamp tuft", "Swamp shrub"], "prop", "prop", True)
P["reeds"] = {"tiles": p}
p = sheet("art/TR-01/TR-01-6_2026-11-29_1.png", ["Fern", "Hanging willow", "Lily pad", "Red swamp flower"], "prop", "prop", True)
P["ferns"] = {"tiles": [p[0], p[1], p[3]]}
P["lily_pads"] = {"tiles": [p[2]]}
q = quads("art/TR-01/TR-01-7_2026-11-29_1.png")
P["canoe"] = {"tiles": [add(q[0], "Canoe (TR-01-7)", "rock", "prop", False)]}
P["drift_log"] = {"tiles": [add(q[1], "Drift log (TR-01-7)", "rock", "prop", False)]}
P["lantern"] = {"tiles": [add(q[2], "Lantern post (TR-01-7)", "rock", "prop", False)]}
P["planks"] = {"tiles": [add(q[3], "Loose planks (TR-01-7)", "prop", "prop", True)]}
# White water: placeholder recolour of the river's ripple frames.
ww = []
for src in (86, 87, 88, 89):
    a = Image.open(os.path.join(TS, "tile_%03d.png" % src)).convert("RGBA")
    px = a.load()
    for y in range(32):
        for x in range(32):
            r, gg, b, al = px[x, y]
            if al:
                l = (r + gg + b) / 3
                px[x, y] = (int(150 + l * 0.42), int(170 + l * 0.33), int(185 + l * 0.27), al)
    ww.append(add(a, "White water (placeholder: recolour of tile %d)" % src, "water", "block", False, extra={"drop": 4}))
T["white_water"] = {"tiles": ww, "animation": "white_ripple"}
cat["animations"]["white_ripple"] = {"frames": ww, "fps": 8}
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
print("last id", nid[0] - 1)
