class_name AbilityTreeImporter
extends RefCounted
## Turns the ability design spreadsheet (read by XlsxReader) into the plain data
## file the game loads (content/tree/ability_tree.json), with validation.
## Numbers come from the sheet; behavior is implemented per ability elsewhere
## (content/tree/behaviors/), so re-importing never overwrites it.

const ABILITIES := "Abilities"
const TIERS := "Tiers"
const TREES := "Trees"
const RULES := "Rules & Legend"

## Abilities columns the game needs (all other columns are kept under "extra").
const REQUIRED_COLUMNS := ["ID", "Tree", "Branch", "Tier", "Mastery Required", "Ability", "Role",
	"Prerequisites", "Item Type", "Taught By", "Scales With", "Effect", "Targeting",
	"Targeting Details", "Cooldown (s)", "Mastery on Learn", "Mastery per Use", "Mastery Cap",
	"Mastery Contribution", "Notes"]
## Timing bar columns (optional; see the sheet's "Timing Rules" tab). Absent or
## empty: no timing design.
const TIMING_COLUMNS := ["Timing Status", "Timing Bar (s)", "Timing Zones", "Timing Notes"]
## Timing Status values -> the short form in the data file.
const TIMING_STATUS := {"Manual": "manual", "Generated (AI, not yet confirmed)": "generated",
	"Not implemented": "none", "": "none"}
## Timing Zones kinds -> the data file's zone lists.
const ZONE_KINDS := {"tap": "taps", "crit": "crits", "hold": "holds"}
## Hitbox columns (free movement; see the "Hitbox Rules" note on the Timing Rules
## tab). Absent or empty Hitbox Shape: no hitbox (the old tile shapes).
const HITBOX_COLUMNS := ["Hitbox Shape", "Hitbox Range", "Hitbox Angle", "Hitbox Width", "Hitbox Radius",
	"Projectile Speed", "Projectile Size", "Pierce"]
## Which values each shape needs.
const HITBOX_NEEDS := {"None": [], "Targeted": ["Hitbox Range"], "Cone": ["Hitbox Range", "Hitbox Angle"],
	"Line": ["Hitbox Range", "Hitbox Width"], "Circle": ["Hitbox Range", "Hitbox Radius"],
	"Projectile": ["Hitbox Range", "Projectile Speed", "Projectile Size"], "Lob": ["Hitbox Range", "Hitbox Radius"],
	"Self Circle": ["Hitbox Radius"], "Dash": ["Hitbox Range", "Hitbox Width"], "Leap": ["Hitbox Range"],
	"Blink": ["Hitbox Range"], "Tiles": ["Hitbox Range"]}
const HITBOX_KEYS := {"Hitbox Range": "range", "Hitbox Angle": "angle", "Hitbox Width": "width",
	"Hitbox Radius": "radius", "Projectile Speed": "speed", "Projectile Size": "size"}
## Stance rework columns (2026-11-23; see the sheet's "Stance Rework" tab), at the end
## of the Abilities tab. Key: "S → B" (stance S, branch B), "N (casts on entering
## stance N)" (an entry cast), "Passive", "Passive upgrade", or empty (weapons).
const STANCE_COLUMN := "Stance"
const KEY_COLUMN := "Key (stance → branch)"
const STEP_COLUMN := "Unlock Step"
## Key of an element kit move (outside the stance grid).
const KIT_KEY := "Kit"
## Tiers tab: points each unlock step inside a tier adds to its Mastery Required.
const STEP_POINTS_COLUMN := "Points per unlock step"
## Bending trees: 5 stances x 4 branches, one ability each.
const STANCES := 5
const BRANCHES := 4
## A bending ability needing Mastery in a second element needs this much (was 350).
const HYBRID_MASTERY := 225
## Merged into other abilities in the stance rework: refused if they come back.
const REMOVED_IDS := {"F13": "Heat Wave (merged into Breath of Fire)",
	"E10": "Fortress Stance (merged into Earth Armor)", "E12": "Trench (merged into Earth Wall)",
	"A08": "Glide (merged into Air Step)"}
## Optional numeric columns the designer may add later (decision M3-1).
const OPTIONAL_NUMBERS := {"Base": "base", "Mana Cost": "mana_cost", "Range": "range",
	"Duration": "duration", "Cast Move Speed (%)": "cast_move_speed_pct"}
