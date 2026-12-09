extends GutTest
## What plays in every zone, for each context (2026-11-21): Millbrook and Greenfields
## have their own track, the Crossing its own, the Silent Shaft its dungeon track (the
## Golem's fight keeps it until its boss file exists), the Windsteppe and Tidereach
## their region's explore tracks; the draft plays on the title screen and where nothing
## else fits. "keep" = whatever already plays carries on.

const AudioScript := preload("res://autoload/audio.gd")
const C := MusicTrackDef.Context

## zone -> [what its own context plays, combat, boss]
const EXPECTED := {
	&"town": [&"town_millbrook", "keep", "keep"],
	&"greenfields": [&"town_millbrook", "keep", "keep"],
	&"crossing": [&"town_crossing", "keep", "keep"],
	&"deepcut": [&"idle_draft", "keep", "keep"],
	&"deepcut_road": [&"idle_draft", "keep", "keep"],
	&"silent_shaft": [&"dungeon_silentshaft", "keep", "keep"],
	&"windsteppe": [&"explore_windsteppe", "keep", "keep"],
	&"tidereach_shore": [&"explore_tidereach", "keep", "keep"],
	&"wilds": [&"idle_draft", "keep", "keep"],
	&"blackwater_run": [&"explore_tidereach", "keep", "keep"],
	&"river_lowlands": [&"explore_tidereach", "keep", "keep"],
	&"canopy_walk": [&"explore_tidereach", "keep", "keep"],
	&"moonwave_estuary": [&"explore_tidereach", "keep", "keep"],
	&"moonwater_lagoon": [&"explore_tidereach", "keep", "keep"],
	&"glowfen_ponds": [&"explore_tidereach", "keep", "keep"],
	&"cleared_lands": [&"explore_tidereach", "keep", "keep"],
	&"lunhaven": [&"explore_tidereach", "keep", "keep"],
	&"weaverfall": [&"explore_tidereach", "keep", "keep"],
	&"ark_landing": [&"explore_tidereach", "keep", "keep"],
	&"drowned_dig": [&"explore_tidereach", "keep", "keep"],
	&"moon_tide": [&"explore_tidereach", "keep", "keep"],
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
	for id in [&"town_millbrook", &"town_crossing", &"dungeon_silentshaft"]:
		var t: MusicTrackDef = audio.tracks.filter(func(x): return x.id == id)[0]
		assert_true(ResourceLoader.exists(t.file), "%s is imported" % id)
		assert_true(t.loop)


func test_the_golem_track_takes_over_once_its_file_exists() -> void:
	var shaft: ZoneDef = ContentDB.zones[&"silent_shaft"]
	var boss: MusicTrackDef = audio.tracks.filter(func(x): return x.id == &"boss_golem")[0]
	var stand_in := boss.duplicate()
	stand_in.file = "res://audio/music/music_idle_draft.ogg" # stands in for the missing file
	audio.tracks.append(stand_in)
	assert_eq(_play(C.BOSS, shaft), &"boss_golem", "the boss track wins in its fight")
	assert_eq(_play(C.DUNGEON, shaft), &"dungeon_silentshaft", "the dungeon track otherwise")


## Playtest 2026-12-08 (PT-51): the water song plays in every water zone (towns, wilds,
## dungeons, the old test shore), so walking between them never restarts it.
func test_the_water_song_carries_on_through_every_water_zone() -> void:
	var water := [&"tidereach_shore"]
	for id in ContentDB.zones:
		if ContentDB.zones[id].region == Regions.Id.TIDEREACH:
			water.append(id)
	assert_gt(water.size(), 12)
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
