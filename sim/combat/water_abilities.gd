class_name WaterAbilities
extends RefCounted
## Each Water and Ice ability's host side after it goes off (the Water bench port): the
## waves, wettings, freezes, arms and zones that live on (WaterHostRules), and the data
## its look needs in the cast event (the water source, where a wave stops...). The
## immediate hits come from the ability data as for every ability.


static func on_cast(sim: WorldSim, caster: Actor, ability: AbilityDef, to: Vector2, target: Actor, e: Dictionary) -> void:
	var src := WaterHostRules.water_source(sim, caster)
	e["src"] = src.kind
	if src.has("tile"):
		e["src_tile"] = src.tile
