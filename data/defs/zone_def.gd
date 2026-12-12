class_name ZoneDef
extends Resource
## Authoring data for one zone's grid. Rows are strings so a zone can be edited
## by hand in the inspector or the .tres text.
##
## height_rows: one char per tile, '0'-'9' then 'a'-'z' for heights 10-35, or
##              ' ' (NO_TILE) where the map has no tile at all: maps need not be
##              rectangles. A missing tile is a wall (nothing walks or flies into
##              it); spells and arrows fly over it. Its other rows hold ' ' in
##              terrain_rows, '#' in walk_rows and '.' in prop and sight rows.
## walk_rows:   '.' walkable, any other char (e.g. '#') blocked.
## Row 0 is the top (smallest y). Every row must be `width` chars long.
##
## Tiled zones also name a tileset (res://assets/tiles/<id>/) and give a terrain
## layer: terrain_rows, one char per tile, each char mapped to one of the
## tileset's terrain kinds by terrain_legend. For those zones the tileset decides
## walkability: ContentDB rebuilds walk_rows from it at load (bake_walkability).
## prop_rows (optional, '.' = none) put props from the tileset's prop groups on
## tiles, mapped by prop_legend; props and terrain also fill sight_rows ('#'
## blocks line of sight and projectiles).

@export var id: StringName = &""
@export var display_name: String = ""
@export var height_rows: PackedStringArray = []
@export var walk_rows: PackedStringArray = []
## Where released heroes respawn (nearest one wins).
@export var graveyards: Array[Vector2i] = []
## Zones without a graveyard of their own send released heroes to another zone's
## (e.g. the Crossing's shrine); "" = respawn in this zone.
@export var respawn_zone: StringName = &""
@export var hero_spawns: Array[Vector2i] = []
@export var enemy_spawns: Array[EnemySpawn] = []
@export var exits: Array[ZoneExit] = []
## Named places drawn on the map.
@export var landmarks: Array[ZoneLandmark] = []
## Placeholder objects (wells, tents, carts…) drawn as shapes with labels; they
## block their tile (baked into walk_rows / sight_rows for tiled zones).
@export var decor: Array[ZoneDecor] = []
## Dungeons: a way out that opens once every enemy in the copy is dead (the
## Silent Shaft: a portal in the Foreman's chamber back to Deepcut's mine
## entrance); null = none. It works like any exit, for every hero who steps on it.
@export var cleared_exit: ZoneExit
## Map sides that lead into other zones (walk off the edge).
@export var edges: Array[ZoneEdge] = []
@export var npcs: Array[NpcSpawn] = []
## Tileset id (see TilesetData); empty for placeholder-drawn zones.
@export var tileset: StringName = &""
@export var terrain_rows: PackedStringArray = []
## Terrain char -> terrain kind name in the tileset, e.g. {".": "grass", "~": "water"}.
@export var terrain_legend: Dictionary = {}
## One char per tile, '.' = no prop; others map to prop groups via prop_legend.
@export var prop_rows: PackedStringArray = []
@export var prop_legend: Dictionary = {}
## '#' blocks line of sight; empty = nothing does (only height). Baked for tiled zones.
@export var sight_rows: PackedStringArray = []
## How things in front of the local hero fade round it here; null = the defaults
## (content/rules/see_through.tres).
@export var see_through: SeeThroughDef
## The jungle light here (canopy shade, light shafts, mist, fireflies, the colour
## grade; the Tidereach look draft); null = none. Look only.
@export var jungle_light: JungleLightDef

