class_name PlayerInput
extends Node
## Turns the local player's keys, clicks and controller into intents. Only sends
## intents; the host decides what actually happens. The layout (2026-11-22, Hades
## style) is in InputActions; which device is in use, in InputDevice.

## Right-click on another player in the world (the HUD opens Trade / Duel).
signal player_menu_requested(hero_id: int, at: Vector2)

## Free movement: the held keys give one of 8 directions on screen (W = up the
## screen), sent with the mouse's angle as a `move` intent whenever either
## changes, and every sim tick while walking (each predicted tick then has its
## own input number to reconcile against; see ClientWorld.predict_tick).
## The facing angle is resent once the mouse has turned this far (radians).
const ANGLE_STEP := 0.05
const TAB_RANGE := 12

var session
var client: ClientState
var view: WorldView

var _held := Vector2i.ZERO
## The left stick (screen space, 0..1) while it's pushed, else zero.
var _stick := Vector2.ZERO
var _sent_stick := Vector2.ZERO
var _sent_dir := Vector2i(99, 99)
var _sent_angle := 999.0
var _sent_at := -999.0
## When a direction key was last held (render time), and how long "stop" is re-sent
## after it (movement travels unreliably over the network).
var _walked_at := -999.0
const STOP_RESEND_SECONDS := 0.5
## The stick is resent once it has moved this much (0..1).
const STICK_STEP := 0.05
## Aiming a skillshot or ground ability: {"ability", "action" (key to release, or
## &"" when started by clicking the bar: then a left click fires), "mouse" (where
## the mouse was when aiming started)}.
var _aiming := {}
## A held channel that follows the mouse (Fire Stream): {"ability", "key", "sent"}.
var _channel := {}
const CHANNEL_AIM_EVERY := 0.1


func setup(p_session, p_client: ClientState, p_view: WorldView) -> void:
	session = p_session
	client = p_client
	view = p_view
	if not Input.joy_connection_changed.is_connected(_on_joy_connection):
		Input.joy_connection_changed.connect(_on_joy_connection)


## A controller plugged in or out: say so; unplugging the one in use goes back to
## the keyboard and mouse.
func _on_joy_connection(device: int, connected: bool) -> void:
	if client == null:
		return
	if connected:
		client.say("Controller connected: %s" % Input.get_joy_name(device))
	else:
		client.say("Controller disconnected")
		if InputDevice.using_pad() and Input.get_connected_joypads().is_empty():
			InputDevice.set_kind(InputDevice.Kind.KEYBOARD)


func _physics_process(_delta: float) -> void:
	if session == null:
		return
	var hero: Hero = session.local_hero()
	if hero == null or not hero.alive or hero.opening > 0: # the opening screen is up
		_held = Vector2i.ZERO
		if _sent_dir != Vector2i.ZERO and hero != null:
			_send_move(Vector2i.ZERO, _sent_angle if absf(_sent_angle) < 10.0 else hero.facing_angle)
		return
	# Typing in a text box (debug console) doesn't walk.
	var typing := get_viewport().gui_get_focus_owner() is LineEdit if is_inside_tree() else false
	_held = Vector2i.ZERO if typing else held_direction()
	_stick = Vector2.ZERO if typing or _held != Vector2i.ZERO or client.pad_menu else InputDevice.left_stick()
	if not client.ally_select.is_empty() \
			and session.render_time() - float(client.ally_select.get("at", session.render_time())) > ALLY_SELECT_SECONDS:
		end_ally_select()
	if not client.ally_select.is_empty():
		_steer_ally_select(_held, _stick)
		_held = Vector2i.ZERO # the hero stands still while choosing
		_stick = Vector2.ZERO
	# Without a view (tests), keep the last angle sent.
	var angle := _sent_angle if absf(_sent_angle) <= PI else hero.aim_angle
	if InputDevice.using_pad():
		angle = pad_facing(hero, angle)
	elif view != null and is_inside_tree():
		angle = mouse_angle(hero, world_mouse())
	var t: float = session.render_time()
	var tick: float = session.rules().tick_seconds
	# Every tick while walking; on a client also for STOP_RESEND_SECONDS after
	# stopping, since movement travels unreliably (Net.send_intent) and a lost "stop"
	# must not keep you walking.
	var walking := _held != Vector2i.ZERO or _stick != Vector2.ZERO
	if walking:
		_walked_at = t
	var resend: bool = walking \
			or (session is ClientSession and t - _walked_at < STOP_RESEND_SECONDS)
	if _held != _sent_dir or _stick.distance_to(_sent_stick) > STICK_STEP \
			or absf(angle_difference(angle, _sent_angle)) > ANGLE_STEP \
			or (resend and t - _sent_at >= tick - 0.001):
		_send_move(_held, angle)


func _send_move(dir: Vector2i, angle: float) -> void:
	_sent_dir = dir
	_sent_angle = angle
	_sent_stick = _stick if dir == Vector2i.ZERO else Vector2.ZERO
	_sent_at = session.render_time()
	var intent := {"type": "move", "dir": dir, "face": angle}
	if _sent_stick != Vector2.ZERO:
		intent.stick = _sent_stick
	session.send_intent(intent)


## The grid-space angle from the hero to a point on the map (world coordinates).
func mouse_angle(hero: Hero, world_pos: Vector2) -> float:
	var grid: GridModel = session.grid()
	var at := hero.move.position_at(session.render_time())
	var off := Iso.from_screen(world_pos, grid.height_at(hero.tile())) - at
	return off.angle() if off.length() > 0.05 else hero.aim_angle


## Turns the hero toward a point on the map (world coordinates): sends the angle
## right away (the next move intent would carry it anyway).
func face_toward(world_pos: Vector2) -> void:
	var hero: Hero = session.local_hero()
	if hero == null or not hero.alive:
		return
	_send_move(_held, mouse_angle(hero, world_pos))


## The held keys as one of 8 screen directions (x right, y down; zero if none or
## opposite keys cancel).
func held_direction() -> Vector2i:
	var d := Vector2i.ZERO
	for action in InputActions.DIRECTIONS:
		if Input.is_action_pressed(action):
			d += InputActions.DIRECTIONS[action]
	return Vector2i(clampi(d.x, -1, 1), clampi(d.y, -1, 1))


func _unhandled_input(event: InputEvent) -> void:
	if session == null:
		return
	if session.local_hero() != null and session.local_hero().opening > 0:
		return # the opening screen is up
	if client.pad_menu and (event is InputEventJoypadButton or event is InputEventJoypadMotion):
		return # a menu has the controller (PadNavigation)
	# The timing button (Space, RT) during a timing bar is the press (before anything
	# else uses it); after a Water Whip it calls the water back. So is the ability's own
	# button again (_second_press).
	if event.is_action_pressed(&"timing_press") and (press_timing_bar() or call_water_back()):
		get_viewport().set_input_as_handled()
		return
	if not _aiming.is_empty() and _aim_input(event):
		get_viewport().set_input_as_handled()
		return
	if _tornado_drag(event):
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"target_next"):
		_target_next_enemy()
	elif (event.is_action_pressed(&"target_clear") or event.is_action_pressed(&"cancel_aim")) \
			and not client.ally_select.is_empty():
		end_ally_select()
	elif event.is_action_pressed(&"target_clear") or event.is_action_pressed(&"cancel_aim"):
		client.target_id = -1
	elif event.is_action_pressed(&"interact"):
		var hero: Hero = session.local_hero()
		if hero != null and not hero.alive:
			session.send_intent({"type": "release"}) # dead: back to the graveyard
		elif not pick_up_nearest():
			talk_to_nearest()
	elif event.is_action_pressed(&"potion_health"):
		use_potion("health")
	elif event.is_action_pressed(&"potion_mana"):
		use_potion("mana")
	elif event.is_action_pressed(&"element_power", false, true):
		press_stance_button()
	elif event.is_action_pressed(&"flight", false, true):
		press_flight()
	elif event.is_action_pressed(&"next_passive", false, true):
		next_passive()
	elif _player_menu(event):
		pass
	else:
		for i in ActionBarModel.SLOT_COUNT:
			if event.is_action_pressed(InputActions.slot_action(i), false, true):
				press_button(i)
				get_viewport().set_input_as_handled()
				return


## Tornado (air physics): while your Tornado is up, the left button drags it. Pressing sets
## the point to drag from (`air_drag` with restart); dragging sends the mouse's point, and
## the host sends it off along that line, faster the longer the drag. True if used.
var _dragging_tornado := false
var _last_drag := Vector2.INF
func _tornado_drag(event: InputEvent) -> bool:
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT) and not (event is InputEventMouseMotion):
		return false
	if event is InputEventMouseButton and not event.pressed:
		var was := _dragging_tornado
		_dragging_tornado = false
		return was
	if event is InputEventMouseMotion and not _dragging_tornado:
		return false
	if not _own_tornado():
		_dragging_tornado = false
		return false
	var restart := event is InputEventMouseButton
	_dragging_tornado = true
	var p := mouse_point(null)
	if restart or p.distance_to(_last_drag) >= 0.1: # a tenth of a tile: no flood of intents
		_last_drag = p
		session.send_intent({"type": "air_drag", "point": p, "restart": restart})
	return true


func _own_tornado() -> bool:
	if not session.has_method("air_areas"):
		return false
	for en in session.air_areas():
		if str(en.get("kind", "")) == "tornado" and int(en.get("caster", -1)) == session.local_hero_id:
			return true
	return false


## Right-click on another player out of combat opens Trade / Duel (in combat the
## right button is your special). True if it did.
func _player_menu(event: InputEvent) -> bool:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT):
		return false
	var hero: Hero = session.local_hero()
	if view == null or hero == null or hero.in_combat(session.now()):
		return false
	var picked: Actor = view.actor_at(view.get_global_mouse_position())
	if picked is Hero and picked.id != session.local_hero_id:
		player_menu_requested.emit(picked.id, get_viewport().get_mouse_position())
		get_viewport().set_input_as_handled()
		return true
	return false


## D-pad up / 1: the first health potion in the bag; down / 2: mana.
func use_potion(kind: String) -> void:
	var hero: Hero = session.local_hero()
	if hero == null:
		return
	for i in hero.bag.size():
		var item := hero.bag.item_at(i)
		if item != null and item.use_ability != null and String(item.id).contains(kind + "_potion"):
			session.send_intent({"type": "use_item", "bag_index": i})
			return
	client.error("You have no %s potion" % kind)