## Icon column (optional, 2026-11-22): the ability's icon, a path in the project
## (assets/icons/abilities/<ID>.png). Empty: no icon (the game shows its name).
const ICON_COLUMN := "Icon"
const ICON_FOLDER := "assets/icons/"
const TARGETING := ["Targeted", "Skillshot", "Ground", "Self"]
const ELEMENTS := ["Fire", "Earth", "Water", "Air"]
## Scales With names -> stat keys used by the game.
const STAT_NAMES := {"Magic Atk": "mag_atk", "Phys Atk": "phys_atk", "Phys Def": "phys_def",
	"Magic Def": "mag_def", "Crit Rate": "crit_rate", "Crit Damage": "crit_dmg", "Speed": "speed",
	"Accuracy": "accuracy", "Evasion": "evasion", "HP": "hp", "Mana": "mana"}


## {"data": Dictionary (empty if there were errors), "errors": [...], "warnings": [...]}.
static func convert(book: Dictionary, source: String = "design/Ability_Tree.xlsx") -> Dictionary:
	var errors: PackedStringArray = []
	var warnings: PackedStringArray = []
	var sheets: Dictionary = book.get("sheets", {})
	for name in [ABILITIES, TIERS, TREES]:
		if not sheets.has(name):
			errors.append("Missing tab \"%s\"" % name)
	if not errors.is_empty():
		return {"data": {}, "errors": errors, "warnings": warnings}

	var tiers := _read_tiers(sheets[TIERS], errors)
	var step_points := _read_step_points(sheets[TIERS])
	var trees := _read_trees(sheets[TREES], errors)
	var tree_names := {}
	for t in trees:
		tree_names[t.name] = t

	var table: Array = sheets[ABILITIES]
	if table.is_empty():
		errors.append("Abilities tab is empty")
		return {"data": {}, "errors": errors, "warnings": warnings}
	var header: Array = table[0].map(func(h): return String(h).strip_edges())
	var col := {}
	for i in header.size():
		if header[i] != "":
			col[header[i]] = i
	for name in REQUIRED_COLUMNS:
		if not col.has(name):
			errors.append("Abilities tab: missing column \"%s\"" % name)
	if not errors.is_empty():
		return {"data": {}, "errors": errors, "warnings": warnings}

	var abilities: Array = []
	var by_id := {}
	var by_name := {}
	var by_item := {}
	var item_ids := {}
	for r in range(1, table.size()):
		var row: Array = table[r]
		var cell := func(name: String) -> String:
			var i: int = col[name]
			return String(row[i]).strip_edges() if i < row.size() else ""
		var id: String = cell.call("ID")
		if id == "":
			if row.any(func(c): return String(c).strip_edges() != ""):
				errors.append("Abilities row %d: has data but no ID" % (r + 1))
			continue
		var where := "%s (row %d)" % [id, r + 1]
		var a := {"id": id, "row": r + 1}
		a.name = cell.call("Ability")
		a.tree = cell.call("Tree")
		a.branch = cell.call("Branch")
		a.role = cell.call("Role")
		a.item_type = cell.call("Item Type")
		a.taught_by = cell.call("Taught By")
		a.effect = cell.call("Effect")
		a.targeting = cell.call("Targeting")
		a.targeting_details = cell.call("Targeting Details")
		a.mastery_required_text = cell.call("Mastery Required")
		a.prerequisites_text = cell.call("Prerequisites")
		a.scales_with_text = cell.call("Scales With")
		a.mastery_contribution = cell.call("Mastery Contribution")
		a.notes = cell.call("Notes")

		if by_id.has(id):
			errors.append("Duplicate ID %s (rows %d and %d)" % [id, by_id[id].row, r + 1])
			continue
		if REMOVED_IDS.has(id):
			errors.append("%s: removed in the stance rework, %s; delete its row" % [where, REMOVED_IDS[id]])
			continue
		if a.name == "":
			errors.append("%s: no ability name" % where)
		elif by_name.has(a.name):
			errors.append("%s: duplicate ability name \"%s\" (also %s)" % [where, a.name, by_name[a.name].id])
		if not tree_names.has(a.tree):
			errors.append("%s: unknown tree \"%s\" (not on the Trees tab)" % [where, a.tree])
		elif tree_names[a.tree].item_type != a.item_type:
			errors.append("%s: item type \"%s\" but the %s tree is taught by %s" % [where, a.item_type, a.tree, tree_names[a.tree].item_type])
		var tier_text: String = cell.call("Tier")
		a.tier = _int(tier_text)
		if a.tier < 1 or a.tier > 5:
			errors.append("%s: tier \"%s\" is outside 1–5" % [where, tier_text])
		else:
			# Each ability unlocks at its own Mastery Required ("<Tree> Mastery N");
			# an empty cell falls back to its tier's threshold on the Tiers tab.
			# (Until 2026-11-15 the Tiers tab always decided; the Water tree now
			# unlocks one ability per step.)
			a.mastery_required = _mastery_required(a, tiers.get(a.tier, 0), where, errors)
			_stance_fields(a, cell, col, tiers, step_points, where, errors)
		if a.taught_by == "":
			errors.append("%s: no item in Taught By" % where)
		elif by_item.has(a.taught_by):
			errors.append("%s: item \"%s\" already teaches %s (each item teaches one ability)" % [where, a.taught_by, by_item[a.taught_by].id])
		else:
			a.item_id = slug(a.taught_by)
			if item_ids.has(a.item_id):
				errors.append("%s: item \"%s\" gets the same id as \"%s\"; rename one" % [where, a.taught_by, item_ids[a.item_id]])
			item_ids[a.item_id] = a.taught_by
			by_item[a.taught_by] = a
		if not TARGETING.has(a.targeting):
			errors.append("%s: targeting \"%s\" isn't one of %s" % [where, a.targeting, ", ".join(TARGETING)])
		a.cooldown = _number(cell.call("Cooldown (s)"), where, "Cooldown (s)", errors)
		a.mastery_on_learn = _number(cell.call("Mastery on Learn"), where, "Mastery on Learn", errors)
		a.mastery_per_use = _number(cell.call("Mastery per Use"), where, "Mastery per Use", errors)
		a.mastery_cap = _number(cell.call("Mastery Cap"), where, "Mastery Cap", errors)
		a.scales_with = _scales_with(a.scales_with_text, tree_names, where, errors)
		var timing := _timing(cell, col, where, errors, warnings)
		if not timing.is_empty():
			a.timing = timing
		var hitbox := _hitbox(cell, col, where, errors)
		if not hitbox.is_empty():
			a.hitbox = hitbox
		var icon := _icon(cell.call(ICON_COLUMN) if col.has(ICON_COLUMN) else "", where, errors, warnings)
		if icon != "":
			a.icon = icon
		var extra := {}
		for h in col:
			if not REQUIRED_COLUMNS.has(h) and not TIMING_COLUMNS.has(h) and not HITBOX_COLUMNS.has(h) \
					and h != ICON_COLUMN:
				var v: String = cell.call(h)
				if h == "Manual Aim":
					if v not in ["", "Yes", "No"]:
						errors.append("%s: Manual Aim \"%s\" isn't Yes or No" % [where, v])
					elif v == "Yes":
						a.manual_aim = true
				elif h == "Wheel Slot":
					if v not in ["", "X", "Y", "A", "B"]:
						errors.append("%s: Wheel Slot \"%s\" isn't X, Y, A or B" % [where, v])
					elif v != "":
						a.wheel_slot = v
				elif OPTIONAL_NUMBERS.has(h):
					if v != "":
						a[OPTIONAL_NUMBERS[h]] = _number(v, where, h, errors)
				elif v != "":
					extra[h] = v
		if not extra.is_empty():
			a.extra = extra
		if a.has("cast_move_speed_pct") and (a.cast_move_speed_pct < 0.0 or a.cast_move_speed_pct > 100.0):
			errors.append("%s: Cast Move Speed (%%) \"%s\" isn't between 0 and 100" % [where, a.cast_move_speed_pct])
		abilities.append(a)
		by_id[id] = a
		if a.name != "":
			by_name[a.name] = a

	# Prerequisites need every name, so they're resolved in a second pass.
	for a in abilities:
		a.prerequisites = _prerequisites(a, by_name, tree_names, errors)
	_check_cycles(abilities, by_id, errors)
	_check_stances(abilities, by_id, tree_names, errors, warnings)
	_check_unlock_order(abilities, by_id, warnings)
	for t in trees:
		var n := abilities.filter(func(a): return a.tree == t.name).size()
		if t.has("abilities") and t.abilities != n:
			warnings.append("Trees tab says %s has %d abilities; the Abilities tab has %d" % [t.name, t.abilities, n])

	if not errors.is_empty():
		return {"data": {}, "errors": errors, "warnings": warnings}
	var items: Array = []
	for a in abilities:
		items.append({"id": a.item_id, "name": a.taught_by, "type": a.item_type, "tree": a.tree,
				"tier": a.tier, "ability": a.id})
		a.erase("row")
	var tier_list: Array = []
	for t in tiers:
		tier_list.append({"tier": t, "mastery": tiers[t]})
	var data := {"source": source, "tiers": tier_list, "trees": trees, "abilities": abilities,
			"items": items, "rules": _rules(sheets.get(RULES, []))}
	return {"data": data, "errors": errors, "warnings": warnings}


