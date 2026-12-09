class_name EnemyDef
extends Resource
## An enemy type. Radii are in tiles (grid distance).

enum Behavior {
	MELEE, ## Chases its target and attacks when in reach (Wolf, Brute).
	KITER, ## Keeps its distance, lines up ranged shots, backs off when approached (Shaman).
	FLANKER, ## Circles to the target's side or back before attacking (Skirmisher).
}

@export var id: StringName = &""
@export var display_name: String = ""
@export var level: int = 1
@export var behavior: Behavior = Behavior.MELEE
## KITER: steps away when a hero is this close or closer.
@export var keep_away_distance: int = 2
@export var stats: StatBlock = StatBlock.new()
@export var abilities: Array[AbilityDef] = []
## Distance at which the enemy notices a hero and aggros.
@export var aggro_radius: int = 4
## Distance from its spawn point at which it gives up and walks home (every
## enemy's was raised x1.8 on 2026-11-19, user request).
@export var leash_radius: int = 18
## Unused since free movement (the old seconds per tile in combat; `move_speed`
## replaced it). Kept so older content files load.
@export var combat_step_seconds: float = 0.0
## How far behind reality this enemy perceives heroes' positions (seconds), for
## aggro, chasing and aiming. Lets a hero sidestep an attack. 0 = no delay.
@export var reaction_seconds: float = 0.0
@export var xp_reward: int = 10
## AP given per kill to each participant's equipped-item abilities.
@export var ap_reward: int = 0
## Personal loot each participant rolls.
@export var loot: LootTable
@export var respawn_seconds: float = 120.0
## Elites are shown bigger with a gold outline and "Elite" on their name.
@export var elite: bool = false
## A training dummy (practice target): never moves, turns or attacks, can't be
## knocked back or pulled, gives no Mastery, and drops a hero from its threat list
## once they are past its leash radius (so their combat ends). In the testing
## grounds it stands by the entrance instead of getting a pen. Drawn as a mannequin.
@export var training_dummy: bool = false
## Never moves, turns or attacks by itself (a boss's heart: its encounter drives it).
@export var immobile: bool = false
## Never moves but fights on its own (a hornet nest): it aggroes, strikes what comes
## within reach and calls its summons. (`immobile` ones wait for their encounter.)
@export var rooted: bool = false
## A dungeon boss: scales with the party like any enemy, although elite.
@export var dungeon_boss: bool = false
## Extra max HP per hero beyond the first, for this enemy only (a boss built for
## groups grows less than the rule, since a party's damage doesn't grow as fast as
## its size); < 0 = CombatRules.party_hp_per_extra_hero.
@export var party_hp_per_hero: float = -1.0
## Placeholder look until it has art.
enum Look { DIAMOND, CRYSTAL }
@export var look: Look = Look.DIAMOND
## How far knockbacks and pulls move it (Weight.adjust).
@export var weight: Weight.Id = Weight.Id.MEDIUM
## Played once when the enemy first starts fighting (spotting a hero or being
## hit); it stands still while it plays. Enemies a howl calls in don't howl.
@export var howl_ability: AbilityDef
## CALL_PACK: idle enemies of this kind within this many tiles join the fight.
@export var pack_call_radius: int = 0
## Passive: each tile it leaves while fighting gets this ability's AREA effects
## (Salamander Hound's Ember Trail: a short burning ground zone). null = none.
@export var trail_ability: AbilityDef
## The tiles its body covers, as offsets from its tile (empty = just its tile). A
## large body is hit on, blocks movement on and is reached through every one of
## them; it can't be knocked back. Sunscale Drake: a plus of 5.
@export var footprint: Array[Vector2i] = []
## Body radius for free movement and hit tests (tiles). The drake's 5-tile plus
## is one circle of about 1.35.
@export var collider_radius: float = 0.35
## Speed in tiles per second (free movement); 0 = the hero walk speed.
@export var move_speed: float = 0.0
## Flies (Sunscale Drake): crosses any walkable tile whatever its height, and
## walls, water and other unwalkable tiles up to `fly_over_levels` above it (never
## tall props); ground zones (burning ground) don't touch it while airborne.
@export var flying: bool = false
@export var fly_over_levels: int = 1
## Airborne passive: a knockback from an ability of this tree ("Air") applies
## `grounded_buff` (e.g. stunned and taking more damage), whatever its weight.
@export var grounded_by_tree: String = ""
@export var grounded_buff: BuffDef
## Enrage: below this fraction of its max HP it gains `enrage_buff` (0 = never).
@export var enrage_below: float = 0.0
@export var enrage_buff: BuffDef
## Animated sprite art (null: drawn as a placeholder diamond). Its frame rates
## also time the attacks it lists (see CreatureArtDef.timed_abilities).
@export var art: CreatureArtDef
## Neutral (the stag): never aggros on a hero coming close and isn't counted as a
## foe nearby (wolf pack calls, Tab targeting); it fights only once something
## damages it, and only that one, then goes back to being neutral when it resets.
@export var neutral: bool = false
## Idle without a patrol route: wanders to random walkable tiles within this many
## tiles of its spawn, at a walk, and grazes (idles) for a random
## graze_seconds_min..max between walks; 0 = stands still. Each one rolls its own.
@export var wander_radius: int = 0
@export var graze_seconds_min: float = 4.0
@export var graze_seconds_max: float = 10.0
## Seconds per tile while walking a patrol route (see EnemySpawn.patrol).
@export var patrol_step_seconds: float = 1.0

@export_group("Burrowing (wyrms)")
## Set = it burrows (Burrowing Wyrm): when its target is farther than
## burrow_min_distance and burrowing is off cooldown, it dives (dive_seconds,
## its burrow animation), tunnels toward the target underground (untargetable, at
## tunnel_speed tiles/s, for at most tunnel_max_seconds), then casts this under it
## (a telegraphed circle) and comes up there. Its tile is thrown up emerge_levels
## for emerge_raise_seconds as it bursts out.
@export var emerge_ability: AbilityDef
@export var burrow_cooldown: float = 8.0
@export var burrow_min_distance: float = 2.5
@export var dive_seconds: float = 1.0
@export var tunnel_speed: float = 4.0
@export var tunnel_max_seconds: float = 4.0
## The emerge animation: it starts emerge_lead seconds before the hit lands (the
## frame it breaks the surface) and lasts emerge_seconds.
@export var emerge_lead: float = 0.4
@export var emerge_seconds: float = 1.4
@export var emerge_levels: int = 1
@export var emerge_raise_seconds: float = 15.0
## Set = it never walks on the surface (the wyrms, playtest 2026-12-08: the art
## lives in its mound): up top it only strikes what is in reach, and it moves only
## by tunnelling (to its target, and home after a fight).
@export var moves_only_underground: bool = false

@export_group("Summons")
## In a fight it calls summon_count of these every summon_every seconds (the
## first after half that), at most summon_max alive at once. Summons are
## temporary: they don't respawn, and die with it.
@export var summon_enemy: EnemyDef
@export var summon_every: float = 12.0
@export var summon_count: int = 2
@export var summon_max: int = 4
## Splits into `split_count` of these when it dies (the Mire Slime); they never
## come back and start in the fight against whoever fought it.
@export var split_into: EnemyDef
@export var split_count: int = 0
