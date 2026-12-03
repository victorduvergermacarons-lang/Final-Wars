class_name CombatRules
extends Resource

enum GrowthLimit {
	NONE, ## Full growth every level.
	CAP, ## Total growth per stat stops at growth_cap.
	DIMINISHING, ## Each level's gain × half_point / (half_point + growth so far).
}
## Global tunable constants. One instance lives in content/rules/.
## Later steps add combat math, growth, XP, regen and respawn settings here.

@export_group("Simulation")
## Fixed sim step (20 Hz).
@export var tick_seconds: float = 0.05
## A zone with no heroes in it sleeps after this long: only its clock runs, so
## timers (respawns, buffs, ground zones) still run out, but nothing acts until a
## hero comes back. The wait lets a fight that was just left settle first
## (enemies evade and walk home). Negative: zones never sleep.
@export var empty_zone_sleep_seconds: float = 30.0

@export_group("Movement")
## Free movement: speeds, acceleration, collisions, falls (content/rules/movement.tres).
@export var movement: MovementDef = MovementDef.new()
## Loot, boss rolls, binding, trading and duels (content/rules/party_play.tres).
@export var party_play: PartyPlayDef = PartyPlayDef.new()
## Unused since free movement (every unit moves with `movement`); kept so older
## rules files load.
@export var walk_tile_seconds: float = 0.4
## The Speed stat's cap on walking speed: at most base / min times the base pace
## (Mover.speed_of; 1.5 / 0.5 = ×3). Named after the old step cooldowns.
@export var combat_step_base_seconds: float = 1.5
## See combat_step_base_seconds.
@export var combat_step_min_seconds: float = 0.5
## Speed at which the step cooldown is halved (before the floor applies).
@export var speed_half_point: float = 100.0
## Game speed (a test setting: the Escape menu's Gameplay test tab). The whole
## simulation clock runs at this speed (World.time_scale), in and out of combat:
## walking, steps, cooldowns, wind-ups, projectiles, buffs, regen, respawns, AI.
## 2 = twice as fast, 0.1 = ten times slower.
@export_range(0.1, 2.0) var game_speed: float = 1.0
const GAME_SPEED_MIN := 0.1
const GAME_SPEED_MAX := 2.0

@export_group("Abilities")
@export var gcd_seconds: float = 1.0
## Walking while casting (a cast bar, wind-up, channel or timing bar) doesn't cancel
## it: the caster moves at this share of their speed, unless the ability sets its
## own (`AbilityDef.cast_move_speed`, the sheet's Cast Move Speed column).
@export var cast_move_speed_default: float = 0.3

@export_group("Timing bar")
## Off: heroes cast every ability straight away, without its bar (tests of
## ability effects use it).
@export var timing_bars_enabled: bool = true

@export_group("Time of day")
## Shifts every map's day and night cycle (0 to 1 of a day; the debug `time` command).
## Shared by every zone and sent to clients with each snapshot, so all players see
## the same hour (lighting prototype, 2026-11-30).
@export var day_offset: float = 0.0
## ≥ 0: the day stands still at this point of the cycle (screenshots); < 0: it runs.
@export var day_fixed: float = -1.0
## Temporary (2026-11-22, user request, the Hades-style test): heroes' abilities go off
## at once, with no timing bar, cast time, wind-up or channel, and a short global
## cooldown (action_gcd_seconds). On in default_rules.tres; tests run with it off
## (tests/pre_run.gd) unless they turn it on.
@export var action_combat: bool = false
@export var action_gcd_seconds: float = 0.25
## Every ability's mana cost (and a channel's mana per second) times this, applied
## to the content once at load (ContentDB). 0.25 in default_rules.tres (user,
## 2026-11-29: a quarter of the costs).
@export var mana_cost_scale: float = 1.0
## Element points (Air's wind charges; AbilityDef.builds_points / spends_points).
@export var element_points_max: int = 3
## Damage per point spent (+30% each).
@export var point_damage_bonus: float = 0.3
## Put on whatever a full spend knocks back.
@export var point_stun: BuffDef
## A slid pillar (AbilityDef.slides_pillar_tiles): seconds per tile, and the damage
## (physical, before defense) and knockback (tiles) for whoever it runs into.
@export var pillar_slide_tile_seconds: float = 0.06
@export var pillar_slide_damage: float = 20.0
@export var pillar_slide_knockback: int = 2


