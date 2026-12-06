"""Writes content/effects/earth/<ID>.tres (EarthLookDef): each Earth ability's look
settings at Earth Mastery 0 (s0) and at the limit (m1, the earth bench's value at
1000), from earth-physics-abilities.md's Mastery tables and the bench's formulas.
Edit the .tres files directly from now on.

    python3 tools/once/make_earth_looks.py
"""
LOOKS = {
    # id: (kind, provisional, {key: (s0, m1)})
    "E25": ("fist", True, {"rock_px": (6, 8.5), "grow": (0.7, 1.0), "chunks": (4, 8), "spray": (1, 1.4),
                           "dust": (1, 1.8), "hit_cracks": (2, 5), "hit_crack_len": (0.4, 0.8),
                           "hit_stamp": (1, 2.5), "shake": (0, 0.6), "punch_pebbles": (2, 5),
                           "slide_top_chunks": (0, 2.1), "slide_dust": (1, 1.8), "slide_pebbles": (3, 7),
                           "slide_cracks": (1, 3), "crash_chunks": (1.4, 4.2), "crash_heave": (0, 5),
                           "punch_shake": (0.3, 0.5), "crash_shake": (0.5, 0.8)}),
    "E01": ("throw", True, {"rock_px": (9, 12), "peak": (24, 28), "pop_cracks": (4, 7), "pop_crack_len": (0.4, 0.8),
                            "pop_stamp": (2.2, 3.2), "pop_pebbles": (2, 6), "pop_chunks": (0, 3), "chunks": (7, 11),
                            "spray": (1, 1.3), "dust": (1, 1.8), "trail": (0, 1), "impact": (0, 0.5), "shake": (0, 1)}),
    "E02": ("skin", False, {}),
    "E04": ("stomp", False, {"lift": (4, 8), "cracks": (5, 9), "crack_len": (0.9, 1.6), "puffs": (8, 12),
                             "puff_size": (3, 3.75), "puff_life": (50, 65), "puff_speed": (0.18, 0.27),
                             "shake": (0.6, 1.0)}),
    "E03": ("pillar", False, {}),
    "E27": ("unbreak", False, {}),
    "E11": ("quake", False, {"lift_near": (6, 8), "lift_far": (1, 2), "cracks": (4, 7), "crack_w": (1, 1.4),
                             "fan": (4, 6), "fan_len": (1, 1.5), "puffs": (4, 8), "puff_size": (3.2, 4.5),
                             "puff_life": (60, 80), "shake": (1, 1.6), "crest_chunks": (0, 0.9),
                             "pebble_every": (14, 6)}),
    "E26": ("leap", False, {"lift": (6, 8), "lift_far": (1, 2), "ring": (1.8, 2.7), "cracks": (6, 10),
                            "crack_len": (1, 1.7), "stamp": (2.8, 4.0), "chunks": (0, 6), "arc": (0, 10),
                            "flight": (24, 28), "dust": (1, 1.7), "shake": (1, 1.7), "takeoff": (0, 1)}),
    "E06": ("sink", False, {"depth": (8, 16), "cracks": (5, 8), "crack_len": (0.45, 0.65), "cracks2": (3, 6),
                            "crack2_len": (0.5, 0.8), "pebbles": (3, 6), "puffs": (6, 10), "puff_size": (2.4, 3.6),
                            "puff_life": (46, 60), "shake": (0.4, 0.8), "land_pebbles": (0, 4)}),
    "E20": ("blast", False, {"lift": (8, 16), "cracks": (8, 12), "crack_len": (1.3, 2.0), "crack_w": (1.5, 1.9),
                             "stamp": (3, 4), "chunks": (2, 5), "chunk_px": (3.5, 5.5), "ring": (0, 5),
                             "pebble_every": (10, 5), "pebbles": (2, 4), "dust": (1, 1.6), "shake": (1.2, 2.5)}),
}

HEAD = """[gd_resource type="Resource" script_class="EarthLookDef" load_steps=2 format=3]

[ext_resource type="Script" path="res://data/defs/earth_look_def.gd" id="1"]

[resource]
script = ExtResource("1")
"""


def num(v):
    return repr(float(v))


for id_, (kind, prov, keys) in LOOKS.items():
    s0 = ", ".join('"%s": %s' % (k, num(a)) for k, (a, b) in keys.items())
    m1 = ", ".join('"%s": %s' % (k, num(b)) for k, (a, b) in keys.items())
    body = HEAD + 'id = &"%s"\nkind = "%s"\nprovisional = %s\ns0 = {%s}\nm1 = {%s}\n' % (
        id_, kind, "true" if prov else "false", s0, m1)
    open("content/effects/earth/%s.tres" % id_, "w").write(body)
print("wrote", len(LOOKS))