## The Icon cell: a .png path under assets/icons/ (an error otherwise); a file that
## doesn't exist is a warning (the game shows the placeholder icon).
static func _icon(v: String, where: String, errors: PackedStringArray, warnings: PackedStringArray) -> String:
	v = v.strip_edges().trim_prefix("res://")
	if v == "":
		return ""
	if not v.begins_with(ICON_FOLDER) or not v.ends_with(".png"):
		errors.append("%s: Icon \"%s\" isn't a .png under %s" % [where, v, ICON_FOLDER])
		return ""
	if not FileAccess.file_exists("res://" + v):
		warnings.append("%s: Icon file %s doesn't exist" % [where, v])
	return v


## Item / id slug: "Scroll of the Fireball" -> "scroll_of_the_fireball".
static func slug(name: String) -> String:
	var out := ""
	for ch in name.to_lower():
		var c := ch.unicode_at(0)
		if ch == "'" or ch == "’":
			continue
		if (c >= 97 and c <= 122) or (c >= 48 and c <= 57):
			out += ch
		elif not out.ends_with("_") and out != "":
			out += "_"
	return out.trim_suffix("_")


## Tiers tab, "Points per unlock step" by tier (empty if the column isn't there).
static func _read_step_points(table: Array) -> Dictionary:
	var out := {}
	if table.is_empty():
		return out
	var header: Array = table[0].map(func(h): return String(h).strip_edges())
	var c := header.find(STEP_POINTS_COLUMN)
	if c < 0:
		return out
	for r in range(1, table.size()):
		var row: Array = table[r]
		if row.size() > c and String(row[0]).strip_edges().is_valid_int() and String(row[c]).strip_edges().is_valid_float():
			out[String(row[0]).to_int()] = int(String(row[c]).to_float())
	return out


