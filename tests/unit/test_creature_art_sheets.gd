extends GutTest
## Every creature's sheets fit its art data (frame size, one row per facing, the
## flash sheet laid out like the sheet), and the dark-outline sheets (playtest
## 2026-12-08, tools/once/import_dark_outline.py) are the ones in use.

const DARK_OUTLINE := ["old_grizzlehide_art", "earth_golem_art", "burrowing_wyrm_art",
		"hollowed_wyrm_art", "mire_slime_art", "mire_slimelet_art"]


func _arts() -> Dictionary:
	var out := {}
	for f in DirAccess.get_files_at("res://content/creatures"):
		if f.ends_with(".tres"):
			out[f.get_basename()] = load("res://content/creatures/" + f)
	return out


func test_every_sheet_fits_its_art() -> void:
	for name in _arts():
		var art: CreatureArtDef = _arts()[name]
		for anim in art.sheets:
			var tex: Texture2D = art.sheets[anim]
			assert_not_null(tex, "%s %s" % [name, anim])
			if tex == null:
				continue
			var size := Vector2i(tex.get_size())
			assert_eq(size.x % art.frame_size.x, 0, "%s %s: whole frames across" % [name, anim])
			assert_eq(size.y / art.frame_size.y, art.rows.size(), "%s %s: a row per facing" % [name, anim])
			if art.flash_sheets.has(anim) and art.flash_sheets[anim] != null:
				assert_eq(Vector2i(art.flash_sheets[anim].get_size()), size, "%s %s: flash sheet laid out the same" % [name, anim])


func test_the_dark_outline_sheets_are_used() -> void:
	var arts := _arts()
	for name in DARK_OUTLINE:
		var art: CreatureArtDef = arts[name]
		for anim in art.sheets:
			assert_string_contains(art.sheets[anim].resource_path, "/dark_outline/", "%s %s" % [name, anim])
			assert_string_contains(art.flash_sheets[anim].resource_path, "/dark_outline/no_shadow/", "%s %s" % [name, anim])


func test_grizzlehide_mauls_on_its_charge_and_walks_by_stride() -> void:
	var art: CreatureArtDef = ContentDB.enemies[&"old_grizzlehide"].art
	assert_true(art.sheets.has("maul"))
	assert_eq(art.timed_abilities.get(&"charge", [""])[0], "maul", "the charge plays the maul")
	assert_almost_eq(art.windup_for(&"charge"), 0.64, 0.01, "same wind-up as before")
	assert_false(art.fps.has("walk"), "the walk follows the distance walked")
	var move := MoveState.new()
	var f0 := art.run_frame(move, "se", "walk", 0.0)
	move.screen_odometer = 3.54 * 2.0
	assert_eq(art.run_frame(move, "se", "walk", 0.0), (f0 + 2) % art.frame_count("walk"), "two strides, two frames")
	assert_eq(art.run_frame(move, "se", "walk", 5.0), (f0 + 2) % art.frame_count("walk"), "standing time doesn't move the feet")


func test_hornets_have_their_art() -> void:
	var hornet: EnemyDef = ContentDB.enemies[&"giant_hornet"]
	var nest: EnemyDef = ContentDB.enemies[&"hornet_nest"]
	assert_not_null(hornet.art, "the hornet is drawn (AN-07-19 to 24)")
	assert_not_null(nest.art, "the nest is drawn (AN-07-30 to 32)")
	assert_true(hornet.art.sheets.has("sting") and hornet.art.sheets.has("death"))
	assert_true(nest.art.sheets.has("swarm") and nest.art.sheets.has("death"))
	assert_almost_eq(hornet.art.windup_for(&"hornet_sting"), 0.25, 0.01, "the sting lands on its dive")
	assert_almost_eq(nest.art.windup_for(&"nest_swarm"), 0.64, 0.01, "the swarm pours out as before")
