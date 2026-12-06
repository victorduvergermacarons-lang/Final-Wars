class_name ElementKits
extends RefCounted
## The Hades-style button layouts (2026-11-22): what X, Y, A and B do for each
## element and mode, and the weapon on X. Read from content/kits/element_kits.json
## (see its "about"); client-side only: the host still checks every cast.

const PATH := "res://content/kits/element_kits.json"
const BUTTONS := ["X", "Y", "A", "B"]

static var _data: Dictionary = {}
static var _SHEET_ID := RegEx.create_from_string("^[A-Z][0-9]+$")


static func data() -> Dictionary:
	if _data.is_empty():
		var f := FileAccess.open(PATH, FileAccess.READ)
		var parsed = JSON.parse_string(f.get_as_text()) if f != null else null
		_data = parsed if parsed is Dictionary else {"elements": {}, "weapons": {}}
	return _data


## The modes of `element` (["Water", "Ice"]), [] without a kit.
static func modes(element: StringName) -> Array:
	return data().elements.get(String(element), {}).get("modes", [])


## The element's flight ability (Fire: Jet Propulsion; held on L3 / Shift), or null.
static func flight(hero: Hero) -> AbilityDef:
	if hero == null:
		return null
	var id = data().elements.get(String(hero.element), {}).get("flight", "")
	return ContentDB.abilities.get(StringName(id))


