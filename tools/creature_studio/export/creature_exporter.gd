class_name CreatureExporter
extends RefCounted
## Bakes a creature's rig into the game's files, and checks them:
##   assets/creatures/<id>/v2/<id>-<anim>.png      sheets, 8 rows (sw se nw ne s e n w)
##   assets/creatures/<id>/v2/no_shadow/...         the same without the shadow (hit flash)
##   assets/creatures/<id>/v2/<id>.json             metadata + anchors (hero anchors' format)
##   art/creatures/<id>/<id>.aseprite               for hand corrections (a layer per facing, a tag per animation)
##   art/creatures/<id>/edits/                      hand-corrected frames, laid over every export
##   docs/creature-animations/<id>/                 contact sheet and GIFs for review
## Same rig, same pixels: nothing here is random.

const ASSET_ROOT := "res://assets/creatures/"
const ART_ROOT := "res://art/creatures/"
const DOC_ROOT := "res://docs/creature-animations/"
const GROUND_TILE := "res://assets/tiles/iso_basic/tile_022.png"
const BG := Color(0.55, 0.62, 0.45)

var id: String
var rig: CreatureRigData
var animator: RigAnimator
var renderer: RigRenderer
var log_lines := PackedStringArray()
var variant := ""


func _init(creature_id: String, palette_variant := "") -> void:
	id = creature_id
	variant = palette_variant
	rig = CreatureRigData.load_id(creature_id)
	if rig == null:
		return
	animator = RigAnimator.new(rig)
	renderer = RigRenderer.new(rig, animator)
	if variant != "":
		renderer.set_variant(variant)


func ok() -> bool:
	return rig != null


## The file stem: "wolf", or "wolf_iron" for a palette variant.
func stem() -> String:
	return id if variant == "" else "%s_%s" % [id, variant]


func asset_dir() -> String:
	return ASSET_ROOT + id + "/v2/"


# --- Baking ----------------------------------------------------------------------

## Every frame of every animation in every facing:
## {anim: {dir: [{"image", "body", "anchors", "contacts", "joints"}]}}
func bake(only_anims: PackedStringArray = PackedStringArray()) -> Dictionary:
	var out := {}
	for a in rig.animation_names():
		if not only_anims.is_empty() and not only_anims.has(a):
			continue
		var per_dir := {}
		var n := rig.frame_count(a)
		var poses: Array = []
		for i in n:
			poses.append(animator.frame_pose(a, i))
		for d in RigRenderer.ROW_ORDER:
			var frames: Array = []
			for i in n:
				var pose: RigPose = poses[i]
				var r := renderer.render(pose, d, pose.blink)
				r["contacts"] = pose.contacts.duplicate()
				frames.append(r)
			per_dir[d] = frames
		out[a] = per_dir
	return out


## Lays hand-corrected frames (art/creatures/<id>/edits) over a bake. Returns the
## frames whose rig output changed since they were corrected.
func apply_edits(baked: Dictionary) -> PackedStringArray:
	var stale := PackedStringArray()
	if variant != "":
		return stale # hand edits are drawn in the base colours: palette variants don't take them
	var man := _edit_manifest()
	for key in man:
		var e: Dictionary = man[key]
		var a := str(e.anim)
		var d := str(e.dir)
		var i := int(e.frame)
		if not baked.has(a) or not baked[a].has(d) or i >= (baked[a][d] as Array).size():
			continue
		var fr: Dictionary = baked[a][d][i]
		var generated := _hash_image(fr.image)
		if str(e.get("base", "")) != generated:
			stale.append(str(key))
		var img := CreatureRigData.load_png(ProjectSettings.globalize_path(edits_dir() + str(e.file)))
		if img == null:
			continue
		fr.image = img
		fr.body = body_of(img)
		fr["edited"] = true
	return stale


func edits_dir() -> String:
	return ART_ROOT + id + "/edits/"


func _edit_manifest() -> Dictionary:
	var p := edits_dir() + "edits.json"
	if not FileAccess.file_exists(p):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(p))
	return d if d is Dictionary else {}


