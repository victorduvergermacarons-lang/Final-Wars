# One-off (kept for the record): Act II's Tidereach, 12 maps (levels 20-36), their
# people and their links: Deepcut's south edge leads down the grey river into
# Black-water Run, then Lunhaven, the capital on stilts where the rivers meet, and on
# to the villages, the wilds and two dungeons. Uses make_act1_zones.py's Map and
# writer, then adds what that writer doesn't know (building and tree sprites,
# doors, the dungeon flags). Then bake the rows:
#   godot --headless --path . -s res://tools/once/bake_tidereach_rows.gd
# and lay the north borders' edge strips (tools/once/edge_strips.tscn).
# Edit the files directly now; running this again overwrites them.
# Usage: python3 tools/once/make_tidereach_zones.py <project>
import math, os, sys

root = sys.argv[1]
here = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(here, "make_act1_zones.py")).read()
src = src[:src.index("# --- Millbrook")]
exec(compile(src, "make_act1_zones.py", "exec"))
CONTEXT["dungeon"] = 4

PROPS = "res://assets/props/tidereach/%s.png"
# Opaque widths of the sprites (art px): footprints and tree centring come from them.
WIDTH = {"TR-08-1": 85, "TR-08-2": 95, "TR-08-3": 230, "TR-08-4": 237, "TR-08-5": 75, "TR-08-6": 97,
         "TR-08-9": 31, "TR-08-10": 61, "TR-08-11": 36, "TR-08-13": 67, "TR-08-16": 90, "TR-08-7": 124, "TR-08-12": 96, "TR-08-14": 104,
         "TR-08-17": 90,
         "TR-07-5": 50, "TR-07-6": 54, "TR-07-12": 40, "TR-03-6": 60, "TR-03-7": 54, "TR-03-8": 43,
         "TR-03-10": 56, "ZR-02-9": 58, "ZR-02-10": 58, "TR-04-1": 86, "TR-04-2": 86, "TR-04-3": 92,
         "TR-04-4": 82, "TR-04-5": 168, "TR-04-6": 137, "TR-04-7": 160, "TR-04-8": 156, "TR-04-12": 30,
         "TR-04-15": 24, "TR-04-21": 26, "JT-05-3": 108, "JT-13-1": 240}
JUNGLE = ["ZR-02-9", "ZR-02-10", "TR-03-7", "TR-03-8", "TR-03-10", "TR-03-6"]
GLOW = ["TR-04-1", "TR-04-2", "TR-04-3", "TR-04-4"]
CANOPY = ["TR-04-5", "TR-04-6", "TR-04-7", "TR-04-8"]
# Playtest 2026-12-08 (PT-41): the Tidereach draft's big jungle trees (PixelLab JT-05-3 and
# JT-13-1, from the art-drafts branch), set in clumps of three like the draft's.
BIG = ["JT-13-1", "JT-05-3"]
# Zone -> clumps (about one per 350 tiles, the draft's density) and the ground they grow on.
CLUMPS = {
    "blackwater_run": (10, ["marsh", "swamp_grass", "roots"]),
    "river_lowlands": (14, ["swamp_grass", "moss", "roots"]),
    "canopy_walk": (10, ["roots", "moss"]),
    "moonwave_estuary": (8, ["swamp_grass"]),
    "moonwater_lagoon": (11, ["swamp_moss", "swamp_grass"]),
    "glowfen_ponds": (10, ["swamp_moss", "swamp_grass"]),
}


def clumps(m, n, on, salt=401):
    """Clumps of three big trees, their centres 8+ tiles apart (as in the draft)."""
    centres = []
    for i in range(600):
        if len(centres) >= n:
            break
        x = 3 + h32(i, salt, 1) % (m.w - 6)
        y = 3 + h32(i, salt, 2) % (m.d - 6)
        if m.T[y][x] not in on or any(abs(x - a) + abs(y - b) < 8 for a, b in centres):
            continue
        placed = 0
        for dx, dy in [(0, 0), (2, 1), (-1, 2)]:
            tx, ty = x + dx, y + dy
            if m.inside(tx, ty) and m.T[ty][tx] in on and m.P[ty][tx] is None:
                placed += m.tree(BIG[h32(tx, ty, salt + 3) % 2], tx, ty, h32(tx, ty, salt + 4) % 2 == 1)
        if placed:
            centres.append((x, y))


