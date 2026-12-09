extends GutTest
## Playtest 2026-12-08 (PT-30): the Guild Fleet in Black-water Run stood still. It sets
## off only for a hero on 2-01 Down the River (talking to it starts the escort) and then
## sails its whole lane to the gate; a hero who came without the quest (the debug
## console's goto) is told which quest it waits for.

const QUEST := &"act2_01_down_the_river"

var world: WorldSim
var hero: Hero
var fleet: Npc


func before_each() -> void:
	ContentDB.rules.party_scaling = false
	world = WorldSim.new(ContentDB.zones[&"blackwater_run"], ContentDB.rules, 3)
	world.quests = ContentDB.quests
	var hd := HeroDef.new()
	hd.base_stats = StatBlock.make({Stat.Id.HP: 90000, Stat.Id.JUMP: 2})
	hero = world.add_hero(hd)
	hero.level = 20
	for n in world.npcs():
		if n.def.id == &"guild_fleet":
			fleet = n
	# The escort's dangers are tested elsewhere: clear the run.
	for e in world.enemies():
		e.die()
		e.state = Enemy.State.DEAD
		e.respawn_at = 1.0e9


func after_each() -> void:
	ContentDB.rules.party_scaling = true


func _talk() -> Array:
	hero.move.place(world.find_free_tile_near(fleet.tile() + Vector2i(0, 1)))
	world.submit(hero.id, {"type": "talk", "npc": fleet.id})
	return world.step()


func test_without_the_quest_it_stays_and_says_why() -> void:
	assert_not_null(fleet, "the fleet is moored in Black-water Run")
	var home := fleet.tile()
	var events := _talk()
	assert_false(fleet.escorting)
	var why := events.filter(func(e): return e.type == "escort_needs_quest" and e.target == hero.id)
	assert_eq(why.size(), 1, "the hero is told it waits for its escort")
	assert_eq(StringName(why[0].quest), QUEST)
	for i in 60:
		world.step()
	assert_eq(fleet.tile(), home, "it stays moored")


func test_with_the_quest_it_sails_its_lane_to_the_gate() -> void:
	QuestLog.accept(hero, ContentDB.quests[QUEST])
	var events := _talk()
	assert_true(fleet.escorting, "talking to it sets it off")
	assert_false(events.any(func(e): return e.type == "escort_needs_quest"))
	var path: Array = ContentDB.quests[QUEST].objectives[0].path
	var arrived := false
	# The hero follows a few tiles behind on its trail (never in its way).
	var trail: Array[Vector2i] = [fleet.tile()]
	for i in 6000:
		if fleet.tile() != trail.back():
			trail.append(fleet.tile())
		var at: Vector2i = trail[maxi(trail.size() - 3, 0)]
		if hero.tile() != at:
			hero.move.place(at)
		if world.step().any(func(e): return e.type == "escort_arrived"):
			arrived = true
			break
	assert_true(arrived, "it reached the end of its lane (stopped at %s)" % fleet.tile())
	assert_lt(GridModel.distance(fleet.tile(), path[-1]), 2)
	assert_eq(QuestLog.progress(hero, ContentDB.quests[QUEST], 0), 1)