## The body of a frame: its pixels without the semi-transparent shadow.
static func body_of(img: Image) -> Image:
	var b := img.duplicate() as Image
	for y in b.get_height():
		for x in b.get_width():
			if b.get_pixel(x, y).a < 0.99:
				b.set_pixel(x, y, Color(0, 0, 0, 0))
	return b


# --- Writing -----------------------------------------------------------------------

## Bakes and writes everything. Returns problems found (empty = fine).
func export_all(write_reviews := true) -> PackedStringArray:
	var baked := bake()
	var stale := apply_edits(baked)
	for s in stale:
		log_lines.append("Edited frame %s: the rig's output changed since it was corrected; check it." % s)
	var problems := check(baked)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(asset_dir() + "no_shadow"))
	for a in baked:
		var sheet := sheet_image(baked, a, "image")
		var body := sheet_image(baked, a, "body")
		sheet.save_png(asset_dir() + "%s-%s.png" % [stem(), a])
		body.save_png(asset_dir() + "no_shadow/%s-%s.png" % [stem(), a])
	var meta := metadata(baked)
	var f := FileAccess.open(asset_dir() + stem() + ".json", FileAccess.WRITE)
	f.store_string(JSON.stringify(meta, "\t", false) + "\n")
	f.close()
	write_art_def(meta)
	if variant == "":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ART_ROOT + id))
		var ase := aseprite(baked)
		ase.save(ART_ROOT + id + "/" + id + ".aseprite")
	if write_reviews:
		write_review_files(baked)
	log_lines.append("%s: %d animations, %d frames per facing, hash %s" % [stem(), baked.size(), _frame_total(baked), meta.hash.substr(0, 12)])
	return problems


func _frame_total(baked: Dictionary) -> int:
	var n := 0
	for a in baked:
		n += (baked[a]["se"] as Array).size()
	return n


## One animation's sheet: frames left to right, a row per facing.
func sheet_image(baked: Dictionary, a: String, key: String) -> Image:
	var fw := rig.frame_size.x
	var fh := rig.frame_size.y
	var n: int = (baked[a]["se"] as Array).size()
	var sheet := Image.create_empty(fw * n, fh * RigRenderer.ROW_ORDER.size(), false, Image.FORMAT_RGBA8)
	for r in RigRenderer.ROW_ORDER.size():
		var d: String = RigRenderer.ROW_ORDER[r]
		for i in n:
			var img: Image = baked[a][d][i][key]
			sheet.blit_rect(img, Rect2i(0, 0, fw, fh), Vector2i(i * fw, r * fh))
	return sheet


func metadata(baked: Dictionary) -> Dictionary:
	var anims := {}
	var anchors := {}
	var contacts := {}
	for a in baked:
		var n: int = (baked[a]["se"] as Array).size()
		var entry := {"sheet": "%s-%s.png" % [stem(), a], "frames": n, "fps": animator.fps(a),
				"loop": rig.loops(a), "events": rig.anim(a).get("events", {})}
		var steps := animator.footstep_frames(a)
		if not steps.is_empty():
			entry["footsteps"] = Array(steps)
		var dpf := animator.distance_per_frame(a)
		if dpf > 0.0:
			entry["distance_per_frame"] = snappedf(dpf, 0.001)
			entry["tiles_per_frame"] = snappedf(dpf / 22.627417, 0.0001)
			var px := {}
			for d in RigRenderer.ROW_ORDER:
				px[d] = snappedf(dpf * RigRenderer.project(d, Vector3(1, 0, 0)).length(), 0.001)
			entry["screen_px_per_frame"] = px
		anims[a] = entry
		var per_contact: Array = []
		for i in n:
			var c: Dictionary = baked[a]["se"][i].contacts
			var on: Array = []
			for leg in c:
				if c[leg]:
					on.append(leg)
			per_contact.append(on)
		contacts[a] = per_contact
		for d in RigRenderer.ROW_ORDER:
			for i in n:
				var an: Dictionary = baked[a][d][i].anchors
				for name in an:
					if not anchors.has(name):
						anchors[name] = {}
					if not anchors[name].has(a):
						anchors[name][a] = {}
					if not anchors[name][a].has(d):
						anchors[name][a][d] = []
					anchors[name][a][d].append(an[name])
	return {
		"creature": id, "variant": variant, "made_by": "tools/creature_studio (rig content/creatures/rigs/%s.json)" % id,
		"frame_size": [rig.frame_size.x, rig.frame_size.y], "feet": [rig.feet.x, rig.feet.y],
		"head_y": head_y(baked), "rows": RigRenderer.ROW_ORDER, "animations": anims,
		"anchors_note": "art px from the feet point, x right, y up (as content/heroes/pl01_anchors.json)",
		"anchors": anchors, "contacts": contacts, "hash": hash_bake(baked)}


