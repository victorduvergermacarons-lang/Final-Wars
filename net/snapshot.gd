class_name Snapshot
extends RefCounted
## World state as plain data, sent from the host to each client every tick.
## Content (items, abilities, enemy types, buffs) is referenced by id only.
## Each client gets its own copy: other heroes' bags, gold, AP and quests stay
## private; only the viewer's own hero carries a "private" block.

const KIND_HERO := 0
const KIND_ENEMY := 1
const KIND_NPC := 2


static func capture(world: WorldSim, viewer_id: int) -> Dictionary:
	var actors: Array = []
	for hero in world.heroes():
		var d := _actor(hero)
		d.kind = KIND_HERO
		d.level = hero.level
		d.element = String(hero.element)
		d.opening = hero.opening
		d.stance = [hero.stance_tree, hero.stance, hero.stance_at]
		d.stance_water = hero.stance_water
		if not hero.air_move.is_empty():
			d.air_move = hero.air_move
		if not hero.water_out.is_empty(): # every player keeps drawing the water that is out
			d.water_out = {"ability": hero.water_out.ability, "at": hero.water_out.at}
		if not hero.shield_out.is_empty(): # Water Shield's rope: on whom, how much is left
			d.shield_out = {"target": hero.shield_out.target, "at": hero.shield_out.at,
					"left": float(hero.shield_out.get("left", 1.0)), "points": hero.shield_out.points}
		var eq := {}
		var equipment := hero.equipment()
		for slot in equipment:
			eq[int(slot)] = equipment[slot].id
		d.eq = eq
		d.points = hero.element_points
		d.anim = {"died": hero.anim.died, "down": hero.anim.down, "up": hero.anim.up,
				"hit": hero.anim.hit, "act": String(hero.anim.act), "act_at": hero.anim.act_at,
				"buff_end": hero.anim.buff_end, "buff_end_anim": hero.anim.buff_end_anim,
				"hold": String(hero.anim.get("hold", &"")), "hold_at": hero.anim.get("hold_at", Hero.NEVER)}
		if hero.id == viewer_id:
			d.private = {
				"xp": hero.xp,
				"gold": hero.gold,
				"bag": hero.bag.to_array(),
				"base": hero.base_stats.to_dict(),
				"growth": hero.growth.to_dict(),
				"ap": hero.ap.duplicate(),
				"mastered": hero.mastered.keys(),
				"learning": String(hero.learning_item.id) if hero.learning_item != null else "",
				"contrib": hero.mastery_contrib.duplicate(),
				"quests": hero.quest_state,
				"drops": world.drops.for_owner(hero.id),
				"loot_bonus": hero.loot_bonus,
				"passive": String(hero.passive),
				"water": hero.water,
				"near_water": hero.near_water,
				"filling": not hero.pouch_fill.is_empty(),
				"social": world.social_view(hero.id),
				"def": hero.def_id,
				"ack": world.intent_ack(hero.id),
			}
		actors.append(d)
	for enemy in world.enemies():
		var d := _actor(enemy)
		d.kind = KIND_ENEMY
		d.def = enemy.def.id
		d.level = enemy.level
		d.state = int(enemy.state)
		d.died_at = enemy.died_at
		if enemy.invulnerable:
			d.invulnerable = true
		if enemy.dormant or enemy.woke_at >= 0.0:
			d.wake = [enemy.dormant, enemy.woke_at]
		if enemy.burrow_phase != &"":
			d.burrow = [String(enemy.burrow_phase), enemy.burrow_at, enemy.emerge_show_at]
		d.spawn = enemy.spawn_tile
		actors.append(d)
	for npc in world.npcs():
		var d := _actor(npc)
		d.kind = KIND_NPC
		d.def = npc.def.id
		d.escort = npc.escorting
		actors.append(d)
	var projectiles: Array = world.projectiles().map(func(p): return p.to_dict())
	return {"tick": world.tick_count, "now": world.now, "zone": world.zone.id, "actors": actors,
			"projectiles": projectiles, "flags": world.world_flags.keys(), "telegraphs": world.pending_hits(),
			"terrain": world.changed_terrain(), "zones": world.ground_zones(), "way_out": world.way_out(), "air": world.air.to_snap(), "wet": world.wet.to_snap(),
			"rolls": world.rolls.to_array(), "duels": world.duels_view()}


