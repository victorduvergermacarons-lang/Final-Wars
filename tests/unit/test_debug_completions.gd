extends GutTest
## PT-52 (2026-12-09): what Tab offers in the debug console.


func test_commands_by_prefix() -> void:
	assert_eq(DebugCommands.completions("", ContentDB).size(), DebugCommands.COMMANDS.size(), "all of them")
	assert_eq(DebugCommands.completions("ma", ContentDB), ["mastery", "master"] as Array[String])
	assert_eq(DebugCommands.completions("HE", ContentDB), ["help", "heal"] as Array[String], "any case, in help's order")


func test_arguments_per_command() -> void:
	var zones := DebugCommands.completions("goto ", ContentDB)
	assert_eq(zones.size(), ContentDB.zones.size(), "every zone")
	assert_has(zones, "crossing")
	assert_eq(DebugCommands.completions("mastery w", ContentDB), ["Water"] as Array[String])
	assert_has(DebugCommands.completions("spawn ", ContentDB), "wolf")
	assert_has(DebugCommands.completions("master f0", ContentDB), "F07")
	assert_eq(DebugCommands.completions("heal x", ContentDB), [] as Array[String], "heal takes nothing")
	assert_eq(DebugCommands.completions("goto crossing x", ContentDB), [] as Array[String], "first argument only")


func test_common_start() -> void:
	assert_eq(DebugCommands.common_start(["master", "mastery"] as Array[String]), "master")
	assert_eq(DebugCommands.common_start(["deepcut", "deepcut_road"] as Array[String]), "deepcut")
	assert_eq(DebugCommands.common_start([] as Array[String]), "")
