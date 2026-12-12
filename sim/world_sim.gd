class_name WorldSim
extends RefCounted
## The authoritative game world. Runs on the host only, on a fixed tick.
##
## Input: intents from players, as plain Dictionaries, via submit():
##   {"type": "move", "dir": Vector2i, "face": float}   (free movement: the held
##       direction on screen, each of x/y −1..1, W = up the screen; and the
##       mouse's grid-space angle, which the hero faces in combat)
##   {"type": "step", "to": Vector2i}         (walk to that tile's centre; off the map: through its edge)
##   {"type": "face", "dir": Vector2i}        (turn to a grid direction; free)
##   {"type": "cast", "ability": StringName, "target": int, "aim": Vector2 (optional)}
##       (target -1 = none/self; aim = tile coordinates for skillshots / ground)
##   {"type": "release"}
##   {"type": "talk", "npc": int}            (within TALK_RANGE tiles; also uses objects,
##       hands over DELIVER items, and sets an escort off)
##   {"type": "examine", "tile": Vector2i}   (an INVESTIGATE spot within 1 tile)
##   {"type": "pick_up", "drop": int}         (one of your own drops on the ground, in reach)
##   {"type": "roll", "roll": int, "choice": "need" | "greed" | "pass"}   (a boss item roll)
##   {"type": "trade_request", "target": int}   {"type": "duel_request", "target": int}
##   {"type": "request_answer", "request": int, "accept": bool}
##   {"type": "trade_add", "index": int, "count": int}   (a bag stack into your side of the trade)
##   {"type": "trade_remove", "slot": int}   {"type": "trade_gold", "amount": int}
##   {"type": "trade_offer"}   {"type": "trade_accept"}   {"type": "trade_cancel"}
##   {"type": "use_item", "bag_index": int}  (consumables, e.g. potions)
##   {"type": "buy", "npc": int, "item": StringName, "count": int}
##   {"type": "sell", "npc": int, "bag_index": int, "count": int}
##   {"type": "equip", "bag_index": int, "slot": EquipSlot.Id (optional)}
##   {"type": "unequip", "slot": EquipSlot.Id}   (into the bag)
##   {"type": "move_item", "from": int, "to": int}   (bag slots: swap or merge)
##   {"type": "split_item", "index": int, "count": int}
##   {"type": "destroy_item", "index": int}
##   {"type": "accept_quest", "npc": int, "quest": StringName}   (from its giver, within TALK_RANGE)
##   {"type": "turn_in_quest", "npc": int, "quest": StringName, "choice": int}   (choice: reward index or -1)
##   {"type": "abandon_quest", "quest": StringName}
##   {"type": "accept_shared_quest", "quest": StringName}   (a quest a party member here has)
##   {"type": "finish_act", "quest": StringName}   (end-of-act screen closed: back to the quest's return zone)
##   {"type": "learn", "bag_index": int}   (a scroll into the learning slot) or
##   {"type": "learn", "slot": EquipSlot.Id}   (the worn weapon becomes the learning item)
##   {"type": "stop_learning"}
##   {"type": "debug", "line": String}   (debug console; only if debug_content is set)
##   {"type": "game_speed", "value": float}   (game clock speed, 0.1–2; same rule as debug)
##   {"type": "dungeon_testing", "on": bool}   (dungeons open to parties of one; same rule)
##   {"type": "timing_bars", "on": bool}   (timing bars on or off for every hero; same rule)
##   {"type": "timing_press", "at": float, "aim"?: Vector2}   (right-click on a timing bar: seconds since it started; aimed abilities: the cursor)
##   {"type": "timing_release", "at": float, "aim"?: Vector2}   (right-click let go, ending a hold on a timing bar)
##   {"type": "cancel_bar"}   (another ability picked during a timing bar: it stops unplayed, GCD given back)
##   {"type": "cancel_cast"}   (Esc: stops your cast, wind-up, channel or bar; a cast or bar gives its GCD back)
## Output: step() returns the tick's events (plain Dictionaries) for clients/UI.
## Invalid intents produce {"type": "rejected", "target": hero, "intent", "reason"}.

var zone: ZoneDef
var grid: GridModel
var rules: CombatRules
var ctx: CombatContext
var tick_count: int = 0
## Sim clock in seconds. Derived from the tick count so it never drifts.
var now: float = 0.0

var ids: IdSource
var _heroes := {} # id -> Hero
var _enemies := {} # id -> Enemy
## Temporary enemies that died this tick, removed once it ends.
var _remove_after_tick: Array[int] = []
## Quest spawns (EnemySpawn.quest): [{"spawn": EnemySpawn, "enemy": id or 0}].
var _quest_spawns: Array = []


## Removes an actor at the end of this tick (not mid-tick: loops walk the actors).
func remove_after_tick(id: int) -> void:
	if not _remove_after_tick.has(id):
		_remove_after_tick.append(id)
var _npcs := {} # id -> Npc
var _intents: Array = [] # [hero_id, intent]
## Content lookup for the debug console; null (the default) refuses debug commands.
var debug_content = null
## One-time world events that have happened (e.g. a quest that changes the world).
## Saved by the host. Keys are event ids, values are true or small plain data.
var world_flags := {}
## The host's own hero (World.set_host): the one who starts the opening.
var host_hero_id := -1
## Quest definitions (id -> QuestDef), shared by every zone.
var quests := {}
## Kill, talk and reach credit is shared with heroes this close (party = everyone).
const QUEST_SHARE_RADIUS := 15
var _projectiles: Array[Projectile] = []
## The Air abilities' areas that live on (air physics: Tornado, Hurricane, Storm Front,
## Pressure Lock) and the air's per-tick rules (Air Sphere, Air Scooter, Updraft).
var air := AirEntities.new()
## Wet and frozen ground (the Water bench port): the host's, sent in every snapshot.
var wet := WetTiles.new()
## Waves, Wet and Frozen units, shatters (WaterHostRules).
var water := WaterHostRules.new()
## Telegraphed areas and lobbed shots waiting to land (CastResolver pending hits).
var _pending_hits: Array = []
## Released abilities waiting for their strike (AbilityDef.release_delay_seconds):
## [{"caster", "ability", "target", "aim", "bonus", "power", "crit", "at"}].
var _releases: Array = []
## Casts waiting for a stance change to settle (a stance 1 ability pressed in Water
## stance 2): [{"hero", "ability", "target", "aim", "at"}].
var _delayed_casts: Array = []
const HOOP_TO_ROPE_CAST_SECONDS := 0.25
## …and a stance 2 ability pressed in stance 1 goes off this long after the rope starts
## rising into the hoop.
const ROPE_TO_HOOP_CAST_SECONDS := 0.5
## What the release going off now did (`_update_releases`).
var _release_events: Array = []
## Temporary terrain changes: [{"delta": {tile: levels added}, "blocked": {tile: true}, "until"}].
var _terrain: Array = []
## Walkability of changed tiles before any change touched them.
var _terrain_base_walkable := {}
## Persistent ground zones: [{"source", "tiles", "ability", "zone_ability", "tick", "next_tick", "until", "bonus"}].
var _ground_zones: Array = []
## Loot that didn't fit in a hero's bag: {"id", "hero", "items": [[ItemDef, n]], "expires"}.
## Personal loot on the ground (PartyPlayDef "Personal loot").
var drops := GroundDrops.new()
## Need / Greed / Pass rolls for boss key items (PartyPlayDef "Boss rolls").
var rolls := LootRolls.new()
## Shared with every zone (World.claims): winnings for players who were offline.
var claims := {}
## Trade and duel requests, and trades (PartyPlayDef "Trading").
var social := Trades.new()
var _next_projectile_id := 1
## Recent hero positions, for enemies' reaction delay: hero id -> [[time, tile], ...].
var _history := {}
const HISTORY_SECONDS := 2.0
var _acks := {} # hero id -> last processed intent "seq" (for client-side prediction)
## Heroes asking to walk off a map edge this tick: [[hero id, ZoneEdge], ...]; World moves them.
var _edge_requests: Array = []
## Its key in the World: the zone's id, or "<id>@<party>" for a dungeon copy.
var key: StringName = &""
## Released heroes to respawn in another zone (ZoneDef.respawn_zone): hero ids.
var _respawn_requests: Array = []
var _events: Array[Dictionary] = []


## `p_ids` is shared between the zones of a World; a lone zone makes its own.
func _init(p_zone: ZoneDef, p_rules: CombatRules, rng_seed: int = 0, p_ids: IdSource = null) -> void:
	ids = p_ids if p_ids != null else IdSource.new()
	zone = p_zone
	key = zone.id
	rules = p_rules
	grid = GridModel.from_zone(zone)
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	ctx = CombatContext.new(grid, rules, rng)
	for spawn in zone.enemy_spawns:
		if spawn.quest != &"":
			_quest_spawns.append({"spawn": spawn, "enemy": 0})
			continue
		var enemy := _add_spawned(spawn)
		if spawn.once and not zone.dungeon:
			enemy.once_flag = once_flag(zone.id, spawn)
	for spawn in zone.npcs:
		add_npc(spawn.npc, spawn.tile, spawn.facing)
	if zone.encounter != null:
		encounter = BossEncounter.new(zone.encounter, self)


# --- Actors -----------------------------------------------------------------

func add_hero(def: HeroDef) -> Hero:
	var hero := Hero.from_def(_take_id(), def)
	_place_new_hero(hero)
	return hero


func _place_new_hero(hero: Hero) -> void:
	var spawns := zone.hero_spawns
	var want := spawns[_heroes.size() % spawns.size()] if not spawns.is_empty() else Vector2i.ZERO
	hero.move.place(find_free_tile_near(want))
	hero.move.radius = rules.movement.hero_radius
	_heroes[hero.id] = hero
	ctx.add_actor(hero)


## Brings a saved character into the world (see CharacterData), at a hero spawn.
func add_saved_hero(data: Dictionary, content) -> Hero:
	var hero := CharacterData.restore(_take_id(), data, content)
	_place_new_hero(hero)
	return hero


## Takes a hero out of this zone (for moving it to another zone). Enemies forget
## it and it leaves combat; the Hero object itself is kept intact.
func transfer_out(hero_id: int) -> Hero:
	var hero: Hero = _heroes.get(hero_id)
	if hero == null:
		return null
	remove_hero(hero_id)
	hero.pending_step = null
	hero.walk_target = null
	hero.wish = Vector2.ZERO
	hero.combat_until = -1.0
	return hero


## Brings a hero in from another zone, at the free tile nearest `tile`.
func transfer_in(hero: Hero, tile: Vector2i, ack: int = 0) -> void:
	hero.move.place(find_free_tile_near(tile))
	hero.move.radius = rules.movement.hero_radius
	_heroes[hero.id] = hero
	ctx.add_actor(hero)
	if ack > 0:
		_acks[hero.id] = ack


## The edge of this zone that stepping in direction `dir` off the map leads through, or null.
func edge_for(dir: Vector2i, tile: Vector2i = Vector2i(-1, -1)) -> ZoneEdge:
	return zone.edge_toward(dir, tile)


## Edge requests made since the last call (World handles them after each tick).
func take_edge_requests() -> Array:
	var out := _edge_requests
	_edge_requests = []
	return out


## Heroes asked to go to another zone's start (the debug console's goto):
## [hero id, zone id] pairs, moved by the World.
var _zone_requests: Array = []


func request_zone_move(hero_id: int, zone_id: StringName) -> void:
	_zone_requests.append([hero_id, zone_id])


func take_zone_requests() -> Array:
	var out := _zone_requests
	_zone_requests = []
	return out


## Heroes released here who respawn in another zone (World moves them).
func take_respawn_requests() -> Array:
	var out := _respawn_requests
	_respawn_requests = []
	return out


## The graveyard nearest `near` (the hero spawns when the zone has none).
func nearest_graveyard(near: Vector2i) -> Vector2i:
	var best := near
	var best_dist := -1
	var points := zone.graveyards if not zone.graveyards.is_empty() else zone.hero_spawns
	for p in points:
		var d := GridModel.distance(near, p)
		if best_dist < 0 or d < best_dist:
			best = p
			best_dist = d
	return best


## The exit on `tile`, or null (the way out of a cleared dungeon too, once open).
func exit_at(tile: Vector2i) -> ZoneExit:
	for e in zone.exits:
		if e.tile == tile:
			return e
	if way_out_open and zone.cleared_exit.tile == tile:
		return zone.cleared_exit
	return null


## The open way out's tile (ZoneDef.cleared_exit), or null.
func way_out() -> Variant:
	return zone.cleared_exit.tile if way_out_open else null


## Opens the way out once every enemy here is dead (summoned adds don't count).
func _update_way_out() -> void:
	if way_out_open or zone.cleared_exit == null or heroes().is_empty():
		return
	var any := false
	for enemy in enemies():
		if enemy.temporary:
			continue
		if enemy.alive:
			return
		any = true
	if any:
		way_out_open = true
		emit({"type": "way_out", "tile": zone.cleared_exit.tile})


func add_npc(def: NpcDef, tile: Vector2i, facing: Vector2i = Vector2i.DOWN) -> Npc:
	var npc := Npc.new(_take_id(), def, find_free_tile_near(tile) if is_occupied(tile) else tile)
	npc.face(facing)
	npc.home_facing = facing
	_npcs[npc.id] = npc
	ctx.add_actor(npc)
	return npc


## A ground zone owned by `source` (an encounter's greyed tiles): applies
## `zone_ability` to whoever stands on `tiles` every `tick` seconds until `until`.
## The tiles a segment crosses (a leap's path), in order from `a`.
func _segment_tiles(a: Vector2, b: Vector2) -> Array:
	var out := []
	var n := maxi(ceili(a.distance_to(b) / 0.25), 1)
	for i in n + 1:
		var t := MoveState.tile_of(a.lerp(b, float(i) / n))
		if grid.in_bounds(t) and grid.has_tile(t) and not out.has(t):
			out.append(t)
	return out


## A leap's burning ground where it went and where it landed (AbilityDef.landing_zone_ability).
func _landing_zone(caster: Actor, ability: AbilityDef, trail: Array, center: Vector2, radius: float) -> void:
	var tiles: Array = trail.duplicate()
	for t in Hitbox.tiles_in(grid, Hitbox.outline("circle", center, Vector2.RIGHT, radius, 0.0, center)):
		if not tiles.has(t):
			tiles.append(t)
	tiles = tiles.filter(func(t): return grid.is_walkable(t))
	if not tiles.is_empty():
		add_ground_zone(caster.id, tiles, ability, ability.landing_zone_ability, 1.0, now + ability.landing_zone_seconds)


func add_ground_zone(source: int, tiles: Array, ability: AbilityDef, zone_ability: AbilityDef, tick: float,
		until: float) -> void:
	ctx.requests.append({"type": "zone", "source": source, "tiles": tiles, "ability": ability,
			"zone_ability": zone_ability, "tick": tick, "until": until, "bonus": 1.0})
	_handle_requests()


func remove_ground_zones_from(source: int) -> void:
	_ground_zones = _ground_zones.filter(func(z): return z.source != source)


func add_enemy(def: EnemyDef, tile: Vector2i) -> Enemy:
	var enemy := Enemy.new(_take_id(), def, tile)
	_enemies[enemy.id] = enemy
	ctx.add_actor(enemy)
	return enemy


## An enemy from one of the zone's spawns, at the spawn's level, with its patrol.
func _add_spawned(spawn: EnemySpawn) -> Enemy:
	var def := spawn.enemy
	if spawn.level > 0 and spawn.level != def.level:
		def = DebugCommands.at_level(def, spawn.level)
	var enemy := add_enemy(def, spawn.tile)
	enemy.level = def.level
	enemy.patrol = spawn.patrol.duplicate()
	enemy.respawn_seconds = spawn.respawn_seconds
	return enemy


## The world flag that remembers a once-only spawn was killed (EnemySpawn.once).
static func once_flag(zone_id: StringName, spawn: EnemySpawn) -> String:
	return "cleared:%s:%s@%d,%d" % [zone_id, spawn.enemy.id, spawn.tile.x, spawn.tile.y]


## ZoneDef.arrival_music: the first time in this world a hero is here, alive, past
## the opening and out of combat, everyone here hears the track once (an
## "arrival_music" event; the world flag keeps it from playing again).
func _arrival_music() -> void:
	if zone.arrival_music == &"" or zone.dungeon:
		return
	var flag := "arrival_music:%s" % zone.id
	if world_flags.has(flag):
		return
	for h in heroes():
		if h.alive and h.opening == 0 and not h.in_combat(now):
			world_flags[flag] = true
			emit({"type": "arrival_music", "zone": zone.id, "track": zone.arrival_music})
			return


## Once-only spawns killed in an earlier session (their flag came with the world's
## save) leave; quest spawns come while a hero here needs them and go, out of
## combat, when no one does (EnemySpawn.once / .quest).
func _update_spawn_rules() -> void:
	for enemy in enemies():
		if enemy.once_flag != "" and enemy.state != Enemy.State.DEAD and enemy.threat.is_empty() \
				and world_flags.has(enemy.once_flag):
			remove_enemy(enemy.id)
	for entry in _quest_spawns:
		var spawn: EnemySpawn = entry.spawn
		var def: QuestDef = quests.get(spawn.quest)
		var wanted := heroes().any(func(h): return QuestLog.is_active(h, spawn.quest) \
				and (def == null or not QuestLog.is_complete(h, def)))
		var enemy: Enemy = _enemies.get(int(entry.enemy))
		if wanted and enemy == null:
			entry.enemy = _add_spawned(spawn).id
		elif not wanted and enemy != null and enemy.state != Enemy.State.COMBAT \
				and (enemy.state != Enemy.State.DEAD or now >= enemy.respawn_at):
			remove_enemy(enemy.id)
			entry.enemy = 0


## NPCs the story has moved on (NpcDef.gone_after_flag set in the world flags).
func _remove_gone_npcs() -> void:
	for npc in npcs():
		if npc.def.gone_after_flag != &"" and world_flags.has(String(npc.def.gone_after_flag)):
			_npcs.erase(npc.id)
			ctx.actors.erase(npc.id)


func remove_enemy(id: int) -> void:
	_enemies.erase(id)
	ctx.actors.erase(id)


func remove_hero(id: int) -> void:
	# A trade ends with everything back to its owner before they go.
	var t := social.trade_of(id)
	if not t.is_empty():
		_cancel_trade(t, "left")
	social.requests = social.requests.filter(func(r): return r.from != id and r.to != id)
	for enemy in enemies():
		enemy.threat.remove(id)
	_heroes.erase(id)
	_acks.erase(id)
	_history.erase(id)
	ctx.actors.erase(id)


func get_actor(id: int) -> Actor:
	return ctx.get_actor(id)


func heroes() -> Array[Hero]:
	var out: Array[Hero] = []
	for id in _sorted(_heroes):
		out.append(_heroes[id])
	return out


func npcs() -> Array[Npc]:
	var out: Array[Npc] = []
	for id in _sorted(_npcs):
		out.append(_npcs[id])
	return out


func enemies() -> Array[Enemy]:
	var out: Array[Enemy] = []
	for id in _sorted(_enemies):
		out.append(_enemies[id])
	return out


# --- Ticking ------------------------------------------------------------------

func submit(hero_id: int, intent: Dictionary) -> void:
	_intents.append([hero_id, intent])


## Enemies far from every hero rest (2026-11-30, user approval): an idle enemy with
## nobody on its threat table, not casting, alive, and more than DORMANT_TILES from every
## living hero in its zone skips its brain and movement this tick (it stays where it is
## and goes on as before when someone comes near). Dead ones still count down to their
## respawn; fighting, leashing or casting ones always run. Off: `dormant_enemies`.
const DORMANT_TILES := 30.0
var dormant_enemies := true
var _dormant := {} # enemy id -> true, this tick


func _dormant_now() -> void:
	_dormant.clear()
	if not dormant_enemies:
		return
	var spots: Array[Vector2] = []
	for h in _heroes.values():
		if h.alive:
			spots.append(h.move.pos)
	var far2 := DORMANT_TILES * DORMANT_TILES
	for enemy in _enemies.values():
		if not enemy.alive or enemy.state != Enemy.State.IDLE or not enemy.threat.is_empty() \
				or not enemy.casting.is_empty():
			continue
		var near := false
		for p in spots:
			if p.distance_squared_to(enemy.move.pos) <= far2:
				near = true
				break
		if not near:
			_dormant[enemy.id] = true
			enemy.move.vel = Vector2.ZERO


## Whether an enemy is resting this tick (far from every hero).
func is_dormant(enemy_id: int) -> bool:
	return _dormant.has(enemy_id)


## Advances one fixed tick and returns the events it produced.
func step() -> Array[Dictionary]:
	tick_count += 1
	now = tick_count * rules.tick_seconds
	ctx.now = now
	_events = []
	for id in _sorted(ctx.actors):
		_begin_motion_tick(ctx.actors[id])

	var intents := _intents
	_intents = []
	_respawn_when_empty()
	_update_spawn_rules()
	_arrival_music()
	for entry in intents:
		_handle_intent(entry[0], entry[1])
	_move_heroes()
	_update_party_scale()
	_dormant_now()
	for enemy in enemies():
		if not _dormant.has(enemy.id):
			EnemyBrain.update(self, enemy)
	_move_enemies()
	_move_walking_npcs()
	for id in _sorted(ctx.actors):
		ctx.actors[id].move.update_glide(now)
	_separate_units()
	_update_casts()
	_update_releases()
	_update_delayed_casts()
	air.tick(self, rules.tick_seconds)
	_update_projectiles()
	_update_pending_hits()
	_update_terrain_and_zones()
	water.tick(self)
	_tick_heals_over_time()
	_tick_periodic_buffs()
	_land_chain_hops()
	_update_combat_state()
	drops.expire(now)
	_update_rolls()
	_deliver_claims()
	_update_social()
	for id in _remove_after_tick:
		remove_enemy(id)
	_remove_after_tick.clear()
	_spawn_splits()
	_regen()
	if encounter != null:
		encounter.update(self) # after regen: a reset boss never heals past its phase
	_update_escorts()
	_update_wipe()
	_update_way_out()
	_remove_gone_npcs()
	_update_quests()
	_check_stances()
	_track_hero_anims()
	_track_water()
	_watch_water_shields()
	for id in _sorted(ctx.actors):
		var owner: Actor = ctx.actors[id]
		owner.buffs.expire(now)
		# A buff's end ability (Overheat's burst), from whoever applied it, on the owner.
		for en in owner.buffs.ended:
			_end_buff_ability(owner, en)
		owner.buffs.ended.clear()
	_record_history()
	ctx.record_positions()
	return _events


## Enemies not fighting are scaled for the heroes in this zone (CombatRules
## "Party size"); one in a fight keeps the size it started with.
func _update_party_scale() -> void:
	var n := heroes().size()
	for enemy in enemies():
		if enemy.state != Enemy.State.COMBAT:
			enemy.set_party_size(n, rules)


# --- Free movement ---------------------------------------------------------------

## Start of a tick: remember the last position (for drawing), and take the ground
## height from the tile for anyone just placed or still stepping tile to tile.
func _begin_motion_tick(a: Actor) -> void:
	var m := a.move
	m.begin_tick(now)
	if m.just_placed or not m.free or m.gliding:
		m.ground_h = grid.height_at(m.to_tile)
		if m.just_placed or not m.free:
			m.draw_h = float(m.ground_h)
			m.prev_draw_h = m.draw_h if m.just_placed else m.prev_draw_h
		m.just_placed = false


