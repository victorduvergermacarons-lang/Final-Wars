class_name ZoneEdge
extends Resource
## A whole side of a zone that leads into another zone: stepping off the map in
## direction `side` from any tile on that edge arrives on the facing edge of
## `to_zone`. `offset` shifts the position along the edge (e.g. town row 9 +
## offset 13 = Greenfields row 22).

@export var side: Vector2i = Vector2i.RIGHT
@export var to_zone: StringName = &""
@export var offset: int = 0
## Playtest 2026-12-08 (PT-W): only this stretch of the side leads there (tiles along
## the edge, first to last, inclusive), so one side can hold two ways out (Deepcut's
## north-west: the road to the Crossing and, further down, Black-water Run).
## (-1, -1) = the whole side, or what no other edge on that side claims.
@export var span: Vector2i = Vector2i(-1, -1)


## Whether a tile on this side is on this edge's stretch.
func covers(tile: Vector2i) -> bool:
	if span.x < 0:
		return true
	var i := tile.y if side.x != 0 else tile.x
	return i >= span.x and i <= span.y


## Where a hero stepping off `from` (on a grid `src_size` big) lands in a zone of
## size `dst_size`, before checking that the tile is free.
func arrival(from: Vector2i, dst_size: Vector2i) -> Vector2i:
	match side:
		Vector2i.RIGHT:
			return Vector2i(0, from.y + offset)
		Vector2i.LEFT:
			return Vector2i(dst_size.x - 1, from.y + offset)
		Vector2i.DOWN:
			return Vector2i(from.x + offset, 0)
		Vector2i.UP:
			return Vector2i(from.x + offset, dst_size.y - 1)
	return from


## The direction along the edge (for nudging to a free tile nearby).
func along() -> Vector2i:
	return Vector2i(absi(side.y), absi(side.x))
