extends Node
## Act I rework (2026-12-09): edge strips on the north borders of the Heartland and
## Bedrun maps (EdgeStrips, content/edges/edge_kits.json). Border tiles under a
## piece take the ground in front of them; the piece blocks walking and sight.
## Saved through the map editor's ZoneSaver (walk and sight rows re-baked).
## Usage: godot --headless --path . res://tools/once/edge_strips.tscn

## Zone -> [kit, family on the north-east border, family on the north-west border].
const ZONES := {
	"town": ["heartland", "hedgerow", "canopy"],
	"crossing": ["heartland", "mixed", "canopy"],
	"greenfields": ["heartland", "ivy", "rock"],
	# "wilds" (retired 2026-12-09 with the map): ["heartland", "canopy", "hedgerow"],
	"deepcut_road": ["bedrun", "rock", "rock"],
	"deepcut": ["bedrun", "rock", "rock"],
	# Act II, Tidereach: the Heartland pieces stand in (no Tidereach strips drawn yet;
	# docs/missing-art.md). Lunhaven's borders are open river and the dungeons'
	# are cave walls: no strips there.
	"blackwater_run": ["heartland", "canopy", "ivy", "moss"],
	"river_lowlands": ["heartland", "canopy", "ivy", "moss"],
	"weaverfall": ["heartland", "ivy", "canopy", "moss"],
	"canopy_walk": ["heartland", "canopy", "canopy", "moss"],
	"moonwave_estuary": ["heartland", "ivy", "canopy", "moss"],
	"moonwater_lagoon": ["heartland", "canopy", "ivy", "moss"],
	"ark_landing": ["heartland", "ivy", "canopy", "moss"],
	"glowfen_ponds": ["heartland", "ivy", "ivy", "moss"],
	"cleared_lands": ["heartland", "mixed", "rock", "torn_earth"],
}

var edit: ZoneEdit


func _ready() -> void:
	var tilesets := TilesetData.load_all()
	var only := OS.get_environment("EDGES_ONLY")
	for id in ZONES:
		if only == "" or id in only.split(","):
			_zone(id, tilesets)
	get_tree().quit()


func _zone(id: String, tilesets: Dictionary) -> void:
	var path := "res://content/zones/%s.tres" % id
	var ts: TilesetData = tilesets[ContentDB.zones[StringName(id)].tileset if ContentDB.zones[StringName(id)].tileset != "" else "iso_basic"]
	edit = ZoneEdit.new(ZoneEdit.load_working(path, ts), ts)
	var z := edit.zone
	var conf: Array = ZONES[id]
	var kit: Dictionary = EdgeStrips.kits()[conf[0]]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	# Strips laid on an earlier run are replaced.
	var keep: Array[ZoneDecor] = []
	for d in z.decor:
		if d.art == null or not d.art.resource_path.begins_with("res://assets/edges/"):
			keep.append(d)
	z.decor = keep
	z.forget_decor_cache()
	var taken := {}
	for d in keep:
		for t in d.footprint():
			taken[t] = true
	for n in z.npcs:
		taken[n.tile] = true
	for e in z.enemy_spawns:
		if e.tile.x == 0 or e.tile.y == 0: # off the border the strips take
			e.tile += Vector2i(1 if e.tile.x == 0 else 0, 1 if e.tile.y == 0 else 0)
			print("%s: moved a %s spawn to %s" % [id, e.enemy.id if e.enemy != null else "?", e.tile])
		taken[e.tile] = true
	for p in z.hero_spawns + z.graveyards:
		taken[p] = true
	var added: Array[ZoneDecor] = []
	for side_i in 2:
		var side := EdgeStrips.NORTH_EAST if side_i == 0 else EdgeStrips.NORTH_WEST
		var facing := EdgeStrips.facing_of(side)
		var tiles := EdgeStrips.border(z, side)
		# Gates: walkable border tiles where a map edge leads on (roads out), and
		# doors. Other walkable border tiles (unreachable rim tops) get strips.
		var leads := z.edges.any(func(e): return e.side == side)
		var doors := {}
		for e in z.exits:
			doors[e.tile] = true
		var walk_open := func(t: Vector2i) -> bool: return doors.has(t) or (leads and edit.is_walkable(t))
		var water := func(t: Vector2i) -> bool: return ts.is_water_terrain(z.terrain_at(t))
		var planned := EdgeStrips.plan(tiles, facing, kit, conf[1 + side_i], walk_open, water, rng)
		var front := Vector2i(0, 1) if facing == "L" else Vector2i(1, 0)
		for p in planned.pieces:
			for k in 4:
				var t: Vector2i = tiles[p.start + k]
				var f := t + front
				if not ts.is_water_terrain(z.terrain_at(t)):
					var ground := z.terrain_at(f)
					if ts.is_water_terrain(ground) or not ts.terrain_walkable(ground):
						ground = conf[3] if conf.size() > 3 else ("grass" if conf[0] == "heartland" else "red_earth")
					edit.paint_terrain([t], ground)
				edit.set_height([t], edit.height_at(f))
				edit.paint_prop([t], "")
		var scree: Array[Vector2i] = []
		for t: Vector2i in planned.scree:
			if not scree.has(t) and edit.is_walkable(t) and not taken.has(t) and edit.prop_at(t) == "":
				scree.append(t)
				taken[t] = true
		planned.scree = scree
		added.append_array(EdgeStrips.decor_for(planned, tiles, facing, kit, rng))
		print("%s %s: %s" % [id, facing, ", ".join(planned.pieces.map(func(p): return "%s@%d" % [p.piece.id, p.start]))])
	keep.append_array(added)
	z.decor = keep
	z.forget_decor_cache()
	var all: Array[Vector2i] = []
	for y in edit.depth():
		for x in edit.width():
			all.append(Vector2i(x, y))
	edit._rebake(all)
	var saver := ZoneSaver.new()
	print("saved %s: %s" % [path, error_string(saver.save(edit, path))])
