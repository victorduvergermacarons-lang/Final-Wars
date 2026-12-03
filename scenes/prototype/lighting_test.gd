extends Node
## The lighting and height test map (prototype/lighting-height): starts a solo game
## with a Fire hero and takes it straight to `lighting_test`. Open this scene in the
## Godot editor and press F6. In a running debug game, the console's
## `goto lighting_test` does the same.

var game: Game


func _ready() -> void:
	game = Game.new()
	game.name = "Game"
	game.settings_path = "user://lighting_test.cfg"
	add_child(game)
	var hero_data := CharacterData.new_character("Lumen", ContentDB.heroes[&"adventurer"], ContentDB.elements[&"fire"])
	game.start_solo(hero_data)
	var world: World = game.session.world
	var hero: Hero = world.heroes()[0]
	for id in [&"F01", &"F03", &"F07", &"F12", &"F10", &"F18"]: # Fire Punch, Dart, Fireball, Stream, Flame Wheel, Combustion Blast
		if ContentDB.abilities.has(id):
			TreeRules.master(hero, ContentDB.abilities[id])
	world.zone_of(hero.id).request_zone_move(hero.id, &"lighting_test")