class TMap(Map):
    def __init__(self, *a, **k):
        super().__init__(*a, **k)
        self.region = "tidereach"
        self.respawn_zone = ""
        self.sprites = []  # (code, x, y, size, flip, tall, label, kind, offset)
        self.exits = []    # (tile, to_zone, to_tile)
        self.flags = []
        self.open_sprites = set()  # (code, x, y) of sprites you can walk into

    def sprite(self, code, x, y, size=None, flip=False, tall=True, label="", kind=11):
        if size is None:
            n = max(1, round(WIDTH[code] / 32.0))
            size = (n, n)
        for yy in range(y, y + size[1]):
            for xx in range(x, x + size[0]):
                self.P[yy][xx] = None
        self.sprites.append((code, x, y, size, flip, tall, label, kind, 0))

    def tree(self, code, x, y, flip=False):
        """A tree on one tile, its sprite centred on it."""
        if not self.inside(x, y) or self.T[y][x] in WATERS or self.blocked(x, y):
            return False
        self.P[y][x] = None
        off = -(WIDTH[code] - 32) / 2.0
        self.sprites.append((code, x, y, (1, 1), flip, True, "", 11, off))
        return True

    def blocked(self, x, y):
        for c, sx, sy, size, *_ in self.sprites:
            if sx <= x < sx + size[0] and sy <= y < sy + size[1]:
                return True
        return False

    def stroke(self, pts, r, t, h=None, prop=False):
        """A line through `pts`, `r` tiles round (rivers, paths)."""
        for (ax, ay), (bx, by) in zip(pts, pts[1:]):
            n = max(abs(bx - ax), abs(by - ay)) * 2 + 1
            for i in range(n + 1):
                cx, cy = ax + (bx - ax) * i / n, ay + (by - ay) * i / n
                for y in range(int(cy - r - 1), int(cy + r + 2)):
                    for x in range(int(cx - r - 1), int(cx + r + 2)):
                        if (x - cx) ** 2 + (y - cy) ** 2 <= r * r + 0.25:
                            self.put(x, y, t, h, prop)

    def blob(self, cx, cy, rx, ry, t, h=None, salt=0, prop=False):
        for y in range(cy - ry - 2, cy + ry + 3):
            for x in range(cx - rx - 2, cx + rx + 3):
                d = ((x - cx) / (rx + 0.5)) ** 2 + ((y - cy) / (ry + 0.5)) ** 2
                if d + (noise(x, y, 3, salt) - 0.5) * 0.5 <= 1.0:
                    self.put(x, y, t, h, prop)

    def forest(self, codes, chance, on, salt, area=None, keep=()):
        x0, y0, x1, y1 = area or (1, 1, self.w - 2, self.d - 2)
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if self.T[y][x] in on and self.P[y][x] is None and (x, y) not in keep \
                        and h32(x, y, salt) % 1000 < chance * 1000:
                    self.tree(codes[h32(x, y, salt + 1) % len(codes)], x, y, h32(x, y, salt + 2) % 2 == 1)

    def gate(self, side, a, b, t="mud"):
        """Opens the border on `side` from a to b (inclusive) and a path in from it."""
        for i in range(a, b + 1):
            if side == UP:
                self.rect(i, 0, i, 2, t, 0, prop=None)
            elif side == DOWN:
                self.rect(i, self.d - 3, i, self.d - 1, t, 0, prop=None)
            elif side == LEFT:
                self.rect(0, i, 2, i, t, 0, prop=None)
            else:
                self.rect(self.w - 3, i, self.w - 1, i, t, 0, prop=None)


WATERS = {"water", "black_water", "white_water", "grey_water", "deep_water", "light_water"}


def finish(m):
    """Writes the zone, then adds sprites, doors and dungeon flags."""
    # Nothing gameplay stands on a tree.
    keep = [(x, y) for _, x, y, _ in m.npcs] + [(x, y) for _, x, y in m.landmarks] + m.graveyards + m.spawns + [(t[0], t[1]) for t, _, _ in m.exits]
    for _, x, y, patrol, _ in m.enemies:
        keep += [(x, y)] + patrol
    m.sprites = [s for s in m.sprites if not any(s[1] <= k[0] < s[1] + s[3][0] and s[2] <= k[1] < s[2] + s[3][1]
                                                  for k in keep)]
    write(m)
    path = os.path.join(root, "content/zones/%s.tres" % m.id)
    text = open(path).read()
    head, rest = text.split("\n\n", 1)
    ext, subs = [], []
    codes = sorted({s[0] for s in m.sprites})
    if m.exits:
        ext.append('[ext_resource type="Script" path="res://data/defs/zone_exit.gd" id="s_exit"]')
    for c in codes:
        ext.append('[ext_resource type="Texture2D" path="%s" id="art_%s"]' % (PROPS % c, c))
    sids = []
    for i, (c, x, y, size, flip, tall, label, kind, off) in enumerate(m.sprites):
        s = ['[sub_resource type="Resource" id="sprite_%d"]' % i, 'script = ExtResource("s_decor")', "kind = %d" % kind,
             "tile = %s" % v2((x, y))]
        if label:
            s.append('label = "%s"' % label)
        s.append('art = ExtResource("art_%s")' % c)
        if size != (1, 1):
            s.append("size = %s" % v2(size))
        if flip:
            s.append("flip = true")
        if off:
            s.append("art_offset = Vector2(%g, 0)" % off)
        if tall:
            s.append("tall = true")
        if (c, x, y) in m.open_sprites:
            s.append("solid = false")
        subs.append("\n".join(s))
        sids.append('SubResource("sprite_%d")' % i)
    for i, (tile, to, to_tile) in enumerate(m.exits):
        subs.append('[sub_resource type="Resource" id="exit_%d"]\nscript = ExtResource("s_exit")\ntile = %s\nto_zone = &"%s"\nto_tile = %s'
                    % (i, v2(tile), to, v2(to_tile)))
    first = rest.index("[sub_resource") if "[sub_resource" in rest else rest.index("[resource]")
    rest = rest[:first] + "\n\n".join(subs) + ("\n\n" if subs else "") + rest[first:]
    text = head + "\n\n" + ("\n".join(ext) + "\n" if ext else "") + rest
    if sids:
        text = text.replace('decor = Array[ExtResource("s_decor")]([', 'decor = Array[ExtResource("s_decor")]([' + ", ".join(sids) + (", " if m.decor else ""), 1)
    extra = []
    if m.exits:
        extra.append('exits = Array[ExtResource("s_exit")]([%s])' % ", ".join('SubResource("exit_%d")' % i for i in range(len(m.exits))))
    extra += m.flags
    text = text.rstrip("\n") + "\n" + "\n".join(extra) + ("\n" if extra else "")
    open(path, "w").write(text)