## The top of the head in the first idle frame (highest across facings), for
## the name and health bar.
func head_y(baked: Dictionary) -> float:
	var a := "idle" if baked.has("idle") else str(baked.keys()[0])
	var top := rig.frame_size.y
	for d in RigRenderer.ROW_ORDER:
		var img: Image = baked[a][d][0].body
		var r := img.get_used_rect()
		if r.size.y > 0:
			top = mini(top, r.position.y)
	return float(top)


func aseprite(baked: Dictionary) -> AsepriteFile:
	var ase := AsepriteFile.new()
	ase.width = rig.frame_size.x
	ase.height = rig.frame_size.y
	for d in RigRenderer.ROW_ORDER:
		ase.layers.append({"name": str(d).to_upper(), "visible": d == "se"})
	var fi := 0
	for a in baked:
		var n: int = (baked[a]["se"] as Array).size()
		ase.tags.append({"name": a, "from": fi, "to": fi + n - 1})
		var ms := roundi(1000.0 / maxf(animator.fps(a), 0.1))
		for i in n:
			var cels := {}
			for li in RigRenderer.ROW_ORDER.size():
				cels[li] = baked[a][RigRenderer.ROW_ORDER[li]][i].image
			ase.frames.append({"duration_ms": ms, "cels": cels})
		fi += n
	return ase


## Reads back an .aseprite with hand corrections: frames that differ from the
## rig's output are stored as edits (laid over every export); frames set back
## to the rig's output drop their edit. Returns how many frames are edited.
func import_aseprite(path: String) -> int:
	var ase := AsepriteFile.load_file(path)
	if ase == null:
		log_lines.append("Couldn't read " + path)
		return -1
	if ase.width != rig.frame_size.x or ase.height != rig.frame_size.y:
		log_lines.append("Frame size %dx%d doesn't match the rig's %s" % [ase.width, ase.height, rig.frame_size])
		return -1
	var baked := bake()
	var man := _edit_manifest()
	# The Aseprite file holds every frame, so it replaces all earlier edits.
	man.clear()
	for t in ase.tags:
		var a := str(t.name)
		if not baked.has(a):
			log_lines.append("Tag %s isn't an animation of %s; skipped" % [a, id])
			continue
		for d in RigRenderer.ROW_ORDER:
			for fi in range(int(t.from), int(t.to) + 1):
				var i := fi - int(t.from)
				if i >= (baked[a][d] as Array).size():
					continue
				var edited := ase.cel(fi, str(d).to_upper())
				var generated: Image = baked[a][d][i].image
				if _hash_image(edited) == _hash_image(generated):
					continue
				_store_edit(man, a, d, i, edited, generated)
	_save_edits(man)
	return man.size()


