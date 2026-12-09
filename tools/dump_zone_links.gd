extends SceneTree
## Writes every zone's size, region, edges, doors and walk rows to a JSON file, for the
## world map PDF (tools/world_map_pdf.py).
## Usage: godot --headless --path . -s res://tools/dump_zone_links.gd -- <out.json>

func _init() -> void:
	var out_path: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "user://zones.json"
	var zones := []
	await process_frame # ContentDB is ready
	var db = root.get_node("ContentDB")
	for id in db.zones:
		var z: ZoneDef = db.zones[id]
		var edges := []
		for e in z.edges:
			edges.append({"side": [e.side.x, e.side.y], "to": String(e.to_zone), "offset": e.offset, "span": [e.span.x, e.span.y]})
		var exits := []
		for x in z.exits:
			exits.append({"tile": [x.tile.x, x.tile.y], "to": String(x.to_zone), "to_tile": [x.to_tile.x, x.to_tile.y]})
		zones.append({"id": String(id), "name": z.display_name, "w": (z.height_rows[0].length() if not z.height_rows.is_empty() else 0), "h": z.height_rows.size(),
				"region": Regions.Id.keys()[z.region], "dungeon": z.dungeon, "edges": edges, "exits": exits,
				"walk": Array(z.walk_rows), "heights": Array(z.height_rows),
				"spawn": [z.hero_spawns[0].x, z.hero_spawns[0].y] if not z.hero_spawns.is_empty() else null,
				"respawn_zone": String(z.respawn_zone)})
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(zones))
	f.close()
	print("wrote %d zones to %s" % [zones.size(), out_path])
	quit()
