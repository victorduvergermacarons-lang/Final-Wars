class_name CharacterData
extends RefCounted
## A hero's persistent progress as plain data (saved as JSON on the player's
## computer and sent to the host when joining). Loading never trusts the data:
## unknown ids are dropped and numbers are clamped.

const VERSION := 1
const MAX_LEVEL_SANITY := 999
const MAX_GOLD := 999_999_999
## Items whose id changed (renamed in the spreadsheet): old id -> new id.
## Old item ids -> the item that replaced them, applied when a character loads.
## 2026-11-23 (stance rework): the scrolls of the four merged abilities become the
## scroll of the ability each merged into (their AP is dropped: none of them was
## ever in the game).
## A new Water Pouch's water points (CombatRules.water_pouch_capacity's default).
const WATER_POUCH_START := 200
const RENAMED_ITEMS := {"kindling_scroll": "sun_warriors_breath_scroll",
	"shimmering_heat_scroll": "dragons_breath_scroll", "fortress_scroll": "stone_armor_codex",
	"trench_scroll": "bulwark_scroll", "glider_scroll": "featherstep_scroll"}


static func capture(hero: Hero) -> Dictionary:
	var equipped := {}
	var equipment := hero.equipment()
	for slot in equipment:
		equipped[str(int(slot))] = String(equipment[slot].id)
	var ap := {}
	for id in hero.ap:
		ap[String(id)] = int(hero.ap[id])
	return {
		"version": VERSION,
		"name": hero.display_name,
		"hero": String(hero.def_id),
		"level": hero.level,
		"element": String(hero.element),
		"mode": String(hero.mode),
		"opening": hero.opening,
		"xp": hero.xp,
		"gold": mini(hero.gold + hero.escrow_gold, MAX_GOLD),
		"growth": _stats_out(hero.growth),
		"bag": _bag_with_escrow(hero),
		"equipped": equipped,
		"ap": ap,
		"mastered": hero.mastered.keys().map(func(id): return String(id)),
		"quests": hero.quest_state.duplicate(true),
		"learning": String(hero.learning_item.id) if hero.learning_item != null else "",
		"mastery_contrib": _contrib_out(hero.mastery_contrib),
		"records": hero.records.duplicate(true),
		"loot_bonus": hero.loot_bonus,
		"passive": String(hero.passive),
		"water": hero.water + hero.stance_water - mini(hero.stance_water, hero.stance_river), # the stance water from the pouch goes back to it (PT-22)
	}


## The bag as saved: with anything sitting in an open trade window put back (a
## save mid-trade must not lose it).
static func _bag_with_escrow(hero: Hero) -> Array:
	if hero.escrow.is_empty():
		return hero.bag.to_array()
	var b := hero.bag.copy()
	for e in hero.escrow:
		var item: ItemDef = ContentDB.items.get(StringName(str(e[0])))
		if item != null:
			b.add(item, int(e[1]), e[2] if e.size() > 2 and e[2] is Dictionary else {})
	return b.to_array()


static func _contrib_out(contrib: Dictionary) -> Dictionary:
	var out := {}
	for id in contrib:
		out[String(id)] = float(contrib[id])
	return out