def wild(m, ground="moss", border="bush"):
    m.T = [[ground] * m.w for _ in range(m.d)]
    m.patches("swamp_grass", [ground], 6, 0.58, len(m.id))
    m.patches("mud", [ground, "swamp_grass"], 5, 0.7, len(m.id) + 3)


def ring(m, gates, t="bush", h=1):
    skip = []
    for side, a, b in gates:
        for i in range(a, b + 1):
            skip.append({UP: (i, 0), DOWN: (i, m.d - 1), LEFT: (0, i), RIGHT: (m.w - 1, i)}[side])
    m.border(t, h, skip)
    for side, a, b in gates:
        m.gate(side, a, b)


# --- Black-water Run (72 x 48) ----------------------------------------------------------
# The grey river comes down out of Deepcut's canyon and turns black in the swamp. A
# towpath runs beside it; the Guild fleet (2-01) sails down the shallows to the south gate.

def blackwater_run():
    m = TMap("blackwater_run", "Black-water Run", 72, 48)
    wild(m, "marsh")
    # Playtest 2026-12-08 (PT-W): the ways out follow the world map: Deepcut (Bedrun) to the
    # south-east, Canopy Walk to the north-west, Lunhaven to the south-west.
    ring(m, [(RIGHT, 8, 11), (LEFT, 20, 23), (DOWN, 40, 43)])
    river = [(24, 0), (26, 8), (36, 16), (44, 22), (42, 30), (35, 37), (33, 47)]
    m.stroke(river, 3.2, "black_water", 0, prop=None)
    m.stroke(river[:2], 3.2, "grey_water", 0, prop=None)
    # The shallow lane the fleet sails down (walkable black water: a channel).
    m.stroke(river, 0.6, "channel", 0, prop=None)
    tow = [(33, 1), (33, 7), (41, 14), (49, 21), (48, 30), (41, 38), (41, 47)]
    m.stroke(tow, 1.0, "clay", 0, prop=None)
    m.stroke([(71, 9), (55, 9), (41, 14)], 1.0, "clay", 0, prop=None)  # up from Deepcut's canyon
    m.stroke([(0, 21), (20, 21), (22, 13)], 1.0, "clay", 0, prop=None)  # over to the Canopy Walk
    m.blob(14, 12, 7, 5, "black_water", 0, 3, prop=None)
    for a, b in [((22, 12), (42, 12)), ((26, 33), (48, 33))]:  # bridges over the river (the fleet sails under)
        m.stroke([a, b], 0.6, "boardwalk", 0, prop=None)
    m.blob(58, 38, 6, 4, "black_water", 0, 4, prop=None)
    m.rect(55, 6, 66, 14, "swamp_grass", 1)
    m.rect(5, 30, 18, 40, "roots", 1)
    m.scatter("reeds", 0.14, ["marsh", "swamp_grass"], 11)
    m.scatter("lily_pads", 0.08, ["black_water"], 12)
    m.forest(JUNGLE, 0.07, ["marsh", "swamp_grass", "roots"], 21)
    m.sprite("TR-08-11", 42, 26, tall=False, label="Tow Landing")
    m.spawns += [(32, 2), (33, 2), (34, 3), (35, 3)]
    m.graveyards.append((52, 20))
    m.landmarks.append(("Black-water Run", 40, 10))
    m.npc("guild_fleet", 24, 2, DOWN)
    m.npc("fleet_pilot_jory", 30, 4, DOWN)
    for (x, y), lv in [((20, 8), 20), ((24, 16), 20), ((52, 12), 21), ((58, 26), 21), ((26, 30), 21),
                       ((48, 40), 22), ((22, 40), 22), ((64, 44), 22)]:
        m.enemy("swamp_alligator", x, y, level=lv)
    for (x, y), lv in [((12, 22), 21), ((16, 24), 21), ((62, 18), 22), ((10, 38), 22)]:
        m.enemy("mire_slime", x, y, level=lv)
    m.edge(RIGHT, "deepcut", 20)
    m.edge(LEFT, "canopy_walk", 4)
    m.edge(DOWN, "lunhaven", -10)
    return m


# --- Lunhaven (64 x 64): the capital, where the rivers meet ------------------------------