## The region the zone is in (picks its explore music; see MusicTrackDef.regions).
@export var region: Regions.Id = Regions.Id.HEARTLAND
## Hero levels this map is built for (min, max), following the quest order: Act I
## 10-20, Act II 20-36 (2026-12-12). Towns and hubs span the quests given there.
## (0, 0) = none. Checked by tests/integration/test_leveling_route.gd.
@export var level_band: Vector2i = Vector2i.ZERO
@export_group("Audio")
## Which music plays here (SoundDirector switches to combat/boss music in fights).
@export var music_context: MusicTrackDef.Context = MusicTrackDef.Context.EXPLORE
## The ambience loop key ("" = ambience_<id>; see SoundCatalog).
@export var ambience: StringName = &""
## A track (MusicTrackDef id) played once, not looped, the first time the party
## arrives here: once per world, saved with the world's flags as
## "arrival_music:<zone>" (Millbrook: the Crossing's song). &"" = none.
@export var arrival_music: StringName = &""
## The zone's bond (0..1). Low bond will switch music to drained variants
## (AudioConfig.drained_bond_below); nothing lowers it yet.
@export_range(0.0, 1.0) var bond: float = 1.0
@export_group("")

## A dungeon: instanced per party (World), entered through an exit tile that
## names it. Needs `requires_quest` (active or done) and a big enough party.
@export var dungeon: bool = false
@export var requires_quest: StringName = &""
## Its boss fight, if any (BossEncounter runs it).
@export var encounter: BossEncounterDef

## Enemy testing map: TestingGrounds builds the whole layout at load, one pen
## per enemy type (so new enemies show up without editing the map).
@export var enemy_pens: bool = false
## Respawn time for this zone's enemies (seconds; < 0 = each enemy type's own).
@export var enemy_respawn_seconds: float = -1.0

const HEIGHT_CHARS := "0123456789abcdefghijklmnopqrstuvwxyz"
## The height char of a tile the map doesn't have.
const NO_TILE := " "


## The edge a hero on `tile` leaves by, stepping off toward `dir`: an edge whose
## span holds the tile first, else one for the whole side (null if none).
func edge_toward(dir: Vector2i, tile: Vector2i = Vector2i(-1, -1)) -> ZoneEdge:
	var whole: ZoneEdge = null
	for e in edges:
		if e == null or e.side != dir:
			continue
		if e.span.x >= 0:
			if tile.x >= 0 and e.covers(tile):
				return e
		elif whole == null:
			whole = e
	return whole


func get_width() -> int:
	return height_rows[0].length() if not height_rows.is_empty() else 0


func get_depth() -> int:
	return height_rows.size()


## Whether the map has a tile at `p` (inside its rectangle and not NO_TILE).
func has_tile(p: Vector2i) -> bool:
	return p.y >= 0 and p.y < height_rows.size() and p.x >= 0 and p.x < height_rows[p.y].length() \
			and height_rows[p.y][p.x] != NO_TILE


func has_terrain() -> bool:
	return tileset != &"" and not terrain_rows.is_empty()


## The prop group at `p` ("" for none).
func prop_at(p: Vector2i) -> String:
	if p.y < 0 or p.y >= prop_rows.size() or p.x < 0 or p.x >= prop_rows[p.y].length():
		return ""
	return str(prop_legend.get(prop_rows[p.y][p.x], ""))


## The decor object on tile `p`, or null.
func decor_at(p: Vector2i) -> ZoneDecor:
	if _decor_count != decor.size():
		_decor_count = decor.size()
		_decor_by_tile.clear()
		for d in decor:
			if d != null:
				for t in d.footprint():
					_decor_by_tile[t] = d
	return _decor_by_tile.get(p)


var _decor_by_tile := {}
var _decor_count := -1


## Objects were moved (the map editor): look them up afresh.
func forget_decor_cache() -> void:
	_decor_by_tile.clear()
	_decor_count = -1


## The terrain kind at `p` ("" outside the map or without a terrain layer).
func terrain_at(p: Vector2i) -> String:
	if p.y < 0 or p.y >= terrain_rows.size() or p.x < 0 or p.x >= terrain_rows[p.y].length():
		return ""
	return str(terrain_legend.get(terrain_rows[p.y][p.x], ""))


