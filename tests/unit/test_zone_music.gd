extends GutTest
## What plays in every zone, for each context (2026-11-21; Dec 13 playtest pack,
## 2026-12-12): Millbrook and Greenfields have their own track, the Crossing and Deepcut
## theirs, the Silent Shaft and the Drowned Dig their dungeon and boss tracks, the
## Windsteppe and Tidereach their region's explore tracks, other wilds the generic
## exploration track; every other fight plays the generic combat track (an elite
## outside a boss's own map too); the draft plays on the title screen.

const AudioScript := preload("res://autoload/audio.gd")
const C := MusicTrackDef.Context

## zone -> [what its own context plays, combat, boss]
const EXPECTED := {
	&"town": [&"town_millbrook", &"combat_generic", &"combat_generic"],
	&"greenfields": [&"town_millbrook", &"combat_generic", &"combat_generic"],
	&"crossing": [&"town_crossing", &"combat_generic", &"combat_generic"],
	&"deepcut": [&"town_deepcut", &"combat_generic", &"combat_generic"],
	&"deepcut_road": [&"explore_generic", &"combat_generic", &"combat_generic"],
	&"silent_shaft": [&"dungeon_silentshaft", &"combat_generic", &"boss_golem"],
	&"windsteppe": [&"explore_windsteppe", &"combat_generic", &"combat_generic"],
	&"blackwater_run": [&"explore_tidereach", &"combat_generic", &"combat_generic"],
	&"river_lowlands": [&"explore_tidereach", &"combat_generic", &"combat_generic"],
	&"canopy_walk": [&"explore_tidereach", &"combat_generic", &"combat_generic"],
	&"moonwave_estuary": [&"explore_tidereach", &"combat_generic", &"combat_generic"],
	&"moonwater_lagoon": [&"explore_tidereach", &"combat_generic", &"combat_generic"],
	&"glowfen_ponds": [&"explore_tidereach", &"combat_generic", &"combat_generic"],
	&"cleared_lands": [&"explore_tidereach", &"combat_generic", &"combat_generic"],
	&"lunhaven": [&"explore_tidereach", &"combat_generic", &"combat_generic"],
	&"weaverfall": [&"explore_tidereach", &"combat_generic", &"combat_generic"],
	&"ark_landing": [&"explore_tidereach", &"combat_generic", &"combat_generic"],
	&"drowned_dig": [&"dungeon_drowneddig", &"combat_generic", &"boss_riverwyrm"],
	&"moon_tide": [&"explore_tidereach", &"combat_generic", &"combat_generic"],
}

var audio


func before_each() -> void:
	audio = AudioScript.new()
	add_child_autofree(audio)


func _play(ctx: int, z: ZoneDef):
	var r: Dictionary = audio.pick_track(ctx, 1.0, z.region, z.id)
	if r.keep:
		return "keep"
	return r.track.id if r.track != null else "silence"


func test_every_zone_plays_its_music() -> void:
	assert_eq(EXPECTED.size(), ContentDB.zones.size(), "every zone is listed here")
	for id in EXPECTED:
		var z: ZoneDef = ContentDB.zones[id]
		var want: Array = EXPECTED[id]
		assert_eq(_play(z.music_context, z), want[0], "%s (%s)" % [id, C.keys()[z.music_context]])
		assert_eq(_play(C.COMBAT, z), want[1], "%s in a fight" % id)
		assert_eq(_play(C.BOSS, z), want[2], "%s against an elite" % id)


func test_the_draft_no_longer_plays_in_millbrook_or_greenfields() -> void:
	for id in [&"town", &"greenfields"]:
		var z: ZoneDef = ContentDB.zones[id]
		for ctx in [C.TOWN, C.EXPLORE]:
			assert_eq(_play(ctx, z), &"town_millbrook", "%s, %s" % [id, C.keys()[ctx]])
	assert_eq(audio.pick_track(C.TITLE).track.id, &"idle_draft", "the title screen keeps the draft")


func test_the_new_tracks_are_imported_and_loop() -> void:
	for id in [&"town_millbrook", &"town_crossing", &"dungeon_silentshaft", &"explore_generic", &"combat_generic",
			&"town_deepcut", &"boss_golem", &"dungeon_drowneddig", &"boss_riverwyrm"]:
		var t: MusicTrackDef = audio.tracks.filter(func(x): return x.id == id)[0]
		assert_true(ResourceLoader.exists(t.file), "%s is imported" % id)
		assert_true(t.loop)


func test_the_boss_tracks_play_in_their_fights() -> void:
	var shaft: ZoneDef = ContentDB.zones[&"silent_shaft"]
	assert_eq(_play(C.BOSS, shaft), &"boss_golem", "the Golem's track wins in its fight")
	assert_eq(_play(C.DUNGEON, shaft), &"dungeon_silentshaft", "the dungeon track otherwise")
	var dig: ZoneDef = ContentDB.zones[&"drowned_dig"]
	assert_eq(_play(C.BOSS, dig), &"boss_riverwyrm", "the Riverwyrm's track in its fight")
	assert_eq(_play(C.DUNGEON, dig), &"dungeon_drowneddig")


## Playtest 2026-12-08 (PT-51): the water song plays in every water zone (towns, wilds
## and the Moon Tide), so walking between them never restarts it. The Drowned Dig has
## its own theme since the Dec 13 pack (2026-12-12).
func test_the_water_song_carries_on_through_every_water_zone() -> void:
	var water := []
	for id in ContentDB.zones:
		if ContentDB.zones[id].region == Regions.Id.TIDEREACH and id != &"drowned_dig":
			water.append(id)
	assert_gte(water.size(), 11)
	for id in water:
		var z: ZoneDef = ContentDB.zones[id]
		assert_eq(_play(z.music_context, z), &"explore_tidereach", String(id))
	audio.set_context(C.EXPLORE, 1.0, Regions.Id.TIDEREACH)
	audio.step(2.0)
	var player: int = audio._active
	for id in water:
		var z: ZoneDef = ContentDB.zones[id]
		audio.set_context(z.music_context, 1.0, z.region, z.id)
		assert_eq(audio._active, player, "%s: no restart" % id)


func test_a_song_played_once_holds_until_it_ends_or_the_hero_leaves() -> void:
	var town: ZoneDef = ContentDB.zones[&"town"]
	audio.set_context(town.music_context, 1.0, town.region, town.id)
	assert_eq(audio.current_track.id, &"town_millbrook")
	assert_true(audio.play_once(&"town_crossing", &"town"))
	assert_eq(audio.current_track.id, &"town_crossing")
	audio.set_context(town.music_context, 1.0, town.region, town.id)
	assert_eq(audio.current_track.id, &"town_crossing", "Millbrook's own track waits")
	audio.once_finished()
	audio.set_context(town.music_context, 1.0, town.region, town.id)
	assert_eq(audio.current_track.id, &"town_millbrook", "back once it has played")
	var t: MusicTrackDef = audio.tracks.filter(func(x): return x.id == &"town_crossing")[0]
	assert_true(t.loop, "the Crossing still loops at the Crossing")
	audio.play_once(&"town_crossing", &"town")
	var g: ZoneDef = ContentDB.zones[&"greenfields"]
	audio.set_context(g.music_context, 1.0, g.region, g.id)
	assert_eq(audio.current_track.id, &"town_millbrook", "leaving Millbrook ends it")
	assert_false(audio.play_once(&"no_such_track", &"town"))
