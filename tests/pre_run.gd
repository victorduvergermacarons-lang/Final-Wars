extends GutHookScript
## Runs before every test: the tests describe the classic rules (timing bars, cast
## times, wind-ups, a 1 s global cooldown), so the temporary instant hero combat
## (CombatRules.action_combat, on in the game) is turned off; tests of the new
## controls turn it on themselves.


func run() -> void:
	ContentDB.rules.action_combat = false
	# Tests are written for the abilities' own mana costs; the game uses a quarter of
	# them (mana_cost_scale, 2026-11-29). A test of the scale sets it back itself.
	ContentDB.rules.mana_cost_scale = 1.0
	ContentDB._scale_mana_costs()
