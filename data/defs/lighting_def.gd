class_name LightingDef
extends Resource
## A map's lighting (lighting prototype, 2026-11-30): the day and night cycle, the
## light kinds its lamps, torches and fire abilities use, shadows and normal maps.
## Every number lives here so it can be tuned without code. A map without one
## (ZoneDef.lighting = null) is drawn exactly as before.

@export_group("Day and night")
## One whole day (dawn, day, dusk, night) in seconds of game time.
@export var cycle_seconds: float = 120.0
## The tint over the whole map through the day: at each point of the cycle (0 to 1,
## 0 = dawn) its colour, blended smoothly in between. White = the art as drawn.
@export var tint_times: PackedFloat32Array = PackedFloat32Array([0.0, 0.1, 0.45, 0.55, 0.65, 0.95])
@export var tint_colors: PackedColorArray = PackedColorArray([
	Color(0.86, 0.72, 0.7), Color(1, 1, 1), Color(1, 1, 1), Color(0.95, 0.62, 0.48),
	Color(0.3, 0.34, 0.52), Color(0.3, 0.34, 0.52)])
## How much of a night it is at the same points (0 = full day, 1 = full night): lights
## blend from their day energy to their night energy, sun shadows fade.
@export var night_amounts: PackedFloat32Array = PackedFloat32Array([0.4, 0.0, 0.0, 0.5, 1.0, 1.0])

@export_group("Lights")
## Light kinds by name (ZoneSprite.light, fire abilities): LightKindDef.
@export var kinds: Dictionary = {}
## The kind fire abilities (Fire tree projectiles and effects) carry.
@export var fire_kind: StringName = &"fire"
## The most moving fire lights shown at once.
@export var max_fire_lights: int = 8
## Lights are ellipses squashed to the 2:1 view: height / width.
@export var light_squash: float = 0.5

@export_group("Shadows")
## Walls and cliffs block light (their top edges cast shadows).
@export var shadows_enabled: bool = true
## 0 = hard edges, 1 = PCF5, 2 = PCF13 (softest, dearest).
@export_range(0, 2) var shadow_filter: int = 1
## Blur of the shadow edge (Godot's shadow_filter_smooth).
@export var shadow_smooth: float = 2.0
## Only height steps of at least this many levels block light (a kerb doesn't).
@export var occluder_min_step: int = 2
## Sun shadows by day: tall things cast a soft shadow along `sun_dir` (grid units per
## level of height), darkening the ground by `sun_shadow_alpha` at full day.
@export var sun_shadows: bool = true
@export var sun_dir: Vector2 = Vector2(0.55, 0.15)
@export var sun_shadow_alpha: float = 0.28
## Units cast a shadow away from the brightest light near them (Combat-5): its darkness,
## length (art px per unit of light strength) and how strong a light must be.
@export var unit_shadows: bool = true
@export var unit_shadow_alpha: float = 0.45
@export var unit_shadow_length: float = 18.0
@export var unit_shadow_min_energy: float = 0.4

@export_group("Saver (cheaper lighting)")
## The cheaper ways to draw this lighting (WorldLighting.cost; Escape menu, Gameplay test).
## Saver: only these light kinds cast shadows (the big lamps; torches and fire light
## things but cast none), with a smaller shadow texture.
@export var saver_shadow_kinds: PackedStringArray = PackedStringArray(["sunstone", "fire_lamp"])
@export var saver_shadow_atlas: int = 1024
## The shadow texture's size at full cost (Godot's default).
@export var full_shadow_atlas: int = 2048
## Saver: fire lights within this many tiles of each other merge into one, and at most
## this many are shown (the brightest).
@export var fire_merge_tiles: float = 2.5
@export var saver_fire_lights: int = 4
## Saver with fire glow: fire gives no real light at all; a soft glow is painted over the
## world where it burns (one cheap picture each), this bright.
@export var glow_strength: float = 0.45

@export_group("Height")
## Each level a tile lies below the highest ground of the map darkens it a little
## (lower ledges and pits look deeper), times the night amount plus `depth_by_day`.
@export var depth_darken_per_level: float = 0.04
@export var depth_by_day: float = 0.35

@export_group("Normal maps")
## Use the `_n.png` normal maps next to sprites and tiles where they exist.
@export var normal_maps: bool = true
## The light's height above the ground for normal-mapped shading (Light2D.height).
@export var normal_light_height: float = 1.6


## The tint at day time `t` (0 to 1).
func tint_at(t: float) -> Color:
	return _blend_color(t)


## How much of a night it is at day time `t` (0 to 1).
func night_at(t: float) -> float:
	return _blend_float(night_amounts, t)


func kind(name: StringName) -> LightKindDef:
	return kinds.get(name)


## Where in the day the clock `seconds` falls (0 to 1), shifted by `offset` (0 to 1).
func day_time(seconds: float, offset: float = 0.0) -> float:
	if cycle_seconds <= 0.0:
		return offset
	return fposmod(seconds / cycle_seconds + offset, 1.0)


func _segment(t: float) -> Array:
	var n := tint_times.size()
	if n == 0:
		return [0, 0, 0.0]
	for i in n:
		var a := tint_times[i]
		var b := tint_times[(i + 1) % n] + (1.0 if i == n - 1 else 0.0)
		var tt := t if t >= a else t + 1.0
		if tt >= a and tt < b:
			return [i, (i + 1) % n, smoothstep(0.0, 1.0, (tt - a) / maxf(0.0001, b - a))]
	return [n - 1, 0, 0.0]


func _blend_color(t: float) -> Color:
	var s := _segment(t)
	if tint_colors.is_empty():
		return Color.WHITE
	return tint_colors[s[0]].lerp(tint_colors[s[1]], s[2])


func _blend_float(values: PackedFloat32Array, t: float) -> float:
	var s := _segment(t)
	if values.is_empty():
		return 0.0
	return lerpf(values[s[0]], values[s[1]], s[2])