def lunhaven():
    m = TMap("lunhaven", "Lunhaven", 64, 64)
    m.context = "town"
    m.T = [[("black_water" if (x + y) % 1 == 0 else "x") for x in range(m.w)] for y in range(m.d)]
    # Three rivers meet in the middle: from the north (Black-water Run), the east, the south.
    m.rect(0, 0, 63, 63, "white_water", 0, prop=None)
    m.patches("black_water", ["white_water"], 9, 0.62, 5)
    # Islands of clay and moss on stilts' feet; boardwalks join them.
    isles = [(12, 12, 9, 8), (48, 12, 9, 8), (12, 46, 9, 9), (48, 46, 9, 9), (31, 31, 10, 9)]
    for cx, cy, rx, ry in isles:
        m.blob(cx, cy, rx, ry, "moss", 1, cx + cy)
        m.blob(cx, cy, rx - 3, ry - 3, "lunhaven_stone", 1, cx * cy)
    for a, b in [((31, 0), (31, 31)), ((12, 12), (48, 12)), ((12, 12), (12, 46)), ((48, 12), (48, 46)),
                 ((12, 46), (48, 46)), ((31, 31), (63, 31)), ((31, 31), (31, 63)), ((0, 29), (31, 29))]:
        m.stroke([a, b], 1.0, "boardwalk", 1, prop=None)
    ring(m, [(UP, 30, 33), (DOWN, 30, 33), (LEFT, 28, 31), (RIGHT, 30, 33)], t="black_water", h=0)
    for side, a, b in [(UP, 30, 33), (DOWN, 30, 33), (LEFT, 28, 31), (RIGHT, 30, 33)]:
        m.gate(side, a, b, "boardwalk")
    # The Council of Tides' round hall on the centre isle, the long house, stilt houses.
    m.sprite("TR-08-4", 28, 26, (7, 7), label="Council of Tides")
    # Playtest 2026-12-08 (PT-31): the hall stands in its pool on stilts; its steps (front
    # left) climb to the porch and in at the door. Only those tiles can be walked; the
    # rest of the footprint is the pool under the hall.
    m.open_sprites.add(("TR-08-4", 28, 26))
    for y in range(26, 33):
        for x in range(28, 35):
            m.put(x, y, "black_water", 0, None)
    for (x, y), h in [((30, 32), 1), ((30, 31), 2), ((30, 30), 3), ((31, 30), 3), ((31, 29), 3), ((32, 29), 3)]:
        m.put(x, y, "boardwalk", h, None)
    m.sprite("TR-08-6", 7, 6, label="Guild Station")
    for code, x, y in [("TR-08-17", 22, 52), ("TR-08-14", 54, 54), ("TR-08-1", 46, 7), ("TR-08-2", 51, 9), ("TR-08-6", 8, 42), ("TR-08-1", 14, 49),
                       ("TR-08-2", 45, 43), ("TR-08-6", 51, 48), ("TR-08-5", 16, 15), ("TR-08-13", 44, 15)]:
        m.sprite(code, x, y)
    m.sprite("TR-08-9", 37, 33, label="Sunstone Pump")
    m.sprite("TR-08-9", 18, 10)
    m.sprite("TR-08-11", 15, 8, tall=False)
    m.sprite("TR-08-11", 50, 15, tall=False, flip=True)
    m.sprite("TR-08-10", 34, 20, (2, 2), tall=False, label="Guild Steamboat")
    m.P[20][34] = None
    m.forest(["ZR-02-9", "TR-03-7"], 0.06, ["moss"], 31)
    m.scatter("lantern", 0.04, ["boardwalk"], 32)
    m.scatter("lily_pads", 0.05, ["white_water"], 33)
    m.spawns += [(31, 4), (32, 4), (31, 5), (32, 5)]
    m.graveyards.append((14, 54))
    m.landmarks += [("Lunhaven", 31, 22)]
    m.npc("guild_factor_pell", 12, 13, DOWN)
    m.npc("sela", 26, 30, RIGHT)
    m.npc("councillor_oru", 34, 36, UP)
    m.npc("elder_naia", 28, 36, UP)
    m.npc("lunhaven_trader", 47, 13, DOWN)
    m.npc("tide_board", 33, 24, DOWN)
    m.edge(UP, "blackwater_run", 10)
    m.edge(RIGHT, "cleared_lands", 0)
    m.edge(LEFT, "weaverfall", -6)
    m.edge(DOWN, "river_lowlands", 0)
    return m


# --- River Lowlands (80 x 64) -----------------------------------------------------------

def river_lowlands():
    m = TMap("river_lowlands", "River Lowlands", 80, 64)
    wild(m, "swamp_grass")
    ring(m, [(UP, 30, 33), (LEFT, 30, 33), (DOWN, 40, 43)])
    m.stroke([(0, 44), (20, 38), (38, 28), (55, 18), (79, 12)], 2.5, "white_water", 0, prop=None)
    m.stroke([(38, 28), (40, 45), (28, 63)], 2.0, "black_water", 0, prop=None)
    m.stroke([(1, 31), (24, 31), (36, 25), (54, 19), (77, 21)], 1.0, "clay", 1, prop=None)
    m.stroke([(31, 0), (30, 28)], 1.0, "clay", 1, prop=None)  # down from Lunhaven
    m.rect(36, 24, 41, 30, "boardwalk", 1, prop=None)  # the pump line's bridge
    m.stroke([(42, 30), (44, 46), (42, 62)], 1.0, "clay", 1, prop=None)
    m.blob(15, 50, 8, 6, "black_water", 0, 7, prop=None)
    for a, b in [((14, 25), (14, 39)), ((33, 50), (49, 50))]:  # bridges
        m.stroke([a, b], 0.6, "boardwalk", 1, prop=None)
    m.blob(62, 46, 9, 7, "mud", 0, 8)
    m.blob(18, 12, 9, 6, "roots", 1, 9)
    m.scatter("reeds", 0.12, ["swamp_grass", "mud"], 41)
    m.scatter("ferns", 0.06, ["moss", "roots"], 42)
    m.sprite("TR-08-16", 76, 18, (3, 3), label="The Drowned Dig")  # PT-W: the dig's mouth, south-east
    m.exits.append(((77, 21), "drowned_dig", (4, 22)))
    m.forest(JUNGLE, 0.08, ["swamp_grass", "moss", "roots"], 43)
    for x, y in [(30, 27), (50, 20), (66, 19)]:
        m.sprite("TR-08-9", x, y)
    m.landmarks.append(("The Pump Line", 46, 18))
    m.graveyards.append((8, 30))
    m.spawns += [(2, 31), (3, 32)]
    for (x, y), lv in [((22, 40), 22), ((26, 44), 22), ((58, 30), 23), ((64, 34), 23), ((70, 44), 24),
                       ((54, 52), 24), ((20, 22), 23)]:
        m.enemy("mire_slime", x, y, level=lv)
    for (x, y), lv in [((4, 50), 22), ((20, 56), 23), ((60, 10), 24), ((72, 8), 24), ((28, 48), 24)]:
        m.enemy("swamp_alligator", x, y, level=lv)
    for (x, y), lv in [((50, 40), 24), ((66, 56), 25)]:
        m.enemy("giant_hornet", x, y, level=lv)
    m.edge(UP, "lunhaven", 0)
    m.edge(LEFT, "moonwater_lagoon", 0)
    m.edge(DOWN, "glowfen_ponds", -14)
    return m


