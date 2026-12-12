extends GutTest
## The older Heartland quests still in the data (Old Ottilie's and Captain Rowan's, level
## 12-14 since 2026-12-09), played by a party of four after the first Act I quests
## (Dec 13 playtest, 2026-12-12): Word to Hilda, Wolves at the Gate, The Bandit Camp and
## The Beast of Greenfields, accept to hand-in, rewards for everyone. Goblin Fetishes is
## orphaned (no Goblin Shamans spawn anywhere since the 2026-11-17 map edit): it can be
## taken and abandoned, but not finished; this pins that down so it shows if it changes.

const ContentDBScript := preload("res://autoload/content_db.gd")
const FIRST := [&"act1_01_guild_comes_to_millbrook", &"act1_02_applicants_wanted",
		&"act1_03_wells_for_the_windsteppe", &"act1_04_grain_for_deepcut"]
const OLD := [&"word_to_hilda", &"wolves_at_the_gate", &"bandit_camp", &"beast_of_greenfields"]

var db


func before_all() -> void:
	db = ContentDBScript.new()


func after_all() -> void:
	db.free()


func test_party_of_four_plays_the_old_heartland_quests() -> void:
	var run := Act1Playthrough.new(db, 4)
	for id in FIRST + OLD:
		var gold := run.party.map(func(h): return h.gold)
		var ok := run.play(id)
		assert_true(ok, "%s: %s" % [id, run.problem])
		if not ok:
			return
		if id in OLD:
			var q: QuestDef = db.quests[id]
			for i in run.party.size():
				assert_true(QuestLog.is_done(run.party[i], id), "%s: %s handed in" % [run.party[i].display_name, id])
				assert_gte(run.party[i].gold, gold[i] + q.reward_gold, "%s: %s's gold" % [run.party[i].display_name, id])
			gut.p("%s handed in at level %d" % [id, run.leader().level])


func test_goblin_fetishes_can_be_taken_and_dropped_but_not_finished() -> void:
	var run := Act1Playthrough.new(db, 1)
	for id in FIRST:
		assert_true(run.play(id), "%s: %s" % [id, run.problem])
	var h := run.leader()
	var q: QuestDef = db.quests[&"goblin_fetishes"]
	assert_eq(QuestLog.status(h, q), QuestLog.Status.AVAILABLE, "Old Ottilie offers it")
	var shamans := 0
	for z in db.zones.values():
		for s in z.enemy_spawns:
			if s != null and s.enemy != null and s.enemy.id == &"goblin_shaman":
				shamans += 1
	assert_eq(shamans, 0, "no Goblin Shamans spawn: the quest is orphaned (see PLAYTEST_DEC13.md)")
	run.talk(h, q.giver)
	run.send(h, {"type": "accept_quest", "npc": run.npc(run.zone_of_npc(q.giver), q.giver).id, "quest": q.id})
	assert_true(QuestLog.is_active(h, q.id), "it can be accepted")
	run.send(h, {"type": "abandon_quest", "quest": q.id})
	assert_false(QuestLog.is_active(h, q.id), "and abandoned")
