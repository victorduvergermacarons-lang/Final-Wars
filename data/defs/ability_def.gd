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
## Other abilities (by cooldown key) put on cooldown for that many seconds when this
## one is used: Fire Kick, the end of the Fire combo, locks Fire Punch and itself
## (2026-12-05, user: a pause after a full combo). Never shortens a longer cooldown.
@export var locks_cooldowns: Dictionary = {}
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
## The telegraph isn't drawn in red: the ability's own look shows the wait (the
## earth bench's Sinkhole rumble and Seismic Blast cracks).
@export var quiet_telegraph: bool = false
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
## On a controller, always aimed by hand with the right stick (hold, aim, let go),
## whatever the player's aim setting. From the sheet's Manual Aim column.
@export var manual_aim: bool = false
## Where it first goes on the ability wheel: an index in WHEEL_SLOTS (0 X attack,
## 1 Y ranged, 2 A dash / defense, 3 B the rest); -1 = by itself (weapon arts on X,
## the rest on B). From the sheet's Wheel Slot column.
@export var wheel_slot: int = -1
## Element points (2026-11-22, Air's wind charges, shown as dots over the hero): a
## hero using it gains one (up to CombatRules.element_points_max)…
@export var builds_points: bool = false
## …or spends them all: +point_damage_bonus damage and +1 knockback tile each, and
## a stun (point_stun) when full.
@export var spends_points: bool = false
## Held to charge (Raise Pillar): +1 terrain level per charge_seconds_per_level held,
## up to charge_max_extra extra levels.
@export var charge_max_extra: int = 0
@export var charge_seconds_per_level: float = 0.5
## Hitting your own raised terrain (a pillar) slides it this many tiles (Stone Fist).
@export var slides_pillar_tiles: int = 0
## The caster steps this far (tiles) toward the aim as it goes off (Fire Punch,
## Fire Kick), stopping at walls and units; it hits from where it started.
@export var lunge_tiles: float = 0.0
## A stance's ultimate (2026-11-22): it keeps its timing bar while combat is
## instant (CombatRules.action_combat), played with Space / R2.
@export var ultimate: bool = false
## A channel that lasts while its button is held (Fire Stream, Airflow, the
## Suffocate drain): kept while combat is instant; letting go ends it (cancel_cast).
@export var held: bool = false
## Casting it again while its buff is on the caster turns the buff off, free
## (Jet Propulsion, Air Scooter).
@export var toggle: bool = false
## A targeted hit then jumps to the nearest enemy not yet hit within chain_range
## tiles, up to chain_count more times (Lightning Bolt).
@export var chain_count: int = 0
@export var chain_range: float = 4.0
## A cone or rectangle that travels as a wave (Earthquake, earth bench): each unit
## it catches is hit wave_start seconds after the cast plus max(0, d - 1) /
## wave_speed (d its distance in tiles), if it is still in the shape then.
## wave_speed 0 = everyone at once.
@export var wave_start: float = 0.0
@export var wave_speed: float = 0.0


## Extra levels for holding its button seconds (0 if it isn't charged).
func charge_levels(seconds: float) -> int:
	if charge_max_extra <= 0 or charge_seconds_per_level <= 0.0:
		return 0
	return clampi(int(floor(seconds / charge_seconds_per_level)), 0, charge_max_extra)


## Copies of this ability at a smaller size, by size step (sized()).
var _sized := {}


## This ability with its area at `fraction` of full size (2026-11-22: a held
## ability let go early goes off where its growing area had got to). Lengths
## (cones, lines, projectiles, dashes, throws) and radii scale; a dash's distance
## too. Same id, cooldown, cost and damage. Itself at full size or without a hitbox.
func sized(fraction: float) -> AbilityDef:
	var f := snappedf(clampf(fraction, 0.05, 1.0), 0.05)
	if f >= 1.0 or hitbox == null:
		return self
	if _sized.has(f):
		return _sized[f]
	var a: AbilityDef = duplicate(false)
	var hb: HitboxDef = hitbox.duplicate()
	match hb.shape:
		HitboxDef.Shape.CONE:
			hb.reach *= f
			hb.angle = maxf(hb.angle * f, 20.0) # it widens as it grows
		HitboxDef.Shape.RECT, HitboxDef.Shape.PROJECTILE, HitboxDef.Shape.DASH:
			hb.reach *= f
		HitboxDef.Shape.CIRCLE, HitboxDef.Shape.SELF_CIRCLE:
			hb.radius *= f
		HitboxDef.Shape.LEAP:
			hb.reach *= f # a held leap goes further; its landing area stays (2026-11-29)
		HitboxDef.Shape.LOB:
			hb.reach *= f
			hb.radius = maxf(hb.radius * f, 0.3)
	hb.reach = maxf(hb.reach, hb.min_reach)
	if a.block_circle > 0.0:
		a.block_circle = maxf(block_circle * f, 0.5) # Inferno held (2026-11-30)
	a.hitbox = hb
	var effects: Array[AbilityEffect] = []
	for e in a.effects:
		if e != null and e.kind == AbilityEffect.Kind.DASH_TO:
			e = e.duplicate()
			e.base_amount *= f
		effects.append(e)
	a.effects = effects
	_sized[f] = a
	return a


const WHEEL_SLOTS := ["X", "Y", "A", "B"]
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
## Playtest 2026-12-08 (PT-49/50): an enemy's water attack drawn with a hero Water ability's
## look from the Water bench (W11 Water Jet, W06 Water Pulse, W17 Healing Rain; "" = none).
## Only the look: the hits are still this ability's own.
@export var water_look: StringName = &""
## How long that look lasts (seconds): a jet's flow, a rain cloud; 0 = the look's own.
@export var water_look_seconds: float = 0.0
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
## Its gameplay is run by the host's Air rules (AirHostRules / AirEntities: movement,
## areas that live on), not by `effects`, which may be empty (air physics, 2026-11-30).
@export var gameplay_by_rules: bool = false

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
## A self circle that is a square of tiles instead (Seismic Stomp, earth bench
## 2026-12-05: the 5 x 5 round the hero): units whose middle is within the hitbox's
## radius + half a tile along both grid axes.
@export var square_area: bool = false
## The self area's radius grows a tile from this much total Mastery in its tree
## (Seismic Stomp: 2 tiles, 3 at 1000). 0: never.
@export var radius_step_mastery: float = 0.0
## A projectile that bursts at the aimed point if it hits nothing first (Fireball).
@export var stops_at_aim: bool = false
## A delayed circle (telegraph_seconds) that hovers over its target, following it,
## and lands where the target is then (Boulder Crush, 2026-12-12): the target is
## the one cast at, else the enemy nearest the aimed point within 2 tiles.
@export var follows_target: bool = false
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
	if effects.is_empty() and implemented and not gameplay_by_rules:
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
