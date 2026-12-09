class_name CreatureArtDef
extends Resource
## Animated sprite art for a creature: one sheet per animation, frames of
## `frame_size` in a row, one row per facing (see `rows`). Frame counts come from
## the sheet widths. The view builds a SpriteFrames from this ("<anim>_<dir>",
## e.g. "bite_sw"); the numbers here (frame rates, the hit frame) also set the
## timing of the creature's attacks, so damage lands on the right frame.

## Facing directions in screen terms; grid up = NE, right = SE, down = SW, left = NW.
const DIRECTIONS := ["sw", "se", "nw", "ne"]

## Animation name -> sprite sheet (idle, run, bite, howl, death...).
@export var sheets: Dictionary = {}
## The same sheets without shadow (and effects): the hit flash whitens these, so
## the flash covers the body but not its shadow. Optional.
@export var flash_sheets: Dictionary = {}
@export var frame_size: Vector2i = Vector2i(64, 64)
## Which facing each sheet row shows, top row first.
@export var rows: PackedStringArray = PackedStringArray(["sw", "se", "nw", "ne"])
## The point in a frame (pixels from its top-left) that stands on the tile centre.
@export var feet: Vector2 = Vector2(32, 46)
## The top of the creature's head in a frame (where its name and health bar go).
@export var head_y: float = 18.0
## Frames per second per animation. "run" is not listed: it plays
## `run_frames_per_tile` frames per tile walked, at whatever speed the walk takes,
## so the paws keep pace with the ground (match it to how far a planted paw
## travels per frame; the cycle may span several tiles).
@export var fps: Dictionary = {"idle": 6.0, "bite": 30.0, "howl": 10.0, "death": 10.0}
@export var run_frames_per_tile: int = 4
## Optional, per facing (a `rows` name): art pixels the body moves on screen per
## run frame, measured from the planted foot. When set, the run cycle follows
## the distance walked on screen (MoveState.screen_odometer) instead of tiles, so
## the feet match the ground whichever way it walks (the hero: walking up the
## screen covers half the pixels of walking across it). Art with a walk and a run
## can key it by animation first: {"walk": {facing: px}, "run": {...}}.
@export var run_px_per_frame: Dictionary = {}
## Facings drawn as another facing's row, flipped left to right: animation ->
## {facing: source facing}. The hero's getting-hit animation: west shows east and
## north-west shows north-east, mirrored (2026-11-19; the drawn W and NW rows looked
## wrong). Same frames, same timing; the flip is about the feet point, so anything
## drawn in the frames (and the body's offset) lands on the mirrored side.
@export var mirror_rows: Dictionary = {}
## Animations that loop (others play once and hold their last frame).
@export var looping: PackedStringArray = PackedStringArray(["idle", "run"])
## Heroes: an animation looping while a buff lasts, by buff id (2026-11-29: Jet
## Propulsion's flight, the Air Scooter ride). Abilities and getting hit still show.
@export var buff_anims: Dictionary = {}
## Ability id -> [animation, hit frame]: the ability winds up for exactly
## hit frame / fps seconds, so its effect lands on that frame. A hit frame of -1
## means the whole animation (e.g. a howl that calls the pack when it ends).
@export var timed_abilities: Dictionary = {}
## Heroes: ability id -> its own animation, as [animation, weapon tree] (Slash ->
## sword_slash while a Sword is in hand) or, since 2026-11-21, a Dictionary:
##   "anim": played when it goes off, from frame "strike" (the hit lands on the
##     strike frame), or from frame 0 when "from_start" (its release delay waits
##     for the strike: Rock Throw's rock leaves on earth_punch's strike frame);
##   "weapon": the weapon tree it needs in hand ("" = none);
##   "strike": its strike frame (0-based);
##   while its cast or timing bar runs: "windup" once, then "loop" (Rock Throw:
##     earth_root, then earth_hold), or without them the frames before "strike",
##     holding the last (Fire Kick's wind-up);
##   "holds" (earth bench, 2026-12-05): [{"frame", "from", "to"}]: the windup stops
##     on that frame from `from` to `to` seconds into it, then carries on (Earthquake:
##     earth_root's frame 4 from 0.32 to 0.63 s; `held_frame`);
##   "contact": the frame the ability touches the world (an event: its hit, its
##     heave), played from frame 0; its release delay waits for it (`strike_seconds`);
##   "contact_at": when it goes off, the animation is timed so its contact frame
##     shows this many seconds later (Seismic Blast's slam, 1 s into the rumble).
## The windup and loop also play while the hero holds the ability's button (a
## hold or a charge: Hero.anim "hold", from the host's `hold` intents).
## Any other ability, or one whose weapon isn't in hand, plays "cast".
@export var ability_anims: Dictionary = {}
## Frames still played after an attack's hit frame, during which it stays put.
@export var recovery_frames: Dictionary = {"bite": 2}
## The corpse lies this long after the death animation ends, then fades out.
@export var corpse_seconds: float = 4.0
@export var fade_seconds: float = 1.0
## The sprite flashes white this long when the creature takes damage.
@export var flash_seconds: float = 0.1

