class_name SeeThroughDef
extends Resource
## See-through around the local hero (playtest 2026-12-08, item 43): when a building,
## a tree, a tall prop or an edge strip stands in front of your hero, a circle round
## the hero fades it so you can see your hero and the ground behind. Only your own
## hero, only on your screen. Look only: nothing in the game changes.
## The defaults are in content/rules/see_through.tres; a zone can use its own
## (ZoneDef.see_through).

## Off: things in front of the hero stay solid.
@export var enabled := true
## The circle's radius, in world pixels (a tile is 64 across; 2 world px = 1 art px).
## The Tidereach draft's 80 px hole, read as about 56 art px for the game's sprites.
@export_range(0.0, 400.0) var radius := 112.0
## How much is cut away (0 = solid, 1 = gone) at 0, 0.3, 0.6 and 0.85 of the radius;
## nothing at the radius itself, straight lines between (the Tidereach draft's
## canopy hole: 0.95, 0.85, 0.45, 0.12).
@export var cut := Vector4(0.95, 0.85, 0.45, 0.12)
## How fast the circle eases in and out: each frame it closes this share of the gap
## per second (the draft's k = dt * 8).
@export_range(0.1, 60.0) var ease_rate := 8.0
## Raises the circle's centre above the hero's feet, in world pixels (the draft's
## 12 px, doubled to world pixels).
@export var lift := 24.0
## What fades: sprite objects (buildings, trees, edge strips, stalls…), the
## tileset's props (boulders, flowers…), raised ground (cliffs, walls of terrain).
@export var fade_objects := true
@export var fade_props := true
@export var fade_terrain := false
