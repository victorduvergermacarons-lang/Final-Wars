extends Node
## Playtest 2026-12-09 (PT-WG): every map on one shared grid. Ark Landing hangs off the
## Crossing's north-west side as the way into Tidereach (on to Lunhaven, Cleared Lands
## below it); Deepcut no longer leads to Black-water Run; the Windsteppe sits off
## Millbrook's north-east side; gates moved or added so the two Tidereach loops close
## and no two maps overlap. Saved through the map editor's ZoneSaver (each link written
## on both maps). Gates on north sides are laid bare (strips removed, the rest of the
## border made bush) for tools/once/edge_strips.tscn to strip again afterwards:
##   EDGES_ONLY=weaverfall,ark_landing,cleared_lands godot --headless --path . res://tools/once/edge_strips.tscn
## Usage: godot --headless --path . res://tools/once/world_grid.tscn

const UP := Vector2i.UP
const RIGHT := Vector2i.RIGHT
const DOWN := Vector2i.DOWN
const LEFT := Vector2i.LEFT

## Every link on the grid: zone -> [[side, to, offset], ...] (both ends listed; the
## saver writes each on both maps anyway).
const EDGES := {
	"town": [[RIGHT, "greenfields", 13], [UP, "windsteppe", 27], [DOWN, "crossing", 0]],
	"windsteppe": [[DOWN, "town", -27]],
	"crossing": [[UP, "town", 0], [RIGHT, "deepcut_road", -9], [LEFT, "ark_landing", -12]],
	"deepcut": [[LEFT, "deepcut_road", -7]],
	"blackwater_run": [[LEFT, "canopy_walk", 4], [DOWN, "lunhaven", -10]],
	"ark_landing": [[RIGHT, "crossing", 12], [LEFT, "lunhaven", 12], [DOWN, "cleared_lands", 0]],
	"cleared_lands": [[UP, "ark_landing", 0]],
	"lunhaven": [[UP, "blackwater_run", 10], [RIGHT, "ark_landing", -12], [LEFT, "weaverfall", -4], [DOWN, "river_lowlands", 0]],
	"canopy_walk": [[DOWN, "weaverfall", -26], [RIGHT, "blackwater_run", -4]],
	"weaverfall": [[UP, "canopy_walk", 26], [RIGHT, "lunhaven", 4], [DOWN, "moonwave_estuary", 28]],
	"moonwave_estuary": [[UP, "weaverfall", -28], [DOWN, "moonwater_lagoon", -12]],
	"moonwater_lagoon": [[UP, "moonwave_estuary", 12], [RIGHT, "river_lowlands", 0]],
}

## North-side gates after the move (strips go everywhere else on those sides):
## zone -> {side: [first, last] along it}. A side missing here gets no gate.
const NORTH_GATES := {
	"weaverfall": {UP: [4, 7]},
	"ark_landing": {LEFT: [18, 21]},
	"cleared_lands": {UP: [18, 21]},
}

var tilesets := {}


func _ready() -> void:
	tilesets = TilesetData.load_all()
	var stage := OS.get_environment("STAGE")
	match stage:
		"deepcut":
			_cut_deepcut()
		"windsteppe":
			_windsteppe()
		"ark":
			_ark()
		"grid":
			_grid()
		"retire":
			var t := _open("town")
			t.zone.edges = t.zone.edges.filter(func(e): return e.to_zone != &"wilds")
			_save("town", t)
		"check":
			for id in ContentDB.zones:
				var z: ZoneDef = ContentDB.zones[id]
				for p in ZoneCheck.problems(z, GridModel.from_zone(z)):
					print("  check %s: %s" % [id, p])
		_:
			push_error("STAGE=retire|deepcut|windsteppe|ark|grid|check")
	get_tree().quit()


func _open(id: String) -> ZoneEdit:
	var path := "res://content/zones/%s.tres" % id
	var z: ZoneDef = ContentDB.zones[StringName(id)]
	var ts: TilesetData = tilesets[z.tileset if z.tileset != "" else "iso_basic"]
	return ZoneEdit.new(ZoneEdit.load_working(path, ts), ts)


