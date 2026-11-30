// One-off (2026-11-28), kept for the record: writes the behavior files and buffs
// of the two-stances-per-element kits and their ultimates (user brief). Run from
// the project folder: node tools/once/make_stance_behaviors.js
// Effect kinds, targeting and target numbers follow data/defs (AbilityEffect.Kind,
// AbilityDef.TargetingMode / TargetType, AbilityEffect.Applies).
const fs = require("fs");

const K = { DAMAGE: 0, HEAL: 1, TAUNT: 2, RESURRECT: 3, BUFF: 4, KNOCKBACK: 11, PULL: 12, DASH_TO: 13, LEAP: 14, TERRAIN: 16 };
const T = { TARGETED: 1, SKILLSHOT: 2, GROUND: 3, SELF: 4 };
const TT = { SELF: 0, ENEMY: 1, ALLY: 2, DEAD_ALLY: 3 };
const AP = { TARGETS: 0, CASTER: 1, AREA: 2 };

function val(v) {
  if (typeof v === "string") return v.startsWith("&") || v.startsWith("ExtResource") || v.startsWith("SubResource") ? v : JSON.stringify(v);
  if (typeof v === "boolean") return v ? "true" : "false";
  if (Number.isInteger(v)) return String(v);
  return String(v);
}
function props(o) {
  return Object.entries(o).map(([k, v]) => `${k} = ${val(v)}`).join("\n");
}

// ---- Buffs -------------------------------------------------------------------
function buff(id, fields, extra = "") {
  const head = `[gd_resource type="Resource" script_class="BuffDef" format=3]\n\n[ext_resource type="Script" path="res://data/defs/buff_def.gd" id="1_buff"]\n` + extra;
  fs.writeFileSync(`content/buffs/${id}.tres`, `${head}\n[resource]\nscript = ExtResource("1_buff")\n${props({ id: "&\"" + id + "\"", ...fields })}\n`);
}
buff("fire_breath", { display_name: "Fire Breath", duration_seconds: 15.0, damage_dealt_multiplier: 1.5, charges: 1 });
buff("jet_propulsion", { display_name: "Jet Propulsion", duration_seconds: 3600.0, step_cooldown_multiplier: 0.714, hover: true });
buff("air_scooter", { display_name: "Air Scooter", duration_seconds: 3600.0, step_cooldown_multiplier: 0.555, hover: true,
  ends_on_damage: true, point_every_seconds: 2.0 });
buff("unbreakable", { display_name: "Unbreakable", duration_seconds: 3.0, look: "&\"stone\"", reflect_fraction: 0.5,
  melee_only: false, immune: true });
buff("ice_prison_frozen", { display_name: "Frozen", duration_seconds: 3.0, is_debuff: true, stuns: true, damage_taken_multiplier: 1.25 });
buff("sinkhole_stuck", { display_name: "Stuck", duration_seconds: 2.0, roots: true, is_debuff: true });
buff("quake_slow", { display_name: "Shaken", duration_seconds: 3.0, step_cooldown_multiplier: 1.6, is_debuff: true });
buff("seismic_stun", { display_name: "Thrown off balance", duration_seconds: 2.0, is_debuff: true, stuns: true });
buff("suffocating", { display_name: "Suffocate", duration_seconds: 10.0 });
// The tornado's aura: every 0.5 s a 4-tile circle around the bearer pulls enemies 1
// tile in and deals a little damage.
buff("tornado", { display_name: "Tornado", duration_seconds: 5.0, aura_ability: "SubResource(\"aura\")", aura_tick_seconds: 0.5 },
  `[ext_resource type="Script" path="res://data/defs/ability_def.gd" id="2_def"]
[ext_resource type="Script" path="res://data/defs/ability_effect.gd" id="3_eff"]
[ext_resource type="Script" path="res://data/defs/hitbox_def.gd" id="4_hb"]

[sub_resource type="Resource" id="hb"]
script = ExtResource("4_hb")
shape = 7
radius = 4.0

[sub_resource type="Resource" id="pull"]
script = ExtResource("3_eff")
kind = 12
base_amount = 1.0

[sub_resource type="Resource" id="dmg"]
script = ExtResource("3_eff")
base_amount = 6.0
can_crit = false

[sub_resource type="Resource" id="aura"]
script = ExtResource("2_def")
id = &"A10_aura"
display_name = "Tornado"
tree = "Air"
tier = 3
max_range = 0
mana_cost = 0.0
on_gcd = false
requires_line_of_sight = false
targeting = 4
hitbox = SubResource("hb")
effects = Array[ExtResource("3_eff")]([SubResource("dmg"), SubResource("pull")])
`);

// ---- Abilities ---------------------------------------------------------------
// effects: [{kind, applies, power, buff (id), base, damage_type, lifesteal, along, duration}]
function ability(id, fields, effects) {
  const ext = [`[ext_resource type="Script" path="res://data/defs/ability_effect.gd" id="1_eff"]`,
    `[ext_resource type="Script" path="res://data/defs/ability_def.gd" id="2_def"]`];
  const buffs = [...new Set(effects.filter(e => e.buff).map(e => e.buff))];
  buffs.forEach((b, i) => ext.push(`[ext_resource type="Resource" path="res://content/buffs/${b}.tres" id="b${i}"]`));
  const subs = effects.map((e, i) => {
    const o = {};
    if (e.kind !== undefined && e.kind !== K.DAMAGE) o.kind = e.kind;
    if (e.applies) o.applies = e.applies;
    if (e.damage_type !== undefined) o.damage_type = e.damage_type;
    if (e.kind === undefined || e.kind === K.DAMAGE || e.kind === K.HEAL) { o.base_amount = -1.0; o.sheet_scaling = true; }
    if (e.base !== undefined) o.base_amount = e.base;
    if (e.buff) o.buff = `ExtResource("b${buffs.indexOf(e.buff)}")`;
    if (e.power !== undefined) o.power = e.power;
    if (e.lifesteal) o.lifesteal = e.lifesteal;
    if (e.along) o.push_along_cast = true;
    if (e.duration) o.duration_seconds = e.duration;
    return `[sub_resource type="Resource" id="eff_${i}"]\nscript = ExtResource("1_eff")\n${props(o)}\n`;
  });
  const list = `Array[ExtResource("1_eff")]([${effects.map((_, i) => `SubResource("eff_${i}")`).join(", ")}])`;
  const body = props({ id: `&"${id}"`, ...fields }) + `\neffects = ${list}`;
  fs.writeFileSync(`content/tree/behaviors/${id}.tres`,
    `[gd_resource type="Resource" script_class="AbilityDef" format=3]\n\n${ext.join("\n")}\n\n${subs.join("\n")}\n[resource]\nscript = ExtResource("2_def")\n${body}\n`);
}
const MAG = 1, PHYS = 0;

