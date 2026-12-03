extends SceneTree
## Quick look while working on a rig: one animation, chosen facings, every frame
## in a row, enlarged, over grass. Nothing is written to the project.
##   godot --headless --path . -s res://tools/creature_studio/strip.gd -- <id> <anim> <out.png> [dirs, e.g. se,s,w] [scale]

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var rig := CreatureRigData.load_id(a[0])
	var anim := RigAnimator.new(rig)
	var ren := RigRenderer.new(rig, anim)
	var name := a[1]
	var dirs := (a[3] if a.size() > 3 else "se,s,ne,w").split(",")
	var k := int(a[4]) if a.size() > 4 else 3
	var n := rig.frame_count(name)
	var fw := rig.frame_size.x
	var fh := rig.frame_size.y
	var out := Image.create_empty(fw * n * k, fh * dirs.size() * k, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.55, 0.62, 0.45))
	var t := Time.get_ticks_msec()
	for i in n:
		var pose := anim.frame_pose(name, i)
		for r in dirs.size():
			var img: Image = ren.render(pose, dirs[r], pose.blink).image
			img.resize(fw * k, fh * k, Image.INTERPOLATE_NEAREST)
			out.blend_rect(img, Rect2i(0, 0, fw * k, fh * k), Vector2i(i * fw * k, r * fh * k))
	print("%d frames x %d facings in %d ms" % [n, dirs.size(), Time.get_ticks_msec() - t])
	out.save_png(a[2])
	quit()