# --- Weaverfall (48 x 48): canopy village by a waterfall ------------------------------

def weaverfall():
    m = TMap("weaverfall", "Weaverfall", 48, 48)
    m.context = "town"
    wild(m, "moss")
    ring(m, [(UP, 40, 43), (RIGHT, 22, 25), (DOWN, 22, 25)])
    # The fall: a cliff along the north (height 4) with white water pouring down it.
    m.rect(1, 1, 46, 8, "roots", 4)
    m.rect(20, 1, 25, 9, "white_water", 0, prop=None)
    m.blob(23, 13, 6, 4, "white_water", 0, 5, prop=None)
    m.sprite("TR-08-12", 21, 6, (3, 3), tall=False, label="The Weaver's Fall")
    m.stroke([(23, 16), (23, 30), (30, 40), (30, 46)], 1.5, "white_water", 0, prop=None)
    m.rect(19, 22, 27, 25, "boardwalk", 1, prop=None)
    m.stroke([(4, 23), (19, 23)], 1.0, "clay", 1, prop=None)
    m.rect(40, 0, 43, 9, "clay", 1, prop=None)  # the cliff path up to the Canopy Walk
    m.stroke([(41, 9), (40, 18), (36, 26)], 1.0, "clay", 1, prop=None)
    m.stroke([(36, 26), (47, 23)], 1.0, "clay", 1, prop=None)  # east to Lunhaven
    m.sprite("TR-08-16", 1, 22, (3, 3), label="The Moon Tide")
    m.exits.append(((4, 23), "moon_tide", (3, 20)))
    m.stroke([(27, 23), (36, 26), (24, 32), (23, 46)], 1.0, "clay", 1, prop=None)
    for code, x, y in [("TR-08-5", 6, 14), ("TR-08-13", 11, 27), ("TR-08-5", 34, 14), ("TR-08-13", 38, 29),
                       ("TR-08-1", 4, 33)]:
        m.sprite(code, x, y)
    pumps = [(16, 17), (31, 20), (17, 36)]
    for x, y in pumps:
        m.sprite("TR-08-9", x, y)
    m.forest(JUNGLE, 0.05, ["moss", "swamp_grass"], 51, (1, 10, 46, 46))
    for code, x, y in [("TR-04-6", 4, 20), ("TR-04-7", 40, 40)]:
        m.tree(code, x, y)
    m.scatter("ferns", 0.08, ["moss"], 52)
    m.graveyards.append((8, 41))
    m.spawns += [(8, 23), (8, 24)]
    m.landmarks.append(("Weaverfall", 12, 23))
    m.npc("headwoman_ilo", 17, 22, RIGHT)
    m.npc("bender_tamo", 26, 26, LEFT)
    for i, (x, y) in enumerate(pumps):
        m.npc("weaverfall_pump_%d" % (i + 1), x + 1, y)
    m.edge(UP, "canopy_walk", -10)
    m.edge(RIGHT, "lunhaven", 6)
    m.edge(DOWN, "moonwave_estuary", 28)
    return m


# --- Canopy Walk (64 x 56) ------------------------------------------------------------

def canopy_walk():
    m = TMap("canopy_walk", "Canopy Walk", 64, 56)
    wild(m, "roots")
    m.T = [[("roots" if noise(x, y, 7, 3) > 0.45 else "moss") for x in range(m.w)] for y in range(m.d)]
    ring(m, [(DOWN, 30, 33), (RIGHT, 24, 27)])
    # Boardwalks on stilts over the black mire, between the giant trees.
    m.blob(32, 30, 24, 20, "black_water", 0, 61, prop=None)
    for a, b in [((31, 38), (31, 55)), ((50, 26), (63, 26)), ((31, 20), (12, 28)), ((31, 20), (50, 26)), ((12, 28), (20, 46)),
                 ((50, 26), (44, 46)), ((20, 46), (44, 46)), ((31, 20), (31, 38))]:
        m.stroke([a, b], 0.8, "boardwalk", 1, prop=None)
    for cx, cy in [(12, 28), (50, 26), (31, 38), (20, 46), (44, 46)]:
        m.blob(cx, cy, 4, 3, "moss", 1, cx + 7)
    m.forest(CANOPY, 0.05, ["roots", "moss"], 62)
    m.forest(JUNGLE, 0.06, ["roots", "moss"], 63)
    m.scatter("lily_pads", 0.07, ["black_water"], 64)
    m.sprite("TR-07-12", 31, 37, tall=False, label="Hornet Hollow")
    m.graveyards.append((35, 52))
    m.spawns += [(31, 53), (32, 53)]
    for (x, y) in [(12, 28), (50, 26), (44, 47)]:
        m.enemy("hornet_nest", x, y, level=28)
    for (x, y), lv in [((20, 46), 27), ((31, 38), 28), ((14, 31), 27), ((52, 29), 28), ((40, 46), 29)]:
        m.enemy("moon_jaguar", x, y, level=lv)
    for (x, y), lv in [((24, 22), 26), ((38, 22), 26), ((16, 37), 27), ((46, 38), 27)]:
        m.enemy("jaguar_warrior", x, y, level=lv)
    for (x, y), lv in [((28, 46), 27), ((36, 46), 27)]:
        m.enemy("jaguar_moonseer", x, y, level=lv)
    m.landmarks.append(("Canopy Walk", 31, 21))
    m.edge(DOWN, "weaverfall", 10)
    m.edge(RIGHT, "blackwater_run", -4)
    return m


