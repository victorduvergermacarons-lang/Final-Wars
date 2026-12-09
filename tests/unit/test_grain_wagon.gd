extends GutTest
## The Guild grain wagon (quest 1-04) is drawn with the approved wagon art
## (OP-01-6), mirrored when it drives toward the right of the screen.


func test_grain_wagon_has_its_art() -> void:
	var def: NpcDef = ContentDB.npcs[&"grain_caravan"]
	assert_eq(def.kind, NpcDef.Kind.CARAVAN)
	assert_not_null(def.sprite)
	assert_eq(def.sprite.resource_path, "res://assets/props/heartland/OP-01-6.png")


func test_caravans_face_where_they_drive() -> void:
	var def: NpcDef = ContentDB.npcs[&"grain_caravan"]
	# drawn facing south-west: as drawn going down or left, mirrored going right or up
	assert_false(NpcDef.sprite_mirrored(def, Vector2i.DOWN))
	assert_false(NpcDef.sprite_mirrored(def, Vector2i.LEFT))
	assert_true(NpcDef.sprite_mirrored(def, Vector2i.RIGHT))
	assert_true(NpcDef.sprite_mirrored(def, Vector2i.UP))
	# a notice board never turns
	var board: NpcDef = ContentDB.npcs[&"guild_board"]
	assert_false(NpcDef.sprite_mirrored(board, Vector2i.RIGHT))


func test_mirrored_texture_is_kept() -> void:
	var tex: Texture2D = load("res://assets/props/heartland/OP-01-6.png")
	var m := DecorPainter.mirrored(tex)
	assert_eq(m.get_size(), tex.get_size())
	assert_same(DecorPainter.mirrored(tex), m, "made once")