static func _actor(a: Actor) -> Dictionary:
	return {
		"id": a.id,
		"name": a.display_name,
		"hp": a.hp,
		"mana": a.mana,
		"alive": a.alive,
		"evading": a.evading,
		"duel": [a.duel_with, a.duel_live],
		"combat_until": a.combat_until,
		"stats": a.stats.to_dict(),
		"move": a.move.to_dict(),
		"facing": a.facing,
		"angle": a.facing_angle,
		"cd": a.cooldowns.to_dict(),
		"buffs": a.buffs.to_dict(),
		"stacks": a.buffs.stacks_dict(),
		"shields": a.buffs.shields_dict(),
		"cast": {} if a.casting.is_empty() else {"ability": a.casting.ability.id, "kind": a.casting.kind,
				"start": a.casting.start, "end": a.casting.end, "aim": a.casting.get("aim")},
	}


# --- Deltas -----------------------------------------------------------------
# A full snapshot of a busy map is 1.5-2.5 KB packed: more than one ENet packet,
# so it was split, and losing any piece lost the whole snapshot (clients saw
# heroes and enemies stutter). Most of it never changes from one tick to the
# next (names, stats, cooldowns, buffs, gear, animation times, the bag...).
# The host sends a keyframe (everything) now and then and, in between, leaves
# out each key that still equals the last keyframe. Comparing with the
# keyframe, not the previous tick, keeps a lost packet harmless: a change is
# repeated every tick until the next keyframe. Only keys that are always
# present may be left out (an optional key missing means "none").

## Actor keys that can be left out when unchanged.
const DELTA_KEYS := ["name", "hp", "mana", "alive", "evading", "duel", "combat_until", "stats",
		"facing", "angle", "cd", "buffs", "stacks", "shields", "cast", "level", "element", "opening", "stance",
		"stance_water", "eq", "points", "anim", "def", "state", "died_at", "spawn", "escort"]
## Keys of the viewer's private block that can be left out when unchanged.
const PRIVATE_DELTA_KEYS := ["xp", "gold", "bag", "base", "growth", "ap", "mastered", "learning",
		"contrib", "quests", "drops", "loot_bonus", "passive", "water", "near_water", "filling",
		"social", "def"]


## Leaves out of `snap`'s actors every key equal to the keyframe's (by actor id).
## `keyframe` is {id: actor dict} from a full snapshot. Marks the snapshot "delta".
static func strip(snap: Dictionary, keyframe: Dictionary) -> void:
	for d in snap.actors:
		var kf: Dictionary = keyframe.get(d.id, {})
		if kf.is_empty() or kf.kind != d.kind:
			continue # new here since the keyframe: sent whole
		for k in DELTA_KEYS:
			if d.has(k) and kf.has(k) and d[k] == kf[k]:
				d.erase(k)
		if d.has("private") and kf.has("private"):
			var p: Dictionary = d.private
			var kp: Dictionary = kf.private
			for k in PRIVATE_DELTA_KEYS:
				if p.has(k) and kp.has(k) and p[k] == kp[k]:
					p.erase(k)
	snap.delta = true


## {id: actor dict} of a full snapshot, to compare later ones with.
static func keyframe_of(snap: Dictionary) -> Dictionary:
	var kf := {}
	for d in snap.actors:
		kf[d.id] = d
	return kf


## Puts back the keys a delta left out, from `known` ({id: last full actor
## dict}, updated here). Returns false for an actor that can't be completed
## (its keyframe never arrived): it is skipped until the next keyframe.
static func fill(d: Dictionary, known: Dictionary) -> bool:
	var prev: Dictionary = known.get(d.id, {})
	if not prev.is_empty() and prev.get("kind") != d.kind:
		prev = {}
	for k in DELTA_KEYS:
		if not d.has(k) and prev.has(k):
			d[k] = prev[k]
	if d.has("private") and prev.has("private"):
		var p: Dictionary = d.private
		var pp: Dictionary = prev.private
		for k in PRIVATE_DELTA_KEYS:
			if not p.has(k) and pp.has(k):
				p[k] = pp[k]
	if not d.has("name") or not d.has("stats") or not d.has("cd"):
		return false
	if d.has("private") and not d.private.has("bag"):
		return false
	known[d.id] = d
	return true
