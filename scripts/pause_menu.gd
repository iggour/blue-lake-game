extends CanvasLayer
## ESC menu (2026-11-12, user). ESC outside a close-up pauses the game and shows this:
## 继续 / 存档 / 读档 / 章节选择 / 退出到桌面. ESC again (or 继续) closes it. Keyboard (arrows + Enter) and mouse
## both work. Words come from data/dialogue_ch1.md via setup(); main.gd connects the signals.

signal resume_requested
signal save_requested
signal load_requested
signal chapters_requested
signal quit_requested

var buttons: Array[Button] = []
var note: Label
var load_button: Button
var prev_mouse_mode := Input.MOUSE_MODE_VISIBLE

func setup(words: Dictionary) -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.03, 0.72)
	dim.position = Vector2.ZERO
	dim.size = Vector2(1152, 648)
	add_child(dim)
	var box := VBoxContainer.new()
	box.position = Vector2(476, 228)
	box.size = Vector2(200, 200)
	box.add_theme_constant_override("separation", 14)
	add_child(box)
	for pair in [["resume", resume_requested], ["save", save_requested], ["load", load_requested], ["chapters", chapters_requested], ["quit", quit_requested]]:
		var b := Button.new()
		b.text = String(words.get(pair[0], pair[0]))
		b.flat = true
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.focus_mode = Control.FOCUS_ALL
		b.add_theme_font_size_override("font_size", 22)
		b.add_theme_color_override("font_color", Color(0.86, 0.84, 0.78, 0.8))
		b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
		b.add_theme_color_override("font_focus_color", Color(1, 1, 1))
		b.add_theme_color_override("font_disabled_color", Color(0.86, 0.84, 0.78, 0.25))
		var sig: Signal = pair[1]
		b.pressed.connect(func(): sig.emit())
		box.add_child(b)
		buttons.append(b)
		if pair[0] == "load":
			load_button = b
	note = Label.new()
	note.position = Vector2(326, 452)
	note.size = Vector2(500, 30)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_size_override("font_size", 14)
	note.add_theme_color_override("font_color", Color(0.86, 0.84, 0.78, 0.55))
	add_child(note)
	hide()

func open(can_load: bool) -> void:
	note.text = ""
	load_button.disabled = not can_load
	prev_mouse_mode = Input.mouse_mode
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	show()
	buttons[0].grab_focus()

func close() -> void:
	hide()
	Input.set_mouse_mode(prev_mouse_mode)

func set_note(text: String, can_load: bool) -> void:
	note.text = text
	load_button.disabled = not can_load

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("cancel"):
		get_viewport().set_input_as_handled()
		resume_requested.emit()
