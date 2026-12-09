"""Writes the Tidereach enemies (Act II, levels 20-36): abilities, buffs, art data,
loot tables and enemy files. Run once; kept for the record (edit the files now).

Usage: python3 tools/once/make_tidereach_enemies.py
"""
import os

ROOT = os.path.join(os.path.dirname(__file__), "../..")
PA, MA = 2, 3  # Stat.Id PHYS_ATK, MAG_ATK
SHAPE = {"cone": 2, "rect": 3, "circle": 4, "projectile": 5, "lob": 6, "self": 7, "dash": 8, "leap": 9}


def write(path, text):
    full = os.path.join(ROOT, path)
    os.makedirs(os.path.dirname(full), exist_ok=True)
    open(full, "w").write(text)


def ability(id, name, desc, hit, cd, effects, windup=0.0, targeting=1, extra="", buffs=(), zone=None,
            dodgeable=False):
    """hit: dict of hitbox fields (shape name + values). effects: list of (kind, fields dict)."""
    ext = ['[ext_resource type="Script" path="res://data/defs/hitbox_def.gd" id="hb"]',
           '[ext_resource type="Script" path="res://data/defs/ability_effect.gd" id="fx"]',
           '[ext_resource type="Script" path="res://data/defs/ability_scaling.gd" id="sc"]',
           '[ext_resource type="Script" path="res://data/defs/ability_def.gd" id="ab"]']
    for b in buffs:
        ext.append('[ext_resource type="Resource" path="res://content/buffs/%s.tres" id="b_%s"]' % (b, b))
    if zone:
        ext.append('[ext_resource type="Resource" path="res://content/abilities/%s.tres" id="z_%s"]' % (zone, zone))
    subs, fx_ids = [], []
    for i, (kind, f) in enumerate(effects):
        lines = ['[sub_resource type="Resource" id="fx_%d"]' % i, 'script = ExtResource("fx")']
        if kind:
            lines.append("kind = %d" % kind)
        for k, v in f.items():
            if k == "scale":
                subs.append('[sub_resource type="Resource" id="sc_%d"]\nscript = ExtResource("sc")\nstat = %d\ncoefficient = %s'
                            % (i, v[0], v[1]))
                lines.append('scaling = Array[ExtResource("sc")]([SubResource("sc_%d")])' % i)
            elif k == "buff":
                lines.append('buff = ExtResource("b_%s")' % v)
            elif k == "zone_ability":
                lines.append('zone_ability = ExtResource("z_%s")' % v)
            else:
                lines.append("%s = %s" % (k, v))
        subs.append("\n".join(lines))
        fx_ids.append('SubResource("fx_%d")' % i)
    hb = ['[sub_resource type="Resource" id="hitbox"]', 'script = ExtResource("hb")', "shape = %d" % SHAPE[hit["shape"]]]
    hb += ["%s = %s" % (k, v) for k, v in hit.items() if k != "shape"]
    subs.append("\n".join(hb))
    res = ['[resource]', 'script = ExtResource("ab")', 'id = &"%s"' % id, 'display_name = "%s"' % name,
           'description = "%s"' % desc] + ([] if id.endswith("_tick") else ["shape = 1"]) + ["cooldown_seconds = %s" % cd, "max_height_difference = 3",
           "targeting = %d" % targeting]
    if windup:
        res.append("windup_seconds = %s" % windup)
    if dodgeable:
        res.append("dodgeable = true")
    if extra:
        res.append(extra.strip())
    res += ['effects = Array[ExtResource("fx")]([%s])' % ", ".join(fx_ids), 'hitbox = SubResource("hitbox")']
    write("content/abilities/%s.tres" % id, '[gd_resource type="Resource" script_class="AbilityDef" format=3]\n\n'
          + "\n".join(ext) + "\n\n" + "\n\n".join(subs) + "\n\n" + "\n".join(res) + "\n")


def buff(id, name, fields):
    write("content/buffs/%s.tres" % id, '[gd_resource type="Resource" script_class="BuffDef" format=3]\n\n'
          '[ext_resource type="Script" path="res://data/defs/buff_def.gd" id="1_buff"]\n\n[resource]\n'
          'script = ExtResource("1_buff")\nid = &"%s"\ndisplay_name = "%s"\n%s\n'
          % (id, name, "\n".join("%s = %s" % kv for kv in fields.items())))