func _save(id: String, edit: ZoneEdit) -> void:
	var saver := ZoneSaver.new()
	var err := saver.save(edit, "res://content/zones/%s.tres" % id)
	print("saved %s: %s %s" % [id, error_string(err), saver.notes])
	for p in ZoneCheck.problems(edit.zone, _grid_of(edit)):
		print("  check %s: %s" % [id, p])


func _grid_of(edit: ZoneEdit) -> GridModel:
	return GridModel.from_zone(edit.zone)


func _set_edges(edit: ZoneEdit, id: String) -> void:
	var list: Array[ZoneEdge] = []
	for l in EDGES[id]:
		var e := ZoneEdge.new()
		e.side = l[0]
		e.to_zone = StringName(l[1])
		e.offset = l[2]
		list.append(e)
	edit.zone.edges = list


func _tiles(from: Vector2i, to: Vector2i) -> Array:
	var out := []
	for y in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			out.append(Vector2i(x, y))
	return out


func _paint(edit: ZoneEdit, from: Vector2i, to: Vector2i, terrain: String, h: int = -1) -> void:
	var tiles := _tiles(from, to)
	_warn_things(edit, tiles)
	edit.paint_terrain(tiles, terrain)
	edit.paint_prop(tiles, "")
	if h >= 0:
		edit.set_height(tiles, h)


## Says so if anything stands on tiles about to be painted.
func _warn_things(edit: ZoneEdit, tiles: Array) -> void:
	for t in tiles:
		for r in edit.things_at(t):
			var d: Variant = edit.thing(r)
			if d is ZoneDecor and d.art != null and d.art.resource_path.begins_with("res://assets/edges/"):
				continue
			print("  note: %s stands on painted tile %s" % [edit.describe(r), t])


## Strips off, the north sides bare: gate tiles take the ground in front of them,
## every other border tile is bush (edge_strips lays pieces there afterwards).
func _bare_north(edit: ZoneEdit, id: String) -> void:
	var z := edit.zone
	var keep: Array[ZoneDecor] = []
	for d in z.decor:
		if d.art == null or not d.art.resource_path.begins_with("res://assets/edges/"):
			keep.append(d)
	z.decor = keep
	z.forget_decor_cache()
	var gates: Dictionary = NORTH_GATES.get(id, {})
	for side in [UP, LEFT]:
		var n := edit.width() if side == UP else edit.depth()
		var g: Array = gates.get(side, [-1, -2])
		for i in n:
			var t := Vector2i(i, 0) if side == UP else Vector2i(0, i)
			var front := t + (Vector2i(0, 1) if side == UP else Vector2i(1, 0))
			if i >= g[0] and i <= g[1]:
				edit.paint_terrain([t], edit.terrain_at(front))
				edit.set_height([t], edit.height_at(front))
			elif not (t.x == 0 and t.y == 0 and side == LEFT): # the corner was done with UP
				edit.paint_terrain([t], "bush")
			edit.paint_prop([t], "")
	var all: Array[Vector2i] = []
	all.assign(_tiles(Vector2i.ZERO, Vector2i(edit.width() - 1, edit.depth() - 1)))
	edit._rebake(all)


# --- Stages --------------------------------------------------------------------

## Deepcut's river exit to Black-water Run closed with the canyon's red wall; Black-water
## Run's south-east gate (the road from Deepcut) closed with bush.
func _cut_deepcut() -> void:
	var dc := _open("deepcut")
	_paint(dc, Vector2i(0, 26), Vector2i(1, 37), "red_wall", 6)
	_set_edges(dc, "deepcut")
	_save("deepcut", dc)
	var bw := _open("blackwater_run")
	_paint(bw, Vector2i(71, 8), Vector2i(71, 11), "bush", 1)
	_set_edges(bw, "blackwater_run")
	_save("blackwater_run", bw)


