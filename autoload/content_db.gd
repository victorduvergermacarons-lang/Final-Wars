extends Node
## Loads all content resources once and looks them up by id. Used by the
## session/UI layers (the sim itself is handed resources directly).

const RULES_PATH := "res://content/rules/default_rules.tres"
const DIRS := {
	"abilities": "res://content/abilities",
	"items": "res://content/items",
	"enemies": "res://content/enemies",
	"heroes": "res://content/heroes",
	"zones": "res://content/zones",
	"buffs": "res://content/buffs",
	"npcs": "res://content/npcs",
	"quests": "res://content/quests",
	"elements": "res://content/elements",
	"effects": "res://content/effects",
}

var rules: CombatRules
var abilities := {} # id -> AbilityDef
var items := {} # id -> ItemDef
var enemies := {} # id -> EnemyDef
var heroes := {} # id -> HeroDef
var zones := {} # id -> ZoneDef
var buffs := {} # id -> BuffDef
var npcs := {} # id -> NpcDef
var quests := {} # id -> QuestDef
## The four elements a new character picks from (the element screen), by id.
var elements := {} # id -> StartingElementDef
## Effect animations drawn in the world (FxDef), by id.
var effects := {} # id -> FxDef
## Every line of dialogue (content/dialogue/act1.json), by id.
var dialogue: DialogueLines
## Ability trees from design/Ability_Tree.xlsx (via tools/import_ability_tree.gd).
var tree: AbilityTreeData
var tree_tuning: TreeTuning
## Isometric tilesets (res://assets/tiles/<id>/tileset.json), by id.
var tilesets := {} # id -> TilesetData
## Test maps that never ship: loaded only in debug builds, linked to no other map.
const PROTOTYPE_ZONES := "res://content/prototype/zones"
const TREE_TUNING_PATH := "res://content/tree/tuning.tres"


func _init() -> void:
	var t0 := Time.get_ticks_msec()
	reload()
	Startup.mark("content loaded (ContentDB)", t0)


func reload() -> void:
	rules = load(RULES_PATH)
	abilities = _load_dir(DIRS.abilities)
	items = _load_dir(DIRS.items)
	enemies = _load_dir(DIRS.enemies)
	heroes = _load_dir(DIRS.heroes)
	zones = _load_dir(DIRS.zones)
	# Prototype maps (the lighting test): debug builds only, reached with `goto`.
	if OS.is_debug_build():
		zones.merge(_load_dir(PROTOTYPE_ZONES))
	buffs = _load_dir(DIRS.buffs)
	npcs = _load_dir(DIRS.npcs)
	quests = _load_dir(DIRS.quests)
	elements = _load_dir(DIRS.elements)
	effects = _load_dir(DIRS.effects)
	dialogue = DialogueLines.load_file()
	tree = AbilityTreeData.load_file()
	tilesets = TilesetData.load_all()
	for z in zones.values():
		if z.enemy_pens:
			TestingGrounds.build(z, enemies.values(), npcs.get(&"reset_shrine"))
	for z in zones.values():
		if z.has_terrain() and tilesets.has(z.tileset):
			z.bake_walkability(tilesets[z.tileset])
	tree_tuning = load(TREE_TUNING_PATH) if ResourceLoader.exists(TREE_TUNING_PATH) else TreeTuning.new()
	var built := TreeContent.build(tree, tree_tuning)
	abilities.merge(built.abilities)
	items.merge(built.items)
	# Water kit moves are cast from the stance of their kit mode (Water: the rope,
	# Ice: the hoop), whatever stance the sheet gives them.
	var kit_stances := ElementKits.water_stances()
	for id in kit_stances:
		if abilities.has(id):
			abilities[id].stance = kit_stances[id]
	_link_tree_items()
	_link_ability_effects()
	_time_releases()
	_scale_mana_costs()
	# One warning per item or bending ability without an icon file (it shows the
	# placeholder; see Icons), the way missing sound files warn and play nothing.
	# Once per run (tests reload the content many times).
	if not _icons_checked:
		_icons_checked = true
		for id in Icons.missing(items, abilities):
			push_warning("No icon for %s: add it with tools/pull_icons.py (until then it shows %s)"
					% [id, "its name" if Icons.KEEP_NAME.has(StringName(id.get_slice(" ", 1))) else "the placeholder"])
	if OS.is_debug_build():
		for w in CastResolver.dodge_warnings(abilities.values(), rules):
			print("DODGE WARNING: " + w)