def loot(id, gmin, gmax, entries=()):
    subs, ids = [], []
    for i, (item, chance) in enumerate(entries):
        subs.append('[sub_resource type="Resource" id="e%d"]\nscript = ExtResource("1_entry")\nitem_id = &"%s"\nchance = %s'
                    % (i, item, chance))
        ids.append('SubResource("e%d")' % i)
    write("content/loot/%s.tres" % id, '[gd_resource type="Resource" script_class="LootTable" format=3]\n\n'
          '[ext_resource type="Script" path="res://data/defs/loot_entry.gd" id="1_entry"]\n'
          '[ext_resource type="Script" path="res://data/defs/loot_table.gd" id="2_table"]\n\n'
          + ("\n\n".join(subs) + "\n\n" if subs else "")
          + '[resource]\nscript = ExtResource("2_table")\ngold_min = %d\ngold_max = %d\nentries = Array[ExtResource("1_entry")]([%s])\n'
          % (gmin, gmax, ", ".join(ids)))


def art(id, folder, frame, feet, head_y, anims, fps, looping, timed=None, recovery=None, rows4=True,
        flash=True, extra=""):
    """anims: {anim name: file stem} in assets/creatures/<folder>/."""
    ext = ['[ext_resource type="Script" path="res://data/defs/creature_art_def.gd" id="1_art"]']
    sheets, flashes = [], []
    for i, (a, stem) in enumerate(anims.items()):
        p = stem if stem.startswith("res://") else "res://assets/creatures/%s/%s.png" % (folder, stem)
        ext.append('[ext_resource type="Texture2D" path="%s" id="t%d"]' % (p, i))
        sheets.append('"%s": ExtResource("t%d")' % (a, i))
        if flash and os.path.exists(os.path.join(ROOT, "assets/creatures/%s/no_shadow/%s.png" % (folder, stem))):
            ext.append('[ext_resource type="Texture2D" path="res://assets/creatures/%s/no_shadow/%s.png" id="f%d"]' % (folder, stem, i))
            flashes.append('"%s": ExtResource("f%d")' % (a, i))
        else:
            flashes.append('"%s": ExtResource("t%d")' % (a, i))
    res = ['[resource]', 'script = ExtResource("1_art")', "sheets = {\n%s\n}" % ",\n".join(sheets),
           "flash_sheets = {\n%s\n}" % ",\n".join(flashes), "frame_size = Vector2i(%d, %d)" % frame,
           "feet = Vector2(%s, %s)" % feet, "head_y = %s" % head_y,
           "fps = {\n%s\n}" % ",\n".join('"%s": %s' % kv for kv in fps.items()),
           "run_frames_per_tile = 4",
           "looping = PackedStringArray(%s)" % ", ".join('"%s"' % l for l in looping),
           "timed_abilities = {\n%s\n}" % ",\n".join('&"%s": ["%s", %d]' % (k, v[0], v[1]) for k, v in (timed or {}).items()),
           "recovery_frames = {\n%s\n}" % ",\n".join('"%s": %d' % kv for kv in (recovery or {}).items())]
    if rows4:
        res.append('rows = PackedStringArray("sw", "se", "nw", "ne")')
    if extra:
        res.append(extra.strip())
    write("content/creatures/%s_art.tres" % id, '[gd_resource type="Resource" script_class="CreatureArtDef" format=3]\n\n'
          + "\n".join(ext) + "\n\n" + "\n".join(res) + "\n")