## The Windsteppe off Millbrook's north-east side: its gate on the south-west border at
## x 42-43 (Millbrook's 15-16 + 27), a road from there up to the old east road, whose
## stub on to the old Crossing gate goes back to dry steppe. Released heroes go to
## Millbrook. The rest of that border is a bush hedge, like Millbrook's across it.
func _windsteppe() -> void:
	var w := _open("windsteppe")
	var stub := []
	for y in w.depth():
		for x in range(44, w.width()):
			if w.terrain_at(Vector2i(x, y)) == "path":
				stub.append(Vector2i(x, y))
	w.paint_terrain(stub, "steppe_dry")
	_paint(w, Vector2i(42, 23), Vector2i(43, 43), "path")
	var hedge := _tiles(Vector2i(0, 43), Vector2i(41, 43)) + _tiles(Vector2i(44, 43), Vector2i(55, 43))
	_warn_things(w, hedge)
	w.paint_terrain(hedge, "bush")
	w.paint_prop(hedge, "")
	w.zone.respawn_zone = &"town"
	_set_edges(w, "windsteppe")
	_save("windsteppe", w)
	var t := _open("town")
	_set_edges(t, "town")
	_save("town", t)


## Ark Landing off the Crossing's north-west side: gates on its south-east side (rows
## 6-9, to the Crossing), north-west side (rows 18-21, to Lunhaven) and south-west side
## (x 18-21, a boardwalk across the bay to Cleared Lands); its north-east gate closed.
## Cleared Lands' gates move to its north-east side (x 18-21, from Ark Landing).
func _ark() -> void:
	var a := _open("ark_landing")
	_paint(a, Vector2i(31, 6), Vector2i(31, 9), "mud", 0)
	_paint(a, Vector2i(18, 20), Vector2i(21, 31), "boardwalk", 1)
	_bare_north(a, "ark_landing")
	_set_edges(a, "ark_landing")
	_save("ark_landing", a)
	var c := _open("cleared_lands")
	_paint(c, Vector2i(35, 63), Vector2i(38, 63), "bush", 1)
	_paint(c, Vector2i(18, 1), Vector2i(21, 3), "clay")
	_bare_north(c, "cleared_lands")
	_set_edges(c, "cleared_lands")
	_save("cleared_lands", c)
	var cr := _open("crossing")
	_set_edges(cr, "crossing")
	_save("crossing", cr)
	var lu := _open("lunhaven") # its way south-east now leads to Ark Landing
	for e in lu.zone.edges:
		if e.side == RIGHT:
			e.to_zone = &"ark_landing"
			e.offset = -12
	_save("lunhaven", lu)


## The two Tidereach loops closed: Lunhaven's boardwalk south runs 44 tiles further over
## the black water (so Lowlands lies level with the Lagoon), Weaverfall's way to Canopy
## Walk moves to the west end of its plateau (a cut like the old one), its way to
## Lunhaven two rows south, the Estuary's way to the Lagoon two tiles west.
func _grid() -> void:
	var lu := _open("lunhaven")
	var last := lu.depth() - 1
	var cols := []
	for x in lu.width():
		cols.append([lu.terrain_at(Vector2i(x, last)), lu.height_at(Vector2i(x, last))])
	lu.resize({DOWN: 44}, "black_water", 0)
	for x in lu.width():
		var tiles := _tiles(Vector2i(x, last + 1), Vector2i(x, lu.depth() - 1))
		lu.paint_terrain(tiles, cols[x][0])
		lu.set_height(tiles, cols[x][1])
	_set_edges(lu, "lunhaven")
	_save("lunhaven", lu)
	var wv := _open("weaverfall")
	_paint(wv, Vector2i(4, 0), Vector2i(7, 8), "clay", 1)
	_paint(wv, Vector2i(40, 1), Vector2i(43, 8), "roots", 4)
	_paint(wv, Vector2i(47, 22), Vector2i(47, 23), "bush", 1)
	_paint(wv, Vector2i(47, 26), Vector2i(47, 27), "mud", 0)
	_bare_north(wv, "weaverfall")
	_set_edges(wv, "weaverfall")
	_save("weaverfall", wv)
	var es := _open("moonwave_estuary")
	_paint(es, Vector2i(42, 55), Vector2i(43, 55), "clay", 1)
	_paint(es, Vector2i(46, 55), Vector2i(47, 55), "bush", 1)
	_set_edges(es, "moonwave_estuary")
	_save("moonwave_estuary", es)
	for id in ["canopy_walk", "moonwater_lagoon", "blackwater_run"]:
		var e := _open(id)
		_set_edges(e, id)
		_save(id, e)
