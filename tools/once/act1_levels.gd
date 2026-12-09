extends Node
## Act I rework (2026-12-09): Act I runs from level 10 to 20. Sets the level of
## every Act I enemy spawn (Millbrook's fields 10, its farms 14, the Windsteppe
## 12-13, the Road 13-14, Deepcut 15; the Shaft was placed at 17-20 by
## widen_bedrun.gd), and adds Millbrook's field and farm beasts (quests 1-01 and
## 1-05). Saved through the map editor's ZoneSaver.
## Usage: godot --headless --path . res://tools/once/act1_levels.tscn

var edit: ZoneEdit


func _ready() -> void:
	var ts: TilesetData = TilesetData.load_all()["iso_basic"]
	if OS.get_environment("ONLY") == "brann":
		# Brann, alive, hiding in the Old Shift Office (1-07's "Find Steward Brann").
		var p := _open("silent_shaft", ts)
		edit.add_thing("npc", Vector2i(34, 22), load("res://content/npcs/brann_shaft.tres"))
		_save(p)
		get_tree().quit()
		return
	var wolf: EnemyDef = load("res://content/enemies/wolf.tres")
	var boar: EnemyDef = load("res://content/enemies/boar.tres")
	# Millbrook: the south fields east of the river (1-01) at 10, the south-west
	# farms (1-05) at 14.
	var path := _open("town", ts)
	for s in edit.zone.enemy_spawns:
		s.level = 10
	_add(wolf, Vector2i(29, 24), 10)
	_add(boar, Vector2i(30, 29), 10)
	_add(wolf, Vector2i(3, 24), 14)
	_add(wolf, Vector2i(5, 25), 14)
	_add(boar, Vector2i(2, 27), 14)
	_add(wolf, Vector2i(20, 29), 14)
	_add(boar, Vector2i(21, 28), 14)
	_save(path)
	_levels("windsteppe", ts, {&"iron_wolf": 12, &"stag": 12, &"boar": 12}, {Vector2i(10, 30): 13, Vector2i(8, 32): 13})
	_levels("deepcut_road", ts, {&"wolf": 13, &"bandit_brute": 14, &"burrowing_wyrm": 14}, {})
	_levels("deepcut", ts, {&"salamander_hound": 15, &"burrowing_wyrm": 15}, {})
	get_tree().quit()


func _open(id: String, ts: TilesetData) -> String:
	var path := "res://content/zones/%s.tres" % id
	edit = ZoneEdit.new(ZoneEdit.load_working(path, ts), ts)
	return path


func _save(path: String) -> void:
	var saver := ZoneSaver.new()
	print("saved %s: %s" % [path, error_string(saver.save(edit, path))])


func _add(def: EnemyDef, p: Vector2i, level: int) -> void:
	if not edit.is_walkable(p):
		push_error("not walkable: %s" % p)
	var r := edit.add_thing("enemy", p, def)
	if not r.is_empty():
		edit.zone.enemy_spawns[edit.zone.enemy_spawns.size() - 1].level = level


## Every spawn of each enemy type in `by_type` at that level; `by_tile` overrides.
func _levels(id: String, ts: TilesetData, by_type: Dictionary, by_tile: Dictionary) -> void:
	var path := _open(id, ts)
	for s in edit.zone.enemy_spawns:
		if by_type.has(s.enemy.id):
			s.level = by_type[s.enemy.id]
		if by_tile.has(s.tile):
			s.level = by_tile[s.tile]
	_save(path)