def enemy(id, name, level, stats, abilities, xp, ap, extra="", art_id=None, refs=None):
    """stats: dict of StatBlock fields. refs: {field: (path, kind)} for extra resources."""
    ext = ['[ext_resource type="Script" path="res://data/defs/ability_def.gd" id="ab"]',
           '[ext_resource type="Script" path="res://data/defs/enemy_def.gd" id="en"]',
           '[ext_resource type="Script" path="res://data/defs/stat_block.gd" id="st"]',
           '[ext_resource type="Resource" path="res://content/loot/%s.tres" id="loot"]' % id]
    for i, a in enumerate(abilities):
        ext.append('[ext_resource type="Resource" path="res://content/abilities/%s.tres" id="a%d"]' % (a, i))
    if art_id:
        ext.append('[ext_resource type="Resource" path="res://content/creatures/%s_art.tres" id="art"]' % art_id)
    lines = []
    for field, path in (refs or {}).items():
        ext.append('[ext_resource type="Resource" path="res://content/%s.tres" id="r_%s"]' % (path, field))
        lines.append('%s = ExtResource("r_%s")' % (field, field))
    st = "\n".join("%s = %s" % kv for kv in stats.items())
    res = ['[resource]', 'script = ExtResource("en")', 'id = &"%s"' % id, 'display_name = "%s"' % name,
           "level = %d" % level, 'stats = SubResource("stats")',
           'abilities = Array[ExtResource("ab")]([%s])' % ", ".join('ExtResource("a%d")' % i for i in range(len(abilities))),
           "reaction_seconds = 0.3", "xp_reward = %d" % xp, "ap_reward = %d" % ap, 'loot = ExtResource("loot")']
    if art_id:
        res.append('art = ExtResource("art")')
    res += lines
    if extra:
        res.append(extra.strip())
    write("content/enemies/%s.tres" % id, '[gd_resource type="Resource" script_class="EnemyDef" format=3]\n\n'
          + "\n".join(ext) + '\n\n[sub_resource type="Resource" id="stats"]\nscript = ExtResource("st")\n' + st
          + "\n\n" + "\n".join(res) + "\n")


def stats(level, hp, atk=1.0, mag=1.0, pdef=1.0, mdef=1.0, eva=0, acc=4):
    return {"hp": float(round(hp)), "phys_atk": float(round(1.6 * level * atk)), "mag_atk": float(round(1.6 * level * mag)),
            "phys_def": float(round(1.1 * level * pdef)), "mag_def": float(round(1.0 * level * mdef)),
            "accuracy": float(acc), "evasion": float(eva), "jump": 2.0}


DMG = lambda base, stat=PA, k=1.0, magical=False: (0, dict({"base_amount": base, "scale": (stat, k)},
                                                          **({"damage_type": 1} if magical else {})))

# --- Buffs ----------------------------------------------------------------------------
buff("mire_mired", "Mired", {"duration_seconds": 2.0, "step_cooldown_multiplier": 1.6, "is_debuff": "true"})
buff("hornet_venom", "Venom", {"duration_seconds": 6.0, "is_debuff": "true"})
buff("tide_stun", "Dragged Under", {"duration_seconds": 1.5, "stun": "true", "is_debuff": "true"})
buff("riverwyrm_fury", "Mother's Fury", {"duration_seconds": 9999.0, "damage_dealt_multiplier": 1.3,
                                         "cooldown_multiplier": 0.85})

# --- Abilities --------------------------------------------------------------------------
ability("jaguar_rake", "Moon Rake", "A swipe of silver-tipped claws at whatever stands before the jaguar.",
        {"shape": "cone", "reach": 1.5, "angle": 100.0}, 2.4, [DMG(12.0)], windup=0.4)
ability("moon_pounce", "Moon Pounce", "Marks the ground beside a hero up to 4 tiles away, then lands on it claws first.",
        {"shape": "leap", "reach": 4.0, "min_reach": 1.5, "radius": 1.2}, 9.0,
        [(14, {"applies": 1}), DMG(18.0, PA, 1.1)], windup=0.67, targeting=3, dodgeable=True,
        extra="min_range = 1\nmax_range = 4\nrequires_line_of_sight = false\narea_radius = 1\narea_diamond = true\naim_beside_target = true")
ability("gator_snap", "Snap", "The alligator lunges a step and snaps its jaws shut.",
        {"shape": "cone", "reach": 1.6, "angle": 80.0}, 2.8, [DMG(16.0, PA, 1.2)], windup=0.4)
ability("gator_roll", "Tail Sweep", "The alligator throws its tail round in a full circle; it bowls over whoever is close.",
        {"shape": "self", "radius": 1.8}, 9.0, [DMG(10.0, PA, 0.8), (11, {"base_amount": 1.0})], windup=0.64,
        targeting=4, dodgeable=True, extra="requires_line_of_sight = false")
