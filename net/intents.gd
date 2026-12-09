class_name Intents
extends RefCounted
## Validates the shape of intents coming from players (possibly remote and
## untrusted) before they reach WorldSim. Rules are checked by WorldSim itself.


## Returns a clean intent, or {} if `raw` is malformed.
static func sanitize(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var kind = raw.get("type")
	if typeof(kind) != TYPE_STRING and typeof(kind) != TYPE_STRING_NAME:
		return {}
	var out := {"type": String(kind)}
	if raw.has("seq"):
		if typeof(raw.seq) != TYPE_INT:
			return {}
		out.seq = raw.seq
	match out.type:
		"step":
			if typeof(raw.get("to")) != TYPE_VECTOR2I:
				return {}
			out.to = raw.to
		"face":
			if typeof(raw.get("dir")) != TYPE_VECTOR2I:
				return {}
			out.dir = raw.dir
		"move":
			# Held direction on screen (8 ways) and the mouse's grid-space angle.
			if typeof(raw.get("dir")) != TYPE_VECTOR2I:
				return {}
			out.dir = Vector2i(clampi(raw.dir.x, -1, 1), clampi(raw.dir.y, -1, 1))
			var face = raw.get("face", 0.0)
			if (typeof(face) != TYPE_FLOAT and typeof(face) != TYPE_INT) or not is_finite(float(face)):
				return {}
			out.face = wrapf(float(face), -PI, PI)
			# A controller's left stick: any screen direction, length 0..1 (replaces dir).
			var stick = raw.get("stick")
			if stick != null:
				if typeof(stick) != TYPE_VECTOR2 or not stick.is_finite():
					return {}
				out.stick = stick.limit_length(1.0)
		"cast":
			var ability = raw.get("ability")
			if typeof(ability) != TYPE_STRING and typeof(ability) != TYPE_STRING_NAME:
				return {}
			if typeof(raw.get("target", -1)) != TYPE_INT:
				return {}
			out.ability = StringName(ability)
			out.target = raw.get("target", -1)
			if raw.has("aim"):
				var aim = raw.aim
				if typeof(aim) == TYPE_VECTOR2I:
					aim = Vector2(aim)
				if typeof(aim) != TYPE_VECTOR2 or not aim.is_finite() or absf(aim.x) > 10000.0 or absf(aim.y) > 10000.0:
					return {}
				out.aim = aim
			# How long its button was held (charged abilities: a taller pillar).
			var charge = raw.get("charge")
			if charge != null:
				if (typeof(charge) != TYPE_FLOAT and typeof(charge) != TYPE_INT) or not is_finite(float(charge)):
					return {}
				out.charge = clampf(float(charge), 0.0, 30.0)
			# A held ability let go early: its area as a share of full size.
			var size = raw.get("size")
			if size != null:
				if (typeof(size) != TYPE_FLOAT and typeof(size) != TYPE_INT) or not is_finite(float(size)):
					return {}
				out.size = clampf(float(size), 0.05, 1.0)
			# A held channel the client steers with channel_aim (Breath of Fire at enemies).
			if raw.get("steered", false) == true:
				out.steered = true
		"stance":
			# Enter (or switch to) stance `stance` of `tree`; 0 leaves. Optional target
			# and aim for the stance's entry cast (Fire Punch, Seismic Stomp, Octopus Form).
			var tree = raw.get("tree", "")
			var n = raw.get("stance", 0)
			if (typeof(tree) != TYPE_STRING and typeof(tree) != TYPE_STRING_NAME) or typeof(n) != TYPE_INT:
				return {}
			if typeof(raw.get("target", -1)) != TYPE_INT:
				return {}
			out.tree = String(tree)
			out.stance = clampi(n, 0, 5)
			out.target = raw.get("target", -1)
			if raw.has("aim"):
				var aim = raw.aim
				if typeof(aim) == TYPE_VECTOR2I:
					aim = Vector2(aim)
				if typeof(aim) != TYPE_VECTOR2 or not aim.is_finite() or absf(aim.x) > 10000.0 or absf(aim.y) > 10000.0:
					return {}
				out.aim = aim
			# The ability whose press took the stance (PT-19: "Building whip…").
			var fid = raw.get("for", "")
			if (typeof(fid) == TYPE_STRING or typeof(fid) == TYPE_STRING_NAME) and String(fid) != "" \
					and String(fid).length() <= 16:
				out["for"] = StringName(fid)
		"passive":
			# The element passive to keep on (2026-11-30): an ability id, "" for none.
			var pid = raw.get("ability", "")
			if (typeof(pid) != TYPE_STRING and typeof(pid) != TYPE_STRING_NAME) or String(pid).length() > 16:
				return {}
			out.ability = StringName(pid)
		"hold":
			# A hold or charge button pressed (`on`) or let go (earth bench, 2026-12-05).
			var hid = raw.get("ability", "")
			if (typeof(hid) != TYPE_STRING and typeof(hid) != TYPE_STRING_NAME) or String(hid).length() > 16:
				return {}
			out.ability = StringName(hid)
			out.on = bool(raw.get("on", false))
		"pose":
			# The stance button switched the element kit's mode (its name): the host plays
			# its pose for everyone (2026-11-29).
			var mode = raw.get("mode", "")
			if typeof(mode) != TYPE_STRING or mode.length() > 24:
				return {}
			out.mode = mode
		"release", "cancel_bar", "cancel_cast", "fill_water", "water_return", "opening_ready", "opening_start":
			pass
		"talk":
			if not _ints(raw, out, ["npc"]):
				return {}
		"pick_up":
			if not _ints(raw, out, ["drop"]):
				return {}
		"trade_request", "duel_request":
			if not _ints(raw, out, ["target"]):
				return {}
		"request_answer":
			if not _ints(raw, out, ["request"]) or typeof(raw.get("accept")) != TYPE_BOOL:
				return {}
			out.accept = raw.accept
		"trade_add":
			if not _ints(raw, out, ["index"], ["count"]):
				return {}
		"trade_remove":
			if not _ints(raw, out, ["slot"]):
				return {}
		"trade_gold":
			if not _ints(raw, out, ["amount"]):
				return {}
		"trade_offer", "trade_accept", "trade_cancel", "duel_forfeit":
			pass
		"roll":
			if not _ints(raw, out, ["roll"]):
				return {}
			var choice = raw.get("choice")
			if typeof(choice) != TYPE_STRING or not LootRolls.CHOICES.has(choice):
				return {}
			out.choice = choice
		"use_item":
			if not _ints(raw, out, ["bag_index"]):
				return {}
		"buy":
			var item = raw.get("item")
			if typeof(item) != TYPE_STRING and typeof(item) != TYPE_STRING_NAME:
				return {}
			if not _ints(raw, out, ["npc", "count"]):
				return {}
			out.item = StringName(item)
		"sell":
			if not _ints(raw, out, ["npc", "bag_index", "count"]):
				return {}
		"equip":
			if not _ints(raw, out, ["bag_index"], ["slot"]):
				return {}
		"unequip":
			if not _ints(raw, out, ["slot"]):
				return {}
		"move_item":
			if not _ints(raw, out, ["from", "to"]):
				return {}
		"split_item":
			if not _ints(raw, out, ["index", "count"]):
				return {}
		"destroy_item":
			if not _ints(raw, out, ["index"]):
				return {}
		"learn":
			if not _ints(raw, out, [], ["bag_index", "slot"]) or (out.has("bag_index") == out.has("slot")):
				return {}
		"stop_learning":
			pass
		"debug":
			var line = raw.get("line")
			if typeof(line) != TYPE_STRING or line.length() > 200:
				return {}
			out.line = line
			var aim = raw.get("aim")
			if aim is Vector2 and aim.is_finite():
				out.aim = aim
		"game_speed":
			var value = raw.get("value")
			if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
				return {}
			out.value = clampf(float(value), CombatRules.GAME_SPEED_MIN, CombatRules.GAME_SPEED_MAX)
		"dungeon_testing", "timing_bars":
			var on = raw.get("on")
			if typeof(on) != TYPE_BOOL:
				return {}
			out.on = on
		"air_drag":
			# Steering one's Tornado (air physics): drag toward `point`; `restart` sets a new
			# point to drag from.
			var dp = raw.get("point")
			if typeof(dp) == TYPE_VECTOR2I:
				dp = Vector2(dp)
			if typeof(dp) != TYPE_VECTOR2 or not dp.is_finite() or absf(dp.x) > 10000.0 or absf(dp.y) > 10000.0:
				return {}
			out.point = dp
			out.restart = bool(raw.get("restart", false))
		"channel_aim":
			var caim = raw.get("aim")
			if typeof(caim) == TYPE_VECTOR2I:
				caim = Vector2(caim)
			if typeof(caim) != TYPE_VECTOR2 or not caim.is_finite() or absf(caim.x) > 10000.0 or absf(caim.y) > 10000.0:
				return {}
			out.aim = caim
		"timing_press", "timing_release":
			var at = raw.get("at")
			if (typeof(at) != TYPE_FLOAT and typeof(at) != TYPE_INT) or not is_finite(float(at)):
				return {}
			out.at = clampf(float(at), 0.0, 60.0)
			if raw.has("aim"): # aimed abilities: where the cursor is at this input
				var aim = raw.aim
				if typeof(aim) == TYPE_VECTOR2I:
					aim = Vector2(aim)
				if typeof(aim) != TYPE_VECTOR2 or not aim.is_finite() or absf(aim.x) > 10000.0 or absf(aim.y) > 10000.0:
					return {}
				out.aim = aim
		"examine":
			if typeof(raw.get("tile")) != TYPE_VECTOR2I:
				return {}
			out.tile = raw.tile
		"accept_quest", "turn_in_quest", "abandon_quest", "accept_shared_quest", "finish_act":
			var quest = raw.get("quest")
			if typeof(quest) != TYPE_STRING and typeof(quest) != TYPE_STRING_NAME:
				return {}
			out.quest = StringName(quest)
			if out.type in ["accept_quest", "turn_in_quest"] and not _ints(raw, out, ["npc"], ["choice"]):
				return {}
		_:
			return {}
	return out


## Copies required (and optional, if present) integer fields; false if any is
## missing or not an int.
static func _ints(raw: Dictionary, out: Dictionary, required: Array, optional: Array = []) -> bool:
	for key in required:
		if typeof(raw.get(key)) != TYPE_INT:
			return false
		out[key] = raw[key]
	for key in optional:
		if raw.has(key):
			if typeof(raw[key]) != TYPE_INT:
				return false
			out[key] = raw[key]
	return true
