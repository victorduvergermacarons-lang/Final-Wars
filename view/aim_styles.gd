class_name AimStyles
extends RefCounted
## Draft looks for the local player's own aim areas (2026-12-09, playtest: the held
## aims read as "the red rectangle"). One setting picks the look (Escape menu,
## Gameplay test tab, "Aim outline style"; ClientState.aim_style). CURRENT is the
## PT-45 look drawn by WorldView itself; the others are drawn here. Enemy telegraphs
## never change.
##
## Every function works on a grid-space outline (Hitbox.outline: a lane goes out one
## side and back the other, a cone starts at its origin, a circle is 24 points) laid
## flat at one height, and draws on any CanvasItem. 2 world px = 1 art px.

enum Style { CURRENT, SKILLSHOT, GLOW, BRACKETS, CHARGE, PIXEL }

const NAMES := {
	Style.CURRENT: "Current (soft fill and bright edge)",
	Style.SKILLSHOT: "1 Skillshot: centre line, thin sides, arrowhead",
	Style.GLOW: "2 Glow ring: thin glowing rim, almost no fill",
	Style.BRACKETS: "3 Brackets: corner marks and a dotted edge",
	Style.CHARGE: "4 Charging fill: fills from you as the hold charges",
	Style.PIXEL: "5 Pixel double outline: light line in a dark one, dithered fill",
}

## Colours by element (the alarm red stays for enemies and for aims that can't be cast).
const ELEMENT_COLORS := {
	"Fire": Color(1.0, 0.55, 0.15),
	"Water": Color(0.35, 0.7, 1.0),
	"Earth": Color(0.9, 0.68, 0.3),
	"Air": Color(0.78, 0.97, 1.0),
}
const HELP_COLOR := Color(0.3, 0.55, 1.0) ## Only helps allies (heals, buffs, Weightless).
const WARM_COLOR := Color(1.0, 0.82, 0.4) ## No element known (weapons).
const BAD_COLOR := Color(1.0, 0.22, 0.18) ## Out of range or sight.
const DARK := Color(0.03, 0.03, 0.06)

enum Kind { LANE, CONE, CIRCLE, POLY }


## The colour of an aim in the new styles.
static func color_for(ability, helps: bool, valid: bool) -> Color:
	if not valid:
		return BAD_COLOR
	if helps:
		return HELP_COLOR
	if ability is AbilityDef:
		return ELEMENT_COLORS.get(str(ability.tree), WARM_COLOR)
	return WARM_COLOR


## Which drawing a hitbox shape gets (shape: HitboxDef.Shape, or -1).
static func kind_of(shape: int, poly: PackedVector2Array) -> Kind:
	match shape:
		HitboxDef.Shape.RECT, HitboxDef.Shape.PROJECTILE, HitboxDef.Shape.DASH:
			return Kind.LANE if not WorldView.lane_of(poly).is_empty() else Kind.POLY
		HitboxDef.Shape.CONE:
			return Kind.CONE
		HitboxDef.Shape.CIRCLE, HitboxDef.Shape.LOB, HitboxDef.Shape.LEAP, HitboxDef.Shape.BLINK, \
				HitboxDef.Shape.SELF_CIRCLE:
			return Kind.CIRCLE
	return Kind.POLY


## Draws one aim area. `origin` is the hero (grid space), `charge` 0..1 how far the
## hold has charged (1 when not held), `t` seconds (for the full-charge flash).
static func draw(ci: CanvasItem, style: int, poly: PackedVector2Array, shape: int, h: float,
		color: Color, origin: Vector2, charge: float, held: bool, t: float) -> void:
	if poly.size() < 3:
		return
	var kind := kind_of(shape, poly)
	match style:
		Style.SKILLSHOT:
			_skillshot(ci, poly, kind, h, color, origin)
		Style.GLOW:
			_glow(ci, poly, kind, h, color)
		Style.BRACKETS:
			_brackets(ci, poly, kind, h, color)
		Style.CHARGE:
			_charge(ci, poly, kind, h, color, origin, charge, held, t)
		Style.PIXEL:
			_pixel(ci, poly, h, color)


# --- Helpers -------------------------------------------------------------------

static func _scr(q: Vector2, h: float) -> Vector2:
	return Iso.to_screen(q, h)


static func _screen_poly(poly: PackedVector2Array, h: float, closed := true) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for q in poly:
		pts.append(_scr(q, h))
	if closed and pts.size() > 0:
		pts.append(pts[0])
	return pts


static func _centre(poly: PackedVector2Array) -> Vector2:
	var c := Vector2.ZERO
	for q in poly:
		c += q
	return c / poly.size()


