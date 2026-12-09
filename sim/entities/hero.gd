class_name Hero
extends Actor
## A player hero: level, XP, gear, permanent item growth, AP and mastered abilities.
## Call refresh_stats() after anything that changes base, growth or gear.

## Which HeroDef this hero was made from (for saves).
var def_id: StringName = &"adventurer"
var level: int = 1
## The bending stance held (stance rework, 2026-11-23): its tree ("Fire", "Earth",
## "Water", "Air"; "" = none) and number (1-5), and when it was entered (host clock,
## for the stance-entry animation). Kept by the host, sent in every snapshot.
var stance_tree: String = ""
var stance: int = 0
var stance_at: float = -1.0e9
## The element picked when the character was made (&"earth", &"water", &"fire",
## &"air"; ContentDB.elements), or empty for characters made before the element
## screen. Saved, and sent to every player in the snapshot.
var element: StringName = &""
## How the character was made (2026-12-09): &"solo" starts at level 1 as before;
## &"multiplayer" starts at level 10 for Act I with the party (CharacterData.MP_START_LEVEL).
## Saved with the character.
var mode: StringName = &"solo"
## The opening (Multiplayer characters, before their first fight): 1 = watching
## the backstory and the journey, 2 = ready (waiting for the host), 0 = done.
var opening := 0
var gold: int = 0
## Per-quest progress, saved with the character (filled in by the quest system).
var quest_state := {}
## What this hero has done, for the end-of-act screen (saved with the character):
## kills, damage (dealt to enemies), healing, deaths, quests (handed in), and
## acts (the acts finished, e.g. [1]).
var records := {"kills": 0, "damage": 0.0, "healing": 0.0, "deaths": 0, "quests": 0, "acts": []}
## Client copy of loot waiting for this hero (filled from the host's snapshot).
## Bad-luck bonus added to boss rolls (LootRolls): +10 per Need roll lost, +15 per
## chosen Pass, 0 after winning one. Saved with the character.
var loot_bonus := 0
## The element passive on (2026-11-30: Fire's Scorch or Overheat), applied by every hit
## of the element's abilities (WorldSim "Passives"); &"" for none. Saved.
var passive: StringName = &""
## Element points (Air's wind charges), 0..CombatRules.element_points_max; not saved.
var element_points := 0
## Was hovering (Jet Propulsion, Air Scooter) last tick: when it ends over water or a
## hole the hero is set on the nearest ground (WorldSim._tick_periodic_buffs).
var was_hovering := false
## Water points in the Water Pouch (it counts while a pouch is in the bag; saved).
var water := 0
## Water in the stance (the Water stance 1 rope, the stance 2 hoop; WaterBending).
var stance_water := 0
## How much of the stance water (and of what is out) was drawn from a river (PT-22): it
## goes back to the river, never into the pouch. Host only, not saved or sent.
var stance_river := 0
## Air movement (air physics: Air Step, Weightless, Air Scooter, Sky Dancer): {"kind" (glide,
## scooter, sky), "P" (its settings at the caster's Air Mastery), "at", "until" (host time)};
## {} when none. Public: every player's prediction and look use it.
var air_move := {}
## Stance water an ability was cast with (its power), by ability id; set when paid.
var cast_water := {}
## Water sent out whole by an ability (AbilityDef.water_whole_rope) and not home yet:
## {"ability": id, "points", "at"} (Water Whip: until the second press or 1.5 s).
## Stance 1 doesn't refill meanwhile.
var water_out := {}
## Water Shield's water, out on the shield ({"ability", "points", "at", "paid",
## "target", "buff", "left"}); it comes home with what's left when the shield runs
## out, none if it breaks. Kept apart from `water_out`: the rope refills meanwhile.
var shield_out := {}
## Host: when the hero last cast, entered a stance or fought (the stance drops after
## 10 s out of combat without an ability).
var stance_busy_at := 0.0
## Host: the stance water refill's progress (one point every 17 frames).
var water_refill_t := 0.0
## Host: filling the pouch at water with E: {"at", "from"} (empty when not filling).
var pouch_fill := {}


