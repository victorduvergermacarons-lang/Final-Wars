class_name TreeContent
extends RefCounted
## Builds the game's AbilityDefs and ItemDefs for the ability trees from the
## imported spreadsheet data (AbilityTreeData) plus, per ability, optional
## hand-written behavior in content/tree/behaviors/<ID>.tres (an AbilityDef with
## shape, effects, ranges…). Abilities without behavior are marked unimplemented.

const BEHAVIOR_DIR := "res://content/tree/behaviors"
## Trees whose abilities cast without a stance (the sheet's stances are layout only).
## Fire since 2026-11-28 (the other branch); Earth and Air since the merge with the
## element kits (2026-11-29): their two stances are the kits' modes, on the client.
## Water keeps host stances for its water (the rope, the hoop): its kit moves take the
## stance of their mode (ElementKits.water_stances, applied by ContentDB).
const STANCELESS_TREES := ["Fire", "Earth", "Air"]


## {"abilities": {id: AbilityDef}, "items": {id: ItemDef}}.
static func build(data: AbilityTreeData, tuning: TreeTuning, behavior_dir: String = BEHAVIOR_DIR) -> Dictionary:
	var abilities := {}
	var items := {}
	for id in data.ids():
		var row: Dictionary = data.ability(id)
		var path := "%s/%s.tres" % [behavior_dir, id]
		var ability: AbilityDef
		if ResourceLoader.exists(path):
			ability = (load(path) as AbilityDef).duplicate(true)
			ability.implemented = true
		else:
			ability = AbilityDef.new()
			ability.implemented = false
		ability.id = id
		ability.display_name = row.name
		ability.description = row.effect
		ability.tree = row.tree
		ability.tier = row.tier
		ability.cooldown_seconds = float(row.cooldown)
		ability.ap_to_master = tuning.ap_for(row.tier)
		if row.has("mana_cost"):
			ability.mana_cost = float(row.mana_cost)
		ability.sheet = row
		ability.stance = int(row.get("stance", 0))
		ability.branch_key = int(row.get("branch_key", 0))
		ability.entry_cast = bool(row.get("entry_cast", false))
		if STANCELESS_TREES.has(String(row.tree)):
			# Fire casts with no stance (2026-11-28, user): the sheet's stance and branch stay
			# as layout only; Fire Punch, stance 1's entry cast, is an ordinary ability.
			ability.sheet_stance = ability.stance
			ability.stance = 0
			ability.entry_cast = false
		ability.passive = bool(row.get("passive", false))
		ability.upgrades = StringName(row.get("upgrades", ""))
		ability.mastery_levels = row.get("mastery_levels", [])
		ability.icon = Icons.load_icon(row.get("icon", ""))
		_apply_timing(ability, row.get("timing", {}))
		# Walking while casting it: the sheet's percentage, else the rules' default.
		ability.cast_move_speed = float(row.cast_move_speed_pct) / 100.0 if row.has("cast_move_speed_pct") else -1.0
		ability.manual_aim = bool(row.get("manual_aim", false))
		ability.wheel_slot = AbilityDef.WHEEL_SLOTS.find(row.get("wheel_slot", ""))
		if row.has("hitbox"):
			ability.sheet_hitbox = HitboxDef.from_data(row.hitbox)
			# Free movement: implemented abilities use their sheet hitbox (a behavior
			# file may set its own); terrain and ground zones (Tiles) stay on the grid.
			if ability.implemented and ability.hitbox == null:
				ability.hitbox = ability.sheet_hitbox
		abilities[id] = ability

		var item := ItemDef.new()
		item.id = StringName(row.item_id)
		item.display_name = row.taught_by
		item.icon = Icons.load_icon(Icons.item_path(item.id))
		item.tree = row.tree
		item.tier = row.tier
		item.is_scroll = row.item_type == "Scroll"
		item.rarity = tuning.rarity_for(row.tier)
		item.price = tuning.price_for(row.tier, item.is_scroll)
		item.description = "Teaches %s (%s, tier %d)." % [row.name, row.tree, row.tier]
		if item.is_scroll:
			item.slot = EquipSlot.Type.NONE
			item.growth = tuning.scroll_growth(row.tree, row.tier)
		else:
			item.slot = EquipSlot.Type.MAIN_HAND if row.item_type == "Sword" else EquipSlot.Type.TWO_HAND
			var blocks := tuning.weapon_blocks(row.item_type, row.tier)
			item.stats = blocks[0]
			item.growth = blocks[1]
		var teaches: Array[AbilityDef] = [ability]
		item.teaches = teaches
		items[item.id] = item
	return {"abilities": abilities, "items": items}


## The timing bar comes from the sheet's timing columns (the importer's "timing"),
## never from the behavior file: a designed bar (manual or AI-generated) of more
## than 0 s becomes the ability's TimingBarDef; anything else means no bar.
static func _apply_timing(ability: AbilityDef, timing: Dictionary) -> void:
	ability.timing_status = timing.get("status", "none")
	ability.timing_bar = null
	if ability.timing_status == "none" or float(timing.get("seconds", 0.0)) <= 0.0:
		return
	var bar := TimingBarDef.new()
	bar.seconds = float(timing.seconds)
	bar.zones = _zones(timing.get("taps", []))
	bar.crit_zones = _zones(timing.get("crits", []))
	bar.hold_zones = _zones(timing.get("holds", []))
	ability.timing_bar = bar


static func _zones(list: Array) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for z in list:
		out.append(Vector2(float(z[0]), float(z[1])))
	return out
