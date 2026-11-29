class_name AbilityDef
extends Resource
## An ability a hero (via an item) or an enemy can use.
## Ranges are in tiles, measured as grid (Manhattan) distance.
##
## Shape decides where it lands:
## - TARGETED: on the chosen target (heals, resurrect; SELF target type = self).
## - FRONT: on whoever stands on the tiles straight ahead, min_range..max_range
##   (Strike, Bite). Empty tiles: it whiffs.
## - LINE: a projectile flying straight ahead up to max_range tiles; it stops at
##   the first actor it affects or at terrain too high to pass (Fireball).
## - ARC: the tile in front plus the tiles on either side of it (Cleave).
## - AROUND: every tile within max_range of the caster (Frost Nova, Rallying Roar);
##   for ALLY abilities this includes the caster.
## For FRONT, LINE, ARC and AROUND, `target` says who is affected (ENEMY or ALLY).

enum Shape {
	TARGETED,
	FRONT,
	LINE,
	ARC,
	AROUND,
}

enum TargetType {
	SELF,
	ENEMY,
	ALLY, ## Any living friendly actor, including self.
	DEAD_ALLY,
}

@export var id: StringName = &""
@export var display_name: String = ""
## Its icon (assets/icons/abilities/<ID>.png, 33x33; see Icons): tree abilities
## from the sheet's Icon column (TreeContent).
@export var icon: Texture2D
@export_multiline var description: String = ""
@export var shape: Shape = Shape.TARGETED
@export var target: TargetType = TargetType.ENEMY
@export var min_range: int = 0
@export var max_range: int = 1
@export var mana_cost: float = 0.0
## Water points a cast takes from the Water Pouch (none near water) and the Water
## stance 1 rope it needs (Water Whip 4; 2026-11-26).
@export var water_cost: int = 0
## Water physics (2026-11-28): the cast sends the whole stance water out (Water Whip,
## Healing Touch, Water Shield); `water_cost` is then the least it needs. What comes
## back depends on the ability (WorldSim "Water as a resource").
@export var water_whole_rope: bool = false
## What brings the water sent out (water_whole_rope) back:
## LOST: none of it; SECOND_PRESS: the share the second press decides (Water Whip,
## WaterBending.whip_share); UNUSED_HEAL: the share of the heal full health turned away
## (Healing Touch); SHIELD_LEFT: the share of the shield left when it ends, none if it
## breaks (Water Shield).
enum WaterBack { LOST, SECOND_PRESS, UNUSED_HEAL, SHIELD_LEFT }
@export var water_back: WaterBack = WaterBack.LOST
## A fixed time between the release and the hit (Healing Touch: the rope winds round
## the target for 1.2 s), instead of one from its art (`release_delay_from`).
@export var release_delay_fixed: float = 0.0
## Water drawn into the caster's pouch on each channel tick that lands (Leeching
## Tide: 4 per 0.5 s tick, 24 over its 3 s; capped by the pouch).
@export var water_per_tick: int = 0
@export var cooldown_seconds: float = 0.0
## Whether using it triggers (and is blocked by) the global cooldown.
@export var on_gcd: bool = true
## Abilities with the same group share one cooldown (e.g. all potions).
@export var cooldown_group: StringName = &""
## Ranged abilities can get the high-ground bonus.
@export var ranged: bool = false
@export var requires_line_of_sight: bool = true
## FRONT: only hits actors within this many height levels of the caster (-1 = any).
@export var max_height_difference: int = -1
## LINE: projectile speed in tiles per second (0 = hits instantly).
@export var projectile_speed: float = 0.0
@export var effects: Array[AbilityEffect] = []
## AP needed to master this ability. 0 = cannot be mastered (e.g. enemy attacks).
@export var ap_to_master: int = 0

