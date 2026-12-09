class_name JungleLightDef
extends Resource
## The jungle light of a Tidereach map (the user's "Tidereach look draft", claude.ai
## Design artifact LvcWy8kxxeLthJcRN8vNrq, 2026-12-09): the trees' canopy shade on the
## ground, units darker under a canopy, light shafts through the gaps with a pool of
## light where they land, low mist, fireflies, and the whole picture graded and
## vignetted. Look only, on each player's own screen; nothing in the game changes.
## A zone uses one through ZoneDef.jungle_light (null = none). Lengths are in art
## pixels (2 world px); counts are per 676 tiles (the draft's 26 x 26 tiles), so a
## bigger map gets more.

@export var enabled := true

@export_group("Canopy shade")
## Each tree's canopy laid on the ground down-right of it (sun from the top-left),
## squashed and dithered: assets/props/tidereach/shade/ (tools/once/tidereach_canopy_shade.py).
@export var shade := true
## How dark the shade is (the draft's 0.62).
@export_range(0.0, 1.0) var shade_alpha := 0.62
## Land beside water darkens toward the water's edge (the draft's wet strip).
@export var wet_edge := true
## Where moss meets mud, each spills over the edge in a dithered fringe (the draft's
## soft edges).
@export var soft_edges := true
## A unit under a canopy is drawn darker: brightness 1 - this (the draft's 0.38).
@export_range(0.0, 1.0) var under_canopy_dark := 0.38
## How fast that eases in and out (the draft's k = dt * 6).
@export var shade_ease := 6.0

@export_group("Light shafts")
@export var shafts := true
## Shafts per 676 tiles (the draft's 24), in the gaps of the canopy shade.
@export var shaft_count := 24
## The draft's strength (1.6): shaft alpha min(0.5, 0.11 x pulse x strength), the pool
## of light min(0.5, 0.12 x pulse x strength).
@export var shaft_strength := 1.6
@export var shaft_color := Color8(255, 226, 150)
@export var pool_color := Color8(255, 220, 140)
@export var mote_color := Color8(255, 240, 190)
## From where a shaft lands up to where it starts (art px; the sun at the top-left).
@export var shaft_reach := Vector2(-140, -280)
## Gaps at least this far apart (art px).
@export var shaft_spacing := 70.0

@export_group("Mist")
@export var mist := true
## Puffs per 676 tiles (the draft's 28: 18 over water, the rest by the trees).
@export var mist_count := 28
## Alpha base + pulse x sin (the draft's 0.09 + 0.04 sin).
@export var mist_alpha := 0.09
@export var mist_pulse := 0.04
@export var mist_color := Color8(214, 226, 200)

@export_group("Fireflies")
@export var fireflies := true
## Fireflies per 676 tiles round the trees (the draft's 120).
@export var firefly_count := 120

@export_group("Grade")
## The whole picture multiplied by this (the draft's #c4d4bc); white = none.
@export var grade := Color8(196, 212, 188)
## The vignette's darkest alpha at the corners (the draft's 0.6), its colour.
@export_range(0.0, 1.0) var vignette := 0.6
@export var vignette_color := Color8(4, 10, 6)