## The global cooldown an actor's abilities start.
func gcd_for(actor: Actor) -> float:
	return action_gcd_seconds if action_combat and actor is Hero else gcd_seconds
## Power of an ability whose timing bar was missed (pressed outside the green and
## yellow zones, or not at all). Green and yellow zones give full power; yellow also
## makes every hit a critical strike. See TimingBarDef.
@export var timing_miss_power: float = 0.7
## After the bar ends, the host waits this long for a press still on its way from
## a client before casting at miss power.
@export var timing_press_grace_seconds: float = 0.25

@export_group("Line of sight")
## An obstacle blocks only if it rises more than this many levels above the
## sight line (roughly: how tall actors are).
@export var los_height_tolerance: float = 1.0

@export_group("Hit and crit")
## Hit chance in percent = base + (Accuracy − Evasion) × per_point, clamped.
@export var base_hit_percent: float = 95.0
@export var hit_percent_per_point: float = 1.0
@export var min_hit_percent: float = 50.0
@export var max_hit_percent: float = 100.0
## Crit damage bonus every actor has before its Crit Damage stat (percent).
@export var base_crit_damage_percent: float = 50.0

@export_group("Mitigation")
## Damage reduction = Defense / (Defense + K).
@export var physical_defense_k: float = 100.0
@export var magical_defense_k: float = 100.0
## A damage effect that hits always deals at least this much.
@export var min_damage: float = 1.0

@export_group("Height")
## Damage bonus for ranged abilities per height level above the target (percent).
@export var high_ground_bonus_percent_per_level: float = 10.0

@export_group("Threat")
## Healing generates amount × this threat, split across the enemies fighting the
## healed target.
@export var heal_threat_multiplier: float = 0.5
## Taunt sets the caster's threat to the current top threat plus this percent.
@export var taunt_lead_percent: float = 10.0
## Overtaking aggro (WoW's 110% / 130%): another actor becomes an enemy's target only
## once their threat is above the target's × this percent, within melee range of the
## enemy (melee_overtake_range tiles, edge to edge) or farther away.
@export var melee_overtake_percent: float = 110.0
@export var ranged_overtake_percent: float = 130.0
@export var melee_overtake_range: float = 1.0
## Heroes' threat × (1 + Physical Defense / threat_def_divisor), at most
## max_def_threat_multiplier (current Physical Defense, buffs included; enemies don't
## have it). The per-effect threat_multiplier multiplies on top.
@export var threat_def_divisor: float = 40.0
@export var max_def_threat_multiplier: float = 3.0

@export_group("Combat state")
## Seconds after no enemy lists a hero before they leave combat.
@export var combat_exit_seconds: float = 0.0

@export_group("Regen")
## Percent of max per second.
@export var out_of_combat_hp_regen_percent: float = 2.0
@export var out_of_combat_mana_regen_percent: float = 2.0
@export var in_combat_hp_regen_percent: float = 0.0
@export var in_combat_mana_regen_percent: float = 0.5

@export_group("Death")
## HP and Mana fraction a released hero respawns with at the graveyard.
@export var release_fraction: float = 0.5
## HP and Mana fraction restored by a resurrection.
@export var resurrect_fraction: float = 0.3

@export_group("Progression")
## XP needed to go from level L to L+1 = this × L.
@export var xp_per_level_factor: float = 100.0
## Highest reachable level. 0 = no cap.
@export var max_level: int = 0
## Fraction of each equipped item's per-level growth gained on level-up.
@export var growth_fraction: float = 0.5
## Per-use tree Mastery only counts against enemies at most this many levels below
## the hero (any level above counts).
@export var mastery_level_window_below: int = 3

@export_group("Targeting")
## Network grace: a skillshot hits a unit that was on the tile at any moment in
## the last this-many seconds (the host resolves all hits).
@export var skillshot_grace_seconds: float = 0.1
## Dodge rule: a skillshot's travel time or a telegraph shorter than the step
## cooldown plus this reaction time can't really be dodged (debug warning).
@export var dodge_reaction_seconds: float = 0.3
## A knockback or pull that slams a unit into a wall, ledge or another unit deals
## this much physical damage (before Mastery and defense) when the ability sets no
## `impact_damage` of its own. The unit it hits takes it too, if hostile to the caster.
@export var collision_damage: float = 8.0