## Whether the hero has a water rope or hoop to draw: while in a Water stance, even
## with no water in it right now (all of it in a heal's mist, a whip or a shield), so
## what is still out keeps being drawn and comes home to it (2026-11-28).
var rope: bool:
	get: return WaterBending.in_water_stance(self)
## Host: whether a water tile is near (updated each tick).
var near_water := false

const WATER_POUCH := &"water_pouch"


func has_water_pouch() -> bool:
	for i in bag.size():
		var it := bag.item_at(i)
		if it != null and it.id == WATER_POUCH:
			return true
	return false
## Items and gold this hero has put into a trade window (held by the host until the
## trade ends): [[item id, count, bind], ...]. Kept so a save made mid-trade keeps
## them (CharacterData.capture puts them back in the saved bag).
var escrow: Array = []
var escrow_gold := 0
## Client mirror only: this hero's trade and requests (WorldSim.social_view).
var social := {"trade": {}, "requests": []}
## Client mirror only: this hero's own drops on the ground (GroundDrops.for_owner).
var drops: Array = []
var xp: float = 0.0
var base_stats: StatBlock = StatBlock.new()
## Permanent stats gained from item growth on level-ups.
var growth: StatBlock = StatBlock.new()
## Items carried but not equipped.
var bag := Bag.new()
var _equipped := {} # EquipSlot.Id -> ItemDef
## Ability id -> AP earned so far.
var ap := {}
## Ability id -> AbilityDef, usable forever (tree weapon arts need a weapon of
## that tree in hand).
var mastered := {}
## The single learning slot (ability trees): a scroll held in it, or an equipped
## weapon designated for learning. Only it earns AP toward its tree ability.
var learning_item: ItemDef = null
## Tree ability id -> Mastery it has given so far (toward its Mastery Cap).
var mastery_contrib := {}
## Where the hero died (picks the graveyard on release).
var death_tile := Vector2i.ZERO
## When things happened to this hero that its sprite shows, on the host's sim clock
## (WorldSim._track_hero_anims and _record; sent in snapshots so every player picks
## the same frame): "died", "down" (a stun began), "up" (got up: stun over,
## resurrected, released), "hit" (took damage), "act" (the ability that last went
## off; &"" for a potion) and "act_at"; "hold" (the ability whose button is held,
## from `hold` intents; &"" none) and "hold_at". NEVER = not yet. "alive" and "stunned" are
## the state last tick (the host's own bookkeeping).
const NEVER := -1.0e9
var anim := {"died": NEVER, "down": NEVER, "up": NEVER, "hit": NEVER, "act": &"", "act_at": NEVER,
		"alive": true, "stunned": false, "buff_end": NEVER, "buff_end_anim": "", "ending": {}, "released": &"",
		"hold": &"", "hold_at": NEVER}
## One buffered step, taken as soon as the current walk arrives, so holding a
## direction stays smooth despite network latency.
var pending_step: Variant = null # unused since free movement (kept for old callers)
## Free movement input: the grid-space direction the player holds (length 0..1),
## where the mouse points (grid-space angle; the hero faces it in combat), and an
## optional point to walk to (a `step` intent: tests, click-to-move).
var wish := Vector2.ZERO
var aim_angle := PI / 2.0
var walk_target: Variant = null
var walk_deadline := 0.0


func _init(p_id: int = 0, p_base: StatBlock = null) -> void:
	move.free = true
	super(p_id, Team.HEROES)
	if p_base != null:
		base_stats = p_base
	refresh_stats()
	hp = stats.hp
	mana = stats.mana


static func from_def(p_id: int, def: HeroDef) -> Hero:
	var h := Hero.new(p_id, def.base_stats.copy())
	h.def_id = def.id
	h.display_name = def.display_name
	var to_bag := def.starting_items.duplicate()
	for item in def.starting_equipment:
		h.wear(item)
		to_bag.erase(item)
	for item in to_bag:
		h.bag.add(item)
	h.give_starting_learning(def)
	h.hp = h.stats.hp
	h.mana = h.stats.mana
	return h