ability("crystal_spit", "Crystal Spit", "Rears back and spits a spray of sharp green crystals.",
        {"shape": "projectile", "reach": 7.0, "speed": 8.0, "size": 0.35}, 3.0, [DMG(14.0, MA, 1.0, True)],
        windup=0.5, targeting=2, extra="max_range = 7\nranged = true\nprojectile_speed = 8.0")
ability("spitter_emerge", "Burst Out", "The spitter breaks out of the ground under a hero.",
        {"shape": "circle", "reach": 1.0, "radius": 1.2}, 1.0, [DMG(16.0, PA, 1.0)], targeting=3,
        extra="requires_line_of_sight = false\narea_radius = 1")
ability("slime_slam", "Lunge Slam", "The slime throws its whole body at the closest foe.",
        {"shape": "cone", "reach": 1.4, "angle": 120.0}, 2.5, [DMG(10.0, PA, 1.0)], windup=0.3)
ability("mire_lash", "Mire Lash", "A whip of mud lashed out in a straight line up to 4 tiles.",
        {"shape": "rect", "reach": 4.0, "width": 0.8}, 6.0, [DMG(12.0, PA, 1.0), (4, {"buff": "mire_mired"})],
        windup=0.64, targeting=2, dodgeable=True, buffs=["mire_mired"], extra="max_range = 4")
ability("bog_puddle_tick", "Bog", "Sucking mud left by a Mire Slime.",
        {"shape": "circle", "radius": 0.5}, 0.0, [DMG(4.0, PA, 0.15), (4, {"buff": "mire_mired"})], targeting=1,
        buffs=["mire_mired"], extra="max_range = 0\non_gcd = false\nrequires_line_of_sight = false")
ability("bog_puddle", "Bog Puddle", "Spits a puddle of bog under a hero: it slows and stings for 6 s.",
        {"shape": "circle", "reach": 5.0, "radius": 1.0}, 10.0,
        [(17, {"applies": 2, "duration_seconds": 6.0, "zone_ability": "bog_puddle_tick", "zone_tick_seconds": 0.5})],
        targeting=3, zone="bog_puddle_tick",
        extra="max_range = 5\nrequires_line_of_sight = false\narea_radius = 1\ntelegraph_seconds = 0.6")
ability("hornet_sting", "Sting", "A quick jab of the hornet's sting.",
        {"shape": "cone", "reach": 1.2, "angle": 80.0}, 1.6, [DMG(8.0, PA, 0.8), (8, {"base_amount": 6.0, "scale": (PA, 0.3), "buff": "hornet_venom"})],
        windup=0.24, buffs=["hornet_venom"])
ability("nest_swarm", "Swarm", "The nest boils over; everything close is stung.",
        {"shape": "self", "radius": 2.0}, 5.0, [DMG(6.0, PA, 0.5)], windup=0.64, targeting=4, dodgeable=True,
        extra="requires_line_of_sight = false")
ability("harpy_talons", "Talons", "The harpy rakes with both feet.",
        {"shape": "cone", "reach": 1.6, "angle": 100.0}, 2.6, [DMG(14.0, PA, 1.0)], windup=0.4)
ability("harpy_dive", "Crown Dive", "Marks a line, then dives along it talons first.",
        {"shape": "dash", "reach": 5.0, "min_reach": 2.0, "width": 1.0}, 11.0,
        [(13, {"applies": 1, "base_amount": 5.0}), DMG(18.0, PA, 1.1)], windup=0.8, targeting=3, dodgeable=True,
        extra="min_range = 2\nmax_range = 5")
ability("moon_blade", "Moon Blade", "A curved blade swung in a wide arc.",
        {"shape": "cone", "reach": 1.5, "angle": 110.0}, 2.2, [DMG(13.0, PA, 1.0)], windup=0.4)
ability("moon_bolt", "Moon Bolt", "A bolt of pale water thrown from the moonseer's palm.",
        {"shape": "projectile", "reach": 7.0, "speed": 8.0, "size": 0.3}, 2.5, [DMG(12.0, MA, 1.0, True)],
        targeting=2, extra="max_range = 7\nranged = true\nprojectile_speed = 8.0\ndodgeable = true")