## Presses the local hero's timing bar, if one is running: sends how far into
## the bar this is, as seen on this screen (the host judges it), and for an aimed
## ability where the cursor points. The press goes to the bar's next input, as the
## host will count it (TimingBarDef.input_for_press). True if a bar was running.
func press_timing_bar() -> bool:
	var hero: Hero = session.local_hero()
	if hero == null or hero.casting.get("kind", "") != "timing":
		return false
	var start := float(hero.casting.start)
	var state: Dictionary = client.timing_press
	if float(state.get("start", -1.0)) != start:
		state = {"start": start, "next": 0, "presses": []}
		client.timing_press = state
	if _holding(state):
		return true
	var bar: TimingBarDef = hero.casting.ability.timing_bar
	var inputs := bar.inputs()
	var at: float = session.render_time() - start
	var i := bar.input_for_press(state.next, at)
	if i >= inputs.size():
		return true # every input is played
	# On a blue zone this starts a hold, judged when the button is let go.
	state.presses.append({"index": i, "at": at,
			"holding": inputs[i].kind == "hold" and TimingBarDef.starts_hold(inputs[i], at)})
	state.next = i + 1
	session.send_intent(_with_aim({"type": "timing_press", "at": at}))
	return true


## A bar that goes off by itself (AbilityDef.bar_goes_off_at_end: Rock Throw) and
## hasn't been pressed: at its end the client presses for the player, with the
## cursor's aim, so it goes where they point (past every window: miss power).
func _go_off_at_bar_end() -> void:
	if session == null:
		return
	var hero: Hero = session.local_hero()
	if hero == null or hero.casting.get("kind", "") != "timing":
		return
	var ability: AbilityDef = hero.casting.ability
	if not ability.bar_goes_off_at_end:
		return
	var start := float(hero.casting.start)
	var state: Dictionary = client.timing_press
	if float(state.get("start", -1.0)) == start and not state.get("presses", []).is_empty():
		return # pressed already (or pressed for them)
	var at: float = session.render_time() - start
	if at < ability.timing_bar.seconds - session.rules().tick_seconds:
		return
	client.timing_press = {"start": start, "next": ability.timing_bar.inputs().size(),
			"presses": [{"index": -1, "at": at, "holding": false}]}
	session.send_intent(_with_aim({"type": "timing_press", "at": at}))


## Letting go of right-click during a hold ends it (the host judges how long it was).
func release_timing_bar() -> void:
	var state: Dictionary = client.timing_press
	if not _holding(state):
		return
	var hero: Hero = session.local_hero()
	var at: float = session.render_time() - float(state.start)
	if hero != null and hero.casting.get("kind", "") == "timing" and float(hero.casting.start) == float(state.start):
		at = minf(at, hero.casting.ability.timing_bar.seconds)
	state.presses.back().release = at
	session.send_intent(_with_aim({"type": "timing_release", "at": at}))


## The current bar's last press is a hold not let go yet.
static func _holding(state: Dictionary) -> bool:
	var presses: Array = state.get("presses", [])
	return not presses.is_empty() and presses.back().holding and not presses.back().has("release")


## Adds where the cursor points while an aimed ability's bar runs.
func _with_aim(intent: Dictionary) -> Dictionary:
	if _aiming.get("during_bar", false) and session.local_hero() != null and session.local_hero().alive:
		intent.aim = aim_point()
	return intent


func _input(event: InputEvent) -> void:
	# Every event says which device is in use (button hints, aiming, movement).
	InputDevice.note(event)
	# Letting go of the timing button (Space, RT) ends a hold, wherever the pointer
	# is (even over the HUD).
	if session != null and event.is_action_released(&"timing_press"):
		release_timing_bar()
	if session != null:
		for i in ActionBarModel.SLOT_COUNT:
			if event.is_action_released(InputActions.slot_action(i)):
				release_button(i)
		if event.is_action_released(&"element_power"):
			release_stance_button()
		if event.is_action_released(&"flight"):
			release_flight()
	# So does letting go of the hotkey that played the bar (a second press).
	if session != null and _bar_key != &"" and event.is_action_released(_bar_key):
		_bar_key = &""
		release_timing_bar()


## Fires whatever ability is in action bar slot i. `key` is the action that was
## pressed (aimed abilities fire when it's released); "" for a click on the bar.


func use_slot(i: int, key: StringName = &"") -> void:
	var hero: Hero = session.local_hero()
	if hero == null:
		return
	var id := client.action_bar.slots[i]
	if id == &"":
		return
	if ActionBarModel.is_stance_slot(id):
		var st := ActionBarModel.stance_of(id)
		enter_stance(st[0], st[1])
		return
	if ActionBarModel.is_item_slot(id):
		use_item(ActionBarModel.item_id_of(id))
		return
	var ability := hero.find_ability(id)
	if ability == null:
		client.error("You can't use that right now")
		return
	# A bending ability of another stance (or out of any stance) enters that stance
	# instead of casting; the next press casts (2026-11-28). A press during the
	# ability's own timing bar still plays the bar.
	if needs_stance(hero, ability) and not _bar_running_for(hero, ability) and not casts_from_hoop(hero, ability):
		enter_stance(ability.tree, ability.stance, ability.id)
		return
	use_ability(ability, key)


## A stance 1 Water ability pressed while holding the hoop (Water stance 2) is cast:
## the host turns the hoop back into the rope and casts it 0.25 s later (2026-11-28).
static func casts_from_hoop(hero: Hero, ability: AbilityDef) -> bool:
	if ability.tree != "Water" or hero.stance_tree != "Water":
		return false
	if ability.stance == 1 and hero.stance == 2:
		return true
	# The other way (2026-11-28, user): a stance 2 ability from the rope, when there is
	# water enough for the hoop; else pressing just tries to enter stance 2 (refused).
	return ability.stance == 2 and hero.stance == 1 and WaterBending.total(hero) >= WaterBending.STANCE_2_ENTRY


## Whether `ability` is cast from a stance the hero isn't in.
static func needs_stance(hero: Hero, ability: AbilityDef) -> bool:
	return ability.stance > 0 and WorldSim.BENDING_TREES.has(ability.tree) \
			and (hero.stance_tree != ability.tree or hero.stance != ability.stance)


## Water Whip's second press (its key again, right-click or Space) within its 1.5 s
## window: the host decides how much of the thrown water comes back by when it came
## (WaterBending.whip_share). True if the whip's water was out.
func call_water_back() -> bool:
	var hero: Hero = session.local_hero()
	if hero == null or hero.water_out.get("ability", &"") != &"W02" or hero.water_out.get("called", false):
		return false
	if session.render_time() - float(hero.water_out.get("at", 0.0)) >= WaterBending.WHIP_WINDOW:
		return false
	hero.water_out.called = true # once (until the host's next snapshot settles it)
	session.send_intent({"type": "water_return"})
	return true


func _bar_running_for(hero: Hero, ability: AbilityDef) -> bool:
	return not hero.casting.is_empty() and hero.casting.get("kind", "") == "timing" \
			and hero.casting.get("ability") == ability


## Enters (or switches to) a bending stance; its entry cast, if any, goes at the
## current target and the cursor.
## `for_ability`: the ability whose press took the stance (PT-19: the host says
## "Building whip…" while the rope forms).
func enter_stance(tree: String, n: int, for_ability: StringName = &"") -> void:
	var hero: Hero = session.local_hero()
	if hero == null:
		return
	if hero.stance_tree == tree and hero.stance == n:
		return
	var intent := {"type": "stance", "tree": tree, "stance": n, "target": client.target_id,
			"aim": mouse_point(null)}
	if for_ability != &"":
		intent["for"] = for_ability
	session.send_intent(intent)


## Uses one of the named consumable from the bag.
func use_item(item_id: StringName) -> void:
	var hero: Hero = session.local_hero()
	for i in hero.bag.size():
		var item := hero.bag.item_at(i)
		if item != null and item.id == item_id:
			session.send_intent({"type": "use_item", "bag_index": i})
			return
	client.error("You don't have any left")


## The hotkey that played the running timing bar (a second press): letting it go
## ends a hold, like letting go of right-click or Space.
var _bar_key: StringName = &""


func use_ability(ability: AbilityDef, key: StringName = &"") -> void:
	# Water Whip's key again while its water is out calls it back (water physics).
	var me: Hero = session.local_hero() if session != null else null
	if me != null and me.water_out.get("ability", &"") == ability.id and call_water_back():
		return
	var hero: Hero = session.local_hero()
	if hero != null and _second_press(hero, ability, key):
		return
	# Input buffering (2026-11-28): pressed up to BUFFER_SECONDS before it could go, it
	# waits and goes off the moment it can (a newer press replaces it).
	if hero != null and not _buffering and not _starts_aiming(ability):
		var wait := ready_in(hero, ability)
		if wait > 0.0 and wait <= BUFFER_SECONDS:
			_buffered = {"ability": ability, "key": key, "until": session.now() + wait + BUFFER_GRACE}
			return
	_buffered = {}
	if ability.channel_held and hero != null:
		# Fire Stream: flows at once toward the mouse while its key is held (2026-11-28);
		# a press while it flows (or a click on its slot again) stops it.
		if not _channel.is_empty() and _channel.ability == ability:
			_stop_channel()
			return
		session.send_intent({"type": "cast", "ability": ability.id, "target": -1, "aim": mouse_point(ability)})
		_channel = {"ability": ability, "key": key, "sent": session.render_time(), "started": session.render_time()}
		return
	if ability.prefers_target and hero != null:
		# Fire Whip: at the selected enemy when it is in reach, else aimed at the mouse.
		var sel: Actor = session.get_actor(client.target_id)
		if sel != null and sel.alive and hero.is_hostile_to(sel) \
				and hero.move.pos.distance_to(sel.move.pos) <= float(ability.max_range) + sel.move.radius + 0.5:
			session.send_intent({"type": "cast", "ability": ability.id, "target": sel.id, "aim": sel.move.pos})
			return
	if AimPreview.is_aimed(ability) and aims_during_bar(ability):
		_start_bar_aiming(ability)
		return
	if ability.uses_hitbox() and ability.hitbox.shape == HitboxDef.Shape.CONE \
			and not (ability.manual_aim and InputDevice.using_pad()):
		# A melee swing goes off at once toward the mouse (no hold to aim).
		session.send_intent({"type": "cast", "ability": ability.id, "target": -1, "aim": point_for(ability)})
		return
	if AimPreview.is_aimed(ability):
		start_aiming(ability, key)
		return
	var picked := Targeting.pick(hero, ability, _target_for(hero, ability))
	if picked.error != "":
		client.error(picked.error)
		return
	session.send_intent({"type": "cast", "ability": ability.id, "target": picked.target})