@export_group("Missing animations (fallbacks)")
## Used only while the sheet they stand in for is missing, so real sheets drop in
## later by adding them (plus `timed_abilities` for an attack) with no code change.
## No attack sheet for an ability it uses (not in `timed_abilities`): during the
## wind-up it holds the last frame of `fallback_attack_anim`, then lunges this many
## art pixels toward its facing on the hit and back over `fallback_lunge_seconds`.
@export var fallback_attack_anim: String = "run"
@export var fallback_lunge_px: float = 6.0
@export var fallback_lunge_seconds: float = 0.2
## No "death" sheet: it holds idle's first frame and tips over onto its side over
## this many seconds, lies `corpse_seconds`, then fades over `fade_seconds`.
@export var fallback_death_tip_seconds: float = 0.35

## Looks a buff can give (BuffDef.look) -> creature_recolor.gdshader parameters
## ("dark_color", "mid_color", "light_color", "strength", "keep_saturation_above",
## "center", "contrast"): the sheets are baked once through the shader with them
## and drawn instead while the buff lasts (Stone Skin's grey stone).
@export var looks: Dictionary = {}
## Heroes: what plays on entering a bending stance (stance rework), by "<Tree>:<n>":
## an animation name, or [first, then] (then holds `stance_hold_seconds`). Missing:
## `stance_anim_default` ("cast"). The approved stance-entry animations drop in here.
@export var stance_anims: Dictionary = {}
@export var stance_anim_default: String = "cast"
@export var stance_hold_seconds: float = 0.6
## Heroes: what shows while a bending stance is held, by "<Tree>:<n>": an effect id
## (FxDef: a still with code motion, drawn around the hero) or "look:<name>" (one of
## `looks`, e.g. "look:stone_50": the body half stone from the feet up). Missing: a
## faint ring in the element's colour (the art isn't approved yet).
@export var stance_looks: Dictionary = {}
## Heroes: where the hand is on an animation's strike frame, per facing (art px
## from the feet, x right, y up), measured on the sheets (stance rework phase 4):
## the furthest opaque pixel toward the facing in the body band. South and north
## can't be told from the body there, so they are midway between their diagonals.
## Ribbons start here; animations not listed use "water_whip".
@export var hand_points: Dictionary = {}
## Heroes: body anchors per animation, facing and frame (right_hand, left_hand, feet,
## head, body_centre), written by tools/hand_anchors.py from hand-marked pixels (or
## its best guess): {"anchors": {name: {anim: {dir: [[x, y] per frame]}, "default":
## [x, y]}}}, art px from the feet, x right, y up. The game reads only this file.
@export_file("*.json") var anchors_path: String = ""

@export_group("Recolour")
## Recolours the sheets with view/shaders/creature_recolor.gdshader (e.g. the
## Sunscale Drake's mauve art shown gold and crimson). Flash sheets aren't
## recoloured (they flash white anyway).
@export var recolor: bool = false
@export var recolor_dark: Color = Color(0.22, 0.03, 0.06)
@export var recolor_mid: Color = Color(0.72, 0.13, 0.10)
@export var recolor_light: Color = Color(1.0, 0.80, 0.32)
## 0 = original colours, 1 = fully recoloured.
@export_range(0.0, 1.0) var recolor_strength: float = 1.0
## Pixels at least this saturated keep their colour (flames, eyes).
@export var recolor_keep_saturation: float = 0.45
## Brightness that maps to the mid colour, and how much the gradient is stretched.
@export var recolor_center: float = 0.4
@export var recolor_contrast: float = 1.8


## The shader parameters for the recolour (see creature_recolor.gdshader).
func recolor_params() -> Dictionary:
	return {"dark_color": recolor_dark, "mid_color": recolor_mid, "light_color": recolor_light,
			"strength": recolor_strength, "keep_saturation_above": recolor_keep_saturation,
			"center": recolor_center, "contrast": recolor_contrast}


func frame_count(anim: String) -> int:
	var tex: Texture2D = sheets.get(anim)
	return tex.get_width() / frame_size.x if tex != null else 0


func anim_fps(anim: String) -> float:
	return float(fps.get(anim, 8.0))