## Mana costs times CombatRules.mana_cost_scale, from each ability's own cost (kept
## as metadata, so a reload never scales twice).
func _scale_mana_costs() -> void:
	for a in abilities.values():
		if not a.has_meta(&"base_mana_cost"):
			a.set_meta(&"base_mana_cost", a.mana_cost)
			a.set_meta(&"base_channel_mana", a.channel_mana_per_second)
		a.mana_cost = float(a.get_meta(&"base_mana_cost")) * rules.mana_cost_scale
		a.channel_mana_per_second = float(a.get_meta(&"base_channel_mana")) * rules.mana_cost_scale


## Abilities whose hit follows their art (AbilityDef.release_delay_from): the rock
## leaves on the hero's strike frame, the whip lands on the lash's snap.
static var _icons_checked := false


func _time_releases() -> void:
	for a in abilities.values():
		a.release_delay_seconds = a.release_delay_fixed
		match a.release_delay_from:
			"anim":
				for h in heroes.values():
					if h.art != null and h.art.strike_seconds(a.id) > 0.0:
						a.release_delay_seconds = h.art.strike_seconds(a.id)
			"fx":
				var fx: FxDef = effects.get(a.fx_cast)
				if fx != null:
					a.release_delay_seconds = fx.hit_seconds()


const ABILITY_EFFECTS_PATH := "res://content/effects/ability_effects.json"
const FX_ROLES := {"cast": "fx_cast", "land": "fx_land", "projectile": "fx_projectile", "hands": "fx_hands",
	"tiles": "fx_tiles", "held": "fx_held"}


## Each ability's effects from content/effects/ability_effects.json (a role its
## behaviour file sets wins); a held effect goes on the buffs it applies.
func _link_ability_effects() -> void:
	var table = JSON.parse_string(FileAccess.get_file_as_string(ABILITY_EFFECTS_PATH)) \
			if FileAccess.file_exists(ABILITY_EFFECTS_PATH) else {}
	if not table is Dictionary:
		push_warning("Can't read %s" % ABILITY_EFFECTS_PATH)
		return
	for id in table:
		var a: AbilityDef = abilities.get(StringName(id))
		if a == null or not table[id] is Dictionary:
			continue
		for role in table[id]:
			var fx := StringName(table[id][role])
			if not FX_ROLES.has(role) or not effects.has(fx):
				push_warning("ability_effects.json: %s %s -> %s is unknown" % [id, role, fx])
				continue
			if a.get(FX_ROLES[role]) == &"":
				a.set(FX_ROLES[role], fx)
	for a in abilities.values():
		if a.fx_held == &"":
			continue
		for e in a.effects:
			if e.buff != null and e.buff.fx == &"":
				e.buff.fx = a.fx_held


## Again after the map editor reloaded some files (safe to repeat).
func link_tree_items() -> void:
	_link_tree_items()


## Content (.tres) can name ability-tree items only by id, since those are built
## at load time. Puts the real items in place; safe to repeat (replaces by id).
func _link_tree_items() -> void:
	for h in heroes.values():
		_link_list(h.starting_items, h.starting_item_ids)
		_link_list(h.starting_equipment, h.starting_equipment_ids)
		h.starting_learning = _item(h.starting_learning_id) if h.starting_learning_id != &"" else null
	for n in npcs.values():
		_link_list(n.sells, n.sells_ids)
	for q in quests.values():
		_link_list(q.reward_items, q.reward_item_ids)
		_link_list(q.reward_choices, q.reward_choice_ids)
		q.element_rewards = _link_by_element(q.element_reward_ids)
		q.element_choices = _link_by_element(q.element_choice_ids)
	for e in enemies.values():
		_time_abilities_to_art(e)
	for e in enemies.values():
		if e.loot != null:
			for entry in e.loot.entries:
				if entry.item_id != &"":
					entry.item = _item(entry.item_id)


## Attacks timed by a creature's art wind up until their hit frame (the bite
## lands when the jaws close), whatever the frame rate is set to.
func _time_abilities_to_art(e: EnemyDef) -> void:
	if e.art == null:
		return
	var timed: Array = e.abilities.duplicate()
	if e.howl_ability != null:
		timed.append(e.howl_ability)
	for a in timed:
		var w := e.art.windup_for(a.id)
		if w >= 0.0:
			a.windup_seconds = w