static func _fill(ci: CanvasItem, pts: PackedVector2Array, color: Color) -> void:
	var open := pts
	if pts.size() > 3 and pts[0] == pts[pts.size() - 1]:
		open = pts.slice(0, pts.size() - 1)
	if Geometry2D.triangulate_polygon(open).size() > 0:
		ci.draw_colored_polygon(open, color)


## A lane with rounded corners (radius up to half a tile; a thin lane is a capsule).
static func _rounded_lane(from: Vector2, to: Vector2, width: float) -> PackedVector2Array:
	var dir := (to - from).normalized()
	var side := dir.orthogonal()
	var half := width * 0.5
	var rc := minf(half, 0.5)
	var pts := PackedVector2Array()
	# Corners in order round the lane: far +side, far -side, near -side, near +side.
	var corners := [[to, 1.0, dir], [to, -1.0, dir], [from, -1.0, -dir], [from, 1.0, -dir]]
	var start_angles := [side.angle(), dir.angle(), (-side).angle(), (-dir).angle()]
	for k in 4:
		var c: Array = corners[k]
		var centre: Vector2 = c[0] + side * float(c[1]) * (half - rc) - (c[2] as Vector2) * rc
		var a0: float = start_angles[k]
		for i in 5:
			pts.append(centre + Vector2.from_angle(a0 + PI * 0.5 * i / 4.0) * rc)
	return pts


## A "V" pointing along `dir` with its tip at `tip` (grid space).
static func _chevron(tip: Vector2, dir: Vector2, size: float) -> PackedVector2Array:
	var side := dir.orthogonal() * size * 0.75
	var back := tip - dir * size
	return PackedVector2Array([back + side, tip, back - side])


static func _poly_line(ci: CanvasItem, pts: PackedVector2Array, color: Color, width: float, aa := true) -> void:
	if pts.size() >= 2:
		ci.draw_polyline(pts, color, width, aa)


## Where an aim starts: the hero for lanes and cones (and circles the hero stands in),
## else the circle's own centre.
static func _start_of(poly: PackedVector2Array, kind: Kind, origin: Vector2) -> Vector2:
	match kind:
		Kind.LANE:
			return WorldView.lane_of(poly).from
		Kind.CONE:
			return poly[0]
	if Geometry2D.is_point_in_polygon(origin, poly):
		return origin
	return _centre(poly)


# --- 1. Skillshot (League of Legends) ------------------------------------------

static func _skillshot(ci: CanvasItem, poly: PackedVector2Array, kind: Kind, h: float, color: Color,
		origin: Vector2) -> void:
	var bright := Color(color.lightened(0.45), 0.98)
	var soft := Color(color, 0.32)
	match kind:
		Kind.LANE:
			var lane := WorldView.lane_of(poly)
			var from: Vector2 = lane.from
			var to: Vector2 = lane.to
			var length := from.distance_to(to)
			if length < 0.2:
				return
			var dir := (to - from) / length
			var half := float(lane.width) * 0.5
			var side := dir.orthogonal()
			var head := clampf(half * 1.6, 0.45, 1.3)
			# Thin side lines, tapering in toward the hero.
			for s in [-1.0, 1.0]:
				_poly_line(ci, PackedVector2Array([_scr(from + dir * 0.4 + side * s * half * 0.25, h),
						_scr(to - dir * head * 0.6 + side * s * half, h)]), Color(bright, 0.55), 1.5)
			# A soft glow under a bright centre line.
			var a := _scr(from + dir * 0.35, h)
			var b := _scr(to - dir * head * 0.3, h)
			ci.draw_line(a, b, soft, 7.0, true)
			ci.draw_line(a + Vector2(0, 1), b + Vector2(0, 1), Color(DARK, 0.5), 3.0, true) # reads on pale ground
			ci.draw_line(a, b, bright, 2.5, true)
			# Arrowhead at the far end: a filled glow and two nested chevrons.
			var tip := to
			var outer := _chevron(tip, dir, head)
			var fan := PackedVector2Array([_scr(outer[0], h), _scr(outer[1], h), _scr(tip - dir * head * 0.45, h),
					_scr(outer[2], h)])
			_fill(ci, fan, Color(color, 0.28))
			_poly_line(ci, _screen_poly(outer, h, false), Color(DARK, 0.5), 5.0)
			_poly_line(ci, _screen_poly(outer, h, false), bright, 3.0)
			_poly_line(ci, _screen_poly(_chevron(tip - dir * head * 0.45, dir, head * 0.6), h, false),
					Color(bright, 0.7), 2.0)
		Kind.CONE:
			var o := poly[0]
			var arc := poly.slice(1)
			ci.draw_line(_scr(o, h), _scr(arc[0], h), Color(bright, 0.75), 1.5, true)
			ci.draw_line(_scr(o, h), _scr(arc[arc.size() - 1], h), Color(bright, 0.75), 1.5, true)
			_poly_line(ci, _screen_poly(arc, h, false), soft, 6.0)
			_poly_line(ci, _screen_poly(arc, h, false), bright, 2.5)
			var mid := (arc[0] + arc[arc.size() - 1]) * 0.5
			var far := o + (mid - o).normalized() * o.distance_to(arc[0])
			var dir := (far - o).normalized()
			var head := clampf(o.distance_to(far) * 0.18, 0.4, 1.0)
			ci.draw_line(_scr(o + dir * 0.35, h), _scr(far - dir * head * 0.4, h), bright, 2.5, true)
			_poly_line(ci, _screen_poly(_chevron(far, dir, head), h, false), bright, 3.0)
		_:
			var c := _centre(poly)
			_poly_line(ci, _screen_poly(poly, h), soft, 6.0)
			_poly_line(ci, _screen_poly(poly, h), bright, 2.0)
			# A chevron on the rim, pointing the way the area lies from the hero
			# (straight down the screen for one round the hero).
			var dir := c - origin
			if dir.length() < 0.3:
				dir = Vector2(1, 1)
			dir = dir.normalized()
			var r := poly[0].distance_to(c)
			var head := clampf(r * 0.3, 0.35, 0.8)
			_poly_line(ci, _screen_poly(_chevron(c + dir * r, dir, head), h, false), bright, 3.0)
			_poly_line(ci, _screen_poly(_chevron(c + dir * (r - head * 0.55), dir, head * 0.6), h, false),
					Color(bright, 0.7), 2.0)


