#!/usr/bin/env python3
"""Air physics phase 3: the Air abilities' behavior files, their buffs and hit abilities.
Gameplay from the sheet (design/Ability_Tree.xlsx: tier, cooldown, mana, Scales With) and the
approved bench (air-physics-abilities.md); the areas that live on (Tornado, Hurricane, Storm
Front, Pressure Lock) and the rules the bench decides from its fields are in
sim/combat/air_entities.gd and sim/combat/air_host_rules.gd. Run from the repo root."""
import os

HEAD_DEF = '[gd_resource type="Resource" script_class="{cls}" format=3]\n\n'

def buff(id_, name, dur, **kw):
    lines = [f'[gd_resource type="Resource" script_class="BuffDef" format=3]', '',
             '[ext_resource type="Script" path="res://data/defs/buff_def.gd" id="1_buff"]', '', '[resource]',
             'script = ExtResource("1_buff")', f'id = &"{id_}"', f'display_name = "{name}"', f'duration_seconds = {dur}']
    for k, v in kw.items():
        lines.append(f'{k} = {str(v).lower() if isinstance(v, bool) else v}')
    open(f'content/buffs/{id_}.tres', 'w').write('\n'.join(lines) + '\n')

# a damage effect: physical, tier default x power, Air's own scaling (Phys Atk)
def hit(id_, name, tier, power, extra_effects=''):
    s = f'''[gd_resource type="Resource" script_class="AbilityDef" format=3]

[ext_resource type="Script" path="res://data/defs/ability_effect.gd" id="e"]
[ext_resource type="Script" path="res://data/defs/ability_scaling.gd" id="s"]
[ext_resource type="Script" path="res://data/defs/ability_def.gd" id="d"]

[sub_resource type="Resource" id="sc"]
script = ExtResource("s")
stat = 2

[sub_resource type="Resource" id="a"]
script = ExtResource("e")
base_amount = -1.0
scaling = Array[ExtResource("s")]([SubResource("sc")])
can_crit = false
power = {power}

[resource]
script = ExtResource("d")
id = &"{id_}"
display_name = "{name}"
effects = Array[ExtResource("e")]([SubResource("a")])
targeting = 1
tree = "Air"
tier = {tier}
'''
    open(f'content/abilities/{id_}.tres', 'w').write(s)

# --- buffs: the states the air puts units in ------------------------------------------
buff('air_caught', 'Caught in the wind', 0.25, is_debuff=True, stuns=True)       # tornado, the eye
buff('air_lifted', 'Thrown up', 2.0, is_debuff=True, stuns=True)                  # Updraft
buff('air_pinned', 'Pinned', 2.0, is_debuff=True, stuns=True)                     # Pressure Lock
buff('air_snared', 'Snared', 5.0, is_debuff=True, roots=True, silences=True)      # Wind Snare
buff('air_breathless', 'Breathless', 2.0, is_debuff=True, silences=True)          # Stolen Breath
buff('air_suffocated', 'Suffocating', 1.1, is_debuff=True, stuns=True)            # Suffocate, each tick
buff('air_sphere', 'Air Sphere', 4.0)                                             # Air Sphere
buff('air_storm_slow', 'Storm-battered', 3.0, is_debuff=True, step_cooldown_multiplier=1.5)
buff('air_storm_haste', 'Storm Haste', 8.0, step_cooldown_multiplier=0.75, cooldown_multiplier=0.75)

# --- the hits of the areas that live on -----------------------------------------------
hit('air_tornado_hit', 'Tornado', 4, 0.15)
hit('air_hurricane_hit', 'Hurricane', 5, 0.2)
hit('air_storm_hit', 'Storm Front', 2, 0.6)
hit('air_lock_hit', 'Pressure Lock', 5, 0.4)
hit('air_scooter_hit', 'Air Scooter', 2, 0.5)
hit('air_updraft_slam', 'Updraft slam', 4, 1.2)
hit('air_windwalk_burst', 'Wind Walk', 3, 0.5)

# --- behaviors ------------------------------------------------------------------------
TGT = {'legacy': 0, 'targeted': 1, 'skillshot': 2, 'ground': 3, 'self': 4}
SHAPE = {'none': 0, 'targeted': 1, 'cone': 2, 'rect': 3, 'circle': 4, 'projectile': 5, 'lob': 6, 'self_circle': 7, 'dash': 8,
         'leap': 9, 'blink': 10, 'tiles': 11}

def behavior(id_, targeting, effects=(), hitbox=None, buffs=(), **kw):
    ext = ['[ext_resource type="Script" path="res://data/defs/ability_effect.gd" id="e"]',
           '[ext_resource type="Script" path="res://data/defs/ability_def.gd" id="d"]',
           '[ext_resource type="Script" path="res://data/defs/hitbox_def.gd" id="h"]']
    for i, b in enumerate(buffs):
        ext.append(f'[ext_resource type="Resource" path="res://content/buffs/{b}.tres" id="b{i}"]')
    subs = []
    names = []
    for i, eff in enumerate(effects):
        lines = [f'[sub_resource type="Resource" id="eff_{i}"]', 'script = ExtResource("e")']
        for k, v in eff.items():
            lines.append(f'{k} = {str(v).lower() if isinstance(v, bool) else v}')
        subs.append('\n'.join(lines))
        names.append(f'SubResource("eff_{i}")')
    hb = ''
    if hitbox is not None:
        lines = ['[sub_resource type="Resource" id="hb"]', 'script = ExtResource("h")']
        for k, v in hitbox.items():
            if k == 'shape':
                v = SHAPE[v]
            lines.append(f'{k} = {str(v).lower() if isinstance(v, bool) else v}')
        subs.append('\n'.join(lines))
        hb = 'hitbox = SubResource("hb")\n'
    res = ['[resource]', 'script = ExtResource("d")', f'id = &"{id_}"', f'targeting = {TGT[targeting]}']
    if not names:  # no effects: the host's Air rules run it (AbilityDef.gameplay_by_rules)
        res.insert(3, 'gameplay_by_rules = true')
    for k, v in kw.items():
        res.append(f'{k} = {str(v).lower() if isinstance(v, bool) else v}')
    res.append('effects = Array[ExtResource("e")]([' + ', '.join(names) + '])')
    s = '[gd_resource type="Resource" script_class="AbilityDef" format=3]\n\n' + '\n'.join(ext) + '\n\n' + '\n\n'.join(subs) + \
        ('\n\n' if subs else '') + '\n'.join(res) + '\n' + hb
    open(f'content/tree/behaviors/{id_}.tres', 'w').write(s)