## Reads back one animation's sheet PNG edited by hand (8 rows, the exported
## layout): frames that differ from the rig's output become edits; that
## animation's other edits are dropped. Returns how many of its frames are edited.
func import_sheet(a: String, path: String) -> int:
	if not rig.animations.has(a):
		log_lines.append("%s has no animation %s" % [id, a])
		return -1
	var img := CreatureRigData.load_png(path)
	if img == null:
		log_lines.append("Couldn't read " + path)
		return -1
	var fw := rig.frame_size.x
	var fh := rig.frame_size.y
	var n := rig.frame_count(a)
	if img.get_width() != fw * n or img.get_height() != fh * RigRenderer.ROW_ORDER.size():
		log_lines.append("%s is %dx%d; the %s sheet is %dx%d (%d frames of %dx%d, 8 rows)" % [path.get_file(),
				img.get_width(), img.get_height(), a, fw * n, fh * 8, n, fw, fh])
		return -1
	var baked := bake(PackedStringArray([a]))
	var man := _edit_manifest()
	for k in man.keys():
		if str(man[k].anim) == a:
			man.erase(k)
	var count := 0
	for r in RigRenderer.ROW_ORDER.size():
		var d: String = RigRenderer.ROW_ORDER[r]
		for i in n:
			var edited := img.get_region(Rect2i(i * fw, r * fh, fw, fh))
			var generated: Image = baked[a][d][i].image
			if _hash_image(edited) != _hash_image(generated):
				_store_edit(man, a, d, i, edited, generated)
				count += 1
	_save_edits(man)
	log_lines.append("%s %s: %d hand-edited frames stored in %s" % [id, a, count, edits_dir()])
	return count


func _store_edit(man: Dictionary, a: String, d: String, i: int, edited: Image, generated: Image) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(edits_dir()))
	var file := "%s__%s__%02d.png" % [a, d, i]
	edited.save_png(edits_dir() + file)
	man["%s/%s/%d" % [a, d, i]] = {"anim": a, "dir": d, "frame": i, "file": file, "base": _hash_image(generated)}


func _save_edits(man: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(edits_dir()))
	# Drop edit files that are no longer edits.
	var dir := DirAccess.open(edits_dir())
	if dir != null:
		var keep := {}
		for k in man:
			keep[man[k].file] = true
		for f in dir.get_files():
			if f.ends_with(".png") and not keep.has(f):
				dir.remove(f)
	var mf := FileAccess.open(edits_dir() + "edits.json", FileAccess.WRITE)
	mf.store_string(JSON.stringify(man, "\t", true) + "\n")
	mf.close()
	log_lines.append("%s: %d hand-edited frames in all, in %s" % [id, man.size(), edits_dir()])


