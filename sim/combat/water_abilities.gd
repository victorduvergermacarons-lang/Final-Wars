class_name WaterAbilities
extends RefCounted
## Each Water and Ice ability's host side after it goes off (the Water bench port): the
## waves, wettings, freezes, arms and zones that live on (WaterHostRules), and the data its
## look needs in the cast event (the water source, where a wave stops...).
##
## Abilities whose hits come later than the cast (a wave reaching each unit) keep their
## effects in a hit copy (hit_of(id): the same effects, tree, tier and sheet scaling), and
## the cast itself only pays and starts them (AbilityDef.gameplay_by_rules).

## Every Water and Ice ability with a bench look.
const ALL_LOOKS := [&"W01", &"W02", &"W04", &"W06", &"W09", &"W11", &"W13", &"W17", &"W19", &"W20", &"W23", &"W25",
		&"W26", &"W27", &"W28", &"W29", &"W30", &"W31", &"W32", &"W33"]

## Abilities whose look the port draws so far: their old sprite and code-drawn effects
## (FX-16-25/29, FX-13-8/9/20, the RAIN and WET tile modes...) are retired.
const PORTED := [&"W06"]

## Abilities whose gameplay the water rules run.
const BY_RULES := [&"W06"]

static var _hits := {} ## id -> AbilityDef (the hit copy)


## At load (ContentDB): the hit copies, and the casts emptied.
static func prepare(abilities: Dictionary) -> void:
	for id in PORTED:
		var a: AbilityDef = abilities.get(id)
		if a != null:
			for k in ["fx_cast", "fx_land", "fx_projectile", "fx_hands", "fx_tiles", "fx_held", "fx_carried"]:
				a.set(k, &"")
	for id in BY_RULES:
		var ab: AbilityDef = abilities.get(id)
		if ab == null:
			continue
		if not _hits.has(id) or ab.effects.size() > 0:
			var hit: AbilityDef = ab.duplicate(false)
			hit.id = StringName(String(id) + "_hit")
			hit.effects = ab.effects.duplicate()
			_hits[id] = hit
		ab.effects = []
		ab.gameplay_by_rules = true


static func hit_of(id: StringName) -> AbilityDef:
	return _hits.get(id)


static func on_cast(sim: WorldSim, caster: Actor, ability: AbilityDef, to: Vector2, target: Actor, e: Dictionary) -> void:
	var src := WaterHostRules.water_source(sim, caster)
	e["src"] = src.kind
	if src.has("tile"):
		e["src_tile"] = src.tile
	match ability.id:
		&"W06":
			_pulse(sim, caster, to, e)


static func _dir(caster: Actor, to: Vector2) -> Vector2:
	var d := to - caster.move.pos
	return d.normalized() if d.length() > 0.001 else caster.facing_vector()


## Water Pulse: the wave rises a little ahead (start), waits for the feed water to reach it
## and rise (feedT + rise frames), then rolls at `speed` to `len` tiles, `w` wide.
static func _pulse(sim: WorldSim, caster: Actor, to: Vector2, e: Dictionary) -> void:
	var m := float(e.get("mastery", 0.0))
	var dir := _dir(caster, to)
	var wv := sim.water.add_wave(sim, caster, {
		"ability": &"W06", "from": caster.move.pos, "dir": dir,
		"speed": WaterLook.v(&"W06", "speed", m) * WaterLook.FPS / WaterLook.TILE_PX,
		"len": WaterLook.hit(&"W06", "len", m), "w": WaterLook.hit(&"W06", "w", m),
		"start": WaterHostRules.px(WaterLook.v(&"W06", "start", m)),
		"delay": WaterHostRules.frames(roundf(WaterLook.v(&"W06", "feedT", m)) + roundf(WaterLook.v(&"W06", "rise", m))),
		"back": WaterHostRules.px(WaterLook.v(&"W06", "back", m) + 12.0),
		"bow": WaterHostRules.px(WaterLook.v(&"W06", "bow", m)),
		"hit": hit_of(&"W06"),
	})
	e["stop"] = wv.stop
	e["blocked"] = wv.blocked