# --- 2. Glow ring (Heroes of the Storm) ----------------------------------------

static func _glow(ci: CanvasItem, poly: PackedVector2Array, kind: Kind, h: float, color: Color) -> void:
	var shape := poly
	if kind == Kind.LANE:
		var lane := WorldView.lane_of(poly)
		shape = _rounded_lane(lane.from, lane.to, maxf(float(lane.width), 0.5))
	var pts := _screen_poly(shape, h)
	# The ground inside darkens a little, tinted by the colour.
	_fill(ci, pts, Color(0.0, 0.02, 0.05, 0.16))
	_fill(ci, pts, Color(color, 0.07))
	# A soft glow round a thin bright rim.
	_poly_line(ci, pts, Color(color, 0.10), 14.0)
	_poly_line(ci, pts, Color(color, 0.20), 8.0)
	_poly_line(ci, pts, Color(color.lightened(0.2), 0.45), 4.0)
	_poly_line(ci, pts, Color(color.lightened(0.6), 1.0), 1.5)


# --- 3. Brackets ----------------------------------------------------------------

static func _brackets(ci: CanvasItem, poly: PackedVector2Array, kind: Kind, h: float, color: Color) -> void:
	var bright := Color(color.lightened(0.4), 0.98)
	var ring := poly.duplicate()
	ring.append(poly[0])
	# A faint dotted edge (a dot every third of a tile).
	var total := 0.0
	for i in ring.size() - 1:
		total += ring[i].distance_to(ring[i + 1])
	var step := 0.25
	var d := 0.0
	while d < total:
		var p := _along(ring, d)
		var s := _scr(p, h)
		ci.draw_rect(Rect2(s.round() - Vector2(2, 2), Vector2(4, 4)), Color(DARK, 0.5))
		ci.draw_rect(Rect2(s.round() - Vector2(1, 1), Vector2(2, 2)), Color(bright, 0.95))
		d += step
	# Bracket arms at each corner (circles have none: four arcs instead).
	var arm := clampf(sqrt(_area(poly)) * 0.22, 0.35, 1.1)
	var corners := _corners(poly)
	if corners.is_empty() or kind == Kind.CIRCLE:
		var n := poly.size()
		for k in 4:
			var at := int(round(n * (k + 0.5) / 4.0)) % n
			_bracket(ci, poly, at, arm * 0.8, h, bright)
	else:
		for i in corners:
			_bracket(ci, poly, i, arm, h, bright)


## An L-shaped mark at vertex i, running `arm` tiles along both edges.
static func _bracket(ci: CanvasItem, poly: PackedVector2Array, i: int, arm: float, h: float, color: Color) -> void:
	var pts := PackedVector2Array()
	var back := _walk(poly, i, -1, arm)
	back.reverse()
	pts.append_array(back)
	pts.append_array(_walk(poly, i, 1, arm).slice(1))
	var scr := _screen_poly(pts, h, false)
	_poly_line(ci, scr, Color(DARK, 0.55), 5.0)
	_poly_line(ci, scr, color, 2.5)