static func _read_tiers(table: Array, errors: PackedStringArray) -> Dictionary:
	var out := {}
	for r in range(1, table.size()):
		var row: Array = table[r]
		if row.size() < 2 or not String(row[0]).strip_edges().is_valid_int():
			continue
		out[String(row[0]).to_int()] = int(String(row[1]).to_float())
	for t in range(1, 6):
		if not out.has(t):
			errors.append("Tiers tab: no Mastery Required for tier %d" % t)
	return out


static func _read_trees(table: Array, errors: PackedStringArray) -> Array:
	var out := []
	if table.is_empty():
		errors.append("Trees tab is empty")
		return out
	var header: Array = table[0].map(func(h): return String(h).strip_edges())
	for r in range(1, table.size()):
		var row: Array = table[r]
		var get_cell := func(h: String) -> String:
			var i := header.find(h)
			return String(row[i]).strip_edges() if i >= 0 and i < row.size() else ""
		var name: String = get_cell.call("Tree")
		if name == "" or name == "Total":
			continue
		var t := {"name": name, "item_type": get_cell.call("Item Type"),
				"mastery_stat": get_cell.call("Mastery Stat"), "focus": get_cell.call("Focus"),
				"branches": Array(get_cell.call("Branches").split(",", false)).map(func(b): return b.strip_edges())}
		var n: String = get_cell.call("Abilities")
		if n.is_valid_float():
			t.abilities = int(n.to_float())
		out.append(t)
	if out.is_empty():
		errors.append("Trees tab lists no trees")
	return out


## "Water Mastery, 0.45 Magic Atk, 0.55 Phys Def": a stat may start with its
## coefficient ("coef"; without one, CombatRules.sheet_stat_coefficient).
static func _scales_with(text: String, trees: Dictionary, where: String, errors: PackedStringArray) -> Array:
	var out := []
	for part in text.split(",", false):
		var p := part.strip_edges()
		var coef := -1.0
		var words := p.split(" ", false, 1)
		if words.size() == 2 and words[0].is_valid_float():
			coef = float(words[0])
			p = words[1].strip_edges()
			if coef <= 0.0:
				errors.append("%s: Scales With coefficient must be above 0 (\"%s\")" % [where, part.strip_edges()])
		if p.ends_with(" Mastery") and trees.has(p.trim_suffix(" Mastery")):
			out.append({"mastery": p.trim_suffix(" Mastery")})
		elif STAT_NAMES.has(p):
			out.append({"stat": STAT_NAMES[p], "coef": coef} if coef > 0.0 else {"stat": STAT_NAMES[p]})
		else:
			errors.append("%s: Scales With has unknown stat \"%s\"" % [where, p])
	return out