# --- Moonwave Estuary (72 x 56) -------------------------------------------------------

def moonwave_estuary():
    m = TMap("moonwave_estuary", "Moonwave Estuary", 72, 56)
    wild(m, "clay")
    ring(m, [(UP, 50, 53), (DOWN, 44, 47)])
    m.blob(26, 32, 24, 18, "white_water", 0, 71, prop=None)
    m.blob(20, 34, 14, 10, "black_water", 0, 72, prop=None)
    m.stroke([(64, 27), (52, 27), (44, 20), (30, 12)], 1.2, "clay", 1, prop=None)
    m.stroke([(52, 27), (54, 44), (44, 50), (45, 55)], 1.0, "clay", 1, prop=None)
    m.stroke([(51, 0), (51, 14), (52, 27)], 1.0, "clay", 1, prop=None)  # down from Weaverfall
    m.blob(56, 12, 8, 6, "swamp_grass", 1, 73)
    m.scatter("reeds", 0.1, ["clay", "swamp_grass"], 74)
    m.forest(JUNGLE, 0.06, ["clay", "swamp_grass"], 75, (40, 1, 70, 54))
    # Wrecked steamboats along the shore (2-05), the sunken Guild station's mooring.
    for x, y, fl in [(44, 22, False), (50, 44, True), (36, 12, False)]:
        m.sprite("TR-08-10", x, y, (2, 2), fl, tall=False)
    m.graveyards.append((64, 30))
    m.spawns += [(51, 2), (52, 2)]
    for (x, y), lv in [((30, 10), 28), ((58, 12), 29), ((60, 40), 29), ((20, 6), 30), ((53, 33), 30), ((62, 6), 30)]:
        m.enemy("crown_harpy", x, y, level=lv)
    for (x, y), lv in [((52, 20), 28), ((56, 30), 29), ((40, 48), 29), ((64, 48), 30)]:
        m.enemy("moon_jaguar", x, y, level=lv)
    for (x, y), lv in [((10, 52), 28), ((60, 52), 28)]:
        m.enemy("swamp_alligator", x, y, level=lv)
    m.landmarks.append(("Moonwave Estuary", 56, 22))
    m.edge(UP, "weaverfall", -28)
    m.edge(DOWN, "moonwater_lagoon", -14)
    return m


# --- Moonwater Lagoon (64 x 64) --------------------------------------------------------

def moonwater_lagoon():
    m = TMap("moonwater_lagoon", "Moonwater Lagoon", 64, 64)
    wild(m, "swamp_moss")
    ring(m, [(UP, 30, 33), (RIGHT, 30, 33)])
    m.blob(32, 34, 17, 15, "white_water", 0, 81, prop=None)
    m.blob(32, 34, 6, 5, "moss", 1, 82)
    m.rect(30, 30, 38, 40, "moss", 1, prop=None)
    m.stroke([(31, 0), (31, 20)], 1.0, "boardwalk", 1, prop=None)
    m.stroke([(31, 20), (31, 30)], 1.0, "boardwalk", 1, prop=None)
    m.stroke([(37, 34), (63, 31)], 1.0, "boardwalk", 1, prop=None)
    m.stroke([(16, 52), (16, 46), (26, 38)], 1.0, "boardwalk", 1, prop=None)
    m.forest(JUNGLE + ["TR-03-6"], 0.08, ["swamp_moss", "swamp_grass"], 83)
    m.scatter("lily_pads", 0.1, ["white_water"], 84)
    # The jaguar order's camp on the lagoon's island, the Moon Tide's mouth.
    m.sprite("TR-08-5", 30, 33, label="Jaguar Order Camp")
    m.graveyards.append((44, 8))
    m.spawns += [(31, 2), (32, 2)]
    for (x, y), lv in [((28, 31), 30), ((36, 31), 30), ((30, 38), 31), ((10, 12), 29), ((52, 12), 29)]:
        m.enemy("jaguar_warrior", x, y, level=lv)
    for (x, y), lv in [((32, 30), 30), ((28, 36), 31), ((54, 50), 30)]:
        m.enemy("jaguar_moonseer", x, y, level=lv)
    for (x, y), lv in [((8, 40), 30), ((54, 44), 31)]:
        m.enemy("crown_harpy", x, y, level=lv)
    for (x, y), lv in [((10, 52), 29), ((48, 58), 30)]:
        m.enemy("moon_jaguar", x, y, level=lv)
    m.landmarks.append(("Moonwater Lagoon", 44, 20))
    m.edge(UP, "moonwave_estuary", 14)
    m.edge(RIGHT, "river_lowlands", 0)
    return m


