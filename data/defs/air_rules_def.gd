class_name AirRulesDef
extends Resource
## The air's rules on fire and water (air physics; the bench's R table, approved
## 2026-11-29, air-physics-abilities.md). Units: cells (16 a tile), frames (60 a second),
## heights in the bench's px. Names follow the bench's keys in snake case.

@export var fpush := 0.06 ## Fire push
@export var blow_at := 3.5 ## Blow-out above (c/f)
@export var blow := 0.05 ## Blow-out cooling
@export var fbreak := 0.2 ## Jet breakup
@export var feed := 0.012 ## Fire fanned (not used by the bench's fire step)
@export var flift := 1.0 ## Lift (fire)
@export var spin_lift := 0.5 ## Spin pick-up
@export var starve := 0.1 ## Starving
@export var wdrag := 0.1 ## Water drag
@export var spray := 1.0 ## Spray above (c/f)
@export var mist_at := 2.2 ## Drops burst into mist above (c/f)
@export var ddrag := 0.08 ## Droplet drag
@export var wlift := 1.0 ## Lift (water)
@export var ice_z := 28.0 ## Freezes above (px)
@export var ally_push := 0.15
@export var heat_amt := 60.0
@export var heat_time := 2.5
@export var ally_boost := 2.0
@export var turn_at := 0.4
@export var turn_speed := 2.6
@export var turn_heat := 1.6
@export var seek := 0.25
@export var enemy_mul := 2.5
@export var stagger := 1.5
@export var mist_wind := 0.3
@export var mist_rate := 0.15
@export var heal := 0.5
@export var heal_r := 6.0
@export var starve_pull := 0.35
@export var starve_spin := 0.6
@export var starve_cool := 0.25
@export var rip_t := 3.0
@export var turn_ahead := 6.0
@export var turn_chain := 25.0
@export var turn_air := 0.1
@export var turn_burn := 7.0
@export var spin_zone := 5.0
@export var spin_pull := 0.5
@export var spin_esc := 0.8
@export var spin_fling := 2.0
@export var spin_turn := 0.2
@export var spin_brake := 0.15
@export var spin_ring := 1.6
@export var spin_hold := 0.4
@export var spin_orbit := 0.8
@export var spin_keep := 0.25
@export var spin_flung_keep := 0.8
@export var neut_slow := 0.15
@export var lift_heat := 1.3
@export var lift_heat_min := 1.5
@export var suf_damp := 0.03
@export var snare_enemy := 1.6
@export var deflect_out := 0.6
@export var lock_squash := 0.45
@export var turn_near := 9.0
@export var turn_fade := 0.22
@export var turn_win := 30.0
@export var turn_keep := 0.35
@export var turn_thin := 2.0
@export var turn_min := 0.15
@export var air_drag := 0.02
@export var turn_cool := 0.3
@export var turn_own := 4.0
@export var cut_turn := 0.04
@export var cut_max := 25.0
@export var spin_heat := 30.0
@export var vortex_heat := 2.0
@export var spin_wrap := 0.25
@export var spin_top := 12.0
@export var lock_stun := 5.0
@export var eye_z := 22.0
@export var fling_v := 1.6
@export var sphere_heat := 40.0
@export var up_z := 78.0
@export var up_x := 2.5
@export var slam_v := 4.0
@export var slam_push := 2.0
@export var tor_pull := 0.8
@export var tor_lift := 0.12
@export var tor_top := 20.0
@export var tor_sources := 3.0
@export var tor_src := 0.05
@export var tor_heat := 0.7
@export var tor_heal_r := 32.0
@export var area_heal_r := 14.0
@export var breath_heal := 3.0
@export var rain_heal := 1.0

## The values a shader takes (fire_core's r_* uniforms).
func shader_params() -> Dictionary:
	return {"r_fpush": fpush, "r_blow_at": blow_at, "r_blow": blow, "r_fbreak": fbreak, "r_flift": flift,
			"r_spin_lift": spin_lift, "r_starve": starve, "r_ally_push": ally_push, "r_heat_amt": heat_amt,
			"r_enemy_mul": enemy_mul, "r_air_drag": air_drag, "r_spin_top": spin_top, "r_spin_wrap": spin_wrap,
			"r_spin_heat": spin_heat}