## Moves every hero by its input (Mover): acceleration, collisions, height, falls,
## leaving through map edges, and facing (the mouse in combat, the way it walks
## otherwise).
func _move_heroes() -> void:
	var dt := rules.tick_seconds
	for hero in heroes():
		var m := hero.move
		if not hero.alive:
			m.vel = Vector2.ZERO
			hero.walk_target = null
			continue
		var wish := hero.wish
		if hero.walk_target != null:
			wish = _walk_wish(hero, dt)
		# Walking while casting slows the hero (Mover.cast_move_factor) instead of
		# cancelling; a fall still cancels, and knockbacks do where they're resolved.
		var flying := hero.buffs.is_flying(now)
		var r := Mover.step(hero, wish, dt, grid, rules, now, flying)
		# Sky Dancer's flight ended: down on the nearest walkable tile (air physics)
		if AirMove.is_kind(hero, now, "sky"):
			hero.set_meta("was_sky", true)
		elif hero.has_meta("was_sky"):
			hero.remove_meta("was_sky")
			_land_from_flight(hero)
		if not hero.air_move.is_empty() and now >= float(hero.air_move.get("until", 0.0)):
			hero.air_move = {}
		if flying:
			hero.set_meta("was_flying", true)
		elif hero.has_meta("was_flying"):
			hero.remove_meta("was_flying")
			_land_from_flight(hero)
		if r.fell:
			cancel_cast(hero, "moved")
			emit({"type": "fall", "target": hero.id, "levels": m.z})
		if r.landed > 0:
			_land(hero, r.landed)
		if wish != Vector2.ZERO:
			_check_edge(hero, wish)
		if hero.in_combat(now):
			if not hero.holds_cast_facing(now):
				hero.face_angle(hero.aim_angle)
		elif m.vel.length() > 0.3:
			hero.face_angle(m.vel.angle())


## Moves every free-moving enemy along its path (Navigator) with the heroes'
## Mover: acceleration, collisions, height rules, flight, falls. Facing follows its
## movement (attacks turn it toward the target). A fighting enemy with a trail
## (Ember Trail) leaves it on each tile it leaves.
func _move_enemies() -> void:
	var dt := rules.tick_seconds
	for enemy in enemies():
		var m := enemy.move
		if not m.free or _dormant.has(enemy.id):
			continue
		if not enemy.alive:
			m.vel = Vector2.ZERO
			Navigator.stop(enemy)
			continue
		var wish := Vector2.ZERO
		if enemy.casting.is_empty() and now >= enemy.busy_until:
			wish = Navigator.follow(enemy)
		else:
			m.vel = Vector2.ZERO # planted while it attacks
		var before := enemy.tile()
		var r := Mover.step(enemy, wish, dt, grid, rules, now, enemy.airborne(now))
		if r.fell:
			cancel_cast(enemy, "moved")
		if r.landed > 0:
			_land(enemy, r.landed)
		if m.vel.length() > 0.3 and not m.gliding:
			enemy.face_angle(m.vel.angle())
		if enemy.tile() != before and enemy.state == Enemy.State.COMBAT and enemy.def.trail_ability != null:
			_leave_trail(enemy, before)


## Escorted NPCs walk their route like enemies do (Navigator + Mover).
func _move_walking_npcs() -> void:
	for id in _sorted(_npcs):
		var npc: Npc = _npcs[id]
		if not npc.move.free or not npc.alive:
			continue
		Mover.step(npc, Navigator.follow(npc), rules.tick_seconds, grid, rules, now)
		if npc.move.vel.length() > 0.3:
			npc.face_angle(npc.move.vel.angle())


## Wish toward the hero's walk target; arrives (and stops) when within this tick's reach.
func _walk_wish(hero: Hero, dt: float) -> Vector2:
	var m := hero.move
	var d: Vector2 = hero.walk_target - m.pos
	var reach := maxf(Mover.speed_of(hero, rules, now), 0.5) * dt
	if d.length() <= reach or now > hero.walk_deadline:
		if d.length() <= reach and Mover.speed_of(hero, rules, now) > 0.0:
			m.pos = hero.walk_target
			Mover.resolve_terrain(hero, grid, hero.buffs.is_flying(now), hero.buffs.is_gliding(now), now)
		m.vel = Vector2.ZERO
		hero.walk_target = null
		return Vector2.ZERO
	return d.normalized()


## A fall ended: damage for more than rules.movement.fall_damage_above levels.
func _land(a: Actor, levels: int) -> void:
	var md := rules.movement
	var dmg := Mover.fall_damage(levels, a.current_stats(now).hp, md)
	emit({"type": "landed", "target": a.id, "levels": levels})
	if dmg <= 0.0:
		return
	if not md.fall_damage_can_kill:
		dmg = minf(dmg, a.hp - 1.0)
	if dmg <= 0.0:
		return
	a.hp -= dmg
	var events: Array[Dictionary] = [{"type": "damage", "source": -1, "target": a.id, "ability": &"fall",
			"amount": dmg, "crit": false, "flank": ""}]
	if a.hp <= 0.0:
		a.die()
		a.casting = {}
		events.append({"type": "death", "source": -1, "target": a.id})
	_emit_resolved(events)


## Pushing against a map side that leads somewhere leaves the zone that way.
func _check_edge(hero: Hero, wish: Vector2) -> void:
	var m := hero.move
	var r := m.radius + 0.02
	var sides := {
		Vector2i.LEFT: m.pos.x <= -0.5 + r and wish.x < -0.2,
		Vector2i.RIGHT: m.pos.x >= grid.width - 0.5 - r and wish.x > 0.2,
		Vector2i.UP: m.pos.y <= -0.5 + r and wish.y < -0.2,
		Vector2i.DOWN: m.pos.y >= grid.depth - 0.5 - r and wish.y > 0.2,
	}
	for dir in sides:
		if not sides[dir]:
			continue
		var edge := edge_for(dir, hero.tile())
		if edge == null or hero.in_combat(now) or hero.buffs.is_rooted(now) or m.falling():
			continue
		if not _edge_requests.any(func(q): return q[0] == hero.id):
			_edge_requests.append([hero.id, edge])
		return


## Units don't overlap: free movers (heroes, enemies) push each other apart (the
## lighter more) and are pushed out of everything else (NPCs, immobile enemies,
## gliding units), then out of walls.
func _separate_units() -> void:
	var list: Array[Actor] = []
	for id in _sorted(ctx.actors):
		var a: Actor = ctx.actors[id]
		if a.alive and a.move.free:
			list.append(a)
	for h in list:
		for id in _sorted(ctx.actors):
			var other: Actor = ctx.actors[id]
			if other == h or not other.alive or (other.move.free and other.id < h.id):
				continue
			# A unit mid-attack (cast bar showing) stands firm: no shoving an enemy out of
			# its own swing.
			var fixed: bool = not other.move.free or other.move.gliding or not other.casting.is_empty()
			Mover.separate_pair(h, other, h.move.gliding or (h is Enemy and not h.casting.is_empty()), fixed)
	for h in list:
		if not h.move.gliding:
			var flies: bool = (h is Enemy and (h as Enemy).airborne(now)) or (h is Hero and h.buffs.is_flying(now))
			Mover.resolve_terrain(h, grid, flies, h.buffs.is_gliding(now), now)


# --- Dungeons: party wipes ---------------------------------------------------------

## When the wipe began (everyone here dead), or -1.
var _wipe_at := -1.0
## The boss fight of this map (ZoneDef.encounter), if any.
var encounter: BossEncounter = null
## A cleared dungeon's way out is open (ZoneDef.cleared_exit).
var way_out_open := false


## A dungeon party wipe: everyone in it is dead at once. After
## rules.wipe_respawn_seconds everyone stands up at the entrance (half health and
## mana, like a release), enemies forget them, and the boss goes back to the start
## of its current phase.
func _update_wipe() -> void:
	if not zone.dungeon:
		return
	var all := heroes()
	if all.is_empty() or all.any(func(h): return h.alive):
		_wipe_at = -1.0
		return
	if _wipe_at < 0.0:
		_wipe_at = now
		emit({"type": "party_wipe"})
		return
	if now - _wipe_at < rules.wipe_respawn_seconds - Cooldowns.EPSILON:
		return
	_wipe_at = -1.0
	var entrance: Vector2i = zone.graveyards[0] if not zone.graveyards.is_empty() else zone.hero_spawns[0]
	for hero in all:
		var stats := hero.current_stats(now)
		hero.alive = true
		hero.hp = maxf(roundf(stats.hp * rules.release_fraction), 1.0)
		hero.mana = roundf(stats.mana * rules.release_fraction)
		hero.combat_until = 0.0
		hero.casting = {}
		hero.move.place(find_free_tile_near(entrance))
		_history.erase(hero.id)
	for enemy in enemies():
		for hero in all:
			enemy.threat.remove(hero.id)
	if encounter != null:
		encounter.on_wipe(self)
	emit({"type": "wipe_respawn", "tile": entrance})


## Starts this zone's clock at `tick` (a dungeon copy made mid-game: heroes carry
## cooldowns and buffs in world time).
func sync_clock(tick: int) -> void:
	tick_count = tick
	now = tick_count * rules.tick_seconds
	ctx.now = now


## A tick for a sleeping zone (World: no heroes here for a while): the clock
## moves on and nothing else happens. Everything timed in sim time (respawns,
## buffs, ground zones, raised terrain) is due on the first real tick after.
func skip_tick() -> void:
	tick_count += 1
	now = tick_count * rules.tick_seconds
	ctx.now = now
	_respawn_when_empty()


## With no hero in the zone, every dead enemy is due back at once (user rule,
## 2026-12-06): an area left and come back to is full again. Not in dungeons
## (their copies have their own rules) and not for temporary enemies (debug
## spawns, summoned adds), which never come back.
func _respawn_when_empty() -> void:
	if zone.dungeon or not heroes().is_empty():
		return
	for enemy in enemies():
		if enemy.state == Enemy.State.DEAD and not enemy.temporary:
			enemy.respawn_at = minf(enemy.respawn_at, now)


## Where `actor` stood `delay` seconds ago (its current tile if no older record).
func perceived_tile(actor: Actor, delay: float) -> Vector2i:
	if delay <= 0.0 or not _history.has(actor.id):
		return actor.tile()
	return _perceived(actor, delay, 1, actor.tile())


## The way `actor` was facing `delay` seconds ago (enemies react to turns late too).
func perceived_facing(actor: Actor, delay: float) -> Vector2i:
	if delay <= 0.0 or not _history.has(actor.id):
		return actor.facing
	return _perceived(actor, delay, 2, actor.facing)


## Where `actor` was `delay` seconds ago, exactly (enemies aiming late; hits that
## forgive a hero's network delay: a dodge on their own screen counts).
func perceived_pos(actor: Actor, delay: float) -> Vector2:
	if delay <= 0.0 or not _history.has(actor.id):
		return actor.move.pos
	return _perceived(actor, delay, 3, actor.move.pos)