## Writes the game's CreatureArtDef for these sheets (rig "game": "art_file", or
## "variant_art_files" for a palette variant), with the frame size, feet,
## rows, frame rates, walk/run speeds and the rig's game settings (which
## ability plays which animation and its hit frame, recovery frames, corpse
## timings). Nothing in it is typed by hand, so it always matches the sheets.
func write_art_def(meta: Dictionary) -> void:
	var game: Dictionary = rig.doc.get("game", {})
	var path := str(game.get("art_file", "")) if variant == "" else str(game.get("variant_art_files", {}).get(variant, ""))
	if path == "":
		return
	var lines := PackedStringArray()
	lines.append('[gd_resource type="Resource" script_class="CreatureArtDef" format=3]')
	lines.append("")
	lines.append('[ext_resource type="Script" path="res://data/defs/creature_art_def.gd" id="1_art"]')
	var ids := {}
	var n := 2
	for a in meta.animations:
		for sub in ["", "no_shadow/"]:
			var rid := "%d_%s%s" % [n, "f" if sub != "" else "", a]
			ids[sub + a] = rid
			lines.append('[ext_resource type="Texture2D" path="%s%s%s" id="%s"]' % [asset_dir(), sub, meta.animations[a].sheet, rid])
			n += 1
	lines.append("")
	lines.append("[resource]")
	lines.append('script = ExtResource("1_art")')
	var sheets := PackedStringArray()
	var flashes := PackedStringArray()
	var fps := PackedStringArray()
	var loops := PackedStringArray()
	var px := PackedStringArray()
	for a in meta.animations:
		var e: Dictionary = meta.animations[a]
		sheets.append('"%s": ExtResource("%s")' % [a, ids[a]])
		flashes.append('"%s": ExtResource("%s")' % [a, ids["no_shadow/" + a]])
		if e.has("screen_px_per_frame"):
			var per := PackedStringArray()
			for d in e.screen_px_per_frame:
				per.append('"%s": %s' % [d, _num(e.screen_px_per_frame[d])])
			px.append('"%s": {%s}' % [a, ", ".join(per)])
		else:
			fps.append('"%s": %s' % [a, _num(e.fps)])
		if bool(e.loop):
			loops.append('"%s"' % a)
	lines.append("sheets = {\n%s\n}" % ",\n".join(sheets))
	lines.append("flash_sheets = {\n%s\n}" % ",\n".join(flashes))
	lines.append("frame_size = Vector2i(%d, %d)" % [rig.frame_size.x, rig.frame_size.y])
	var rows := PackedStringArray()
	for r in RigRenderer.ROW_ORDER:
		rows.append('"%s"' % r)
	lines.append("rows = PackedStringArray(%s)" % ", ".join(rows))
	lines.append("feet = Vector2(%s, %s)" % [_num(rig.feet.x), _num(rig.feet.y)])
	lines.append("head_y = %s" % _num(meta.head_y))
	lines.append("fps = {\n%s\n}" % ",\n".join(fps))
	lines.append("run_px_per_frame = {\n%s\n}" % ",\n".join(px))
	lines.append("looping = PackedStringArray(%s)" % ", ".join(loops))
	var timed := PackedStringArray()
	var ta: Dictionary = game.get("timed_abilities", {})
	for k in ta:
		timed.append('&"%s": ["%s", %d]' % [k, ta[k][0], int(ta[k][1])])
	lines.append("timed_abilities = {\n%s\n}" % ",\n".join(timed))
	var rec := PackedStringArray()
	var rf: Dictionary = game.get("recovery_frames", {})
	for k in rf:
		rec.append('"%s": %d' % [k, int(rf[k])])
	lines.append("recovery_frames = {\n%s\n}" % ",\n".join(rec))
	for k in ["corpse_seconds", "fade_seconds", "flash_seconds"]:
		if game.has(k):
			lines.append("%s = %s" % [k, _num(float(game[k]))])
	lines.append('anchors_path = "%s"' % (asset_dir() + stem() + ".json"))
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	f.close()
	log_lines.append("wrote " + path)


static func _num(v) -> String:
	var x := float(v)
	return str(snappedf(x, 0.001)) if not is_equal_approx(x, roundf(x)) else "%.1f" % x


# --- Checks ---------------------------------------------------------------------