// Fire, stance 2 (Blaze)
ability("F04", { target: TT.SELF, max_range: 0, mana_cost: 0.0, on_gcd: false, targeting: T.SELF }, [{ kind: K.BUFF, buff: "fire_breath" }]);
ability("F11", { target: TT.SELF, max_range: 0, mana_cost: 10.0, on_gcd: false, targeting: T.SELF, toggle: true }, [{ kind: K.BUFF, buff: "jet_propulsion" }]);
ability("F12", { max_range: 5, mana_cost: 10.0, targeting: T.SKILLSHOT, channel_seconds: 4.0, channel_tick_seconds: 0.25, held: true },
  [{ damage_type: MAG, power: 0.3 }]);
ability("F17", { max_range: 7, mana_cost: 20.0, targeting: T.TARGETED, ultimate: true, chain_count: 5, chain_range: 4.0 },
  [{ damage_type: MAG, power: 1.5 }]);
// Fire, stance 1 ultimate
ability("F18", { max_range: 0, mana_cost: 20.0, targeting: T.SELF, ultimate: true }, [{ damage_type: MAG, power: 2.0 }]);
// Water and Ice ultimates
ability("W23", { target: TT.DEAD_ALLY, max_range: 0, mana_cost: 30.0, targeting: T.SELF, ultimate: true }, [{ kind: K.RESURRECT }]);
ability("W13", { max_range: 0, mana_cost: 20.0, targeting: T.SELF, ultimate: true },
  [{ damage_type: MAG, power: 0.6 }, { kind: K.BUFF, buff: "ice_prison_frozen" }]);
// Earth, stance 1 ultimate
ability("E10", { target: TT.SELF, max_range: 0, mana_cost: 15.0, targeting: T.SELF, ultimate: true }, [{ kind: K.BUFF, buff: "unbreakable" }]);
// Earth, stance 2 (Quake)
ability("E22", { max_range: 4, mana_cost: 8.0, targeting: T.GROUND, requires_line_of_sight: false },
  [{ kind: K.LEAP, applies: AP.CASTER }, { damage_type: PHYS, power: 1.2 }]);
ability("E06", { max_range: 3, mana_cost: 8.0, targeting: T.GROUND, requires_line_of_sight: false },
  [{ damage_type: PHYS, power: 0.4 }, { kind: K.BUFF, buff: "sinkhole_stuck" }, { kind: K.TERRAIN, applies: AP.AREA, base: -1.0, duration: 2.0 }]);
ability("E11", { max_range: 5, mana_cost: 10.0, targeting: T.SKILLSHOT },
  [{ damage_type: PHYS, power: 1.0 }, { kind: K.BUFF, buff: "quake_slow" }]);
ability("E20", { max_range: 4, mana_cost: 25.0, targeting: T.GROUND, area_radius: 1, requires_line_of_sight: false, ultimate: true },
  [{ kind: K.TERRAIN, applies: AP.AREA, base: 1.0, duration: 0.8 }, { damage_type: PHYS, power: 1.5 }, { kind: K.BUFF, buff: "seismic_stun" }]);
// Air, stance 1 ultimate
ability("A10", { target: TT.SELF, max_range: 0, mana_cost: 20.0, targeting: T.SELF, ultimate: true }, [{ kind: K.BUFF, buff: "tornado" }]);
// Air, stance 2 (Gale)
ability("A09", { target: TT.SELF, max_range: 0, mana_cost: 8.0, on_gcd: false, targeting: T.SELF, toggle: true }, [{ kind: K.BUFF, buff: "air_scooter" }]);
ability("A22", { max_range: 2, mana_cost: 0.0, targeting: T.SKILLSHOT }, [{ damage_type: PHYS, power: 0.35 }]);
ability("A23", { max_range: 4, mana_cost: 8.0, targeting: T.SKILLSHOT, channel_seconds: 4.0, channel_tick_seconds: 0.3, held: true },
  [{ damage_type: PHYS, power: 0.15 }, { kind: K.KNOCKBACK, base: 1.0, along: true }]);
ability("A13", { max_range: 0, mana_cost: 10.0, targeting: T.SELF },
  [{ damage_type: PHYS, power: 1.0 }, { kind: K.KNOCKBACK, base: 2.0 }]);
ability("A12", { target: TT.SELF, max_range: 0, mana_cost: 15.0, targeting: T.SELF, ultimate: true }, [{ kind: K.BUFF, buff: "suffocating" }]);
ability("A24", { max_range: 4, mana_cost: 0.0, targeting: T.TARGETED, channel_seconds: 10.0, channel_tick_seconds: 0.5, held: true },
  [{ damage_type: PHYS, power: 0.5, lifesteal: 1.0 }]);
console.log("written");
