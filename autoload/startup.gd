class_name Startup
extends RefCounted
## Start-up timing (debug builds): what each stage of loading took, printed to the
## Output panel as "STARTUP <stage>: <ms> ms (at <ms since launch>)". To find what makes
## starting the game slow on a given machine.


static func mark(stage: String, since_ms: int) -> void:
	if not OS.is_debug_build():
		return
	var now := Time.get_ticks_msec()
	print("STARTUP %s: %d ms (at %d ms since launch)" % [stage, now - since_ms, now])