@export_group("Targeting (Milestone 3)")
## LEGACY = the M1/M2 shapes above. The others follow the Milestone 3 targeting
## rules (CastResolver): TARGETED locks on a unit and can't miss; SKILLSHOT is aimed
## along a tile line; GROUND picks a tile (optionally telegraphed); SELF is
## centred on the caster. max_range is the range / line length.
enum TargetingMode { LEGACY, TARGETED, SKILLSHOT, GROUND, SELF }
@export var targeting: TargetingMode = TargetingMode.LEGACY
## SKILLSHOT: any-angle line toward the aim point, or snapped to 8 directions.
enum Aim { ANY_ANGLE, EIGHT_WAY }
@export var aim: Aim = Aim.ANY_ANGLE
## SKILLSHOT: LINE hits along a line; CONE hits a widening cone (8-way); ARC hits the
## tile in front and the two tiles beside it (a sweeping swipe, 8-way).
enum LineShape { LINE, CONE, ARC }
@export var line_shape: LineShape = LineShape.LINE
## SKILLSHOT: keeps going through units instead of stopping at the first one.
@export var pierce: bool = false
## A projectile that explodes where it stops (the first unit it hits, a blocker or
## the end of its flight): every affected unit within this many tiles of that point
## takes its effects, area effects on the tiles there (Fireball; 0 = no explosion).
@export var impact_radius: float = 0.0

# --- Stances (2026-11-23; from the sheet's Key column, set by TreeContent) ---
## The stance (1-5, = the tier) it is cast from; 0: not a stance ability (weapon arts,
## passives, enemy abilities; and Fire, which casts with no stance since 2026-11-28).
var stance: int = 0
## A channel that drains this much mana a second while it flows (stops when out), and
## follows the aim the caster sends meanwhile (`channel_aim` intents): Fire Stream.
@export var channel_mana_per_second := 0.0
## While channelling, its aim follows the caster's mouse (channel_aim intents).
@export var channel_follows_aim := false
## The channel runs while its key is held: letting go stops it (a cancel_cast intent).
@export var channel_held := false
## A mouse-aimed ability that goes at the selected enemy instead when one is in reach:
## aimed at it as it goes off (wherever it moved), hit, and its "first unit" effects
## land on it (Fire Whip, 2026-11-28). With no enemy selected, it follows the mouse.
@export var prefers_target := false
## The sheet's stance where the game ignores it (Fire: layout only).
var sheet_stance: int = 0
## Its branch key in that stance (1-4); 0 for an entry cast.
var branch_key: int = 0
## Cast on entering its stance (Seismic Stomp, Octopus Form; Fire Punch was until 2026-11-28).
var entry_cast: bool = false
## Always on once learned: never cast. A passive upgrade changes `upgrades`.
var passive: bool = false
var upgrades: StringName = &""
## A passive's Mastery steps (its strength goes up at each).
var mastery_levels: Array = []
## SKILLSHOT: lobbed instead of flying (e.g. Rock Throw): lands on the aimed tile
## after this many seconds, over obstacles; hits whoever is on it then.
@export var arc_seconds: float = 0.0
## TARGETED: after the caster's own effects (e.g. a Lunge dash) the target must be
## within this many tiles to be hit (-1 = max_range).
@export var hit_range: int = -1
## GROUND / SELF: square radius of the area (0 = the tile itself).
@export var area_radius: int = 0
## GROUND / SELF: a diamond instead of a square (diagonals count 2, like ranges):
## radius 1 is the centre and its four straight neighbours (Cinder Pounce).
@export var area_diamond: bool = false
## Enemy AI (GROUND): aim at the free tile beside the target, on the caster's
## side, instead of at the target's own tile (a pounce lands next to its prey).
@export var aim_beside_target: bool = false
## The view draws flames over the tiles it hits when it goes off (Sunfire Breath).
@export var flame_effect: bool = false
## GROUND: seconds the area is shown before it goes off (0 = at once).
@export var telegraph_seconds: float = 0.0
## Free movement: what it hits in continuous space (HitboxDef). Null = the old
## tile shapes above; a TILES hitbox still resolves on the tile grid.
@export var hitbox: HitboxDef
## The hitbox the design spreadsheet gives it (its Hitbox columns), ready for
## when the ability is switched to free-movement hitboxes (it becomes `hitbox`).
var sheet_hitbox: HitboxDef
## A big enemy attack players are meant to dodge by moving: debug builds warn at
## load when its warning time (wind-up, telegraph, flight) is too short for that.
@export var dodgeable: bool = false
## A guaranteed hit: never rolls Accuracy against Evasion, and once its cast starts
## the target can't escape it (range and line of sight aren't checked again), so it
## can't be sidestepped. Give it a cast time, so its bar warns the target. Only a
## stun or an interrupt stops it. (The Foreman's Hurled Sunstone.)
@export var locks_on: bool = false
## Cast time: resolves after this many seconds; moving, a stun or an interrupt
## cancels it (mana and cooldown are only spent when it goes off).
@export var cast_seconds: float = 0.0
## Wind-up: paid at once, resolves after this delay; the caster can't move
## meanwhile, but the target can step away (Smash 0.3 s).
@export var windup_seconds: float = 0.0
## Channel: paid at once, then resolves every channel_tick_seconds for this long;
## moving, a stun or an interrupt ends it.
@export var channel_seconds: float = 0.0
@export var channel_tick_seconds: float = 1.0
## Heroes only: a timing bar (right-click on its green / yellow zones, hold its
## blue ones) instead of going off at once; it replaces any cast time or wind-up.
## Like a cast time: the GCD at the start, mana and cooldown when it goes off;
## moving, a stun or an interrupt cancels it. Tree abilities get it from the
## spreadsheet's timing columns (TreeContent).
@export var timing_bar: TimingBarDef = null
## Where that timing design comes from: "manual" (the designer's), "generated"
## (an AI draft, not yet confirmed) or "none".
@export var timing_status: String = "none"
## Share of the caster's speed (0–1) while casting it (cast bar, wind-up, channel or
## timing bar): walking slows them to this instead of cancelling. < 0: the rules'
## default (CombatRules.cast_move_speed_default). Tree abilities take it from the
## sheet's Cast Move Speed (%) column.
@export var cast_move_speed: float = -1.0
## Charges: uses stored up to max (base + 1 per mastery_per_charge tree Mastery);
## each recharges in cooldown_seconds, one at a time. 0 = no charges.
@export var charges_base: int = 0
@export var mastery_per_charge: float = 0.0