## Pressing an ability's key while it is already chosen; pressing another ability's
## key switches to that one without using either (2026-11-15).
## - Its timing bar is running: the press plays the bar, exactly like a right-click
##   or Space (aimed at the cursor), and letting the key go ends a hold (restored
##   2026-11-21, user request, after a few hours where only right-click and Space did).
## - It is being aimed (no bar): the press fires it where the cursor points.
## - Another ability's bar is running: that bar stops unplayed (the host gives its
##   global cooldown back) and the new ability starts as if nothing ran.
## Key repeat never counts: held keys send no repeated presses (allow_echo off).
## True if the press was handled here.
func _second_press(hero: Hero, ability: AbilityDef, key: StringName) -> bool:
	var c: Dictionary = hero.casting
	if c.get("kind", "") == "timing" and hero.alive:
		if c.ability.id == ability.id:
			_bar_key = key
			press_timing_bar()
			return true
		session.send_intent({"type": "cancel_bar"}) # then the new ability, below
		_bar_key = &""
		cancel_aiming()
		return false
	if not _aiming.is_empty() and not _aiming.get("during_bar", false) and _aiming.ability.id == ability.id:
		fire_aimed()
		return true
	return false


## E: talk to (or use) the NPC or object in front of you, else examine a quest
## spot beside you, else talk to the nearest one within reach.
func talk_to_nearest() -> void:
	var what := interaction(session)
	if what.is_empty():
		client.error("There's no one to talk to here")
	elif what.kind == "examine":
		session.send_intent({"type": "examine", "tile": what.tile})
	elif what.kind == "fill":
		session.send_intent({"type": "fill_water"})
	else:
		session.send_intent({"type": "talk", "npc": what.npc.id})


## What E would do: {"kind": "talk", "npc": Npc} or {"kind": "examine", "tile":
## Vector2i} (an investigate spot within 1 tile), or {} if nothing.
static func interaction(session) -> Dictionary:
	var hero: Hero = session.local_hero()
	if hero == null or not hero.alive:
		return {}
	var npc := talk_target(session)
	if npc != null and npc.covers(hero.front_tile()):
		return {"kind": "talk", "npc": npc}
	var best_spot: Variant = null
	for p in QuestLog.open_spots(hero, ContentDB.quests, session.zone().id):
		var d := GridModel.distance(hero.tile(), p)
		if d <= 1 and (best_spot == null or d < GridModel.distance(hero.tile(), best_spot)):
			best_spot = p
	if best_spot != null:
		return {"kind": "examine", "tile": best_spot}
	if npc != null:
		return {"kind": "talk", "npc": npc}
	if hero.has_water_pouch() and hero.water < session.rules().water_pouch_capacity and WaterTiles.nearest(WaterTiles.of(session.zone()), hero.move.pos,
			session.rules().water_fill_reach) != null:
		return {"kind": "fill"}
	return {}


## The NPC E would talk to: the one in front of the local hero, else the nearest
## within talking range. Null if none (the view shows an "[E] Talk" prompt on it).
static func talk_target(session) -> Actor:
	var hero: Hero = session.local_hero()
	if hero == null or not hero.alive:
		return null
	var best: Actor = null
	for a in session.actors():
		if not (a is Npc):
			continue
		var d := GridModel.distance(hero.tile(), a.tile())
		if d > WorldSim.TALK_RANGE:
			continue
		if a.covers(hero.front_tile()):
			best = a
			break
		if best == null or d < GridModel.distance(hero.tile(), best.tile()):
			best = a
	return best


## A neutral creature (a grazing stag) isn't a foe until it fights.
static func _peaceful(a: Actor) -> bool:
	return a is Enemy and (a as Enemy).def.neutral and (a as Enemy).state != Enemy.State.COMBAT


## Your own drop nearest the hero within pickup range, or {}.
func nearest_drop() -> Dictionary:
	return drop_in_reach(session)


## The drop E would pick up now: your own nearest within pickup range, or {} (the
## view shows "[E] Pick up" over it, PT-44).
static func drop_in_reach(session) -> Dictionary:
	var hero: Hero = session.local_hero()
	if hero == null or not hero.alive:
		return {}
	var best := {}
	var best_d: float = session.rules().party_play.pickup_range
	for d in session.my_drops():
		var dist: float = hero.move.pos.distance_to(d.pos)
		if dist <= best_d:
			best = d
			best_d = dist
	return best


## E picks up your nearest drop in reach (before talking). True if one was there.
func pick_up_nearest() -> bool:
	var d := nearest_drop()
	if d.is_empty():
		return false
	session.send_intent({"type": "pick_up", "drop": d.id})
	return true


func _target_next_enemy() -> void:
	var hero: Hero = session.local_hero()
	var candidates: Array = []
	for a in session.actors():
		if a.alive and hero.is_hostile_to(a) and not a.evading and not _peaceful(a) \
				and GridModel.distance(hero.tile(), a.tile()) <= TAB_RANGE:
			candidates.append(a)
	if candidates.is_empty():
		client.target_id = -1
		return
	candidates.sort_custom(func(x, y):
		var dx := GridModel.distance(hero.tile(), x.tile())
		var dy := GridModel.distance(hero.tile(), y.tile())
		return dx < dy or (dx == dy and x.id < y.id))
	var ids: Array = candidates.map(func(a): return a.id)
	var i := ids.find(client.target_id)
	client.target_id = ids[(i + 1) % ids.size()]


## Starts aiming a skillshot or ground ability: the affected tiles follow the
## mouse (or the targeted enemy until the mouse moves). Releasing `key` fires; with
## no key (clicked on the bar), a left click on the map fires. Esc or a right
## click cancels.
func start_aiming(ability: AbilityDef, key: StringName = &"") -> void:
	_aiming = {"ability": ability, "action": key, "mouse": _screen_mouse()}
	_update_aim()


## An aimed ability with a timing bar starts its bar at once and aims at the end:
## it fires where the cursor points when the bar is done.
func aims_during_bar(ability: AbilityDef) -> bool:
	return ability.timing_bar != null and session.rules().timing_bars_enabled


## Starts the bar of an aimed ability: the cast goes now (aimed where the cursor is,
## for range checks), the affected tiles keep following the cursor while the bar
## runs, and each input sends the cursor's position (the last one decides).
func _start_bar_aiming(ability: AbilityDef) -> void:
	_aiming = {"ability": ability, "action": &"", "mouse": _screen_mouse(), "during_bar": true,
			"sent_at": session.render_time(), "bar_start": -1.0}
	_update_aim()
	if _aiming.is_empty():
		return # nothing to aim (the hero is dead)
	var picked := Targeting.pick(session.local_hero(), ability, session.get_actor(client.target_id))
	session.send_intent({"type": "cast", "ability": ability.id, "target": picked.target, "aim": aim_point()})


## While an aimed bar runs: keeps the preview, lets a hold still held at the bar's end
## go (with the final aim), and stops once the bar is over (or never started).
func _follow_bar_aiming() -> void:
	var hero: Hero = session.local_hero()
	var c: Dictionary = hero.casting if hero != null else {}
	var running: bool = c.get("kind", "") == "timing" and c.get("ability") == _aiming.ability
	if running:
		_aiming.bar_start = float(c.start)
		if render_time_into_bar(c) >= c.ability.timing_bar.seconds:
			release_timing_bar()
	elif _aiming.bar_start >= 0.0 or session.render_time() - _aiming.sent_at > 1.0:
		cancel_aiming() # the bar is over, or the host refused the cast
		return
	_update_aim()


func render_time_into_bar(c: Dictionary) -> float:
	return session.render_time() - float(c.start)


## For tests: as if `key` was pressed on a slot holding `ability`.
func use_slot_ability_for_test(ability: AbilityDef, key: StringName) -> void:
	use_ability(ability, key)


func _screen_mouse() -> Vector2:
	return get_viewport().get_mouse_position() if is_inside_tree() else Vector2.ZERO


func cancel_aiming() -> void:
	_aiming = {}
	client.aim = {}


func is_aiming() -> bool:
	return not _aiming.is_empty() or not client.ally_select.is_empty()


## Only the cursor preview of a running timing bar (Esc then cancels the cast, not an aim).
func is_aiming_bar() -> bool:
	return _aiming.get("during_bar", false)


## Input buffering: how early a press can come and still go off by itself.
const BUFFER_SECONDS := 0.3
## …and how long past the expected moment it is kept (a late snapshot).
const BUFFER_GRACE := 0.25
var _buffered := {}
var _buffering := false


## Seconds until `ability` could go: its cooldown, the global cooldown, or a cast,
## wind-up or channel still running (a timing bar doesn't count: another key stops
## it). 0 when it could go now.
func ready_in(hero: Hero, ability: AbilityDef) -> float:
	var now: float = session.now()
	var wait := hero.cooldowns.ability_remaining(ability.cooldown_key(), now)
	if ability.on_gcd:
		wait = maxf(wait, hero.cooldowns.gcd_remaining(now))
	var c: Dictionary = hero.casting
	# (Instant combat: a new press takes over from a channel or a bar, 2026-12-04.)
	if not c.is_empty() and c.get("kind", "") != "timing" and not session.rules().action_combat:
		wait = maxf(wait, float(c.get("end", now)) - now)
	return maxf(wait, 0.0)


## A press that can't go: the reason at once, without waiting for the host.
func _say_not_ready(ability: AbilityDef) -> void:
	var hero: Hero = session.local_hero()
	if hero != null:
		client.error("%s: ready in %.1f s" % [ability.display_name, ready_in(hero, ability)])


## Whether a held button's ability can go now (or within the input buffer).
func _ready_soon(ability: AbilityDef) -> bool:
	var hero: Hero = session.local_hero()
	return hero != null and ready_in(hero, ability) <= BUFFER_SECONDS