## Builds a hero from saved data. `content` provides heroes/items/abilities by id.
static func restore(id: int, data: Dictionary, content) -> Hero:
	var def: HeroDef = content.heroes.get(StringName(str(data.get("hero", "adventurer"))))
	if def == null:
		def = content.heroes.values()[0]
	var hero := Hero.new(id, def.base_stats.copy())
	hero.def_id = def.id
	hero.display_name = clean_name(str(data.get("name", "Adventurer")))
	hero.level = clampi(_int(data.get("level"), 1), 1, MAX_LEVEL_SANITY)
	hero.loot_bonus = maxi(int(data.get("loot_bonus", 0)), 0)
	hero.passive = StringName(str(data.get("passive", "")))
	if hero.passive == &"" and data.has("element"):
		# Water starts on the Moon scheme (2026-12-06).
		hero.passive = StringName(str(ElementKits.data().elements.get(str(data.element), {}).get("default_passive", "")))
	hero.water = clampi(int(data.get("water", 0)), 0, 100000)
	var elements = content.get("elements")
	var element := StringName(str(data.get("element", "")))
	if elements is Dictionary and elements.has(element):
		hero.element = element
	hero.mode = &"multiplayer" if str(data.get("mode", "solo")) == "multiplayer" else &"solo"
	hero.opening = 1 if _int(data.get("opening"), 0) > 0 and hero.mode == &"multiplayer" else 0
	hero.xp = maxf(_float(data.get("xp"), 0.0), 0.0)
	hero.gold = clampi(_int(data.get("gold"), 0), 0, MAX_GOLD)
	hero.growth = _stats_in(data.get("growth"))
	var bag_data = data.get("bag")
	if typeof(bag_data) == TYPE_ARRAY:
		bag_data = bag_data.map(func(e): return [_renamed(e[0]), e[1]] if typeof(e) == TYPE_ARRAY and e.size() == 2 else e)
	hero.bag = Bag.from_array(bag_data if typeof(bag_data) == TYPE_ARRAY else [], content.items)
	for s in hero.bag.slots: # trade windows ran on a past session's clock: just bound now
		if s != null and s.has("bind"):
			s.bind = {"bound": true}
	# Milestone 3 retired the old abilities and their gear: drop them.
	var retired := false
	for i in hero.bag.size():
		var held := hero.bag.item_at(i)
		if held != null and held.retired:
			hero.bag.remove_at(i, hero.bag.count_at(i))
			retired = true
	var equipped = data.get("equipped")
	if typeof(equipped) == TYPE_DICTIONARY:
		for key in equipped:
			var slot := _int(key, -1)
			var item: ItemDef = content.items.get(StringName(_renamed(equipped[key])))
			if item != null and item.retired:
				retired = true
				continue
			if slot >= 0 and slot < EquipSlot.COUNT and item != null:
				hero.wear(item, slot)
	# Water heroes from before the Water Pouch (2026-11-26) get one, full.
	if hero.element == &"water" and not data.has("water") and not hero.has_water_pouch() \
			and content.items.has(Hero.WATER_POUCH):
		hero.bag.add(content.items[Hero.WATER_POUCH])
		hero.water = WATER_POUCH_START
	var ap = data.get("ap")
	if typeof(ap) == TYPE_DICTIONARY:
		for key in ap:
			var ability: AbilityDef = content.abilities.get(StringName(str(key)))
			if ability != null and ability.is_tree_ability():
				hero.ap[ability.id] = clampi(_int(ap[key], 0), 0, maxi(ability.ap_to_master, 0))
	var mastered = data.get("mastered")
	if typeof(mastered) == TYPE_ARRAY:
		for key in mastered:
			var ability: AbilityDef = content.abilities.get(StringName(str(key)))
			if ability != null and ability.is_tree_ability():
				hero.mastered[ability.id] = ability
	var quests = content.get("quests")
	hero.quest_state = QuestLog.normalize(data.get("quests"), quests if quests is Dictionary else {})
	var contrib = data.get("mastery_contrib")
	if typeof(contrib) == TYPE_DICTIONARY:
		for key in contrib:
			var ability: AbilityDef = content.abilities.get(StringName(str(key)))
			if ability != null and ability.is_tree_ability():
				var cap := float(ability.sheet.get("mastery_cap", 0.0))
				hero.mastery_contrib[ability.id] = clampf(_float(contrib[key], 0.0), 0.0, cap + float(ability.sheet.get("mastery_on_learn", 0.0)))
	hero.records = records_in(data.get("records"))
	# The learning slot: a scroll (held there, not in the bag) or a worn weapon.
	var learning: ItemDef = content.items.get(StringName(_renamed(data.get("learning", ""))))
	if learning != null and learning.tree_ability() != null:
		if learning.is_scroll or hero.equipment().values().has(learning):
			hero.learning_item = learning
	# A character from before Milestone 3 has no ability-tree items: hand out the
	# new starting kit.
	if retired and not _has_tree_item(hero):
		for item in def.starting_items:
			if item.tree != "" and hero.bag.room_for(item) > 0:
				hero.bag.add(item)
		for item in def.starting_equipment:
			if item.tree != "" and hero.bag.index_of(item) >= 0 and hero.equipped_in(hero.resolve_slot(item)) == null:
				hero.bag.remove_item(item)
				hero.wear(item)
		if hero.learning_item == null:
			hero.give_starting_learning(def)
	hero.refresh_stats()
	hero.hp = hero.stats.hp
	hero.mana = hero.stats.mana
	return hero


## A hero's records from saved data, clamped (see Hero.records).
static func records_in(raw) -> Dictionary:
	var out := {"kills": 0, "damage": 0.0, "healing": 0.0, "deaths": 0, "quests": 0, "acts": []}
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	for key in ["kills", "deaths", "quests"]:
		out[key] = clampi(_int(raw.get(key), 0), 0, 1_000_000_000)
	for key in ["damage", "healing"]:
		out[key] = clampf(_float(raw.get(key), 0.0), 0.0, 1.0e15)
	var acts = raw.get("acts")
	if typeof(acts) == TYPE_ARRAY:
		for a in acts:
			var n := _int(a, 0)
			if n > 0 and n < 100 and not out.acts.has(n):
				out.acts.append(n)
	return out


static func _has_tree_item(hero: Hero) -> bool:
	if hero.learning_item != null:
		return true
	for item in hero.equipment().values():
		if item != null and item.tree != "":
			return true
	for i in hero.bag.size():
		if hero.bag.item_at(i) != null and hero.bag.item_at(i).tree != "":
			return true
	return false


