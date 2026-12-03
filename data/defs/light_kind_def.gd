class_name LightKindDef
extends Resource
## One kind of light (a wall torch, a Sunstone lamp, fire from an ability): its colour,
## how strong it is by day and by night, how far it reaches and how it flickers.

@export var color: Color = Color(1.0, 0.6, 0.25)
## Strength (PointLight2D.energy) at full day and at full night.
@export var energy_day: float = 0.3
@export var energy_night: float = 1.2
## How far it reaches, in tiles (the radius across the screen).
@export var radius_tiles: float = 4.0
## Flicker: the strength wanders by up to this share (0 = steady), this many times a second.
@export var flicker_amount: float = 0.15
@export var flicker_speed: float = 7.0
## Its radius wavers with the flicker by this share.
@export var flicker_radius: float = 0.04
## Blocked by walls and cliffs.
@export var casts_shadows: bool = true