## Puts the def's starting scroll from the bag into the learning slot.
## Turning a hero (casting toward a target, a face intent) also moves where it
## aims, so combat facing (which follows aim_angle) keeps the turn.
func face(dir: Vector2i) -> bool:
	if not super(dir):
		return false
	aim_angle = facing_angle
	return true


func face_angle(angle: float) -> void:
	super(angle)


func give_starting_learning(def: HeroDef) -> void:
	if def.starting_learning == null:
		return
	var index := bag.index_of(def.starting_learning)
	if index >= 0:
		TreeRules.learn_from_bag(self, index)


## Which position `item` would go in: `requested` if allowed, otherwise the first
## free allowed position, otherwise the first allowed one. -1 if it can't be equipped.
func resolve_slot(item: ItemDef, requested: int = -1) -> int:
	if item == null:
		return -1
	var allowed := EquipSlot.slots_for(item.slot)
	if allowed.is_empty():
		return -1
	if requested >= 0:
		return requested if allowed.has(requested) else -1
	for s in allowed:
		if not _equipped.has(s):
			return s
	return allowed[0]


## Items that equipping `item` (into `requested`) would take off: whatever is in
## that position, plus the other hand when two-handed weapons are involved.
func displaced_by(item: ItemDef, requested: int = -1) -> Array[ItemDef]:
	var out: Array[ItemDef] = []
	var s := resolve_slot(item, requested)
	if s < 0:
		return out
	if _equipped.has(s) and _equipped[s] != item:
		out.append(_equipped[s])
	if item.is_two_handed() and _equipped.has(EquipSlot.Id.OFF_HAND):
		out.append(_equipped[EquipSlot.Id.OFF_HAND])
	if s == EquipSlot.Id.OFF_HAND and _equipped.has(EquipSlot.Id.MAIN_HAND) \
			and _equipped[EquipSlot.Id.MAIN_HAND].is_two_handed():
		out.append(_equipped[EquipSlot.Id.MAIN_HAND])
	return out


## Puts `item` on directly (no bag involved); whatever it displaces is simply
## removed. For starting gear, tests and tools. Returns false if it can't go there.
func wear(item: ItemDef, requested: int = -1) -> bool:
	var s := resolve_slot(item, requested)
	if s < 0:
		return false
	for d in displaced_by(item, s):
		_equipped.erase(_equipped.find_key(d))
	_equipped[s] = item
	refresh_stats()
	return true


## Equips the item in bag slot `index`; displaced items go into the bag.
## Returns "" or a reason: empty, cannot_equip, bag_full.
func equip_from_bag(index: int, requested: int = -1) -> String:
	var item := bag.item_at(index)
	if item == null:
		return "empty"
	var s := resolve_slot(item, requested)
	if s < 0:
		return "cannot_equip"
	var displaced := displaced_by(item, s)
	# The equipped item frees its bag slot; every displaced item needs one.
	if displaced.size() > bag.free_slots() + 1:
		return "bag_full"
	bag.remove_at(index, 1)
	wear(item, s)
	for d in displaced:
		bag.add(d, 1, {"bound": true}) # it was worn: bound (Binding)
	return ""


## Moves the item in position `slot` into the bag. Returns "" or empty/bag_full.
func unequip_to_bag(slot: int) -> String:
	var item: ItemDef = _equipped.get(slot)
	if item == null:
		return "empty"
	if bag.free_slots() == 0:
		return "bag_full"
	unequip(slot)
	bag.add(item, 1, {"bound": true}) # everything worn is bound (Binding)
	return ""


## Replaces all equipment as-is (no ownership check, no stat refresh). For
## client mirrors that receive their stats from the host.
func set_equipped_raw(by_slot: Dictionary) -> void:
	_equipped = by_slot.duplicate()


## Takes off whatever is in `slot` (the item is not kept anywhere).
func unequip(slot: EquipSlot.Id) -> void:
	_equipped.erase(slot)
	refresh_stats()


func equipped_in(slot: EquipSlot.Id) -> ItemDef:
	return _equipped.get(slot)