static func _prerequisites(a: Dictionary, by_name: Dictionary, trees: Dictionary, errors: PackedStringArray) -> Dictionary:
	var out := {"abilities": [], "mastery": []}
	var text: String = a.prerequisites_text
	if text == "" or text == "—" or text == "-":
		return out
	var re := RegEx.create_from_string("^(.+?) Mastery (\\d+)$")
	for part in text.split(";", false):
		var p := part.strip_edges()
		if p == "":
			continue
		var m := re.search(p)
		if m != null and (trees.has(m.get_string(1)) or m.get_string(1) == "any element"):
			var tree := m.get_string(1)
			out.mastery.append({"tree": "any_element" if tree == "any element" else tree,
					"amount": m.get_string(2).to_int()})
		elif by_name.has(p):
			var pre: Dictionary = by_name[p]
			if pre.id == a.id:
				errors.append("%s: lists itself as a prerequisite" % a.id)
			out.abilities.append(pre.id)
		else:
			var hint := ""
			for n in by_name:
				if n.to_lower() == p.to_lower():
					hint = " (did you mean \"%s\"?)" % n
			errors.append("%s (%s): unknown prerequisite \"%s\"%s" % [a.id, a.name, p, hint])
	return out


## The Mastery an ability needs, from its Mastery Required text ("Water Mastery 220");
## `tier_default` when the cell is empty. A passive's text lists the Mastery at
## which it gets stronger ("Water Mastery 200 / 400 / 600"): it unlocks at the first,
## and all of them go in `mastery_levels`.
static func _mastery_required(a: Dictionary, tier_default: int, where: String, errors: PackedStringArray) -> int:
	var text: String = a.mastery_required_text
	if text == "":
		return tier_default
	var m := RegEx.create_from_string("^(.+?) Mastery (\\d+(?:\\s*/\\s*\\d+)*)$").search(text)
	if m == null:
		errors.append("%s: Mastery Required \"%s\" isn't \"%s Mastery <number>\"" % [where, text, a.tree])
		return tier_default
	if m.get_string(1) != a.tree:
		errors.append("%s: Mastery Required names %s Mastery, but the ability is in the %s tree" % [where, m.get_string(1), a.tree])
	var levels: Array = Array(m.get_string(2).split("/", false)).map(func(v): return String(v).strip_edges().to_int())
	if levels.size() > 1:
		a.mastery_levels = levels
		for i in range(1, levels.size()):
			if levels[i] <= levels[i - 1]:
				errors.append("%s: Mastery Required levels \"%s\" must go up" % [where, m.get_string(2)])
	return levels[0]


