extends SceneTree
## Prints every sound key the game knows (SoundCatalog), one per line, with the
## file it plays: godot --headless --path . -s res://tools/dump_sound_keys.gd
func _init() -> void:
	await process_frame
	var cat := SoundCatalog.new(root.get_node("ContentDB"))
	var cfg: AudioConfig = root.get_node("Audio").config
	for k in cat.keys():
		print("KEY\t%s\t%s" % [k, cfg.file_for(k)])
	quit()