ability("tide_bolt", "Burning Tide", "Sunstone-boosted water hurled hard and fast.",
        {"shape": "projectile", "reach": 7.0, "speed": 10.0, "size": 0.35}, 2.2, [DMG(16.0, MA, 1.1, True)],
        targeting=2, extra="max_range = 7\nranged = true\nprojectile_speed = 10.0")
ability("tide_crash", "Tide Crash", "A wave brought down on a marked circle.",
        {"shape": "circle", "reach": 6.0, "radius": 1.4}, 9.0, [DMG(20.0, MA, 1.1, True)], targeting=3,
        dodgeable=True, extra="max_range = 6\nrequires_line_of_sight = false\narea_radius = 1\ntelegraph_seconds = 0.9")
ability("riverwyrm_bite", "River Bite", "The Riverwyrm strikes down at the heroes before it.",
        {"shape": "cone", "reach": 2.2, "angle": 120.0}, 3.0, [DMG(26.0, PA, 1.2)], windup=0.8, dodgeable=True)
ability("tidal_surge", "Tidal Surge", "A wall of river water driven down a marked lane.",
        {"shape": "rect", "reach": 7.0, "width": 2.0}, 12.0, [DMG(30.0, MA, 1.2, True), (11, {"base_amount": 2.0})],
        windup=1.0, targeting=2, dodgeable=True, extra="max_range = 7")
ability("riverwyrm_emerge", "Rise from the Deep", "The Riverwyrm bursts up under a hero and drags them under.",
        {"shape": "circle", "reach": 1.0, "radius": 1.6}, 1.0, [DMG(28.0, PA, 1.2), (4, {"buff": "tide_stun"})],
        targeting=3, buffs=["tide_stun"], extra="requires_line_of_sight = false\narea_radius = 1")

# --- Art --------------------------------------------------------------------------------
art("moon_jaguar", "moon_jaguar", (48, 48), (24, 38), 10,
    {"idle": "moon_jaguar-idle", "run": "moon_jaguar-run", "pounce": "moon_jaguar-pounce", "death": "moon_jaguar-death"},
    {"idle": 8.0, "run": 12.0, "pounce": 15.0, "death": 10.0}, ["idle", "run"], {"jaguar_rake": ("pounce", 6)},
    {"pounce": 2})
art("swamp_alligator", "swamp_alligator", (48, 48), (24, 36), 14,
    {"idle": "swamp_alligator-idle", "run": "swamp_alligator-run", "lunge": "swamp_alligator-lunge",
     "death": "swamp_alligator-death"},
    {"idle": 6.0, "run": 10.0, "lunge": 12.5, "death": 10.0}, ["idle", "run"], {"gator_snap": ("lunge", 5)}, {"lunge": 2})
art("glowfen_spitter", "glowfen_spitter", (64, 64), (32, 56), 18,
    {"idle": "glowfen_spitter-idle", "run": "glowfen_spitter-idle", "spit": "glowfen_spitter-spit",
     "emerge": "glowfen_spitter-rise", "burrow": "glowfen_spitter-burrow", "death": "glowfen_spitter-burrow"},
    {"idle": 8.0, "run": 8.0, "spit": 10.0, "emerge": 10.0, "burrow": 12.0, "death": 8.0}, ["idle", "run"],
    {"crystal_spit": ("spit", 5)}, {"spit": 2})
art("mire_slime", "mire_slime", (64, 64), (32, 49), 30,
    {"idle": "mire_slime-idle", "run": "mire_slime-run", "lash": "mire_slime-lash"},
    {"idle": 8.0, "run": 10.0, "lash": 10.0}, ["idle", "run"], {"slime_slam": ("lash", 3)}, {"lash": 1})
art("mire_slimelet", "mire_slimelet", (32, 32), (16, 24), 17,
    {"idle": "mire_slimelet-idle", "run": "mire_slimelet-run", "lash": "mire_slimelet-lash"},
    {"idle": 8.0, "run": 12.0, "lash": 10.0}, ["idle", "run"], {"slime_slam": ("lash", 3)}, {"lash": 1})
