class_name ServerSession
extends LocalSession
## Host: runs the authoritative WorldSim like solo play, plays as one of the
## heroes itself, and serves remote players over ENet. Remote intents enter the
## world through the same receive_intent() as the host's own.

var player_name := "Host"
var _heroes_by_peer := {} # peer id -> hero id
## Snapshot deltas per peer: {"zone", "kf" (Snapshot.keyframe_of), "age" (ticks
## since the keyframe), "full" (keyframes still to send in a row)}.
var _delta := {}
## Ticks between keyframes (a full snapshot); deltas in between.
const KEYFRAME_TICKS := 20
## Keyframes sent in a row on joining or changing zone, in case one is lost.
const KEYFRAMES_ON_ARRIVAL := 3


func start_hosting(zones: Array, start_zone: StringName, rules: CombatRules, character: Dictionary, port: int) -> Error:
	var err: Error = Net.host(port)
	if err != OK:
		return err
	start(zones, start_zone, rules, character, randi())
	player_name = local_hero().display_name
	_heroes_by_peer[1] = local_hero_id
	Net.handler = self
	Net.peer_left.connect(_on_peer_left)
	return OK


func _exit_tree() -> void:
	if Net.handler == self:
		Net.close()


## A player joined with their saved character: validate it and bring the hero in.
func on_join(peer_id: int, character: Dictionary) -> void:
	if _heroes_by_peer.has(peer_id):
		return
	if _heroes_by_peer.size() >= Net.MAX_PLAYERS:
		Net.send_refused(peer_id, "The game is full (%d players)." % Net.MAX_PLAYERS)
		return
	var hero := world.add_saved_hero(character, ContentDB)
	_heroes_by_peer[peer_id] = hero.id
	Net.send_welcome(peer_id, hero.id, world.zone_of(hero.id).zone.id)
	events_received.emit([{"type": "joined", "target": hero.id, "name": hero.display_name}])


func on_remote_intent(peer_id: int, intent: Dictionary) -> void:
	var hero_id: int = _heroes_by_peer.get(peer_id, -1)
	if hero_id >= 0:
		receive_intent(hero_id, intent)


func _on_peer_left(peer_id: int) -> void:
	var hero_id: int = _heroes_by_peer.get(peer_id, -1)
	_heroes_by_peer.erase(peer_id)
	_delta.erase(peer_id)
	if hero_id >= 0:
		var name := world.get_actor(hero_id).display_name
		world.remove_hero(hero_id)
		events_received.emit([{"type": "left", "target": hero_id, "name": name}])


## Each remote player gets a snapshot of their own zone, with their private data,
## and only the events of that zone.
func _on_tick(events: Array) -> void:
	for peer_id in _heroes_by_peer:
		if peer_id == 1:
			continue
		var hero_id: int = _heroes_by_peer[peer_id]
		var sim := world.zone_of(hero_id)
		if sim == null:
			continue
		var snap := Snapshot.capture(sim, hero_id)
		snap.time_scale = world.time_scale() # so the client's clock runs at the same pace
		snap.dungeon_testing = world.rules.dungeon_testing
		snap.timing_bars = world.rules.timing_bars_enabled
		_make_delta(peer_id, sim.key, snap)
		Net.send_snapshot(peer_id, snap)
		var zone_id := sim.key # events are tagged with the zone's key (dungeon copies have their own)
		var theirs := events.filter(func(e): return e.get("zone", zone_id) == zone_id)
		if not theirs.is_empty():
			Net.send_events(peer_id, theirs)


## Sends a keyframe every KEYFRAME_TICKS (and a few in a row on arrival in a
## zone); otherwise leaves out what equals the last keyframe (Snapshot.strip).
func _make_delta(peer_id: int, zone_key, snap: Dictionary) -> void:
	var st: Dictionary = _delta.get(peer_id, {})
	if st.is_empty() or st.zone != zone_key:
		st = {"zone": zone_key, "kf": {}, "age": 0, "full": KEYFRAMES_ON_ARRIVAL}
		_delta[peer_id] = st
	if st.full > 0 or st.age >= KEYFRAME_TICKS:
		st.full = maxi(0, st.full - 1)
		st.age = 1
		st.kf = Snapshot.keyframe_of(snap)
		return
	st.age += 1
	Snapshot.strip(snap, st.kf)