## A fresh level-1 character. With an `element` (the element screen), its kit
## replaces the default scrolls (see apply_element); without one, the default kit.
static func new_character(char_name: String, hero_def: HeroDef, element: StartingElementDef = null,
		content = null, mode: StringName = &"solo", rules: CombatRules = null) -> Dictionary:
	var hero := Hero.from_def(0, hero_def)
	hero.display_name = clean_name(char_name)
	if element != null:
		apply_element(hero, element, content if content != null else ContentDB)
	if mode == &"multiplayer":
		start_multiplayer(hero, rules if rules != null else (content if content != null else ContentDB).rules)
	return capture(hero)


## Level a Multiplayer character starts at (Act I runs from 10 to 20).
const MP_START_LEVEL := 10


## A Multiplayer character (2026-12-09): level 10 with the stats of a hero who
## levelled from 1 to 10 wearing its starting kit (worn items and the scroll in the
## learning slot, at today's growth rate), and nothing else: no items, no AP, and
## the Mastery of a fresh character (Mastery growth is left out).
static func start_multiplayer(hero: Hero, rules: CombatRules) -> void:
	hero.mode = &"multiplayer"
	hero.opening = 1 # the backstory, the journey, then the Millbrook fight
	var growing := hero.equipped_items()
	if hero.learning_item != null and hero.learning_item.is_scroll:
		growing.append(hero.learning_item)
	for i in MP_START_LEVEL - hero.level:
		var gain := ItemGrowth.gain_for_level(growing, hero.growth, rules)
		for tree in Mastery.TREES:
			gain.set_stat(Mastery.stat_for(tree), 0.0)
		hero.growth.add(gain)
	hero.level = MP_START_LEVEL
	hero.xp = 0.0
	hero.refresh_stats()
	hero.hp = hero.stats.hp
	hero.mana = hero.stats.mana


## Gives a new hero its element's start: the default scrolls (HeroDef's starting
## kit) go; its first ability is mastered with that scroll kept in the bag; the next
## scroll goes in the learning slot; its shirt and pants are worn. Everything else
## (the Rusty Shortsword) stays.
static func apply_element(hero: Hero, element: StartingElementDef, content) -> void:
	hero.learning_item = null
	for i in range(hero.bag.size() - 1, -1, -1):
		var held := hero.bag.item_at(i)
		if held != null and held.is_scroll:
			hero.bag.remove_at(i, hero.bag.count_at(i))
	hero.element = element.id
	if element.tree != "" and element.starting_mastery > 0.0:
		Mastery.add_permanent(hero, element.tree, element.starting_mastery)
	var ability: AbilityDef = content.abilities.get(element.mastered_ability_id)
	hero.bag.add(content.items[element.mastered_scroll_id])
	if ability != null:
		TreeRules.master(hero, ability)
	hero.bag.add(content.items[element.learning_scroll_id])
	TreeRules.learn_from_bag(hero, hero.bag.index_of(content.items[element.learning_scroll_id]))
	for id in element.clothes_ids:
		hero.wear(content.items[id])
	for id in element.bag_ids:
		hero.bag.add(content.items[id])
		if id == Hero.WATER_POUCH:
			hero.water = WATER_POUCH_START
	hero.refresh_stats()
	hero.hp = hero.stats.hp
	hero.mana = hero.stats.mana


## Names are 1–16 printable characters, trimmed.
static func clean_name(raw: String) -> String:
	var out := ""
	for c in raw.strip_edges():
		if c.unicode_at(0) >= 32:
			out += c
	out = out.left(16)
	return out if not out.is_empty() else "Adventurer"


static func _stats_out(block: StatBlock) -> Dictionary:
	var d := {}
	for id in Stat.all():
		var v := block.get_stat(id)
		if not is_zero_approx(v):
			d[String(Stat.property_of(id))] = v
	return d


static func _stats_in(raw) -> StatBlock:
	var block := StatBlock.new()
	if typeof(raw) != TYPE_DICTIONARY:
		return block
	for id in Stat.all():
		var v := _float(raw.get(String(Stat.property_of(id))), 0.0)
		block.set_stat(id, clampf(v, -1_000_000.0, 1_000_000.0))
	return block


static func _int(v, fallback: int) -> int:
	match typeof(v):
		TYPE_INT:
			return v
		TYPE_FLOAT:
			return int(v) if is_finite(v) else fallback
		TYPE_STRING:
			return int(v) if v.is_valid_int() else fallback
	return fallback


static func _float(v, fallback: float) -> float:
	if typeof(v) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(v)):
		return float(v)
	return fallback


static func _renamed(id) -> String:
	var s := str(id)
	return RENAMED_ITEMS.get(s, s)
