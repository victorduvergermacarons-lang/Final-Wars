extends SceneTree
## One-off (2026-12-09, playtest item 1): the Wilds' inner bushes become walkable
## thicket. Writes the new terrain, walk and sight rows to user://wilds_thicket_rows.txt;
## they were pasted into content/zones/wilds.tres (plus "t": "thicket" in its legend).

func _init() -> void:
	await process_frame
	var db = root.get_node("/root/ContentDB")
	var z: ZoneDef = db.zones[&"wilds"]
	var ts = db.tilesets[z.tileset]
	var bush_char := ""
	for c in z.terrain_legend:
		if z.terrain_legend[c] == "bush":
			bush_char = c
	var t_char := "t"
	assert(not z.terrain_legend.has(t_char))
	z.terrain_legend[t_char] = "thicket"
	var w := z.get_width()
	var h := z.terrain_rows.size()
	var rows := z.terrain_rows.duplicate()
	for y in h:
		var r: String = rows[y]
		for x in w:
			if r[x] == bush_char and x > 0 and y > 0 and x < w - 1 and y < h - 1:
				r[x] = t_char
		rows[y] = r
	z.terrain_rows = rows
	z.bake_walkability(ts)
	# Keep as bush any thicket the gate can't reach (pockets).
	var grid := GridModel.from_zone(z)
	var start: Vector2i = z.hero_spawns[0]
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var p: Vector2i = queue.pop_front()
		for d in GridModel.DIRECTIONS:
			var n: Vector2i = p + d
			if grid.in_bounds(n) and not seen.has(n) and grid.can_step(p, n, 2):
				seen[n] = true
				queue.append(n)
	var kept := 0
	var conv := 0
	for y in h:
		var r: String = rows[y]
		for x in w:
			if r[x] == t_char:
				if not seen.has(Vector2i(x, y)):
					r[x] = bush_char
					kept += 1
				else:
					conv += 1
		rows[y] = r
	print("converted ", conv, " kept ", kept)
	z.terrain_rows = rows
	z.bake_walkability(ts)
	var f := FileAccess.open("user://wilds_thicket_rows.txt", FileAccess.WRITE)
	f.store_line(_line("terrain_rows", rows))
	f.store_line(_line("walk_rows", z.walk_rows))
	f.store_line(_line("sight_rows", z.sight_rows))
	quit()


func _line(name: String, rows: PackedStringArray) -> String:
	var parts := []
	for r in rows:
		parts.append("\"%s\"" % r)
	return name + " = PackedStringArray(" + ", ".join(parts) + ")"