# --- Ark Landing (32 x 32): the holdouts' village on the ark turtle's beach ---------

def ark_landing():
    m = TMap("ark_landing", "Ark Landing", 32, 32)
    m.context = "town"
    wild(m, "clay")
    ring(m, [(UP, 14, 17)])
    m.blob(16, 24, 14, 7, "white_water", 0, 91, prop=None)
    m.sprite("TR-08-7", 12, 23, (4, 4), label="The Ark")
    m.stroke([(15, 0), (15, 20)], 1.0, "boardwalk", 1, prop=None)
    m.rect(13, 20, 17, 22, "boardwalk", 1, prop=None)
    for code, x, y in [("TR-08-5", 4, 6), ("TR-08-13", 22, 6), ("TR-08-6", 4, 14)]:
        m.sprite(code, x, y)
    m.forest(JUNGLE[:3], 0.06, ["clay", "swamp_grass"], 92)
    m.scatter("ferns", 0.08, ["clay"], 93)
    m.graveyards.append((26, 14))
    m.spawns += [(15, 2), (16, 2)]
    m.npc("grandmother_ysel", 11, 10, DOWN)
    m.npc("ark_turtle", 20, 15, LEFT)
    m.npc("ark_child", 13, 12, RIGHT)
    m.landmarks.append(("Ark Landing", 16, 4))
    m.edge(UP, "cleared_lands", 21)
    return m


# --- Glowfen Ponds (64 x 56) -----------------------------------------------------------

def glowfen_ponds():
    m = TMap("glowfen_ponds", "Glowfen Ponds", 64, 56)
    wild(m, "swamp_moss")
    ring(m, [(UP, 26, 29)])
    for cx, cy, rx, ry in [(16, 12, 6, 4), (40, 10, 8, 5), (26, 30, 7, 6), (50, 32, 6, 5), (14, 44, 6, 4),
                           (40, 46, 8, 5)]:
        m.blob(cx, cy, rx, ry, "black_water", 0, cx * 3 + cy, prop=None)
    m.stroke([(4, 27), (20, 22), (38, 22), (56, 20)], 1.0, "mud", 0, prop=None)
    m.stroke([(27, 0), (27, 22)], 1.0, "mud", 0, prop=None)  # down from River Lowlands
    m.stroke([(20, 22), (20, 40), (32, 52)], 1.0, "mud", 0, prop=None)
    m.forest(GLOW, 0.05, ["swamp_moss", "swamp_grass"], 101)
    m.scatter("lily_pads", 0.12, ["black_water"], 102)
    m.scatter("reeds", 0.1, ["swamp_moss"], 103)
    m.graveyards.append((5, 22))
    m.spawns += [(27, 2), (28, 2)]
    m.npc("frogkeeper_mossa", 10, 30, RIGHT)
    m.npc("healer_frog", 12, 32, LEFT)
    for (x, y), lv in [((24, 18), 30), ((34, 26), 31), ((46, 18), 31), ((56, 40), 32), ((30, 40), 32),
                       ((48, 50), 33), ((58, 10), 33)]:
        m.enemy("glowfen_spitter", x, y, level=lv)
    for (x, y), lv in [((12, 20), 30), ((36, 36), 31), ((22, 50), 32), ((54, 26), 32)]:
        m.enemy("mire_slime", x, y, level=lv)
    m.enemy("hornet_nest", 44, 38, level=32)
    m.landmarks.append(("Glowfen Ponds", 30, 12))
    m.edge(UP, "river_lowlands", 14)
    return m


# --- The Cleared Lands (64 x 64): jungle torn down for the pump works -----------------

def cleared_lands():
    m = TMap("cleared_lands", "The Cleared Lands", 64, 64)
    wild(m, "torn_earth")
    ring(m, [(LEFT, 30, 33), (DOWN, 35, 38)])
    m.patches("mud", ["torn_earth"], 6, 0.6, 111)
    m.stroke([(29, 6), (30, 20), (40, 36), (36, 63)], 1.0, "clay", 0, prop=None)
    m.stroke([(0, 31), (18, 31), (30, 22)], 1.0, "clay", 0, prop=None)  # east from Lunhaven
    m.stroke([(62, 10), (48, 30), (54, 50), (62, 62)], 2.0, "grey_water", 0, prop=None)
    for a, b in [((46, 22), (62, 22)), ((46, 44), (62, 44))]:  # the works' bridges
        m.stroke([a, b], 0.6, "boardwalk", 0, prop=None)
    m.scatter("drift_log", 0.06, ["torn_earth"], 112)
    m.scatter("planks", 0.04, ["torn_earth", "mud"], 113)
    m.forest(JUNGLE, 0.03, ["torn_earth"], 114, (1, 1, 20, 62))
    for x, y in [(26, 20), (38, 30), (44, 46)]:
        m.sprite("TR-08-9", x, y)
    m.sprite("TR-08-2", 7, 40, label="Guild Works Camp")
    m.landmarks.append(("The Cleared Lands", 34, 14))
    m.graveyards.append((32, 4))
    m.spawns += [(3, 31), (3, 32)]
    m.npc("black_fish_kade", 56, 6, LEFT)
    for (x, y), lv in [((22, 26), 31), ((34, 34), 32), ((48, 40), 33), ((40, 50), 33), ((20, 50), 32)]:
        m.enemy("sunburnt_tidecaller", x, y, level=lv)
    for (x, y), lv in [((14, 14), 31), ((44, 18), 32), ((52, 28), 33), ((26, 58), 34)]:
        m.enemy("jaguar_warrior", x, y, level=lv)
    for (x, y), lv in [((10, 30), 32), ((50, 58), 34)]:
        m.enemy("jaguar_moonseer", x, y, level=lv)
    for (x, y), lv in [((58, 20), 33), ((60, 48), 34)]:
        m.enemy("crown_harpy", x, y, level=lv)
    m.edge(LEFT, "lunhaven", 0)
    m.edge(DOWN, "ark_landing", -21)
    return m


