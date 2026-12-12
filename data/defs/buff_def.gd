class_name BuffDef
extends Resource
## A timed effect on an actor, e.g. Block: Physical Defense × 2.
## Re-applying an active buff refreshes its duration; it does not stack.

@export var id: StringName = &""
@export var display_name: String = ""
@export var duration_seconds: float = 5.0
## A look the hero wears while it lasts (CreatureArtDef.looks, e.g. &"stone": the
## sprite tinted grey-stone by a shader; "" = none).
@export var look: StringName = &""
## An effect (FxDef id) held around the unit while it lasts (Water Shield's bubble);
## set from its ability's `fx_held` at load when empty.
@export var fx: StringName = &""
## A look drawn in code around the unit while it lasts ("flames": Scorch's small
## orange flames, until its own art is approved).
@export var code_fx: String = ""
## A shield buff: used by the one who put it on, on every enemy within
## `break_radius` tiles of the shielded unit when the shield is used up (Water
## Shield splashes). Not when it runs out of time.
@export var break_ability: AbilityDef
@export var break_radius: float = 1.5
## Its icon on unit frames (with `icon_text` beside it, e.g. "+15%").
@export var icon: Texture2D
@export var icon_text: String = ""
## The hero animation played once when it ends (e.g. "stone_shatter"; "" = none).
@export var end_anim: String = ""
@export var modifiers: Array[StatModifier] = []
## Stacks (2026-11-22, Stone Skin): each application adds one, up to max_stacks, and
## refreshes the duration; the modifiers count stacks / max_stacks of themselves
## (1/3, 2/3, 3/3). 0 or 1: no stacking.
@export var max_stacks: int = 0
## Movement: multiplies the step cooldown (2.0 = half speed). 1.0 = no change.
@export var step_cooldown_multiplier: float = 1.0
## Can't step at all while active (still can turn and use abilities).
@export var roots: bool = false
## Heal-over-time buffs heal every this many seconds.
@export var tick_seconds: float = 1.0
## Restores this % of max Mana per second while active (Sun Warrior's Breath: 1 for 10 s).
@export var mana_regen_percent: float = 0.0
## Shown on the target's frame; harmful effects (slows, roots) are debuffs.
@export var is_debuff: bool = false

@export_group("Crowd control")
## No stepping and no abilities.
@export var stuns: bool = false
## Gliding (Air Step, stance rework): the unit crosses gaps (holes in the map) at
## the height it left from, and drops from any height without falling.
@export var glides: bool = false
## Flies while it lasts (Jet Propulsion): crosses any walkable tile whatever its height,
## and walls, hedges and water up to a level above, like the Sunscale Drake; lands on the
## nearest walkable tile when it ends.
@export var flies: bool = false
## A damage over time that grows tick by tick (Overheat: stacks once a second): tick k of
## n deals 2k / (n + 1) of an even tick, so the total is unchanged.
@export var ramps: bool = false
## Used on the owner's position by whoever applied the buff when it runs out (not when
## dispelled or on death): Overheat's burst on every tile within 1 of the target.
@export var end_ability: AbilityDef
@export var end_radius: float = 1.5
## No spells (element abilities, heals, magical attacks); weapon arts still work.
@export var silences: bool = false
## Like a stun, but any damage wakes the unit up.
@export var sleeps: bool = false

@export_group("Modifiers")
## Ability cooldowns and the GCD are multiplied by this when triggered (Haste 0.75).
@export var cooldown_multiplier: float = 1.0
## Limits cooldown_multiplier to one ability tree's cooldowns, and leaves the GCD alone
## (Solar Zenith: Fire cooldowns halved). "" = every cooldown and the GCD.
@export var cooldown_tree: String = ""
## These abilities have no cooldown while the buff lasts (2026-12-06: Suffocate in the
## Suffocation state, chained press after press).
@export var free_abilities: Array[StringName] = []
## Damage the owner deals × this (only abilities of `affects_tree`, if set).
@export var damage_dealt_multiplier: float = 1.0
## Damage the owner takes × this.
@export var damage_taken_multiplier: float = 1.0
## Limits damage_dealt_multiplier (and charge use) to one ability tree ("" = all).
@export var affects_tree: String = ""
## Uses before it ends (0 = lasts its whole duration): each qualifying ability
## cast (Kindle: next 3 fire abilities).
@export var charges: int = 0
## Ground zones the bearer makes last this many seconds longer (Molten Fury).
@export var zone_seconds_bonus: float = 0.0

@export_group("Counters")
## Fraction of incoming damage dealt back to the attacker.
@export var reflect_fraction: float = 0.0
## Incoming hits are negated completely (uses a charge each, if charges > 0).
@export var negate_hits: bool = false
## Used on the attacker for free when the owner is hit.
@export var counter_ability: AbilityDef
## Negate / counter only melee hits.
@export var melee_only: bool = true
## No damage reaches the bearer (counters such as reflect_fraction still answer the
## hit, from the damage it would have taken): Unbreakable Defense.
@export var immune: bool = false
## Reflect (reflect_fraction) only while the bearer holds a shield of this buff
## (Earth Shield, 2026-12-12: attackers are hurt while a stone shield holds).
@export var reflect_while_shield: StringName = &""

@export_group("Stone shields (2026-12-12)")
## Each application adds its shield to what is left (up to max_stacks shields),
## instead of replacing it; the stacks shown follow the shield left (Stone Skin).
@export var shield_stacks: bool = false
## An enemy whose hit lands on this buff's shield is taunted onto the bearer for
## this long (refreshed by every such hit); 0 = no taunt.
@export var shield_taunt_seconds: float = 0.0

@export_group("Stance moves (2026-11-22)")
## The bearer glides over water and holes in the map (Jet Propulsion, Air
## Scooter), keeping its height over them.
@export var hover: bool = false
## Ends as soon as the bearer takes damage (Air Scooter).
@export var ends_on_damage: bool = false
## The bearer gains an element point (Air's wind charges) every this many seconds; 0 = none.
@export var point_every_seconds: float = 0.0
## The bearer uses this ability for free every aura_tick_seconds while the buff lasts,
## centred on itself (Tornado: pulls and hurts enemies around it).
@export var aura_ability: AbilityDef
@export var aura_tick_seconds: float = 0.5