## Aimed abilities without a bar start aiming on the press; only the release casts,
## so they aren't buffered (melee cones swing at once and are).
func _starts_aiming(ability: AbilityDef) -> bool:
	if not AimPreview.is_aimed(ability) or aims_during_bar(ability):
		return false
	return not (ability.uses_hitbox() and ability.hitbox.shape == HitboxDef.Shape.CONE)


func _fire_buffered() -> void:
	if _buffered.is_empty() or session == null:
		return
	var hero: Hero = session.local_hero()
	if hero == null or not hero.alive or session.now() > float(_buffered.until):
		_buffered = {}
		return
	if ready_in(hero, _buffered.ability) > 0.0:
		return
	var b := _buffered
	_buffered = {}
	_buffering = true
	if b.get("kit", false):
		kit_fire(b.ability, b.e, b.charge, b.size)
	else:
		use_ability(b.ability, b.key)
	_buffering = false


func _process(_delta: float) -> void:
	_update_holds()
	_update_stance_button()
	_follow_channel()
	_fire_buffered()
	_go_off_at_bar_end()
	if _aiming.get("during_bar", false):
		_follow_bar_aiming()
	elif not _aiming.is_empty():
		_update_aim()


## While a held channel flows: the mouse goes to the host every CHANNEL_AIM_EVERY s;
## letting go of its key stops it; it is forgotten once the host's channel is over.
func _follow_channel() -> void:
	if _channel.is_empty() or session == null:
		return
	var hero: Hero = session.local_hero()
	var t: float = session.render_time()
	var key: StringName = _channel.key
	if key != &"" and InputMap.has_action(key) and not Input.is_action_pressed(key):
		_stop_channel()
		return
	var flowing: bool = hero != null and not hero.casting.is_empty() and hero.casting.get("ability") == _channel.ability
	if not flowing and t - float(_channel.started) > 0.5:
		_channel = {} # ended on the host (10 s, out of mana, stunned, moved off)
		return
	if t - float(_channel.sent) >= CHANNEL_AIM_EVERY:
		_channel.sent = t
		session.send_intent({"type": "channel_aim", "aim": mouse_point(_channel.ability)})


func _stop_channel() -> void:
	_channel = {}
	session.send_intent({"type": "cancel_cast"})


## Where the aimed ability points now (a tile position, as Vector2): always the
## cursor (2026-11-15: it used to aim at the targeted enemy until the mouse moved,
## so a Slash pressed with a target selected swung at the target, not the cursor).
func aim_point() -> Vector2:
	return point_for(_aiming.ability)


## Where bility would go now: the cursor, or with a controller the right stick /
## auto-lock (pad_point).
func point_for(ability: AbilityDef) -> Vector2:
	var hero: Hero = session.local_hero()
	if hero != null and is_dash(ability):
		return dash_point(hero, ability)
	if InputDevice.using_pad() and hero != null:
		return pad_point(ability)
	return mouse_point(ability)


## Dashes (Flame Dash, Air Step, Ice Slide, Lunge…) go the way you walk, not where
## you aim or at a target (2026-11-22, user request).
static func is_dash(ability: AbilityDef) -> bool:
	if ability.hitbox != null and ability.hitbox.shape in [HitboxDef.Shape.DASH, HitboxDef.Shape.BLINK]:
		return true # a blink too (Wind Walk, 2026-12-06): the way you move, else the way you face
	return ability.effects.any(func(e): return e != null and e.kind in [AbilityEffect.Kind.DASH, AbilityEffect.Kind.DASH_TO])


## Where a dash aims: its full reach along the direction you walk (the keys or the
## left stick; else the way you're moving; standing still, the way you face).
func dash_point(hero: Hero, ability: AbilityDef) -> Vector2:
	var dir := move_direction(hero)
	var at := hero.move.position_at(session.render_time())
	var point := at + dir * maxf(_reach(ability), 1.0)
	return point if ability.uses_hitbox() else Vector2(MoveState.tile_of(point))


## The direction the hero walks (grid space, unit length).
func move_direction(hero: Hero) -> Vector2:
	if _held != Vector2i.ZERO:
		return Mover.screen_to_grid(_held).normalized()
	if _stick != Vector2.ZERO:
		return Mover.stick_to_grid(_stick).normalized()
	if hero.move.vel.length() > 0.2:
		return hero.move.vel.normalized()
	return hero.facing_vector().normalized()


## For tests (no real mouse headless): where the cursor is in the world, or null.
var mouse_override: Variant = null


## The cursor in world coordinates (the view's space).
func world_mouse() -> Vector2:
	return mouse_override if mouse_override is Vector2 else view.get_global_mouse_position()


## Where the mouse points on the ground: the exact point for hitbox abilities
## (free movement), the tile under it for grid abilities. Off the map (no tile
## under the cursor) it is the point under the cursor at the hero's own height,
## so the aim still goes toward the cursor, never "straight ahead".
func mouse_point(ability: AbilityDef) -> Vector2:
	var hero: Hero = session.local_hero()
	var mouse := world_mouse()
	var tile: Variant = view.tile_at(mouse)
	var height: int = session.grid().height_at(tile) if tile != null \
			else session.grid().height_at(hero.tile()) if session.grid().in_bounds(hero.tile()) else 0
	var point := Iso.from_screen(mouse, height)
	if ability == null or ability.uses_hitbox():
		return point
	return Vector2(tile) if tile != null else Vector2(MoveState.tile_of(point))


func _update_aim() -> void:
	var hero: Hero = session.local_hero()
	if hero == null or not hero.alive:
		cancel_aiming()
		return
	var ability: AbilityDef = _aiming.ability
	var point := aim_point()
	var p := AimPreview.preview(session.grid(), session.rules(), session.actors(), hero, ability, point,
			session.get_actor(client.target_id), session.now())
	# Red only for aiming problems (range, line of sight); cooldowns and mana show
	# on the action bar.
	var bad: bool = p.result in [AbilityResolver.Result.OUT_OF_RANGE, AbilityResolver.Result.NO_LINE_OF_SIGHT,
			AbilityResolver.Result.INVALID_TARGET]
	client.aim = {"ability": ability, "tiles": p.tiles, "point": point, "valid": not bad,
			"outline": p.get("outline", PackedVector2Array())}


## Handles input while aiming. Returns true if the event was used.
func _aim_input(event: InputEvent) -> bool:
	if _aiming.get("during_bar", false):
		return false # the bar's own inputs (right-click) decide; no key fires it
	var key: StringName = _aiming.action
	if key != &"" and event.is_action_released(key):
		fire_aimed()
		return true
	if key == &"" and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		fire_aimed()
		return true
	if event.is_action_pressed(&"target_clear") or event.is_action_pressed(&"cancel_aim"):
		cancel_aiming()
		return true
	return false


## Sends the aimed cast; the host checks range, cooldowns and mana.
func fire_aimed() -> void:
	if _aiming.is_empty():
		return
	var ability: AbilityDef = _aiming.ability
	var point := aim_point()
	var picked := Targeting.pick(session.local_hero(), ability, session.get_actor(client.target_id))
	cancel_aiming()
	session.send_intent({"type": "cast", "ability": ability.id, "target": picked.target, "aim": point})


# --- Controller aiming -----------------------------------------------------------
# The right stick aims; let go, it is the setting (ClientState.pad_aim): Auto-lock
# aims at the nearest enemy ahead, Twin-stick where you walk. Abilities marked
# Manual Aim always use the right stick (and where it was last pushed).

## Auto-lock looks this far (tiles) for an enemy ahead, and this wide (degrees
## either side of where you walk or face)…
const LOCK_RANGE := 9.0
const LOCK_HALF_ANGLE := 75.0
## …and this close all around.
const LOCK_CLOSE := 3.0
## The right stick's last direction (grid angle), for Manual Aim and Twin-stick,
## and when it was last pushed (render time).
var _pad_aim_angle := NAN
var _pad_aim_at := -INF
## A Manual Aim ability pressed with the right stick back in the middle goes where it
## last pointed only this soon after (the stick let go a moment before the button);
## later, where the hero faces (2026-12-09 playtest: Stone Fist kept punching the way
## the right stick had once pointed, whichever way the hero walked and faced).
const MANUAL_AIM_KEEP := 0.5


## The angle to face with a controller: the right stick; else (Auto-lock) the
## locked enemy; else where the left stick walks; else `last`.
func pad_facing(hero: Hero, last: float) -> float:
	var rs := InputDevice.right_stick()
	if rs != Vector2.ZERO:
		_pad_aim_angle = Mover.stick_to_grid(rs).angle()
		_pad_aim_at = session.render_time()
		return _pad_aim_angle
	if client.pad_aim == ClientState.PadAim.AUTO_LOCK:
		var foe := locked_enemy(hero, last)
		if foe != null:
			var off: Vector2 = foe.move.position_at(session.render_time()) - hero.move.position_at(session.render_time())
			if off.length() > 0.05:
				return off.angle()
	if _stick != Vector2.ZERO:
		return Mover.stick_to_grid(_stick).angle()
	return last if absf(last) <= PI else hero.aim_angle


## The enemy Auto-lock aims at: the target picked with Tab / LT if it's in reach;
## else the nearest foe within LOCK_RANGE in the direction you walk (or face);
## else the nearest within LOCK_CLOSE. Null if none.
func locked_enemy(hero: Hero, facing: float) -> Actor:
	var t: float = session.render_time()
	var at := hero.move.position_at(t)
	var picked := session.get_actor(client.target_id) as Actor
	if _is_foe(hero, picked) and picked.move.position_at(t).distance_to(at) <= LOCK_RANGE * 1.5:
		return picked
	var ahead := Mover.stick_to_grid(_stick).angle() if _stick != Vector2.ZERO else facing
	var best: Actor = null
	var best_d := INF
	for a in session.actors():
		if not _is_foe(hero, a):
			continue
		var off: Vector2 = a.move.position_at(t) - at
		var d := off.length()
		var in_front := d <= LOCK_RANGE and absf(rad_to_deg(angle_difference(ahead, off.angle()))) <= LOCK_HALF_ANGLE
		if (in_front or d <= LOCK_CLOSE) and d < best_d:
			best = a
			best_d = d
	return best


func _is_foe(hero: Hero, a: Actor) -> bool:
	return a != null and a.alive and hero.is_hostile_to(a) and not a.evading and not _peaceful(a)


