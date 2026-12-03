#!/usr/bin/env python3
"""Writes content/prototype/zones/lighting_test.tres, the lighting and height test map
(prototype/lighting-height, 2026-11-30). Edit this script and run it again, or edit the
file in the map editor.

    python3 tools/once/make_lighting_test.py

Layout (30 x 30, grid x runs down-right on screen, y down-left; the camera looks from
the south, so larger x + y is nearer):
- ground (height 0): grass, a dirt path, trees, a fire lamp, two stone pillars;
- the terrace (height 3) in the middle, its edge a 3-level grey rock cliff (too high to
  climb: Jump is 2), reached by stairs (levels 2 and 1) on its east side; on it a courtyard
  with two walls 4 levels high (wooden planks, the back ones; open toward the camera), a
  free-standing stone archway on its east side, a torch on each wall, a Sunstone lamp;
- the plateau (height 6) in the north corner, reached from the terrace by stairs (5, 4);
  its other edges drop 3 levels to the terrace: a ledge you can only jump down.
"""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "content/prototype/zones/lighting_test.tres"
W = H = 30

GROUND, TERRACE, PLATEAU, WALL = 0, 3, 6, 4  # WALL: courtyard wall height above the terrace

h = [[GROUND] * W for _ in range(H)]
t = [["g"] * W for _ in range(H)]
props = [["."] * W for _ in range(H)]


def put(x, y, height=None, terrain=None):
    if height is not None:
        h[y][x] = height
    if terrain is not None:
        t[y][x] = terrain


# The terrace and its cliff edge.
for y in range(20):
    for x in range(20):
        put(x, y, TERRACE, "c")
        if x == 19 or y == 19:
            put(x, y, terrain="k")
# The plateau and its stairs down to the terrace.
for y in range(10):
    for x in range(10):
        put(x, y, PLATEAU, "r")
for y in (4, 5):
    put(10, y, PLATEAU - 1, "c")
    put(11, y, PLATEAU - 2, "c")
# Stairs from the ground up to the terrace (east side).
for y in (6, 7):
    put(20, y, TERRACE - 1, "c")
    put(21, y, TERRACE - 2, "c")
# The courtyard: two walls (the back ones, wooden planks) along x 12 and y 11, open toward
# the camera (the front walls were taken out at the user's request, 2026-11-30); the
# archway stands free at the courtyard's east side, at (17, 13).
GATE = (17, 13)
for y in range(11, 17):
    put(12, y, TERRACE + WALL, "o")
for x in range(13, 18):
    put(x, 11, TERRACE + WALL, "o")
# Paths.
for x in range(22, 30):
    put(x, 7, terrain="p")
for y in range(7, 26):
    put(25, y, terrain="p")
for x in range(17, 20):
    put(x, 13, terrain="p")
# Darker grass patches, a few flowers.
for (x, y) in [(27, 2), (28, 3), (22, 22), (23, 23), (2, 25), (3, 26), (14, 25)]:
    put(x, y, terrain="n")
for (x, y) in [(23, 3), (28, 13), (21, 26), (4, 22), (9, 27), (27, 18)]:
    props[y][x] = "f"
# Stone pillars (columns of stone wall blocks): two on the ground, one on the terrace.
for (x, y, base) in [(23, 10, GROUND), (23, 16, GROUND), (6, 14, TERRACE)]:
    put(x, y, base + 4, "s")

TERRAIN_LEGEND = {"g": "grass", "n": "dark_grass", "p": "path", "c": "cobble", "r": "rocky_ground",
                  "k": "grey_rock", "s": "stone_wall", "o": "wood_wall"}
PROP_LEGEND = {"f": "flowers"}

A = "res://assets/prototype/lighting/"
TEX = {"pine": A + "pine_tree.png", "apple": A + "apple_tree.png", "lamp": A + "sunstone_lamp.png",
       "fire_lamp": A + "standing_lamp.png", "torch": A + "wall_torch.png", "arch": A + "stone_arch.png"}
# feet: the art pixel standing on the tile's centre (measured on the pictures).
FEET = {"pine": (15, 55), "apple": (18.5, 48), "lamp": (6.5, 50), "fire_lamp": (9, 45), "torch": (5.5, 21),
        "arch": (20, 46)}
LIGHT_AT = {"lamp": (7, 4), "fire_lamp": (9, 4), "torch": (6, 4)}

sprites = []  # dicts: tex, tile, blocks, over, light, offset, lift


def sprite(kind, tile, **kw):
    sprites.append({"tex": kind, "tile": tile, **kw})


for (x, y, k) in [(26, 3, "pine"), (28, 9, "apple"), (27, 22, "pine"), (22, 24, "apple"), (5, 23, "pine"),
                  (11, 26, "apple"), (15, 22, "pine"), (28, 27, "pine"), (2, 28, "apple")]:
    sprite(k, (x, y), blocks=True)
