"""Playtest 2026-12-08 (PT-7): Tidereach's water reads as water (run once; kept for the record).

Usage: python3 tools/once/tidereach_water_tiles.py
The black water art (TR-01-3, tiles 155-158) is dark ground with orange speckles and
sandbars, so black water and the fleet's channel looked like speckled mud. Until real
art comes they are recolours of the river's ripple frames (tiles 86-89), animated like
the river: black water a dark peat-stained teal, the channel a shade lighter and greener
(it is walkable). White water (195-198) is recoloured from grey stone to pale foam.
"""
import json, os
from PIL import Image

TS = os.path.join(os.path.dirname(__file__), "../../assets/tiles/iso_basic")
cat = json.load(open(os.path.join(TS, "tileset.json")))
ids = {t["id"] for t in cat["tiles"]}
assert max(ids) == 198, "already added?"
nid = [199]


def recolour(src, f):
    a = Image.open(os.path.join(TS, "tile_%03d.png" % src)).convert("RGBA")
    px = a.load()
    for y in range(a.height):
        for x in range(a.width):
            r, g, b, al = px[x, y]
            if al:
                l = (r + g + b) / 3
                px[x, y] = tuple(max(0, min(255, int(v))) for v in f(l)) + (al,)
    return a


def add(img, name, walk):
    i = nid[0]; nid[0] += 1
    img.save(os.path.join(TS, "tile_%03d.png" % i))
    cat["tiles"].append({"id": i, "name": name, "category": "water", "kind": "block",
                         "walkable": walk, "blocks_sight": False, "drop": 4})
    return i


black = lambda l: (12 + l * 0.16, 26 + l * 0.22, 28 + l * 0.22)
channel = lambda l: (26 + l * 0.2, 40 + l * 0.25, 34 + l * 0.2)
white = lambda l: (118 + l * 0.5, 168 + l * 0.38, 178 + l * 0.34)
bw = [add(recolour(s, black), "Black water (placeholder: recolour of tile %d)" % s, False) for s in (86, 87, 88, 89)]
ch = [add(recolour(s, channel), "Shallow channel (placeholder: recolour of tile %d)" % s, True) for s in (86, 87, 88, 89)]
for s, d in zip((86, 87, 88, 89), (195, 196, 197, 198)):
    recolour(s, white).save(os.path.join(TS, "tile_%03d.png" % d))
T = cat["terrains"]
T["black_water"] = {"tiles": bw, "animation": "black_ripple"}
T["channel"] = {"tiles": ch, "walkable": True, "animation": "channel_ripple"}
cat["animations"]["black_ripple"] = {"frames": bw, "fps": 5}
cat["animations"]["channel_ripple"] = {"frames": ch, "fps": 5}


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