## The stance columns: Stance, Key and Unlock Step (stance rework, 2026-11-23).
## - Key "S → B": stance S (= the tier), branch B (1-4). "N (casts on entering stance
##   N)": the entry cast of stance N. "Passive" / "Passive upgrade": always on once
##   learned (an upgrade changes the ability it requires first; see _check_stances).
##   "Kit": a move of an element kit (content/kits/element_kits.json: the two stances
##   per element and their ultimates, 2026-11-28), outside the 5 x 4 grid.
## - Unlock Step: Mastery Required must be the tier's base (Tiers tab) plus the step
##   times the tier's Points per unlock step. Passives list their own levels instead.
static func _stance_fields(a: Dictionary, cell: Callable, col: Dictionary, tiers: Dictionary,
		step_points: Dictionary, where: String, errors: PackedStringArray) -> void:
	if not col.has(KEY_COLUMN):
		return
	var key: String = cell.call(KEY_COLUMN)
	var bending := ELEMENTS.has(a.tree)
	var arrow := RegEx.create_from_string("^(\\d+)\\s*(?:→|->)\\s*(\\d+)$").search(key)
	var entry := RegEx.create_from_string("^(\\d+) \\(casts on entering stance (\\d+)\\)$").search(key)
	if key == "":
		if bending:
			errors.append("%s: a bending ability needs a Key (\"stance → branch\", an entry cast or Passive)" % where)
	elif key == KIT_KEY:
		a.kit = true
	elif key == "Passive" or key == "Passive upgrade":
		a.passive = true
		if key == "Passive upgrade":
			a.upgrade = true
	elif arrow != null:
		a.stance = arrow.get_string(1).to_int()
		a.branch_key = arrow.get_string(2).to_int()
		if a.branch_key < 1 or a.branch_key > BRANCHES:
			errors.append("%s: Key \"%s\": branch %d isn't 1-%d" % [where, key, a.branch_key, BRANCHES])
	elif entry != null and entry.get_string(1) == entry.get_string(2):
		a.stance = entry.get_string(1).to_int()
		a.entry_cast = true
	else:
		errors.append("%s: Key \"%s\" isn't \"S → B\", \"N (casts on entering stance N)\", Passive or Passive upgrade" % [where, key])
	if a.has("stance"):
		if a.stance < 1 or a.stance > STANCES:
			errors.append("%s: stance %d isn't 1-%d" % [where, a.stance, STANCES])
		elif a.stance != a.tier:
			errors.append("%s: stance %d but tier %d (the stance number is the tier)" % [where, a.stance, a.tier])
		var stance_text: String = cell.call(STANCE_COLUMN) if col.has(STANCE_COLUMN) else ""
		if stance_text != "" and _int(stance_text) != a.stance:
			errors.append("%s: Stance column says %s but the Key says %d" % [where, stance_text, a.stance])
	var step_text: String = cell.call(STEP_COLUMN) if col.has(STEP_COLUMN) else ""
	if step_text == "" or a.has("mastery_levels"):
		return
	a.unlock_step = _int(step_text)
	if not step_points.has(a.tier):
		errors.append("%s: the Tiers tab has no Points per unlock step for tier %d" % [where, a.tier])
		return
	var expected: int = int(tiers.get(a.tier, 0)) + a.unlock_step * int(step_points[a.tier])
	if a.mastery_required != expected:
		errors.append("%s: Mastery Required %d isn't tier %d's base %d + step %d × %d = %d" % [where,
				a.mastery_required, a.tier, tiers.get(a.tier, 0), a.unlock_step, step_points[a.tier], expected])


## Checks across rows once prerequisites are known (stance rework):
## - each bending tree fills its 5 stances × 4 branches exactly once, and has at most
##   one entry cast per stance;
## - passives: cooldown 0, no timing bar (a hitbox other than None is a warning: what
##   it reaches is the passive's own business);
## - a passive upgrade upgrades its first ability prerequisite (`upgrades`);
## - Mastery prerequisites in another element are HYBRID_MASTERY (a warning otherwise).
static func _check_stances(abilities: Array, by_id: Dictionary, trees: Dictionary, errors: PackedStringArray,
		warnings: PackedStringArray) -> void:
	var grid := {} # "tree:stance:branch" -> id
	var entries := {} # "tree:stance" -> id
	var any_keys := false
	for a in abilities:
		if a.has("stance") or a.get("passive", false):
			any_keys = true
		if a.has("branch_key"):
			var k := "%s:%d:%d" % [a.tree, a.stance, a.branch_key]
			if grid.has(k):
				errors.append("%s and %s both sit in %s stance %d → %d" % [grid[k], a.id, a.tree, a.stance, a.branch_key])
			grid[k] = a.id
		if a.get("entry_cast", false):
			var k := "%s:%d" % [a.tree, a.stance]
			if entries.has(k):
				errors.append("%s and %s are both the entry cast of %s stance %d" % [entries[k], a.id, a.tree, a.stance])
			entries[k] = a.id
		if a.get("passive", false):
			if float(a.get("cooldown", 0.0)) != 0.0:
				errors.append("%s (%s): a passive has no cooldown (Cooldown %s)" % [a.id, a.name, a.cooldown])
			if a.get("timing", {}).get("seconds", 0.0) > 0.0:
				errors.append("%s (%s): a passive has no timing bar" % [a.id, a.name])
			if a.has("hitbox") and a.hitbox.get("shape", "None") != "None":
				warnings.append("%s (%s): a passive with a hitbox (%s)" % [a.id, a.name, a.hitbox.shape])
		if a.get("upgrade", false):
			var pres: Array = a.get("prerequisites", {}).get("abilities", [])
			if pres.is_empty():
				errors.append("%s (%s): a passive upgrade needs the ability it upgrades as its first prerequisite" % [a.id, a.name])
			else:
				a.upgrades = pres[0]
		if ELEMENTS.has(a.tree):
			for need in a.get("prerequisites", {}).get("mastery", []):
				if need.tree != a.tree and ELEMENTS.has(need.tree) and int(need.amount) != HYBRID_MASTERY:
					warnings.append("%s (%s) needs %s Mastery %d; hybrid requirements are %d" % [a.id, a.name,
							need.tree, need.amount, HYBRID_MASTERY])
	if not any_keys:
		return # a sheet from before the stance rework
	for t in ELEMENTS:
		if not trees.has(t):
			continue
		for st in range(1, STANCES + 1):
			for b in range(1, BRANCHES + 1):
				if not grid.has("%s:%d:%d" % [t, st, b]):
					errors.append("%s stance %d → %d has no ability" % [t, st, b])