## Rebuilds walk_rows and sight_rows from the tileset: a tile is walkable when
## its terrain is (all variants of a terrain agree; see validate_terrain) and its
## prop, if any, is; it blocks sight when its top block or its prop does.
## Slippery tiles (a terrain's "friction" below 1 in its tileset), baked with the
## walk rows: tile -> friction. None today.
var friction_tiles := {}
## Water tiles (the tileset's water terrains, no blocking prop or decor on them),
## baked with the walk rows: tile -> true. Hovering units cross them.
var water_tiles := {}


func bake_walkability(ts: TilesetData) -> void:
	friction_tiles = {}
	water_tiles = {}
	var walk: PackedStringArray = []
	var sight: PackedStringArray = []
	for y in terrain_rows.size():
		var wrow := ""
		var srow := ""
		for x in terrain_rows[y].length():
			var p := Vector2i(x, y)
			var baked := bake_tile(ts, p)
			if baked.friction != 1.0:
				friction_tiles[p] = baked.friction
			if baked.get("water", false):
				water_tiles[p] = true
			wrow += "." if baked.walkable else "#"
			srow += "#" if baked.blocks_sight else "."
		walk.append(wrow)
		sight.append(srow)
	walk_rows = walk
	sight_rows = sight


## One tile's walkability, sight and friction from its terrain, prop and decor
## (what bake_walkability writes; the map editor re-bakes painted tiles with it).
func bake_tile(ts: TilesetData, p: Vector2i) -> Dictionary:
	if not has_tile(p):
		return {"walkable": false, "blocks_sight": false, "friction": 1.0}
	var terrain := terrain_at(p)
	var walkable := ts.terrain_walkable(terrain)
	var blocks := ts.blocks_sight(ts.pick(terrain, p))
	var group := prop_at(p)
	if group != "":
		var prop := ts.pick_prop(group, p)
		walkable = walkable and ts.is_walkable(prop)
		blocks = blocks or ts.blocks_sight(prop)
	var d := decor_at(p)
	if d != null:
		walkable = walkable and not d.blocks_walk()
		blocks = blocks or d.blocks_sight()
	var water := ts.is_water_terrain(terrain) and not blocks and d == null
	return {"walkable": walkable, "blocks_sight": blocks, "friction": ts.terrain_friction(terrain), "water": water}


## Problems with the terrain layer against its tileset (empty = fine).
func validate_terrain(ts: TilesetData) -> PackedStringArray:
	var errors: PackedStringArray = []
	if ts == null:
		return PackedStringArray(["%s: unknown tileset %s" % [id, tileset]])
	if terrain_rows.size() != height_rows.size():
		errors.append("%s: terrain_rows has %d rows, height_rows has %d" % [id, terrain_rows.size(), height_rows.size()])
	for y in terrain_rows.size():
		if terrain_rows[y].length() != get_width():
			errors.append("%s: terrain row %d has length %d, expected %d" % [id, y, terrain_rows[y].length(), get_width()])
		for x in terrain_rows[y].length():
			var c := terrain_rows[y][x]
			if c == NO_TILE and not has_tile(Vector2i(x, y)):
				continue
			if not terrain_legend.has(c):
				errors.append("%s: terrain char '%s' at (%d,%d) is not in the legend" % [id, c, x, y])
	for c in terrain_legend:
		var name := str(terrain_legend[c])
		if not ts.terrains.has(name):
			errors.append("%s: legend '%s' names unknown terrain %s" % [id, c, name])
		elif not ts.terrain_walkability_consistent(name):
			errors.append("%s: terrain %s mixes walkable and unwalkable tiles" % [id, name])
	if not prop_rows.is_empty() and prop_rows.size() != terrain_rows.size():
		errors.append("%s: prop_rows has %d rows, terrain_rows has %d" % [id, prop_rows.size(), terrain_rows.size()])
	for y in prop_rows.size():
		if prop_rows[y].length() != get_width():
			errors.append("%s: prop row %d has length %d, expected %d" % [id, y, prop_rows[y].length(), get_width()])
		for x in prop_rows[y].length():
			var c := prop_rows[y][x]
			if c != "." and not prop_legend.has(c):
				errors.append("%s: prop char '%s' at (%d,%d) is not in the legend" % [id, c, x, y])
	for c in prop_legend:
		if not ts.props.has(str(prop_legend[c])):
			errors.append("%s: prop legend '%s' names unknown prop group %s" % [id, c, prop_legend[c]])
	return errors