## Where `ability` goes with a controller (a point on the ground, or a tile for grid
## abilities, as mouse_point). Toward the right stick (Manual Aim and Twin-stick,
## or whenever it's pushed), else the locked enemy (Auto-lock), else straight
## ahead. Ground areas land as far as the stick is pushed, up to their reach.
func pad_point(ability: AbilityDef) -> Vector2:
	var hero: Hero = session.local_hero()
	var t: float = session.render_time()
	var at := hero.move.position_at(t)
	var reach := _reach(ability)
	var rs := InputDevice.right_stick()
	var facing := _sent_angle if absf(_sent_angle) <= PI else hero.aim_angle
	var point: Vector2
	if rs == Vector2.ZERO and not ability.manual_aim and client.pad_aim == ClientState.PadAim.AUTO_LOCK \
			and locked_enemy(hero, facing) != null:
		point = locked_enemy(hero, facing).move.position_at(t)
	else:
		var angle := facing
		if rs != Vector2.ZERO:
			angle = Mover.stick_to_grid(rs).angle()
		elif ability.manual_aim and is_finite(_pad_aim_angle) and t - _pad_aim_at <= MANUAL_AIM_KEEP:
			angle = _pad_aim_angle
		var dist := reach
		if _lands_on_ground(ability):
			dist = reach * (clampf(rs.length(), 0.25, 1.0) if rs != Vector2.ZERO else 0.6)
		point = at + Vector2.from_angle(angle) * maxf(dist, 1.0)
	if ability.uses_hitbox():
		return point
	return Vector2(MoveState.tile_of(point))


## How far `ability` reaches (tiles).
static func _reach(ability: AbilityDef) -> float:
	if ability.uses_hitbox() and ability.hitbox.reach > 0.0:
		return ability.hitbox.reach
	return float(maxi(ability.max_range, 1))


## Ground areas and lobs land where you aim (so the stick sets how far); lines,
## cones and projectiles only need a direction.
static func _lands_on_ground(ability: AbilityDef) -> bool:
	if ability.uses_hitbox():
		return ability.hitbox.shape in [HitboxDef.Shape.CIRCLE, HitboxDef.Shape.LOB, HitboxDef.Shape.TILES,
				HitboxDef.Shape.LEAP, HitboxDef.Shape.BLINK]
	return ability.targeting == AbilityDef.TargetingMode.GROUND


## Who a targeted ability goes to: the chosen target if it suits the ability; else,
## for an enemy ability, the foe nearest where you aim (the cursor, or the
## controller's lock / stick) within its reach plus a little; for an ally ability, a
## friend near where you aim (else yourself, as Targeting.pick does).
func _target_for(hero: Hero, ability: AbilityDef) -> Actor:
	var chosen := session.get_actor(client.target_id) as Actor
	var enemy_ability := ability.target == AbilityDef.TargetType.ENEMY
	var ally_ability := ability.target in [AbilityDef.TargetType.ALLY, AbilityDef.TargetType.DEAD_ALLY]
	if chosen != null and ((enemy_ability and _is_foe(hero, chosen)) or (ally_ability and hero.is_ally_of(chosen))):
		return chosen
	if not (enemy_ability or ally_ability) or (view == null and mouse_override == null and not InputDevice.using_pad()):
		return chosen
	var t: float = session.render_time()
	var at := hero.move.position_at(t)
	var aim := pad_point(ability) if InputDevice.using_pad() else Iso.from_screen(world_mouse(),
			session.grid().height_at(hero.tile()) if session.grid().in_bounds(hero.tile()) else 0)
	var reach := _reach(ability) + 1.0
	var best: Actor = null # (the nearest to the aim)
	var best_d := INF
	for a in session.actors():
		var fits: bool = _is_foe(hero, a) if enemy_ability else (a is Hero and hero.is_ally_of(a) \
				and a.alive == (ability.target == AbilityDef.TargetType.ALLY) and a.id != hero.id)
		if not fits:
			continue
		var p: Vector2 = a.move.position_at(t)
		if p.distance_to(at) > reach:
			continue
		var d := p.distance_to(aim)
		if not enemy_ability and d > 1.5:
			continue # a heal goes to a friend only when you point at them
		if d < best_d:
			best = a
			best_d = d
	if best == null and enemy_ability:
		# Nobody near the aim: the enemy nearest the hero within reach (user, 2026-11-29:
		# Water Whip never needs a target picked by hand).
		for a in session.actors():
			if _is_foe(hero, a) and a.move.position_at(t).distance_to(at) <= reach 					and (best == null or a.move.position_at(t).distance_to(at) < best.move.position_at(t).distance_to(at)):
				best = a
	return best if best != null else chosen

# --- Element kits (2026-11-22, Hades style) ----------------------------------------
# What X / Y / A / B do comes from the hero's element kit (ElementKits): a tap, a
# hold (goes off by itself once held long enough: 2 s for weapons, 1 s for
# elements), a combo (presses in a row), or a charge (let go: the longer, the
# stronger). Heals and buffs on allies take two presses: the first picks an ally,
# the second casts. RT / Space switches modes (Water / Ice). A button the kit
# doesn't cover uses the wheel's own slot.

## Held buttons: slot -> {"entry", "start" (render time), "fired"}.
var _pressed := {}
## The combo in progress: {"slot", "step", "at"}.
var _combo := {}
## The ally choice's last steering direction (to move on each new push only).
var _ally_steer := Vector2.ZERO


## The kit's entry for button `slot` for the local hero ({} if none).
func kit_entry(slot: int) -> Dictionary:
	return ElementKits.entry(session.local_hero(), slot, client.kit_mode) if session != null else {}


## A button pressed (slot 0 X, 1 Y, 2 A, 3 B).
func press_button(slot: int) -> void:
	var hero: Hero = session.local_hero()
	var e := kit_entry(slot)
	if hero == null or e.is_empty():
		if hero != null and ElementKits.is_test_mode(hero, client.kit_mode):
			return # the test stance has no buttons: its grid is clicked (test_fire)
		use_slot(slot, InputActions.slot_action(slot))
		return
	if e.get("none", false):
		return # an empty button (Gale's Cross)
	# The second press of a heal or buff casts it on the chosen ally.
	if not client.ally_select.is_empty():
		if int(client.ally_select.slot) == slot:
			_cast_on_ally()
		else:
			end_ally_select()
		return
	if e.has("held") and e.has("tap"):
		# A tap, or held past tap_seconds the channel (Blaze's Triangle, 2026-11-30).
		_pressed[slot] = {"entry": e, "start": session.render_time(), "fired": false}
		return
	if e.has("held"):
		if not _ready_soon(e.held):
			# Still recharging: it flows the moment it can while the button is held.
			_pressed[slot] = {"entry": e, "start": session.render_time(), "fired": false}
			return
		_pressed[slot] = {"entry": e, "start": session.render_time(), "fired": true, "channel": e.held}
		kit_fire(e.held, e)
		return
	if e.has("combo") and not e.has("hold"):
		_combo_step(slot, e)
		return
	if e.has("hold") or e.has("charge") or e.has("grow"):
		_pressed[slot] = {"entry": e, "start": session.render_time(), "fired": false}
		return
	if e.has("tap"):
		kit_fire(e.tap, e)


## The next press of a button's combo (Punch, Punch, Kick): reset after
## ElementKits.combo_reset_seconds without a press.
func _combo_step(slot: int, e: Dictionary) -> void:
	if true:
		var combo: Array = e.combo
		var step := 0
		if int(_combo.get("slot", -1)) == slot and session.render_time() - float(_combo.at) <= ElementKits.combo_reset_seconds():
			step = (int(_combo.step) + 1) % combo.size()
		# A step that can't go yet (the pause after a full combo, 2026-12-05) doesn't
		# count, so the combo starts again from its first punch once it can.
		if not _ready_soon(combo[step]):
			_say_not_ready(combo[step])
			return
		_combo = {"slot": slot, "step": step, "at": session.render_time()}
		kit_fire(combo[step])


## A button let go: a quick tap is the tap; a held ability goes off at the size
## its area had grown to; a charge goes off with the time it was held.
func release_button(slot: int) -> void:
	var p: Dictionary = _pressed.get(slot, {})
	_pressed.erase(slot)
	_clear_hold_aim()
	if p.has("hold_sent"):
		# After whatever the release casts: the host ends the hold (a cast already has).
		_end_hold.call_deferred(p.hold_sent)
	if p.has("channel"):
		_end_channel(p.channel)
		return
	if p.is_empty() or p.fired:
		return
	var held: float = session.render_time() - float(p.start)
	if p.entry.has("charge"):
		kit_fire(p.entry.charge, p.entry, held)
		return
	var g := _growing(p)
	# A hold still recharging when let go: the button's tap goes instead, so the press
	# does something (2026-12-04); with no tap, the host says why.
	var hold_waits: bool = not g.is_empty() and not _ready_soon(g.ability) 			and (p.entry.has("tap") or p.entry.has("combo"))
	# A hold that must never become its tap (2026-12-06, user: holding for Weightless
	# set off Air Step's dash): held past a tap and still recharging, it only says so.
	# A hold shown whole (Weightless) goes off only once held its full time (2026-12-06,
	# user: a short hold set it off); let go before, nothing (a quick tap is still the tap).
	if not g.is_empty() and p.entry.get("hold_full", false):
		return
	if hold_waits and p.entry.get("hold_only", false):
		_say_not_ready(g.ability)
		return
	if not g.is_empty() and not hold_waits:
		kit_fire(g.ability, aimed(p.entry, "hold_aim", g.ability), 0.0, g.size)
	elif p.entry.has("tap"):
		kit_fire(p.entry.tap, aimed(p.entry, "tap_aim", p.entry.tap))
	elif p.entry.has("combo"):
		_combo_step(slot, p.entry) # a quick press of a combo with a hold (Fire's Square)
	elif p.entry.has("held"):
		_say_not_ready(p.entry.held) # a channel let go before it could flow


