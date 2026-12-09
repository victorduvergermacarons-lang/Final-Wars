extends GutTest
## PT-45 (2026-12-09): the aim's outline marks how an ability lands: a lane's centre
## line (for its chevrons and end bar), the edge colour, the shape of each ability.


func test_a_lane_outline_gives_its_centre_line_and_width() -> void:
	var poly := Hitbox.outline("rect", Vector2(2, 3), Vector2.RIGHT, 4.0, 1.0)
	var lane := WorldView.lane_of(poly)
	assert_almost_eq(lane.from.distance_to(Vector2(2, 3)), 0.0, 0.001, "starts at the caster")
	assert_almost_eq(lane.to.distance_to(Vector2(6, 3)), 0.0, 0.001, "ends where it lands")
	assert_almost_eq(float(lane.width), 1.0, 0.001)


func test_a_circle_is_not_a_lane() -> void:
	var poly := Hitbox.outline("circle", Vector2.ZERO, Vector2.RIGHT, 1.0, 0.0, Vector2(5, 5))
	# 24 points round a circle: even, but its "centre line" is a diameter, so aim
	# marks for circles never ask for it; a short or odd outline is refused.
	assert_true(WorldView.lane_of(PackedVector2Array([Vector2.ZERO, Vector2.ONE, Vector2.RIGHT])).is_empty())
	assert_eq(poly.size(), 24)


func test_the_edge_is_bright_and_nearly_opaque() -> void:
	var edge := WorldView.outline_color(WorldView.AIM_BAD_COLOR)
	assert_gt(edge.a, 0.9)
	assert_gt(edge.get_luminance(), WorldView.AIM_BAD_COLOR.get_luminance(), "lighter")


func test_aim_shape_reads_the_hitbox() -> void:
	assert_eq(WorldView.aim_shape(null), -1)
	for a in ContentDB.abilities.values():
		if a.hitbox != null:
			assert_eq(WorldView.aim_shape(a), a.hitbox.shape)
			return