## `ability_id`'s entry in ability_anims as a Dictionary ({} if none): "anim",
## "weapon", "strike", "windup", "loop", "from_start".
func ability_anim(ability_id: StringName) -> Dictionary:
	var e = ability_anims.get(ability_id)
	if e is Array and e.size() == 2:
		return {"anim": str(e[0]), "weapon": str(e[1]), "strike": 0, "windup": "", "loop": "", "from_start": false,
				"holds": [], "contact": -1, "contact_at": -1.0}
	if e is Dictionary:
		return {"anim": str(e.get("anim", "")), "weapon": str(e.get("weapon", "")), "strike": int(e.get("strike", 0)),
				"windup": str(e.get("windup", "")), "loop": str(e.get("loop", "")),
				"from_start": bool(e.get("from_start", false)), "launch": e.get("launch", {}),
				"spin": float(e.get("spin", 0.0)),
				"hand_behind": e.get("hand_behind", []),
				"holds": e.get("holds", []), "contact": int(e.get("contact", -1)),
				"contact_at": float(e.get("contact_at", -1.0))}
	return {}


## Seconds from the start of `ability_id`'s animation to its strike frame (0: none).
## With a contact frame (earth bench, 2026-12-05), the moment the ability's
## animation reaches it after it goes off: `contact_at` if set, else the contact
## frame's time played from the animation's first frame.
func strike_seconds(ability_id: StringName) -> float:
	var e := ability_anim(ability_id)
	if e.is_empty() or not sheets.has(e.anim):
		return 0.0
	if e.contact >= 0:
		return e.contact_at if e.contact_at >= 0.0 else e.contact / anim_fps(e.anim)
	if e.strike <= 0:
		return 0.0
	return e.strike / anim_fps(e.anim)


## The frame of `anim` played `since` seconds from its start, with `holds`
## ([{frame, from, to}] in seconds): it stops on `frame` from `from` to `to`
## (getting there sooner holds it there; later, it jumps to it), then carries on
## from that frame. `loop`: wraps (else stops on its last frame).
func held_frame(anim: String, since: float, holds: Array, loop := false) -> int:
	var fps_a := anim_fps(anim)
	var n := maxi(frame_count(anim), 1)
	var t := maxf(since, 0.0)
	var f := floori(t * fps_a + 0.0001)
	for h in holds:
		var hf := int(h.frame)
		var a := float(h.from)
		var b := float(h.to)
		if t < a:
			f = mini(f, hf)
			break
		if t <= b:
			f = hf
			break
		f = hf + floori((t - b) * fps_a + 0.0001)
	if loop:
		return f % n
	return clampi(f, 0, n - 1)


## Seconds the whole animation takes (one cycle for loops).
## The stance-entry animation for `tree`'s stance `n`: [anim] or [first, then],
## only names this art has.
func stance_anim(tree: String, n: int) -> Array:
	var e = stance_anims.get("%s:%d" % [tree, n], stance_anim_default)
	var names: Array = e if e is Array else [e]
	return names.filter(func(a): return sheets.has(str(a)))


## The hand point for `anim` facing `dir` (see `hand_points`; Vector2.ZERO: none).
func hand_point(anim: String, dir: String) -> Vector2:
	var set: Dictionary = hand_points.get(anim, hand_points.get("water_whip", {}))
	return set.get(dir, Vector2.ZERO)


var _anchors_doc = null


## Where body anchor `name` is on `anim`'s `frame` facing `dir` (art px from the
## feet, x right, y up; see `anchors_path`), or null when nothing is known. Frames
## past the list use its last; a missing facing or animation the anchor's "default".
## The right hand falls back to `hand_points` (the strike frame's).
func anchor(name: String, anim: String, dir: String, frame: int) -> Variant:
	if _anchors_doc == null:
		_anchors_doc = {}
		if anchors_path != "" and FileAccess.file_exists(anchors_path):
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(anchors_path))
			if parsed is Dictionary:
				_anchors_doc = parsed.get("anchors", {})
	var set: Dictionary = _anchors_doc.get(name, {})
	var rows: Dictionary = set.get(anim, {})
	var list: Array = rows.get(dir, [])
	if not list.is_empty():
		var p = list[clampi(frame, 0, list.size() - 1)]
		if p is Array and p.size() == 2:
			return Vector2(float(p[0]), float(p[1]))
	if set.has("default"):
		return Vector2(float(set.default[0]), float(set.default[1]))
	if name == "right_hand" and hand_points.has(anim):
		return hand_point(anim, dir)
	return null


## A hero ability's launch frame facing `dir` (0-based): its effect shows from this
## frame on (`ability_anims` "launch": a frame, or {dir: frame, "default": frame});
## -1 when not set.
func launch_frame(ability_id: StringName, dir: String) -> int:
	var l = ability_anim(ability_id).get("launch", {})
	if l is Dictionary:
		return int(l.get(dir, l.get("default", -1)))
	return int(l)


