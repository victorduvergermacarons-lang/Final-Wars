class_name Enemy
extends Actor
## A spawned enemy. EnemyBrain drives its state machine.

enum State {
	IDLE, ## Waiting at its spawn point for a hero to come close.
	COMBAT, ## Chasing and attacking the top of its threat table.
	EVADING, ## Leashed: walking home, untargetable.
	DEAD, ## Waiting to respawn.
}

var def: EnemyDef
var spawn_tile := Vector2i.ZERO
## Leash anchor: where it was when it aggroed (its spawn tile unless patrolling).
var home_tile := Vector2i.ZERO
## Patrol waypoints (empty = none) and the index of the next one.
var patrol: Array[Vector2i] = []
var patrol_index: int = 0
var state: State = State.IDLE
var respawn_at: float = 0.0
## When it last used an ability, or aggroed (FLANKER patience).
var last_attack_at: float = 0.0
## Animated creatures stay put until their attack's recovery frames have played.
var busy_until: float = 0.0
## No chase path was found: it doesn't search again before this time.
var chase_retry_at: float = 0.0
## Called into this fight by a pack howl (so it doesn't howl itself).
var called_by_pack := false
## When it last died (host time; clients play the death animation from it).
var died_at: float = -1.0
## Its level: the type's level, unless spawned at another one (debug console).
var level: int = 1
## Removed when it dies instead of respawning (debug spawns).
var temporary := false
## Seconds from death to respawn for this one (< 0 = its type's respawn_seconds).
var respawn_seconds := -1.0
## EnemySpawn.once: the world flag its death sets ("" = it respawns as usual).
var once_flag := ""
## Wandering (EnemyDef.wander_radius): it grazes until this time, then walks to
## `wander_goal`; < 0 = not rolled yet.
var wander_at := -1.0
var wander_goal := Vector2i(-1, -1)
## Takes no damage (a boss's heart before its last phase).
var invulnerable := false
## Can't be brought below this much health (a boss its heart keeps alive); 0 = none.
var min_hp := 0.0
## The party size it is scaled for (CombatRules "Party size"): its max HP, its
## damage and its kill XP grow with it.
var party_size := 1
var damage_scale := 1.0
## Burrowing (EnemyDef.emerge_ability): &"" on the surface, &"dive" going down,
## &"under" tunnelling (untargetable), &"emerge" coming up. burrow_at: when the
## phase began; emerge_show_at: when its emerge animation starts (host times, in
## snapshots). burrow_ready_at: when it may dive again. tunnel_last: the last tile
## it dug under (a "tunnel" event each new tile).
var burrow_phase: StringName = &""
var burrow_at := 0.0
var emerge_show_at := 0.0
var burrow_ready_at := 0.0
var tunnel_last := Vector2i(-9999, -9999)
## EnemyDef.summon_enemy: when it calls its next ones, and those still out.
var summon_at := -1.0
var summoned: Array[int] = []
## A boss waiting to be woken (BossEncounterDef.dormant): drawn as rubble until a
## hero comes close or hits it; woke_at = when it rose (host time; -1 = never).
var dormant := false
var woke_at := -1.0


## Flying and not knocked down (EnemyDef.grounded_buff).
func airborne(now: float) -> bool:
	return def.flying and not (def.grounded_buff != null and buffs.has(def.grounded_buff.id, now))


## Wall rise it can fly over right now (-1: walks like everyone else).
func fly_rise(now: float) -> int:
	return def.fly_over_levels if airborne(now) else -1


func respawn_delay() -> float:
	return respawn_seconds if respawn_seconds >= 0.0 else def.respawn_seconds


func _init(p_id: int = 0, p_def: EnemyDef = null, p_spawn: Vector2i = Vector2i.ZERO) -> void:
	def = p_def if p_def != null else EnemyDef.new()
	super(p_id, Team.ENEMIES, def.stats.copy())
	display_name = def.display_name
	level = def.level
	weight = def.weight
	footprint = def.footprint.duplicate() if not def.footprint.is_empty() else footprint
	spawn_tile = p_spawn
	home_tile = p_spawn
	move.place(p_spawn)
	move.radius = def.collider_radius
	# Free movement (phase 5): enemies walk like heroes; immobile ones and dummies stand.
	move.free = not def.immobile and not def.rooted and not def.training_dummy


func base_move_speed(rules: CombatRules) -> float:
	return def.move_speed if def.move_speed > 0.0 else rules.movement.walk_speed


## Whether it grows with the party (elites are built for groups; dummies never change).
func scales_with_party() -> bool:
	return (not def.elite or def.dungeon_boss) and not def.training_dummy


## Scales it for `heroes` heroes: max HP from its type's, keeping the share of
## health it has; harder hits. Called while it isn't fighting.
func set_party_size(heroes: int, rules: CombatRules) -> void:
	var n := clampi(heroes, 1, rules.party_max_size) if rules.party_scaling and scales_with_party() else 1
	if n == party_size:
		return
	var share := hp / maxf(stats.hp, 1.0)
	party_size = n
	stats.hp = roundf(def.stats.hp * rules.party_hp_multiplier(n, def.party_hp_per_hero))
	damage_scale = rules.party_damage_multiplier(n)
	if alive:
		hp = maxf(roundf(stats.hp * share), 1.0)


## Keeps the threat table so WorldSim can split XP; WorldSim clears it after.
func die() -> void:
	super()
	state = State.DEAD
	evading = false
	burrow_phase = &""


## Back to full strength at the spawn point.
func reset_at_spawn() -> void:
	alive = true
	hp = stats.hp
	mana = stats.mana
	state = State.IDLE
	evading = false
	burrow_phase = &""
	burrow_ready_at = 0.0
	summon_at = -1.0
	called_by_pack = false
	threat.clear()
	buffs.clear()
	last_attack_at = 0.0
	home_tile = spawn_tile
	patrol_index = 0
	wander_at = -1.0
	wander_goal = Vector2i(-1, -1)
	cooldowns = Cooldowns.new()
	move.place(spawn_tile)
	Navigator.stop(self)