## A prerequisite that unlocks at more Mastery than the ability (same tree) makes the
## ability's own requirement meaningless: warn so the sheet can be fixed.
static func _check_unlock_order(abilities: Array, by_id: Dictionary, warnings: PackedStringArray) -> void:
	for a in abilities:
		if not a.has("mastery_required"):
			continue
		for pre_id in a.get("prerequisites", {}).get("abilities", []):
			var pre: Dictionary = by_id.get(pre_id, {})
			if pre.get("tree", "") == a.tree and int(pre.get("mastery_required", 0)) > int(a.mastery_required):
				warnings.append("%s (%s) needs %s (%s), which unlocks later (%s Mastery %d > %d)" % [a.id, a.name,
						pre.id, pre.name, a.tree, pre.mastery_required, a.mastery_required])


static func _check_cycles(abilities: Array, by_id: Dictionary, errors: PackedStringArray) -> void:
	var state := {} # id -> 1 visiting, 2 done
	var visit := func(id: String, self_ref: Callable) -> bool:
		if state.get(id, 0) == 2:
			return false
		if state.get(id, 0) == 1:
			return true
		state[id] = 1
		for pre in by_id[id].get("prerequisites", {}).get("abilities", []):
			if self_ref.call(pre, self_ref):
				return true
		state[id] = 2
		return false
	for a in abilities:
		if state.get(a.id, 0) == 0 and visit.call(a.id, visit):
			errors.append("Prerequisites loop back on themselves around %s (%s)" % [a.id, a.name])
			return