DMG = lambda p: {'damage_type': 0, 'base_amount': -1.0, 'sheet_scaling': True, 'power': p}
BUFF = lambda i: {'kind': 4, 'buff': f'ExtResource("b{i}")'}
KNOCK = lambda n: {'kind': 11, 'base_amount': n}
INTERRUPT = {'kind': 10}

# Gust: held, a stream of wind puffs (a cone of 5 tiles, the sheet's range): every quarter
# second light damage, a push back half a tile and the target's cast interrupted.
behavior('A02', 'skillshot', [DMG(0.08), KNOCK(0.5), INTERRUPT], {'shape': 'cone', 'reach': 5.0, 'angle': 30.0},
         mana_cost=8.0, on_gcd=False, ranged=True, held=True, channel_seconds=3.0, channel_tick_seconds=0.25,
         channel_follows_aim=True, channel_held=True, cast_move_speed=0.5)
# Air Step: ten seconds of gliding (AirMove "glide"); no dash of its own.
behavior('A03', 'self', [], {'shape': 'none'}, mana_cost=6.0, on_gcd=False, max_range=0, requires_line_of_sight=False)
# Wind Snare: a gust flying straight; the first enemy it hits is lifted and rooted 5 s.
behavior('A04', 'skillshot', [DMG(0.5), BUFF(0)], buffs=['air_snared'], mana_cost=10.0, ranged=True)
# Stolen Breath: light damage and silence for 2 s (the look: 2 s of air drawn out at him).
behavior('A07', 'targeted', [DMG(0.5), BUFF(0)], buffs=['air_breathless'], mana_cost=10.0, ranged=True)
# Air Scooter: a 12 s ride (AirMove "scooter"); running into enemies shoves them (AirEntities).
behavior('A09', 'self', [], {'shape': 'none'}, mana_cost=8.0, on_gcd=False, max_range=0)
# Tornado: appears where you aim (within 6) and lives on (AirEntities).
behavior('A10', 'ground', [], {'shape': 'circle', 'reach': 6.0, 'radius': 0.3}, mana_cost=20.0, ultimate=True,
         requires_line_of_sight=False)
# Air Sphere: on the unit targeted or nearest the aim (AirHostRules), 4 s.
behavior('A11', 'ground', [], {'shape': 'circle', 'reach': 6.0, 'radius': 0.5}, mana_cost=12.0, requires_line_of_sight=False)
# Suffocate: a channel on an enemy (5 tiles): stunned while it lasts (up to 3 s), hurt each second.
behavior('A12', 'targeted', [DMG(0.35), BUFF(0)], {'shape': 'targeted', 'reach': 5.0}, buffs=['air_suffocated'],
         mana_cost=15.0, ultimate=True, ranged=True, channel_seconds=3.0, channel_tick_seconds=1.0)
# Wind Walk: a dash on the wind to the aim (within 7, ignoring height); the landing bursts.
behavior('A14', 'ground', [{'kind': 15, 'applies': 1}], {'shape': 'blink', 'reach': 7.0}, mana_cost=10.0,
         requires_line_of_sight=False, charges_base=2)
# Vortex: a circle of 2.5 at the aim: light damage; enemies are pulled toward its centre (AirHostRules).
behavior('A06', 'ground', [DMG(0.4)], {'shape': 'circle', 'reach': 7.0, 'radius': 2.5}, mana_cost=14.0, ranged=True)
# Updraft: the enemy targeted (and anyone beside him in the column) is thrown up 2 s, then slammed.
behavior('A16', 'targeted', [], {'shape': 'targeted', 'reach': 6.0}, mana_cost=15.0, ranged=True)
# Hurricane: a storm where you aim (within 8), 6 s (AirEntities).
behavior('A15', 'ground', [], {'shape': 'circle', 'reach': 8.0, 'radius': 2.5}, mana_cost=25.0, requires_line_of_sight=False)
# Storm Front: a wall rolling from you toward the aim (AirEntities).
behavior('A17', 'ground', [], {'shape': 'circle', 'reach': 7.0, 'radius': 0.5}, mana_cost=18.0, requires_line_of_sight=False)
# Pressure Lock: round you, within 2 tiles (AirEntities).
behavior('A18', 'self', [], {'shape': 'self_circle', 'radius': 2.0}, mana_cost=20.0)
# Sky Dancer: 10 s of flight (AirMove "sky").
behavior('A19', 'self', [], {'shape': 'none'}, mana_cost=15.0, on_gcd=False, max_range=0)
# Weightless: you and allies within 4 tiles glide 20 s.
behavior('A20', 'self', [], {'shape': 'none'}, mana_cost=25.0, max_range=0)
# Air Blade: a fast slicing gust (the sheet's projectile), cutting.
behavior('A22', 'skillshot', [DMG(1.0)], mana_cost=6.0, ranged=True)
print('ok')
