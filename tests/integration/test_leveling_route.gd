extends GutTest
## The leveling route for the Dec 13 playtest (2026-12-12): the whole of Acts I and II
## played as a party would (Act1Playthrough: every main and side quest, plus the kills
## on the way to each objective, `TRAVEL`), checking that the party's level when it
## hands each quest in is within a level of the band of the map the quest is played in
## (ZoneDef.level_band): Act I 10-20, Act II 20-36. Also: the main quests alone (no
## side quests) still reach about 20 by the end of Act I (side quests are a buffer, not
## a requirement), and one hero alone levels the same way through Act I.
## Prints the leveling table used in PLAYTEST_DEC13.md (gut.p lines "ROUTE").

const ContentDBScript := preload("res://autoload/content_db.gd")

const ACT1_MAIN := [&"act1_01_guild_comes_to_millbrook", &"act1_02_applicants_wanted",
		&"act1_03_wells_for_the_windsteppe", &"act1_04_grain_for_deepcut", &"act1_05_beasts_on_the_farms",
		&"act1_06_recognition", &"act1_07_the_silent_shaft"]
const ACT2 := [&"act2_01_down_the_river", &"act2_02_a_house_divided", &"act2_03_the_first_burn",
		&"act2_04_jaguars_at_night", &"act2_05_beasts_follow_the_smoke", &"act2_06_stand_firm",
		&"act2_07_the_drowned_dig"]

## The map each quest is played in (its band is the one checked).
const QUEST_ZONE := {
	&"act1_01_guild_comes_to_millbrook": &"town", &"act1_02_applicants_wanted": &"crossing",
	&"act1_03_wells_for_the_windsteppe": &"windsteppe", &"act1_side_the_white_death": &"windsteppe",
	&"act1_04_grain_for_deepcut": &"deepcut_road", &"act1_side_shift_bell": &"deepcut",
	&"act1_05_beasts_on_the_farms": &"town", &"act1_06_recognition": &"crossing",
	&"act1_side_pins_on_the_map": &"crossing", &"act1_07_the_silent_shaft": &"silent_shaft",
	&"word_to_hilda": &"town", &"wolves_at_the_gate": &"greenfields", &"goblin_fetishes": &"greenfields",
	&"bandit_camp": &"greenfields", &"beast_of_greenfields": &"greenfields",
	&"act2_01_down_the_river": &"blackwater_run", &"act2_02_a_house_divided": &"lunhaven",
	&"act2_03_the_first_burn": &"river_lowlands", &"act2_04_jaguars_at_night": &"canopy_walk",
	&"act2_05_beasts_follow_the_smoke": &"moonwave_estuary", &"act2_06_enforce_the_deal": &"moonwater_lagoon",
	&"act2_06_stand_firm": &"cleared_lands", &"act2_07_the_drowned_dig": &"drowned_dig",
}

## Kills on the way (Act1Playthrough.travel): what a party clears between it and the
## objective, kept modest. The dungeons: most of the trash before the boss.
const TRAVEL := {
	&"act1_01_guild_comes_to_millbrook": [[&"town", 2]],
	&"act1_03_wells_for_the_windsteppe": [[&"windsteppe", 2]],
	&"act1_04_grain_for_deepcut": [[&"deepcut_road", 3]],
	&"act1_side_shift_bell": [[&"deepcut", 2]],
	&"act1_05_beasts_on_the_farms": [[&"town", 2]],
	&"act1_07_the_silent_shaft": [[&"silent_shaft", 6]],
	&"act2_01_down_the_river": [[&"blackwater_run", 3]],
	&"act2_03_the_first_burn": [[&"river_lowlands", 2]],
	&"act2_04_jaguars_at_night": [[&"canopy_walk", 2]],
	&"act2_05_beasts_follow_the_smoke": [[&"moonwave_estuary", 2]],
	&"act2_06_stand_firm": [[&"cleared_lands", 2]],
	&"act2_06_enforce_the_deal": [[&"moonwater_lagoon", 2]],
	&"act2_07_the_drowned_dig": [[&"drowned_dig", 5]],
}

var db


func before_all() -> void:
	db = ContentDBScript.new()


func after_all() -> void:
	db.free()


func _run(size: int, quests: Array) -> Act1Playthrough:
	var run := Act1Playthrough.new(db, size)
	run.travel = TRAVEL
	for id in quests:
		if id == &"act2_01_down_the_river":
			assert_true(run.finish_act(&"act1_07_the_silent_shaft", &"crossing"), "back at the Crossing")
		var ok := run.play(id)
		assert_true(ok, "party of %d: %s: %s" % [size, id, run.problem])
		if not ok:
			break
	return run


## One table row per quest, and the band check.
func _report(run: Act1Playthrough, label: String) -> void:
	for entry in run.log:
		var id: StringName = entry[0]
		var q: QuestDef = db.quests[id]
		var zone: ZoneDef = db.zones[QUEST_ZONE[id]]
		var band: Vector2i = zone.level_band
		var done: int = entry[3]
		gut.p("ROUTE %s | %s | %s | %d-%d | %d | %d | %d | %d | %d" % [label, id, zone.id, band.x, band.y,
				q.min_level, q.reward_xp, run.accept_level.get(id, 0), done, entry[1]])
		assert_between(done, band.x - 1, band.y + 1, "%s: %s handed in at level %d, band %d-%d (%s)" % [label, id,
				done, band.x, band.y, zone.id])
		assert_true(run.accept_level.get(id, 0) >= q.min_level, "%s: %s taken at its level" % [label, id])


func test_party_of_four_full_route() -> void:
	var run := _run(4, Act1Playthrough.ORDER + ACT2)
	_report(run, "coop")
	var act1_end := 0
	for entry in run.log:
		if entry[0] == &"act1_07_the_silent_shaft":
			act1_end = entry[3]
	assert_between(act1_end, 20, 21, "about level 20 after the Silent Shaft")
	for h in run.party:
		assert_between(h.level, 35, 37, "%s: about level 36 at the end of Act II" % h.display_name)


func test_party_of_four_main_quests_only_reach_20() -> void:
	var run := _run(4, ACT1_MAIN)
	_report(run, "coop-main")
	assert_between(run.leader().level, 19, 20, "the main quests alone reach about 20 (side quests are a buffer)")


func test_solo_act1() -> void:
	var run := _run(1, Act1Playthrough.ORDER)
	_report(run, "solo")
	assert_between(run.leader().level, 20, 21, "a lone hero ends Act I at about 20")
