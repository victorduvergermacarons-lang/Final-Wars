extends SceneTree
## The Tidereach look (2026-12-09) on the map files: re-runnable, it reads whatever the
## Tidereach maps hold now and changes only what still needs it.
##   godot --headless --path . -s res://tools/once/tidereach_look_zones.gd
## For every zone of region Tidereach:
## - the root-lattice ground ("roots") becomes moss (the user: "really bad");
## - big trees that cover housing go (TidereachLook.covers: on or next to its
##   footprint, or drawn after it with a pixel over one of its pixels);
## - undergrowth as the draft (density 1.7 in the wilds, 1 in towns and dungeons):
##   ferns and leafy plants on moss, reeds on land beside water, lily pads on open
##   water, only where a tile has no prop and nothing stands on it;
## - its jungle light (content/rules/jungle_light*.tres: towns and dungeons their own);
## then walk_rows and sight_rows are baked again and the file saved.

const WILD_DENSITY := 1.7
const TOWN_DENSITY := 1.0
const LIGHT := "res://content/rules/jungle_light.tres"
const LIGHT_TOWN := "res://content/rules/jungle_light_town.tres"
const LIGHT_CAVE := "res://content/rules/jungle_light_cave.tres"
const SPARE_CHARS := "uvwxyzUVWXYZ0123456789"


func _init() -> void:
	var tilesets := TilesetData.load_all()
	var dir := DirAccess.open("res://content/zones")
	for file in dir.get_files():
		if not file.ends_with(".tres"):
			continue
		var path := "res://content/zones/" + file
		var zone: ZoneDef = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
		if zone == null or zone.region != Regions.Id.TIDEREACH or zone.tileset == &"":
			continue
		var ts: TilesetData = tilesets[zone.tileset]
		var notes := []
		# 1. The root lattice becomes moss.
		for k in zone.terrain_legend.keys():
			if str(zone.terrain_legend[k]) == TidereachLook.BAD_TERRAIN:
				zone.terrain_legend[k] = TidereachLook.BAD_TERRAIN_BECOMES
				notes.append("roots -> moss")
		# 2. Big trees off housing.
		var gone := TidereachLook.trees_over_housing(zone)
		for d in gone:
			zone.decor.erase(d)
		if not gone.is_empty():
			notes.append("%d big trees off housing" % gone.size())
		# 3. Undergrowth.
		var town := zone.music_context == MusicTrackDef.Context.TOWN or zone.dungeon
		var density := TOWN_DENSITY if town else WILD_DENSITY
		notes.append("%d plants" % _undergrowth(zone, ts, density))
		# 4. Its jungle light.
		var light := LIGHT_CAVE if zone.dungeon else (LIGHT_TOWN if zone.music_context == MusicTrackDef.Context.TOWN else LIGHT)
		zone.jungle_light = load(light)
		_drop_unused_props(zone)
		zone.bake_walkability(ts)
		var err := ResourceSaver.save(zone, path)
		print("%s: %s (save %d)" % [zone.id, ", ".join(notes), err])
	quit()


func _undergrowth(zone: ZoneDef, ts: TilesetData, density: float) -> int:
	var busy := {}
	for d in zone.decor:
		for p in d.footprint():
			busy[p] = true
	for s in zone.enemy_spawns:
		busy[s.tile] = true
	for s in zone.npcs:
		busy[s.tile] = true
	for p in zone.hero_spawns + zone.graveyards:
		busy[p] = true
	for e in zone.exits:
		busy[e.tile] = true
	for l in zone.landmarks:
		busy[l.tile] = true
	var trees := []
	for d in zone.decor:
		if d.art != null and TidereachLook.art_name(d).substr(0, 3) in ["JT-", "TR-", "ZR-"] \
				and not TidereachLook.is_housing(d):
			trees.append(d.front_tile())
	var under := _char(zone, "undergrowth")
	var reeds := _char(zone, "bank_reeds")
	var lilies := _char(zone, "lilies")
	var added := 0
	var rows := zone.prop_rows
	for y in rows.size():
		var row := rows[y]
		for x in row.length():
			var p := Vector2i(x, y)
			if row[x] != "." or busy.has(p) or not zone.has_tile(p):
				continue
			var t := zone.terrain_at(p)
			if t in TidereachLook.WATER:
				if TidereachLook.wants_lilies(p, density) and not _touches_land(zone, p):
					row[x] = lilies
					added += 1
				continue
			if not (t in TidereachLook.UNDERGROWTH_GROUND):
				continue
			if _beside_water(zone, ts, p):
				if TidereachLook.wants_reeds(p, density):
					row[x] = reeds
					added += 1
				continue
			var near := false
			for q in trees:
				if absi(q.x - p.x) + absi(q.y - p.y) <= 3:
					near = true
					break
			if TidereachLook.wants_undergrowth(p, near, density):
				row[x] = under
				added += 1
		rows[y] = row
	zone.prop_rows = rows
	return added


## Legend letters no prop row uses go (the map editor drops them on save, so a map would no
## longer save back the same).
func _drop_unused_props(zone: ZoneDef) -> void:
	var used := {}
	for row in zone.prop_rows:
		for c in row:
			used[c] = true
	for k in zone.prop_legend.keys():
		if not used.has(str(k)):
			zone.prop_legend.erase(k)


func _beside_water(zone: ZoneDef, ts: TilesetData, p: Vector2i) -> bool:
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if ts.is_water_terrain(zone.terrain_at(p + d)):
			return true
	return false


func _touches_land(zone: ZoneDef, p: Vector2i) -> bool:
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var t := zone.terrain_at(p + d)
		if t != "" and not (t in TidereachLook.WATER):
			return true
	return false


## The prop legend's char for `group`, added with a spare char when missing.
func _char(zone: ZoneDef, group: String) -> String:
	for k in zone.prop_legend:
		if str(zone.prop_legend[k]) == group:
			return str(k)
	for c in SPARE_CHARS:
		if not zone.prop_legend.has(c):
			zone.prop_legend[c] = group
			return c
	push_error("no spare prop char in " + str(zone.id))
	return "."
