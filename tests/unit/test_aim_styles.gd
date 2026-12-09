extends GutTest
## The aim outline drafts (AimStyles): every style draws every shape kind to the end.

var _done := 0


func _shapes() -> Array:
	var o := Vector2(5, 5)
	return [
		[HitboxDef.Shape.RECT, Hitbox.outline("rect", o, Vector2.RIGHT, 6.0, 1.0)],
		[HitboxDef.Shape.RECT, Hitbox.outline("rect", o, Vector2(1, -1).normalized(), 4.0, 5.0)],
		[HitboxDef.Shape.PROJECTILE, Hitbox.outline("rect", o, Vector2.DOWN, 0.1, 0.3)],
		[HitboxDef.Shape.CONE, Hitbox.outline("cone", o, Vector2.RIGHT, 4.0, 60.0)],
		[HitboxDef.Shape.SELF_CIRCLE, Hitbox.outline("circle", o, Vector2.RIGHT, 2.4, 0.0, o)],
		[HitboxDef.Shape.CIRCLE, Hitbox.outline("circle", o, Vector2.RIGHT, 1.5, 0.0, o + Vector2(4, 0))],
		[-1, PackedVector2Array([Vector2(0, 0), Vector2(2, 0), Vector2(1, 2)])],
	]


func test_every_style_draws_every_shape() -> void:
	var canvas := Node2D.new()
	var expected := 0
	for style in AimStyles.Style.values():
		if style == AimStyles.Style.CURRENT:
			continue
		for s in _shapes():
			expected += 1
	canvas.draw.connect(func():
		for style in AimStyles.Style.values():
			if style == AimStyles.Style.CURRENT:
				continue
			for s in _shapes():
				for charge in [0.0, 0.5, 1.0]:
					AimStyles.draw(canvas, style, s[1], s[0], 1.0, Color(1, 0.5, 0.2), Vector2(5, 5), charge,
							true, 0.3)
				_done += 1)
	add_child_autofree(canvas)
	canvas.queue_redraw()
	await wait_frames(3)
	assert_eq(_done, expected, "every style drew every shape to the end")


func test_kinds_and_colours() -> void:
	var o := Vector2.ZERO
	assert_eq(AimStyles.kind_of(HitboxDef.Shape.RECT, Hitbox.outline("rect", o, Vector2.RIGHT, 3.0, 1.0)),
			AimStyles.Kind.LANE)
	assert_eq(AimStyles.kind_of(HitboxDef.Shape.CONE, Hitbox.outline("cone", o, Vector2.RIGHT, 3.0, 60.0)),
			AimStyles.Kind.CONE)
	assert_eq(AimStyles.kind_of(HitboxDef.Shape.LOB, Hitbox.outline("circle", o, Vector2.RIGHT, 1.0, 0.0, o)),
			AimStyles.Kind.CIRCLE)
	var fire := AbilityDef.new()
	fire.tree = "Fire"
	assert_eq(AimStyles.color_for(fire, false, true), AimStyles.ELEMENT_COLORS["Fire"])
	assert_eq(AimStyles.color_for(fire, true, true), AimStyles.HELP_COLOR, "help areas stay blue")
	assert_eq(AimStyles.color_for(fire, false, false), AimStyles.BAD_COLOR, "can't cast: red")
	assert_eq(AimStyles.color_for(null, false, true), AimStyles.WARM_COLOR)


func test_every_style_has_a_name() -> void:
	for style in AimStyles.Style.values():
		assert_true(AimStyles.NAMES.has(style))


func test_skillshot_is_the_default_style() -> void:
	# The user's pick, 2026-12-09: every aimed area uses the Skillshot outline unless a
	# player chooses another in the Gameplay test tab.
	assert_eq(ClientState.new().aim_style, AimStyles.Style.SKILLSHOT)