## The element's passives (Fire: Scorch, Overheat): one at a time is on, applied by
## every hit of the element's abilities (WorldSim "Passives").
static func passives(element: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for id in data().elements.get(String(element), {}).get("passives", []):
		out.append(StringName(id))
	return out


## Whether the Testers get their test stance (2026-12-05, user: not in the base game;
## the Escape menu's Gameplay test tab turns it on, saved per player). The host's checks
## pass `with_test` true: the stance is the client's own.
static var test_stance_on := false


## The stances `hero` cycles through: its element's modes, plus the test stance for
## the element's Tester character (TestCharacters; 2026-11-30) while it is turned on:
## no buttons, a grid of every built ability of the element (TestAbilityGrid).
static func modes_of(hero: Hero, with_test: bool = test_stance_on) -> Array:
	if hero == null:
		return []
	var names: Array = modes(hero.element).duplicate()
	if not names.is_empty() and with_test and is_tester(hero):
		names.append(test_stance())
	return names


static func test_stance() -> String:
	return str(data().get("test_stance", "Test"))


static func is_tester(hero: Hero) -> bool:
	return hero != null and hero.display_name == TestCharacters.name_for(hero.element)


## Whether `hero`'s stance `mode` is the Tester's test stance.
static func is_test_mode(hero: Hero, mode: int) -> bool:
	var names := modes_of(hero)
	return is_tester(hero) and not names.is_empty() and names[clampi(mode, 0, names.size() - 1)] == test_stance()


## The test stance's rows: [{"label", "abilities": Array[AbilityDef]}]: each stance's
## abilities (buttons in order, then its ultimate), then every other built ability of
## the element ("Not on a stance"), each once.
static func test_rows(hero: Hero, abilities: Dictionary = {}) -> Array:
	if abilities.is_empty():
		abilities = ContentDB.abilities
	var rows: Array = []
	var seen := {}
	var kit: Dictionary = data().elements.get(String(hero.element), {})
	for mode in kit.get("modes", []):
		var row: Array[AbilityDef] = []
		for id in _mode_ids(kit.get(mode, {})):
			var a: AbilityDef = abilities.get(StringName(id))
			if a != null and not seen.has(a.id):
				seen[a.id] = true
				row.append(a)
		rows.append({"label": "%s stance" % mode, "abilities": row})
	var extra: Array[AbilityDef] = []
	for id in [kit.get("flight", "")] + kit.get("passives", []):
		var a: AbilityDef = abilities.get(StringName(id))
		if a != null and not seen.has(a.id):
			seen[a.id] = true
			extra.append(a)
	if not extra.is_empty():
		rows.append({"label": "Flight, passives", "abilities": extra})
	var rest: Array[AbilityDef] = []
	for a in tree_abilities(hero.element, abilities):
		if not seen.has(a.id):
			rest.append(a)
	if not rest.is_empty():
		rows.append({"label": "Not on a stance", "abilities": rest})
	return rows


## Every built (implemented, not passive) sheet ability of `element`'s tree, by id.
static func tree_abilities(element: StringName, abilities: Dictionary) -> Array[AbilityDef]:
	var out: Array[AbilityDef] = []
	var tree := String(element).capitalize()
	var ids := abilities.keys()
	ids.sort()
	for id in ids:
		var a: AbilityDef = abilities[id]
		# Sheet abilities only (F01, W12…), not the parts some are built from (Phoenix
		# Kick's landing, Overheat's burst).
		if a.tree == tree and a.implemented and not a.passive and _SHEET_ID.search(String(id)) != null:
			out.append(a)
	return out


## A stance's ability ids: its buttons X, Y, A, B (taps, holds, combos, alternates),
## then its ultimate.
static func _mode_ids(buttons: Dictionary) -> Array:
	var ids: Array = []
	for b in BUTTONS:
		var raw: Dictionary = buttons.get(b, {})
		var entries: Array = [raw]
		entries.append_array(raw.get("while_buff", {}).values())
		for en in entries:
			for key in ["tap", "hold", "grow", "charge", "held"]:
				if en.has(key):
					ids.append(en[key])
			ids.append_array(en.get("combo", []))
	if buttons.has("ultimate"):
		ids.append(buttons.ultimate)
	return ids


## What button `slot` (0 X, 1 Y, 2 A, 3 B) does for `hero` in `mode` (an index in
## modes): {"tap", "hold", "combo", "charge", "grow", "min", "in_front", "weapon": bool} with
## AbilityDefs (missing keys: nothing), or {} if the kit doesn't cover it (the
## wheel's own slot is used then).
static func entry(hero: Hero, slot: int, mode: int) -> Dictionary:
	if hero == null:
		return {}
	var raw: Dictionary = {}
	var weapon := false
	var buttons := _mode(hero, mode)
	if slot == 0 and not buttons.has("X"):
		var tree := weapon_tree(hero)
		raw = data().weapons.get(tree, {})
		weapon = not raw.is_empty()
	else:
		if buttons.is_empty():
			return {}
		raw = buttons.get(BUTTONS[slot], {})
	# A button can change while a buff is on (Suffocate turns Square into the drain).
	var ids := hero.buffs.ids()
	for buff_id in raw.get("while_buff", {}):
		if ids.has(StringName(buff_id)):
			raw = raw.while_buff[buff_id]
			break
	# And with the chosen passive (Water's Blood scheme swaps the Cross hold: 2026-12-06).
	var alt = raw.get("while_passive", {}).get(String(hero.passive))
	if alt is Dictionary:
		raw = raw.merged(alt, true)
	if raw.is_empty():
		# A button the stance leaves empty on purpose ({} in the kit: Gale's Cross,
		# 2026-12-01) does nothing, rather than falling back to the wheel's own slot.
		return {"none": true} if not weapon and buttons.has(BUTTONS[slot]) else {}
	var out := {"weapon": weapon, "in_front": raw.get("in_front", false), "forward": bool(raw.get("forward", false))}
	if raw.has("seconds"):
		out.seconds = float(raw.seconds) # its own hold time (Earth Leap)
	if raw.has("min"):
		out.min = float(raw.min)
	if raw.get("hold_full", false):
		out.hold_full = true # its area shown whole while held, not growing (Weightless)
	if raw.has("min_hold"):
		out.min_hold = float(raw.min_hold) # held this long before the hold goes off at all (Tornado)
	if raw.has("path"):
		out.path = raw.path # shown while held: the line it travels, {"range", "width"} (Tornado)
	if raw.get("hold_only", false):
		out.hold_only = true # held past a tap, never falls back to the tap (Air Step's dash)
	for key in ["tap_aim", "hold_aim", "held_aim"]:
		if raw.has(key):
			out[key] = str(raw[key]) # "enemy" or "self" (2026-11-30)
	for key in ["tap", "hold", "charge", "grow", "held"]:
		var a: AbilityDef = ContentDB.abilities.get(StringName(raw.get(key, "")))
		if a != null:
			out[key] = a
	var combo: Array[AbilityDef] = []
	for id in raw.get("combo", []):
		var a: AbilityDef = ContentDB.abilities.get(StringName(id))
		if a != null:
			combo.append(a)
	if not combo.is_empty():
		out.combo = combo
	return out


## The buttons of `hero`'s element in `mode` ({} without a kit).
static func _mode(hero: Hero, mode: int) -> Dictionary:
	var kit: Dictionary = data().elements.get(String(hero.element), {})
	var names := modes_of(hero)
	if names.is_empty():
		return {}
	return kit.get(names[clampi(mode, 0, names.size() - 1)], {})


## The ultimate of `hero`'s stance `mode` (held R / R1), or null.
static func ultimate(hero: Hero, mode: int) -> AbilityDef:
	if hero == null:
		return null
	var m := _mode(hero, mode)
	var id = m.get("ultimate_while_passive", {}).get(String(hero.passive), m.get("ultimate", ""))
	return ContentDB.abilities.get(StringName(id))


## How the ultimate of stance `mode` is aimed: {"in_front": n} (Seismic Blast: the
## tiles that many ahead), else {}.
static func ultimate_entry(hero: Hero, mode: int) -> Dictionary:
	var n = _mode(hero, mode).get("ultimate_in_front") if hero != null else null
	return {"in_front": n} if n != null else {}


## Seconds a button must be held for its "hold" ability.
static func hold_seconds(weapon: bool) -> float:
	var h: Dictionary = data().get("hold_seconds", {})
	return float(h.get("weapon" if weapon else "element", 2.0 if weapon else 1.0))


## A button held longer than this is a hold, not a tap: its area starts growing.
static func tap_seconds() -> float:
	return float(data().get("tap_seconds", 0.2))


## A hold's area when it starts growing, as a share of the full area.
static func hold_min_size() -> float:
	return float(data().get("hold_min_size", 0.3))


static func combo_reset_seconds() -> float:
	return float(data().get("combo_reset_seconds", 1.0))


## "Sword", "Bow" or "Hammer" for the weapon in hand, else "".
static func weapon_tree(hero: Hero) -> String:
	var w: ItemDef = hero.equipped_in(EquipSlot.Id.MAIN_HAND)
	return w.tree if w != null and w.tree in ["Sword", "Bow", "Hammer"] else ""


## Water's kit moves and the host stance each is cast from: {id: n}, n = its mode's
## index + 1 (Water 1, the rope; Ice 2, the hoop). Weapon arts aren't included.
static func water_stances() -> Dictionary:
	var out := {}
	var kit: Dictionary = data().elements.get("water", {})
	var names: Array = kit.get("modes", [])
	for i in names.size():
		var buttons: Dictionary = kit.get(names[i], {})
		var ids: Array = []
		if buttons.has("ultimate"):
			ids.append(buttons.ultimate)
		for k in buttons:
			if buttons[k] is Dictionary:
				for key in ["tap", "hold", "charge", "grow", "held"]:
					if buttons[k].has(key):
						ids.append(buttons[k][key])
				ids.append_array(buttons[k].get("combo", []))
		for id in ids:
			if not out.has(StringName(id)):
				out[StringName(id)] = i + 1
	return out


## Every ability in every kit (test characters master them, and every built one).
static func all_ability_ids(element: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	var kit: Dictionary = data().elements.get(String(element), {})
	for id in [kit.get("flight", "")] + kit.get("passives", []):
		if id != "" and not out.has(StringName(id)):
			out.append(StringName(id))
	for mode in kit.get("modes", []):
		var buttons: Dictionary = kit.get(mode, {})
		if buttons.has("ultimate") and not out.has(StringName(buttons.ultimate)):
			out.append(StringName(buttons.ultimate))
		for u in buttons.get("ultimate_while_passive", {}).values():
			if not out.has(StringName(u)):
				out.append(StringName(u))
		var entries: Array = []
		for k in buttons:
			if buttons[k] is Dictionary:
				entries.append(buttons[k])
				for alt in buttons[k].get("while_buff", {}).values():
					entries.append(alt)
				for alt in buttons[k].get("while_passive", {}).values():
					entries.append(alt)
		for b in entries:
			for id in b.get("combo", []):
				if not out.has(StringName(id)):
					out.append(StringName(id))
			for key in ["tap", "hold", "charge", "grow", "held"]:
				if b.has(key) and not out.has(StringName(b[key])):
					out.append(StringName(b[key]))
			for id in b.get("combo", []):
				if not out.has(StringName(id)):
					out.append(StringName(id))
	for w in data().weapons.values():
		for key in ["tap", "hold"]:
			if w.has(key) and not out.has(StringName(w[key])):
				out.append(StringName(w[key]))
	return out