## Points from vertex i along the outline (direction ±1) for `length` tiles.
static func _walk(poly: PackedVector2Array, i: int, dir: int, length: float) -> PackedVector2Array:
	var n := poly.size()
	var out := PackedVector2Array([poly[i]])
	var left := length
	var at := i
	while left > 0.0:
		var nxt := posmod(at + dir, n)
		var seg := poly[at].distance_to(poly[nxt])
		if seg >= left:
			out.append(poly[at] + (poly[nxt] - poly[at]) * (left / maxf(seg, 0.0001)))
			break
		out.append(poly[nxt])
		left -= seg
		at = nxt
		if at == i:
			break
	return out


## The point `d` tiles along a closed outline.
static func _along(ring: PackedVector2Array, d: float) -> Vector2:
	for i in ring.size() - 1:
		var seg := ring[i].distance_to(ring[i + 1])
		if d <= seg:
			return ring[i] + (ring[i + 1] - ring[i]) * (d / maxf(seg, 0.0001))
		d -= seg
	return ring[ring.size() - 1]


## Vertices where the outline turns by more than 35°.
static func _corners(poly: PackedVector2Array) -> Array[int]:
	var out: Array[int] = []
	var n := poly.size()
	for i in n:
		var a := poly[i] - poly[posmod(i - 1, n)]
		var b := poly[(i + 1) % n] - poly[i]
		if a.length() < 0.001 or b.length() < 0.001:
			continue
		if absf(a.angle_to(b)) > deg_to_rad(35.0):
			out.append(i)
	return out


static func _area(poly: PackedVector2Array) -> float:
	var s := 0.0
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		s += a.x * b.y - b.x * a.y
	return absf(s) * 0.5


# --- 4. Charging fill -------------------------------------------------------------

static func _charge(ci: CanvasItem, poly: PackedVector2Array, kind: Kind, h: float, color: Color,
		origin: Vector2, charge: float, held: bool, t: float) -> void:
	var full := held and charge >= 0.999
	var pts := _screen_poly(poly, h)
	_fill(ci, pts, Color(color, 0.06))
	# The charged part: the area shrunk toward where it starts, by the charge.
	var start := _start_of(poly, kind, origin)
	var k := clampf(charge, 0.0, 1.0)
	var inner := PackedVector2Array()
	if kind == Kind.LANE:
		# A lane fills along its length at its full width.
		var lane := WorldView.lane_of(poly)
		inner = Hitbox.outline("rect", lane.from, (lane.to - lane.from).normalized(),
				maxf(lane.from.distance_to(lane.to) * k, 0.01), float(lane.width))
	else:
		for q in poly:
			inner.append(start + (q - start) * k)
	var ipts := _screen_poly(inner, h)
	var flash := 0.5 + 0.5 * sin(t * 14.0) if full else 0.0
	_fill(ci, ipts, Color(color, 0.30 + 0.25 * flash))
	if k > 0.02 and not full:
		_poly_line(ci, ipts, Color(color.lightened(0.5), 0.85), 2.0) # the front of the charge
	_poly_line(ci, pts, Color(DARK, 0.4), 4.0)
	_poly_line(ci, pts, Color(color.lightened(0.3 + 0.5 * flash), 0.6 + 0.4 * flash if full else 0.6),
			2.0 + 1.0 * flash)


# --- 5. Pixel double outline -------------------------------------------------------

static func _pixel(ci: CanvasItem, poly: PackedVector2Array, h: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for q in poly:
		pts.append(_scr(q, h).round())
	# A sparse dither: one art pixel (2 x 2) every 4 art pixels, rows offset by 2.
	var lo := pts[0]
	var hi := pts[0]
	for p in pts:
		lo = lo.min(p)
		hi = hi.max(p)
	var dot := Color(color.lightened(0.2), 0.55)
	var y := floorf(lo.y / 8.0) * 8.0
	var row := 0
	while y <= hi.y:
		var x := floorf(lo.x / 8.0) * 8.0 + (4.0 if row % 2 == 1 else 0.0)
		while x <= hi.x:
			if Geometry2D.is_point_in_polygon(Vector2(x + 1, y + 1), pts):
				ci.draw_rect(Rect2(x, y, 2, 2), dot)
			x += 8.0
		y += 4.0
		row += 1
	var closed := pts.duplicate()
	closed.append(pts[0])
	_poly_line(ci, closed, Color(DARK, 0.85), 6.0, false)
	_poly_line(ci, closed, Color(color.lightened(0.45), 1.0), 2.0, false)
