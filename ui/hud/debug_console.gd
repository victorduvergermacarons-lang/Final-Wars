class_name DebugConsole
extends PanelContainer
## Debug console (`): type a command and press Enter; the host runs it on your
## hero (debug builds only). "help" lists the commands. Up/Down recall earlier lines.
## The log keeps its last MAX_LINES lines and scrolls (PT-12, 2026-12-09): the mouse
## wheel, Page Up / Page Down, or the right stick; it follows new lines.
## Tab completes the word being typed (PT-52): a command, then its first argument
## (zones for goto, trees, enemies, ability ids); with several matches it fills in
## what they share and lists them.

const MAX_LINES := 300
## The log's height: about this many lines show at once.
const LOG_HEIGHT := 320.0

var hud: Hud
var input: LineEdit
var _log: RichTextLabel
var _lines: PackedStringArray = []
var _history: PackedStringArray = []
var _history_at := 0


func _init(p_hud: Hud) -> void:
	hud = p_hud
	custom_minimum_size = Vector2(560, 0)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.03, 0.03, 0.05, 0.92)
	bg.set_content_margin_all(8)
	add_theme_stylebox_override("panel", bg)
	var box := VBoxContainer.new()
	add_child(box)
	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_active = true
	_log.scroll_following = true
	_log.custom_minimum_size = Vector2(540, LOG_HEIGHT)
	box.add_child(_log)
	input = LineEdit.new()
	input.placeholder_text = "Debug command (help for the list) — ` to close"
	input.text_submitted.connect(_submit)
	input.gui_input.connect(_on_input_key)
	box.add_child(input)
	print_line("[color=#a8a8b0]Debug console. Type help.[/color]")


func open() -> void:
	visible = true
	input.grab_focus.call_deferred()


func _process(delta: float) -> void:
	if visible:
		PadNavigation.stick_scroll(_log, delta)


## Scrolls the log by `pages` of its height (negative: up).
func scroll_pages(pages: float) -> void:
	PadNavigation.scroll_text(_log, pages * _log.size.y * 0.8)


func close() -> void:
	visible = false
	input.release_focus()


func print_line(text: String) -> void:
	_lines.append(text)
	if _lines.size() > MAX_LINES:
		_lines = _lines.slice(_lines.size() - MAX_LINES)
	_log.text = "\n".join(_lines)


## A debug event from the host for our hero.
func show_result(e: Dictionary) -> void:
	var color := "#5fe36b" if e.get("ok", false) else "#ff6b5b"
	for line in String(e.get("text", "")).split("\n"):
		print_line("[color=%s]%s[/color]" % [color, line.replace("[", "[lb]")])


## Tab: completes the last word of the line from DebugCommands.completions. One
## match: filled in, then a space. Several: filled in as far as they agree, and
## listed in the log. None: says so.
func complete() -> void:
	var line := input.text.left(input.caret_column) if input.caret_column > 0 else input.text
	var options := DebugCommands.completions(line, ContentDB)
	var last_space := line.rfind(" ")
	var head := line.left(last_space + 1)
	var typed := line.substr(last_space + 1)
	if options.is_empty():
		print_line("[color=#a8a8b0]No match for '%s'.[/color]" % typed.replace("[", "[lb]"))
		return
	var fill := options[0] + " " if options.size() == 1 else DebugCommands.common_start(options)
	if fill.length() < typed.length():
		fill = typed
	input.text = head + fill
	input.caret_column = input.text.length()
	if options.size() > 1:
		print_line("[color=#a8a8b0]%s[/color]" % "  ".join(options))


func _submit(text: String) -> void:
	var line := text.strip_edges()
	input.clear()
	if line == "":
		return
	_history.append(line)
	_history_at = _history.size()
	print_line("> " + line.replace("[", "[lb]"))
	# The cursor goes with every line (`fx` plays toward it).
	hud.session.send_intent({"type": "debug", "line": line.left(200), "aim": hud.input.mouse_point(null)})


func _on_input_key(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed:
		return
	match event.physical_keycode:
		KEY_QUOTELEFT, KEY_ESCAPE:
			close()
			input.accept_event()
		KEY_TAB:
			complete()
			input.accept_event()
		KEY_PAGEUP, KEY_PAGEDOWN:
			scroll_pages(-1.0 if event.physical_keycode == KEY_PAGEUP else 1.0)
			input.accept_event()
		KEY_UP:
			if not _history.is_empty():
				_history_at = maxi(_history_at - 1, 0)
				input.text = _history[_history_at]
				input.caret_column = input.text.length()
			input.accept_event()
		KEY_DOWN:
			_history_at = mini(_history_at + 1, _history.size())
			input.text = _history[_history_at] if _history_at < _history.size() else ""
			input.caret_column = input.text.length()
			input.accept_event()