## Every position `actor` held in the last `window` seconds (the newest last).
func positions_within(actor: Actor, window: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if _history.has(actor.id):
		for e in _history[actor.id]:
			if e[0] >= now - window - Cooldowns.EPSILON:
				out.append(e[3])
	out.append(actor.move.pos)
	return out


func _perceived(actor: Actor, delay: float, field: int, current: Variant) -> Variant:
	var when := now - delay
	var best: Variant = current
	var entries: Array = _history[actor.id]
	for i in range(entries.size() - 1, -1, -1):
		best = entries[i][field]
		if entries[i][0] <= when + Cooldowns.EPSILON:
			break
	return best


func _record_history() -> void:
	for hero in heroes():
		if not _history.has(hero.id):
			_history[hero.id] = []
		var entries: Array = _history[hero.id]
		entries.append([now, hero.tile(), hero.facing, hero.move.pos])
		while not entries.is_empty() and entries[0][0] < now - HISTORY_SECONDS:
			entries.pop_front()


## Runs ticks until `seconds` of sim time have passed. Returns all events.
func advance(seconds: float) -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	var ticks := roundi(seconds / rules.tick_seconds)
	for i in ticks:
		all.append_array(step())
	return all


## Sequence number of the last intent processed for this hero (0 if none).
func intent_ack(hero_id: int) -> int:
	return _acks.get(hero_id, 0)


func _is_channel_tick(event: Dictionary) -> bool:
	var c := get_actor(int(event.get("source", -1)))
	return c != null and not c.casting.is_empty() and str(c.casting.get("kind", "")) == "channel" \
			and (c.casting.ability as AbilityDef).id == StringName(event.get("ability", ""))


## The last point each hero aimed a cast at (fire physics: the looks go there).
var _cast_aims := {}
## The size each hero's last cast went off at (a held area let go early), 1 = full.
var _cast_sizes := {}


func emit(event: Dictionary) -> void:
	var et: String = event.get("type", "")
	# A Fire look starts once too (2026-12-04): as a channel starts (Breath of Fire, Fire
	# Stream), not on each of its ticks, which started a new look in a new window 4 times a
	# second, filled every window and drew the breath out of the old ones' squares.
	if (et in ["cast", "release"] and not _is_channel_tick(event) or et == "cast_start" and event.get("kind", "") == "channel") \
			and not event.has("fire") and not event.has("air"):
		_add_fire_look(event)
	# An Air ability's air starts once: when it goes off, or as its channel starts (Gust,
	# Suffocate); a channel's ticks (a "cast" each) don't start it again.
	if (et == "cast" and not _is_channel_tick(event) or et == "cast_start" and event.get("kind", "") == "channel") \
			and not event.has("air"):
		_add_air_look(event)
	if (et == "cast" and not _is_channel_tick(event) or et == "cast_start" and event.get("kind", "") == "channel") \
			and not event.has("water"):
		_add_water_look(event)
	if et in ["cast", "release"] and not _is_channel_tick(event) and not event.has("earth"):
		_add_earth_look(event)
	if et in ["cast", "release", "cast_start"]:
		var holder = _heroes.get(int(event.get("source", -1)))
		if holder != null and holder.anim.get("hold", &"") == StringName(str(event.get("ability", ""))):
			holder.anim.hold = &"" # its hold is over: it went off
	_events.append(event)
	_record(event)
	if event.get("type", "") == "damage" and float(event.get("amount", 0.0)) > 0.0:
		_apply_passive(event)
		water.on_damage(self, event)
	# Shoved or pulled: the hero drops its stance (crowd control, stance rework).
	# Water Shield broken: all of its water is lost (water physics phase 4).
	if event.get("type", "") == "shield_break":
		for h: Hero in _heroes.values():
			if h.shield_out.get("target", -2) == int(event.get("target", -1)) \
					and h.shield_out.get("buff", &"") == event.get("buff", &""):
				_settle_shield_out(h, 0.0)
	if event.get("type", "") in ["pushed", "pulled"]:
		var moved = _heroes.get(int(event.get("target", -1)))
		if moved != null and moved.stance > 0:
			set_stance(moved, "", 0, "moved")


## Keeps each hero's records (Hero.records) from the events of their deeds, and
## the times its sprite needs (Hero.anim: last hit, last ability gone off).
func _record(e: Dictionary) -> void:
	match e.type:
		"cast":
			var by: Hero = _heroes.get(e.get("source", -1))
			# A released ability's animation started at its release (it is still playing).
			if by != null and not (by.anim.get("released", &"") == e.get("ability", &"") \
					and now - float(by.anim.act_at) < 1.0):
				by.anim.act = e.get("ability", &"")
				by.anim.act_at = now
			if by != null:
				by.anim.released = &""
		"release":
			var by: Hero = _heroes.get(e.get("source", -1))
			if by != null:
				by.anim.act = e.get("ability", &"")
				by.anim.act_at = now
				by.anim.released = e.get("ability", &"")
		"use_item":
			var by: Hero = _heroes.get(e.get("target", -1))
			if by != null:
				by.anim.act = &""
				by.anim.act_at = now
	match e.type:
		"damage":
			var by: Hero = _heroes.get(e.get("source", -1))
			if by != null and _enemies.has(e.get("target", -1)):
				by.records.damage += float(e.get("amount", 0.0))
			var hurt: Hero = _heroes.get(e.get("target", -1))
			if hurt != null:
				hurt.anim.hit = now
		"heal":
			var by: Hero = _heroes.get(e.get("source", -1))
			if by != null:
				by.records.healing += float(e.get("amount", 0.0))
		"death":
			var who: Hero = _heroes.get(e.get("target", -1))
			if who != null:
				who.records.deaths += 1
		"kill":
			var who: Hero = _heroes.get(e.get("target", -1))
			if who != null:
				who.records.kills += 1
		"quest_completed":
			var who: Hero = _heroes.get(e.get("target", -1))
			if who != null:
				who.records.quests += 1


## Each tick: when a hero died, was stunned, or got up (stun over, resurrected,
## released), for Hero.anim. Read from the state, so every way in counts.
func _track_hero_anims() -> void:
	for hero: Hero in heroes():
		var a := hero.anim
		var stunned := hero.alive and hero.buffs.is_stunned(now)
		if a.alive and not hero.alive:
			a.died = now
		elif not a.alive and hero.alive:
			a.up = now
		if stunned and not a.stunned:
			a.down = now
		elif a.stunned and not stunned and hero.alive:
			a.up = now
		a.alive = hero.alive
		a.stunned = stunned
		# A buff with an end animation (Stone Skin: the armour shatters) that has just
		# ended, while alive.
		var ending := hero.buffs.ending_anims(now)
		for id in a.ending:
			if not ending.has(id) and hero.alive:
				a.buff_end = now
				a.buff_end_anim = a.ending[id]
		a.ending = ending


# --- Shared actions (used by intents and EnemyBrain) -----------------------------

## A fighting enemy with a trail (Ember Trail) leaves it on the tile it just left.
func _leave_trail(enemy: Enemy, tile: Vector2i) -> void:
	var events: Array[Dictionary] = []
	AbilityResolver.apply_area_effects(ctx, enemy, enemy.def.trail_ability, [tile], events)
	_emit_resolved(events)


## Whether `actor` may step from `from` to the neighbouring `to` (terrain only):
## fliers fly, everyone else climbs within their Jump.
func can_move(actor: Actor, from: Vector2i, to: Vector2i) -> bool:
	for o in actor.footprint: # a large body: every tile it covers makes the step
		if actor is Enemy and (actor as Enemy).airborne(now):
			if not grid.can_fly(from + o, to + o, (actor as Enemy).fly_rise(now)):
				return false
		elif not grid.can_step(from + o, to + o, StatCalc.jump_levels(actor.current_stats(now))):
			return false
	return true


## A path for `actor` to `goal` by its own movement rules (see can_move).
## `arrived` (optional, tile -> bool): stop at the first tile it accepts instead.
func path_for(actor: Actor, goal: Vector2i, blocked: Dictionary, max_expanded: int = 4096,
		arrived := Callable()) -> Array[Vector2i]:
	var rise := (actor as Enemy).fly_rise(now) if actor is Enemy else -1
	return Pathfinder.find_path(grid, actor.tile(), goal, StatCalc.jump_levels(actor.current_stats(now)),
			blocked, -1, max_expanded, rise, actor.footprint if actor.is_large() else [], arrived)


## Resolves an ability and processes any deaths it caused.
## Uses an ability. `aim` (Vector2/Vector2i tile coordinates) is for Milestone 3
## skillshots and ground abilities; it defaults to the target's tile.
func cast(caster: Actor, ability: AbilityDef, target: Actor, aim: Variant = null) -> AbilityResolver.Result:
	if aim is Vector2:
		_cast_aims[caster.id] = aim
	if ability.targeting != AbilityDef.TargetingMode.LEGACY:
		return _cast_targeted(caster, ability, target, aim)
	var out := AbilityResolver.cast(ctx, caster, ability, target)
	_emit_resolved(out.events)
	if out.result == AbilityResolver.Result.OK and out.projectile == null:
		_credit_mastery(caster, ability, out.events)
	if out.projectile != null:
		var p: Projectile = out.projectile
		p.id = _next_projectile_id
		_next_projectile_id += 1
		_projectiles.append(p)
		emit({"type": "projectile", "projectile": p.to_dict()})
	return out.result


func _cast_targeted(caster: Actor, ability: AbilityDef, target: Actor, aim: Variant) -> AbilityResolver.Result:
	var timed := ability.cast_seconds > 0.0 or ability.windup_seconds > 0.0 or ability.channel_seconds > 0.0 \
			or _has_timing_bar(caster, ability)
	# Instant hero combat keeps only ultimates' bars and held channels.
	if timed and not (rules.action_combat and caster is Hero and not ability.ultimate and not ability.held):
		return _start_timed_cast(caster, ability, target, aim)
	if caster is Hero and ability.release_delay_seconds > 0.0 and ability.timing_bar == null:
		return _release_now(caster as Hero, ability, target, aim) # (bars switched off: at once, as before)
	return _finish_cast(caster, ability, target, aim, CastResolver.Pay.INSTANT)


## An instant ability whose hit follows its art (Water Whip: the lash lands 0.5 s
## after the throw): checked and released now (animation, effect, its water sent
## out), goes off on its strike like a timing bar's release (`_releases`). The global
## cooldown starts now; mana and the cooldown are paid when it goes off.
func _release_now(hero: Hero, ability: AbilityDef, target: Actor, aim: Variant) -> AbilityResolver.Result:
	var r := CastResolver.validate(ctx, hero, ability, target, aim)
	if r != AbilityResolver.Result.OK:
		return r
	if _locks_on(hero, ability, target):
		aim = target.move.pos # Fire Whip at the selected enemy
	var point: Variant = CastResolver.aim_point(hero, target, aim)
	CastResolver.face_cast(hero, ability, target, aim)
	if ability.on_gcd:
		hero.cooldowns.trigger_gcd(now, rules.gcd_for(hero) * hero.buffs.cooldown_multiplier(now))
	if ability.water_whole_rope and WaterBending.uses_stance_water(ability):
		WaterBending.send_out(hero, ability, now, target.id if target != null else hero.id)
	var t_id := target.id if target != null else -1
	if not WorldSim.is_mouse_aimed(ability):
		hero.anim.face_until = now + ability.release_delay_seconds # faces its target until it goes off
	emit({"type": "release", "source": hero.id, "ability": ability.id, "target": t_id})
	_emit_fx(hero, ability, ability.fx_cast, target, point)
	_releases.append({"caster": hero.id, "ability": ability, "target": t_id, "aim": point,
			"bonus": hero.buffs.damage_dealt_multiplier(ability.tree, now), "power": 1.0, "crit": false,
			"at": now + ability.release_delay_seconds})
	return AbilityResolver.Result.OK


## Whether `ability` goes at `target` rather than the mouse (AbilityDef.prefers_target):
## a living enemy of the caster.
func _locks_on(caster: Actor, ability: AbilityDef, target: Actor) -> bool:
	return ability.prefers_target and target != null and target != caster and target.alive and caster.is_hostile_to(target)


## Only heroes play timing bars (enemies cast those abilities straight away).
func _has_timing_bar(caster: Actor, ability: AbilityDef) -> bool:
	return caster is Hero and ability.timing_bar != null and rules.timing_bars_enabled 			and (not rules.action_combat or ability.ultimate)


## Starts a cast time, wind-up, channel or timing bar (see AbilityDef). Cast times
## and timing bars only take the GCD now; wind-ups and channels are paid up front.
func _start_timed_cast(caster: Actor, ability: AbilityDef, target: Actor, aim: Variant) -> AbilityResolver.Result:
	# A timing bar aimed on the ground starts even with the cursor beyond range (the
	# final aim comes with the last input, pulled back into range).
	if _has_timing_bar(caster, ability) and aim != null:
		aim = _clamp_aim(caster, ability, aim)
	var r := CastResolver.validate(ctx, caster, ability, target, aim)
	if r != AbilityResolver.Result.OK:
		return r
	var kind := "cast" if ability.cast_seconds > 0.0 else ("windup" if ability.windup_seconds > 0.0 else "channel")
	var seconds: float = ability.cast_seconds if kind == "cast" else (ability.windup_seconds if kind == "windup" else ability.channel_seconds)
	if _has_timing_bar(caster, ability):
		kind = "timing"
		seconds = ability.timing_bar.seconds
	var point: Variant = CastResolver.aim_point(caster, target, aim)
	CastResolver.face_cast(caster, ability, target, aim)
	var gcd_before := caster.cooldowns.gcd_timer()
	if kind == "cast" or kind == "timing":
		if ability.on_gcd:
			caster.cooldowns.trigger_gcd(now, rules.gcd_for(caster) * caster.buffs.cooldown_multiplier(now))
	else:
		AbilityResolver.pay(ctx, caster, ability)
	caster.casting = {"ability": ability, "target": target.id if target != null else -1, "aim": point,
			"kind": kind, "start": now, "end": now + seconds,
			"next_tick": now + (ability.channel_tick_seconds if kind == "channel" else seconds),
			"bonus": caster.buffs.damage_dealt_multiplier(ability.tree, now)}
	if kind == "timing": # the inputs played so far (TimingBarDef.inputs, in order)
		caster.casting.results = []
		caster.casting.next_input = 0
	if kind == "timing" or kind == "cast":
		caster.casting.gcd_before = gcd_before # given back if the player cancels (cancel_bar / cancel_cast)
	# A wound-up swipe or lob shows the tiles it will hit (dodge by leaving them).
	if kind == "windup" and ability.targeting == AbilityDef.TargetingMode.SKILLSHOT and point != null \
			and ability.projectile_speed <= 0.0 and not ability.uses_hitbox():
		caster.casting.tiles = [CastResolver.lob_tile(caster.tile(), point, ability.max_range)] \
				if ability.arc_seconds > 0.0 else CastResolver.skillshot_tiles(ctx, caster, ability, point)
	# A wound-up charge (Searing Dive) shows its lane.
	if kind == "windup" and point != null:
		for e in ability.effects:
			if e.kind == AbilityEffect.Kind.CHARGE_THROUGH:
				caster.casting.tiles = AbilityResolver.charge_swept(caster, AbilityResolver.charge_lane(ctx, caster,
						TileGeometry.snap8(point - Vector2(caster.tile())), int(e.base_amount)))
	if kind != "cast" and kind != "timing":
		caster.buffs.consume_on_cast(ability.tree, now)
	emit({"type": "cast_start", "source": caster.id, "ability": ability.id, "kind": kind,
			"target": caster.casting.target, "end": caster.casting.end,
			"to": target.move.pos if target != null else (Vector2(point) if point is Vector2 or point is Vector2i else caster.move.pos)})
	return AbilityResolver.Result.OK


## Advances every cast in progress: finishes cast times and wind-ups, ticks
## channels, and cancels them when the caster is stunned or a Targeted target
## leaves range or line of sight.
func _update_casts() -> void:
	for id in _sorted(ctx.actors):
		var a: Actor = ctx.actors[id]
		var c: Dictionary = a.casting
		if c.is_empty():
			continue
		if not a.alive or a.buffs.is_stunned(now):
			cancel_cast(a, "stunned")
			continue
		var ability: AbilityDef = c.ability
		var target := get_actor(c.target)
		if c.kind != "windup" and ability.targeting == AbilityDef.TargetingMode.TARGETED and c.target != a.id \
				and CastResolver.validate(ctx, a, ability, target, c.aim, CastResolver.Pay.FREE) != AbilityResolver.Result.OK:
			cancel_cast(a, "target_lost")
			continue
		match c.kind:
			"cast":
				if now + 0.0001 >= c.end:
					a.casting = {}
					var r := _finish_cast(a, ability, target, c.aim, CastResolver.Pay.COMPLETE, c.bonus)
					if r != AbilityResolver.Result.OK:
						emit({"type": "cast_failed", "source": a.id, "ability": ability.id,
								"reason": AbilityResolver.Result.keys()[r].to_lower()})
			"windup":
				if now + 0.0001 >= c.end:
					a.casting = {}
					if a is Enemy and (a as Enemy).def.art != null:
						(a as Enemy).busy_until = now + (a as Enemy).def.art.recovery_for(ability.id)
					var r := _finish_cast(a, ability, target, c.aim, CastResolver.Pay.FREE, c.bonus)
					if r != AbilityResolver.Result.OK:
						emit({"type": "whiff", "source": a.id, "ability": ability.id, "tile": a.tile()})
			"timing":
				# The bar is over (a last press or release may still be on its way):
				# a hold still held is judged as let go at the bar's end, every input
				# not played is a miss.
				if c.has("played") and now + 0.0001 >= c.end:
					# An ultimate played to the end goes off as its bar ends (2026-12-01).
					_finish_timing(a, float(c.played))
				elif now + 0.0001 >= c.end + (0.0 if (ability as AbilityDef).ultimate else rules.timing_press_grace_seconds):
					var bar_end := float(c.end) - float(c.start)
					if c.has("hold_from"):
						_end_hold(a, bar_end)
					_finish_timing(a, bar_end if not c.results.is_empty() else -1.0)
			"channel":
				while not a.casting.is_empty() and now + 0.0001 >= c.next_tick and c.next_tick <= c.end + 0.0001:
					c.next_tick += ability.channel_tick_seconds
					if ability.held and ability.uses_hitbox() and ability.hitbox.is_aimed() \
							and not c.has("steered"):
						# (Once steered it keeps the client's aim: a late steer swung it to the
						# mouse, 2026-12-04.)
						# A held stream (Fire Stream, Airflow) follows where its caster aims, unless
						# the client steers it (channel_aim: Breath of Fire at the nearest enemy).
						c.aim = a.move.pos + Vector2.from_angle(a.aim_angle) * maxf(ability.hitbox.reach, 1.0)
					if ability.channel_mana_per_second > 0.0:
						# Fire Stream drains its mana as it flows; out of mana, it stops.
						var cost := ability.channel_mana_per_second * ability.channel_tick_seconds
						if a.mana + 0.0001 < cost:
							a.casting = {}
							emit({"type": "channel_end", "source": a.id, "ability": ability.id, "why": "mana"})
							break
						a.mana -= cost
					var tick_ok := _finish_cast(a, ability, target, c.aim, CastResolver.Pay.FREE, c.bonus)
					if a is Hero and ability.water_per_tick > 0 and tick_ok == AbilityResolver.Result.OK:
						_to_pouch(a as Hero, ability.water_per_tick) # Leeching Tide draws water home
				if not a.casting.is_empty() and now + 0.0001 >= c.end:
					a.casting = {}
					emit({"type": "channel_end", "source": a.id, "ability": ability.id})


## A right-click on the hero's timing bar, `at` seconds after it started as the
## player saw it (their screen runs a little behind the host, so the client
## measures it). It can't claim a moment the host hasn't reached yet (beyond a
## little clock slack).
func _intent_timing_press(hero: Hero, at: float, aim: Variant = null) -> String:
	var c: Dictionary = hero.casting
	if c.is_empty() or c.kind != "timing" or c.has("hold_from") or c.has("played"):
		return "" # the bar already ended (cancelled, or no press in time), or is held: nothing to say
	_aim_timing_bar(hero, aim)
	at = minf(at, now - float(c.start) + TIMING_CLOCK_SLACK)
	var bar: TimingBarDef = c.ability.timing_bar
	var inputs := bar.inputs()
	var i := bar.input_for_press(c.next_input, at)
	_miss_inputs(c, inputs, i) # windows already over
	if i < inputs.size():
		var input: Dictionary = inputs[i]
		c.next_input = i + 1
		if input.kind == "hold" and TimingBarDef.starts_hold(input, at):
			c.hold_from = at # judged when the button is let go (or the bar ends)
			c.hold_zone = input.zone
			return ""
		if input.kind == "hold":
			c.results.append(TimingBarDef.missed_input("hold", rules.timing_miss_power)) # pressed too early
		else:
			c.results.append(TimingBarDef.tap_result(TimingBarDef.judge_tap(input, at), rules.timing_miss_power))
	if c.next_input >= inputs.size():
		_played_out(hero, at)
	return ""


## Right-click let go, `at` seconds into the bar (as the player saw it).
## The player picked another ability while a timing bar ran: the bar stops without
## going off (nothing was paid: mana and cooldown are paid when it goes off) and the
## global cooldown it started is given back, so the new choice isn't blocked by it.
## Esc: the hero stops casting (walking no longer does). A cast or timing bar has
## paid nothing yet, so its global cooldown is given back; a wind-up or channel was
## paid up front and stays paid.
## The mouse while a channel that follows it flows (Fire Stream): its aim and facing.
## A held channel steered by channel_aim keeps the last aim it was sent (2026-12-04; it
## fell back to its caster's aim angle 0.3 s after the last one, 2026-11-30).


func _intent_channel_aim(hero: Hero, aim: Vector2) -> String:
	var c: Dictionary = hero.casting
	if c.is_empty() or c.kind != "channel" or not c.ability.channel_follows_aim:
		return ""
	c.aim = aim
	c.steered = now # a steered channel keeps the aim it is sent
	CastResolver.face_cast(hero, c.ability, null, aim)
	return ""


func _intent_cancel_cast(hero: Hero) -> String:
	var c: Dictionary = hero.casting
	if c.is_empty():
		return ""
	if c.has("gcd_before"):
		hero.cooldowns.restore_gcd(c.gcd_before)
	cancel_cast(hero, "cancelled")
	return ""


func _intent_cancel_bar(hero: Hero) -> String:
	var c: Dictionary = hero.casting
	if c.is_empty() or c.get("kind", "") != "timing":
		return ""
	hero.cooldowns.restore_gcd(c.get("gcd_before", Vector2.ZERO))
	cancel_cast(hero, "switched")
	return ""


func _intent_timing_release(hero: Hero, at: float, aim: Variant = null) -> String:
	var c: Dictionary = hero.casting
	if c.is_empty() or c.kind != "timing" or not c.has("hold_from"):
		return ""
	_aim_timing_bar(hero, aim)
	at = clampf(at, float(c.hold_from), minf(now - float(c.start) + TIMING_CLOCK_SLACK, float(c.end) - float(c.start)))
	_end_hold(hero, at)
	if c.next_input >= c.ability.timing_bar.inputs().size():
		_played_out(hero, at)
	return ""


## The hold in progress, let go `release` seconds into the bar: its result, by
## accuracy (TimingBarDef.hold_accuracy).
func _end_hold(caster: Actor, release: float) -> void:
	var c: Dictionary = caster.casting
	c.results.append(TimingBarDef.hold_result(TimingBarDef.hold_accuracy(c.hold_zone, c.hold_from, release),
			rules.timing_miss_power))
	c.erase("hold_from")
	c.erase("hold_zone")


## Inputs from c.next_input up to (not including) `upto` were never played: misses.
func _miss_inputs(c: Dictionary, inputs: Array, upto: int) -> void:
	while c.next_input < mini(upto, inputs.size()):
		c.results.append(TimingBarDef.missed_input(inputs[c.next_input].kind, rules.timing_miss_power))
		c.next_input += 1


## Every input of the bar is played: it goes off now, or, for an ultimate, when its
## bar ends (the stance button's hold fills then; 2026-12-01, user).
func _played_out(caster: Actor, at: float) -> void:
	if (caster.casting.ability as AbilityDef).ultimate:
		caster.casting.played = at
	else:
		_finish_timing(caster, at)


## Every input is played (or the bar is over): the rest are misses, and the ability
## goes off with the combined result. `at`: the last press or release (< 0: none).
func _finish_timing(caster: Actor, at: float) -> void:
	var c: Dictionary = caster.casting
	var inputs := (c.ability as AbilityDef).timing_bar.inputs()
	_miss_inputs(c, inputs, inputs.size())
	var r := TimingBarDef.combine(c.results)
	_resolve_timing(caster, r.grade, at, r.power, r.accuracy)


## Aimed abilities (skillshots, ground, and mouse-aimed hitboxes such as Slash's
## cone) aim where the player's cursor was at their last input: the swing or shot
## goes where they point when the bar is done. Ground aims beyond range are pulled
## back to the edge of it. (Slash is Targeted in the sheet, with a cone hitbox, so
## until 2026-11-15 its inputs' aim was ignored and it swung where the key was pressed.)
func _aim_timing_bar(caster: Actor, aim: Variant) -> void:
	var c: Dictionary = caster.casting
	var ability: AbilityDef = c.ability
	if aim == null or not is_mouse_aimed(ability):
		return
	c.aim = _clamp_aim(caster, ability, aim)
	CastResolver._face(caster, c.aim)


## Abilities aimed with the cursor: skillshots, ground abilities and abilities with
## an aimed hitbox (cones, lines, circles, dashes…).
static func is_mouse_aimed(ability: AbilityDef) -> bool:
	if ability.uses_hitbox():
		return ability.hitbox.is_aimed()
	return ability.targeting in [AbilityDef.TargetingMode.SKILLSHOT, AbilityDef.TargetingMode.GROUND]


## `aim` pulled back toward the caster until a ground ability reaches it.
func _clamp_aim(caster: Actor, ability: AbilityDef, aim: Vector2) -> Vector2:
	if ability.targeting != AbilityDef.TargetingMode.GROUND:
		return aim
	var from := Vector2(caster.tile())
	var k := 1.0
	while k > 0.0 and caster.range_to(Vector2i((from + (aim - from) * k).round())) > ability.max_range:
		k -= 0.05
	return from + (aim - from) * maxf(k, 0.0)


const TIMING_CLOCK_SLACK := 0.3


## Ends `caster`'s timing bar and casts its ability: full power for GOOD (a green
## zone), full power and sure crits for PERFECT (a yellow zone, or a hold of
## HOLD_PERFECT accuracy), rules.timing_miss_power for MISS; `power` overrides it
## (a hold in between). `at`: where the press (or the hold's release) was, seconds
## into the bar; < 0: no press. `accuracy`: a hold's, for the result (else -1).
## Mana and cooldown are paid now, like a cast time.
func _resolve_timing(caster: Actor, grade: TimingBarDef.Grade, at: float, power: float = -1.0,
		accuracy: float = -1.0) -> void:
	var c: Dictionary = caster.casting
	var ability: AbilityDef = c.ability
	caster.casting = {}
	if power < 0.0:
		power = rules.timing_miss_power if grade == TimingBarDef.Grade.MISS else 1.0
	emit({"type": "timing_result", "source": caster.id, "ability": ability.id,
			"grade": TimingBarDef.grade_name(grade), "at": at, "accuracy": accuracy})
	if ability.release_delay_seconds > 0.0 and caster is Hero:
		# Released: the animation and its effect start now, for every player; the
		# ability goes off on its strike (the rock leaves the fist, the lash snaps).
		emit({"type": "release", "source": caster.id, "ability": ability.id, "target": c.target})
		_emit_fx(caster, ability, ability.fx_cast, get_actor(c.target), c.aim)
		_releases.append({"caster": caster.id, "ability": ability, "target": c.target, "aim": c.aim,
				"bonus": c.bonus * power, "power": power, "crit": grade == TimingBarDef.Grade.PERFECT,
				"at": now + ability.release_delay_seconds})
		return
	ctx.force_crit = grade == TimingBarDef.Grade.PERFECT
	ctx.timing_power = power # healing and shields (damage: through the bonus)
	var r := _finish_cast(caster, ability, get_actor(c.target), c.aim, CastResolver.Pay.COMPLETE, c.bonus * power)
	ctx.force_crit = false
	ctx.timing_power = 1.0
	if r != AbilityResolver.Result.OK:
		emit({"type": "cast_failed", "source": caster.id, "ability": ability.id,
				"reason": AbilityResolver.Result.keys()[r].to_lower()})


## Released abilities whose strike has come go off now. Range isn't checked again
## (it was valid when released, like a locked-on throw); a dead caster or target
## stops it.
func _update_delayed_casts() -> void:
	var waiting: Array = []
	for d in _delayed_casts:
		if now + 0.0001 < d.at:
			waiting.append(d)
			continue
		var hero: Hero = _heroes.get(int(d.hero))
		if hero == null or not hero.alive:
			continue
		var reason := _intent_cast(hero, d.ability, int(d.target), d.aim)
		if reason != "":
			emit({"type": "rejected", "target": hero.id, "reason": reason, "intent": "cast"})
	_delayed_casts = waiting


func _update_releases() -> void:
	var waiting: Array = []
	for r in _releases:
		if now + 0.0001 < r.at:
			waiting.append(r)
			continue
		var caster := get_actor(r.caster)
		if caster == null:
			continue
		ctx.force_crit = r.crit
		ctx.timing_power = r.power
		ctx.release_locked = true
		_release_events = []
		var locked := get_actor(r.target)
		if _locks_on(caster, r.ability, locked):
			r.aim = locked.move.pos # where it is now: the whip follows it
			ctx.locked_target = locked
		var res := _finish_cast(caster, r.ability, get_actor(r.target), r.aim, CastResolver.Pay.COMPLETE, r.bonus)
		ctx.locked_target = null
		if caster is Hero and r.ability.water_back == AbilityDef.WaterBack.UNUSED_HEAL \
				and (caster as Hero).water_out.get("ability", &"") == r.ability.id:
			# Healing Touch: the share of the heal full health turned away comes back.
			var full := 0.0
			var healed := 0.0
			for e in _release_events:
				if e.type == "heal" and e.get("ability", &"") == r.ability.id:
					full += float(e.get("full", e.amount))
					healed += float(e.amount)
			_settle_water_out(caster as Hero, 1.0 - healed / full if full > 0.0 else 1.0)
		ctx.release_locked = false
		ctx.force_crit = false
		ctx.timing_power = 1.0
		if res != AbilityResolver.Result.OK:
			emit({"type": "cast_failed", "source": caster.id, "ability": r.ability.id,
					"reason": AbilityResolver.Result.keys()[res].to_lower()})
	_releases = waiting


## Jet Propulsion ended (fire physics): the hero comes down on the nearest walkable tile
## (from where it hovers, out to 6 tiles).
func _land_from_flight(hero: Hero) -> void:
	var t := hero.tile()
	if grid.is_walkable(t) and not Mover.blocks(grid, t, grid.height_at(t), 99, false):
		hero.move.ground_h = grid.height_at(t)
		return
	for r in range(1, 7):
		var best := Vector2i(-1, -1)
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var c := t + Vector2i(dx, dy)
				if grid.in_bounds(c) and grid.is_walkable(c) and not is_occupied(c) \
						and (best.x < 0 or Vector2(c).distance_to(hero.move.pos) < Vector2(best).distance_to(hero.move.pos)):
					best = c
		if best.x >= 0:
			hero.move.place(best)
			hero.move.ground_h = grid.height_at(best)
			emit({"type": "landed", "target": hero.id, "tile": best})
			return


## A Fire ability went off (fire physics): what every player needs to play its look on
## their own GPU: where from, the aimed point (the mouse's floor point, else the target,
## else ahead), the caster's Fire Mastery and the host's time. Gameplay never reads it.
func _add_fire_look(e: Dictionary) -> void:
	var ability: AbilityDef = ContentDB.abilities.get(StringName(e.get("ability", "")))
	var caster: Actor = get_actor(int(e.get("source", -1)))
	if ability == null or caster == null or ability.tree != "Fire": # Air: _add_air_look
		return
	var target: Actor = get_actor(int(e.get("target", -1)))
	var to: Vector2 = caster.move.pos + caster.facing_vector() * 3.0
	if _cast_aims.has(caster.id):
		to = _cast_aims[caster.id]
	# A targeted ability's look goes to its target (2026-11-30: Phoenix Kick's leap was
	# drawn toward the mouse while the hero leapt at the enemy).
	if target != null and target != caster and (not ability.uses_hitbox() \
			or ability.hitbox.shape == HitboxDef.Shape.TARGETED):
		to = target.move.pos
	e["fire"] = true
	e["from"] = caster.move.pos
	e["to"] = to
	e["at"] = now
	e["h"] = float(caster.move.ground_h)
	e["mastery"] = Mastery.total(caster, "Fire", now) if caster is Hero else 0.0
	e["size"] = float(_cast_sizes.get(caster.id, 1.0))
	if caster.move.gliding:
		e["land"] = caster.move.to_point # a leap under way: where it really lands


## Earth looks released ahead of their hit (Rock Throw's throw): caster id -> the
## ability, so the cast that follows doesn't start its look again.
var _earth_released := {}


## An Earth ability was released or went off (earth bench, 2026-12-05): its look's data
## for every player (`earth`: from, to, the caster's Earth Mastery, the hold's size,
## a seed; each client builds its chunks, dust and cracks from these).
func _add_earth_look(e: Dictionary) -> void:
	var ability: AbilityDef = ContentDB.abilities.get(StringName(e.get("ability", "")))
	var caster: Actor = get_actor(int(e.get("source", -1)))
	if ability == null or caster == null or ability.tree != "Earth":
		return
	if e.get("type", "") == "cast" and _earth_released.get(caster.id, &"") == ability.id:
		_earth_released.erase(caster.id) # its look began on the release
		return
	if e.get("type", "") == "release":
		_earth_released[caster.id] = ability.id
	e["earth"] = earth_look(caster, ability, get_actor(int(e.get("target", -1))))


## The look data of `ability` cast by `caster` now (also sent as a hold begins).
func earth_look(caster: Actor, ability: AbilityDef, target: Actor = null) -> Dictionary:
	var to: Vector2 = caster.move.pos + caster.facing_vector() * 3.0
	if _cast_aims.has(caster.id):
		to = _cast_aims[caster.id]
	if target != null and target != caster and (not ability.uses_hitbox() \
			or ability.hitbox.shape == HitboxDef.Shape.TARGETED):
		to = target.move.pos
	var extra := {}
	if ability.uses_hitbox() and ability.hitbox.shape == HitboxDef.Shape.PROJECTILE:
		# A straight throw (Rock Throw, 2026-12-12): where it will stop, the first foe on
		# its line or a wall, and how long it flies, so the look breaks where the hit lands.
		var d: Vector2 = to - caster.move.pos
		if d.length() < 0.01:
			d = caster.facing_vector()
		d = d.normalized()
		var reach := Hitbox.clear_distance(grid, caster.move.pos, d, ability.hitbox.reach, rules.los_height_tolerance)
		for id in _sorted(ctx.actors):
			var a: Actor = ctx.actors[id]
			if not a.alive or a == caster or not caster.is_hostile_to(a):
				continue
			var off: Vector2 = a.move.pos - caster.move.pos
			var along := off.dot(d)
			if along > 0.0 and along < reach and absf(off.cross(d)) <= a.move.radius + ability.hitbox.size:
				reach = along
		to = caster.move.pos + d * reach
		extra = {"straight": true, "flight": reach / maxf(ability.hitbox.speed, 0.1)}
	var out := {"source": caster.id, "ability": ability.id, "from": caster.move.pos, "to": to,
			"target": target.id if target != null else -1, "at": now, "h": float(caster.move.ground_h),
			"mastery": Mastery.total(caster, "Earth", now) if caster is Hero else 0.0,
			"size": float(_cast_sizes.get(caster.id, 1.0)), "face": caster.facing_angle,
			"seed": int(hash([caster.id, ability.id, snappedf(now, 0.001)])) & 0x7fffffff}
	out.merge(extra)
	return out


## A hold intent (earth bench, 2026-12-05): the hero began (`on`) or stopped holding an
## ability's button (a hold or a charge, client side); every player's view plays its
## hold (Hero.anim "hold": its windup, Earthquake's fan of cracks, Rock Throw's rock).
func _intent_hold(hero: Hero, ability_id: StringName, on: bool) -> String:
	var ability: AbilityDef = ContentDB.abilities.get(ability_id)
	if ability == null:
		return "unknown_ability"
	if on:
		if not hero.alive:
			return "dead"
		hero.anim.hold = ability_id
		hero.anim.hold_at = now
		var e := {"type": "hold", "source": hero.id, "ability": ability_id}
		if ability.tree == "Earth":
			e["earth"] = earth_look(hero, ability)
		emit(e)
		return ""
	if hero.anim.get("hold", &"") == ability_id:
		hero.anim.hold = &""
		emit({"type": "hold_end", "source": hero.id, "ability": ability_id, "cast": false})
	return ""


## An Air ability went off (air physics): the look's data for every player (from, to, the
## caster's Air Mastery, the host's time; each client runs the air from these), and the
## host's air rules (AirHostRules: stagger, mist heal, water ripped, cut or pinned).
func _add_air_look(e: Dictionary) -> void:
	var ability: AbilityDef = ContentDB.abilities.get(StringName(e.get("ability", "")))
	var caster: Actor = get_actor(int(e.get("source", -1)))
	if ability == null or caster == null or ability.tree != "Air":
		return
	var target: Actor = get_actor(int(e.get("target", -1)))
	var to: Vector2 = caster.move.pos + caster.facing_vector() * 3.0
	if _cast_aims.has(caster.id):
		to = _cast_aims[caster.id]
	if target != null and target != caster and not ability.uses_hitbox():
		to = target.move.pos
	var mastery := Mastery.total(caster, "Air", now) if caster is Hero else 0.0
	e["air"] = true
	e["from"] = caster.move.pos
	e["to"] = to
	e["at"] = now
	e["mastery"] = mastery
	if ability.id == &"A15":
		e["eye"] = caster is Hero and (caster as Hero).mastered.has(&"A21") # the Eye of the Storm's look
	if not e.get("whiff", false): # a whiff only shows (nobody to hit)
		AirHostRules.on_cast(self, caster, ability, to, mastery, target)


## A Water ability went off (the Water bench port): the look's data for every player
## (from, to, the caster's Water Mastery, its scheme, a seed and the host's time; each client
## builds the water from these), and the host's water rules (WaterHostRules).
func _add_water_look(e: Dictionary) -> void:
	var ability: AbilityDef = ContentDB.abilities.get(StringName(e.get("ability", "")))
	var caster: Actor = get_actor(int(e.get("source", -1)))
	if ability != null and caster != null and ability.water_look != &"" and WaterLook.has(ability.water_look):
		_add_borrowed_water_look(e, ability, caster)
		return
	if ability == null or caster == null or ability.tree != "Water" or not WaterLook.has(ability.id):
		return
	var target: Actor = get_actor(int(e.get("target", -1)))
	var to: Vector2 = caster.move.pos + caster.facing_vector() * 3.0
	if _cast_aims.has(caster.id):
		to = _cast_aims[caster.id]
	if target != null and target != caster and not ability.uses_hitbox():
		to = target.move.pos
	e["water"] = true
	e["from"] = caster.move.pos
	e["to"] = to
	e["at"] = now
	e["h"] = float(caster.move.ground_h)
	e["mastery"] = Mastery.total(caster, "Water", now) if caster is Hero else 0.0
	e["scheme"] = String((caster as Hero).passive) if caster is Hero else ""
	e["seed"] = int(tick_count * 7919 + caster.id * 104729) & 0x7fffffff
	if not e.get("whiff", false):
		WaterAbilities.on_cast(self, caster, ability, to, target, e)


## An enemy's water attack drawn with a hero Water ability's look (AbilityDef.water_look):
## the look's data only (no Water host rules: the ability's own effects already hit).
func _add_borrowed_water_look(e: Dictionary, ability: AbilityDef, caster: Actor) -> void:
	var target: Actor = get_actor(int(e.get("target", -1)))
	var to: Vector2 = caster.move.pos + caster.facing_vector() * 3.0
	if _cast_aims.has(caster.id):
		to = _cast_aims[caster.id]
	if target != null and target != caster:
		to = target.move.pos
	e["water"] = true
	e["look"] = ability.water_look
	e["from"] = caster.move.pos
	e["to"] = to
	e["at"] = now
	e["h"] = float(caster.move.ground_h)
	e["mastery"] = 0.0
	e["scheme"] = ""
	e["seed"] = int(tick_count * 7919 + caster.id * 104729) & 0x7fffffff
	if ability.water_look_seconds > 0.0:
		e["look_seconds"] = ability.water_look_seconds
		e["until"] = now + ability.water_look_seconds
	# A wave stops where the attack ends: its reach, or the aimed spot if nearer.
	var reach := ability.hitbox.reach if ability.hitbox != null and ability.hitbox.reach > 0.0 else float(ability.max_range)
	if reach > 0.0:
		e["stop"] = minf(reach, caster.move.pos.distance_to(to) + 0.5)


## An effect (FxDef id) for every player: from the caster toward its target (else
## the aim, else ahead), on the host's clock.
func _emit_fx(caster: Actor, ability: AbilityDef, fx: StringName, target: Actor, aim: Variant) -> void:
	if fx == &"" or caster == null:
		return
	var to: Vector2 = caster.move.pos + caster.facing_vector()
	if target != null and target != caster:
		to = target.move.pos
	elif aim is Vector2 or aim is Vector2i:
		to = Vector2(aim)
	var e := {"type": "fx", "fx": fx, "source": caster.id, "ability": ability.id, "from": caster.move.pos, "to": to,
			"at": now, "target": target.id if target != null else -1}
	e.merge(shape_fx_data(caster, ability, fx, target, aim), true)
	emit(e)


## What players need to rebuild a code-drawn effect's shape the same way (stance
## rework phase 4): a ribbon's end (where its hitbox stops: the target, the first
## unit in its way, a wall, or its range), its full reach and a seed; a front's rays;
## a ring's radius.
func shape_fx_data(caster: Actor, ability: AbilityDef, fx_id: StringName, target: Actor, aim: Variant) -> Dictionary:
	var fx: FxDef = ContentDB.effects.get(fx_id)
	if fx == null:
		return {}
	var hb: HitboxDef = ability.hitbox if ability.hitbox != null else ability.sheet_hitbox
	var reach := hb.reach if hb != null else float(ability.max_range)
	var from := caster.move.pos
	var point: Vector2 = from + caster.facing_vector()
	if target != null and target != caster:
		point = target.move.pos
	elif aim is Vector2 or aim is Vector2i:
		point = Vector2(aim)
	var dir := (point - from).normalized() if point.distance_to(from) > 0.001 else caster.facing_vector()
	var tol := rules.los_height_tolerance
	if fx.ribbon:
		var end := point
		if fx.path == FxDef.Path.LINE and (target == null or target == caster):
			var clear := Hitbox.clear_distance(grid, from, dir, reach, tol)
			end = from + dir * clear
			if hb == null or not hb.pierce:
				var nearest := clear
				for a: Actor in ctx.actors.values():
					if a == caster or not a.alive or not a.is_hostile_to(caster):
						continue
					var along := (a.move.pos - from).dot(dir)
					if along > 0.0 and along < nearest and absf((a.move.pos - from).cross(dir)) <= a.move.radius + 0.3:
						nearest = along
				end = from + dir * nearest
		# The seed comes from the cast, not the combat dice (which it would shift).
		return {"to": end, "reach": reach, "seed": absi(hash([ability.id, caster.id, roundi(now * 1000.0)])) % 100000}
	if fx.front:
		var angle := hb.angle if hb != null and hb.shape == HitboxDef.Shape.CONE else 0.0
		var width := hb.width if hb != null and hb.width > 0.0 else 1.0
		var length := minf(from.distance_to(point), reach) if target != null and target != caster else reach
		return {"rays": FrontRays.rays(grid, from, dir, length, angle, width, tol, fx.ray_spacing)}
	if fx.tile_mode == FxDef.TileMode.RING or fx.tile_mode == FxDef.TileMode.SENSE:
		return {"radius": hb.radius if hb != null and hb.radius > 0.0 else 3.0, "to": from}
	return {}


func cancel_cast(actor: Actor, reason: String) -> void:
	if actor.casting.is_empty():
		return
	emit({"type": "cast_cancel", "source": actor.id, "ability": actor.casting.ability.id, "reason": reason})
	actor.casting = {}


func _finish_cast(caster: Actor, ability: AbilityDef, target: Actor, aim: Variant, pay_mode: CastResolver.Pay,
		bonus: float = -1.0) -> AbilityResolver.Result:
	var off_shield := caster is Hero and WaterBending.from_shield(caster as Hero, ability)
	if off_shield:
		ctx.cast_from = _shard_from_shield(caster as Hero, target, aim)
	var out := CastResolver.cast(ctx, caster, ability, target, aim, pay_mode, bonus)
	ctx.cast_from = {}
	if off_shield and out.result == AbilityResolver.Result.OK:
		_take_from_shield(caster as Hero, ability.water_cost)
	_release_events.append_array(out.events)
	_emit_resolved(out.events)
	if out.result != AbilityResolver.Result.OK:
		return out.result
	if out.projectile != null:
		var p: Projectile = out.projectile
		p.id = _next_projectile_id
		_next_projectile_id += 1
		_projectiles.append(p)
		emit({"type": "projectile", "projectile": p.to_dict()})
	elif out.pending != null:
		_pending_hits.append(out.pending)
	else:
		_credit_mastery(caster, ability, out.events)
	# A leap's landing hit (Phoenix Kick), where and when it comes down.
	if ability.landing_ability != null:
		for ev in out.events:
			if str(ev.get("type", "")) == "dash" and ev.has("end"):
				var hit := {"caster": caster.id, "ability": ability.landing_ability, "at": now + float(ev.get("seconds", 0.35)),
						"bonus": 1.0, "circle": [Vector2(ev.end), ability.landing_radius]}
				if ability.landing_zone_ability != null and ability.landing_zone_seconds > 0.0:
					hit.zone = {"ability": ability, "trail": _segment_tiles(Vector2(ev.get("from_pos", ev.get("from", caster.move.pos))), Vector2(ev.end))}
				_pending_hits.append(hit)
	if not ctx.release_locked:
		_emit_fx(caster, ability, ability.fx_cast, target, aim) # released ones played theirs at the release
	if ability.slides_pillar_tiles > 0:
		_try_slide_pillar(caster, ability, aim)
	return out.result


## Telegraphed areas and lobbed shots in flight, as plain data for clients:
## [{"source", "ability", "tiles", "at"}].
func pending_hits() -> Array:
	var out := _pending_hits.map(func(h): return {"source": h.caster, "ability": h.ability.id,
			"tiles": h.get("tiles", []), "at": h.at, "outline": h.get("outline", PackedVector2Array()),
			"from": h.get("from", Vector2.ZERO), "start": h.get("start", h.at),
			"to": h.circle[0] if h.has("circle") else Vector2.ZERO, "drop": h.get("drop", false),
			"follow": h.get("follow", -1), "radius": h.circle[1] if h.has("circle") else 0.0})
	# Wind-ups aimed at the ground (Grizzlehide's Charge) or swipes (Crushing Blow,
	# Cleave) are telegraphed too.
	for id in _sorted(ctx.actors):
		var a: Actor = ctx.actors[id]
		var c: Dictionary = a.casting
		if c.is_empty() or c.kind != "windup":
			continue
		if c.ability.uses_hitbox() and c.ability.hitbox.is_aimed() or (c.ability.hitbox != null \
				and c.ability.hitbox.shape == HitboxDef.Shape.SELF_CIRCLE):
			# A free-movement wind-up shows the shape it will hit, aimed where it was aimed.
			var point: Vector2 = c.aim if c.aim is Vector2 else (Vector2(c.aim) if c.aim is Vector2i \
					else (get_actor(c.get("target", -1)).move.pos if get_actor(c.get("target", -1)) != null else a.move.pos + a.facing_vector()))
			out.append({"source": a.id, "ability": c.ability.id, "tiles": [], "at": c.end,
					"outline": HitboxResolver.shape_outline(ctx, a, c.ability, point)})
			continue
		if c.has("tiles"):
			out.append({"source": a.id, "ability": c.ability.id, "tiles": c.tiles, "at": c.end})
		elif c.ability.targeting == AbilityDef.TargetingMode.GROUND and c.aim != null:
			var center := Vector2i(roundi(c.aim.x), roundi(c.aim.y))
			out.append({"source": a.id, "ability": c.ability.id,
					"tiles": CastResolver.area_tiles(grid, center, c.ability.area_radius, c.ability.area_diamond), "at": c.end})
	return out


func _update_pending_hits() -> void:
	var waiting: Array = []
	for h in _pending_hits:
		if h.has("follow") and h.has("circle"):
			# Boulder Crush (2026-12-12): it hovers over its target, following it, until it falls.
			var followed := get_actor(int(h.follow))
			if followed != null and followed.alive:
				h.circle[0] = followed.move.pos
				h.outline = Hitbox.outline("circle", followed.move.pos, Vector2.RIGHT, h.circle[1], 0.0, followed.move.pos)
		if now + 0.0001 < h.at:
			waiting.append(h)
			continue
		var caster := get_actor(h.caster)
		if caster == null:
			continue
		var events: Array[Dictionary] = []
		ctx.damage_bonus = h.bonus
		ctx.force_crit = h.get("force_crit", false)
		if h.has("circle"):
			ctx.continuous = true
			ctx.cast_point = h.circle[0]
			ctx.cast_vec = (h.circle[0] - caster.move.pos).normalized() if h.circle[0] != caster.move.pos else Vector2.RIGHT
			HitboxResolver.hit_circle(ctx, caster, h.ability, h.circle[0], h.circle[1], events)
			ctx.continuous = false
			if h.has("zone"):
				_landing_zone(caster, h.zone.ability, h.zone.trail, h.circle[0], h.circle[1])
		else:
			CastResolver.hit_tiles(ctx, caster, h.ability, h.tiles, h.grace, events)
		ctx.damage_bonus = 1.0
		ctx.spent_points = 0
		ctx.force_crit = false
		_emit_resolved(events)
		_credit_mastery(caster, h.ability, events)
		if h.ability.fx_land != &"" and h.has("circle"):
			emit({"type": "fx", "fx": h.ability.fx_land, "source": caster.id, "ability": h.ability.id,
					"from": h.circle[0], "to": h.circle[0], "at": now})
		if h.ability.fx_tiles != &"" and h.has("tiles") and not h.tiles.is_empty():
			emit({"type": "fx", "fx": h.ability.fx_tiles, "source": caster.id, "ability": h.ability.id,
					"tiles": h.tiles.duplicate(), "at": now})
	_pending_hits = waiting


## Projectiles currently in flight.
func projectiles() -> Array[Projectile]:
	return _projectiles


## Per-use tree Mastery for a hero's ability use, judged from what it did:
## hitting an enemy near the hero's level, or healing/buffing while in combat.
func _credit_mastery(caster: Actor, ability: AbilityDef, events: Array) -> void:
	if not (caster is Hero) or not ability.is_tree_ability():
		return
	var hero := caster as Hero
	var levels: Array = []
	var helped := false
	for e in events:
		if e.get("source", -1) != hero.id:
			continue
		var t := get_actor(e.get("target", -1))
		if t is Enemy:
			if not (t as Enemy).def.training_dummy: # practice gives no Mastery
				levels.append((t as Enemy).level)
		elif t != null and e.type in ["heal", "buff", "shield"] and hero.in_combat(now):
			helped = true
	for e in TreeRules.on_use(hero, ability, levels, helped, rules):
		emit(e)


## Emits resolution events and handles any deaths among them, then whatever the
## resolution asked the world to do (terrain, ground zones, counters).
func _emit_resolved(events: Array) -> void:
	for event in events:
		emit(event)
		if event.type == "death":
			_on_death(get_actor(event.target))
	_handle_requests()


func _handle_requests() -> void:
	while not ctx.requests.is_empty():
		var r: Dictionary = ctx.requests.pop_front()
		match r.type:
			"terrain":
				_raise_terrain(r)
			"zone":
				_ground_zones.append({"source": r.source, "tiles": r.tiles, "ability": r.ability,
						"zone_ability": r.zone_ability, "tick": r.tick, "next_tick": now + r.tick,
						"until": r.until, "bonus": r.bonus})
				emit({"type": "zone", "source": r.source, "ability": r.ability.id, "tiles": r.tiles, "until": r.until})
			"duel_yield":
				for d in _duels:
					if d.state == "live" and (d.a == r.loser or d.b == r.loser):
						_end_duel(d, r.winner, r.loser, "yield")
			"counter":
				var owner := get_actor(r.owner)
				var attacker := get_actor(r.target)
				if owner != null and owner.alive and attacker != null and attacker.alive and r.ability != null:
					_finish_cast(owner, r.ability, attacker, null, CastResolver.Pay.FREE)


## Raises `tiles` by `levels` until `until` (a wyrm's emerge throwing its tile up,
## the Golem's earth walls: `blocks` makes them walls).
func raise_terrain(source: int, tiles: Array, levels: int, until: float, ability: StringName,
		blocks := false) -> void:
	_raise_terrain({"source": source, "tiles": tiles, "levels": levels, "blocks": blocks,
			"until": until, "ability": ability})


## Temporary terrain: raises (or lowers) tiles, optionally making them walls.
## Units on raised tiles ride up with them. Restored when it expires.
func _raise_terrain(r: Dictionary) -> void:
	var delta := {}
	var blocked := {}
	for t in r.tiles:
		if not grid.has_tile(t): # off the map or a hole: nothing to raise
			continue
		if not _terrain_base_walkable.has(t):
			_terrain_base_walkable[t] = grid.is_walkable(t)
		var h := grid.height_at(t)
		var new_h := maxi(h + int(r.levels), 0)
		delta[t] = new_h - h # what this change really added (lowering stops at 0)
		var walkable := grid.is_walkable(t)
		if r.blocks and not is_occupied(t):
			blocked[t] = true
			walkable = false
		grid.set_tile(t, new_h, walkable)
	if delta.is_empty():
		return
	_terrain.append({"delta": delta, "blocked": blocked, "until": r.until, "source": r.source, "ability": r.ability})
	emit({"type": "terrain", "source": r.source, "ability": r.ability, "tiles": delta.keys(), "levels": r.levels,
			"until": r.until})


# --- Sliding pillars (2026-11-22, Earth's Stone Fist) ----------------------------
# Punching your own raised tile (Raise Pillar) slides it along the punch's 8-way
# direction, a tile every CombatRules.pillar_slide_tile_seconds, for the ability's
# slides_pillar_tiles. It stops at the map's edge, a wall, a rise of more than one
# level, or a unit: an enemy it runs into takes pillar_slide_damage per pillar
# level and is knocked back pillar_slide_knockback tiles.

## [{"change": the _terrain entry, "tile", "dir": Vector2i, "left", "next", "source", "ability"}]
var _slides: Array = []


func _try_slide_pillar(caster: Actor, ability: AbilityDef, aim: Variant) -> void:
	var toward: Vector2 = caster.move.pos + caster.facing_vector()
	if aim is Vector2 or aim is Vector2i:
		toward = Vector2(aim)
	var v: Vector2 = toward - caster.move.pos
	if v.length() < 0.01:
		v = caster.facing_vector()
	var dir := TileGeometry.snap8(v)
	if dir == Vector2i.ZERO:
		return
	var reaches := [0.8, 1.4]
	if ability.hitbox != null and ability.hitbox.reach > 1.5:
		reaches.append(ability.hitbox.reach) # Stone Punch's wider area (2026-12-12)
	for reach in reaches:
		var t := MoveState.tile_of(caster.move.pos + v.normalized() * reach)
		for change in _terrain:
			if change.get("source", -1) == caster.id and change.delta.has(t) and int(change.delta[t]) > 0 \
					and not _slides.any(func(s): return s.change == change):
				# A Protection Wall moves as one piece (2026-12-12); a pillar on its own.
				var tiles: Array = change.delta.keys() if change.get("ability", &"") == &"E05" else [t]
				_slides.append({"change": change, "tile": t, "tiles": tiles, "dir": dir, "left": ability.slides_pillar_tiles,
						"next": now + rules.pillar_slide_tile_seconds, "source": caster.id, "ability": ability})
				emit({"type": "pillar_slide", "source": caster.id, "tile": t, "dir": dir})
				return


func _update_slides() -> void:
	var going: Array = []
	for s in _slides:
		var change: Dictionary = s.change
		if not _terrain.has(change) or not change.delta.has(s.tile):
			continue # it came down meanwhile
		while now + 0.0001 >= s.next and s.left > 0:
			s.next += rules.pillar_slide_tile_seconds
			if not _slide_step(s):
				s.left = 0
				break
			s.left -= 1
		if s.left > 0:
			going.append(s)
	_slides = going


## Moves a sliding pillar one tile. False if it stopped.
func _slide_step(s: Dictionary) -> bool:
	var change: Dictionary = s.change
	var group: Array = s.get("tiles", [s.tile]).filter(func(t): return change.delta.has(t))
	if group.is_empty():
		return false
	var own := {}
	for t in group:
		own[t] = true
	# Every tile of the piece must have somewhere to go (its own tiles don't count).
	for from in group:
		var to: Vector2i = from + s.dir
		var ground := grid.height_at(from) - int(change.delta[from])
		if own.has(to):
			continue
		if not grid.has_tile(to) or not _terrain_base_walkable.get(to, grid.is_walkable(to)) \
				or grid.height_at(to) > ground + 1 or _terrain.any(func(c): return c.delta.has(to)):
			return false
	# A unit in the way is hurt and knocked back, and the piece stops.
	var stopped := false
	for from in group:
		var to: Vector2i = from + s.dir
		if own.has(to):
			continue
		var hit := _unit_on(to)
		if hit == null:
			continue
		stopped = true
		var caster := get_actor(s.source)
		if caster != null and caster.is_hostile_to(hit) and not hit.evading:
			var events: Array[Dictionary] = []
			AbilityResolver._impact(ctx, caster, s.ability, hit, rules.pillar_slide_damage * int(change.delta[from]), events)
			var r := Hitbox.slide(ctx, hit, Vector2(s.dir).normalized(), float(rules.pillar_slide_knockback), 0.15)
			events.append({"type": "pushed", "source": caster.id, "target": hit.id, "ability": s.ability.id,
					"from": MoveState.tile_of(r.from), "to": MoveState.tile_of(r.end), "end": r.end,
					"stopped_by": r.stopped_by})
			_emit_resolved(events)
	if stopped:
		return false
	# Down where it was, up where it goes: every tile first down, then up one along.
	var moved := []
	for from in group:
		var levels := int(change.delta[from])
		var ground := grid.height_at(from) - levels
		moved.append({"to": from + s.dir, "levels": levels, "blocked": change.blocked.has(from)})
		change.delta.erase(from)
		change.blocked.erase(from)
		grid.set_tile(from, ground, _terrain_base_walkable.get(from, true))
		if not _terrain.any(func(c): return c.delta.has(from)):
			_terrain_base_walkable.erase(from)
	var gone := group.filter(func(t): return not moved.any(func(m): return m.to == t))
	var arrived := []
	for m in moved:
		var to: Vector2i = m.to
		_terrain_base_walkable[to] = _terrain_base_walkable.get(to, grid.is_walkable(to))
		grid.set_tile(to, grid.height_at(to) + int(m.levels), grid.is_walkable(to) and not m.blocked)
		change.delta[to] = int(m.levels)
		if m.blocked:
			change.blocked[to] = true
		arrived.append(to)
	s.tile = s.tile + s.dir
	s.tiles = arrived
	if not gone.is_empty():
		emit({"type": "terrain_end", "tiles": gone})
	var levels_of: int = int(moved[0].levels)
	emit({"type": "terrain", "source": s.source, "ability": change.get("ability", &"E03"), "tiles": arrived,
			"levels": levels_of, "until": change.until})
	return true


## A living unit whose body covers tile `t`, or null.
func _unit_on(t: Vector2i) -> Actor:
	for id in _sorted(ctx.actors):
		var a: Actor = ctx.actors[id]
		if a.alive and a.covers(t):
			return a
	return null

## Each change expires on its own: its height is taken off again, so stacked
## pillars come down one by one and the ground ends where it started.
func _update_terrain_and_zones() -> void:
	_update_slides()
	var ended: Array = []
	for i in range(_terrain.size() - 1, -1, -1):
		if now + 0.0001 >= _terrain[i].until:
			ended.append(_terrain[i])
			_terrain.remove_at(i)
	for change in ended:
		for t in change.delta:
			var still_blocked := false
			var still_changed := false
			for other in _terrain:
				if other.delta.has(t):
					still_changed = true
					still_blocked = still_blocked or other.blocked.has(t)
			var walkable: bool = _terrain_base_walkable.get(t, true) and not still_blocked
			grid.set_tile(t, maxi(grid.height_at(t) - int(change.delta[t]), 0), walkable)
			if not still_changed:
				_terrain_base_walkable.erase(t)
		emit({"type": "terrain_end", "tiles": change.delta.keys()})
	var active: Array = []
	for z in _ground_zones:
		var owner := get_actor(z.source)
		while owner != null and now + 0.0001 >= z.next_tick and z.next_tick <= z.until + 0.0001:
			z.next_tick += z.tick
			var events: Array[Dictionary] = []
			ctx.damage_bonus = z.bonus
			for t in z.tiles:
				for a in CastResolver.actors_on(ctx, t, owner, z.zone_ability, 0.0):
					if a is Enemy and (a as Enemy).airborne(now):
						continue # fliers pass over burning ground
					AbilityResolver.apply_effects(ctx, owner, z.zone_ability, a, events)
			ctx.damage_bonus = 1.0
			ctx.spent_points = 0
			_emit_resolved(events)
			_credit_mastery(owner, z.ability, events)
		if owner != null and now + 0.0001 < z.until:
			active.append(z)
	_ground_zones = active


## Tiles changed by abilities right now, for clients: [[tile, height, walkable]].
func changed_terrain() -> Array:
	var tiles := {}
	for change in _terrain:
		for t in change.delta:
			tiles[t] = true
	return tiles.keys().map(func(t): return [t, grid.height_at(t), grid.is_walkable(t)])


## Ground zones for clients: [{"source", "ability", "tiles", "until"}].
func ground_zones() -> Array:
	return _ground_zones.map(func(z): return {"source": z.source, "ability": z.ability.id, "tiles": z.tiles,
			"until": z.until})


## Moves every projectile along its path; the first affected actor on a tile it
## reaches takes the hit. Spent or blocked projectiles disappear.
func _update_projectiles() -> void:
	var flying: Array[Projectile] = []
	for p in _projectiles:
		var caster := get_actor(p.caster_id)
		if caster == null:
			continue
		if p.continuous:
			if _fly_continuous(p, caster):
				flying.append(p)
			continue
		if p.ability.targeting != AbilityDef.TargetingMode.LEGACY:
			if _fly_skillshot(p, caster):
				flying.append(p)
			continue
		var hit: Actor = null
		var reached := p.tile_index_at(now)
		for i in range(maxi(p.checked, 0), reached + 1):
			hit = AbilityShapes.actor_at(ctx, p.path[i], caster, p.ability)
			if hit != null:
				reached = i
				break
		p.checked = maxi(reached, p.checked)
		if hit != null:
			var events: Array[Dictionary] = []
			AbilityResolver.apply_effects(ctx, caster, p.ability, hit, events)
			emit({"type": "projectile_end", "id": p.id, "tile": hit.tile(), "target": hit.id})
			_emit_resolved(events)
			_credit_mastery(caster, p.ability, events)
		elif p.is_spent(now):
			var end_tile := p.path[p.path.size() - 1] if not p.path.is_empty() else p.origin
			emit({"type": "projectile_end", "id": p.id, "tile": end_tile, "target": -1})
		else:
			flying.append(p)
	_projectiles = flying


## Moves a free-movement projectile (a PROJECTILE hitbox) along its line,
## sweeping its round body over the stretch flown since the last tick; the first
## unit it touches is hit (all of them if it pierces). A hero counts where it was
## at any moment of the last skillshot_grace_seconds (network delay forgiven).
## Returns whether it is still flying.
func _fly_continuous(p: Projectile, caster: Actor) -> bool:
	var d1 := minf(p.distance_at(now), p.max_dist)
	var a := p.from + p.dirv * p.checked_dist
	var b := p.from + p.dirv * d1
	var hits: Array = []
	for id in _sorted(ctx.actors):
		var u: Actor = ctx.actors[id]
		if p.hit_ids.has(u.id) or not AbilityShapes.affects(caster, p.ability, u):
			continue
		var spots: Array[Vector2] = [u.move.pos]
		if u is Hero:
			spots = positions_within(u, rules.skillshot_grace_seconds)
		for spot in spots:
			if Hitbox.in_capsule(a, b, p.radius, spot, u.move.radius):
				hits.append([a.distance_to(Geometry2D.get_closest_point_to_segment(spot, a, b)), u])
				break
	hits.sort_custom(func(x, y): return x[0] < y[0])
	p.checked_dist = d1
	var events: Array[Dictionary] = []
	for h in hits:
		var u: Actor = h[1]
		p.hit_ids[u.id] = true
		if p.ability.impact_radius > 0.0 and not p.pierce:
			_explode(p, caster, u.move.pos, events)
			emit({"type": "projectile_end", "id": p.id, "tile": u.tile(), "target": u.id})
			_emit_resolved(events)
			_credit_mastery(caster, p.ability, events)
			return false
		ctx.damage_bonus = p.damage_bonus
		ctx.spent_points = p.spent_points
		ctx.force_crit = p.force_crit
		ctx.continuous = true
		ctx.cast_vec = p.dirv
		ctx.cast_point = p.from + p.dirv * p.max_dist
		AbilityResolver.apply_effects(ctx, caster, p.ability, u, events)
		ctx.continuous = false
		ctx.damage_bonus = 1.0
		ctx.spent_points = 0
		ctx.force_crit = false
		if not p.pierce:
			emit({"type": "projectile_end", "id": p.id, "tile": u.tile(), "target": u.id})
			_emit_resolved(events)
			_credit_mastery(caster, p.ability, events)
			return false
	if not events.is_empty():
		_emit_resolved(events)
		_credit_mastery(caster, p.ability, events)
	if p.is_spent(now):
		if p.ability.impact_radius > 0.0:
			# Stopped by terrain or out of range: it explodes where it stops.
			var spent: Array[Dictionary] = []
			_explode(p, caster, b, spent)
			_emit_resolved(spent)
			_credit_mastery(caster, p.ability, spent)
		emit({"type": "projectile_end", "id": p.id, "tile": MoveState.tile_of(b), "target": -1})
		return false
	return true


## A projectile with an impact radius (Fireball) explodes at `at`: every unit within
## the radius takes its effects (with the cast's damage bonus and timing crit), then
## its area effects on the tiles there.
func _explode(p: Projectile, caster: Actor, at: Vector2, events: Array[Dictionary]) -> void:
	ctx.damage_bonus = p.damage_bonus
	ctx.force_crit = p.force_crit
	ctx.continuous = true
	ctx.cast_vec = p.dirv
	ctx.cast_point = at
	HitboxResolver.hit_circle(ctx, caster, p.ability, at, p.ability.impact_radius, events)
	events.append({"type": "explosion", "source": caster.id, "ability": p.ability.id, "at": at,
			"radius": p.ability.impact_radius})
	ctx.continuous = false
	ctx.damage_bonus = 1.0
	ctx.force_crit = false


## Moves a Milestone 3 projectile; returns whether it is still flying.
func _fly_skillshot(p: Projectile, caster: Actor) -> bool:
	var reached := p.tile_index_at(now)
	var events: Array[Dictionary] = []
	var stopped_at := -1
	for i in range(maxi(p.checked + 1, 0), reached + 1):
		for a in CastResolver.actors_on(ctx, p.path[i], caster, p.ability, rules.skillshot_grace_seconds):
			if p.hit_ids.has(a.id):
				continue
			p.hit_ids[a.id] = true
			ctx.damage_bonus = p.damage_bonus
			ctx.spent_points = p.spent_points
			ctx.force_crit = p.force_crit
			AbilityResolver.apply_effects(ctx, caster, p.ability, a, events)
			ctx.damage_bonus = 1.0
			ctx.spent_points = 0
			ctx.force_crit = false
			if not p.pierce:
				stopped_at = i
				break
		if stopped_at >= 0:
			break
	p.checked = maxi(p.checked, reached if stopped_at < 0 else stopped_at)
	if not events.is_empty():
		_emit_resolved(events)
		_credit_mastery(caster, p.ability, events)
	if stopped_at >= 0:
		emit({"type": "projectile_end", "id": p.id, "tile": p.path[stopped_at], "target": events[0].get("target", -1)})
		return false
	if p.is_spent(now):
		emit({"type": "projectile_end", "id": p.id, "tile": p.path.back() if not p.path.is_empty() else p.origin, "target": -1})
		return false
	return true


func is_occupied(tile: Vector2i, ignore: Actor = null) -> bool:
	for id in ctx.actors:
		var a: Actor = ctx.actors[id]
		if a != ignore and a.alive and a.covers(tile):
			return true
	return false


## Whether anyone but `actor` stands on a tile its body would cover centred on `center`.
func body_blocked(actor: Actor, center: Vector2i) -> bool:
	for t in actor.tiles(center):
		if is_occupied(t, actor):
			return true
	return false


## Tiles holding living actors other than `ignore`, as a set for pathfinding.
func occupied_tiles(ignore: Actor = null) -> Dictionary:
	var out := {}
	for id in ctx.actors:
		var a: Actor = ctx.actors[id]
		if a != ignore and a.alive:
			for t in a.tiles():
				out[t] = true
	return out


## The walkable, unoccupied tile closest to `tile` (breadth-first, deterministic).
func find_free_tile_near(tile: Vector2i) -> Vector2i:
	var seen := {tile: true}
	var queue: Array[Vector2i] = [tile]
	while not queue.is_empty():
		var p: Vector2i = queue.pop_front()
		if grid.is_walkable(p) and not is_occupied(p):
			return p
		for dir in GridModel.DIRECTIONS:
			var n: Vector2i = p + dir
			if grid.in_bounds(n) and not seen.has(n):
				seen[n] = true
				queue.append(n)
	return tile


# --- Intents ------------------------------------------------------------------

func _handle_intent(hero_id: int, intent: Dictionary) -> void:
	var hero: Hero = _heroes.get(hero_id)
	var kind: String = intent.get("type", "")
	if hero == null:
		return
	if intent.has("seq"):
		_acks[hero_id] = maxi(_acks.get(hero_id, 0), int(intent.seq))
	var reason := ""
	match kind:
		"move":
			reason = _intent_move(hero, Mover.wish_of(intent), intent.get("face", hero.aim_angle))
		"step":
			reason = _intent_step(hero, intent.get("to", hero.tile()))
		"face":
			reason = _intent_face(hero, intent.get("dir", Vector2i.ZERO))
		"cast":
			reason = _intent_cast(hero, intent.get("ability", &""), intent.get("target", -1), intent.get("aim"),
					float(intent.get("charge", 0.0)), float(intent.get("size", 1.0)))
			if reason == "" and intent.get("steered", false) and hero.casting.get("kind", "") == "channel":
				hero.casting.steered = now # the client steers it (channel_aim) from the start
		"release":
			reason = _intent_release(hero)
		"timing_press":
			reason = _intent_timing_press(hero, intent.get("at", 0.0), intent.get("aim"))
		"timing_release":
			reason = _intent_timing_release(hero, intent.get("at", 0.0), intent.get("aim"))
		"cancel_cast":
			reason = _intent_cancel_cast(hero)
		"pose":
			reason = _intent_pose(hero, str(intent.get("mode", "")))
		"hold":
			reason = _intent_hold(hero, StringName(intent.get("ability", &"")), bool(intent.get("on", false)))
		"passive":
			reason = _intent_passive(hero, StringName(intent.get("ability", &"")))
		"channel_aim":
			reason = _intent_channel_aim(hero, intent.aim)
		"air_drag":
			air.drag(hero.id, intent.point, bool(intent.get("restart", false)))
		"stance":
			reason = _intent_stance(hero, intent.get("tree", ""), intent.get("stance", 0), intent.get("target", -1),
					intent.get("aim"), intent.get("for", &""))
		"cancel_bar":
			reason = _intent_cancel_bar(hero)
		"talk":
			reason = _intent_talk(hero, intent.get("npc", -1))
		"examine":
			reason = _intent_examine(hero, intent.get("tile", Vector2i(-99, -99)))
		"fill_water":
			reason = _intent_fill_water(hero)
		"water_return":
			reason = _intent_water_return(hero)
		"accept_shared_quest":
			reason = _intent_accept_shared_quest(hero, StringName(intent.get("quest", &"")))
		"opening_ready":
			reason = _intent_opening_ready(hero)
		"opening_start":
			reason = _intent_opening_start(hero)
		"finish_act":
			var def: QuestDef = quests.get(StringName(intent.get("quest", &"")))
			if def == null or def.ends_act <= 0 or not QuestLog.is_done(hero, def.id):
				reason = "no_quest"
			elif hero.in_combat(now):
				reason = "in_combat"
			elif def.return_zone != &"" and def.return_zone != zone.id:
				request_zone_move(hero.id, def.return_zone)
		"accept_quest":
			reason = _intent_accept_quest(hero, intent.get("npc", -1), intent.get("quest", &""))
		"turn_in_quest":
			reason = _intent_turn_in_quest(hero, intent.get("npc", -1), intent.get("quest", &""),
					intent.get("choice", -1))
		"abandon_quest":
			var def: QuestDef = quests.get(StringName(intent.get("quest", &"")))
			if def == null or not QuestLog.is_active(hero, def.id):
				reason = "no_quest"
			else:
				for e in QuestLog.abandon(hero, def):
					emit(e)
		"pick_up":
			reason = _intent_pick_up(hero, intent.get("drop", -1))
		"trade_request":
			reason = _intent_request(hero, "trade", intent.get("target", -1))
		"duel_request":
			reason = _intent_request(hero, "duel", intent.get("target", -1))
		"request_answer":
			reason = _intent_answer(hero, intent.get("request", -1), bool(intent.get("accept", false)))
		"trade_add", "trade_remove", "trade_gold", "trade_offer", "trade_accept", "trade_cancel":
			reason = _intent_trade(hero, kind, intent)
		"roll":
			reason = rolls.choose(hero.id, intent.get("roll", -1), str(intent.get("choice", "")))
			if reason == "":
				emit({"type": "roll_chosen", "roll": intent.roll, "source": hero.id, "target": hero.id,
						"choice": intent.choice})
		"use_item":
			reason = _intent_use_item(hero, intent.get("bag_index", -1))
		"buy":
			reason = _intent_buy(hero, intent.get("npc", -1), intent.get("item", &""), intent.get("count", 1))
		"sell":
			reason = _intent_sell(hero, intent.get("npc", -1), intent.get("bag_index", -1), intent.get("count", 1))
		"equip":
			reason = _intent_equip(hero, intent.get("bag_index", -1), intent.get("slot", -1))
		"unequip":
			reason = _intent_unequip(hero, intent.get("slot", -1))
		"move_item":
			reason = "" if hero.bag.move(intent.get("from", -1), intent.get("to", -1)) else "cannot_move"
		"split_item":
			reason = "" if hero.bag.split(intent.get("index", -1), intent.get("count", 0)) else "cannot_split"
		"learn", "stop_learning":
			reason = _intent_learn(hero, kind, intent)
		"debug":
			if debug_content == null:
				reason = "debug_disabled"
			else:
				var r := DebugCommands.run(self, hero, intent.get("line", ""), debug_content, intent.get("aim"))
				for e in r.events:
					emit(e)
				emit({"type": "debug", "target": hero.id, "ok": r.ok, "text": r.text})
		"game_speed":
			# A test setting, allowed when the debug console is (rules are shared by
			# every zone, so it changes every fight in the world).
			if debug_content == null:
				reason = "debug_disabled"
			else:
				rules.game_speed = clampf(intent.get("value", 1.0), CombatRules.GAME_SPEED_MIN,
						CombatRules.GAME_SPEED_MAX)
				emit({"type": "game_speed", "value": rules.game_speed})
		"dungeon_testing":
			# The "testing" dungeon setting (parties of one may enter): a test setting
			# like the game speed, shared by every zone.
			if debug_content == null:
				reason = "debug_disabled"
			else:
				rules.dungeon_testing = intent.get("on", false)
				emit({"type": "dungeon_testing", "on": rules.dungeon_testing})
		"timing_bars":
			# Timing bars on or off (playtests: with or without the mechanic), for every
			# hero in every zone; a bar already running finishes as it is.
			if debug_content == null:
				reason = "debug_disabled"
			else:
				rules.timing_bars_enabled = intent.get("on", true)
				emit({"type": "timing_bars", "on": rules.timing_bars_enabled})
		"destroy_item":
			var index: int = intent.get("index", -1)
			var item := hero.bag.item_at(index)
			if item == null:
				reason = "empty"
			else:
				var n := hero.bag.remove_at(index, hero.bag.count_at(index))
				emit({"type": "destroy_item", "target": hero.id, "item": item.id, "count": n})
		_:
			reason = "unknown_intent"
	if reason != "":
		emit({"type": "rejected", "target": hero.id, "intent": kind, "reason": reason})


## Free movement: the wish (from the held keys or the stick, grid space) and the aim angle.
func _intent_move(hero: Hero, wish: Vector2, face: float) -> String:
	hero.wish = wish
	if hero.wish != Vector2.ZERO:
		hero.walk_target = null
	if is_finite(face):
		hero.aim_angle = face
	return ""


## Walks to the centre of tile `to` (stopping at whatever is in the way); a tile
## off the map leaves through that edge, as stepping off it does.
func _intent_step(hero: Hero, to: Vector2i) -> String:
	if not hero.alive:
		return "dead"
	if not grid.in_bounds(to):
		return _leave_toward(hero, to)
	if hero.buffs.is_rooted(now):
		return "rooted"
	if hero.buffs.is_stunned(now):
		return "asleep" if hero.buffs.is_asleep(now) else "stunned"
	if GridModel.distance(hero.tile(), to) == 1 and not can_move(hero, hero.tile(), to):
		return "blocked"
	hero.walk_target = Vector2(to)
	hero.wish = Vector2.ZERO
	var dist := hero.move.pos.distance_to(Vector2(to))
	hero.walk_deadline = now + dist / maxf(Mover.speed_of(hero, rules, now), 0.5) + 1.0
	return ""


## Stepping off the map toward `to` leaves through that edge (if it leads somewhere).
func _leave_toward(hero: Hero, to: Vector2i) -> String:
	var edge := edge_for(to - hero.tile(), hero.tile())
	if edge == null:
		return "blocked"
	if hero.in_combat(now):
		return "in_combat"
	if hero.buffs.is_rooted(now):
		return "rooted"
	_edge_requests.append([hero.id, edge])
	return ""


## Turning is free and instant, in and out of combat.
func _intent_face(hero: Hero, dir: Vector2i) -> String:
	if not hero.alive:
		return "dead"
	if not hero.face(dir):
		return "bad_direction"
	hero.aim_angle = hero.facing_angle
	return ""


func _intent_cast(hero: Hero, ability_id: StringName, target_id: int, aim: Variant = null, charge: float = 0.0,
		size: float = 1.0) -> String:
	var ability := hero.find_ability(ability_id)
	if ability == null:
		return "unknown_ability"
	# A toggle (Jet Propulsion, Air Scooter) already on turns off, free; by hand it ends
	# quietly (2026-11-30, user: no landing burst when cancelled).
	if ability.toggle:
		var on := hero.buffs.toggled(ability, now)
		if on != null:
			hero.buffs.remove(on.id)
			emit({"type": "buff_end", "target": hero.id, "buff": on.id})
			return ""
	# A cast that can't go (cooldown, mana, stunned, silenced) is refused before it
	# changes anything (2026-12-04, user: a refused press landed the flight, dropped
	# the stance or changed the aim and size of a look already under way).
	# (A bar it takes over from gives its global cooldown back, so that one doesn't count.)
	var takes_over := rules.action_combat and hero.casting.has("gcd_before")
	var cant := _cast_refusal(hero, ability, not takes_over)
	if cant != "":
		return cant
	if aim is Vector2 or aim is Vector2i:
		_cast_aims[hero.id] = Vector2(aim)
	_cast_sizes[hero.id] = size # a held ability's size, for its look (Flame Wheel, Inferno)
	# Instant hero combat: a new press takes over from a held channel or an ultimate's
	# bar (2026-12-04, user: every input acts at once; it was refused as busy).
	if rules.action_combat and not hero.casting.is_empty():
		_interrupt_own_cast(hero)
	# Any other ability pressed while flying lands the hero first, quietly (2026-11-30).
	_land_flight(hero)
	# A held ability let go before full size goes off at the size it had grown to.
	if size < 1.0:
		ability = ability.sized(size)
	# A bending ability is cast from its stance: casting one (an old action bar slot,
	# a test) puts the hero in that stance first, without its entry cast.
	if ability.stance > 0 and ability.tree != "" and (hero.stance_tree != ability.tree or hero.stance != ability.stance) \
			and can_hold_stance(hero, ability.tree) == "":
		var refused := _water_stance_refusal(hero, ability.tree, ability.stance)
		if refused != "":
			return refused
		var from_hoop := ability.tree == "Water" and ability.stance == 1 \
				and hero.stance_tree == "Water" and hero.stance == 2
		var into_hoop := ability.tree == "Water" and ability.stance == 2 \
				and hero.stance_tree == "Water" and hero.stance == 1
		set_stance(hero, ability.tree, ability.stance, "cast")
		if from_hoop or into_hoop:
			# A stance 1 ability from the hoop: the hoop turns back into the rope and
			# the ability goes off a moment later (user, 2026-11-28); the other way, the
			# rope rises into the hoop first (with enough water: refused above if not).
			hero.stance_busy_at = now
			_delayed_casts.append({"hero": hero.id, "ability": ability.id, "target": target_id, "aim": aim,
					"at": now + (HOOP_TO_ROPE_CAST_SECONDS if from_hoop else ROPE_TO_HOOP_CAST_SECONDS)})
			return ""
	if ability.water_whole_rope and WaterBending.uses_stance_water(ability) and not hero.shield_out.is_empty():
		recall_shield(hero) # it needs the whole rope: the shield's water comes back first
	if TreeContent.STANCELESS_TREES.has(ability.tree) and hero.stance > 0 and ability.stance == 0:
		set_stance(hero, "", 0, "cast") # a Fire ability drops any stance held (its water goes home)
	var walking: Variant = hero.walk_target
	hero.walk_target = null # casting ends an automatic walk (held keys still cancel casts)
	hero.stance_busy_at = now # using an ability keeps a Water stance up
	# A charged ability (Raise Pillar) gains a level per charge_seconds_per_level held.
	ctx.charge_levels = ability.charge_levels(charge)
	var target := get_actor(target_id)
	# Spells need no target (2026-12-01, user): an enemy-targeted ability with none goes to
	# the enemy nearest the aim within its reach, else it goes off at nothing (a whiff:
	# paid, its look played toward the aim). Instant hero combat only.
	if rules.action_combat and _needs_enemy(ability) and not AbilityResolver._is_valid_target(hero, ability, target):
		target = _enemy_in_reach(hero, ability, aim)
		if target == null:
			ctx.charge_levels = 0
			return _whiff(hero, ability, aim)
	var result := cast(hero, ability, target, aim)
	ctx.charge_levels = 0
	if result != AbilityResolver.Result.OK:
		hero.walk_target = walking
	if result == AbilityResolver.Result.NO_WATER and _say_water_forming(hero, ability):
		return "water_forming" # the rope is still forming: said over the hero, not an error
	if result != AbilityResolver.Result.OK:
		return AbilityResolver.Result.keys()[result].to_lower()
	return ""


## PT-19 (2026-12-09 playtest): a press of a Water stance 1 ability that only brings
## the water in (the stance just taken, or the rope still forming) says so over the
## hero: a "water_forming" event ("Building whip…" for Water Whip). True if said: the
## rope is short of full and still growing (water near, or some in the pouch).
func _say_water_forming(hero: Hero, ability: AbilityDef) -> bool:
	if ability == null or not WaterBending.uses_stance_water(ability) or ability.stance != 1 \
			or hero.stance_tree != "Water" or hero.stance != 1:
		return false
	if hero.stance_water >= WaterBending.full(1):
		return false
	if not hero.near_water and (not hero.has_water_pouch() or hero.water <= 0):
		return false # nothing to build it from (the no_water message says so)
	emit({"type": "water_forming", "target": hero.id, "ability": ability.id})
	return true


## Why `ability` can't be cast now, before anything else is checked, or "": stunned,
## silenced, short of mana, or its cooldown or the global cooldown still running.
## (Water, range and targets are checked later: a stance switch can change them.)
func _cast_refusal(hero: Hero, ability: AbilityDef, check_gcd := true) -> String:
	var r := AbilityResolver.Result.OK
	if hero.buffs.is_stunned(now):
		r = AbilityResolver.Result.STUNNED
	elif ability.is_spell() and hero.buffs.is_silenced(now):
		r = AbilityResolver.Result.SILENCED
	elif hero.mana + Cooldowns.EPSILON < ability.mana_cost:
		r = AbilityResolver.Result.NOT_ENOUGH_MANA
	elif not hero.cooldowns.can_use(ability, now, AbilityResolver.max_charges(hero, ability, now), check_gcd):
		r = AbilityResolver.Result.ON_COOLDOWN
	return "" if r == AbilityResolver.Result.OK else AbilityResolver.Result.keys()[r].to_lower()


## The hero's own cast under way stops for a new one: a timing bar gives its global
## cooldown back (as cancel_bar); a channel stays paid (as cancel_cast).
func _interrupt_own_cast(hero: Hero) -> void:
	var c: Dictionary = hero.casting
	if c.get("kind", "") == "timing" or c.has("gcd_before"):
		hero.cooldowns.restore_gcd(c.get("gcd_before", Vector2.ZERO))
	cancel_cast(hero, "switched")


## An ability aimed at one enemy (Targeted, at an enemy).
static func _needs_enemy(ability: AbilityDef) -> bool:
	if ability.target != AbilityDef.TargetType.ENEMY:
		return false
	if ability.uses_hitbox():
		return ability.hitbox.shape == HitboxDef.Shape.TARGETED
	return ability.targeting == AbilityDef.TargetingMode.TARGETED


## The enemy nearest the aim (else the hero) that the ability can reach and see now, or null.
func _enemy_in_reach(hero: Hero, ability: AbilityDef, aim: Variant) -> Actor:
	var from: Vector2 = Vector2(aim) if (aim is Vector2 or aim is Vector2i) else hero.move.pos
	var best: Actor = null
	for a in ctx.actors.values():
		if not AbilityResolver._is_valid_target(hero, ability, a) or a is Npc:
			continue
		if CastResolver.validate(ctx, hero, ability, a, a.move.pos, CastResolver.Pay.FREE) != AbilityResolver.Result.OK:
			continue
		if best == null or a.move.pos.distance_to(from) < best.move.pos.distance_to(from):
			best = a
	return best


## A targeted ability with nobody to hit: paid (mana, cooldown, global cooldown) and its
## cast shown toward the aim, so the button always does something.
func _whiff(hero: Hero, ability: AbilityDef, aim: Variant) -> String:
	var r := AbilityResolver._check_cost(ctx, hero, ability, true)
	if r != AbilityResolver.Result.OK:
		return AbilityResolver.Result.keys()[r].to_lower()
	var point: Vector2 = Vector2(aim) if (aim is Vector2 or aim is Vector2i) else hero.move.pos + hero.facing_vector() * 3.0
	_cast_aims[hero.id] = point
	CastResolver.face_cast(hero, ability, null, point)
	AbilityResolver.pay(ctx, hero, ability)
	emit({"type": "cast", "source": hero.id, "ability": ability.id, "aim": point, "whiff": true})
	return ""


# --- Passives (2026-11-30, user request) ---------------------------------------------
# An element's passives (Fire: Scorch, Overheat; ElementKits.passives): the one the hero
# keeps on is applied, free, to each enemy a hit of the element's sheet abilities damages
# (not the passives' own damage). Scorch is applied again on each hit (it refreshes);
# Overheat only when the enemy isn't already burning with it (its burn grows, then bursts).

func _intent_passive(hero: Hero, id: StringName) -> String:
	if id == &"":
		hero.passive = &""
		return ""
	if not ElementKits.passives(hero.element).has(id) or hero.find_ability(id) == null:
		return "unknown_ability"
	# Water's schemes (Moon, Blood) change only out of combat.
	if hero.element == &"water" and hero.in_combat(now):
		return "in_combat"
	hero.passive = id
	return ""


static var _SHEET_ID := RegEx.create_from_string("^[A-Z][0-9]+$")


func _apply_passive(e: Dictionary) -> void:
	var hero := get_actor(int(e.get("source", -1))) as Hero
	if hero == null or hero.passive == &"" or not hero.alive:
		return
	var id := StringName(e.get("ability", &""))
	if id == hero.passive or ElementKits.passives(hero.element).has(id) or _SHEET_ID.search(String(id)) == null:
		return
	var hit: AbilityDef = ContentDB.abilities.get(id)
	var passive: AbilityDef = hero.find_ability(hero.passive)
	var target: Actor = get_actor(int(e.get("target", -1)))
	if hit == null or passive == null or target == null or not target.alive or hit.tree != passive.tree:
		return
	for eff in passive.effects:
		if eff.buff != null and passive.id == &"F23" and target.buffs.ids().has(eff.buff.id):
			return # Overheat: already burning with it
	var events: Array[Dictionary] = []
	AbilityResolver.apply_effects(ctx, hero, passive, target, events)
	for ev in events:
		emit(ev)


## The stance button switched the hero's kit mode (2026-11-29): its pose plays for
## every player (CreatureArtDef.ability_anims "pose:<mode>", through Hero.anim.act).
func _intent_pose(hero: Hero, mode: String) -> String:
	if not hero.alive or not ElementKits.modes_of(hero, true).has(mode):
		return "no_such_stance"
	hero.anim.act = StringName("pose:" + mode)
	hero.anim.act_at = now
	return ""


# --- Stances (stance rework, 2026-11-23) ------------------------------------------
## A hero holds one bending stance at a time: a stance key enters it, the branch keys
## cast its four abilities, the hero stays in it after casting. Shift (a "stance"
## intent with 0), death and crowd control (stun, silence, sleep, root, a fall, a
## knockback or pull) drop it. Entering never starts the global cooldown; a stance's
## entry cast (Seismic Stomp, Octopus Form) goes off as it is entered when
## the hero has it and it is off cooldown.

const BENDING_TREES := ["Fire", "Earth", "Water", "Air"]
## The elements with stances: Fire has none since 2026-11-28 (user: its abilities cast
## straight away, and casting one drops another element's stance).
## Earth and Air neither since the merge with the element kits (2026-11-29): only
## Water holds a stance on the host, for its rope (Water mode) and hoop (Ice mode).
const STANCE_TREES := ["Water"]


## "" if `hero` can take up a stance of `tree` now, else why not.
func can_hold_stance(hero: Hero, tree: String) -> String:
	if not STANCE_TREES.has(tree):
		return "no_such_stance"
	if not hero.alive:
		return "dead"
	if _stance_breaker(hero) != "":
		return "cant_now"
	for a in hero.available_abilities():
		if a.tree == tree:
			return ""
	return "unknown_element"


## Why the hero can't hold a stance right now (crowd control), or "".
func _stance_breaker(hero: Hero) -> String:
	if hero.buffs.is_stunned(now):
		return "stunned"
	if hero.buffs.is_silenced(now):
		return "silenced"
	if hero.buffs.is_rooted(now):
		return "rooted"
	if hero.move.falling():
		return "fell"
	return ""


## Sets (or with stance 0, clears) the hero's stance; emits "stance" for every
## player (the view starts its look and entry animation from `stance_at`).
func set_stance(hero: Hero, tree: String, n: int, why := "") -> void:
	if tree == "Water" and WaterBending.FULL.has(n) and (hero.stance_tree != tree or hero.stance != n) \
			and not hero.shield_out.is_empty():
		recall_shield(hero) # entering a Water stance takes the whole rope: the shield comes home
	var was_water := WaterBending.in_water_stance(hero)
	var old_n := hero.stance
	if n <= 0 or tree == "":
		if hero.stance == 0:
			return
		hero.stance_tree = ""
		hero.stance = 0
	else:
		hero.stance_tree = tree
		hero.stance = n
	hero.stance_at = now
	hero.stance_busy_at = now
	emit({"type": "stance", "source": hero.id, "tree": hero.stance_tree, "stance": hero.stance, "why": why})
	if WaterBending.in_water_stance(hero):
		_gather_stance_water(hero, old_n if was_water else 0)
	elif was_water:
		_return_stance_water(hero)


# --- Water as a resource (water physics, phase 3, 2026-11-28) ----------------------
## Stance 1 refills one point every 17 frames (at 60 fps).
const WATER_REFILL_SECONDS := 8.5 / 60.0 # twice as fast since 2026-11-28 (user): 24 points in 3.4 s
## A Water stance drops after this long out of combat without an ability.
const WATER_STANCE_IDLE_SECONDS := 20.0 # 10 until 2026-11-28 (user)
## E at water fills an empty pouch in this long (a partly full one in less).
const POUCH_FILL_SECONDS := 10.0


## Each tick: who is near water, the stance 1 refill, the idle drop and the pouch filling.
func _track_water() -> void:
	var idx := WaterTiles.of(zone)
	var dt := rules.tick_seconds
	for hero: Hero in _heroes.values():
		hero.near_water = hero.alive and WaterTiles.nearest(idx, hero.move.pos, rules.water_near_tiles) != null
		_update_pouch_fill(hero, dt)
		if not hero.water_out.is_empty():
			_check_water_out(hero) # even out of the stance: its window still closes
		if hero.water_out.is_empty() and hero.shield_out.is_empty():
			# (PT-22) the river's share is never more than what is in the stance once
			# nothing is out (water used up comes off the pouch's share first).
			hero.stance_river = mini(hero.stance_river, hero.stance_water)
		if not WaterBending.in_water_stance(hero) or not hero.alive:
			continue
		if hero.in_combat(now) or not hero.casting.is_empty():
			hero.stance_busy_at = now
		elif now - hero.stance_busy_at >= WATER_STANCE_IDLE_SECONDS:
			set_stance(hero, "", 0, "idle")
			continue
		if hero.water_out.is_empty() and hero.shield_out.is_empty() and hero.stance == 1: # no refill while the rope is out (a shield too)
			_refill_stance_1(hero, dt)


## Stance 1 grows back toward 24, a point every 17 frames, from water nearby or the
## pouch; with the pouch empty and no water near, the rope stops growing.
func _refill_stance_1(hero: Hero, dt: float) -> void:
	var full := WaterBending.full(1)
	if hero.stance_water >= full:
		hero.water_refill_t = 0.0
		return
	hero.water_refill_t += dt
	while hero.water_refill_t >= WATER_REFILL_SECONDS and hero.stance_water < full:
		if not hero.near_water:
			if not hero.has_water_pouch() or hero.water <= 0:
				hero.water_refill_t = 0.0
				return
			hero.water -= 1
		else:
			hero.stance_river += 1 # (PT-22) from the river: it goes back to the river
		hero.water_refill_t -= WATER_REFILL_SECONDS
		hero.stance_water += 1


## Entering a Water stance: stance 1 takes nothing at once (it fills by the 17-frame
## refill, user rule 2026-11-28); stance 2 takes up to 33 (stance water first, then the
## pouch); leaving 2 for 1 sheds the points above 24 into the pouch.
func _gather_stance_water(hero: Hero, from_n: int) -> void:
	var full := WaterBending.full(hero.stance)
	hero.water_refill_t = 0.0
	var before := hero.stance_water
	if hero.stance_water > full:
		_stance_to_pouch(hero, hero.stance_water - full)
		hero.stance_water = full
	elif hero.stance == 2:
		var need := full - hero.stance_water
		if hero.near_water:
			hero.stance_river += need # (PT-22)
			hero.stance_water = full
		elif hero.has_water_pouch():
			var take := mini(need, hero.water)
			hero.water -= take
			hero.stance_water += take
	if hero.stance_water == 0 and not hero.near_water and (not hero.has_water_pouch() or hero.water <= 0):
		emit({"type": "no_water", "target": hero.id, "pouch": hero.has_water_pouch()})
	emit({"type": "rope", "source": hero.id, "on": true, "points": hero.stance_water,
			"from": "water" if hero.near_water else "pouch", "was": before, "from_stance": from_n})


## Leaving the Water stances: all the stance water flows back into the pouch.
func _return_stance_water(hero: Hero) -> void:
	if hero.stance_water > 0:
		_stance_to_pouch(hero, hero.stance_water)
	hero.stance_water = 0
	if hero.water_out.is_empty() and hero.shield_out.is_empty():
		hero.stance_river = 0
	hero.cast_water.clear()
	emit({"type": "rope", "source": hero.id, "on": false})


## Water Whip's second press: the share of the thrown water that comes back
## (WaterBending.whip_share by how long after the cast it came).
func _intent_water_return(hero: Hero) -> String:
	var a: AbilityDef = ContentDB.abilities.get(hero.water_out.get("ability", &""))
	if a == null or a.water_back != AbilityDef.WaterBack.SECOND_PRESS or hero.water_out.has("pressed"):
		return "not_ready"
	var t := now - float(hero.water_out.at)
	if not hero.water_out.get("paid", false):
		# Pressed before the hit landed: kept, and settled once it has (settling now
		# would let the hit send the rope out again; the 2026-11-28 report).
		hero.water_out.pressed = t
		return ""
	_settle_water_out(hero, WaterBending.whip_share(t), t)
	return ""


## Water Shield (AbilityDef.WaterBack.SHIELD_LEFT): once up, its water follows the
## shield left (`left`, sent to every player: the rope is that much of its stretched
## length); when it runs out, that share comes home. Run before buffs expire.
func _watch_water_shields() -> void:
	for h: Hero in _heroes.values():
		var out := h.shield_out
		if out.is_empty() or not out.get("paid", false):
			continue
		var a: AbilityDef = ContentDB.abilities.get(out.get("ability", &""))
		if a == null:
			h.shield_out = {}
			continue
		if not out.has("buff"):
			for e in a.effects:
				if e.kind == AbilityEffect.Kind.SHIELD and e.buff != null:
					out.buff = e.buff.id
		var target := get_actor(int(out.get("target", -1)))
		var left := target.buffs.shield_left(out.get("buff", &""), now) if target != null else -1.0
		if left < 0.0:
			_settle_shield_out(h, float(out.get("left", 0.0))) # gone without breaking: what's left
			continue
		out.left = left
		if target.buffs.remaining(out.buff, now) <= rules.tick_seconds:
			_settle_shield_out(h, left) # it runs out this tick: that share comes home


## Water out past its window comes back by its rule (the whip: none, unpressed).
func _check_water_out(hero: Hero) -> void:
	var out := hero.water_out
	var a: AbilityDef = ContentDB.abilities.get(out.get("ability", &""))
	if a == null:
		_settle_water_out(hero, 0.0)
	elif a.water_back == AbilityDef.WaterBack.SECOND_PRESS and out.get("paid", false) and out.has("pressed"):
		_settle_water_out(hero, WaterBending.whip_share(float(out.pressed)), float(out.pressed))
	elif a.water_back == AbilityDef.WaterBack.SECOND_PRESS and now - float(out.at) >= WaterBending.WHIP_WINDOW:
		_settle_water_out(hero, 0.0)
	elif a.water_back == AbilityDef.WaterBack.LOST and out.get("paid", false):
		_settle_water_out(hero, 0.0)


## Recalls a Water Shield's rope (user, 2026-11-28): another ability that needs the
## whole rope, or entering a Water stance, ends the shield on its target and brings
## its water home, × the share of the shield left (all of it before it is up).
func recall_shield(hero: Hero) -> void:
	var out := hero.shield_out
	if out.is_empty():
		return
	var share := 1.0
	if out.get("paid", false):
		share = float(out.get("left", 1.0))
		var t := get_actor(int(out.get("target", -1)))
		if t != null and out.has("buff"):
			t.buffs.remove(out.buff)
			emit({"type": "shield_recalled", "source": hero.id, "target": t.id, "buff": out.buff})
	else: # not up yet: it never goes up
		var id: StringName = out.get("ability", &"")
		_releases = _releases.filter(func(r): return not (int(r.caster) == hero.id and r.ability.id == id))
	_settle_shield_out(hero, share)


## Frost Shard thrown off a Water Shield: from the bubble toward the aim when it is
## round the caster; round an ally, out of the ally's bubble on the far side, along
## the caster → ally line, onward (user, 2026-11-28).
func _shard_from_shield(hero: Hero, target: Actor, aim: Variant) -> Dictionary:
	var holder := get_actor(int(hero.shield_out.get("target", hero.id)))
	if holder == null:
		holder = hero
	var dir: Vector2
	if holder == hero:
		var point: Variant = HitboxResolver.aim_point(hero, target, aim)
		dir = ((point as Vector2) - hero.move.pos).normalized() if point != null \
				and (point as Vector2).distance_to(hero.move.pos) > 0.001 else hero.facing_vector()
	else:
		var d := holder.move.pos - hero.move.pos
		dir = d.normalized() if d.length() > 0.001 else hero.facing_vector()
	return {"origin": holder.move.pos + dir * SHIELD_BUBBLE_TILES, "dir": dir, "holder": holder.id}


## How far from its holder's centre a shard leaves a Water Shield's bubble (tiles).
const SHIELD_BUBBLE_TILES := 0.45


## The shard's water leaves the shield: its absorb shrinks by the same share; with
## nothing left the shield is gone (its water lost).
func _take_from_shield(hero: Hero, cost: int) -> void:
	var out := hero.shield_out
	var had := WaterBending.shield_water(hero)
	var t := get_actor(int(out.get("target", -1)))
	if t == null or had <= 0 or not out.has("buff"):
		return
	var f := maxf(0.0, float(had - maxi(1, cost)) / had)
	t.buffs.scale_shield(out.buff, f)
	out.left = float(out.get("left", 1.0)) * f
	if f <= 0.0:
		t.buffs.remove(out.buff)
		_settle_shield_out(hero, 0.0)


## Water Shield's water comes home: `share` of it (what's left of the shield).
func _settle_shield_out(hero: Hero, share: float) -> void:
	var out := hero.shield_out
	hero.shield_out = {}
	_water_home(hero, out, share)


## `share` of the water out comes home: into the stance (up to full, the rest into
## the pouch), or into the pouch when the stance is gone. The rest is lost.
func _settle_water_out(hero: Hero, share: float, t := -1.0) -> void:
	var out := hero.water_out
	hero.water_out = {}
	if t >= 0.0:
		out.t = t # when the second press came
	_water_home(hero, out, share)
	# PT-19 (2026-12-09 playtest): called back in the yellow zone, all the water is home
	# and the whip is ready to throw again at once.
	var a: AbilityDef = ContentDB.abilities.get(out.get("ability", &""))
	if a != null and a.water_back == AbilityDef.WaterBack.SECOND_PRESS and t >= 0.0 and WaterBending.is_perfect_whip(t):
		hero.cooldowns.clear(a.cooldown_key())


func _water_home(hero: Hero, out: Dictionary, share: float) -> void:
	var back := roundi(share * int(out.get("points", 0)))
	if WaterBending.in_water_stance(hero):
		var room := WaterBending.full(hero.stance) - hero.stance_water
		hero.stance_water += mini(back, maxi(room, 0))
		_stance_to_pouch(hero, back - mini(back, maxi(room, 0)))
	else:
		_stance_to_pouch(hero, back)
		if hero.water_out.is_empty() and hero.shield_out.is_empty():
			hero.stance_river = 0
	emit({"type": "water_return", "source": hero.id, "ability": out.get("ability", &""), "share": share,
			"points": back, "sent": int(out.get("points", 0)), "t": float(out.get("t", now - float(out.get("at", now))))})


## Stance water going back to the pouch (PT-22, 2026-12-09 playtest: switching stance by
## a river filled the pouch): the points drawn from a river (`Hero.stance_river`) flow
## back to it; only the rest, which came out of the pouch, goes back in. Only E at water
## fills the pouch.
func _stance_to_pouch(hero: Hero, points: int) -> void:
	var river := clampi(points, 0, hero.stance_river)
	hero.stance_river -= river
	_to_pouch(hero, points - river)


## Puts `points` into the pouch, up to its capacity (without a pouch they're lost).
func _to_pouch(hero: Hero, points: int) -> void:
	if hero.has_water_pouch():
		hero.water = mini(hero.water + points, rules.water_pouch_capacity)


## E at water: starts filling the Water Pouch (POUCH_FILL_SECONDS for an empty one).
func _intent_fill_water(hero: Hero) -> String:
	if not hero.alive:
		return "dead"
	if not hero.has_water_pouch():
		return "no_pouch"
	if WaterTiles.nearest(WaterTiles.of(zone), hero.move.pos, rules.water_fill_reach) == null:
		return "too_far"
	if hero.water >= rules.water_pouch_capacity:
		return "pouch_full"
	hero.pouch_fill = {"at": now, "pos": hero.move.pos, "hp": hero.hp, "acc": 0.0}
	emit({"type": "pouch_filling", "target": hero.id, "on": true})
	return ""


## Fills the pouch while the hero takes no damage and stays within water_fill_reach
## of water (2026-11-29, user: walking no longer stops it; 2 tiles).
func _update_pouch_fill(hero: Hero, dt: float) -> void:
	if hero.pouch_fill.is_empty():
		return
	var f := hero.pouch_fill
	var stop := ""
	if not hero.alive:
		stop = "dead"
	elif WaterTiles.nearest(WaterTiles.of(zone), hero.move.pos, rules.water_fill_reach) == null:
		stop = "moved"
	elif hero.hp < int(f.hp):
		stop = "hit"
	if stop != "":
		hero.pouch_fill = {}
		emit({"type": "pouch_filling", "target": hero.id, "on": false, "why": stop})
		return
	f.hp = hero.hp
	f.acc += float(rules.water_pouch_capacity) / POUCH_FILL_SECONDS * dt
	var add := int(f.acc)
	f.acc -= add
	hero.water = mini(hero.water + add, rules.water_pouch_capacity)
	if hero.water >= rules.water_pouch_capacity:
		hero.pouch_fill = {}
		emit({"type": "pouch_filled", "target": hero.id, "water": hero.water})


func _intent_stance(hero: Hero, tree: String, n: int, target_id: int, aim: Variant, for_id: StringName = &"") -> String:
	if n <= 0:
		set_stance(hero, "", 0, "left")
		return ""
	var why := can_hold_stance(hero, tree)
	if why == "":
		why = _water_stance_refusal(hero, tree, n)
	if why != "":
		return why
	var same := hero.stance_tree == tree and hero.stance == n
	set_stance(hero, tree, n, "entered")
	if same:
		return ""
	_say_water_forming(hero, ContentDB.abilities.get(for_id))
	var entry := _entry_cast(hero, tree, n)
	if entry != null and hero.cooldowns.ability_remaining(entry.cooldown_key(), now) <= 0.0:
		var target := get_actor(target_id)
		var r := cast(hero, entry, target, aim)
		if r != AbilityResolver.Result.OK:
			emit({"type": "entry_cast_failed", "source": hero.id, "ability": entry.id,
					"reason": AbilityResolver.Result.keys()[r].to_lower()})
	return ""


## Why the hero can't enter Water stance 2 ("not_enough_water": less than
## WaterBending.STANCE_2_ENTRY in the stance and the pouch together), else "".
func _water_stance_refusal(hero: Hero, tree: String, n: int) -> String:
	if tree == "Water" and hero.buffs.has(&"water_ripped", now):
		return "water_ripped" # the air ripped his water away (air physics)
	if tree != "Water" or n != 2 or (hero.stance_tree == "Water" and hero.stance == 2):
		return ""
	return "" if WaterBending.total(hero) >= WaterBending.STANCE_2_ENTRY else "not_enough_water"


## The entry cast of `tree`'s stance `n` the hero can use, or null.
func _entry_cast(hero: Hero, tree: String, n: int) -> AbilityDef:
	for a in hero.available_abilities():
		if a.entry_cast and a.tree == tree and a.stance == n:
			return a
	return null


## The ability on branch key `b` of `tree`'s stance `n` (learned or not), or null.
static func stance_ability(abilities: Dictionary, tree: String, n: int, b: int) -> AbilityDef:
	for a in abilities.values():
		if a.tree == tree and a.stance == n and a.branch_key == b and not a.entry_cast:
			return a
	return null


## Each tick: crowd control or death drops a held stance.
func _check_stances() -> void:
	for h in _heroes.values():
		if h.stance <= 0:
			continue
		if not h.alive:
			set_stance(h, "", 0, "died")
		else:
			var why := _stance_breaker(h)
			if why != "":
				set_stance(h, "", 0, why)


const TALK_RANGE := 2


func _intent_talk(hero: Hero, npc_id: int) -> String:
	if not hero.alive:
		return "dead"
	var npc: Npc = _npcs.get(npc_id)
	if npc == null:
		return "no_npc"
	if GridModel.distance(hero.tile(), npc.tile()) > TALK_RANGE:
		return "too_far"
	emit({"type": "dialogue", "target": hero.id, "npc": npc.id, "def": npc.def.id})
	if npc.def.resets_zone:
		reset_zone(hero.id)
	var sharers := _quest_sharers(hero, npc.tile())
	for h in sharers:
		for e in QuestLog.on_talk(h, quests, npc.def.id):
			emit(e)
	for pair in QuestLog.deliverable(hero, quests, npc.def.id):
		for e in QuestLog.deliver(hero, sharers, pair[0], pair[1]):
			emit(e)
	_try_start_escort(hero, npc)
	return ""


## Examining an INVESTIGATE spot: it counts for every nearby party member on the
## quest. Emits "examined" (the line "quest.<id>.spot.<i>.<n>" says what you find).
func _intent_examine(hero: Hero, tile: Variant) -> String:
	if not hero.alive:
		return "dead"
	if typeof(tile) != TYPE_VECTOR2I or GridModel.distance(hero.tile(), tile) > 1:
		return "too_far"
	var spots := QuestLog.spots_at(hero, quests, zone.id, tile)
	if spots.is_empty():
		return "nothing_here"
	for s in spots:
		var def: QuestDef = s[0]
		emit({"type": "examined", "target": hero.id, "quest": def.id, "objective": s[1], "spot": s[2],
				"tile": tile})
		for h in _quest_sharers(hero, tile):
			for e in QuestLog.mark_spot(h, def, s[1], s[2]):
				emit(e)
	return ""


## A quest a party member here already has: accepted without going to its giver
## (the prompt everyone else gets when someone accepts).
func _intent_accept_shared_quest(hero: Hero, quest_id: StringName) -> String:
	var def: QuestDef = quests.get(quest_id)
	if def == null:
		return "no_quest"
	var shared := false
	for h in heroes():
		if h != hero and QuestLog.is_active(h, def.id):
			shared = true
	if not shared:
		return "not_shared"
	return _accept(hero, def)


## Puts this zone back as it started (the testing map's Reset Shrine): every
## enemy at its spawn with full health (debug-spawned ones removed), and every
## lingering effect gone: casts, projectiles, telegraphs, ground zones, raised
## terrain, and buffs and debuffs on everyone. Heroes here leave combat.
func reset_zone(by: int = -1) -> void:
	_projectiles.clear()
	_pending_hits.clear()
	_ground_zones.clear()
	for change in _terrain:
		change.until = now # taken off at the end of this tick
	for id in _sorted(ctx.actors):
		var a: Actor = ctx.actors[id]
		a.casting = {}
		a.buffs.clear()
	for enemy in enemies():
		if enemy.temporary:
			remove_after_tick(enemy.id)
			continue
		enemy.reset_at_spawn()
		if is_occupied(enemy.spawn_tile, enemy):
			enemy.move.place(find_free_tile_near(enemy.spawn_tile))
		emit({"type": "respawn", "target": enemy.id})
	for hero in heroes():
		hero.combat_until = -1.0
	emit({"type": "zone_reset", "source": by})


func _intent_accept_quest(hero: Hero, npc_id: int, quest_id: StringName) -> String:
	var def: QuestDef = quests.get(quest_id)
	if def == null:
		return "no_quest"
	var reason := _check_quest_npc(hero, npc_id, def.giver)
	if reason != "":
		return reason
	reason = _accept(hero, def)
	if reason != "":
		return reason
	# The rest of the party here gets the offer too (a prompt; a speech bubble).
	for h in heroes():
		if h != hero and QuestLog.can_accept(h, def) == "":
			emit({"type": "quest_shared", "target": h.id, "source": hero.id, "quest": def.id})
	return ""


func _accept(hero: Hero, def: QuestDef) -> String:
	var reason := QuestLog.can_accept(hero, def)
	if reason != "":
		return reason
	if not QuestLog.given_items_fit(hero, def):
		return "bag_full"
	for e in QuestLog.accept(hero, def):
		emit(e)
	return ""


func _intent_turn_in_quest(hero: Hero, npc_id: int, quest_id: StringName, choice: int) -> String:
	var def: QuestDef = quests.get(quest_id)
	if def == null:
		return "no_quest"
	var reason := _check_quest_npc(hero, npc_id, def.turn_in_npc())
	if reason != "":
		return reason
	var out := QuestLog.turn_in(hero, def, choice, rules)
	if out.reason != "":
		return out.reason
	for e in out.events:
		emit(e)
	if def.sets_world_flag != &"" and not world_flags.has(String(def.sets_world_flag)):
		world_flags[String(def.sets_world_flag)] = true
		emit({"type": "world_flag", "flag": def.sets_world_flag, "quest": def.id})
	if def.ends_act > 0:
		if not hero.records.acts.has(def.ends_act):
			hero.records.acts.append(def.ends_act)
		emit({"type": "act_complete", "target": hero.id, "act": def.ends_act, "quest": def.id,
				"party": party_records()})
	return ""


## Every hero here (the party) and their records, for the end-of-act screen.
func party_records() -> Array:
	var out := []
	for h in heroes():
		out.append({"id": h.id, "name": h.display_name, "level": h.level, "kills": h.records.kills,
				"damage": roundi(h.records.damage), "healing": roundi(h.records.healing),
				"deaths": h.records.deaths, "quests": h.records.quests})
	return out


## "" if `hero` is alive and within talking range of NPC actor `npc_id`, whose type is `npc_def_id`.
func _check_quest_npc(hero: Hero, npc_id: int, npc_def_id: StringName) -> String:
	if not hero.alive:
		return "dead"
	var npc: Npc = _npcs.get(npc_id)
	if npc == null or npc.def.id != npc_def_id:
		return "wrong_npc"
	if GridModel.distance(hero.tile(), npc.tile()) > TALK_RANGE:
		return "too_far"
	return ""


## `hero` plus every other hero in this zone within QUEST_SHARE_RADIUS of `at`.
func _quest_sharers(hero: Hero, at: Vector2i) -> Array[Hero]:
	var out: Array[Hero] = [hero]
	for h in heroes():
		if h != hero and GridModel.distance(h.tile(), at) <= QUEST_SHARE_RADIUS:
			out.append(h)
	return out


## REACH objectives (shared with nearby heroes) and COLLECT counts / ready flags.
func _update_quests() -> void:
	if quests.is_empty():
		return
	for hero in heroes():
		if hero.alive and QuestLog.has_reach_in(hero, quests, zone.id):
			for h in _quest_sharers(hero, hero.tile()):
				for e in QuestLog.on_reach(h, quests, zone.id, hero.tile()):
					emit(e)
	for hero in heroes():
		for e in QuestLog.refresh(hero, quests):
			emit(e)


## Uses one of a consumable: its ability is cast on the hero (cooldown and GCD
## rules apply as for any ability); the item is used up only if that worked.
func _intent_use_item(hero: Hero, bag_index: int) -> String:
	var item := hero.bag.item_at(bag_index)
	if item == null:
		return "empty"
	if item.use_ability == null:
		return "not_usable"
	var result := cast(hero, item.use_ability, hero)
	if result != AbilityResolver.Result.OK:
		return AbilityResolver.Result.keys()[result].to_lower()
	hero.bag.remove_at(bag_index, 1)
	emit({"type": "use_item", "target": hero.id, "item": item.id})
	return ""


func _vendor(hero: Hero, npc_id: int) -> Npc:
	var npc: Npc = _npcs.get(npc_id)
	if npc == null or npc.def.sells.is_empty() or GridModel.distance(hero.tile(), npc.tile()) > TALK_RANGE + 1:
		return null
	return npc


func _intent_buy(hero: Hero, npc_id: int, item_id: StringName, count: int) -> String:
	if not hero.alive:
		return "dead"
	var npc := _vendor(hero, npc_id)
	if npc == null:
		return "too_far"
	var item: ItemDef = null
	for it in npc.def.sells:
		if it.id == item_id:
			item = it
	if item == null:
		return "not_sold_here"
	count = clampi(count, 1, item.max_stack)
	var cost := item.price * count
	if hero.gold < cost:
		return "not_enough_gold"
	if hero.bag.room_for(item) < count:
		return "bag_full"
	hero.gold -= cost
	hero.bag.add(item, count)
	emit({"type": "buy", "target": hero.id, "item": item.id, "count": count, "gold": cost})
	return ""


func _intent_sell(hero: Hero, npc_id: int, bag_index: int, count: int) -> String:
	if not hero.alive:
		return "dead"
	if _vendor(hero, npc_id) == null:
		return "too_far"
	var item := hero.bag.item_at(bag_index)
	if item == null:
		return "empty"
	if item.price <= 0:
		return "cant_sell"
	var n := hero.bag.remove_at(bag_index, clampi(count, 1, hero.bag.count_at(bag_index)))
	var paid := floori(item.price * rules.vendor_sell_fraction) * n
	hero.gold = mini(hero.gold + paid, CharacterData.MAX_GOLD)
	emit({"type": "sell", "target": hero.id, "item": item.id, "count": n, "gold": paid})
	return ""


func _intent_release(hero: Hero) -> String:
	if hero.alive:
		return "not_dead"
	var stats := hero.current_stats(now)
	hero.alive = true
	hero.hp = maxf(roundf(stats.hp * rules.release_fraction), 1.0)
	hero.mana = roundf(stats.mana * rules.release_fraction)
	# A fresh start at the graveyard: out of combat, off every threat table.
	for enemy in enemies():
		enemy.threat.remove(hero.id)
	hero.combat_until = 0.0
	# Enemies react to where they saw you a moment ago: forget the death spot, or the
	# enemy that killed you "sees" you there and aggroes on your new self.
	_history.erase(hero.id)
	if zone.respawn_zone != &"" and zone.respawn_zone != zone.id:
		_respawn_requests.append(hero.id) # the World moves it, then announces the release
		return ""
	hero.move.place(find_free_tile_near(nearest_graveyard(hero.death_tile)))
	emit({"type": "release", "target": hero.id, "tile": hero.tile()})
	return ""


func _intent_learn(hero: Hero, kind: String, intent: Dictionary) -> String:
	if not hero.alive:
		return "dead"
	if hero.in_combat(now):
		return "in_combat"
	var reason := ""
	if kind == "stop_learning":
		reason = TreeRules.stop_learning(hero)
	elif intent.has("bag_index"):
		reason = TreeRules.learn_from_bag(hero, intent.bag_index)
	else:
		reason = TreeRules.learn_from_equipped(hero, intent.get("slot", -1))
	if reason == "":
		emit({"type": "learning", "target": hero.id,
				"item": hero.learning_item.id if hero.learning_item != null else &""})
	return reason


func _intent_equip(hero: Hero, bag_index: int, slot: int = -1) -> String:
	if not hero.alive:
		return "dead"
	if hero.in_combat(now):
		return "in_combat"
	var item := hero.bag.item_at(bag_index)
	var reason := hero.equip_from_bag(bag_index, slot)
	if reason == "":
		emit({"type": "equip", "target": hero.id, "item": item.id})
	return reason


func _intent_unequip(hero: Hero, slot: int) -> String:
	if not hero.alive:
		return "dead"
	if hero.in_combat(now):
		return "in_combat"
	if slot < 0 or slot >= EquipSlot.COUNT:
		return "bad_slot"
	var reason := hero.unequip_to_bag(slot)
	if reason == "":
		emit({"type": "unequip", "target": hero.id, "slot": slot})
	return reason


# --- Rules applied every tick -----------------------------------------------

## Enemies that split when they die (EnemyDef.split_into: the Mire Slime), waiting
## for the end of the tick: [def, count, tile, level, threat ids].
var _splits: Array = []


func _spawn_splits() -> void:
	var waiting := _splits
	_splits = []
	for s in waiting:
		var def: EnemyDef = DebugCommands.at_level(s[0], int(s[3]))
		var called: Array[int] = []
		for i in int(s[1]):
			var tile := find_free_tile_near(s[2] + Vector2i(1 - 2 * (i % 2), i / 2))
			var add := add_enemy(def, tile)
			add.temporary = true
			add.level = def.level
			add.set_party_size(heroes().size(), rules)
			add.home_tile = tile
			add.state = Enemy.State.COMBAT
			for id in s[4]:
				if get_actor(id) != null and get_actor(id).alive:
					add.threat.add(id, 0.0)
			called.append(add.id)
		emit({"type": "summon", "source": -1, "adds": called, "split": true})


func _on_death(actor: Actor) -> void:
	if actor is Npc:
		_escort_died(actor as Npc)
		return
	if actor is Hero:
		for enemy in enemies():
			enemy.threat.remove(actor.id)
	elif actor is Enemy:
		var enemy := actor as Enemy
		for id in enemy.summoned: # its brood dies with it
			var add := get_actor(id) as Enemy
			if add != null and add.alive:
				add.die()
				add.respawn_at = now
		enemy.summoned.clear()
		if enemy.def.split_into != null and enemy.def.split_count > 0:
			_splits.append([enemy.def.split_into, enemy.def.split_count, enemy.tile(), enemy.level,
					enemy.threat.ids()])
		var earners: Array[Hero] = []
		for id in enemy.threat.ids():
			var h: Hero = _heroes.get(id)
			if h != null and h.alive:
				earners.append(h)
		for h in heroes():
			if earners.has(h) or GridModel.distance(h.tile(), enemy.tile()) <= QUEST_SHARE_RADIUS:
				for e in QuestLog.on_kill(h, quests, enemy.def.id):
					emit(e)
		if not earners.is_empty():
			# Scaled for a party, it gives XP for the party: each hero who fought it gets
			# what a solo hero would (unscaled, the XP is shared as before).
			var share := float(enemy.def.xp_reward) * mini(earners.size(), enemy.party_size) / earners.size()
			for h in earners:
				emit({"type": "kill", "target": h.id, "enemy": enemy.def.id})
				var xp := share * Leveling.xp_level_multiplier(h.level, enemy.level, rules)
				for e in Leveling.add_xp(h, xp, rules):
					emit(e)
				for e in ApMastery.award(h, enemy.def.ap_reward):
					emit(e)
		if not earners.is_empty():
			_loot_kill(enemy, earners)
		enemy.threat.clear()
		enemy.died_at = now
		enemy.respawn_at = now + enemy.respawn_delay()
		if enemy.once_flag != "":
			# A once-only spawn (Millbrook's wildlife) is gone for good, for the world.
			world_flags[enemy.once_flag] = true
			enemy.temporary = true
		if enemy.temporary:
			# Spawned enemies don't respawn: they go once their corpse has faded.
			enemy.respawn_at = now + (enemy.def.art.corpse_total() if enemy.def.art != null else 0.0)


## Heal-over-time and damage-over-time ticks.
## Buffs with periodic jobs (2026-11-22): auras (the Tornado pulls and hurts
## enemies around its bearer) and element point gains (Air Scooter). Also: a hero
## whose hover ended over water or a hole is set on the nearest ground.
## A buff's end ability ({"ability", "radius", "source"}) on its owner: a circle hit
## from whoever applied it (Overheat's burst, Jet Propulsion's landing), and its
## landing effect there.
func _end_buff_ability(owner: Actor, en: Dictionary) -> void:
	if get_actor(int(en.source)) == null:
		en.source = owner.id # a buff on yourself (Jet Propulsion) has no source: its owner's
	_pending_hits.append({"caster": int(en.source), "ability": en.ability, "at": now, "bonus": 1.0,
			"circle": [owner.move.pos, float(en.radius)]})
	var ab: AbilityDef = en.ability
	if ab.fx_land != &"":
		emit({"type": "fx", "fx": ab.fx_land, "source": owner.id, "ability": ab.id, "from": owner.move.pos,
				"to": owner.move.pos, "at": now, "target": -1})


## Chained hits whose time has come (HitboxResolver._chain): the hop lands on its
## target if it is still up, with the bolt drawn from the enemy before it.
func _land_chain_hops() -> void:
	if ctx.chain_hops.is_empty():
		return
	var keep: Array = []
	var due: Array = []
	for h in ctx.chain_hops:
		(due if now >= float(h.at) else keep).append(h)
	ctx.chain_hops = keep
	for h in due:
		var caster: Actor = get_actor(int(h.caster))
		var target: Actor = get_actor(int(h.target))
		var from: Actor = get_actor(int(h.from))
		if caster == null or target == null or not target.alive:
			continue
		var ability: AbilityDef = h.ability
		var events: Array[Dictionary] = []
		if h.has("wave"):
			# Earthquake's wave reaches it: hit if it hasn't stepped out of the shape.
			if HitboxResolver.in_wave(ability, h.wave, target):
				AbilityResolver.apply_effects(ctx, caster, ability, target, events)
				for e in events:
					emit(e)
			continue
		events.append({"type": "chain", "source": caster.id, "from": int(h.from), "target": target.id, "ability": ability.id})
		AbilityResolver.apply_effects(ctx, caster, ability, target, events)
		for e in events:
			emit(e)
		if ability.fx_cast != &"":
			var start: Vector2 = from.move.pos if from != null else caster.move.pos
			# No source: the bolt starts at the enemy it leaps from, not at a hand.
			var fx := {"type": "fx", "fx": ability.fx_cast, "source": -1, "by": caster.id, "ability": ability.id, "from": start,
					"to": target.move.pos, "at": now, "target": target.id}
			fx.merge({"reach": start.distance_to(target.move.pos), "seed": absi(hash([ability.id, target.id, roundi(now * 1000.0)])) % 100000}, true)
			emit(fx)


func _tick_periodic_buffs() -> void:
	for id in _sorted(ctx.actors):
		var a: Actor = ctx.actors[id]
		if not a.alive:
			continue
		for p in a.buffs.periodic(now):
			var d: BuffDef = p.def
			var entry: Dictionary = p.entry
			if d.aura_ability != null:
				if now + 0.0001 >= float(entry.get("next_aura", 0.0)):
					entry.next_aura = now + d.aura_tick_seconds
					var events: Array[Dictionary] = []
					HitboxResolver.resolve(ctx, a, d.aura_ability, a, a.move.pos, {"events": events})
					_emit_resolved(events)
			if d.point_every_seconds > 0.0 and a is Hero:
				if not entry.has("next_point"):
					entry.next_point = now + d.point_every_seconds
				elif now + 0.0001 >= float(entry.next_point):
					entry.next_point = now + d.point_every_seconds
					var h := a as Hero
					h.element_points = mini(h.element_points + 1, rules.element_points_max)
		if not a is Hero:
			continue
		var h := a as Hero
		var hovering := h.buffs.hovers(now) or AirMove.hovers(h, now) # Weightless too (2026-12-06)
		if h.was_hovering and not hovering and not h.move.falling() and not h.move.gliding:
			var t := h.tile()
			if not grid.has_tile(t) or (grid.hoverable(t) and not grid.is_walkable(t)):
				var land := _nearest_ground(t)
				if land != t:
					h.move.place(land)
		h.was_hovering = hovering


## The nearest walkable tile to `t` (within 6), else `t`.
func _nearest_ground(t: Vector2i) -> Vector2i:
	for r in range(1, 7):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var q := t + Vector2i(dx, dy)
				if grid.has_tile(q) and grid.is_walkable(q):
					return q
	return t


func _tick_heals_over_time() -> void:
	for id in _sorted(ctx.actors):
		var a: Actor = ctx.actors[id]
		if not a.alive:
			continue
		for tick in a.buffs.due_ticks(now):
			if tick.damage:
				var src := get_actor(tick.source)
				var def := CombatMath.defense_for(tick.damage_type, a.current_stats(now), rules)
				var events: Array[Dictionary] = []
				AbilityResolver.deal_damage(ctx, src, a, tick.buff, CombatMath.final_damage(tick.amount, def.x, def.y, rules),
						false, events)
				_emit_resolved(events)
				if not a.alive:
					break
				continue
			var max_hp := a.current_stats(now).hp
			var healed := clampf(roundf(tick.amount), 0.0, maxf(max_hp - a.hp, 0.0))
			a.hp += healed
			emit({"type": "heal", "source": tick.source, "target": a.id, "ability": tick.buff,
					"amount": healed, "crit": false})


## A kill's loot (PartyPlayDef "Personal loot"): gold and crafting materials are
## rolled once and copied to every hero who fought (into the bag; what doesn't fit
## drops at their feet); everything else is rolled for each of them and drops on
## the ground for that hero alone. After a boss, a summary of what everyone got.
func _loot_kill(enemy: Enemy, earners: Array[Hero]) -> void:
	var pp := rules.party_play
	var table := enemy.def.loot
	var shared := Loot.roll(table, ctx.rng, null, quests, Loot.Part.SHARED)
	var summary: Array = []
	var boss := enemy.def.elite or enemy.def.dungeon_boss
	if boss:
		# Its key items are rolled once for the party (Need / Greed / Pass).
		var party := Loot.roll(table, ctx.rng, earners[0], quests, Loot.Part.PERSONAL)
		for pair in party.items:
			if LootRolls.is_key_item(pair[0], earners):
				var s := rolls.start(pair[0], pair[1], enemy.def.display_name, earners, now, pp)
				emit({"type": "roll_start", "roll": s.id, "item": String(pair[0].id), "count": pair[1],
						"boss": s.boss, "ends_at": s.ends_at, "eligible": s.eligible.duplicate()})
	for h in earners:
		var got := {"hero": h.id, "name": h.display_name, "gold": shared.gold, "items": []}
		var fight: Array = earners.map(func(x): return x.display_name)
		h.gold = mini(h.gold + shared.gold, CharacterData.MAX_GOLD)
		var materials: Array = []
		for pair in shared.items:
			var left := h.bag.add(pair[0], pair[1])
			if left < pair[1]:
				materials.append([pair[0], pair[1] - left])
			if left > 0:
				_drop_for(h, pair[0], left, enemy, fight)
			got.items.append([String(pair[0].id), pair[1]])
		if shared.gold > 0 or not materials.is_empty():
			emit({"type": "loot", "target": h.id, "gold": shared.gold,
					"items": Loot.items_to_array(materials), "left": -1})
		var personal := Loot.roll(table, ctx.rng, h, quests, Loot.Part.PERSONAL)
		for pair in personal.items:
			if boss and LootRolls.is_key_item(pair[0], earners):
				continue # rolled for the party instead
			_drop_for(h, pair[0], pair[1], enemy, fight)
			got.items.append([String(pair[0].id), pair[1]])
		summary.append(got)
	if boss:
		emit({"type": "boss_loot", "boss": enemy.def.display_name, "received": summary,
				"seconds": pp.boss_summary_seconds})


## Settles the boss rolls whose players have all chosen or whose timer ran out:
## everyone's rolls go to the party feed, the winner gets the item (bag, else the
## ground at their feet; the mailbox if they have left the zone or the game).
func _update_rolls() -> void:
	for s in rolls.due(now):
		var res := LootRolls.resolve(s, _heroes, ctx.rng, rules.party_play)
		var winner: int = res.winner
		var winner_name: String = s.names.get(winner, "") if winner >= 0 else ""
		emit({"type": "roll_result", "roll": s.id, "item": String(s.item.id), "count": s.count,
				"boss": s.boss, "lines": res.lines, "winner": winner, "winner_name": winner_name})
		if winner < 0:
			continue
		var h: Hero = _heroes.get(winner)
		if h == null:
			_store_claim(winner_name, s.item, s.count)
			continue
		# A boss key item is Bind on Pickup; the fight's members may still trade it a while.
		var bind := Binding.on_acquire(s.item, s.names.values(), now + rules.party_play.bop_trade_seconds, true)
		var left := h.bag.add(s.item, s.count, bind)
		if left > 0:
			var id := drops.add(h.id, s.item, left, h.move.pos, now + rules.party_play.drop_seconds, &"roll",
					[], bind)
			emit({"type": "drop", "target": h.id, "drop": id, "item": String(s.item.id), "count": left,
					"rarity": int(s.item.rarity)})


## A won item waits (by character name) for a player who isn't here.
func _store_claim(hero_name: String, item: ItemDef, count: int) -> void:
	var list: Array = claims.get(hero_name, [])
	list.append([String(item.id), count])
	claims[hero_name] = list
	emit({"type": "claim_stored", "name": hero_name, "item": String(item.id), "count": count})


## Delivers waiting winnings to their owners here, as far as their bags allow.
func _deliver_claims() -> void:
	if claims.is_empty():
		return
	for h in heroes():
		var list: Array = claims.get(h.display_name, [])
		if list.is_empty():
			continue
		var still: Array = []
		for pair in list:
			var item: ItemDef = _content_item(StringName(pair[0]))
			if item == null:
				continue
			var left := h.bag.add(item, int(pair[1]), {"bound": true}) # boss items: Bind on Pickup
			if left < int(pair[1]):
				emit({"type": "claimed", "target": h.id, "item": String(item.id), "count": int(pair[1]) - left})
			if left > 0:
				still.append([pair[0], left])
		if still.is_empty():
			claims.erase(h.display_name)
		else:
			claims[h.display_name] = still


## An item by id from the game's content (the mailbox stores ids).
func _content_item(id: StringName) -> ItemDef:
	return ContentDB.items.get(id)


# --- Trades (and the requests duels share) -----------------------------------------

## Why `a` can't trade with (or duel) `b` right now ("" = it can).
func _pair_problem(a: Hero, b: Hero, kind: String) -> String:
	if b == null or b == a or not _heroes.has(b.id):
		return "no_target"
	if not a.alive or not b.alive:
		return "dead"
	if a.in_combat(now) or b.in_combat(now):
		return "in_combat"
	var pp := rules.party_play
	var reach := pp.trade_range if kind == "trade" else pp.duel_request_range
	if a.move.pos.distance_to(b.move.pos) > reach:
		return "too_far"
	return ""


func _intent_request(hero: Hero, kind: String, target_id: int) -> String:
	var target: Hero = _heroes.get(target_id)
	var why := _pair_problem(hero, target, kind)
	if why != "":
		return why
	if social.pending_between(hero.id, target.id, kind):
		return "already_asked"
	if kind == "trade" and (not social.trade_of(hero.id).is_empty() or not social.trade_of(target.id).is_empty()):
		return "busy"
	if kind == "duel":
		var no := _duel_problem(hero, target)
		if no != "":
			return no
	var r := social.request(kind, hero.id, target.id, now, rules.party_play)
	emit({"type": "request", "request": r.id, "kind": kind, "source": hero.id, "target": target.id,
			"from_name": hero.display_name, "to_name": target.display_name, "expires": r.expires})
	return ""


func _intent_answer(hero: Hero, request_id: int, accept: bool) -> String:
	var r := social.find_request(request_id)
	if r.is_empty() or r.to != hero.id:
		return "no_request"
	social.requests.erase(r)
	var from: Hero = _heroes.get(r.from)
	if not accept or from == null:
		emit({"type": "request_declined", "request": r.id, "kind": r.kind, "source": hero.id,
				"target": r.from, "name": hero.display_name})
		return ""
	var why := _pair_problem(from, hero, r.kind)
	if why != "":
		emit({"type": "request_declined", "request": r.id, "kind": r.kind, "source": hero.id,
				"target": r.from, "name": hero.display_name, "reason": why})
		return why
	if r.kind == "trade":
		if not social.trade_of(from.id).is_empty() or not social.trade_of(hero.id).is_empty():
			return "busy"
		var t := social.open(from.id, hero.id)
		emit({"type": "trade_open", "trade": t.id, "source": from.id, "target": hero.id,
				"a_name": from.display_name, "b_name": hero.display_name})
	else:
		_start_duel(from, hero)
	return ""


func _intent_trade(hero: Hero, kind: String, intent: Dictionary) -> String:
	var t := social.trade_of(hero.id)
	if t.is_empty():
		return "no_trade"
	var other: Hero = _heroes.get(Trades.other(t, hero.id))
	if other == null:
		_cancel_trade(t, "left")
		return "no_trade"
	match kind:
		"trade_add":
			return social.add_item(t, hero, other.display_name, intent.get("index", -1), intent.get("count", 1),
					now, rules.party_play)
		"trade_remove":
			return social.remove_item(t, hero, intent.get("slot", -1), _escrow_drop)
		"trade_gold":
			return social.set_gold(t, hero, intent.get("amount", 0))
		"trade_offer":
			social.offer(t, hero.id)
		"trade_accept":
			if t.stage != "contract":
				return "not_locked"
			if social.accept(t, hero.id):
				var a: Hero = _heroes.get(t.a)
				var b: Hero = _heroes.get(t.b)
				var gave := {t.a: Trades.view(t, t.a, {}).mine, t.b: Trades.view(t, t.b, {}).mine}
				var why := social.complete(t, a, b)
				if why != "":
					_cancel_trade(t, why)
					return why
				emit({"type": "trade_done", "trade": t.id, "source": a.id, "target": b.id, "a": a.id, "b": b.id,
						"a_name": a.display_name, "b_name": b.display_name, "a_gave": gave[t.a], "b_gave": gave[t.b]})
		"trade_cancel":
			_cancel_trade(t, "declined", hero.display_name)
	return ""


## Cancels a trade, everything back to its owner, and says why.
func _cancel_trade(t: Dictionary, reason: String, by: String = "") -> void:
	social.cancel(t, _heroes, _escrow_drop)
	emit({"type": "trade_cancelled", "trade": t.id, "source": t.a, "target": t.b, "a": t.a, "b": t.b,
			"reason": reason, "by": by})


## What an escrow return can't fit in the bag lands at the owner's feet (theirs only).
func _escrow_drop(hero: Hero, item: ItemDef, count: int, bind: Dictionary) -> void:
	var id := drops.add(hero.id, item, count, hero.move.pos, now + rules.party_play.drop_seconds, &"trade", [], bind)
	emit({"type": "drop", "target": hero.id, "drop": id, "item": String(item.id), "count": count,
			"rarity": int(item.rarity)})


## Requests time out; trades end when someone leaves, walks out of range, dies or
## enters combat.
func _update_social() -> void:
	for r in social.requests.duplicate():
		if now >= r.expires or not _heroes.has(r.from) or not _heroes.has(r.to):
			social.requests.erase(r)
			emit({"type": "request_declined", "request": r.id, "kind": r.kind, "source": r.to, "target": r.from,
					"reason": "timeout"})
	for t in social.trades.duplicate():
		var a: Hero = _heroes.get(t.a)
		var b: Hero = _heroes.get(t.b)
		if a == null or b == null:
			_cancel_trade(t, "left")
		elif not a.alive or not b.alive:
			_cancel_trade(t, "dead")
		elif a.in_combat(now) or b.in_combat(now):
			_cancel_trade(t, "in_combat")
		elif a.move.pos.distance_to(b.move.pos) > rules.party_play.trade_range:
			_cancel_trade(t, "too_far")
	_update_duels()


## Plain data for one hero's snapshot: its trade, and requests to or from it.
func social_view(hero_id: int) -> Dictionary:
	var names := {}
	for h in heroes():
		names[h.id] = h.display_name
	var reqs: Array = []
	for r in social.requests:
		if r.from == hero_id or r.to == hero_id:
			reqs.append({"id": r.id, "kind": r.kind, "from": r.from, "to": r.to, "expires": r.expires,
					"from_name": names.get(r.from, "?"), "to_name": names.get(r.to, "?")})
	return {"trade": Trades.view(social.trade_of(hero_id), hero_id, names), "requests": reqs}


# --- Duels (WoW rules; PartyPlayDef "Duels") -----------------------------------------

## {id, a, b, flag: Vector2, state: "countdown" | "live" | "over", starts_at,
##  out: {hero id: time it left the boundary}, ended_at}
var _duels: Array = []
var _next_duel := 1


func _duel_problem(a: Hero, b: Hero) -> String:
	if zone.dungeon:
		return "no_duel_here"
	if a.duel_with >= 0 or b.duel_with >= 0:
		return "duelling"
	return ""


## Accepted: a flag at the midpoint, the countdown, then the two fight each other only.
func _start_duel(a: Hero, b: Hero) -> void:
	var why := _duel_problem(a, b)
	if why != "":
		return
	var pp := rules.party_play
	var d := {"id": _next_duel, "a": a.id, "b": b.id, "flag": (a.move.pos + b.move.pos) * 0.5,
			"state": "countdown", "starts_at": now + pp.duel_countdown, "out": {}, "ended_at": -1.0}
	_next_duel += 1
	_duels.append(d)
	a.duel_with = b.id
	b.duel_with = a.id
	emit({"type": "duel_start", "duel": d.id, "source": a.id, "target": b.id, "a_name": a.display_name,
			"b_name": b.display_name, "flag": d.flag, "starts_at": d.starts_at})


func _update_duels() -> void:
	var pp := rules.party_play
	for d in _duels.duplicate():
		if d.state == "over":
			if now - d.ended_at >= pp.duel_flag_linger:
				_duels.erase(d)
			continue
		var a: Hero = _heroes.get(d.a)
		var b: Hero = _heroes.get(d.b)
		if a == null or b == null:
			# A disconnect (or leaving the zone) forfeits.
			_end_duel(d, d.b if a == null else d.a, d.a if a == null else d.b, "left")
			continue
		if not a.alive or not b.alive:
			# Died to something else.
			_end_duel(d, b.id if not a.alive else a.id, a.id if not a.alive else b.id, "died")
			continue
		if d.state == "countdown":
			if now >= d.starts_at:
				d.state = "live"
				a.duel_live = true
				b.duel_live = true
				emit({"type": "duel_fight", "duel": d.id, "source": a.id, "target": b.id})
			continue
		for h in [a, b]:
			h.combat_until = combat_until_from_now() # dueling is combat
			var outside: bool = h.move.pos.distance_to(d.flag) > pp.duel_radius
			if outside and not d.out.has(h.id):
				d.out[h.id] = now
				emit({"type": "duel_out", "duel": d.id, "target": h.id, "seconds": pp.duel_out_of_bounds_seconds})
			elif not outside and d.out.has(h.id):
				d.out.erase(h.id)
				emit({"type": "duel_back", "duel": d.id, "target": h.id})
			elif outside and now - float(d.out[h.id]) >= pp.duel_out_of_bounds_seconds:
				_end_duel(d, a.id if h == b else b.id, h.id, "fled")
				break


## Ends a duel: nothing lost but the duel; the buffs and debuffs the two put on each
## other go (health and cooldowns stay); everyone near the flag hears who won.
func _end_duel(d: Dictionary, winner_id: int, loser_id: int, reason: String) -> void:
	if d.state == "over":
		return
	d.state = "over"
	d.ended_at = now
	var names := {}
	for id in [d.a, d.b]:
		var h: Hero = _heroes.get(id)
		if h == null:
			continue
		names[id] = h.display_name
		h.duel_with = -1
		h.duel_live = false
		h.buffs.remove_from(d.b if id == d.a else d.a)
		h.combat_until = combat_until_from_now() # out of combat next tick, as after any fight
	emit({"type": "duel_end", "duel": d.id, "source": winner_id, "target": loser_id, "reason": reason,
			"winner_name": names.get(winner_id, "?"), "loser_name": names.get(loser_id, "?"), "flag": d.flag,
			"radius": rules.party_play.duel_announce_radius})


## Duels in this zone as plain data (everyone near sees the flag).
func duels_view() -> Array:
	var out: Array = []
	for d in _duels:
		var out_left := {}
		for id in d.out:
			out_left[id] = maxf(rules.party_play.duel_out_of_bounds_seconds - (now - float(d.out[id])), 0.0)
		out.append({"id": d.id, "a": d.a, "b": d.b, "flag": d.flag, "state": d.state, "starts_at": d.starts_at,
				"radius": rules.party_play.duel_radius, "out": out_left})
	return out


## One drop on the ground for `hero`, scattered near where `enemy` fell (on
## walkable ground, else right where it fell).
func _drop_for(hero: Hero, item: ItemDef, count: int, enemy: Enemy, fight: Array = []) -> void:
	var pp := rules.party_play
	var at := enemy.move.pos
	var p := at + Vector2.from_angle(ctx.rng.randf() * TAU) * ctx.rng.randf() * pp.drop_scatter
	if not grid.is_walkable(MoveState.tile_of(p)):
		p = at
	var id := drops.add(hero.id, item, count, p, now + pp.drop_seconds, enemy.def.id, fight)
	emit({"type": "drop", "target": hero.id, "drop": id, "item": String(item.id), "count": count,
			"rarity": int(item.rarity)})


## Picks up one of the hero's own drops within reach: into the bag (what doesn't fit
## stays on the ground); the party hears who looted what.
func _intent_pick_up(hero: Hero, drop_id: int) -> String:
	if not hero.alive:
		return "dead"
	var d := drops.find(drop_id)
	if d.is_empty() or d.owner != hero.id:
		return "no_loot"
	if hero.move.pos.distance_to(d.pos) > rules.party_play.pickup_range:
		return "too_far"
	var bind: Dictionary = d.bind if not d.bind.is_empty() \
			else Binding.on_acquire(d.item, d.fight, now + rules.party_play.bop_trade_seconds)
	var left := hero.bag.add(d.item, d.count, bind)
	if left >= d.count:
		return "bag_full"
	var taken: int = d.count - left
	if left > 0:
		d.count = left
	else:
		drops.remove(drop_id)
	emit({"type": "looted", "source": hero.id, "target": hero.id, "name": hero.display_name,
			"item": String(d.item.id), "count": taken, "rarity": int(d.item.rarity)})
	return "bag_full" if left > 0 else ""


## Everyone on a fighting enemy's threat table (and the enemy) is in combat.
## Everyone an enemy is fighting stays in combat until the next tick re-checks
## (plus `combat_exit_seconds`, 0 by default: combat ends when the last enemy
## fighting you dies, evades or drops you).
func combat_until_from_now() -> float:
	return now + rules.combat_exit_seconds + rules.tick_seconds * 1.5


func _update_combat_state() -> void:
	var until := combat_until_from_now()
	for enemy in enemies():
		if enemy.state != Enemy.State.COMBAT or not enemy.alive:
			continue
		enemy.combat_until = until
		for id in enemy.threat.ids():
			var a := get_actor(id)
			if a != null and a.alive:
				a.combat_until = until


func _regen() -> void:
	var dt := rules.tick_seconds
	for id in _sorted(ctx.actors):
		var a: Actor = ctx.actors[id]
		if not a.alive:
			continue
		var s := a.current_stats(now)
		var fighting := a.in_combat(now)
		var hp_pct := rules.in_combat_hp_regen_percent if fighting else rules.out_of_combat_hp_regen_percent
		var mana_pct := rules.in_combat_mana_regen_percent if fighting else rules.out_of_combat_mana_regen_percent
		mana_pct += a.buffs.mana_regen_percent(now)
		a.hp = minf(a.hp + s.hp * hp_pct / 100.0 * dt, s.hp)
		a.mana = clampf(a.mana + s.mana * mana_pct / 100.0 * dt, 0.0, s.mana) # greyed ground drains it
		if a.mana <= 0.0:
			_end_draining_buffs(a)


## Ends a hero's flight (Jet Propulsion: a buff that flies) or Air Scooter ride, with no landing burst: another
## ability was pressed (2026-11-30).
func _land_flight(hero: Hero) -> void:
	for id in hero.buffs.ids():
		var d: BuffDef = ContentDB.buffs.get(id)
		if d != null and (d.flies or id == &"air_scooter"): # the scooter too (2026-12-01)
			hero.buffs.remove(id)
			emit({"type": "buff_end", "target": hero.id, "buff": id})


## Out of mana: buffs that draw it (Jet Propulsion, mana_regen_percent < 0) end, with
## their end burst (only running out of mana bursts since 2026-11-30).
func _end_draining_buffs(a: Actor) -> void:
	for id in a.buffs.ids():
		var d: BuffDef = ContentDB.buffs.get(id)
		if d == null or d.mana_regen_percent >= 0.0:
			continue
		a.buffs.remove(id)
		emit({"type": "buff_end", "target": a.id, "buff": id})
		if d.end_ability != null:
			_end_buff_ability(a, {"ability": d.end_ability, "radius": d.end_radius, "source": a.id})


func _take_id() -> int:
	return ids.next()


static func _sorted(d: Dictionary) -> Array:
	var ids := d.keys()
	ids.sort()
	return ids


# --- Escorts ------------------------------------------------------------------

## An escort waits while no party member on its quest is this close.
const ESCORT_WAIT_RADIUS := 6
## Seconds per tile an escorted NPC or caravan walks.
const ESCORT_STEP_SECONDS := 0.7
## After arriving, it stays this long, then goes back to where it started.
const ESCORT_HOME_SECONDS := 30.0
## After dying, it is back where it started this long later.
const ESCORT_RESPAWN_SECONDS := 5.0

## Escorts under way: npc id -> {"quest", "objective", "next" (waypoint index),
## "arrived_at" (-1 while walking), "died_at" (-1 while alive)}.
var _escorts := {}


## The escorted NPCs and caravans walking right now (enemies may attack them).
func escortees() -> Array[Npc]:
	var out: Array[Npc] = []
	for id in _sorted(_escorts):
		var npc: Npc = _npcs.get(id)
		if npc != null and npc.alive and npc.escorting:
			out.append(npc)
	return out


## Escort state of the NPC `npc_id` ({} if none): for tests and the debug console.
func escort_of(npc_id: int) -> Dictionary:
	return _escorts.get(npc_id, {})


## Talking to an escortee of a quest the hero is on sets the escort off.
func _try_start_escort(hero: Hero, npc: Npc) -> void:
	if _escorts.has(npc.id) or not npc.alive:
		return
	for def in quests.values():
		var i: int = def.escort_objective()
		if i < 0 or not QuestLog.is_active(hero, def.id):
			continue
		var o: QuestObjective = def.objectives[i]
		if o.npc != npc.def.id or o.zone != zone.id or QuestLog.progress(hero, def, i) >= 1:
			continue
		_escorts[npc.id] = {"quest": def.id, "objective": i, "next": 0, "arrived_at": -1.0, "died_at": -1.0}
		npc.set_escorting(true)
		emit({"type": "escort_started", "source": npc.id, "target": hero.id, "quest": def.id})
		return
	# Playtest 2026-12-08 (PT-30): an escortee only sets off for a hero on its quest.
	# Say which quest it waits for, so a hero who came without it knows why it stays.
	for def in quests.values():
		var i: int = def.escort_objective()
		if i < 0:
			continue
		var o: QuestObjective = def.objectives[i]
		if o.npc == npc.def.id and o.zone == zone.id and not QuestLog.status(hero, def) in [QuestLog.Status.ACTIVE, QuestLog.Status.READY, QuestLog.Status.DONE]:
			emit({"type": "escort_needs_quest", "source": npc.id, "target": hero.id, "quest": def.id})
			return


func _update_escorts() -> void:
	for id in _sorted(_escorts):
		var e: Dictionary = _escorts[id]
		var npc: Npc = _npcs.get(id)
		var def: QuestDef = quests.get(e.quest)
		if npc == null or def == null:
			_escorts.erase(id)
			continue
		if e.died_at >= 0.0:
			if now >= e.died_at + ESCORT_RESPAWN_SECONDS:
				_end_escort(npc)
			continue
		if e.arrived_at >= 0.0:
			if now >= e.arrived_at + ESCORT_HOME_SECONDS:
				_end_escort(npc)
			continue
		var o: QuestObjective = def.objectives[e.objective]
		var goal: Vector2i = o.path[e.next]
		var last: bool = e.next == o.path.size() - 1
		var d := npc.move.pos.distance_to(Vector2(goal))
		if d <= Navigator.REACHED + 0.05 or (d <= 1.2 and (not last or is_occupied(goal, npc))):
			e.next += 1
			if e.next >= o.path.size():
				Navigator.stop(npc)
				_escort_arrived(npc, def, e)
			continue
		if not _escort_has_company(npc, def):
			Navigator.stop(npc) # waits for the party
			continue
		npc.move.free = true
		Navigator.go(self, npc, goal, (1.0 / ESCORT_STEP_SECONDS) / npc.base_move_speed(rules), 0.0, Callable(), 512)


## Whether a living party member on the escort's quest is close enough to follow.
func _escort_has_company(npc: Npc, def: QuestDef) -> bool:
	for h in heroes():
		if h.alive and QuestLog.is_active(h, def.id) and GridModel.distance(h.tile(), npc.tile()) <= ESCORT_WAIT_RADIUS:
			return true
	return false


func _escort_arrived(npc: Npc, def: QuestDef, e: Dictionary) -> void:
	e.arrived_at = now
	npc.set_escorting(false)
	_drop_from_threat(npc)
	emit({"type": "escort_arrived", "source": npc.id, "quest": def.id})
	for h in heroes():
		if GridModel.distance(h.tile(), npc.tile()) <= QUEST_SHARE_RADIUS:
			for ev in QuestLog.set_progress(h, def, e.objective, 1):
				emit(ev)


## The escort died: the quest fails for every party member here who is on it;
## its giver offers it again, and the escortee is back home a little later.
func _escort_died(npc: Npc) -> void:
	var e: Dictionary = _escorts.get(npc.id, {})
	if e.is_empty() or e.died_at >= 0.0:
		return
	e.died_at = now
	npc.set_escorting(false)
	_drop_from_threat(npc)
	var def: QuestDef = quests.get(e.quest)
	emit({"type": "escort_failed", "source": npc.id, "quest": e.quest})
	for h in heroes():
		for ev in QuestLog.fail(h, def):
			emit(ev)


func _end_escort(npc: Npc) -> void:
	_escorts.erase(npc.id)
	Navigator.stop(npc)
	npc.move.free = false
	npc.reset_home()
	if is_occupied(npc.home_tile, npc):
		npc.move.place(find_free_tile_near(npc.home_tile))
	emit({"type": "respawn", "target": npc.id})


func _drop_from_threat(actor: Actor) -> void:
	for enemy in enemies():
		enemy.threat.remove(actor.id)


# --- The opening (Multiplayer characters, Act I rework 2026-12-09) -----------------

## Where the Millbrook fight happens: the fields across the river (level-10 wolves
## and boars there; the level-14 farm beasts are further south).
const OPENING_TILE := Vector2i(28, 19)
## The pack waiting there, and its level.
const OPENING_WOLVES := 3
const OPENING_LEVEL := 10


func _intent_opening_ready(hero: Hero) -> String:
	if hero.opening != 1:
		return "no_opening"
	hero.opening = 2
	emit({"type": "opening_ready", "source": hero.id, "target": hero.id})
	return ""


## The host cuts everyone still in the opening into the Millbrook fight together:
## they stand in the south fields, a wolf pack on them.
func _intent_opening_start(hero: Hero) -> String:
	if hero.id != host_hero_id:
		return "not_host"
	var party: Array[Hero] = []
	for a in ctx.actors.values():
		if a is Hero and (a as Hero).opening > 0:
			party.append(a)
	if party.is_empty():
		return "no_opening"
	var center := OPENING_TILE if zone.id == &"town" else hero.tile()
	var spots := DebugCommands._free_tiles_near(self, center, party.size())
	for i in party.size():
		var h := party[i]
		h.opening = 0
		if i < spots.size():
			h.move.place(spots[i])
		h.hp = h.current_stats(now).hp
		h.mana = h.current_stats(now).mana
	var wolf: EnemyDef = load("res://content/enemies/wolf.tres")
	var scaled := DebugCommands.at_level(wolf, OPENING_LEVEL)
	var pack: Array = DebugCommands._free_tiles_near(self, center + Vector2i(0, 3), party.size() + OPENING_WOLVES)
	pack = pack.filter(func(t): return not spots.has(t))
	for t in pack.slice(0, OPENING_WOLVES):
		var e := add_enemy(scaled, t)
		e.level = scaled.level
		e.temporary = true
	emit({"type": "opening_start", "source": hero.id, "target": hero.id,
			"heroes": party.map(func(h): return h.id)})
	return ""
