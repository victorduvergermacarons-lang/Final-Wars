class_name ZoneSprite
extends Resource
## A free-standing piece of scenery drawn from its own picture (a tree, an archway, a
## lamp post, a torch on a wall) rather than from the tileset's 32 x 32 cells. It
## stands on one tile, drawn in the back-to-front pass with that tile, so what is
## behind it is covered and what is in front covers it. ZoneDef bakes `blocks` and
## `blocks_sight` into walk_rows / sight_rows like props and decor.
## `over` pieces (an archway) are drawn after the units on their own tile, so a hero
## walking under the arch passes behind its top; their tile stays walkable. The ground
## under every tile still has one height (the grid has no layers): an `over` piece is
## drawing only, nobody can stand on top of it. Lighting prototype, 2026-11-30.

@export var texture: Texture2D
@export var tile: Vector2i = Vector2i.ZERO
## The art pixel of the picture that stands on the centre of the tile's top face.
@export var feet: Vector2 = Vector2(16, 24)
## Where it stands relative to the tile's centre, in tiles (0.5, 0) = on the tile's
## south-east face (a torch on a wall).
@export var offset: Vector2 = Vector2.ZERO
## Extra lift above the tile's top in height levels (a torch high on a wall face).
@export var lift: float = 0.0
@export var blocks: bool = true
@export var blocks_sight: bool = false
## Drawn after the units on its tile (walk-under pieces).
@export var over: bool = false
## A light it carries (LightingDef light kind, e.g. &"torch", &"sunstone"); &"" = none.
@export var light: StringName = &""
## Where the light sits, art pixels in the picture (the flame or the crystal).
@export var light_at: Vector2 = Vector2(16, 8)