art("riverwyrm", "riverwyrm", (96, 96), (48, 82), 8,
    {"idle": "riverwyrm-idle", "run": "riverwyrm-idle", "burrow": "riverwyrm-idle", "emerge": "riverwyrm-idle"},
    {"idle": 1.0, "run": 1.0, "burrow": 4.0, "emerge": 4.0}, ["idle", "run"])
# Ark Turtle and Healer Frog: people's companions (NPC art), not enemies.
art("ark_turtle", "ark_turtle", (64, 64), (32, 55), 10, {"idle": "ark_turtle-idle", "run": "ark_turtle-run"},
    {"idle": 6.0, "run": 8.0}, ["idle", "run"])
art("healer_frog", "healer_frog", (32, 32), (15, 22), 6, {"idle": "healer_frog-idle", "run": "healer_frog-run"},
    {"idle": 8.0, "run": 12.0}, ["idle", "run"])
# The jaguar order and the Tidecallers are people: the hero's sprite, recoloured.
HERO = {"idle": "res://assets/heroes/pl01/idle.png", "run": "res://assets/heroes/pl01/run.png",
        "death": "res://assets/heroes/pl01/death.png", "sword_slash": "res://assets/heroes/pl01/sword_slash.png",
        "cast": "res://assets/heroes/pl01/cast.png"}
HERO_FPS = {"idle": 6.0, "run": 12.0, "death": 12.0, "sword_slash": 20.0, "cast": 18.0}
for aid, (d, m, l), timed in (
        ("jaguar_order", ((0.05, 0.05, 0.09), (0.22, 0.2, 0.3), (0.86, 0.82, 0.6)), {"moon_blade": ("sword_slash", 8)}),
        ("jaguar_moonseer", ((0.04, 0.06, 0.12), (0.2, 0.3, 0.45), (0.8, 0.9, 1.0)), {"moon_bolt": ("cast", 6)}),
        ("tidecaller", ((0.25, 0.08, 0.02), (0.85, 0.45, 0.1), (1.0, 0.88, 0.45)), {"tide_bolt": ("cast", 6)})):
    art(aid, "", (48, 48), (24, 38), 8, HERO, HERO_FPS, ["idle", "run"], timed, {}, rows4=False, flash=False,
        extra='rows = PackedStringArray("sw", "se", "nw", "ne", "s", "e", "n", "w")\nrun_frames_per_tile = 8\n'
              "recolor = true\nrecolor_dark = Color(%g, %g, %g, 1)\nrecolor_mid = Color(%g, %g, %g, 1)\nrecolor_light = Color(%g, %g, %g, 1)"
              % (d + m + l))

# --- Loot --------------------------------------------------------------------------------
for lid, g in (("moon_jaguar", (14, 30)), ("swamp_alligator", (12, 26)), ("glowfen_spitter", (16, 32)),
               ("mire_slime", (10, 22)), ("mire_slimelet", (0, 4)), ("giant_hornet", (6, 14)), ("hornet_nest", (20, 40)),
               ("crown_harpy", (18, 36)), ("jaguar_warrior", (20, 40)), ("jaguar_moonseer", (20, 40)),
               ("sunburnt_tidecaller", (22, 44)), ("riverwyrm", (300, 500))):
    loot(lid, *g)

# --- Enemies -----------------------------------------------------------------------------
enemy("moon_jaguar", "Moon Jaguar", 26, stats(26, 1300, atk=1.0, eva=10), ["jaguar_rake", "moon_pounce"], 330, 6,
      "aggro_radius = 6\nleash_radius = 22\ncollider_radius = 0.4\nmove_speed = 3.4\nweight = 1", "moon_jaguar")
enemy("swamp_alligator", "Swamp Alligator", 22, stats(22, 1500, atk=1.05, pdef=1.4), ["gator_snap", "gator_roll"], 280, 5,
      "aggro_radius = 6\nleash_radius = 18\ncollider_radius = 0.45\nmove_speed = 2.2\nweight = 2", "swamp_alligator")
