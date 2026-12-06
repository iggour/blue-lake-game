extends Node2D
## Start screen and chapter select (2026-11-26, user: every part playable on its own for testing).
## 序章一 opens the picture book; each chapter-one room starts the museum scene at that room the way a
## save does (save_game.gd pending_load -> main.gd _apply_checkpoint). Words from data/dialogue_prologue.md.

const DialogueScript = preload("res://scripts/dialogue_script.gd")
const SaveGameScript := preload("res://scripts/save_game.gd")
const DIALOGUE_PATH := "res://data/dialogue_prologue.md"
const FONT_PATH := "res://assets/fonts/candidates/LXGWWenKai-Regular.ttf"
const TITLE_FONT_PATH := "res://assets/fonts/candidates/NotoSerifCJKsc-Light.otf"
const PROLOGUE_SCENE := "res://scenes/prologue/prologue_book.tscn"
const MUSEUM_SCENE := "res://scenes/main/prototype_01.tscn"
const PrologueBook := preload("res://scripts/prologue_book.gd")

const BG := Color("15171c")
const TEXT := Color(0.86, 0.84, 0.78)
const LAN_BLUE := Color("0078d7")
const ROW_H := 36.0
const LIST_POS := Vector2(476, 196)

var lines: Dictionary = {}
var font: Font
var title_font: Font
var items: Array = []   # [label id, action]
var sel := 0
var time := 0.0

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	lines = DialogueScript.load_file(DIALOGUE_PATH)
	font = load(FONT_PATH) as Font if ResourceLoader.exists(FONT_PATH) else ThemeDB.fallback_font
	title_font = load(TITLE_FONT_PATH) as Font if ResourceLoader.exists(TITLE_FONT_PATH) else font
	if SaveGameScript.exists():
		items.append(["select.continue", "continue"])
	items.append(["select.prologue", "prologue"])
	items.append(["select.prologue2", "prologue2"])
	for room in ["s01", "s02", "s04", "s06"]:   # chapter one in four parts
		items.append(["select." + room, room])

func _t(id: String) -> String:
	return String(lines.get(id, id))

func _process(delta: float) -> void:
	time += delta
	queue_redraw()

func _row_rect(i: int) -> Rect2:
	return Rect2(LIST_POS + Vector2(-40, i * ROW_H - 26), Vector2(300, ROW_H))

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		for i in items.size():
			if _row_rect(i).has_point(get_global_mouse_position()):
				sel = i
		return
	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		match key.keycode:
			KEY_UP, KEY_W:
				sel = (sel - 1 + items.size()) % items.size()
			KEY_DOWN, KEY_S:
				sel = (sel + 1) % items.size()
			KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				start(items[sel][1])
	var btn := event as InputEventMouseButton
	if btn and btn.pressed and btn.button_index == MOUSE_BUTTON_LEFT:
		for i in items.size():
			if _row_rect(i).has_point(get_global_mouse_position()):
				start(items[i][1])

func start(action: String) -> void:
	match action:
		"prologue":
			PrologueBook.start_at = ""
			get_tree().change_scene_to_file(PROLOGUE_SCENE)
		"prologue2":
			PrologueBook.start_at = "p2title"
			get_tree().change_scene_to_file(PROLOGUE_SCENE)
		"continue":
			SaveGameScript.pending_load = SaveGameScript.read()
			get_tree().change_scene_to_file(MUSEUM_SCENE)
		_:
			SaveGameScript.pending_load = {"room": action, "route": "past"}
			get_tree().change_scene_to_file(MUSEUM_SCENE)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(1152, 648)), BG)
	var title := _t("select.title")
	var tw := title_font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 48).x
	draw_string(title_font, Vector2(576 - tw * 0.5, 120), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 48, TEXT)
	for i in items.size():
		var y := LIST_POS.y + i * ROW_H
		var on := i == sel
		var col := TEXT if on else Color(TEXT, 0.5)
		if on:
			var a := 0.6 + 0.4 * sin(time * 4.0)
			draw_colored_polygon(PackedVector2Array([Vector2(LIST_POS.x - 26, y - 13), Vector2(LIST_POS.x - 26, y - 3), Vector2(LIST_POS.x - 18, y - 8)]), Color(LAN_BLUE, a))
		draw_string(font, Vector2(LIST_POS.x, y), _t(items[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, col)
	var note := _t("select.note")
	var nw := font.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	draw_string(font, Vector2(576 - nw * 0.5, 610), note, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(TEXT, 0.4))