@export_group("Ability power")
## See AbilityPower. Each point of tree Mastery adds this fraction of power.
@export var mastery_power_per_point: float = 0.001
## Each point of tree Mastery lengthens durations by this fraction.
@export var mastery_duration_per_point: float = 0.0005
## Coefficient for each stat named in the sheet's Scales With column.
@export var sheet_stat_coefficient: float = 1.0
## Default base damage / heal of a tree ability effect, by tier 1..5.
@export var tier_damage_base: Array[float] = [10.0, 18.0, 30.0, 45.0, 65.0]
@export var tier_heal_base: Array[float] = [14.0, 24.0, 38.0, 55.0, 80.0]
@export var growth_limit: GrowthLimit = GrowthLimit.NONE
## CAP mode: maximum total growth per stat (0 = that stat is uncapped).
@export var growth_cap: StatBlock = StatBlock.new()
## DIMINISHING mode: growth at which gains are halved, per stat (0 = no falloff).
@export var growth_half_point: StatBlock = StatBlock.new()
## AP given on level-up to every ability taught by an equipped item.
@export var ap_per_level: int = 10
## Refill HP and Mana to full on level-up.
@export var refill_on_level_up: bool = true

@export_group("Economy")
## Vendors pay this fraction of an item's price when you sell it.
@export var vendor_sell_fraction: float = 0.25

@export_group("Flanking")
## Melee (FRONT/ARC) damage bonus when hitting a target from its side / from behind.
@export var flank_side_bonus_percent: float = 25.0
@export var flank_behind_bonus_percent: float = 50.0
## Melee attacks from directly behind can't miss.
@export var behind_never_misses: bool = true

@export_group("Party size")
## Enemies grow with the number of heroes in their zone (1-4): more health and
## harder hits, and a kill's XP grows the same, so each hero earns what a solo
## hero would. Elites (built for groups) and training dummies don't scale.
@export var party_scaling: bool = true
## Extra max HP per hero beyond the first (0.7: 1.7x for two, 3.1x for four).
@export var party_hp_per_extra_hero: float = 0.7
## Extra damage dealt per hero beyond the first (0.1: 1.3x for four).
@export var party_damage_per_extra_hero: float = 0.1
## The largest party scaled for.
@export var party_max_size: int = 4

@export_group("Water (waterbending)")
## A Water Pouch holds this many water points (2026-11-26).
@export var water_pouch_capacity: int = 200
## The Water stance 1 rope is this many points: forming it away from water takes
## them from the pouch, leaving the stance puts them back.
@export var water_rope_points: int = 24
## Within this many tiles of a water tile, water is unlimited: the rope forms from
## it and abilities spend nothing from the pouch.
@export var water_near_tiles: float = 3.0
## E fills the pouch within this many tiles of a water tile.
@export var water_fill_reach: float = 1.6

@export_group("Dungeons")
## The smallest party that may enter a dungeon.
@export var dungeon_min_party: int = 3
## The "testing" setting: a party of one may enter (on by default in debug builds,
## a toggle in the Escape menu's Gameplay test page).
@export var dungeon_testing: bool = false
## A dungeon copy nobody is in closes after this long (a new one opens next time).
@export var dungeon_close_seconds: float = 60.0
## After a party wipe (everyone inside dead), everyone stands up at the entrance this long after.
@export var wipe_respawn_seconds: float = 3.0

@export_group("XP by level")
## Each level the enemy is above you: +this percent XP, up to the cap.
@export var xp_bonus_percent_per_level_above: float = 10.0
@export var xp_bonus_cap_percent: float = 50.0
## Enemies this many levels below you (or more) start giving less XP…
@export var xp_penalty_from_levels_below: int = 3
## …losing this percent per level from there, down to the floor.
@export var xp_penalty_percent_per_level: float = 20.0
@export var xp_floor_percent: float = 20.0


## The smallest party allowed into a dungeon right now.
func min_dungeon_party() -> int:
	return 1 if dungeon_testing else dungeon_min_party


## Max HP multiplier for an enemy facing `heroes` heroes.
## `per_hero` overrides party_hp_per_extra_hero when >= 0 (EnemyDef.party_hp_per_hero).
func party_hp_multiplier(heroes: int, per_hero := -1.0) -> float:
	var each := per_hero if per_hero >= 0.0 else party_hp_per_extra_hero
	return 1.0 + each * (clampi(heroes, 1, party_max_size) - 1)


## Damage multiplier for an enemy facing `heroes` heroes.
func party_damage_multiplier(heroes: int) -> float:
	return 1.0 + party_damage_per_extra_hero * (clampi(heroes, 1, party_max_size) - 1)
