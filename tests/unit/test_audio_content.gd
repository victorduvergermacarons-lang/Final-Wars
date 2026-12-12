extends GutTest
## The sound files themselves (Dec 13 playtest pack, 2026-12-12):
## - every catalog key that has a file (or numbered takes) loads as an imported stream in
##   the format AUDIO_SPEC.md asks for (sound effects 16-bit WAV, world sounds mono), and
##   every file under audio/ belongs to a key the catalog knows (no stray files);
## - every music track's data file points at an imported OGG that loops;
## - every map's ambience key is a catalog ambience key, and its loop (where it has one)
##   is an imported OGG that loops;
## - playing every key through Audio warns only about keys that have no file at all
##   (the "missing" list in AUDIO_SPEC.md), never about a key whose file is there, and the
##   events SoundDirector turns into sounds (quest accepted / handed in, level-up, the
##   end of an act, a party wipe) all have their file.

const AudioScript := preload("res://autoload/audio.gd")

var catalog: SoundCatalog
var config: AudioConfig


func before_all() -> void:
	catalog = SoundCatalog.new(ContentDB)
	config = Audio.config


func _has_file(key: StringName) -> bool:
	var path := config.file_for(key)
	if path == "":
		return false
	if ResourceLoader.exists(path):
		return true
	return ResourceLoader.exists("%s_1.%s" % [path.get_basename(), path.get_extension()])


func _files(path: String, out: Array) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for d in dir.get_directories():
		_files(path.path_join(d), out)
	for f in dir.get_files():
		if f.ends_with(".wav") or f.ends_with(".ogg"):
			out.append(path.path_join(f))


func test_every_key_with_a_file_loads_in_the_right_format() -> void:
	var with_file := 0
	for key in catalog.keys():
		if not _has_file(key):
			continue
		with_file += 1
		var path := config.file_for(key)
		var paths := [path] if ResourceLoader.exists(path) else []
		if paths.is_empty():
			for i in range(1, 10):
				var p := "%s_%d.%s" % [path.get_basename(), i, path.get_extension()]
				if ResourceLoader.exists(p):
					paths.append(p)
		for p in paths:
			var s = load(p)
			assert_true(s is AudioStream, "%s: %s is imported" % [key, p])
			if s is AudioStreamWAV:
				var w := s as AudioStreamWAV
				assert_true(w.format == AudioStreamWAV.FORMAT_16_BITS or w.format == AudioStreamWAV.FORMAT_IMA_ADPCM
						or w.format == AudioStreamWAV.FORMAT_QOA, "%s: 16-bit (or compressed on import)" % key)
				var world := not String(key).begins_with("ui_") and not String(key).begins_with("world_")
				if world:
					assert_false(w.stereo, "%s: world sounds are mono" % key)
			elif p.ends_with(".ogg"):
				assert_true(s is AudioStreamOggVorbis, "%s: OGG Vorbis" % key)
	gut.p("%d of %d sound keys have a file" % [with_file, catalog.keys().size()])
	assert_gt(with_file, 140, "the playtest pack is in")


func test_every_sound_file_belongs_to_a_key() -> void:
	var keys := catalog.keys()
	var files := []
	_files("res://audio/sfx", files)
	_files("res://audio/ambience", files)
	for f in files:
		var key := String(f).get_file().get_basename()
		var take := key.get_slice("_", key.get_slice_count("_") - 1)
		if take.is_valid_int() and not keys.has(StringName(key)):
			key = key.trim_suffix("_" + take)
		assert_true(keys.has(StringName(key)), "%s: no key plays it" % f)
		if keys.has(StringName(key)):
			assert_eq(config.file_for(StringName(key)).get_base_dir(), String(f).get_base_dir(), "%s: in its key's folder" % f)


func test_every_music_track_points_at_an_imported_loop() -> void:
	var audio = AudioScript.new()
	add_child_autofree(audio)
	assert_gte(audio.tracks.size(), 12)
	for t in audio.tracks:
		assert_true(ResourceLoader.exists(t.file), "%s: %s exists" % [t.id, t.file])
		var s = load(t.file)
		assert_true(s is AudioStreamOggVorbis, "%s: OGG Vorbis" % t.id)
		assert_true(t.loop, "%s loops" % t.id)
		assert_false(t.contexts.is_empty(), "%s plays somewhere" % t.id)
		for z in t.zones:
			assert_true(ContentDB.zones.has(z), "%s: zone %s exists" % [t.id, z])


func test_every_maps_ambience_key_resolves() -> void:
	var keys := catalog.keys()
	var silent := []
	for z in ContentDB.zones.values():
		var key := SoundCatalog.ambience_key(z)
		assert_true(keys.has(key), "%s: %s is a catalog key" % [z.id, key])
		assert_eq(config.file_for(key).get_base_dir(), "res://audio/ambience", "%s: an ambience loop" % z.id)
		if _has_file(key):
			var s = load(config.file_for(key))
			assert_true(s is AudioStreamOggVorbis, "%s: OGG Vorbis" % key)
			assert_true((s as AudioStreamOggVorbis).loop, "%s loops on import" % key)
		else:
			silent.append(z.id)
	gut.p("maps still without an ambience loop: %s" % [silent])
	for id in [&"town", &"greenfields", &"deepcut", &"windsteppe", &"river_lowlands", &"silent_shaft"]:
		assert_false(silent.has(id), "%s has its ambience" % id)


func test_playing_every_key_warns_only_about_keys_without_a_file() -> void:
	var audio = AudioScript.new()
	add_child_autofree(audio)
	var expected_missing := {}
	for key in catalog.keys():
		if not _has_file(key):
			expected_missing[key] = true
		if String(key).begins_with("ambience_"):
			audio.set_ambience(key)
		else:
			var p = audio.play(key)
			if p != null:
				p.stop()
	var missing: Dictionary = audio.missing_keys()
	for key in missing:
		assert_true(expected_missing.has(key), "%s has a file but warned as missing" % key)
	for key in catalog.keys():
		if _has_file(key):
			assert_false(missing.has(key), "%s plays" % key)
	gut.p("%d keys still silent (listed in AUDIO_SPEC.md)" % expected_missing.size())


func test_the_director_events_have_their_sounds() -> void:
	for key in [&"ui_quest_accept", &"ui_quest_complete", &"world_level_up", &"world_act_complete",
			&"world_party_wipe", &"ui_click", &"ui_open", &"ui_close", &"ui_loot", &"world_mastered"]:
		assert_true(_has_file(key), "%s has its file" % key)


func test_stings_duck_the_music_for_their_length() -> void:
	for key in [&"world_act_complete", &"world_party_wipe"]:
		var e := config.entry(key)
		assert_not_null(e, "%s has a tuning entry" % key)
		assert_true(e.ducks_music, "%s ducks the music" % key)
		assert_gt(e.duck_seconds, 5.0, "%s holds the duck while it plays" % key)


func test_repeating_sounds_sit_under_the_casts() -> void:
	assert_lt(config.level_db(&"footstep_grass"), config.level_db(&"fire_fireball_cast") - 6.0, "footsteps well under casts")
	assert_lt(config.level_db(&"creature_wolf_step"), config.level_db(&"creature_wolf_bite"), "creature steps under attacks")
	assert_lt(config.level_db(&"weapon_slash_hit"), config.level_db(&"weapon_slash_cast"), "hits a little under casts")
	assert_lt(config.level_db(&"creature_wolf_hurt"), config.level_db(&"creature_wolf_bite"), "hurt cries under attacks")