## What a held button is growing (2026-11-22): {"ability", "size" (share of the
## full area)}, or {} while it is still a tap. A hold grows once held past
## ElementKits.tap_seconds(), from hold_min_size to full at hold_seconds; a grow
## (Flame Dash) from its "min" as soon as it is pressed.
func _growing(p: Dictionary) -> Dictionary:
	var held: float = session.render_time() - float(p.start)
	var full := float(p.entry.get("seconds", ElementKits.hold_seconds(p.entry.weapon)))
	if p.entry.has("grow"):
		var lo := float(p.entry.get("min", ElementKits.hold_min_size()))
		return {"ability": p.entry.grow, "size": lerpf(lo, 1.0, clampf(held / full, 0.0, 1.0))}
	if p.entry.has("hold") and p.entry.has("min_hold"):
		# Held at least min_hold to go off at all, then growing to full at its "seconds"
		# (Tornado, 2026-12-06: 4 tiles at 1 s, its whole path 3 s later); let go before: the tap.
		var mh := float(p.entry.min_hold)
		if held < mh:
			return {}
		var tt := clampf((held - mh) / maxf(full - mh, 0.01), 0.0, 1.0)
		return {"ability": p.entry.hold, "size": lerpf(float(p.entry.get("min", ElementKits.hold_min_size())), 1.0, tt)}
	if p.entry.has("hold"):
		var tap := ElementKits.tap_seconds() if p.entry.has("tap") or p.entry.has("combo") else 0.0
		if held < tap:
			return {}
		var t := clampf((held - tap) / maxf(full - tap, 0.01), 0.0, 1.0)
		return {"ability": p.entry.hold, "size": lerpf(ElementKits.hold_min_size(), 1.0, t)}
	return {}


## Holds that reached full size go off by themselves; the others show their area
## growing, in red.
func _update_holds() -> void:
	if session == null:
		return
	var shown := false
	for slot in _pressed.keys():
		var p: Dictionary = _pressed[slot]
		_steer_channel(p)
		if p.fired:
			continue
		if p.entry.has("held") and (not p.entry.has("tap") \
				or session.render_time() - float(p.start) >= ElementKits.tap_seconds()):
			# Held past a tap: the channel flows until let go (Breath of Fire, 2026-11-30);
			# still recharging, it waits and flows the moment it can (2026-12-04).
			if not _ready_soon(p.entry.held):
				continue
			p.fired = true
			p.channel = p.entry.held
			p.sent = session.render_time()
			var e := aimed(p.entry, "held_aim", p.entry.held)
			if str(p.entry.get("held_aim", "")) == "enemy":
				e.steered = true
				p.locked = int(e.get("target_at", -1)) # it stays on that enemy (_steady_channel_aim)
				var at = e.get("aim_at")
				if at is Vector2 and (at as Vector2).distance_to(session.local_hero().move.pos) > 0.01:
					p.dir = ((at as Vector2) - session.local_hero().move.pos).normalized()
			kit_fire(p.entry.held, e)
			continue
		var held: float = session.render_time() - float(p.start)
		var full: AbilityDef = p.entry.get("hold", p.entry.get("grow"))
		if full != null and held >= float(p.entry.get("seconds", ElementKits.hold_seconds(p.entry.weapon))) \
				and _ready_soon(full):
			# Full size: it goes off. Still recharging, it stays at full size while held
			# and goes off the moment it can (2026-12-04, user: it was sent into its
			# cooldown, refused, and never went off once recharged).
			p.fired = true
			_clear_hold_aim()
			kit_fire(full, aimed(p.entry, "hold_aim", full))
			continue
		_send_hold(p)
		if not shown:
			shown = _show_hold_aim(p)
	if not shown:
		_clear_hold_aim()


## Earth holds and charges tell the host when they begin (earth bench, 2026-12-05),
## so every player sees them held: the windup, Earthquake's fan of cracks, Rock
## Throw's rock rising.
func _send_hold(p: Dictionary) -> void:
	if p.has("hold_sent") or session == null:
		return
	var ability: AbilityDef = p.entry.get("charge")
	if ability == null:
		var g := _growing(p)
		if g.is_empty():
			return
		ability = g.ability
	if ability == null or ability.tree != "Earth":
		return
	p.hold_sent = ability.id
	session.send_intent({"type": "hold", "ability": ability.id, "on": true})


func _end_hold(id: StringName) -> void:
	if session != null:
		session.send_intent({"type": "hold", "ability": id, "on": false})


## Red area of a held button: the shape it would cover if let go now.
func _show_hold_aim(p: Dictionary) -> bool:
	var hero: Hero = session.local_hero()
	if hero == null or not hero.alive or view == null:
		return false
	var ability: AbilityDef
	var point: Vector2
	if p.entry.has("charge"):
		ability = p.entry.charge
	else:
		var g := _growing(p)
		if g.is_empty():
			return false
		# A hold whose area doesn't grow shows it whole (Weightless, 2026-12-06).
		ability = g.ability if p.entry.get("hold_full", false) else (g.ability as AbilityDef).sized(g.size)
	if p.entry.get("hold_aim", "") != "":
		point = aim_point_for(hero, ability, str(p.entry.hold_aim))
	elif p.entry.get("forward", false):
		point = forward_point(hero, ability)
	else:
		point = _in_front_tile(hero, _front_distance(p.entry)) if p.entry.get("in_front", false) else point_for(ability)
	if p.entry.has("path"):
		# Shown as the area it travels over (2026-12-06, user: Tornado showed a small area
		# round the hero, Storm Front a circle): a copy with a rectangle hitbox, preview only.
		var hb := HitboxDef.new()
		hb.shape = HitboxDef.Shape.RECT
		hb.reach = float(p.entry.path.get("range", 10.0))
		hb.width = float(p.entry.path.get("width", 1.0))
		if p.entry.path.has("air"):
			# From the Air look's own numbers at the hero's Air Mastery (Storm Front's wall).
			var P := AirSettings.settings(StringName(p.entry.path.air), Mastery.total(hero, "Air", session.now()))
			hb.reach = (float(P.range) + 3.0) / AirField.CELLS_PER_TILE
			hb.width = float(P.width) / AirField.CELLS_PER_TILE
		var g := _growing(p)
		if not g.is_empty() and p.entry.has("min_hold"):
			hb.reach *= float(g.size) # the Tornado goes further the longer it is held
		ability = ability.duplicate()
		ability.hitbox = hb
	var pv := AimPreview.preview(session.grid(), session.rules(), session.actors(), hero, ability, point,
			null, session.now())
	if ability.id == &"F16" and view != null:
		# Inferno's rain falls while it is held (2026-12-01, user); it burns on release.
		view.fire.hold_inferno(hero.id, point, hero.move.ground_h, ability.block_circle,
				Mastery.total(hero, "Fire", session.now()))
	var helps := helps_allies(ability)
	client.aim = {"ability": ability, "tiles": pv.tiles, "point": point, "valid": true, "hold": true,
			"color": HOLD_HELP_COLOR if helps else HOLD_AIM_COLOR, "outline": pv.get("outline", PackedVector2Array()),
			"helps": helps, "charge": _hold_charge(p)}
	return true


## How far a held button has charged, 0 to 1 (1: it goes off now). The aim's
## "Charging fill" look (AimStyles) shows it.
func _hold_charge(p: Dictionary) -> float:
	var held: float = session.render_time() - float(p.start)
	var full := float(p.entry.get("seconds", ElementKits.hold_seconds(p.entry.get("weapon", false))))
	var from := float(p.entry.get("min_hold", 0.0))
	return clampf((held - from) / maxf(full - from, 0.01), 0.0, 1.0)


## The growing area of a held ability.
const HOLD_AIM_COLOR := Color(1.0, 0.15, 0.1, 0.45)
## The area of a held ability that only helps (2026-12-06, user: Weightless showed red).
const HOLD_HELP_COLOR := Color(0.2, 0.55, 1.0, 0.45)
## Abilities run by the Air rules that only help (no effects to read): Air Step's glide,
## Sky Dancer, Weightless.
const RULES_HELPERS := [&"A03", &"A19", &"A20"]


## True for an ability that only buffs, heals or shields (itself or allies): its held
## area is drawn blue, not red.
static func helps_allies(ability: AbilityDef) -> bool:
	if ability.id in RULES_HELPERS:
		return true
	if ability.gameplay_by_rules or ability.target == AbilityDef.TargetType.ENEMY or ability.effects.is_empty():
		return false
	for e in ability.effects:
		if not e.kind in [AbilityEffect.Kind.HEAL, AbilityEffect.Kind.BUFF, AbilityEffect.Kind.RESTORE_MANA,
				AbilityEffect.Kind.HEAL_OVER_TIME, AbilityEffect.Kind.SHIELD, AbilityEffect.Kind.RESURRECT]:
			return false
		if e.kind == AbilityEffect.Kind.BUFF and e.buff != null and e.buff.is_debuff:
			return false
	return true


func _clear_hold_aim() -> void:
	var hero: Hero = session.local_hero() if session != null else null
	if view != null and hero != null:
		view.fire.end_hold_inferno(hero.id)
	if client != null and client.aim.get("hold", false):
		client.aim = {}


## How far button `slot`'s hold has come (0..1), or -1 if it isn't being held
## toward something (the wheel draws it).
func hold_progress(slot: int) -> float:
	var p: Dictionary = _pressed.get(slot, {})
	if p.is_empty() or p.fired:
		return -1.0
	var held: float = session.render_time() - float(p.start)
	if p.entry.has("hold") or p.entry.has("grow"):
		return clampf(held / float(p.entry.get("seconds", ElementKits.hold_seconds(p.entry.weapon))), 0.0, 1.0)
	if p.entry.has("charge"):
		var a: AbilityDef = p.entry.charge
		var full := a.charge_seconds_per_level * maxf(a.charge_max_extra, 1)
		return clampf(held / full, 0.0, 1.0) if full > 0.0 else 1.0
	return -1.0


## The hold ability a held button will use (2026-12-04, shown on its square): its
## `hold`, or the channel of a tap + `held` button, once held past a tap; else null.
func held_ability(slot: int) -> AbilityDef:
	var p: Dictionary = _pressed.get(slot, {})
	if p.is_empty():
		return null
	var e: Dictionary = p.entry
	var second: AbilityDef = e.get("hold") if e.has("hold") else (e.get("held") if e.has("held") and e.has("tap") else null)
	if second == null:
		return null
	if p.has("channel"):
		return second
	if p.fired:
		return null
	var tap := ElementKits.tap_seconds() if e.has("tap") or e.has("combo") else 0.0
	return second if session.render_time() - float(p.start) >= tap else null