## Problems with a bake: a frame touching its edge (cut off), anchors that aren't
## numbers, a sheet that doesn't match its metadata.
func check(baked: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var fw := rig.frame_size.x
	var fh := rig.frame_size.y
	for a in baked:
		var n := rig.frame_count(a)
		for d in RigRenderer.ROW_ORDER:
			var frames: Array = baked[a][d]
			if frames.size() != n:
				out.append("%s %s: %d frames, rig says %d" % [a, d, frames.size(), n])
			for i in frames.size():
				var img: Image = frames[i].image
				if img.get_width() != fw or img.get_height() != fh:
					out.append("%s %s %d: frame is %dx%d" % [a, d, i, img.get_width(), img.get_height()])
					continue
				if _touches_edge(img):
					out.append("%s %s frame %d touches the frame edge (cut off)" % [a, d, i])
				if img.get_used_rect().size.x == 0:
					out.append("%s %s frame %d is empty" % [a, d, i])
				var an: Dictionary = frames[i].anchors
				for k in an:
					var p: Array = an[k]
					for v in p:
						if is_nan(float(v)) or is_inf(float(v)) or absf(float(v)) > 512.0:
							out.append("%s %s frame %d anchor %s is not a valid number" % [a, d, i, k])
	return out


static func _touches_edge(img: Image) -> bool:
	var w := img.get_width()
	var h := img.get_height()
	for x in w:
		if img.get_pixel(x, 0).a > 0.0 or img.get_pixel(x, h - 1).a > 0.0:
			return true
	for y in h:
		if img.get_pixel(0, y).a > 0.0 or img.get_pixel(w - 1, y).a > 0.0:
			return true
	return false


## A hash of every pixel of a bake, in a fixed order.
func hash_bake(baked: Dictionary) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	for a in baked:
		for d in RigRenderer.ROW_ORDER:
			for fr in baked[a][d]:
				ctx.update((fr.image as Image).get_data())
				ctx.update((fr.body as Image).get_data())
	return ctx.finish().hex_encode()


static func _hash_image(img: Image) -> String:
	var c := img.duplicate() as Image
	c.convert(Image.FORMAT_RGBA8)
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(c.get_data())
	return ctx.finish().hex_encode()


# --- Review images ------------------------------------------------------------------

func review_dir() -> String:
	return DOC_ROOT + stem() + "/"


func write_review_files(baked: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(review_dir() + "gifs"))
	contact_sheet(baked).save_png(review_dir() + "contact_sheet.png")
	reference_compare(baked).save_png(review_dir() + "reference_compare.png")
	for a in baked:
		_save_gif(review_dir() + "gifs/%s.gif" % a, loop_frames(baked, a), _delays(a, (baked[a]["se"] as Array).size()))
		if animator.distance_per_frame(a) > 0.0:
			var moving := walking_frames(baked, a)
			_save_gif(review_dir() + "gifs/%s_on_ground.gif" % a, moving.frames, moving.delays)
	var turn := turn_frames(baked)
	_save_gif(review_dir() + "gifs/turn.gif", turn.frames, turn.delays)
	for d in ["se", "s"]:
		var tr := transition_frames(baked, d)
		_save_gif(review_dir() + "gifs/transitions_%s.gif" % d, tr.frames, tr.delays)


func _save_gif(path: String, frames: Array, delays: PackedInt32Array) -> void:
	if frames.is_empty():
		return
	GifWriter.save(path, frames, delays)


func _delays(a: String, n: int) -> PackedInt32Array:
	var cs := maxi(2, roundi(100.0 / maxf(animator.fps(a), 1.0)))
	var out := PackedInt32Array()
	for i in n:
		out.append(cs)
	return out


## A grass background of w×h made of the game's own tile.
func ground(w: int, h: int) -> Image:
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(BG)
	var tile := CreatureRigData.load_png(ProjectSettings.globalize_path(GROUND_TILE))
	if tile == null:
		return img
	var r := -2
	while r * 8 < h + 16:
		var x := -32 + (16 if posmod(r, 2) == 1 else 0)
		while x < w + 32:
			img.blend_rect(tile, Rect2i(0, 0, 32, 32), Vector2i(x, r * 8 - 8))
			x += 32
		r += 1
	return img


static func _scaled(img: Image, k: int) -> Image:
	var c := img.duplicate() as Image
	c.resize(img.get_width() * k, img.get_height() * k, Image.INTERPOLATE_NEAREST)
	return c


## Everything at a glance: the reference, then each animation as a grid of
## facings (rows) by frames (columns), labelled.
func contact_sheet(baked: Dictionary) -> Image:
	var k := 2
	var fw := rig.frame_size.x * k
	var fh := rig.frame_size.y * k
	var label_w := 40
	var max_frames := 1
	for a in baked:
		max_frames = maxi(max_frames, (baked[a]["se"] as Array).size())
	var ref_img: Image = rig.references[0].image if not rig.references.is_empty() else Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
	var head_h := maxi(ref_img.get_height() * 3, fh) + 40
	var rows := 0
	for a in baked:
		rows += RigRenderer.ROW_ORDER.size()
	var w := maxi(label_w + max_frames * fw + 10, 700)
	var h := head_h + baked.size() * 28 + rows * fh + 10
	var sheet := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.18, 0.2, 0.18))
	PixelFont.draw(sheet, "%s  - CREATURE TOOL CONTACT SHEET  - REFERENCE (LEFT) AND THE RIG IN ITS POSE (RIGHT)" % stem(), 8, 8, Color.WHITE, 2)
	var ref3 := _scaled(ref_img, 3)
	sheet.fill_rect(Rect2i(8, 30, ref3.get_width(), ref3.get_height()), BG)
	sheet.blend_rect(ref3, Rect2i(Vector2i.ZERO, ref3.get_size()), Vector2i(8, 30))
	if not rig.references.is_empty():
		var r: Dictionary = rig.references[0]
		var pose: RigPose = animator.frame_pose(str(r.pose), 0) if rig.animations.has(str(r.pose)) else RigPose.solve(rig, {}, {})
		var mine: Image = _scaled(renderer.render(pose, str(r.facing)).image, 3)
		var x := 16 + ref3.get_width()
		sheet.fill_rect(Rect2i(x, 30, mine.get_width(), mine.get_height()), BG)
		sheet.blend_rect(mine, Rect2i(Vector2i.ZERO, mine.get_size()), Vector2i(x, 30))
	var y := head_h
	for a in baked:
		var n: int = (baked[a]["se"] as Array).size()
		var ev: Dictionary = rig.anim(a).get("events", {})
		var evs := ""
		for e in ev:
			evs += "  %s ON FRAME %d" % [e, int(ev[e])]
		PixelFont.draw(sheet, "%s - %d FRAMES - %.1f FPS%s%s" % [a, n, animator.fps(a), " - LOOP" if rig.loops(a) else "", evs], 8, y + 8, Color(1, 0.85, 0.4), 2)
		y += 28
		for d in RigRenderer.ROW_ORDER:
			PixelFont.draw(sheet, str(d), 6, y + fh / 2 - 5, Color.WHITE, 2)
			for i in n:
				var x := label_w + i * fw
				sheet.fill_rect(Rect2i(x, y, fw - 1, fh - 1), BG if (i % 2 == 0) else BG.darkened(0.06))
				var fr: Dictionary = baked[a][d][i]
				sheet.blend_rect(_scaled(fr.image, k), Rect2i(0, 0, fw, fh), Vector2i(x, y))
				if fr.get("edited", false):
					sheet.fill_rect(Rect2i(x, y, 6, 6), Color(1, 0.3, 0.8))
			y += fh
	return sheet