## Whether a hero ability's hand is behind the body facing `dir` (`ability_anims`
## "hand_behind"): what comes out of it is drawn behind the hero.
func hand_behind(ability_id: StringName, dir: String) -> bool:
	return dir in ability_anim(ability_id).get("hand_behind", [])


## What `tree`'s stance `n` shows (see `stance_looks`): an effect id, "look:<name>",
## "none" (nothing: Earth's stance look is the Stone Skin shell, earth bench), or ""
## (the faint ring).
func stance_look(tree: String, n: int) -> String:
	return str(stance_looks.get("%s:%d" % [tree, n], ""))


func duration(anim: String) -> float:
	return frame_count(anim) / anim_fps(anim)


## The wind-up an ability needs so its effect lands on its hit frame (-1 if the
## ability isn't timed by this art).
func windup_for(ability_id: StringName) -> float:
	if not timed_abilities.has(ability_id):
		return -1.0
	var entry: Array = timed_abilities[ability_id]
	var anim := str(entry[0])
	var hit := int(entry[1])
	if hit < 0:
		return duration(anim)
	return hit / anim_fps(anim)


## Seconds the death takes before the corpse lies still (the death animation, or
## the tip-over fallback).
func death_length() -> float:
	return duration("death") if sheets.has("death") else fallback_death_tip_seconds


## Seconds from death until the corpse has faded away.
func corpse_total() -> float:
	return death_length() + corpse_seconds + fade_seconds


## Seconds after the hit frame the creature stays busy (recovery frames).
func recovery_for(ability_id: StringName) -> float:
	if not timed_abilities.has(ability_id):
		return 0.0
	var anim := str(timed_abilities[ability_id][0])
	return int(recovery_frames.get(anim, 0)) / anim_fps(anim)


## A SpriteFrames with "<anim>_<dir>" animations cut from the sheets (or from
## another set laid out the same way, like `flash_sheets`).
func build_sprite_frames(from: Dictionary = {}) -> SpriteFrames:
	var source: Dictionary = from if not from.is_empty() else sheets
	var sf := SpriteFrames.new()
	sf.remove_animation(&"default")
	for anim in source:
		var tex: Texture2D = source[anim]
		for r in rows.size():
			var name := StringName("%s_%s" % [anim, rows[r]])
			sf.add_animation(name)
			sf.set_animation_speed(name, anim_fps(anim))
			sf.set_animation_loop(name, looping.has(anim))
			for c in frame_count(anim):
				var at := AtlasTexture.new()
				at.atlas = tex
				at.region = Rect2(Vector2(c * frame_size.x, r * frame_size.y), Vector2(frame_size))
				sf.add_frame(name, at)
	return sf


## Applies `mirror_rows` to a pick ({"anim", "dir", ...}): the source row and
## "flip": true when that facing is drawn mirrored.
func mirrored(pick: Dictionary) -> Dictionary:
	var m: Dictionary = mirror_rows.get(pick.get("anim", ""), {})
	if m.has(pick.get("dir", "")):
		pick.dir = m[pick.dir]
		pick.flip = true
	return pick


## The run frame after walking `move` (MoveState) facing `dir`. A walk listed in
## `fps` ("run" / "walk", the Critters pack) plays by time at that rate instead.
func run_frame(move: MoveState, dir: String, anim: String = "run", t: float = 0.0) -> int:
	var n := maxi(frame_count(anim), 1)
	if fps.has(anim):
		return int(t * anim_fps(anim)) % n
	# Per facing, or per animation then facing (the bear walks and runs by stride).
	var per = run_px_per_frame.get(anim, run_px_per_frame)
	var px := float(per.get(dir, 0.0)) if per is Dictionary else 0.0
	if px > 0.0:
		return int(move.screen_odometer / px) % n
	return int(move.odometer * run_frames_per_tile) % n


## Art with 8 rows (the hero): the screen facing for a grid-space angle, in eight
## equal slices of 45° (grid axes are the diagonal views, grid diagonals the
## straight ones: screen up is grid (-1, -1)). Otherwise the 4-way facing.
func direction_for_angle(angle: float, facing: Vector2i) -> String:
	if rows.size() < 8:
		return direction_for(facing)
	var k := posmod(roundi(angle / (PI / 4.0)), 8)
	return ["se", "s", "sw", "w", "nw", "n", "ne", "e"][k]


## The screen facing for a grid facing (4-way).
static func direction_for(facing: Vector2i) -> String:
	match facing:
		Vector2i(0, -1):
			return "ne"
		Vector2i(1, 0):
			return "se"
		Vector2i(-1, 0):
			return "nw"
	return "sw"