static func parse_height(c: String) -> int:
	return HEIGHT_CHARS.find(c.to_lower())


func validate() -> PackedStringArray:
	var errors: PackedStringArray = []
	var w := get_width()
	if w == 0:
		errors.append("%s: empty height_rows" % id)
		return errors
	if walk_rows.size() != height_rows.size():
		errors.append("%s: walk_rows has %d rows, height_rows has %d" % [id, walk_rows.size(), height_rows.size()])
	for y in height_rows.size():
		var row := height_rows[y]
		if row.length() != w:
			errors.append("%s: height row %d has length %d, expected %d" % [id, y, row.length(), w])
		for x in row.length():
			if row[x] != NO_TILE and parse_height(row[x]) < 0:
				errors.append("%s: bad height char '%s' at (%d,%d)" % [id, row[x], x, y])
	if not sight_rows.is_empty() and sight_rows.size() != height_rows.size():
		errors.append("%s: sight_rows has %d rows, height_rows has %d" % [id, sight_rows.size(), height_rows.size()])
	for y in sight_rows.size():
		if sight_rows[y].length() != w:
			errors.append("%s: sight row %d has length %d, expected %d" % [id, y, sight_rows[y].length(), w])
	for y in walk_rows.size():
		if walk_rows[y].length() != w:
			errors.append("%s: walk row %d has length %d, expected %d" % [id, y, walk_rows[y].length(), w])
	for p in graveyards + hero_spawns:
		if p.x < 0 or p.y < 0 or p.x >= w or p.y >= height_rows.size():
			errors.append("%s: point %s out of bounds" % [id, p])
	var decor_tiles := {}
	for d in decor:
		if d == null:
			errors.append("%s: empty decor entry" % id)
		elif d.tile.x < 0 or d.tile.y < 0 or d.tile.x >= w or d.tile.y >= height_rows.size():
			errors.append("%s: decor %s out of bounds" % [id, d.tile])
		else:
			for t in d.footprint():
				if t.x >= w or t.y >= height_rows.size():
					errors.append("%s: decor at %s runs off the map" % [id, d.tile])
					break
				if decor_tiles.has(t):
					errors.append("%s: two decor objects on %s" % [id, t])
					break
				decor_tiles[t] = true
	for n in npcs:
		if n == null or n.npc == null:
			errors.append("%s: NPC spawn without an NPC" % id)
	for e in exits:
		if e == null:
			errors.append("%s: empty exit" % id)
		elif e.tile.x < 0 or e.tile.y < 0 or e.tile.x >= w or e.tile.y >= height_rows.size():
			errors.append("%s: exit %s out of bounds" % [id, e.tile])
		elif (e.to_zone == &"" or e.to_zone == self.id) and (e.to_tile.x < 0 or e.to_tile.y < 0 \
				or e.to_tile.x >= w or e.to_tile.y >= height_rows.size()):
			errors.append("%s: lift at %s leads out of the map" % [id, e.tile])
	for edge in edges:
		if edge == null or edge.to_zone == &"":
			errors.append("%s: edge without a destination" % id)
		elif not GridModel.DIRECTIONS.has(edge.side):
			errors.append("%s: edge side %s is not a direction" % [id, edge.side])
	for spawn in enemy_spawns:
		if spawn == null or spawn.enemy == null:
			errors.append("%s: enemy spawn without an enemy" % id)
		elif spawn.tile.x < 0 or spawn.tile.y < 0 or spawn.tile.x >= w or spawn.tile.y >= height_rows.size():
			errors.append("%s: enemy spawn %s out of bounds" % [id, spawn.tile])
	return errors
