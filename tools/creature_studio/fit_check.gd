extends SceneTree
## Compares a rig's reference view with its reference image, for fitting the
## rig's proportions: writes [reference | render | difference] enlarged, and
## prints how much the silhouettes overlap.
##   godot --headless --path . -s res://tools/creature_studio/fit_check.gd -- <id> <out.png>

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var id := args[0] if args.size() > 0 else "wolf"
	var out_path := args[1] if args.size() > 1 else "user://fit_%s.png" % id
	var rig := CreatureRigData.load_id(id)
	if rig == null:
		quit(1)
		return
	if args.has("--fit"):
		var fitter := RigFitter.new(rig)
		var doc := fitter.run()
		print("\n".join(fitter.log_lines))
		if args.has("--write"):
			RigJson.write(rig.path, doc)
			rig = CreatureRigData.load_id(id)
		else:
			var r2 := CreatureRigData.new()
			r2.load_doc(doc, rig.style, id)
			rig = r2
	var anim := RigAnimator.new(rig)
	var ren := RigRenderer.new(rig, anim)
	if args.has("--turn"):
		var sheet := turnaround(rig, anim, ren, "idle", 0)
		sheet.save_png(out_path.get_basename() + "_turn.png")
	for ri in rig.references.size():
		var report := fit_image(rig, anim, ren, ri)
		var p := out_path if ri == 0 else out_path.get_basename() + "_%d.png" % ri
		report.image.save_png(p)
		print("%s view %d: overlap %.3f, colour match %.3f -> %s" % [id, ri, report.iou, report.colour, p])
	quit()


static func fit_image(rig: CreatureRigData, anim: RigAnimator, ren: RigRenderer, ri := 0) -> Dictionary:
	var ref: Dictionary = rig.references[ri]
	var img: Image = ref.image
	var pose: RigPose = anim.frame_pose(str(ref.pose), 0) if rig.animations.has(str(ref.pose)) else RigPose.solve(rig, {}, {})
	var r := ren.render(pose, str(ref.facing), false, false)
	var body: Image = r.body
	# Place the render on the reference canvas (origin on origin).
	var w := img.get_width()
	var h := img.get_height()
	var shift := Vector2i((ref.origin as Vector2 - rig.feet).round())
	var placed := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	placed.blit_rect(body, Rect2i(0, 0, body.get_width(), body.get_height()), shift)
	var both := 0
	var either := 0
	var same := 0
	var diff := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var a := img.get_pixel(x, y).a > 0.5
			var b := placed.get_pixel(x, y).a > 0.5
			if a or b:
				either += 1
			if a and b:
				both += 1
				if img.get_pixel(x, y).to_rgba32() == placed.get_pixel(x, y).to_rgba32():
					same += 1
					diff.set_pixel(x, y, Color(0.3, 0.3, 0.3))
				else:
					diff.set_pixel(x, y, Color(0.9, 0.8, 0.2))
			elif a:
				diff.set_pixel(x, y, Color(0.2, 0.5, 1.0))
			elif b:
				diff.set_pixel(x, y, Color(1.0, 0.25, 0.2))
	var k := 8
	var sheet := Image.create_empty(w * 3 * k + 2 * k, h * k, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.62, 0.68, 0.58))
	var i := 0
	for part in [img, placed, diff]:
		var big: Image = part.duplicate()
		big.resize(w * k, h * k, Image.INTERPOLATE_NEAREST)
		sheet.blend_rect(big, Rect2i(0, 0, w * k, h * k), Vector2i(i * (w * k + k), 0))
		i += 1
	return {"image": sheet, "iou": float(both) / maxf(either, 1.0), "colour": float(same) / maxf(both, 1.0)}


## All 8 facings of one frame side by side (row order), enlarged 6×, over grass.
static func turnaround(rig: CreatureRigData, anim: RigAnimator, ren: RigRenderer, a: String, frame: int) -> Image:
	var w := rig.frame_size.x
	var h := rig.frame_size.y
	var k := 6
	var sheet := Image.create_empty(w * 8 * k, h * k, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.55, 0.62, 0.45))
	var pose := anim.frame_pose(a, frame)
	var i := 0
	for d in RigRenderer.ROW_ORDER:
		var img: Image = ren.render(pose, d).image
		img.resize(w * k, h * k, Image.INTERPOLATE_NEAREST)
		sheet.blend_rect(img, Rect2i(0, 0, w * k, h * k), Vector2i(i * w * k, 0))
		i += 1
	return sheet