## The reference beside the rig's view of it and their difference, enlarged.
func reference_compare(_baked: Dictionary) -> Image:
	if rig.references.is_empty():
		return Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
	var r: Dictionary = rig.references[0]
	var ref: Image = r.image
	var pose: RigPose = animator.frame_pose(str(r.pose), 0) if rig.animations.has(str(r.pose)) else RigPose.solve(rig, {}, {})
	var body: Image = renderer.render(pose, str(r.facing), false, false).body
	var w := ref.get_width()
	var h := ref.get_height()
	var placed := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	placed.blit_rect(body, Rect2i(Vector2i.ZERO, body.get_size()), Vector2i((r.origin as Vector2 - rig.feet).round()))
	var diff := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var a := ref.get_pixel(x, y).a > 0.5
			var b := placed.get_pixel(x, y).a > 0.5
			if a and b:
				diff.set_pixel(x, y, Color(0.35, 0.35, 0.35) if ref.get_pixel(x, y).to_rgba32() == placed.get_pixel(x, y).to_rgba32() else Color(0.95, 0.8, 0.2))
			elif a:
				diff.set_pixel(x, y, Color(0.2, 0.5, 1.0))
			elif b:
				diff.set_pixel(x, y, Color(1.0, 0.25, 0.2))
	var k := 6
	var out := Image.create_empty(w * k * 3 + 40, h * k + 40, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.18, 0.2, 0.18))
	var labels := ["REFERENCE", "RIG", "GREY SAME, YELLOW OTHER COLOUR, BLUE MISSING, RED EXTRA"]
	var i := 0
	for img in [ref, placed, diff]:
		var x := 10 + i * (w * k + 10)
		out.fill_rect(Rect2i(x, 30, w * k, h * k), BG)
		out.blend_rect(_scaled(img, k), Rect2i(0, 0, w * k, h * k), Vector2i(x, 30))
		PixelFont.draw(out, labels[i], x, 8, Color.WHITE, 2)
		i += 1
	return out