## The tile in front of the hero, the way it aims (in_front abilities).
func _in_front_tile(hero: Hero, distance := 1) -> Vector2:
	var facing := _sent_angle if absf(_sent_angle) <= PI else hero.aim_angle
	if InputDevice.using_pad() and InputDevice.right_stick() != Vector2.ZERO:
		facing = Mover.stick_to_grid(InputDevice.right_stick()).angle()
	elif not InputDevice.using_pad() and view != null:
		facing = mouse_angle(hero, world_mouse())
	return Vector2(MoveState.tile_of(hero.move.position_at(session.render_time()) + Vector2.from_angle(facing) * distance))


## Uses a kit ability: aimed where the hero aims (the cursor, or the controller's
## stick or lock), at the tile in front for in_front ones; heals and buffs on
## allies start the ally choice instead. `charge`: seconds the button was held.
func kit_fire(ability: AbilityDef, e: Dictionary = {}, charge := 0.0, size := 1.0) -> void:
	var hero: Hero = session.local_hero()
	if hero == null or not hero.alive:
		return
	if hero.find_ability(ability.id) == null:
		client.error("You haven't learned %s" % ability.display_name)
		return
	# Water Whip's button again while its water is out calls it back (water physics).
	if hero.water_out.get("ability", &"") == ability.id and call_water_back():
		return
	# A Water move out of its stance (the rope for Water, the hoop for Ice) takes the
	# stance first, as on the action bar: the next press casts (casts_from_hoop: the
	# host switches between rope and hoop itself and casts a moment later).
	if needs_stance(hero, ability) and not casts_from_hoop(hero, ability):
		enter_stance(ability.tree, ability.stance, ability.id)
		return
	# Input buffering for the kits too (2026-11-29: the Fire combo's kick, pressed
	# during the punch's global cooldown, was refused): pressed up to BUFFER_SECONDS
	# early, it waits and goes off by itself.
	if not _buffering:
		var wait := ready_in(hero, ability)
		if wait > 0.0 and wait <= BUFFER_SECONDS:
			_buffered = {"kit": true, "ability": ability, "e": e, "charge": charge, "size": size,
					"until": session.now() + wait + BUFFER_GRACE}
			return
	if ability.target in [AbilityDef.TargetType.ALLY, AbilityDef.TargetType.DEAD_ALLY] \
			and ability.targeting == AbilityDef.TargetingMode.TARGETED:
		# PT-18 (2026-12-09 playtest: Healing Touch froze the hero and never healed): a
		# heal that can't go says why instead of holding the hero still; alone, it goes
		# on yourself at once (there is nobody else to choose).
		var why := _ally_refusal(hero, ability)
		if why != "":
			client.error(why)
			return
		if ability.target == AbilityDef.TargetType.ALLY and ally_candidates().size() <= 1:
			session.send_intent({"type": "cast", "ability": ability.id, "target": hero.id})
			return
		_start_ally_select(ability, e)
		return
	var intent := {"type": "cast", "ability": ability.id, "target": -1}
	if ability.targeting == AbilityDef.TargetingMode.SELF or (ability.hitbox != null \
			and ability.hitbox.shape in [HitboxDef.Shape.NONE, HitboxDef.Shape.SELF_CIRCLE]):
		intent.target = hero.id
		if e.has("path"):
			intent.aim = point_for(ability) # Tornado goes along the path shown (2026-12-06)
	elif e.get("forward", false):
		intent.aim = forward_point(hero, ability.sized(size) if size < 1.0 else ability)
	elif e.get("in_front", false):
		intent.aim = _in_front_tile(hero, _front_distance(e))
	elif e.has("aim_at"):
		# Aimed for the player (2026-11-30): the nearest enemy, the way you walk, or you.
		intent.aim = e.aim_at
		if int(e.get("target_at", -1)) >= 0 and ability.targeting == AbilityDef.TargetingMode.TARGETED:
			intent.target = int(e.target_at)
	else:
		intent.aim = point_for(ability)
		var picked := _target_for(hero, ability)
		if picked != null and ability.targeting == AbilityDef.TargetingMode.TARGETED:
			intent.target = picked.id
		elif ability.targeting == AbilityDef.TargetingMode.TARGETED and ability.target == AbilityDef.TargetType.ENEMY 				and (not ability.uses_hitbox() or ability.hitbox.shape == HitboxDef.Shape.TARGETED) 				and not session.rules().action_combat:
			client.error("No enemy in reach") # (instant combat: the host whiffs it, 2026-12-01)
			return
	if charge > 0.0:
		intent.charge = charge
	if size < 1.0:
		intent.size = size
	if e.get("steered", false):
		intent.steered = true
	session.send_intent(intent)


## RT / Space: the next mode of the element (Water -> Ice -> Water). True if the
## element has modes to switch.
func switch_mode() -> bool:
	var hero: Hero = session.local_hero()
	var names := ElementKits.modes_of(hero)
	if names.size() < 2:
		return false
	client.kit_mode = (client.kit_mode + 1) % names.size()
	client.say("%s mode" % names[client.kit_mode])
	session.send_intent({"type": "pose", "mode": names[client.kit_mode]})
	if WorldSim.STANCE_TREES.has(String(hero.element).capitalize()) \
			and not ElementKits.is_test_mode(hero, client.kit_mode):
		# Water's modes are host stances (Water: the rope; Ice: the hoop, which needs
		# water enough or is refused, "Not enough water").
		enter_stance(String(hero.element).capitalize(), client.kit_mode + 1)
	_pressed.clear()
	_combo = {}
	return true


## A square of the test stance's grid clicked (2026-11-30): the ability goes off as
## from a kit button, aimed at the nearest enemy (the pointer is on the grid), else
## 3 tiles ahead. A heal or buff on allies: the first click chooses, the second casts.
## No early-press buffering: a press too early is refused with the reason.
const TEST_AIM_RANGE := 14.0
func test_fire(ability: AbilityDef) -> void:
	var hero: Hero = session.local_hero()
	if hero == null:
		return
	if not client.ally_select.is_empty():
		if client.ally_select.ability == ability:
			_cast_on_ally()
			return
		end_ally_select()
	var foe: Actor = null
	for a in session.actors():
		if _is_foe(hero, a) and a.move.pos.distance_to(hero.move.pos) <= TEST_AIM_RANGE \
				and (foe == null or a.move.pos.distance_to(hero.move.pos) < foe.move.pos.distance_to(hero.move.pos)):
			foe = a
	var at: Vector2 = foe.move.pos if foe != null else hero.move.pos + hero.facing_vector() * 3.0
	var keep: Variant = mouse_override
	mouse_override = Iso.to_screen(at, float(session.grid().height_at(MoveState.tile_of(at))))
	var was := _buffering
	_buffering = true
	kit_fire(ability, {})
	_buffering = was
	mouse_override = keep


# --- Aims chosen for the player (2026-11-30) -----------------------------------------
# A kit entry's tap_aim / hold_aim / held_aim: "enemy" aims at the nearest enemy within
# the ability's reach (+2 tiles), else the way the hero walks (else faces), as far as the
# ability reaches (up to 3 tiles for ground areas); "self" on the hero.

## `e` with the aim for its `key` filled in (aim_at, target_at), or `e` as it is.
func aimed(e: Dictionary, key: String, ability: AbilityDef) -> Dictionary:
	var kind := str(e.get(key, ""))
	var hero: Hero = session.local_hero()
	if kind == "" or hero == null:
		return e
	var out := e.duplicate()
	out.aim_at = aim_point_for(hero, ability, kind)
	var foe := _auto_enemy(hero, ability) if kind == "enemy" else null
	out.target_at = foe.id if foe != null else -1
	return out


func aim_point_for(hero: Hero, ability: AbilityDef, kind: String) -> Vector2:
	if kind == "self":
		return hero.move.pos
	var foe := _auto_enemy(hero, ability)
	if foe != null:
		return foe.move.pos
	var reach := float(ability.max_range)
	if ability.hitbox != null and ability.hitbox.reach > 0.0:
		reach = ability.hitbox.reach
	if ability.targeting == AbilityDef.TargetingMode.GROUND:
		reach = minf(reach, 3.0)
	return hero.move.pos + move_direction(hero) * maxf(reach, 1.0)


func _auto_enemy(hero: Hero, ability: AbilityDef) -> Actor:
	var reach := float(ability.max_range)
	if ability.hitbox != null and ability.hitbox.reach > 0.0:
		reach = maxf(reach, ability.hitbox.reach)
	var best: Actor = null
	for a in session.actors():
		if _is_foe(hero, a) and a.move.pos.distance_to(hero.move.pos) <= reach + 2.0 \
				and (best == null or a.move.pos.distance_to(hero.move.pos) < best.move.pos.distance_to(hero.move.pos)):
			best = a
	return best


## A kit channel while held: its aim follows the player's choice (Breath of Fire turns
## to the nearest enemy, or the way you walk), sent every CHANNEL_AIM_EVERY.
func _steer_channel(p: Dictionary) -> void:
	if not p.has("channel") or not p.has("sent"):
		return
	var ability: AbilityDef = p.channel
	if not ability.channel_follows_aim or session.render_time() - float(p.sent) < CHANNEL_AIM_EVERY:
		return
	var hero: Hero = session.local_hero()
	if hero == null or hero.casting.get("ability") != ability:
		return
	p.sent = session.render_time()
	var kind := str(p.entry.get("held_aim", ""))
	var point := _steady_channel_aim(p, hero, ability) if kind == "enemy" 			else (aim_point_for(hero, ability, kind) if kind != "" else mouse_point(ability))
	session.send_intent({"type": "channel_aim", "aim": point})


## Where a held channel aimed at enemies points now, without jumping about (2026-12-04,
## user: Breath of Fire turned elsewhere): it stays on the enemy it picked while that one
## lives within reach + 4 tiles; with none, it turns only the way the player walks, and
## otherwise keeps its way (it used to fall back to the hero's facing, which follows the mouse).
func _steady_channel_aim(p: Dictionary, hero: Hero, ability: AbilityDef) -> Vector2:
	var reach := maxf(float(ability.hitbox.reach) if ability.hitbox != null else float(ability.max_range), 1.0)
	var locked: Actor = null
	for a in session.actors():
		if a.id == int(p.get("locked", -1)):
			locked = a
	if locked == null or not locked.alive or locked.move.pos.distance_to(hero.move.pos) > reach + 4.0:
		locked = _auto_enemy(hero, ability)
		p.locked = locked.id if locked != null else -1
	var dir: Vector2
	if locked != null:
		dir = locked.move.pos - hero.move.pos
	elif _held != Vector2i.ZERO or _stick != Vector2.ZERO:
		dir = move_direction(hero)
	else:
		dir = p.get("dir", hero.facing_vector())
	if dir.length() < 0.01:
		dir = p.get("dir", hero.facing_vector())
	p.dir = dir.normalized()
	return locked.move.pos if locked != null else hero.move.pos + p.dir * reach