@export_group("Animation and effects (2026-11-21)")
## Effect (FxDef id, content/effects/) played when it goes off, from the caster
## toward its target or aim ("" = none).
@export var fx_cast: StringName = &""
## Effect played where it lands (a lob's landing; "" = none).
@export var fx_land: StringName = &""
## Sprite of what it throws while it flies (a lob: the rock), and while it waits
## beside the caster during its bar ("" = drawn as before).
@export var fx_carried: StringName = &""
## Sprite of what it fires while it flies (a projectile), turned to its flight.
@export var fx_projectile: StringName = &""
## Held at the caster's hands while it casts (a cast bar, wind-up or timing bar).
@export var fx_hands: StringName = &""
## On each tile it affects: its ground zones while they last, its landing tiles once.
@export var fx_tiles: StringName = &""
## Around whoever has one of its buffs, while the buff lasts (BuffDef.fx).
@export var fx_held: StringName = &""
## A timing bar with no press goes off at the bar's end with the cursor's aim (the
## client presses for the player): Rock Throw throws itself.
@export var bar_goes_off_at_end: bool = false
## Where its release delay comes from (set at load, see release_delay_seconds):
## "anim" = the hero's animation's strike frame (Rock Throw: the rock leaves on
## earth_punch's strike), "fx" = fx_cast's hit frame (Water Whip: the lash's snap),
## "" = none.
@export var release_delay_from: String = ""
## Seconds between the release (the bar's last input: the animation and fx_cast
## start, for every player) and the ability going off. Set by ContentDB from the art.
var release_delay_seconds: float = 0.0

@export_group("Ability tree")
## Set for abilities from design/Ability_Tree.xlsx ("" = not a tree ability).
@export var tree: String = ""
@export var tier: int = 0
## Tree abilities without behavior data yet can't be learned or used.
@export var implemented: bool = true