## One animation, all 8 facings (2 rows of 4) on grass, enlarged 3×.
func loop_frames(baked: Dictionary, a: String) -> Array:
	var k := 3
	var fw := rig.frame_size.x
	var fh := rig.frame_size.y
	var bg := ground(fw * 4, fh * 2)
	var n: int = (baked[a]["se"] as Array).size()
	var frames: Array = []
	for i in n:
		var img := bg.duplicate() as Image
		for j in RigRenderer.DIRS.size():
			var d: String = RigRenderer.DIRS[j]
			img.blend_rect(baked[a][d][i].image, Rect2i(0, 0, fw, fh), Vector2i((j % 4) * fw, (j / 4) * fh))
		frames.append(_scaled(img, k))
	return frames


## A walk or run moving over the ground at its real speed, in all 8 facings:
## planted feet must stay put on the grass.
func walking_frames(baked: Dictionary, a: String) -> Dictionary:
	var k := 3
	var cw := 128
	var ch := 96
	var n: int = (baked[a]["se"] as Array).size()
	var cycles := 3
	var bg := ground(cw * 4, ch * 2)
	var frames: Array = []
	var dpf := animator.distance_per_frame(a)
	for step in n * cycles:
		var img := bg.duplicate() as Image
		for j in RigRenderer.DIRS.size():
			var d: String = RigRenderer.DIRS[j]
			var travel := RigRenderer.project(d, Vector3(dpf * step, 0, 0))
			# Start so the creature crosses its cell.
			var span := RigRenderer.project(d, Vector3(dpf * n * cycles, 0, 0))
			var cell := Vector2((j % 4) * cw, (j / 4) * ch)
			var start := cell + Vector2(cw, ch) * 0.5 - span * 0.5 - rig.feet
			var pos := (start + travel).round()
			var fr: Image = baked[a][d][step % n].image
			img.blend_rect(fr, Rect2i(0, 0, fr.get_width(), fr.get_height()), Vector2i(pos))
		frames.append(_scaled(img, k))
	return {"frames": frames, "delays": _delays(a, frames.size())}


## Turning on the spot: idle while the facing steps round all 8 directions.
func turn_frames(baked: Dictionary) -> Dictionary:
	var k := 4
	var fw := rig.frame_size.x
	var fh := rig.frame_size.y
	var a := "idle" if baked.has("idle") else str(baked.keys()[0])
	var n: int = (baked[a]["se"] as Array).size()
	var bg := ground(fw, fh)
	var frames: Array = []
	var delays := PackedInt32Array()
	var order := ["se", "s", "sw", "w", "nw", "n", "ne", "e"]
	var i := 0
	for lap in 2:
		for d in order:
			for _hold in 3:
				var img := bg.duplicate() as Image
				img.blend_rect(baked[a][d][i % n].image, Rect2i(0, 0, fw, fh), Vector2i.ZERO)
				frames.append(_scaled(img, k))
				delays.append(roundi(100.0 / animator.fps(a)))
				i += 1
	return {"frames": frames, "delays": delays}


## A sequence of animations back to back in one facing, at their own speeds:
## the switches between them are where pops would show.
func transition_frames(baked: Dictionary, d: String) -> Dictionary:
	var seq: Array = rig.doc.get("transition_test", ["idle", "walk", "walk", "run", "run", "idle", "hit", "idle", "death"])
	var k := 4
	var fw := rig.frame_size.x
	var fh := rig.frame_size.y
	var bg := ground(fw, fh)
	var frames: Array = []
	var delays := PackedInt32Array()
	for a in seq:
		if not baked.has(a):
			continue
		var n: int = (baked[a][d] as Array).size()
		var cs := maxi(2, roundi(100.0 / maxf(animator.fps(a), 1.0)))
		for i in n:
			var img := bg.duplicate() as Image
			img.blend_rect(baked[a][d][i].image, Rect2i(0, 0, fw, fh), Vector2i.ZERO)
			PixelFont.draw(img, str(a), 2, 2, Color.WHITE, 1)
			frames.append(_scaled(img, k))
			delays.append(cs)
		if a == "death":
			for _i in 10:
				frames.append(frames[frames.size() - 1])
				delays.append(10)
	return {"frames": frames, "delays": delays}
