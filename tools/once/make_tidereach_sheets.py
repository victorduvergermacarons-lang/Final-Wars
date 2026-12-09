"""Cuts the Tidereach creatures' animation frames (art-drafts, 2026-11-29) into sheets.

Usage: python3 tools/once/make_tidereach_sheets.py <dir holding art/ from origin/art-drafts>

PixelLab draws each action facing south-east and north-east, 9 frames each
(art/<CODE>/<CODE>+<action>@<facing>_2026-11-29_<n>.png). Sheets get the game's
rows sw, se, nw, ne: sw is se mirrored, nw is ne mirrored (the brief's rule).
The frames have no drawn shadow, so the hit flash uses the same sheets.
"""
import glob, os, re, sys
from PIL import Image, ImageOps

SRC = sys.argv[1]
OUT = os.path.join(os.path.dirname(__file__), "../../assets/creatures")

CREATURES = {
    "moon_jaguar": ("EN-05-1", {
        "idle": "idle-breathing", "run": "running-fast",
        "pounce": "pouncing-forward", "death": "collapsing"}),
    "swamp_alligator": ("TR-03-11", {
        "idle": "idle-lying", "run": "walking-forward", "crawl": "crawling-forward",
        "lunge": "lunging-forward", "death": "rolling-onto"}),
    "glowfen_spitter": ("AN-02-6", {
        "idle": "idle-swaying", "rise": "rising-up", "spit": "rearing-back"}),
    "healer_frog": ("TR-02-3", {
        "idle": "idle-throat", "run": "hopping-forward@"}),
    "ark_turtle": ("TR-03-5", {
        "idle": "idle-breathing", "run": "walking-slowly"}),
}


def frames(code, key, facing):
    pat = os.path.join(SRC, "art", code[:5], "%s+*@%s_*_*.png" % (code, facing))
    found = []
    for f in glob.glob(pat):
        name = os.path.basename(f)
        action = name.split("+", 1)[1]
        if not (action.startswith(key) if not key.endswith("@") else action.startswith(key[:-1] + "@")):
            continue
        m = re.search(r"_(\d+)\.png$", name)
        if m:
            found.append((int(m.group(1)), f))
    found.sort()
    return [Image.open(f).convert("RGBA") for _, f in found]


for name, (code, anims) in CREATURES.items():
    d = os.path.join(OUT, name)
    os.makedirs(d, exist_ok=True)
    for anim, key in anims.items():
        se = frames(code, key, "south-east")
        ne = frames(code, key, "north-east")
        assert se and len(se) == len(ne), (name, anim, len(se), len(ne))
        w, h = se[0].size
        sheet = Image.new("RGBA", (w * len(se), h * 4))
        rows = [[ImageOps.mirror(f) for f in se], se, [ImageOps.mirror(f) for f in ne], ne]
        for r, row in enumerate(rows):
            for i, f in enumerate(row):
                sheet.paste(f, (i * w, r * h))
        sheet.save(os.path.join(d, "%s-%s.png" % (name, anim)))
        print(name, anim, len(se), (w, h))