# --- Flight and passives (2026-11-30) -----------------------------------------------
# The flight button (L3 / Shift) toggles the element's flight (Fire: Jet Propulsion;
# user, 2026-11-30): a press takes off, the next press lands (a toggle ability: cast again
# while on, it turns off with its landing burst). The passives (Fire: Scorch / Overheat)
# are chosen one at a time.

func press_flight() -> void:
	var hero: Hero = session.local_hero()
	var f := ElementKits.flight(hero)
	if hero == null or f == null:
		return
	if hero.buffs.toggled(f, session.now()) != null:
		session.send_intent({"type": "cast", "ability": f.id, "target": hero.id}) # land
	else:
		kit_fire(f)


## Letting go of the flight button does nothing since it toggles (kept for the input path).
func release_flight() -> void:
	pass


## The next passive of the element (R3 / G), or `id` (a click under the wheel).
func next_passive(id: StringName = &"") -> void:
	var hero: Hero = session.local_hero()
	if hero == null:
		return
	var known: Array[StringName] = []
	for p in ElementKits.passives(hero.element):
		if hero.find_ability(p) != null:
			known.append(p)
	if known.is_empty():
		# No passives (Air): R3 / G is the element's ride too, like L3 / Shift (2026-12-01).
		if id == &"" and ElementKits.flight(hero) != null:
			press_flight()
		return
	if id == &"":
		var i := known.find(hero.passive)
		id = known[(i + 1) % known.size()]
	if not known.has(id):
		return
	session.send_intent({"type": "passive", "ability": id})
	client.say("Passive: %s" % ContentDB.abilities[id].display_name)


# --- The stance button (R / R1, 2026-11-28) ----------------------------------------
# A tap switches stance (the element's modes). Held past a tap, the current stance's
# ultimate starts its timing bar at once (2026-12-01, user): Space / R2 plays it while R1
# is still held, and the ultimate goes off as the hold fills (when the bar ends: the host
# waits for it, AbilityDef.ultimate). Let go before that: the bar stops, nothing is paid.

## Seconds the stance button must be held for the ultimate when it has no timing bar.
const STANCE_HOLD_SECONDS := 2.0
## The stance button held since (render time), while _stance_held.
var _stance_down := 0.0
var _stance_held := false
## The ultimate whose bar runs while the stance button is held (null: none yet).
var _ult_started: AbilityDef = null


func press_stance_button() -> void:
	var hero: Hero = session.local_hero()
	if hero == null or ElementKits.modes_of(hero).is_empty():
		client.error("You have no element stances")
		return
	_stance_down = session.render_time()
	_stance_held = true
	_ult_started = null


func release_stance_button() -> void:
	if not _stance_held:
		return
	_stance_held = false
	if _ult_started != null:
		# Let go before the hold filled: the ultimate's bar stops unpaid.
		var hero: Hero = session.local_hero()
		if hero != null and not hero.casting.is_empty() and hero.casting.get("ability") == _ult_started:
			session.send_intent({"type": "cancel_bar"})
		_ult_started = null
		return
	switch_mode()


## The whole hold: the tap, then the ultimate's bar (or STANCE_HOLD_SECONDS without one).
func stance_hold_seconds() -> float:
	var ult := ElementKits.ultimate(session.local_hero(), client.kit_mode) if session != null else null
	if ult != null and ult.timing_bar != null and session.rules().timing_bars_enabled:
		return ElementKits.tap_seconds() + ult.timing_bar.seconds
	return STANCE_HOLD_SECONDS


## Held past a tap: the ultimate starts (its bar runs while the button is held); the
## hold is over when it fills.
func _update_stance_button() -> void:
	if not _stance_held:
		return
	var held: float = session.render_time() - _stance_down
	var ult := ElementKits.ultimate(session.local_hero(), client.kit_mode)
	var with_bar: bool = ult != null and ult.timing_bar != null and session.rules().timing_bars_enabled
	if _ult_started == null and held >= (ElementKits.tap_seconds() if with_bar else STANCE_HOLD_SECONDS):
		if ult == null:
			_stance_held = false
			client.error("This stance has no ultimate yet")
			return
		_ult_started = ult
		kit_fire(ult, ElementKits.ultimate_entry(session.local_hero(), client.kit_mode))
	if _ult_started != null and held >= stance_hold_seconds():
		_stance_held = false # filled: the host casts it as the bar ends
		_ult_started = null


## How far the stance button's hold toward the ultimate has come (0..1), or -1.
func stance_progress() -> float:
	if not _stance_held:
		return -1.0
	return clampf((session.render_time() - _stance_down) / stance_hold_seconds(), 0.0, 1.0)


## Letting go of a held channel's button ends it (Fire Stream, Airflow, the drain).
func _end_channel(ability: AbilityDef) -> void:
	var hero: Hero = session.local_hero()
	if hero == null:
		return
	if _buffered.get("ability") == ability:
		_buffered = {} # buffered, not started yet: it never starts (it would flow unheld)
	var c = hero.casting.get("ability")
	if c is AbilityDef and (c as AbilityDef).id == ability.id:
		session.send_intent({"type": "cancel_cast"})


## A held leap's landing (Earth Leap, 2026-11-29): straight ahead the way the hero
## aims, as far as the hold has grown its reach (the sized ability).
func forward_point(hero: Hero, ability: AbilityDef) -> Vector2:
	var facing := _sent_angle if absf(_sent_angle) <= PI else hero.aim_angle
	if InputDevice.using_pad() and InputDevice.right_stick() != Vector2.ZERO:
		facing = Mover.stick_to_grid(InputDevice.right_stick()).angle()
	elif InputDevice.using_pad() and _stick != Vector2.ZERO:
		facing = Mover.stick_to_grid(_stick).angle()
	elif not InputDevice.using_pad() and view != null:
		facing = mouse_angle(hero, world_mouse())
	return hero.move.position_at(session.render_time()) + Vector2.from_angle(facing) * _reach(ability)


## How far in front an in_front ability lands (its kit entry's number; true = 1).
static func _front_distance(e: Dictionary) -> int:
	var v = e.get("in_front", false)
	return int(v) if (v is int or v is float) and float(v) >= 1.0 else 1


## The current mode's name ("Ice"), or "".
func mode_name() -> String:
	var hero: Hero = session.local_hero() if session != null else null
	var names := ElementKits.modes_of(hero)
	return names[clampi(client.kit_mode, 0, names.size() - 1)] if not names.is_empty() else ""


# --- Choosing an ally (heals and buffs) --------------------------------------------

func _start_ally_select(ability: AbilityDef, e: Dictionary) -> void:
	var hero: Hero = session.local_hero()
	var slot := -1
	for i in ActionBarModel.SLOT_COUNT:
		var k := kit_entry(i)
		if k.get("tap") == ability or k.get("hold") == ability:
			slot = i
	client.ally_select = {"slot": slot, "ability": ability, "at": session.render_time()}
	client.target_id = hero.id # starts on yourself
	_ally_steer = Vector2.ONE * 9.0 # a stick already pushed doesn't move it at once
	client.say("%s: choose an ally, then press again" % ability.display_name)
	# Over the hero too: the message log is off the screen (PT-18).
	client.bubble(hero.id, "Choose an ally, press again")


func end_ally_select() -> void:
	client.ally_select = {}


## Choosing an ally holds the hero still; after this long without the second press
## the choice is dropped, so the hero can never stay stuck (PT-18).
const ALLY_SELECT_SECONDS := 5.0


## Why a heal or buff on an ally can't go now ("" if it can): still recharging past
## the input buffer, too little mana, or no water in its Water stance (PT-18: the
## choice froze the hero, then the host refused the cast).
func _ally_refusal(hero: Hero, ability: AbilityDef) -> String:
	var wait := ready_in(hero, ability)
	if wait > BUFFER_SECONDS:
		return "%s: ready in %.1f s" % [ability.display_name, wait]
	if hero.mana + Cooldowns.EPSILON < ability.mana_cost:
		return "Not enough mana"
	if WaterBending.uses_stance_water(ability) and WaterBending.in_water_stance(hero) \
			and not WaterBending.has_enough(hero, ability):
		return "Not enough water"
	return ""


func _cast_on_ally() -> void:
	var ability: AbilityDef = client.ally_select.ability
	var hero: Hero = session.local_hero()
	var target := session.get_actor(client.target_id) as Actor
	if target == null or not hero.is_ally_of(target):
		target = hero
	end_ally_select()
	session.send_intent({"type": "cast", "ability": ability.id, "target": target.id})


## Allies the choice moves between: you and your party in the zone.
func ally_candidates() -> Array:
	var hero: Hero = session.local_hero()
	var out: Array = []
	for a in session.actors():
		if a is Hero and (a == hero or hero.is_ally_of(a)):
			out.append(a)
	return out


## A new push of the left stick or the arrows moves the choice to the ally nearest
## that way on screen.
func _steer_ally_select(dir: Vector2i, stick: Vector2) -> void:
	var push := Vector2(dir) if dir != Vector2i.ZERO else (stick if stick.length() > 0.6 else Vector2.ZERO)
	if push == Vector2.ZERO:
		_ally_steer = Vector2.ZERO
		return
	if _ally_steer != Vector2.ZERO:
		return # still the same push
	_ally_steer = push
	var current := session.get_actor(client.target_id) as Actor
	if current == null:
		current = session.local_hero()
	var want := Mover.stick_to_grid(push.normalized())
	var best: Actor = null
	var best_score := INF
	for a in ally_candidates():
		if a == current:
			continue
		var off: Vector2 = a.move.pos - current.move.pos
		if off.length() < 0.01 or off.normalized().dot(want) < 0.2:
			continue
		var score := off.length() * (2.0 - off.normalized().dot(want))
		if score < best_score:
			best = a
			best_score = score
	if best != null:
		client.target_id = best.id
