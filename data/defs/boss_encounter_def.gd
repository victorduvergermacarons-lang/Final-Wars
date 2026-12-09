class_name BossEncounterDef
extends Resource
## A dungeon boss fight in phases, as data (BossEncounter runs it). The boss is an
## ordinary enemy spawn of the zone, found by its type (Act I rework, 2026-12-09:
## the Earth Golem; the Foreman's heart and greyed ground are gone).
## - dormant: it lies as rubble until a hero comes within its aggro radius or hits
##   it, then rises (its spawn animation, wake_seconds) before it fights.
## - Patience: every patience_every seconds of the fight it turns to still stone for
##   patience_buff's duration (stunned, takes less damage, throws melee back).
## - Phase 2 below phase_at[0] of its health: adds climb out of the floor cracks
##   (crack_tiles) every add_every[phase - 1] seconds.
## - Phase 3 below phase_at[1]: enrage_buff for the rest of the fight.
## - Its own moves the encounter decides: stomp_ability when stomp_crowd or more
##   heroes are within stomp_radius; an earth wall (wall_levels high, 3 wide, for
##   wall_seconds) between it and a hero farther than wall_min_distance.
## A party wipe sends it back to the start of its current phase. Killing it ends
## the fight; victory_npc comes in at victory_tile.

@export var boss: EnemyDef
@export var dormant: bool = true
@export var wake_seconds: float = 1.5
@export var patience_buff: BuffDef
@export var patience_every: float = 20.0
## Boss health fractions where phases 2 and 3 begin.
@export var phase_at: Array[float] = [0.6, 0.25]
@export var adds: EnemyDef
## Seconds between adds, per phase (0 = none); adds per call, per phase; at most
## max_adds alive at once.
@export var add_every: Array[float] = [0.0, 12.0, 0.0]
@export var adds_per_call: Array[int] = [0, 2, 0]
@export var max_adds: int = 4
## Floor cracks the adds climb out of.
@export var crack_tiles: Array[Vector2i] = []
@export var enrage_buff: BuffDef
@export var stomp_ability: AbilityDef
@export var stomp_radius: float = 2.2
@export var stomp_crowd: int = 2
@export var stomp_cooldown: float = 10.0
@export var wall_min_distance: float = 4.0
@export var wall_cooldown: float = 14.0
@export var wall_levels: int = 2
@export var wall_seconds: float = 8.0
## Who comes in once it falls (an NPC placed at victory_tile).
@export var victory_npc: NpcDef
@export var victory_tile: Vector2i = Vector2i.ZERO


func phase_start(phase: int) -> float:
	return 1.0 if phase <= 1 else phase_at[clampi(phase - 2, 0, phase_at.size() - 1)]


func for_phase(list: Array, phase: int, fallback = 0):
	return list[clampi(phase - 1, 0, list.size() - 1)] if not list.is_empty() else fallback
