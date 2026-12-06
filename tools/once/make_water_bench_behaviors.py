#!/usr/bin/env python3
"""Writes the behavior files and buffs of the Water bench port's new and reworked abilities
(2026-12-06). Gameplay numbers: design/Water_Stance_Plan.xlsx and the approved decisions;
the abilities run by the water rules (WaterAbilities.BY_RULES) keep their hits here.
Run once from the repo root: python3 tools/once/make_water_bench_behaviors.py"""
import os

HEAD = '[gd_resource type="Resource" script_class="%s" format=3]\n\n'
EFF = 'res://data/defs/ability_effect.gd'
DEF = 'res://data/defs/ability_def.gd'
BUFF = 'res://data/defs/buff_def.gd'


def buff(name, **f):
    s = HEAD % 'BuffDef' + '[ext_resource type="Script" path="%s" id="1_buff"]\n\n[resource]\nscript = ExtResource("1_buff")\nid = &"%s"\n' % (BUFF, name)
    for k, v in f.items():
        s += '%s = %s\n' % (k, v)
    open('content/buffs/%s.tres' % name, 'w').write(s)


def ability(aid, effects=(), **f):
    s = HEAD % 'AbilityDef'
    s += '[ext_resource type="Script" path="%s" id="1_eff"]\n[ext_resource type="Script" path="%s" id="2_def"]\n' % (EFF, DEF)
    buffs = sorted({e['buff'] for e in effects if 'buff' in e})
    for i, b in enumerate(buffs):
        s += '[ext_resource type="Resource" path="res://content/buffs/%s.tres" id="b%d"]\n' % (b, i)
    s += '\n'
    for i, e in enumerate(effects):
        s += '[sub_resource type="Resource" id="eff_%d"]\nscript = ExtResource("1_eff")\n' % i
        for k, v in e.items():
            if k == 'buff':
                s += 'buff = ExtResource("b%d")\n' % buffs.index(v)
            else:
                s += '%s = %s\n' % (k, v)
        s += '\n'
    s += '[resource]\nscript = ExtResource("2_def")\nid = &"%s"\n' % aid
    for k, v in f.items():
        s += '%s = %s\n' % (k, v)
    s += 'effects = Array[ExtResource("1_eff")]([%s])\n' % ', '.join('SubResource("eff_%d")' % i for i in range(len(effects)))
    open('content/tree/behaviors/%s.tres' % aid, 'w').write(s)


def dmg(power, **x):
    d = {'damage_type': 1, 'base_amount': -1, 'sheet_scaling': 'true', 'power': power}
    d.update(x)
    return d


os.chdir(os.path.join(os.path.dirname(__file__), '..', '..'))
# Buffs.
buff('water_blessing', display_name='"Water Blessing"', duration_seconds=10.0)
buff('water_bloodbent', display_name='"Bloodbent"', duration_seconds=3.0, is_debuff='true', stuns='true')
buff('water_blood_slow', display_name='"Bloodbent"', duration_seconds=3.0, is_debuff='true', step_cooldown_multiplier=1.5)
buff('water_rain', display_name='"Healing Rain"', duration_seconds=10.0)
buff('water_arms', display_name='"Octopus Arms"', duration_seconds=120.0)
buff('water_extraction', display_name='"Life Extraction"', duration_seconds=3.0)
buff('ice_skating', display_name='"Ice Skating"', duration_seconds=600.0, step_cooldown_multiplier=0.8333, hover='true', mana_regen_percent=0.0)
# Water stance.
ability('W20', [dmg(0.8)], targeting=4, mana_cost=12.0)
ability('W11', [dmg(0.2, can_crit='false')], targeting=2, mana_cost=0.0, channel_seconds=4.0, held='true',
        channel_held='true', channel_follows_aim='true', channel_tick_seconds=0.25, channel_mana_per_second=4.0)
ability('W27', [{'kind': 13, 'applies': 1, 'base_amount': 3.0}], targeting=3, aim=1, max_range=3, mana_cost=6.0,
        water_cost=3, requires_line_of_sight='false')
ability('W28', [{'kind': 9, 'base_amount': -1, 'sheet_scaling': 'true', 'buff': 'water_blessing'}], targeting=4,
        mana_cost=15.0, water_whole_rope='true')
ability('W19', [dmg(0.3, can_crit='false')], targeting=1, max_range=6, mana_cost=15.0)
ability('W17', [{'kind': 1, 'base_amount': -1, 'sheet_scaling': 'true', 'power': 0.25}], targeting=4, mana_cost=15.0,
        water_cost=10)
# Ultimate (Blood) and Ice.
ability('W29', [dmg(0.0, can_crit='false')], targeting=4, mana_cost=30.0, ultimate='true')
ability('W30', [dmg(1.0)], targeting=2, mana_cost=3.0, water_cost=1)
ability('W31', [dmg(0.0, can_crit='false')], targeting=1, max_range=5, mana_cost=8.0, water_cost=4)
ability('W32', [dmg(0.15, can_crit='false')], targeting=2, mana_cost=0.0, channel_seconds=3.0, held='true',
        channel_held='true', channel_follows_aim='true', channel_tick_seconds=0.25, channel_mana_per_second=10.0)
ability('W33', [{'kind': 4, 'applies': 1, 'buff': 'ice_skating'}], targeting=4, mana_cost=0.0, toggle='true')
# The schemes (passives: no effects of their own; AbilityPower.scheme_multiplier).
ability('W21', [], targeting=4)
ability('W34', [], targeting=4)
print('written')