sprite("arch", GATE, blocks=False, over=True)
sprite("lamp", (5, 5), blocks=True, light="sunstone")
sprite("lamp", (18, 7), blocks=True, light="sunstone")  # by the top of the stairs, clear of the courtyard
sprite("fire_lamp", (24, 12), blocks=True, light="fire_lamp")
# Torches on wall faces (offset half a tile toward the face, lifted below the top).
sprite("torch", (12, 14), blocks=False, light="torch", offset=(0.5, 0.0), lift=-1.6)  # the building: west wall
sprite("torch", (15, 11), blocks=False, light="torch", offset=(0.0, 0.5), lift=-1.6)  # the building: north wall
sprite("torch", (19, 11), blocks=False, light="torch", offset=(0.5, 0.0), lift=-1.0)  # on the cliff face
sprite("torch", (9, 2), blocks=False, light="torch", offset=(0.5, 0.0), lift=-0.6)    # plateau edge

HERO_SPAWNS = [(24, 7), (25, 6), (24, 8), (26, 7)]
GRAVEYARDS = [(27, 26)]


def v2i(p):
    return "Vector2i(%d, %d)" % p


def v2(p):
    return "Vector2(%s, %s)" % (repr(float(p[0])), repr(float(p[1])))


def rows(grid, fmt=str):
    return "PackedStringArray(%s)" % ", ".join('"%s"' % "".join(fmt(c) for c in r) for r in grid)


lines = ['[gd_resource type="Resource" script_class="ZoneDef" format=3]', "",
         '[ext_resource type="Script" path="res://data/defs/zone_def.gd" id="s_zone"]',
         '[ext_resource type="Resource" path="res://content/prototype/lighting/lighting_test.tres" id="lighting"]',
         '[ext_resource type="Script" path="res://data/defs/zone_sprite.gd" id="s_sprite"]']
tex_ids = {}
for i, (k, path) in enumerate(TEX.items()):
    tex_ids[k] = "tex_%d" % i
    lines.append('[ext_resource type="Texture2D" path="%s" id="%s"]' % (path, tex_ids[k]))
lines.append("")
for i, s in enumerate(sprites):
    lines += ['[sub_resource type="Resource" id="sprite_%d"]' % i, 'script = ExtResource("s_sprite")',
              'texture = ExtResource("%s")' % tex_ids[s["tex"]], "tile = " + v2i(s["tile"]),
              "feet = " + v2(FEET[s["tex"]])]
    if s.get("lift"):
        lines.append("lift = %r" % float(s["lift"]))
    if "offset" in s:
        lines.append("offset = " + v2(s["offset"]))
    lines.append("blocks = %s" % ("true" if s.get("blocks") else "false"))
    if s.get("over"):
        lines.append("over = true")
    if s.get("light"):
        lines.append('light = &"%s"' % s["light"])
        lines.append("light_at = " + v2(LIGHT_AT[s["tex"]]))
    lines.append("")
lines += ["[resource]", 'script = ExtResource("s_zone")', 'id = &"lighting_test"',
          'display_name = "Lighting Test (prototype)"',
          'ambience = &"ambience_town"',
          "height_rows = " + rows(h, lambda c: str(c)),
          "walk_rows = " + rows([["."] * W for _ in range(H)]),
          "graveyards = Array[Vector2i]([%s])" % ", ".join(v2i(p) for p in GRAVEYARDS),
          "hero_spawns = Array[Vector2i]([%s])" % ", ".join(v2i(p) for p in HERO_SPAWNS),
          "sprites = Array[ExtResource(\"s_sprite\")]([%s])" % ", ".join(
              'SubResource("sprite_%d")' % i for i in range(len(sprites))),
          'lighting = ExtResource("lighting")',
          'tileset = &"iso_basic"',
          "terrain_rows = " + rows(t),
          "terrain_legend = {\n%s\n}" % ",\n".join('"%s": "%s"' % kv for kv in TERRAIN_LEGEND.items()),
          "prop_rows = " + rows(props),
          "prop_legend = {\n%s\n}" % ",\n".join('"%s": "%s"' % kv for kv in PROP_LEGEND.items()),
          "sight_rows = " + rows([["."] * W for _ in range(H)]),
          ""]
OUT.parent.mkdir(parents=True, exist_ok=True)
OUT.write_text("\n".join(lines))
print("wrote", OUT.relative_to(ROOT), "-", len(sprites), "scenery pieces; now bake its rows:")
print("  godot --headless --path . -s res://tools/once/bake_zone_rows.gd -- res://content/prototype/zones/lighting_test.tres")
