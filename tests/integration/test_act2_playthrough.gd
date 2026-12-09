extends GutTest
## Act II, Tidereach (2026-12-09): after a full Act I (Act1Playthrough), every Act II
## quest played in order through the intents a client sends: the fleet escorted down
## Black-water Run, Lunhaven's council, Weaverfall's pumps, the jaguar order, the
## estuary, one side of the 2-06 choice (solo: enforce the deal; the party: stand
## firm, and the other side is then shut), the Drowned Dig and the Riverwyrm, the
## end-of-act screen and the walk back to Lunhaven. The act runs from level 20 to
## about 36 (about 44,000 XP: 19,000 at level 20, 63,000 at level 36).

const ContentDBScript := preload("res://autoload/content_db.gd")
const BEFORE := [&"act2_01_down_the_river", &"act2_02_a_house_divided", &"act2_03_the_first_burn",
		&"act2_04_jaguars_at_night", &"act2_05_beasts_follow_the_smoke"]
const ENFORCE := &"act2_06_enforce_the_deal"
const STAND := &"act2_06_stand_firm"
const LAST := &"act2_07_the_drowned_dig"
const FINAL_LEVEL := [35, 37]

var db


func before_all() -> void:
	db = ContentDBScript.new()


func after_all() -> void:
	db.free()


func _play(size: int, choice: StringName) -> Act1Playthrough:
	var run := Act1Playthrough.new(db, size)
	for id in Act1Playthrough.ORDER:
		assert_true(run.play(id), "Act I, %s: %s" % [id, run.problem])
	assert_true(run.finish_act(&"act1_07_the_silent_shaft", &"crossing"), "back at the Crossing")
	var start := run.total_xp(run.leader())
	for id in BEFORE + [choice, LAST]:
		var ok := run.play(id)
		assert_true(ok, "party of %d: %s: %s" % [size, id, run.problem])
		if not ok:
			return run
	for entry in run.log.slice(Act1Playthrough.ORDER.size()):
		gut.p("party of %d: %s  %d kills +%d XP, reward +%d XP -> level %d" % [size, entry[0], entry[4], entry[1], entry[2], entry[3]])
	gut.p("party of %d: Act II earned %d XP, level %d, %d XP in all" % [size, run.total_xp(run.leader()) - start,
			run.leader().level, run.total_xp(run.leader())])
	assert_eq(run.act_end.get("act", 0), 2, "the end-of-act screen for Act II")
	assert_true(run.world.world_flags.has("act2_complete"))
	for h in run.party:
		assert_between(h.level, FINAL_LEVEL[0], FINAL_LEVEL[1], "%s: about level 36" % h.display_name)
		assert_eq(CharacterData.capture(h).records.acts, [1, 2], "%s: Acts I and II saved" % h.display_name)
		var other := STAND if choice == ENFORCE else ENFORCE
		assert_eq(QuestLog.can_accept(h, db.quests[other]), "quest_excluded", "the other path is shut")
	assert_true(run.finish_act(LAST, &"lunhaven"), "everyone is back in Lunhaven")
	return run


func test_solo_hero_completes_act2_enforcing_the_deal() -> void:
	_play(1, ENFORCE)


func test_party_of_four_completes_act2_standing_firm() -> void:
	_play(4, STAND)