## The timing design of one row: {"status": "manual"|"generated"|"none",
## "seconds": bar length (0 = no bar), "taps"/"crits"/"holds": [[start, length]…],
## "notes"}; {} when the row has none. Zones are written "Tap 0.35–0.65; Crit
## 0.45–0.55" or "Hold 0.75–2.75" (seconds from the bar's start; dot or comma
## decimals; "-" or "–").
static func _timing(cell: Callable, col: Dictionary, where: String, errors: PackedStringArray,
		warnings: PackedStringArray) -> Dictionary:
	var read := func(name: String) -> String: return cell.call(name) if col.has(name) else ""
	var status_text: String = read.call("Timing Status")
	var bar_text: String = read.call("Timing Bar (s)")
	var zones_text: String = read.call("Timing Zones")
	var notes: String = read.call("Timing Notes")
	if status_text == "" and bar_text == "" and zones_text == "" and notes == "":
		return {}
	if not TIMING_STATUS.has(status_text):
		errors.append("%s: Timing Status \"%s\" isn't one of %s" % [where, status_text,
				", ".join(TIMING_STATUS.keys().filter(func(k): return k != ""))])
		return {}
	var t := {"status": TIMING_STATUS[status_text], "seconds": 0.0, "taps": [], "crits": [], "holds": [],
			"notes": notes}
	var bar := bar_text.replace(",", ".")
	if bar != "" and bar.to_lower() != "none" and bar != "—" and bar != "-":
		t.seconds = _number(bar, where, "Timing Bar (s)", errors)
	var re := RegEx.create_from_string("^(tap|crit|hold)\\s+([0-9]+(?:[.,][0-9]+)?)\\s*[-–—]\\s*([0-9]+(?:[.,][0-9]+)?)\\s*s?$")
	for part in zones_text.replace("\n", ";").split(";", false):
		var text := part.strip_edges()
		if text == "" or text == "—" or text == "-":
			continue
		var m := re.search(text.to_lower())
		if m == null:
			errors.append("%s: Timing Zones \"%s\" isn't like \"Tap 0.35–0.65\", \"Crit 0.45–0.55\" or \"Hold 0.75–2.75\"" % [where, text])
			continue
		var from := m.get_string(2).replace(",", ".").to_float()
		var to := m.get_string(3).replace(",", ".").to_float()
		if to <= from:
			errors.append("%s: Timing Zones \"%s\" ends before it starts" % [where, text])
			continue
		if to > t.seconds + 0.0001:
			errors.append("%s: Timing Zones \"%s\" goes past the %s s bar" % [where, text, t.seconds])
		t[ZONE_KINDS[m.get_string(1)]].append([from, snappedf(to - from, 0.0001)])
	var any_zone: bool = not (t.taps.is_empty() and t.crits.is_empty() and t.holds.is_empty())
	if t.status == "none":
		if t.seconds > 0.0 or any_zone:
			errors.append("%s: Timing Status is \"Not implemented\" but it has a bar or zones" % where)
		return t
	if t.seconds > 0.0 and not any_zone:
		errors.append("%s: a %s s timing bar with no zones" % [where, t.seconds])
	if t.seconds <= 0.0 and any_zone:
		errors.append("%s: Timing Zones but no Timing Bar (s)" % where)
	for h in t.holds:
		var gap: float = t.seconds - (h[0] + h[1])
		if gap < TimingBarDef.HOLD_END_GAP - 0.0001 or gap > TimingBarDef.HOLD_END_GAP_MAX + 0.0001:
			errors.append("%s: a hold zone must end %s–%s s before the bar (this one: %s s)" % [where,
					TimingBarDef.HOLD_END_GAP, TimingBarDef.HOLD_END_GAP_MAX, snappedf(gap, 0.001)])
	for c in t.crits:
		if not t.taps.any(func(z): return c[0] >= z[0] - 0.0001 and c[0] + c[1] <= z[0] + z[1] + 0.0001):
			warnings.append("%s: a Crit zone outside every Tap zone" % where)
	# Several inputs are played in order, one press each: their zones can't overlap.
	var inputs: Array = (t.taps + t.holds).duplicate()
	inputs.sort_custom(func(x, y): return x[0] < y[0])
	for i in range(1, inputs.size()):
		if inputs[i][0] < inputs[i - 1][0] + inputs[i - 1][1] - 0.0001:
			errors.append("%s: input zones overlap (%s–%s and %s–%s); each input needs its own time" % [where,
					inputs[i - 1][0], inputs[i - 1][0] + inputs[i - 1][1], inputs[i][0], inputs[i][0] + inputs[i][1]])
	return t


## {"shape", "range", "angle", ... "pierce"} from the Hitbox columns; {} when the
## row has no Hitbox Shape. Checks the shape's name, the values it needs, and that
## no value is negative.
static func _hitbox(cell: Callable, col: Dictionary, where: String, errors: PackedStringArray) -> Dictionary:
	var read := func(name: String) -> String: return cell.call(name) if col.has(name) else ""
	var shape: String = read.call("Hitbox Shape")
	if shape == "":
		for name in HITBOX_COLUMNS:
			if read.call(name) != "":
				errors.append("%s: %s but no Hitbox Shape" % [where, name])
				break
		return {}
	if not HITBOX_NEEDS.has(shape):
		errors.append("%s: Hitbox Shape \"%s\" isn't one of %s" % [where, shape, ", ".join(HITBOX_NEEDS.keys())])
		return {}
	var h := {"shape": shape}
	for name in HITBOX_KEYS:
		var v: String = read.call(name)
		if v == "":
			if HITBOX_NEEDS[shape].has(name):
				errors.append("%s: Hitbox Shape %s needs %s" % [where, shape, name])
			continue
		var n := _number(v, where, name, errors)
		if n < 0.0:
			errors.append("%s: %s is negative" % [where, name])
		h[HITBOX_KEYS[name]] = n
	var pierce: String = read.call("Pierce")
	if pierce not in ["", "Yes", "No"]:
		errors.append("%s: Pierce \"%s\" isn't Yes or No" % [where, pierce])
	h.pierce = pierce == "Yes"
	return h


static func _rules(table: Array) -> Array:
	var out := []
	for row in table:
		var cells: Array = row.map(func(c): return String(c).strip_edges())
		if cells.any(func(c): return c != ""):
			out.append(cells)
	return out


static func _number(text: String, where: String, column: String, errors: PackedStringArray) -> float:
	if text.is_valid_float():
		return text.to_float()
	errors.append("%s: %s \"%s\" isn't a number" % [where, column, text])
	return 0.0


static func _int(text: String) -> int:
	return int(text.to_float()) if text.is_valid_float() and text.to_float() == floorf(text.to_float()) else -1