# --- The Drowned Dig (60 x 44): a Guild station dragged under the river -----------------

def drowned_dig():
    m = TMap("drowned_dig", "The Drowned Dig", 60, 44)
    m.context = "dungeon"
    m.T = [[("mine_wall") for x in range(m.w)] for y in range(m.d)]
    m.H = [[6] * m.w for _ in range(m.d)]
    def hall(x0, y0, x1, y1, t="lunhaven_stone"):
        m.rect(x0, y0, x1, y1, t, 0, prop=None)
    hall(2, 19, 14, 25)            # the drowned entrance hall
    hall(14, 20, 26, 23, "boardwalk")
    hall(26, 10, 38, 34)           # the flooded works
    hall(38, 20, 44, 23, "boardwalk")
    hall(44, 8, 57, 36, "mud")     # the Mother's pool
    m.blob(50, 22, 5, 8, "black_water", 0, 121, prop=None)
    for x, y in [(29, 13), (35, 13), (29, 31), (35, 31)]:
        m.rect(x, y, x, y, "mine_wall", 6, prop=None)
    m.scatter("planks", 0.06, ["lunhaven_stone", "mud"], 122)
    m.scatter("drift_log", 0.05, ["mud"], 123)
    m.sprite("TR-08-9", 32, 22)
    m.sprite("TR-08-11", 8, 20, tall=False)
    m.graveyards.append((4, 22))
    m.spawns += [(4, 22), (4, 23), (5, 22), (5, 23)]
    m.exits.append(((2, 22), "river_lowlands", (75, 21)))
    for (x, y), lv in [((10, 21), 34), ((12, 24), 34), ((28, 14), 35), ((34, 18), 35), ((30, 28), 35),
                       ((36, 30), 35)]:
        m.enemy("mire_slime" if (x + y) % 2 else "swamp_alligator", x, y, level=lv)
    m.enemy("glowfen_spitter", 32, 12, level=35)
    m.enemy("glowfen_spitter", 32, 32, level=35)
    m.enemy("riverwyrm", 50, 10)
    m.landmarks.append(("The Mother's Pool", 50, 12))
    m.flags += ["dungeon = true", 'requires_quest = &"act2_07_the_drowned_dig"']
    return m


# --- The Moon Tide (48 x 40): the jaguar order's tide caves (after Act II) -------------

def moon_tide():
    m = TMap("moon_tide", "The Moon Tide", 48, 40)
    m.context = "dungeon"
    # Playtest 2026-12-08 (PT-8): no stone wall round the caves any more. The tide floods
    # everything around them (light water you can't walk on), so it still keeps you in.
    m.T = [[("white_water") for x in range(m.w)] for y in range(m.d)]
    m.H = [[0] * m.w for _ in range(m.d)]
    m.blob(8, 20, 7, 5, "moss", 1, 133, prop=None)
    m.blob(34, 20, 11, 14, "moss", 1, 134, prop=None)
    m.rect(2, 17, 14, 23, "moss", 1, prop=None)
    m.rect(14, 18, 24, 21, "boardwalk", 1, prop=None)
    m.rect(24, 6, 45, 34, "swamp_moss", 1, prop=None)
    m.blob(35, 20, 6, 8, "white_water", 0, 131, prop=None)
    m.scatter("lily_pads", 0.08, ["white_water"], 135)
    m.scatter("reeds", 0.1, ["moss"], 136)
    m.forest(GLOW[:2], 0.04, ["swamp_moss"], 132, (25, 7, 44, 33))
    m.graveyards.append((4, 20))
    m.spawns += [(4, 20), (4, 21)]
    m.exits.append(((2, 20), "weaverfall", (6, 23)))
    for (x, y), lv in [((10, 19), 35), ((28, 10), 36), ((28, 30), 36), ((42, 10), 36), ((42, 30), 36)]:
        m.enemy("jaguar_warrior", x, y, level=lv)
    for (x, y), lv in [((12, 22), 35), ((43, 14), 36)]:
        m.enemy("jaguar_moonseer", x, y, level=lv)
    for (x, y), lv in [((27, 26), 36), ((44, 33), 36)]:
        m.enemy("moon_jaguar", x, y, level=lv)
    m.landmarks.append(("The Moon Tide", 35, 9))
    m.flags += ["dungeon = true", 'requires_quest = &"act2_07_the_drowned_dig"']
    return m


BUILDERS = [blackwater_run, lunhaven, river_lowlands, weaverfall, canopy_walk, moonwave_estuary,
            moonwater_lagoon, ark_landing, glowfen_ponds, cleared_lands, drowned_dig, moon_tide]

if __name__ == "__main__" or True:
    for build in BUILDERS:
        m = build()
        if m.id in CLUMPS:
            clumps(m, *CLUMPS[m.id])
        for row in m.T:
            for i, t in enumerate(row):
                if t == "x":
                    row[i] = "white_water"
        finish(m)
