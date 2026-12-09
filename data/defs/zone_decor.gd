class_name ZoneDecor
extends Resource
## A placeholder object on the map (a well, a felt tent, a cairn, an ore cart…)
## where the tileset has no art yet: drawn as a simple shape (DecorPainter) with
## an optional label above it. It stands on one tile and blocks walking there;
## the tall ones (tents, mine entrances) also block line of sight. ZoneDef bakes
## both into walk_rows / sight_rows. Real art can replace a kind later without
## touching the maps.

enum Kind { WELL, DRY_WELL, GER, CAIRN, CART, ANIMAL, SHRINE, STALL, SIGN, MINE, CRATES, LABEL }

## Kinds tall enough to block line of sight.
const BLOCKS_SIGHT := [Kind.GER, Kind.MINE]

@export var kind: Kind = Kind.WELL
@export var tile: Vector2i = Vector2i.ZERO
## Shown above it (small); "" = none. A LABEL decor is only its text (it neither
## draws nor blocks anything), e.g. a building's name on its roof.
@export var label: String = ""
## Main colour; fully transparent = the kind's own.
@export var color: Color = Color(0, 0, 0, 0)

@export_group("Art")
## A sprite drawn instead of the shape (a building, a tree, a stall). With art,
## `tile` is the back corner of its footprint (smallest x and y) and it covers
## `size` tiles; the sprite's opaque box is set on the footprint (its left edge on
## the footprint's left corner, its bottom on the front corner).
@export var art: Texture2D
@export var size: Vector2i = Vector2i.ONE
## Drawn mirrored left to right (square footprints only).
@export var flip: bool = false
## Nudges the sprite, in art pixels.
@export var art_offset: Vector2 = Vector2.ZERO
## Where the footprint's back corner (ground level) is in the art, in art pixels;
## (-1, -1) = place the sprite by its opaque box instead. Edge strips use it.
@export var anchor: Vector2 = Vector2(-1, -1)
## Blocks line of sight (buildings, trees) whatever its kind.
@export var tall: bool = false
## Blocks walking; false for a decor drawn only for looks.
@export var solid: bool = true


## The tiles it stands on.
func footprint() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in size.y:
		for x in size.x:
			out.append(tile + Vector2i(x, y))
	return out


## The front corner tile of its footprint (drawn last of them).
func front_tile() -> Vector2i:
	return tile + size - Vector2i.ONE


func blocks_walk() -> bool:
	return solid and (kind != Kind.LABEL or art != null)


func blocks_sight() -> bool:
	return tall or BLOCKS_SIGHT.has(kind)