func _link_list(list: Array, ids: Array) -> void:
	for id in ids:
		for i in range(list.size() - 1, -1, -1):
			if list[i] == null or list[i].id == id:
				list.remove_at(i)
		var item := _item(id)
		if item != null:
			list.append(item)


## {element: [item ids]} -> {element (String): Array[ItemDef]}.
func _link_by_element(ids: Dictionary) -> Dictionary:
	var out := {}
	for e in ids:
		var list: Array[ItemDef] = []
		for id in ids[e]:
			var item := _item(StringName(id))
			if item != null:
				list.append(item)
		out[String(e)] = list
	return out


func _item(id: StringName) -> ItemDef:
	if not items.has(id):
		push_error("Content names an unknown item: %s" % id)
		return null
	return items[id]


## Every problem found in the loaded content; empty when all is valid.
func validate() -> PackedStringArray:
	var errors: PackedStringArray = []
	for a in abilities.values():
		errors.append_array(a.validate())
	for i in items.values():
		errors.append_array(i.validate())
	for z in zones.values():
		errors.append_array(z.validate())
	for t in tilesets.values():
		errors.append_array(t.validate())
	for e: StartingElementDef in elements.values():
		var mastered: AbilityDef = abilities.get(e.mastered_ability_id)
		var scroll: ItemDef = items.get(e.mastered_scroll_id)
		var learning: ItemDef = items.get(e.learning_scroll_id)
		if mastered == null or not mastered.implemented:
			errors.append("Element %s: its first ability %s isn't built" % [e.id, e.mastered_ability_id])
		if scroll == null or scroll.tree_ability() != mastered:
			errors.append("Element %s: %s doesn't teach %s" % [e.id, e.mastered_scroll_id, e.mastered_ability_id])
		if learning == null or learning.tree_ability() == null or not learning.tree_ability().implemented:
			errors.append("Element %s: its learning scroll %s teaches nothing built" % [e.id, e.learning_scroll_id])
		for c in e.clothes_ids:
			if not items.has(c):
				errors.append("Element %s: unknown starting item %s" % [e.id, c])
	for z in zones.values():
		if z.has_terrain():
			errors.append_array(z.validate_terrain(tilesets.get(z.tileset)))
	for q in quests.values():
		errors.append_array(q.validate())
		for id in [q.giver, q.turn_in_npc()]:
			if not npcs.has(id):
				errors.append("Quest %s: unknown NPC %s" % [q.id, id])
		for pre in q.prerequisites:
			if not quests.has(pre):
				errors.append("Quest %s: unknown prerequisite %s" % [q.id, pre])
		for o in q.objectives:
			if o == null:
				continue
			if o.npc != &"" and not npcs.has(o.npc):
				errors.append("Quest %s: objective names unknown NPC %s" % [q.id, o.npc])
			if o.zone != &"" and not zones.has(o.zone):
				errors.append("Quest %s: objective names unknown zone %s" % [q.id, o.zone])
			if o.kind == QuestObjective.Kind.ESCORT and npcs.has(o.npc) and npcs[o.npc].max_hp <= 0.0:
				errors.append("Quest %s: escorted %s has no max_hp" % [q.id, o.npc])
		for what in ["offer", "complete"]:
			if not dialogue.has(q.line_id(what)):
				errors.append("Quest %s: no dialogue line %s" % [q.id, q.line_id(what)])
	for n in npcs.values():
		if not dialogue.has("npc.%s.greeting" % n.id):
			errors.append("NPC %s: no dialogue line npc.%s.greeting" % [n.id, n.id])
	errors.append_array(dialogue.validate())
	return errors


## A prototype map (content/prototype/zones, debug builds only): not part of the game's
## world, so tests listing the game's zones leave it out.
static func is_prototype(zone: ZoneDef) -> bool:
	return zone != null and zone.resource_path.begins_with(PROTOTYPE_ZONES)


## The game's own zones (prototype maps left out).
func game_zone_count() -> int:
	return zones.values().filter(func(z): return not is_prototype(z)).size()


static func _load_dir(path: String) -> Dictionary:
	var out := {}
	var files := ResourceLoader.list_directory(path)
	files.sort()
	for file in files:
		# Exported builds list "x.tres.remap"; ResourceLoader resolves the original name.
		var name := file.trim_suffix(".remap")
		if not name.ends_with(".tres"):
			continue
		var res := load(path.path_join(name))
		if res != null and "id" in res:
			out[res.id] = res
	return out