## Equipped items in slot order.
func equipped_items() -> Array[ItemDef]:
	var out: Array[ItemDef] = []
	for slot in EquipSlot.COUNT:
		if _equipped.has(slot):
			out.append(_equipped[slot])
	return out


## Position -> item for everything equipped.
func equipment() -> Dictionary:
	return _equipped.duplicate()


## Abilities taught by equipped items, each once, in slot order. Tree abilities
## count only when they're unlocked (TreeRules.can_learn).
func taught_abilities() -> Array[AbilityDef]:
	var out: Array[AbilityDef] = []
	var seen := {}
	var sources := equipped_items()
	if learning_item != null and learning_item.is_scroll:
		sources.append(learning_item)
	for item in sources:
		for ability in item.teaches:
			if ability == null or seen.has(ability.id):
				continue
			if ability.is_tree_ability() and TreeRules.can_learn(self, ability) != "":
				continue
			seen[ability.id] = true
			out.append(ability)
	return out


## Everything the hero can use right now: abilities of worn items (and the scroll
## in the learning slot) plus mastered ones. Mastered weapon arts need a weapon of
## their tree in hand.
func available_abilities() -> Array[AbilityDef]:
	var out := taught_abilities()
	var seen := {}
	for a in out:
		seen[a.id] = true
	var ids := mastered.keys()
	ids.sort()
	for id in ids:
		var a: AbilityDef = mastered[id]
		if seen.has(id) or (a.needs_weapon() and not wields(a.tree)):
			continue
		out.append(a)
	return out


## Whether a weapon of `tree` (Sword, Bow, Hammer) is equipped.
func wields(tree: String) -> bool:
	for item in equipped_items():
		if item.tree == tree and not item.is_scroll:
			return true
	return false


## Seconds a hero keeps facing a targeted ability's target after it goes off (its
## cast animation), before turning back to the mouse.
const FACE_HOLD_SECONDS := 0.5


## Whether it keeps the facing a cast turned it to instead of facing the mouse (in
## combat): while casting an ability that isn't aimed at the cursor (Healing Touch
## on an ally: it turned toward the ally when the cast began) and for
## FACE_HOLD_SECONDS after one goes off. Host and client prediction both ask.
func holds_cast_facing(t: float) -> bool:
	var ab = casting.get("ability")
	if ab is AbilityDef:
		return not WorldSim.is_mouse_aimed(ab)
	if t < float(anim.get("face_until", NEVER)):
		return true # a released ability that hasn't gone off (Healing Touch's 1.2 s)
	if t - float(anim.get("act_at", NEVER)) < FACE_HOLD_SECONDS:
		var done := find_ability(StringName(anim.get("act", &"")))
		return done != null and not WorldSim.is_mouse_aimed(done)
	return false


func find_ability(id: StringName) -> AbilityDef:
	for a in available_abilities():
		if a.id == id:
			return a
	return null


func die() -> void:
	death_tile = tile()
	pending_step = null
	super()


func is_mastered(id: StringName) -> bool:
	return mastered.has(id)


## Recomputes effective stats; current HP/Mana are kept but never exceed the new max.
## Also drops a learning weapon that is no longer worn.
func refresh_stats() -> void:
	if learning_item != null and not learning_item.is_scroll and not _equipped.values().has(learning_item):
		learning_item = null
	stats = StatCalc.total(base_stats, growth, equipped_items())
	hp = minf(hp, stats.hp)
	mana = minf(mana, stats.mana)


## The item earning AP: the learning slot's item, or, while the slot is empty, the
## weapon in hand (if its ability isn't mastered yet and can be learned). Null if none.
func active_learning_item() -> ItemDef:
	if learning_item != null:
		return learning_item
	for slot in [EquipSlot.Id.MAIN_HAND, EquipSlot.Id.OFF_HAND]:
		var item: ItemDef = _equipped.get(slot)
		if item == null or item.is_scroll:
			continue
		var ability := item.tree_ability()
		if ability != null and not is_mastered(ability.id) and TreeRules.can_learn(self, ability) == "":
			return item
	return null


## True when the weapon in hand is learning on its own (the learning slot is empty).
func learning_automatically() -> bool:
	return learning_item == null and active_learning_item() != null
