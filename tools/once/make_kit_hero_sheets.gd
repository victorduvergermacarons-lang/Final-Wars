extends SceneTree
## Hero sheets for the element kit moves and stances (2026-11-29, user: "wire the
## animations"), from the PL-01-1 drafts on the art-drafts branch (never merged).
## Run from the project root (GDScript: no Python on the user's machine):
##   godot --headless --path . -s res://tools/once/make_kit_hero_sheets.gd
##
## As make_hero_sheets.py's NEW_ANIMS: 9 frames of 48x48 per row, one row per facing
## (SW, SE, NW, NE, S, E, N, W), each facing's feet (midway between the soles, on the
## first frame) shifted by whole pixels onto FEET (24, 38).
##
## Most of these drafts exist only facing south-east (the art bot hasn't made their
## other directions yet). Until it does, missing rows are filled from that one: the
## right-hand facings (SE, E, S, NE, N) as drawn, the left-hand ones (SW, W, NW)
## mirrored. When the art bot adds a direction, running this again picks it up (the
## newest take of each facing wins). Frames are copied into art/heroes/PL-01/.

const F := 48
const FEET := Vector2i(24, 38)
const FACINGS := ["south-west", "south-east", "north-west", "north-east", "south", "east", "north", "west"]
const OUT := "res://assets/heroes/pl01/"
const DST := "art/heroes/"

const KIT_ANIMS := {
	"combustion_focus": "combustion-focus-brings-both-hands-up-be",
	"lightning_bend": "lightning-bending-two-fingers-trace-a-qu",
	"bend_channel": "bending-channel-holds-both-palms-forward",
	"bend_flight": "bending-flight-airborne-loop-the-body-le",
	"bend_breath": "bending-breath-inhales-deeply-with-the-c",
	"bend_dash": "bending-dash-crouches-and-bursts-forward",
	"bend_spin": "bending-spin-attack-spins-a-full-turn-wi",
	"bend_storm": "bending-storm-call-both-arms-circle-over",
	"bend_control": "bending-control-both-hands-clawed-and-tw",
	"bend_push": "bending-push-thrusts-both-open-palms-str",
	"bend_leap": "bending-leap-strike-jumps-forward-and-up",
	"bend_slam": "bending-overhead-slam-raises-both-arms-h",
	"bend_press": "bending-ground-press-crouches-and-presse",
	"bend_taunt": "bending-taunt-stomps-forward-with-the-ch",
	"bend_revive": "bending-revive-kneels-on-one-knee-and-sl",
	"bend_blessing": "bending-blessing-a-gentle-two-handed-ges",
	"scooter_ride": "air-scooter-ride-loop-of-crouching-and-b",
	# stance poses (the kits' modes)
	"fire_stance_2": "fire-stance-2-settles-into-a-firebending",
	"earth_stance_2": "earth-stance-2-plants-the-feet-and-slams",
	"water_stance_1": "water-stance-1-one-hand-draws-up-from-th",
	"water_stance_2": "water-stance-2-both-hands-trace-a-large-",
	"air_stance_1": "air-stance-1-light-hop-onto-the-balls-of",
	"air_stance_2": "air-stance-2-turns-once-on-the-spot-with",
}
const LEFT := ["south-west", "west", "north-west"]


