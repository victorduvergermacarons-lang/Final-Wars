extends Node
## What the host sends each remote player: snapshot size (raw and compressed, the
## way Net.send_snapshot packs it) and the host's time to build it, on every map
## with four heroes standing at its first spawn. Also the client's time to apply it.
##   godot --headless --path . res://tools/perf/snapshot_profile.tscn
## ENet sends packets of about 1.4 KB; a bigger snapshot is split into pieces and,
## being unreliable, is dropped whole when any piece is lost.


func _ready() -> void:
	var ids: Array = ContentDB.zones.keys()
	ids.sort()
	print("PROFILE zone | actors | raw KB | packed KB | packets | KB/s per client | capture ms | apply ms")
	var total := 0.0
	var dtotal := 0.0
	var n := 0
	for zid in ids:
		var zone: ZoneDef = ContentDB.zones[zid]
		if zone.dungeon:
			continue
		var w := World.new(ContentDB.zones.values(), ContentDB.rules.duplicate(), 1, zid, ContentDB.quests)
		var heroes := []
		for i in 4:
			heroes.append(w.add_saved_hero(CharacterData.new_character("P%d" % i,
					ContentDB.heroes[&"adventurer"], null, null, &"multiplayer", ContentDB.rules), ContentDB, zid))
		for t in 40:
			w.step()
		var sim: WorldSim = w.zone_of(heroes[1].id)
		var viewer: int = heroes[1].id
		var t0 := Time.get_ticks_usec()
		var snap: Dictionary
		for k in 20:
			snap = Snapshot.capture(sim, viewer)
		var capture_ms := (Time.get_ticks_usec() - t0) / 20000.0
		var raw := var_to_bytes(snap)
		var packed := raw.compress(FileAccess.COMPRESSION_DEFLATE)
		var cw := ClientWorld.new(zone, ContentDB.rules.duplicate(), ContentDB)
		cw.local_hero_id = viewer
		cw.apply_snapshot(snap)
		t0 = Time.get_ticks_usec()
		for k in 20:
			cw.apply_snapshot(bytes_to_var(packed.decompress(raw.size(), FileAccess.COMPRESSION_DEFLATE)))
		var apply_ms := (Time.get_ticks_usec() - t0) / 20000.0
		var kb := packed.size() / 1024.0
		total += kb
		n += 1
		print("PROFILE %s | %d | %.1f | %.2f | %d | %.0f | %.2f | %.2f" % [zid, snap.actors.size(), raw.size() / 1024.0,
				kb, ceili(packed.size() / 1400.0), kb * 20.0, capture_ms, apply_ms])
		# A delta a tick later, against that snapshot as the keyframe.
		var kf := Snapshot.keyframe_of(Snapshot.capture(sim, viewer))
		w.step()
		var dsnap := Snapshot.capture(sim, viewer)
		Snapshot.strip(dsnap, kf)
		var draw := var_to_bytes(dsnap)
		var dpacked := draw.compress(FileAccess.COMPRESSION_DEFLATE)
		cw.apply_snapshot(dsnap)
		dtotal += dpacked.size() / 1024.0
		print("PROFILE    delta: raw %.1f KB, packed %.2f KB, %d packet(s), %.0f KB/s" % [draw.size() / 1024.0,
				dpacked.size() / 1024.0, ceili(dpacked.size() / 1400.0), dpacked.size() / 1024.0 * 20.0])
		var sizes := {}
		for key in snap:
			sizes[key] = var_to_bytes(snap[key]).size()
		var keys := sizes.keys()
		keys.sort_custom(func(a, b): return sizes[a] > sizes[b])
		print("PROFILE    biggest: ", ", ".join(keys.slice(0, 4).map(func(k): return "%s %.1f KB" % [k, sizes[k] / 1024.0])))
	print("PROFILE average packed %.2f KB, delta %.2f KB" % [total / maxi(n, 1), dtotal / maxi(n, 1)])
	get_tree().quit()
