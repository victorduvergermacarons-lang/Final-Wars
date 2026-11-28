extends GutTest
## Tiles and small world images drawn from shared textures (fire-optimization, step 3):
## every packed region holds exactly the pixels of its own image.


func _random_texture(size: Vector2i, seed_: int) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			img.set_pixel(x, y, Color(rng.randf(), rng.randf(), rng.randf(), float(rng.randi_range(0, 1))))
	return ImageTexture.create_from_image(img)


func test_packed_images_keep_their_pixels() -> void:
	var texs := [_random_texture(Vector2i(36, 36), 1), _random_texture(Vector2i(300, 20), 2), _random_texture(Vector2i(5, 70), 3)]
	var packed := TexturePacker.pack(texs)
	assert_eq(packed.size(), 3)
	for t in texs:
		var a: AtlasTexture = packed[t]
		assert_eq(a.get_size(), t.get_size())
		assert_eq(a.get_image().get_data(), t.get_image().get_data(), "the same pixels")
	assert_eq(packed[texs[0]].atlas, packed[texs[1]].atlas, "on one page")


func test_tiles_come_from_one_texture_with_their_own_pixels() -> void:
	var ts: TilesetData = ContentDB.tilesets.values()[0]
	var art := TileArt.for_tileset(ts)
	var ids: Array = ts.tiles.keys().slice(0, 12)
	var pages := {}
	for id in ids:
		var tex := art.texture(int(id))
		assert_true(tex is AtlasTexture, "tile %d packed" % id)
		pages[(tex as AtlasTexture).atlas] = true
		var own: Texture2D = load(ts.tile_path(int(id)))
		var img := own.get_image()
		img.convert(Image.FORMAT_RGBA8)
		assert_eq(tex.get_image().get_data(), img.get_data(), "tile %d: the same pixels" % id)
	assert_eq(pages.size(), 1, "one texture for the tileset")
	assert_not_null(TileArt.solid, "the white square for plain shapes")