func _init() -> void:
	var root := ProjectSettings.globalize_path("res://")
	var listing: Array = []
	OS.execute("git", ["-C", root, "ls-tree", "-r", "--name-only", "origin/art-drafts", "art/PL-01/"], listing)
	var re := RegEx.create_from_string("^PL-01-1\\+(?<slug>[^@_]+)(?:@(?<facing>[a-z-]+))?_(?<date>\\d{4}-\\d{2}-\\d{2})_(?<n>\\d+)\\.png$")
	var takes := {} # slug -> facing -> date -> [[n, path]]
	for f in String(listing[0]).split("\n", false):
		var m := re.search(f.get_file())
		if m == null or not KIT_ANIMS.values().has(m.get_string("slug")):
			continue
		var facing := m.get_string("facing") if m.get_string("facing") != "" else "south-east"
		var by_date: Dictionary = takes.get_or_add(m.get_string("slug"), {}).get_or_add(facing, {})
		by_date.get_or_add(m.get_string("date"), []).append([m.get_string("n").to_int(), f])
	var copied := 0
	for name in KIT_ANIMS:
		var slug: String = KIT_ANIMS[name]
		var have: Dictionary = takes.get(slug, {})
		if not have.has("south-east"):
			push_error("%s: no south-east frames on art-drafts" % slug)
			quit(1)
			return
		var frames_of := {} # facing -> [Image] (9)
		for facing in have:
			var by_date: Dictionary = have[facing]
			var dates := by_date.keys()
			dates.sort()
			var list: Array = by_date[dates[-1]]
			list.sort_custom(func(a, b): return a[0] < b[0])
			var imgs: Array[Image] = []
			for e in list:
				var dst := root.path_join(DST + String(e[1]).trim_prefix("art/"))
				if not FileAccess.file_exists(dst):
					DirAccess.make_dir_recursive_absolute(dst.get_base_dir())
					var out := []
					OS.execute("cmd", ["/c", "git -C \"%s\" show origin/art-drafts:%s > \"%s\"" % [root, e[1], dst]], out)
					copied += 1
				var img := Image.load_from_file(dst)
				img.convert(Image.FORMAT_RGBA8)
				imgs.append(img)
			if imgs.size() != 9:
				push_error("%s %s: %d frames, expected 9" % [slug, facing, imgs.size()])
				quit(1)
				return
			frames_of[facing] = imgs
		var sheet := Image.create_empty(9 * F, FACINGS.size() * F, false, Image.FORMAT_RGBA8)
		var notes := []
		for row in FACINGS.size():
			var facing: String = FACINGS[row]
			var src := facing if frames_of.has(facing) else "south-east"
			var mirror := src != facing and LEFT.has(facing)
			var imgs: Array = []
			for img: Image in frames_of[src]:
				var c := img.duplicate() as Image
				if mirror:
					c.flip_x()
				imgs.append(c)
			var feet := feet_point(imgs[0])
			var shift := Vector2i(roundi(FEET.x - feet.x), roundi(FEET.y - feet.y))
			notes.append(facing + ("" if src == facing else ("<~se" if mirror else "<se")))
			for i in imgs.size():
				# only the part that stays inside its own cell
				var from := Rect2i(maxi(-shift.x, 0), maxi(-shift.y, 0), F - absi(shift.x), F - absi(shift.y))
				sheet.blend_rect(imgs[i], from, Vector2i(i * F, row * F) + from.position + shift)
		sheet.save_png(ProjectSettings.globalize_path(OUT + name + ".png"))
		print("  %-16s %s" % [name, " ".join(notes)])
	print("copied %d frames from art-drafts" % copied)
	quit(0)


## Midway between the two soles on `img` (as make_hero_sheets.py's feet_point): the two
## largest blobs within 4 rows of the lowest row with a run of 3+ opaque pixels.
static func feet_point(img: Image) -> Vector2:
	var opaque := func(x: int, y: int) -> bool: return img.get_pixel(x, y).a > 0.5
	var bottom := -1
	for y in range(F - 1, -1, -1):
		var run := 0
		for x in F:
			run = run + 1 if opaque.call(x, y) else 0
			if run >= 3:
				bottom = y
				break
		if bottom >= 0:
			break
	if bottom < 0:
		return Vector2(FEET)
	var low := {}
	for y in range(bottom - 4, bottom + 1):
		for x in F:
			if opaque.call(x, y):
				low[Vector2i(x, y)] = true
	var seen := {}
	var blobs: Array = []
	var keys := low.keys()
	keys.sort()
	for p in keys:
		if seen.has(p):
			continue
		var stack: Array = [p]
		var blob: Array = []
		seen[p] = true
		while not stack.is_empty():
			var q: Vector2i = stack.pop_back()
			blob.append(q)
			for dx in [-1, 0, 1]:
				for dy in [-1, 0, 1]:
					var n := q + Vector2i(dx, dy)
					if low.has(n) and not seen.has(n):
						seen[n] = true
						stack.append(n)
		blobs.append(blob)
	blobs.sort_custom(func(a, b): return a.size() > b.size())
	var soles: Array = []
	for blob in blobs.slice(0, 2):
		var sole := -1
		for q in blob:
			sole = maxi(sole, q.y)
		var xs: Array = blob.filter(func(q): return q.y == sole).map(func(q): return q.x)
		soles.append(Vector2((xs.min() + xs.max()) / 2.0, sole))
	if soles.size() == 1:
		return soles[0]
	return (soles[0] + soles[1]) / 2.0