# --- Fire physics (2026-11-28) ---
## Hit when a leap lands (Phoenix Kick), on everyone within `landing_radius` tiles of
## where the caster comes down; the leap's own time later.
@export var landing_ability: AbilityDef
@export var landing_radius: float = 1.5
## A leap's burning ground (Phoenix Kick, 2026-11-28): tiles along the leap and within
## landing_radius of where it lands burn this long, ticking landing_zone_ability each
## second on enemies there (as Flame Dash's trail). The zones are the ability's own, so its
## fire look lays its fuel on them.
@export var landing_zone_ability: AbilityDef
@export var landing_zone_seconds := 0.0
## An area of half-tile blocks (Inferno): every tile with a block whose centre is within
## this many tiles of the aimed point burns, as the look draws it. 0: not used.
@export var block_circle: float = 0.0
## A line's reach grows with Fire Mastery like the flame's look (Fire Stream): from x at
## none to y at the limit, by Mastery / (180 + Mastery). (0, 0): the hitbox's range.
@export var reach_by_mastery := Vector2.ZERO
## A projectile that bursts at the aimed point if it hits nothing first (Fireball).
@export var stops_at_aim: bool = false
## The spreadsheet row (see AbilityTreeData): prerequisites, Mastery values, texts.
var sheet: Dictionary = {}


## Tiles this ability can carry its caster (dashes, charges, leaps), at most.
func moves_caster_tiles() -> int:
	var n := 0
	for e in effects:
		if e.applies != AbilityEffect.Applies.CASTER:
			continue
		match e.kind:
			AbilityEffect.Kind.DASH, AbilityEffect.Kind.DASH_TO, AbilityEffect.Kind.CHARGE_THROUGH:
				n = maxi(n, int(e.base_amount))
			AbilityEffect.Kind.LEAP, AbilityEffect.Kind.BLINK:
				n = maxi(n, max_range)
	return n


## Spells are blocked by silence: element abilities, and other abilities that heal
## or deal magical damage. Weapon arts and physical attacks still work.
func is_spell() -> bool:
	if is_tree_ability():
		return not needs_weapon()
	for e in effects:
		if e != null and (e.kind == AbilityEffect.Kind.HEAL or e.kind == AbilityEffect.Kind.HEAL_OVER_TIME \
				or (e.kind == AbilityEffect.Kind.DAMAGE and e.damage_type == AbilityEffect.DamageType.MAGICAL)):
			return true
	return false


func is_tree_ability() -> bool:
	return tree != ""


## Element (scroll) trees work without a weapon; weapon arts need one.
func needs_weapon() -> bool:
	return tree == "Sword" or tree == "Bow" or tree == "Hammer"


## Returns a list of problems; empty when the definition is usable.
func validate() -> PackedStringArray:
	var errors: PackedStringArray = []
	if id == &"":
		errors.append("ability has no id")
	if min_range < 0 or max_range < min_range:
		errors.append("%s: invalid range %d..%d" % [id, min_range, max_range])
	if mana_cost < 0.0 or cooldown_seconds < 0.0:
		errors.append("%s: negative cost or cooldown" % id)
	if effects.is_empty() and implemented:
		errors.append("%s: no effects" % id)
	if shape != Shape.TARGETED and target != TargetType.ENEMY and target != TargetType.ALLY:
		errors.append("%s: FRONT/LINE abilities must affect ENEMY or ALLY" % id)
	if (shape == Shape.FRONT or shape == Shape.AROUND) and max_range < 1:
		errors.append("%s: FRONT/AROUND need max_range >= 1" % id)
	if ap_to_master < 0:
		errors.append("%s: negative ap_to_master" % id)
	return errors


## The key its cooldown is tracked under: the group if it has one, else its id.
func cooldown_key() -> StringName:
	return cooldown_group if cooldown_group != &"" else id


## Melee shapes get flanking bonuses.
func is_melee() -> bool:
	if targeting == TargetingMode.TARGETED:
		return max_range <= 1 and target == TargetType.ENEMY
	return targeting == TargetingMode.LEGACY and (shape == Shape.FRONT or shape == Shape.ARC)


## True when it resolves in continuous space (a hitbox that isn't on the grid).
func uses_hitbox() -> bool:
	return hitbox != null and not hitbox.on_grid()