enemy("glowfen_spitter", "Glowfen Spitter", 30, stats(30, 1250, mag=1.1, mdef=1.4), ["crystal_spit"], 370, 6,
      "behavior = 1\nkeep_away_distance = 3\naggro_radius = 7\nleash_radius = 20\ncollider_radius = 0.4\nmove_speed = 1.6\n"
      "burrow_cooldown = 9.0\ntunnel_speed = 3.5", "glowfen_spitter", {"emerge_ability": "abilities/spitter_emerge"})
enemy("mire_slimelet", "Mire Slimelet", 22, stats(22, 420, atk=0.8), ["slime_slam"], 60, 1,
      "aggro_radius = 6\nleash_radius = 18\ncollider_radius = 0.3\nmove_speed = 2.6\nweight = 0", "mire_slimelet")
enemy("mire_slime", "Mire Slime", 23, stats(23, 1250, atk=0.95), ["slime_slam", "mire_lash", "bog_puddle"], 300, 5,
      "aggro_radius = 5\nleash_radius = 18\ncollider_radius = 0.45\nmove_speed = 1.9\nweight = 2\nsplit_count = 2",
      "mire_slime", {"split_into": "enemies/mire_slimelet"})
enemy("giant_hornet", "Giant Hornet", 27, stats(27, 520, atk=0.8, eva=14), ["hornet_sting"], 120, 2,
      "aggro_radius = 7\nleash_radius = 20\ncollider_radius = 0.3\nmove_speed = 3.6\nweight = 0\nflying = true")
enemy("hornet_nest", "Giant Hornet Nest", 28, stats(28, 1800, pdef=1.5), ["nest_swarm"], 420, 7,
      "aggro_radius = 7\nleash_radius = 8\ncollider_radius = 0.6\nrooted = true\nweight = 2\nsummon_every = 10.0\n"
      "summon_count = 2\nsummon_max = 4\nlook = 1", None, {"summon_enemy": "enemies/giant_hornet"})
enemy("crown_harpy", "Crown Harpy", 30, stats(30, 1400, atk=1.05, eva=10), ["harpy_talons", "harpy_dive"], 380, 6,
      "aggro_radius = 7\nleash_radius = 24\ncollider_radius = 0.4\nmove_speed = 3.2\nflying = true")
enemy("jaguar_warrior", "Jaguar Order Warrior", 25, stats(25, 1400, atk=1.05, eva=8), ["moon_blade", "moon_pounce"], 320, 6,
      "behavior = 2\naggro_radius = 6\nleash_radius = 20\ncollider_radius = 0.3\nmove_speed = 3.1", "jaguar_order")
enemy("jaguar_moonseer", "Jaguar Order Moonseer", 25, stats(25, 1000, mag=1.1), ["moon_bolt"], 300, 6,
      "behavior = 1\nkeep_away_distance = 3\naggro_radius = 7\nleash_radius = 20\ncollider_radius = 0.3\nmove_speed = 2.9",
      "jaguar_moonseer")
enemy("sunburnt_tidecaller", "Sunburnt Tidecaller", 31, stats(31, 1300, mag=1.2), ["tide_bolt", "tide_crash"], 400, 7,
      "behavior = 1\nkeep_away_distance = 3\naggro_radius = 7\nleash_radius = 20\ncollider_radius = 0.3\nmove_speed = 2.9",
      "tidecaller")
enemy("riverwyrm", "The Riverwyrm", 36, stats(36, 9500, atk=1.1, mag=1.1, pdef=1.2, mdef=1.2, acc=8),
      ["riverwyrm_bite", "tidal_surge"], 4200, 30,
      "aggro_radius = 6\nleash_radius = 26\ncollider_radius = 0.9\nmove_speed = 2.2\nweight = 2\nelite = true\n"
      "dungeon_boss = true\nparty_hp_per_hero = 0.45\nrespawn_seconds = 1e+09\nenrage_below = 0.25\n"
      "burrow_cooldown = 14.0\nburrow_min_distance = 4.0\ntunnel_speed = 5.0\nsummon_every = 15.0\nsummon_count = 2\nsummon_max = 4",
      "riverwyrm", {"emerge_ability": "abilities/riverwyrm_emerge", "enrage_buff": "buffs/riverwyrm_fury",
                    "summon_enemy": "enemies/mire_slimelet"})
print("done")
