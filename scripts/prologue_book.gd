extends Node2D
## 序章一 as an interactive picture book. The book on the desk is 《蓝湖》 itself: blue cover, paper
## pages printed in two inks (black and a print blue); the flowers turning red is the only third colour.
## The caption boxes are LAN telling the story in the third person. Her only tells: her captions are
## in her own blue (#0078D7, reserved for LAN), and she notices warmth, smell, what moves and what doesn't.
## Speech comes out of the speaker as a bubble; only LAN's narration sits in the box under the book.
##
## Teaching, one rule per spread (no button words on screen, a pulsing outline on what can be used, and a
## line of narration if the player is stuck for a while):
##   s1  opens on Purkinje's iron feet walking, full screen, which then shrink into the top-left panel;
##       drag the curtain open (Graham's back to us); click a panel to look closer; shake the box
##   s2  cut the tape, the box opens; screw in the bulb here, the flowers in the next panel turn red
##   s3  the two panels merge into one picture while Purkinje looks the room over, and the picture pans
##   s4  closeup of the suitcase: two latches, then lift the book out
##   s5  day turns to night outside, the view pushes in through the lit window; stay still: the outline
##       at the page edge only shows when nobody is moving
##   s6  click the mouse, it jumps into the lake
##   every spread: E, or the folded page corner, turns the page. Esc goes back to the chapter select.
##   Where someone goes through a door, the door is the page: click the handle and the page turns.
## 序章二 follows in the same book (one day: out, the street, the bar, the hotel upstream, the water
## elevator down, the bar at night):
##   p2s1  out of the shop: the front door's handle turns the page
##   p2s2  hold the mouse on the street (or hold D / →) and Graham keeps walking; the bar door turns the page
##   p2s3  the bartender (the bundle of His) reaches a tentacle into every panel: click a panel and he does
##         that panel's job (wipe, serve WD-40, take the money); then the last tentacle brings the job slip
##   p2s4  the hotel upstream: reach into the toilet and pull out what blocks it; the back door turns the page
##   p2s5  hold the valve wheel: the water drains in the next panel and the elevator cabin sinks
##   p2s6  three drinks; the page doubles, and the doubled book is LAN as she really is. She runs across
##         both pages to the old photo; click her hand to hold on, the snow comes out of the photo
## All text comes from data/dialogue_prologue.md (no Chinese in this file). Placeholder art, drawn in code.

const DialogueScript = preload("res://scripts/dialogue_script.gd")
const DIALOGUE_PATH := "res://data/dialogue_prologue.md"
const FONT_SPEECH_PATH := "res://assets/fonts/candidates/LXGWWenKai-Regular.ttf"
const FONT_NARRATION_PATH := "res://assets/fonts/candidates/NotoSerifCJKsc-Light.otf"
const UI_FONT_PATH := "res://assets/fonts/cjk_system.tres"
const MUSEUM_SCENE := "res://scenes/main/prototype_01.tscn"
const SELECT_SCENE := "res://scenes/start/chapter_select.tscn"

const VIEW := Vector2(1152, 648)
const DESK := Color("15171c")
const PAPER := Color("f1ece0")
const INK := Color("1c1c21")
const PRINT_BLUE := Color("31509c")
const NIGHT := Color("1b2647")
const SPOT_RED := Color("c63b2f")
const LAN_BLUE := Color("0078d7")

const BOOK_POS := Vector2(116, 28)
const PAGE := Vector2(460, 474)
const TEXT_RECT := Rect2(166, 516, 820, 120)
const TYPE_CPS := 28.0
const STILL_TIME := 2.6
const HINT_TIME := 9.0
const NARRATOR_ID := "p1.meta.narrator"
const LAN_NAME := "LAN"
const COLON := "："
const AUTOS := ["intro", "look", "knock", "descend", "nightfall", "lie", "flood", "wake", "drunk", "lan_run", "sink", "fade"]
## Speakers whose name stays off the bubble: who they are is for the picture to say.
const NAMELESS := ["保镖"]
const SfxScript := preload("res://scripts/sfx.gd")

var lines: Dictionary = {}
var font_speech: Font
var font_narration: Font
var spreads: Array = []
var spread_i := 0
var step_i := 0
var step: Dictionary = {}
var text_id := ""
var text_who := ""
var text_body := ""
var shown := 0.0
var hint_id := ""
var waiting := ""
var wait_t := 0.0
var can_turn := false
var turning := false
var turn_t := 0.0
var turn_time := 0.7
var closeup := ""
var closeup_t := 0.0
var mouse := Vector2(576, 300)
var time := 0.0
var idle_t := 0.0
var leave_to_scene := true   # tests turn this off so the last page does not load the museum
var finished := false
## Set by the chapter select before loading this scene: the spread id to open at ("" = the cover).
static var start_at := ""

# story state
var curtain_open := 0.0
var dragging := false
var drag_x := 0.0
var knock_t := 0.0
var rattle_t := 0.0
var box_cut := false
var box_open := 0.0
var bulb_turns := 0
var bulb_spin := 0.0
var lamp_lit := false
var flower_red := 0.0
var merge := 0.0
var pan := 0.5
var pan_target := 0.5
var latches := [false, false]
var case_open := 0.0
var book_lift := 0.0
var dusk := 0.0
var window_lit := 0.0
var zoom := 1.0
var night_in := false
var moon_t := 0.0
var lan_alpha := 0.0
var lan_hold := 0.0
var lan_leaving := false
var mouse_jump := -1.0
var ripple := -1.0
var descend_t := -1.0
var walk_bob := 0.0
var bar_act := {"wipe": -1.0, "serve": -1.0, "pay": -1.0, "job": -1.0}
var toilet_t := -1.0
var valve_turn := 0.0
var sips := 0
var sip_t := 0.0
var drunk := 0.0
var lan_true := 0.0
var lan_run := 0.0
var water_rise := 0.0
var fade := 0.0
## Paper grain and print specks laid over the whole book, so the flat ink and blue read as printed.
var paper_grain: Texture2D
var sfx: Node
var knock_hit := 0.0      # 1 on each knock at the door, falling off fast: the screws in the tin jump with it
var knocks_done := 0
var stair_last := -1
var carry_t := -1.0       # Graham carrying the book up the stairs, once the player clicks her
## The night page: the player drags where the moonlight falls, from Graham (0) to the book (1).
var moon_x := 0.5
var moon_show := ""       # what the moonlight is showing up close right now (the waiting step's name)
var moon_hold := -1.0     # how long it has been showing it; -1 while the light is free to move
var asleep := 0.0         # 0 sitting up, 1 lying down asleep
var flood := 0.0          # the book melting into a lake that fills the room
var wake := 0.0           # the dream page opening like an eye


func _ready() -> void:
	lines = DialogueScript.load_file(DIALOGUE_PATH)
	_load_fonts()
	_build_spreads()
	sfx = SfxScript.new()
	sfx.name = "Sfx"
	add_child(sfx)
	if ResourceLoader.exists("res://assets/prologue/paper_grain.png"):
		paper_grain = load("res://assets/prologue/paper_grain.png")
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	if start_at != "":
		for i in spreads.size():
			if spreads[i]["id"] == start_at:
				spread_i = i
		start_at = ""
		flower_red = 1.0
	_begin_spread()

func _sfx(sound: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if sfx:
		sfx.play(sound, volume_db, pitch, 0.05)

func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _t(id: String) -> String:
	if not lines.has(id):
		push_error("dialogue_prologue.md has no line with ID " + id)
		return id
	return lines[id]


## --- The book ----------------------------------------------------------------------------------
## page: "L", "R", or "F" (one picture across both pages, drawn once, may pan or zoom).
## when: the name of a bool property; the panel shows only while it is true ("!" in front: while false).
func _pn(p_name: String, page: String, x: float, y: float, w: float, h: float, when: String = "") -> Dictionary:
	return {"name": p_name, "page": page, "r": Rect2(x, y, w, h), "when": when}

func _say(id: String, panel: String, u: float, v: float, extra: Dictionary = {}) -> Dictionary:
	var d := {"t": id, "at": [panel, u, v]}
	d.merge(extra)
	return d

func _build_spreads() -> void:
	spreads = [
		{"id": "cover", "panels": [], "steps": []},
		{"id": "s1", "panels": [_pn("feet", "L", .06, .06, .88, .3), _pn("window_l", "L", .06, .4, .88, .54),
				_pn("door", "R", .06, .06, .88, .56), _pn("sign", "R", .06, .66, .88, .28)],
			"steps": [{"a": "intro"}, {"w": "curtain"}, {"t": "p1.s1.narration"}, {"w": "door"},
				_say("p1.s1.purkinje", "door", .14, .3), _say("p1.s1.graham", "window_l", .2, .14)]},
		{"id": "s2", "panels": [_pn("window", "L", .06, .06, .88, .88), _pn("lamp", "R", .06, .06, .42, .5), _pn("flower", "R", .52, .06, .42, .5), _pn("crouch", "R", .06, .6, .88, .34)],
			"steps": [{"t": "p1.s2.narration"}, _say("p1.s2.graham", "crouch", .36, .34), _say("p1.s2.purkinje", "crouch", .72, .1),
				{"w": "box"}, {"w": "lamp"}, _say("p1.s2.after", "crouch", .36, .34)]},
		{"id": "s3", "panels": [_pn("room_wide", "F", 0, 0, 0, 0)],
			"steps": [{"a": "look"}, _say("p1.s3.purkinje", "room_wide", .46, .26), _say("p1.s3.graham", "room_wide", .6, .2),
				_say("p1.s3.purkinje2", "room_wide", .46, .26, {"pan": .85}), _say("p1.s3.graham2", "room_wide", .6, .2, {"pan": .55}),
				{"a": "knock", "pan": 1.0}], "turn_at": "room_door"},
		{"id": "s4", "panels": [_pn("guard", "L", .06, .06, .88, .88), _pn("case", "R", .06, .06, .88, .56), _pn("upstairs", "R", .06, .66, .88, .28)],
			"steps": [_say("p1.s4.graham0", "guard", .22, .97), _say("p1.s4.guard", "guard", .5, .1), {"w": "case"},
				_say("p1.s4.graham", "case", .97, .12), {"a": "descend"}, {"t": "p1.s4.leave"}, {"w": "carry"}]},
		{"id": "s5", "panels": [_pn("nightfall", "F", 0, 0, 0, 0, "!night_in"), _pn("night", "L", .06, .06, .88, .88, "night_in"), _pn("book", "R", .06, .06, .88, .88, "night_in")],
			"steps": [{"a": "nightfall"}, {"w": "moon_face"}, {"w": "moon_book"}, {"w": "moon_face2"}, {"w": "moon_book2"},
				_say("p1.s5.graham", "night", .34, .36), {"a": "lie"}, {"t": "p1.s5.sleep"}, {"w": "moon_sleep"}, {"w": "moon_melt"},
				{"a": "flood"}]},
		{"id": "s6", "panels": [_pn("lake_l", "L", .06, .06, .94, .88), _pn("lake_r", "R", 0, .06, .94, .88)],
			"steps": [{"a": "wake"}, _say("p1.s6.lan", "lake_l", .38, .2), {"w": "mouse"}, {"t": "p1.s6.end"}]},
		{"id": "p2title", "panels": [], "steps": []},
		{"id": "p2s1", "panels": [_pn("dress", "L", .06, .06, .88, .88), _pn("front_door", "R", .06, .06, .88, .88)],
			"steps": [{"t": "p2.s1.narration"}, _say("p2.s1.graham", "dress", .5, .1)], "turn_at": "front_door"},
		{"id": "p2s2", "panels": [_pn("street_wide", "F", 0, 0, 0, 0)],
			"steps": [{"t": "p2.s2.narration"}, {"w": "walk_half"}, _say("p2.s2.robot", "street_wide", .4, .56),
				_say("p2.s2.graham", "graham_street", 0, 0), {"w": "walk_end"}], "turn_at": "bar_door", "pan0": 0.0},
		{"id": "p2s3", "panels": [_pn("bar_wipe", "L", .06, .06, .88, .42), _pn("bar_serve", "L", .06, .52, .88, .42),
				_pn("bar_pay", "R", .06, .06, .88, .42), _pn("bar_job", "R", .06, .52, .88, .42)],
			"steps": [{"t": "p2.s3.narration"}, {"w": "bar"}, _say("p2.s3.bartender", "bartender", 0, 0), {"w": "job"},
				_say("p2.s3.graham", "bar_job", .26, .3)]},
		{"id": "p2s4", "panels": [_pn("hotel_hall", "L", .06, .06, .88, .88), _pn("toilet", "R", .06, .06, .88, .88)],
			"steps": [{"t": "p2.s4.narration"}, _say("p2.s4.desk", "hotel_hall", .74, .3), {"w": "toilet"},
				_say("p2.s4.graham", "toilet", .14, .2)], "turn_at": "hotel_back"},
		{"id": "p2s5", "panels": [_pn("shaft", "L", .06, .06, .88, .88), _pn("valve", "R", .06, .06, .88, .88)],
			"steps": [{"t": "p2.s5.narration"}, {"w": "valve"}, _say("p2.s5.graham", "valve", .2, .14)]},
		{"id": "p2s6", "panels": [_pn("night_counter", "L", .06, .06, .88, .88), _pn("night_photo", "R", .06, .06, .88, .88)],
			"steps": [{"t": "p2.s6.narration"}, _say("p2.s6.bartender", "night_counter", .9, .1), {"w": "drink"},
				_say("p2.s6.graham", "night_counter", .2, .3), {"w": "drink_more"}, {"a": "drunk"}, {"t": "p2.s6.drunk"},
				_say("p2.s6.lan", "lan_true", 0, 0), _say("p2.s6.graham2", "night_counter", .2, .3), {"a": "lan_run"},
				{"t": "p2.s6.photo"}, _say("p2.s6.graham3", "night_counter", .2, .3), {"w": "grab"}, {"a": "sink"},
				{"t": "p2.s6.end"}, {"a": "fade"}]},
	]

func _wide_rect() -> Rect2:
	return Rect2(BOOK_POS + Vector2(.06, .06) * PAGE, Vector2(PAGE.x * 2 - .12 * PAGE.x, .88 * PAGE.y))

func _panel_rect(p: Dictionary) -> Rect2:
	if p["page"] == "F":
		return _wide_rect()
	var origin := BOOK_POS if p["page"] == "L" else BOOK_POS + Vector2(PAGE.x, 0)
	var f: Rect2 = p["r"]
	return Rect2(origin + f.position * PAGE, f.size * PAGE)

func _panel_shown(p: Dictionary) -> bool:
	var w: String = p["when"]
	if w == "":
		return true
	if w.begins_with("!"):
		return not bool(get(w.substr(1)))
	return bool(get(w))

func _rect_of(p_name: String) -> Rect2:
	for p in spreads[spread_i]["panels"]:
		if p["name"] == p_name:
			return _panel_rect(p)
	return Rect2()

## Where a picture is drawn: bigger than its frame when it pans or zooms (the frame crops it).
func _world_rect(p_name: String, r: Rect2) -> Rect2:
	match p_name:
		"room_wide":
			var w := r.size.x * 1.7
			return Rect2(r.position.x - pan * (w - r.size.x), r.position.y, w, r.size.y)
		"street_wide":
			var ws := r.size.x * 2.6
			return Rect2(r.position.x - pan * (ws - r.size.x), r.position.y, ws, r.size.y)
		"nightfall":
			var c := _p(r, .6, .36)
			return Rect2(c + (r.position - c) * zoom, r.size * zoom)
	return r

func _corner_rect() -> Rect2:
	return Rect2(BOOK_POS + PAGE * Vector2(2, 1) - Vector2(56, 56), Vector2(56, 56))

## What turns the page: the folded corner, or on spreads where someone goes through a door, that door.
func _turn_rect() -> Rect2:
	match String(spreads[spread_i].get("turn_at", "")):
		"front_door":
			var r := _rect_of("front_door")
			return Rect2(_p(r, .78, .52) - Vector2(22, 22), Vector2(44, 44))
		"room_door":
			var w := _world_rect("room_wide", _wide_rect())
			return Rect2(_p(w, .955, .3), w.size * Vector2(.04, .3))
		"bar_door":
			var w := _world_rect("street_wide", _wide_rect())
			return Rect2(_p(w, .9, .45), w.size * Vector2(.06, .43))
		"hotel_back":
			var r := _rect_of("hotel_hall")
			return Rect2(_p(r, .04, .34), r.size * Vector2(.12, .5))
	return _corner_rect()

func _graham_street_u() -> float:
	return (pan * 1.6 + 0.35) / 2.6


## --- Steps: a spread is a list of lines to read, things to do, and little films -----------------
func _begin_spread() -> void:
	pan = float(spreads[spread_i].get("pan0", 0.5))
	pan_target = pan
	step_i = 0
	waiting = ""
	_run_step()

func _run_step() -> void:
	text_id = ""
	hint_id = ""
	var steps: Array = spreads[spread_i]["steps"]
	if step_i >= steps.size():
		step = {}
		can_turn = not finished
		return
	step = steps[step_i]
	if step.has("pan"):
		pan_target = step["pan"]
	if step.has("t"):
		_show(step["t"])
		match String(step.get("fx", "")):
			"knock":
				knock_t = 1.4
			"descend":
				descend_t = 0.0
	else:
		waiting = step["w"] if step.has("w") else step["a"]
		wait_t = 0.0
		idle_t = 0.0

func _show(id: String) -> void:
	text_id = id
	var full := _t(id)
	var i := full.find(COLON)
	text_who = ""
	text_body = full
	if i > 0 and i <= 6:
		text_who = full.substr(0, i)
		text_body = full.substr(i + 1)
	shown = 0.0

func _complete(what: String) -> void:
	if waiting != what:
		return
	waiting = ""
	step_i += 1
	_run_step()

## E or a click: finish the line being typed, else the next line, else turn the page.
func _primary() -> void:
	if waiting in AUTOS:
		_skip_auto()
		return
	if text_id != "":
		if shown < text_body.length():
			shown = text_body.length()
		else:
			step_i += 1
			_run_step()
	elif can_turn:
		_start_turn()

func _skip_auto() -> void:
	match waiting:
		"intro":
			wait_t = maxf(wait_t, 3.4)
		"look":
			wait_t = maxf(wait_t, 4.2)
		"knock":
			wait_t = maxf(wait_t, 2.2)
		"lie":
			wait_t = maxf(wait_t, 1.0)
		"flood":
			wait_t = maxf(wait_t, 3.6)
		"wake":
			wait_t = maxf(wait_t, 1.6)
		"descend":
			descend_t = 1.0
		"nightfall":
			wait_t = maxf(wait_t, 4.8)
		"drunk":
			wait_t = maxf(wait_t, 2.6)
		"lan_run":
			wait_t = maxf(wait_t, 2.2)
		"sink":
			wait_t = maxf(wait_t, 2.6)
		"fade":
			wait_t = maxf(wait_t, 1.6)

func _start_turn() -> void:
	if turning:
		return
	if spread_i >= spreads.size() - 1:
		can_turn = false
		if leave_to_scene:
			get_tree().change_scene_to_file(MUSEUM_SCENE)
		return
	can_turn = false
	turning = true
	turn_t = 0.0


## --- Input -------------------------------------------------------------------------------------
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var before := mouse
		mouse = get_global_mouse_position()
		if dragging:
			_drag(mouse.x - before.x)
		_on_activity()
		return
	var key := event as InputEventKey
	var btn := event as InputEventMouseButton
	if btn != null and not btn.pressed and btn.button_index == MOUSE_BUTTON_LEFT:
		dragging = false
		return
	var key_down := key != null and key.pressed and not key.echo
	var btn_down := btn != null and btn.pressed
	if not (key_down or btn_down):
		return
	_on_activity()
	if turning:
		return
	var go := key_down and key.keycode in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]
	var esc := key_down and key.keycode == KEY_ESCAPE
	var back := esc or (btn_down and btn.button_index == MOUSE_BUTTON_RIGHT)
	var click := btn_down and btn.button_index == MOUSE_BUTTON_LEFT
	if click:
		mouse = get_global_mouse_position()
	if closeup != "":
		if go or back or (click and not _closeup_rect().has_point(mouse)):
			_close_closeup()
		elif click:
			_closeup_click(mouse)
		return
	if esc:
		get_tree().change_scene_to_file(SELECT_SCENE)
		return
	if click and _click_world(mouse):
		return
	if go or click:
		_primary()

func _on_activity() -> void:
	idle_t = 0.0
	if waiting == "still" and lan_alpha >= 1.0 and lan_hold >= 0.8:
		lan_leaving = true

func _drag(dx: float) -> void:
	if waiting.begins_with("moon") and moon_hold < 0.0:
		var span := _rect_of("night").get_center().distance_to(_rect_of("book").get_center())
		moon_x = clampf(moon_x + dx / maxf(span, 1.0), 0.0, 1.0)
	elif waiting == "curtain":
		var r := _rect_of("window_l")
		curtain_open = minf(1.0, curtain_open + absf(dx) / (r.size.x * 0.6))
	elif waiting.begins_with("walk"):
		# pulling the street to the left walks Graham forward too (holding still also walks, see _process)
		pan = clampf(pan - dx / (_wide_rect().size.x * 0.9), 0.0, 1.0)
		pan_target = pan
		walk_bob += absf(dx) * 0.05

## A click on the open book. With act false it only answers whether something is there (the hand points).
func _click_world(p: Vector2, act: bool = true) -> bool:
	if can_turn and text_id == "" and _turn_rect().has_point(p):
		if act:
			_start_turn()
		return true
	match waiting:
		"moon_face", "moon_book", "moon_face2", "moon_book2", "moon_sleep", "moon_melt":
			if moon_hold < 0.0 and p.distance_to(_moon_spot()) < 70.0:
				if act:
					dragging = true
				return true
		"carry":
			var r := _rect_of("upstairs")
			if carry_t < 0.0 and Rect2(_p(r, .5, .15), r.size * Vector2(.25, .7)).has_point(p):
				if act:
					carry_t = 0.0
					_sfx("step_wood", -2.0, 0.9)
				return true
		"curtain":
			var r := _rect_of("window_l")
			if Rect2(_p(r, .3, .04), r.size * Vector2(.66, .8)).has_point(p):
				if act:
					dragging = true
					curtain_open = minf(1.0, curtain_open + 0.2)
				return true
		"door", "case":
			if _rect_of(waiting).has_point(p):
				if act:
					closeup = waiting
					closeup_t = 0.0
				return true
		"box":
			var r := _rect_of("lamp")
			if not box_cut and _tape_rect(r).grow(8).has_point(p):
				if act:
					box_cut = true
				return true
		"lamp":
			var r := _rect_of("lamp")
			if not lamp_lit and p.distance_to(_bulb_pos(r)) < _bulb_r(r) * 1.7:
				if act:
					bulb_turns += 1
					bulb_spin = 1.0
					lamp_lit = bulb_turns >= 3
				return true
		"walk_half", "walk_end":
			if _wide_rect().has_point(p):
				if act:
					dragging = true   # holding the button down keeps her walking
				return true
		"bar":
			for job in ["wipe", "serve", "pay"]:
				if bar_act[job] < 0.0 and _rect_of("bar_" + job).has_point(p):
					if act:
						bar_act[job] = 0.0
					return true
		"job":
			if _rect_of("bar_job").has_point(p):
				if act:
					bar_act["job"] = 0.0
				return true
		"toilet":
			var r := _rect_of("toilet")
			if toilet_t < 0.0 and p.distance_to(_p(r, .5, .62)) < r.size.x * 0.22:
				if act:
					toilet_t = 0.0
				return true
		"valve":
			var r := _rect_of("valve")
			if p.distance_to(_p(r, .5, .48)) < r.size.x * 0.3:
				if act:
					dragging = true   # hold to keep turning
				return true
		"drink", "drink_more":
			var r := _rect_of("night_counter")
			var cap := 2 if waiting == "drink" else 3   # two drinks, a line from Graham, then the third
			if sip_t <= 0.0 and sips < cap and _glass_rect(r).grow(14).has_point(p):
				if act:
					sips += 1
					sip_t = 1.0
				return true
		"grab":
			if p.distance_to(_lan_hand()) < 32.0:
				if act:
					_complete("grab")
				return true
		"mouse":
			if mouse_jump < 0.0 and p.distance_to(_mouse_pos()) < 36.0:
				if act:
					mouse_jump = 0.0
				return true
	return false

func _closeup_rect() -> Rect2:
	var src := _rect_of(closeup)
	if src.size.x <= 0.0:
		return Rect2()
	var s := minf(760.0 / src.size.x, 470.0 / src.size.y)
	var size := src.size * s
	return Rect2((VIEW - size) * 0.5 - Vector2(0, 30), size)

func _closeup_click(p: Vector2, act: bool = true) -> bool:
	var r := _closeup_rect()
	match closeup:
		"case":
			if case_open <= 0.0:
				for i in 2:
					if not latches[i] and p.distance_to(_latch_pos(r, i)) < r.size.x * 0.06:
						if act:
							latches[i] = true
							if latches[0] and latches[1]:
								case_open = 0.001
						return true
			elif case_open >= 1.0 and book_lift <= 0.0 and _case_book_rect(r).grow(10).has_point(p):
				if act:
					book_lift = 0.001
				return true
		"door":
			if _box_rect(r).has_point(p):
				if act:
					rattle_t = 1.0
				return true
	return false

func _close_closeup() -> void:
	var was := closeup
	closeup = ""
	if was == "door":
		_complete("door")
	elif was == "case" and book_lift > 0.0:
		_complete("case")


## --- Time --------------------------------------------------------------------------------------
func _process(delta: float) -> void:
	time += delta
	idle_t += delta
	if text_id != "" and shown < text_body.length():
		shown = minf(shown + TYPE_CPS * delta, text_body.length())
	if turning:
		turn_t += delta / turn_time
		if turn_t >= 1.0:
			turning = false
			spread_i += 1
			_begin_spread()
	if closeup != "":
		closeup_t = minf(1.0, closeup_t + delta * 4.0)
	knock_t = maxf(0.0, knock_t - delta)
	knock_hit = maxf(0.0, knock_hit - delta * 3.5)
	if carry_t >= 0.0 and carry_t < 1.0:
		carry_t = minf(1.0, carry_t + delta / 1.8)
	rattle_t = maxf(0.0, rattle_t - delta * 1.6)
	bulb_spin = maxf(0.0, bulb_spin - delta * 3.0)
	if waiting != "":
		wait_t += delta
		_process_wait(delta)
	if box_cut:
		box_open = minf(1.0, box_open + delta * 1.2)
	if lamp_lit:
		flower_red = minf(1.0, flower_red + delta * 0.7)
	if case_open > 0.0:
		case_open = minf(1.0, case_open + delta * 1.5)
	if book_lift > 0.0 and book_lift < 1.0:
		book_lift = minf(1.0, book_lift + delta * 1.4)
		if book_lift >= 1.0 and closeup == "case":
			_close_closeup()
	if waiting.begins_with("walk"):
		if dragging or Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			pan = minf(1.0, pan + delta * 0.16)
			walk_bob += delta * 40.0
		pan_target = pan
	elif waiting != "look":
		pan = move_toward(pan, pan_target, delta * 0.5)
	if descend_t >= 0.0 and descend_t < 1.0:
		descend_t = minf(1.0, descend_t + delta / 3.2)
	if waiting == "valve" and (dragging or Input.is_key_pressed(KEY_E)):
		valve_turn = minf(1.0, valve_turn + delta * 0.3)
	for job in bar_act:
		if bar_act[job] >= 0.0 and bar_act[job] < 1.0:
			bar_act[job] = minf(1.0, bar_act[job] + delta / 1.4)
	if toilet_t >= 0.0 and toilet_t < 1.0:
		toilet_t = minf(1.0, toilet_t + delta / 1.6)
	sip_t = maxf(0.0, sip_t - delta / 0.9)
	if String(spreads[spread_i]["id"]) == "p2s6" and waiting != "drunk":
		drunk = move_toward(drunk, minf(1.0, sips / 3.0) * 0.7 + (0.3 if lan_true > 0.0 else 0.0), delta * 0.4)
	if mouse_jump >= 0.0 and mouse_jump < 1.0:
		mouse_jump = minf(1.0, mouse_jump + delta / 0.7)
		if mouse_jump >= 1.0:
			ripple = 0.0
	if ripple >= 0.0:
		ripple += delta
	queue_redraw()

func _process_wait(delta: float) -> void:
	match waiting:
		"knock":
			# three knocks at the door; the door shakes and the screws in the tin jump on each one
			var hits := [0.2, 0.75, 1.3]
			while knocks_done < hits.size() and wait_t >= hits[knocks_done]:
				knock_t = 0.45
				knock_hit = 1.0
				_sfx("touch_frame", 3.0, 0.55 - knocks_done * 0.04)
				knocks_done += 1
			if wait_t >= 2.2:
				_complete("knock")
		"descend":
			# the guard goes down one stair at a time, an iron boot on each
			if descend_t < 0.0:
				descend_t = 0.0
			var k := int(descend_t * 7.0)
			if k != stair_last and k <= 5:
				stair_last = k
				_sfx("step_concrete", 0.0, 0.55)
			if descend_t >= 1.0:
				_complete("descend")
		"carry":
			if carry_t >= 1.0:
				_complete("carry")
		"moon_face", "moon_book", "moon_face2", "moon_book2", "moon_sleep", "moon_melt":
			_process_moon(delta)
		"lie":
			asleep = clampf(wait_t / 1.0, 0.0, 1.0)
			if wait_t >= 1.0:
				_complete("lie")
		"flood":
			flood = clampf(wait_t / 3.6, 0.0, 1.0)
			if wait_t >= 3.6:
				_complete("flood")
		"wake":
			wake = clampf(wait_t / 1.6, 0.0, 1.0)
			if wait_t >= 1.6:
				_complete("wake")
		"intro":
			if wait_t >= 3.4:
				_complete("intro")
		"look":
			# Purkinje looks the room over: the gutter closes, then the picture follows her eyes
			merge = clampf(wait_t / 1.0, 0.0, 1.0)
			var k := [[0.0, .5], [1.0, .5], [2.0, .08], [3.2, .92], [4.2, .5]]
			for i in range(k.size() - 1):
				if wait_t >= k[i][0] and wait_t < k[i + 1][0]:
					pan = lerpf(k[i][1], k[i + 1][1], smoothstep(k[i][0], k[i + 1][0], wait_t))
			if wait_t >= 4.2:
				merge = 1.0
				pan = .5
				pan_target = .5
				_complete("look")
		"nightfall":
			dusk = clampf(wait_t / 2.6, 0.0, 1.0)
			window_lit = clampf((wait_t - 2.5) / 0.4, 0.0, 1.0)
			zoom = 1.0 + 5.0 * pow(clampf((wait_t - 3.0) / 1.6, 0.0, 1.0), 2.0)
			if wait_t >= 4.8:
				night_in = true
				_complete("nightfall")
		"walk_half":
			if pan >= 0.42:
				dragging = false
				_complete("walk_half")
		"walk_end":
			if pan >= 0.98:
				dragging = false
				_complete("walk_end")
		"bar":
			if bar_act["wipe"] >= 1.0 and bar_act["serve"] >= 1.0 and bar_act["pay"] >= 1.0:
				_complete("bar")
		"job":
			if bar_act["job"] >= 1.0:
				_complete("job")
		"toilet":
			if toilet_t >= 1.0:
				_complete("toilet")
		"valve":
			if valve_turn >= 1.0:
				dragging = false
				_complete("valve")
		"drink":
			if sips >= 2 and sip_t <= 0.0:
				_complete("drink")
		"drink_more":
			if sips >= 3 and sip_t <= 0.0:
				_complete("drink_more")
		"drunk":
			drunk = maxf(drunk, clampf(wait_t / 2.6, 0.0, 1.0))
			lan_true = clampf((wait_t - 1.0) / 1.6, 0.0, 1.0)
			if wait_t >= 2.6:
				_complete("drunk")
		"lan_run":
			lan_run = clampf(wait_t / 2.2, 0.0, 1.0)
			if wait_t >= 2.2:
				_complete("lan_run")
		"sink":
			water_rise = clampf(wait_t / 2.6, 0.0, 1.0)
			if wait_t >= 2.6:
				_complete("sink")
		"fade":
			fade = clampf(wait_t / 1.6, 0.0, 1.0)
			if wait_t >= 1.6:
				finished = true
				_complete("fade")
				if leave_to_scene:
					get_tree().change_scene_to_file(MUSEUM_SCENE)
		"curtain":
			if curtain_open >= 1.0:
				dragging = false
				_complete("curtain")
		"box":
			if box_open >= 1.0:
				_complete("box")
		"lamp":
			if flower_red >= 1.0:
				_complete("lamp")
		"still":
			_process_still(delta)
		"mouse":
			if ripple > 2.4:
				_complete("mouse")
	var hid := ("p2.hint." if String(spreads[spread_i]["id"]).begins_with("p2") else "p1.hint.") + waiting
	if not lines.has(hid) and hid.contains("_"):
		hid = hid.substr(0, hid.rfind("_"))   # drink_more -> drink
	if waiting != "" and not (waiting in AUTOS) and wait_t >= HINT_TIME and lines.has(hid):
		hint_id = hid
	elif waiting == "":
		hint_id = ""

## The moonlight: let go of it on Graham and it shows her face, on the book and it shows the book.
## Each step wants one of the two; what it shows depends on the step (thinking, tired, asleep; the
## plain cover, the cover with a girl printed on it). On the last one the book melts instead.
func _moon_wants_book() -> bool:
	return waiting.begins_with("moon_book") or waiting == "moon_melt"

func _process_moon(delta: float) -> void:
	if moon_hold >= 0.0:
		moon_hold += delta
		if moon_hold >= 1.9:
			moon_hold = -1.0
			moon_show = ""
			_complete(waiting)
		return
	if dragging:
		return
	# let go near an end and the light settles on it
	if moon_x < 0.2:
		moon_x = move_toward(moon_x, 0.0, delta * 2.0)
	elif moon_x > 0.8:
		moon_x = move_toward(moon_x, 1.0, delta * 2.0)
	var there := moon_x >= 0.97 if _moon_wants_book() else moon_x <= 0.03
	if there:
		if waiting == "moon_melt":
			_sfx("touch_water", 0.0, 0.7)
			_complete("moon_melt")
			return
		moon_hold = 0.0
		moon_show = waiting
		_sfx("touch_paper", -4.0, 0.8)

## Where the moonlight lands: on Graham's head (sitting up, or on the pillow), or on the book.
func _moon_spot() -> Vector2:
	var n := _rect_of("night")
	var b := _rect_of("book")
	var head := _p(n, .36, .4).lerp(_p(n, .14, .62), asleep)
	return head.lerp(_p(b, .5, .66), moon_x)

func _moon_window() -> Rect2:
	var n := _rect_of("night")
	return Rect2(_p(n, .58, .08), n.size * Vector2(.28, .26))

## The beam from the window to where it lands, and the close-up it shows when it rests.
func _draw_moon() -> void:
	if not (night_in and String(spreads[spread_i]["id"]) == "s5") or flood >= 1.0:
		return
	var win := _moon_window()
	var spot := _moon_spot()
	var a := 0.16 if waiting.begins_with("moon") else 0.08
	draw_colored_polygon(PackedVector2Array([_p(win, .15, 1), _p(win, .85, 1), spot + Vector2(46, 8), spot + Vector2(-46, 8)]), Color(PAPER, a))
	_ellipse(spot, 48.0, 22.0, Color(PAPER, a + 0.1))
	if moon_show == "" or moon_hold < 0.0:
		return
	var e := clampf(minf(moon_hold / 0.35, (1.9 - moon_hold) / 0.35), 0.0, 1.0)
	var c := spot + Vector2(0, -120) if moon_show.begins_with("moon_face") or moon_show == "moon_sleep" else spot + Vector2(0, -150)
	c.x = clampf(c.x, BOOK_POS.x + 130, BOOK_POS.x + PAGE.x * 2 - 130)
	_ellipse(c, 112.0, 92.0, Color(PAPER, 0.92 * e))
	_ellipse(c, 112.0, 92.0, Color(INK, e), false, 2.0)
	var ink := Color(INK, e)
	match moon_show:
		"moon_face", "moon_face2", "moon_sleep":
			# placeholder face, to be drawn by the artist: thinking, worn out, asleep
			_ellipse(c + Vector2(0, 6), 46.0, 58.0, ink, false, 2.5)
			for k in 7:
				draw_line(c + Vector2(-36 + k * 12, -44), c + Vector2(-44 + k * 14, -64), ink, 2.0)
			for side in [-1.0, 1.0]:
				var eye: Vector2 = c + Vector2(18.0 * side, -2)
				if moon_show == "moon_sleep":
					draw_arc(eye + Vector2(0, -4), 9.0, 0.3, PI - 0.3, 10, ink, 2.0)
				elif moon_show == "moon_face2":
					draw_line(eye + Vector2(-9, 0), eye + Vector2(9, 0), ink, 2.5)
					draw_arc(eye + Vector2(0, 2), 9.0, 0.2, PI - 0.2, 10, Color(INK, 0.45 * e), 3.0)
					draw_arc(eye + Vector2(0, 7), 10.0, 0.3, PI - 0.3, 10, Color(INK, 0.3 * e), 2.0)
				else:
					draw_arc(eye, 8.0, PI + 0.2, TAU - 0.2, 10, ink, 2.0)
					draw_circle(eye + Vector2(-3, 3), 2.6, ink)
					draw_line(eye + Vector2(-10, -12), eye + Vector2(8, -10 - 3 * side), ink, 2.0)
			draw_line(c + Vector2(-12, 30), c + Vector2(12, 30 + (4 if moon_show == "moon_face2" else 0)), ink, 2.0)
		"moon_book", "moon_book2":
			var cover := Rect2(c - Vector2(54, 70), Vector2(108, 140))
			draw_rect(cover, Color(PRINT_BLUE, e))
			draw_rect(cover, ink, false, 2.0)
			draw_rect(cover.grow(-7), Color(PAPER, 0.6 * e), false, 1.0)
			if moon_show == "moon_book2":
				# a little girl printed on the cover: white hair in two tails, blue eyes
				var w := Color(PAPER, e)
				var h := c + Vector2(0, -18)
				draw_circle(h, 15.0, w)
				draw_line(h + Vector2(-13, -4), h + Vector2(-26, 14), w, 5.0)
				draw_line(h + Vector2(13, -4), h + Vector2(26, 14), w, 5.0)
				draw_circle(h + Vector2(-5, 1), 2.4, Color(LAN_BLUE, e))
				draw_circle(h + Vector2(5, 1), 2.4, Color(LAN_BLUE, e))
				draw_colored_polygon(PackedVector2Array([h + Vector2(0, 14), h + Vector2(-20, 58), h + Vector2(20, 58)]), w)
			else:
				for k in 3:
					draw_line(c + Vector2(-30, -20 + k * 14), c + Vector2(30, -20 + k * 14), Color(PAPER, 0.7 * e), 2.0)

## The book melts into a lake, the water comes up over the bed and closes over Graham.
func _draw_flood() -> void:
	if flood <= 0.0 or String(spreads[spread_i]["id"]) != "s5":
		return
	var area := Rect2(BOOK_POS + Vector2(PAGE.x * 0.03, PAGE.y * 0.06), Vector2(PAGE.x * 1.94, PAGE.y * 0.88))
	var e := ease(flood, -1.8)
	var top := area.end.y - area.size.y * 1.05 * e
	if top - 6.0 <= area.position.y:
		draw_rect(area, Color(PRINT_BLUE, 0.88))
	elif area.end.y - top > 12.0:
		# a wavy surface; kept strictly between the top and the bottom so the shape stays simple
		var pts := PackedVector2Array()
		pts.append(Vector2(area.position.x, area.end.y))
		for i in 25:
			var x := area.position.x + area.size.x * i / 24.0
			pts.append(Vector2(x, top + sin(x * 0.03 + time * 2.0) * 5.0))
		pts.append(area.end)
		draw_colored_polygon(pts, Color(PRINT_BLUE, 0.88))
	var y := maxf(area.position.y, top) + 10.0
	while y < area.end.y:
		draw_line(Vector2(area.position.x, y), Vector2(area.end.x, y), Color(PAPER, 0.12), 1.2)
		y += 9.0

## The dream page opens like an eye: Graham waking up inside it.
func _draw_wake() -> void:
	if String(spreads[spread_i]["id"]) != "s6" or wake >= 1.0 or turning:
		return
	var area := Rect2(BOOK_POS, Vector2(PAGE.x * 2, PAGE.y))
	var o := ease(wake, -2.0)
	var h := area.size.y * 0.5 * (1.0 - o) + 2.0
	var blink := 0.0 if wake > 0.5 else sin(wake * TAU * 2.0) * 0.08
	h = maxf(2.0, h * (1.0 - blink))
	draw_rect(Rect2(area.position, Vector2(area.size.x, h)), INK)
	draw_rect(Rect2(Vector2(area.position.x, area.end.y - h), Vector2(area.size.x, h)), INK)

## The outline beside the book fades in only while nobody moves, and goes the moment someone does.
## The moonlight creeps toward the book only while nobody moves, too.
func _process_still(delta: float) -> void:
	if idle_t > 0.5:
		moon_t = minf(1.0, moon_t + delta / 3.0)
	if lan_leaving:
		lan_alpha = maxf(0.0, lan_alpha - delta * 2.5)
		if lan_alpha <= 0.0:
			lan_leaving = false
			_complete("still")
	elif idle_t >= STILL_TIME:
		lan_alpha = minf(1.0, lan_alpha + delta * 0.6)
		if lan_alpha >= 1.0:
			lan_hold += delta
	else:
		lan_alpha = maxf(0.0, lan_alpha - delta * 1.2)
		lan_hold = 0.0


## --- Drawing: the desk, the book, the page turn ------------------------------------------------
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, VIEW), DESK)
	var id: String = spreads[spread_i]["id"]
	var closed := id == "cover" and not turning
	var shadow := Rect2(BOOK_POS + Vector2(PAGE.x if closed else 0.0, 0) + Vector2(8, 10), Vector2(PAGE.x * (1 if closed else 2), PAGE.y))
	draw_rect(shadow, Color(0, 0, 0, 0.35))
	var spine := BOOK_POS.x + PAGE.x
	if turning:
		var nxt := spread_i + 1
		_draw_page(spread_i, "L")
		_draw_page(nxt, "R")
		var s := maxf(0.01, absf(1.0 - turn_t * 2.0))
		draw_set_transform(Vector2(spine * (1.0 - s), 0), 0.0, Vector2(s, 1))
		var side := "R" if turn_t < 0.5 else "L"
		_draw_page(spread_i if turn_t < 0.5 else nxt, side)
		draw_rect(Rect2(BOOK_POS + Vector2(PAGE.x if side == "R" else 0.0, 0), PAGE), Color(INK, (1.0 - s) * 0.35))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		if drunk > 0.0:
			draw_set_transform(Vector2(sin(time * 1.3) * 7.0, cos(time * 1.1) * 3.0) * drunk, sin(time * 0.9) * 0.012 * drunk, Vector2.ONE)
		_draw_page(spread_i, "L")
		_draw_page(spread_i, "R")
		if drunk > 0.0:
			# the page seen twice: every frame again, a little to the side
			for p in spreads[spread_i]["panels"]:
				draw_rect(Rect2(_panel_rect(p).position + Vector2(12, 5) * drunk, _panel_rect(p).size), Color(INK, 0.35 * drunk), false, 2.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		match id:
			"p2s3": _draw_bartender()
			"p2s6": _draw_night_overlay()
	_draw_moon()
	_draw_flood()
	_draw_wake()
	if paper_grain:
		var book_r := Rect2(BOOK_POS + Vector2(PAGE.x if closed else 0.0, 0), Vector2(PAGE.x * (1 if closed else 2), PAGE.y))
		draw_texture_rect(paper_grain, book_r, true)
	if not closed:
		for k in 8:
			draw_line(Vector2(spine - 4 + k, BOOK_POS.y), Vector2(spine - 4 + k, BOOK_POS.y + PAGE.y), Color(INK, 0.06 * (4 - absf(k - 3.5))), 1.0)
	if not turning:
		_draw_hints()
	if can_turn and text_id == "" and not turning:
		if spreads[spread_i].has("turn_at"):
			draw_rect(_turn_rect().grow(4), Color(PRINT_BLUE, 0.4 + 0.35 * sin(time * 4.0)), false, 3.0)
		else:
			_draw_corner()
	if waiting == "intro":
		_draw_intro()
	if water_rise > 0.0 or fade > 0.0:
		_draw_snow_out()
	if closeup != "":
		var e := ease(closeup_t, 0.4)
		var src := _rect_of(closeup)
		var dst := _closeup_rect()
		draw_rect(Rect2(Vector2.ZERO, VIEW), Color(DESK, 0.8 * e))
		_draw_panel(closeup, Rect2(src.position.lerp(dst.position, e), src.size.lerp(dst.size, e)))
	_draw_text()
	_draw_hand()

func _draw_page(si: int, side: String) -> void:
	var origin := BOOK_POS if side == "L" else BOOK_POS + Vector2(PAGE.x, 0)
	var page := Rect2(origin, PAGE)
	var sp: Dictionary = spreads[si]
	var id: String = sp["id"]
	if id == "cover":
		if side == "R":
			_draw_cover(page)
		return
	draw_rect(page, PAPER)
	for p in sp["panels"]:
		if si != spread_i or not _panel_shown(p):
			if p["page"] == side and si != spread_i and p["when"] == "":
				_draw_panel(p["name"], _panel_rect(p))
			continue
		if p["page"] == side:
			_draw_panel(p["name"], _panel_rect(p))
		elif p["page"] == "F" and side == "R" and not turning:
			_draw_wide(p["name"])
	if id == "p2title":
		if side == "L":
			_text_centered(font_narration, page.get_center(), _t("p2.title"), 40, PRINT_BLUE)
		else:
			var c := page.get_center() + Vector2(0, 30)
			draw_rect(Rect2(c - Vector2(18, 40), Vector2(36, 44)), INK, false, 2.5)
			for k in 3:
				_ellipse(c + Vector2(0, 10), 40.0 + k * 26.0, 8.0 + k * 5.0, Color(PRINT_BLUE, 0.7 - k * 0.2), false, 1.5)

## A picture across both pages: drawn bigger than its frame, then everything outside the frame is
## painted back over (paper margins, desk), which is the crop.
func _draw_wide(p_name: String) -> void:
	var r := _wide_rect()
	var w := _world_rect(p_name, r)
	draw_rect(r, PAPER)
	match p_name:
		"room_wide": _art_room_wide(w)
		"nightfall": _art_nightfall(w)
		"street_wide": _art_street_wide(w)
	var book := Rect2(BOOK_POS, Vector2(PAGE.x * 2, PAGE.y))
	draw_rect(Rect2(0, 0, VIEW.x, book.position.y), DESK)
	draw_rect(Rect2(0, book.end.y, VIEW.x, VIEW.y - book.end.y), DESK)
	draw_rect(Rect2(0, 0, book.position.x, VIEW.y), DESK)
	draw_rect(Rect2(book.end.x, 0, VIEW.x - book.end.x, VIEW.y), DESK)
	draw_rect(Rect2(book.position.x + 8, book.end.y, book.size.x, 10), Color(0, 0, 0, 0.35))
	draw_rect(Rect2(book.end.x, book.position.y + 10, 8, book.size.y), Color(0, 0, 0, 0.35))
	draw_rect(Rect2(book.position, Vector2(book.size.x, r.position.y - book.position.y)), PAPER)
	draw_rect(Rect2(book.position.x, r.end.y, book.size.x, book.end.y - r.end.y), PAPER)
	draw_rect(Rect2(book.position.x, r.position.y, r.position.x - book.position.x, r.size.y), PAPER)
	draw_rect(Rect2(r.end.x, r.position.y, book.end.x - r.end.x, r.size.y), PAPER)
	if p_name == "room_wide" and merge < 1.0:
		var spine := BOOK_POS.x + PAGE.x
		var gap := PAGE.x * 0.06
		var a := 1.0 - merge
		draw_rect(Rect2(spine - gap * a, r.position.y - 2, gap * 2 * a, r.size.y + 4), PAPER)
		draw_rect(Rect2(r.position, Vector2(spine - gap * a - r.position.x, r.size.y)), Color(INK, a), false, 2.0)
		draw_rect(Rect2(spine + gap * a, r.position.y, r.end.x - spine - gap * a, r.size.y), Color(INK, a), false, 2.0)
	draw_rect(r, Color(INK, merge if p_name == "room_wide" else 1.0), false, 2.0)

func _draw_cover(r: Rect2) -> void:
	draw_rect(r, PRINT_BLUE)
	draw_rect(r.grow(-14), Color(PAPER, 0.5), false, 1.5)
	var c := _p(r, .5, .62)
	for k in 5:
		_ellipse(c, 40.0 + k * 24.0, 12.0 + k * 7.0, Color(PAPER, 0.5 - k * 0.08), false, 1.5)
	_text_centered(font_narration, _p(r, .5, .3), _t("p1.cover.title"), 56, PAPER)

## Before the page settles: Purkinje's iron feet walking, the whole screen, then shrinking into their panel.
func _draw_intro() -> void:
	var full := Rect2(70, 36, 1012, 470)
	var dst := _rect_of("feet")
	var e := ease(clampf((wait_t - 2.2) / 1.0, 0.0, 1.0), -2.0)
	draw_rect(Rect2(Vector2.ZERO, VIEW), Color(DESK, 0.92 * (1.0 - e)))
	_draw_panel("feet", Rect2(full.position.lerp(dst.position, e), full.size.lerp(dst.size, e)))

func _draw_corner() -> void:
	var c := _corner_rect()
	var s := 30.0 + 6.0 * sin(time * 3.0)
	var e := c.end
	draw_colored_polygon(PackedVector2Array([e - Vector2(s, 0), e, e - Vector2(0, s)]), DESK)
	draw_colored_polygon(PackedVector2Array([e - Vector2(s, 0), e - Vector2(0, s), e - Vector2(s, s)]), PAPER.darkened(0.12))
	draw_polyline(PackedVector2Array([e - Vector2(s, 0), e - Vector2(s, s), e - Vector2(0, s), e - Vector2(s, 0)]), INK, 1.5)

func _draw_hints() -> void:
	if closeup != "":
		return
	var pulse := 0.35 + 0.3 * sin(time * 4.0)
	match waiting:
		"door", "case", "lamp", "box":
			draw_rect(_rect_of("lamp" if waiting == "box" else waiting).grow(5), Color(PRINT_BLUE, pulse), false, 3.0)
		"curtain":
			draw_rect(_rect_of("window_l").grow(5), Color(PRINT_BLUE, pulse), false, 3.0)
		"bar":
			for job in ["wipe", "serve", "pay"]:
				if bar_act[job] < 0.0:
					draw_rect(_rect_of("bar_" + job).grow(5), Color(PRINT_BLUE, pulse), false, 3.0)
		"job", "toilet", "valve":
			draw_rect(_rect_of({"job": "bar_job", "toilet": "toilet", "valve": "valve"}[waiting]).grow(5), Color(PRINT_BLUE, pulse), false, 3.0)
		"drink", "drink_more":
			draw_rect(_glass_rect(_rect_of("night_counter")).grow(8), Color(PRINT_BLUE, pulse), false, 2.0)
		"walk_half", "walk_end":
			var wr := _wide_rect()
			for k in 3:
				var c := Vector2(wr.end.x - 30 + k * 8 + fmod(time * 20.0, 8.0), wr.get_center().y)
				draw_polyline(PackedVector2Array([c + Vector2(-5, -10), c, c + Vector2(-5, 10)]), Color(PRINT_BLUE, pulse), 3.0)
		"grab":
			draw_arc(_lan_hand(), 26.0, 0, TAU, 32, Color(LAN_BLUE, pulse), 2.0)
		"mouse":
			if mouse_jump < 0.0:
				draw_arc(_mouse_pos(), 30.0, 0, TAU, 32, Color(PRINT_BLUE, pulse), 2.0)

## Narration (and a stuck-player hint) sits in the box under the book; speech comes out of the speaker.
func _draw_text() -> void:
	if turning or closeup != "":
		return
	if text_id == "":
		if hint_id != "":
			var h := _t(hint_id)
			var i := h.find(COLON)
			_draw_narration(h.substr(i + 1) if i > 0 else h, Color(LAN_BLUE, 0.85))
		return
	var vis := text_body.substr(0, int(shown))
	if text_who == _t(NARRATOR_ID):
		_draw_narration(vis, LAN_BLUE)
	else:
		_draw_bubble(vis)
	if shown >= text_body.length() and fmod(time, 1.0) < 0.6 and text_who == _t(NARRATOR_ID):
		var e := TEXT_RECT.end - Vector2(22, 16)
		draw_colored_polygon(PackedVector2Array([e - Vector2(8, 6), e - Vector2(8, -6), e]), Color(INK, 0.6))

func _draw_narration(txt: String, col: Color) -> void:
	var box := TEXT_RECT
	draw_rect(box, PAPER)
	draw_rect(box.grow(-5), LAN_BLUE, false, 1.2)
	draw_multiline_string(font_narration, box.position + Vector2(24, 40), txt, HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 48, 20, -1, col)

func _anchor() -> Vector2:
	if not step.has("at"):
		return Vector2(VIEW.x * 0.5, BOOK_POS.y + PAGE.y * 0.5)
	var at: Array = step["at"]
	if at[0] == "screen":
		return VIEW * Vector2(at[1], at[2])
	if at[0] == "bartender":
		return _his_head() + Vector2(0, -10)
	if at[0] == "lan_true":
		return _lan_true_pos() + Vector2(0, -_rect_of("night_counter").size.y * 0.28)
	if at[0] == "graham_street":
		return _p(_world_rect("street_wide", _wide_rect()), _graham_street_u(), .4)
	var r := _rect_of(at[0])
	if at[0] in ["room_wide", "street_wide"]:
		r = _world_rect(at[0], r)
	return _p(r, at[1], at[2])

func _draw_bubble(vis: String) -> void:
	var size := 19
	var col := LAN_BLUE if text_who == LAN_NAME else INK
	var maxw := 300.0
	var body := font_speech.get_multiline_string_size(text_body, HORIZONTAL_ALIGNMENT_LEFT, maxw, size)
	var w := minf(maxw, body.x) + 30.0
	var h := body.y + 44.0
	var a := _anchor()
	var pos := Vector2(a.x - w * 0.5, a.y - 22.0 - h)
	var below := pos.y < 6.0
	if below:
		pos.y = a.y + 22.0
	pos.x = clampf(pos.x, 8.0, VIEW.x - 8.0 - w)
	var box := Rect2(pos, Vector2(w, h))
	var tx := clampf(a.x, box.position.x + 18.0, box.end.x - 18.0)
	var edge := box.end.y - 1.0 if not below else box.position.y + 1.0
	var tip := a + Vector2(0, -6.0 if not below else 6.0)
	var tail := PackedVector2Array([Vector2(tx - 9, edge), Vector2(tx + 9, edge), tip])
	draw_rect(box, PAPER)
	draw_rect(box, col if col == LAN_BLUE else INK, false, 2.0)
	draw_colored_polygon(tail, PAPER)
	draw_polyline(PackedVector2Array([tail[0], tail[2], tail[1]]), col if col == LAN_BLUE else INK, 2.0)
	if not (text_who in NAMELESS):
		draw_string(font_speech, box.position + Vector2(15, 24), text_who, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(col, 0.6))
	draw_multiline_string(font_speech, box.position + Vector2(15, 48), vis, HORIZONTAL_ALIGNMENT_LEFT, maxw, size, -1, col)
	if shown >= text_body.length() and fmod(time, 1.0) < 0.6:
		var e := box.end - Vector2(10, 8)
		draw_colored_polygon(PackedVector2Array([e - Vector2(6, 4), e - Vector2(6, -4), e]), Color(col, 0.6))

func _draw_hand() -> void:
	var p := mouse
	var hot := _closeup_click(p, false) if closeup != "" else _click_world(p, false)
	var a := 1.0
	if waiting == "still":
		a = clampf(1.0 - (idle_t - 0.6) / 1.2, 0.15, 1.0)   # the hand fades when it keeps still
	if hot or dragging:
		var finger := Rect2(p + Vector2(-3.5, 0), Vector2(7, 17))
		draw_rect(finger, Color(PAPER, a))
		draw_rect(finger, Color(INK, a), false, 1.5)
		draw_circle(p + Vector2(1, 25), 10, Color(PAPER, a))
		draw_arc(p + Vector2(1, 25), 10, -PI * 0.35, PI * 1.35, 20, Color(INK, a), 1.5)
	else:
		for k in 4:
			var f := Rect2(p + Vector2(-9 + k * 5, -2 + absf(k - 1.5) * 2), Vector2(5, 12))
			draw_rect(f, Color(PAPER, a))
			draw_rect(f, Color(INK, a), false, 1.2)
		draw_circle(p + Vector2(1, 16), 10, Color(PAPER, a))
		draw_arc(p + Vector2(1, 16), 10, 0, PI, 16, Color(INK, a), 1.5)


## --- Drawing helpers ---------------------------------------------------------------------------
func _p(r: Rect2, u: float, v: float) -> Vector2:
	return r.position + r.size * Vector2(u, v)

func _shape(r: Rect2, pts: Array, c: Color) -> void:
	var out := PackedVector2Array()
	for q in pts:
		out.append(_p(r, q.x, q.y))
	draw_colored_polygon(out, c)

func _hlines(r: Rect2, v0: float, v1: float, gap: float, c: Color, w: float = 1.0) -> void:
	var y := r.position.y + r.size.y * v0
	var y1 := r.position.y + r.size.y * v1
	while y <= y1:
		draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), c, w)
		y += gap

func _ellipse(c: Vector2, rx: float, ry: float, col: Color, filled: bool = true, w: float = 1.5) -> void:
	var pts := PackedVector2Array()
	for i in 33:
		var a := TAU * i / 32.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	if filled:
		draw_colored_polygon(pts.slice(0, 32), col)
	else:
		draw_polyline(pts, col, w)

## A ring that only shows inside clip, so ripples can run off one panel and on into the next.
func _ring(c: Vector2, radius: float, col: Color, clip: Rect2, w: float = 1.5) -> void:
	var prev := Vector2.ZERO
	for i in 97:
		var a := TAU * i / 96.0
		var q := c + Vector2(cos(a) * radius, sin(a) * radius * 0.35)
		if i > 0 and clip.has_point(q) and clip.has_point(prev):
			draw_line(prev, q, col, w)
		prev = q

func _text_centered(font: Font, c: Vector2, txt: String, size: int, col: Color) -> void:
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(font, c + Vector2(-w * 0.5, size * 0.35), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


## --- Figures -----------------------------------------------------------------------------------
## Graham as a plain silhouette (as in chapter one). h is her standing height as a share of the panel.
func _graham(r: Rect2, u: float, v: float, h: float, pose: String, c: Color = INK) -> void:
	var H := h * r.size.y
	var b := _p(r, u, v)
	var pts: Array = []
	match pose:
		"crouch":
			draw_circle(b + Vector2(H * 0.06, -H * 0.55), H * 0.075, c)
			pts = [b + Vector2(-H * 0.1, -H * 0.47), b + Vector2(H * 0.12, -H * 0.49), b + Vector2(H * 0.15, -H * 0.2), b + Vector2(-H * 0.13, -H * 0.17)]
			draw_polyline(PackedVector2Array([b + Vector2(0, -H * 0.2), b + Vector2(H * 0.2, -H * 0.27), b + Vector2(H * 0.16, 0)]), c, H * 0.06)
			draw_line(b + Vector2(H * 0.08, -H * 0.42), b + Vector2(H * 0.32, -H * 0.26), c, H * 0.035)
		"sit":
			draw_circle(b + Vector2(0, -H * 0.76), H * 0.075, c)
			pts = [b + Vector2(-H * 0.1, -H * 0.67), b + Vector2(H * 0.1, -H * 0.67), b + Vector2(H * 0.12, -H * 0.32), b + Vector2(-H * 0.12, -H * 0.32)]
			draw_polyline(PackedVector2Array([b + Vector2(0, -H * 0.33), b + Vector2(H * 0.26, -H * 0.31), b + Vector2(H * 0.28, 0)]), c, H * 0.065)
		"back":
			# seen from behind, head and shoulders filling the bottom of the panel
			draw_circle(b + Vector2(0, -H * 0.78), H * 0.13, c)
			for k in 6:
				draw_line(b + Vector2(-H * 0.1 + k * H * 0.04, -H * 0.88), b + Vector2(-H * 0.14 + k * H * 0.06, -H * 0.97), c, 2.5)
			pts = [b + Vector2(-H * 0.07, -H * 0.66), b + Vector2(H * 0.07, -H * 0.66), b + Vector2(H * 0.3, -H * 0.52), b + Vector2(H * 0.36, 0), b + Vector2(-H * 0.36, 0), b + Vector2(-H * 0.3, -H * 0.52)]
		_:
			draw_circle(b + Vector2(0, -H * 0.9), H * 0.075, c)
			pts = [b + Vector2(-H * 0.12, -H * 0.8), b + Vector2(H * 0.12, -H * 0.8), b + Vector2(H * 0.15, -H * 0.34), b + Vector2(-H * 0.15, -H * 0.34)]
			draw_line(b + Vector2(-H * 0.06, -H * 0.36), b + Vector2(-H * 0.07, 0), c, H * 0.06)
			draw_line(b + Vector2(H * 0.06, -H * 0.36), b + Vector2(H * 0.07, 0), c, H * 0.06)
			for k in 4:
				draw_line(b + Vector2(-H * 0.05 + k * H * 0.03, -H * 0.96), b + Vector2(-H * 0.08 + k * H * 0.05, -H * 1.02), c, 2.0)
			if pose == "carry":
				draw_rect(Rect2(b + Vector2(-H * 0.1, -H * 0.66), Vector2(H * 0.24, H * 0.17)), PRINT_BLUE)
	draw_colored_polygon(PackedVector2Array(pts), c)

## Stone Street is all iron: Purkinje is slim with an aerial, the guard is a wall of shoulders.
## look -1..1 slides the eye left or right.
func _robot(r: Rect2, u: float, v: float, h: float, kind: String, look: float = 0.35) -> void:
	var H := h * r.size.y
	var b := _p(r, u, v)
	var wide := 0.56 if kind == "guard" else 0.26
	var body := Rect2(b + Vector2(-H * wide * 0.5, -H * 0.78), Vector2(H * wide, H * 0.42))
	draw_rect(body, INK)
	for i in 3:
		draw_circle(body.position + Vector2(body.size.x * (0.25 + 0.25 * i), H * 0.05), maxf(1.5, H * 0.012), PAPER)
	var head := b + Vector2(0, -H * 0.88)
	var hr := H * (0.07 if kind == "guard" else 0.09)
	draw_rect(Rect2(head - Vector2(hr, hr), Vector2(hr * 2, hr * 1.8)), INK)
	draw_circle(head + Vector2(hr * 0.6 * look, -hr * 0.1), hr * 0.28, PRINT_BLUE)
	if kind == "purkinje":
		draw_line(head - Vector2(0, hr), head - Vector2(0, hr * 2.2), INK, 2.0)
		draw_circle(head - Vector2(0, hr * 2.3), hr * 0.25, PRINT_BLUE)
	var leg_w := H * (0.075 if kind == "guard" else 0.045)
	var sw := (sin(time * 3.0) * H * 0.02) if kind == "purkinje" else 0.0
	for s in [-1.0, 1.0]:
		var top := b + Vector2(s * H * wide * 0.25, -H * 0.36)
		var foot := b + Vector2(s * H * wide * 0.25 + s * sw, 0)
		draw_line(top, foot, INK, leg_w)
		draw_rect(Rect2(foot + Vector2(-leg_w, -leg_w * 0.6), Vector2(leg_w * 2.2, leg_w * 0.8)), INK)
	draw_line(body.position + Vector2(0, H * 0.05), body.position + Vector2(-H * 0.06, H * 0.38), INK, leg_w * 0.8)
	draw_line(body.position + Vector2(body.size.x, H * 0.05), body.position + Vector2(body.size.x + H * 0.06, H * 0.38), INK, leg_w * 0.8)

## A regular at the bar, sitting on a stool in front of the counter (counter top at v = .72–.755).
## pose: "slump" (asleep on the bar, arm hanging, can on its side, oil dripping off the chin),
## "stool" (hunched, forearm on the bar, waiting), "tilt" (leaning back, can tipped up to the mouth).
func _drinker(r: Rect2, u: float, h: float, pose: String, c: Color = INK) -> void:
	var H := h * r.size.y
	var top := _p(r, u, .73)
	var seat := top + Vector2(-H * 0.2, H * 0.3)
	var floor_y := r.end.y - 2.0
	var limb := maxf(2.0, H * 0.05)
	draw_rect(Rect2(seat + Vector2(-H * 0.11, 0), Vector2(H * 0.22, H * 0.045)), c)
	draw_line(seat + Vector2(0, H * 0.04), Vector2(seat.x, floor_y), c, maxf(2.0, H * 0.03))
	draw_line(Vector2(seat.x - H * 0.09, floor_y), Vector2(seat.x + H * 0.09, floor_y), c, 3.0)
	draw_line(Vector2(seat.x - H * 0.06, seat.y + H * 0.2), Vector2(seat.x + H * 0.06, seat.y + H * 0.2), c, 2.0)
	var hip := seat + Vector2(0, -H * 0.02)
	var shoulder: Vector2
	var head: Vector2
	var tilt := 0.0
	match pose:
		"slump":
			shoulder = top + Vector2(H * 0.02, -H * 0.07)
			head = top + Vector2(H * 0.2, -H * 0.075)
			tilt = 0.45
		"tilt":
			shoulder = hip + Vector2(-H * 0.13, -H * 0.4)
			head = shoulder + Vector2(-H * 0.04, -H * 0.13)
			tilt = -0.55
		_:
			shoulder = hip + Vector2(H * 0.09, -H * 0.38)
			head = shoulder + Vector2(H * 0.09, -H * 0.09)
			tilt = 0.3
	var dir := (shoulder - hip).normalized()
	var nrm := Vector2(-dir.y, dir.x)
	var w := H * 0.13
	draw_colored_polygon(PackedVector2Array([hip + nrm * w, hip - nrm * w, shoulder - nrm * w * 0.85, shoulder + nrm * w * 0.85]), c)
	for i in 3:
		draw_circle(hip.lerp(shoulder, 0.3 + 0.2 * i), maxf(1.2, H * 0.012), PAPER)
	var hr := H * 0.09
	var hx := Vector2(cos(tilt), sin(tilt)) * hr
	var hy := Vector2(-hx.y, hx.x) * 0.9
	draw_colored_polygon(PackedVector2Array([head - hx - hy, head + hx - hy, head + hx + hy, head - hx + hy]), c)
	var knee := hip + Vector2(H * 0.17, H * 0.03)
	draw_polyline(PackedVector2Array([hip, knee, knee + Vector2(H * 0.02, H * 0.2)]), c, limb)
	match pose:
		"slump":
			draw_line(head + hx * 0.2 + hy * 0.1, head + hx * 0.7 + hy * 0.1, PRINT_BLUE, 2.0)
			draw_polyline(PackedVector2Array([shoulder, top + Vector2(H * 0.13, H * 0.06), top + Vector2(H * 0.1, H * 0.26)]), c, limb)
			var can := Rect2(top + Vector2(H * 0.34, -H * 0.075), Vector2(H * 0.17, H * 0.07))
			draw_rect(can, PAPER)
			draw_rect(Rect2(can.position + Vector2(can.size.x * 0.3, 0), Vector2(can.size.x * 0.4, can.size.y)), PRINT_BLUE)
			draw_rect(can, c, false, 1.2)
			var d := fmod(time * 0.6 + u * 3.0, 1.0)
			draw_circle(head + hy * 1.3 + Vector2(0, d * H * 0.22), maxf(1.5, H * 0.016), Color(PRINT_BLUE, 1.0 - d))
		"tilt":
			draw_circle(head + hx * 0.35 - hy * 0.15, hr * 0.28, PRINT_BLUE)
			var mouth := head + hx * 1.1 + hy * 0.3
			var up := Vector2(0.55, -0.83)
			var side := Vector2(-up.y, up.x)
			var cl := H * 0.2
			var cw := H * 0.06
			draw_colored_polygon(PackedVector2Array([mouth - side * cw, mouth + side * cw, mouth + side * cw + up * cl, mouth - side * cw + up * cl]), PAPER)
			draw_line(mouth + up * cl * 0.35, mouth + up * cl * 0.65, PRINT_BLUE, cw * 1.8)
			draw_line(shoulder, mouth + up * cl * 0.5 + side * cw, c, limb)
		_:
			draw_circle(head + hx * 0.55, hr * 0.28, PRINT_BLUE)
			draw_line(shoulder, top + Vector2(H * 0.16, -H * 0.02), c, limb)

## LAN is only ever an outline, in her blue: head, the two tails, a dress.
func _lan(r: Rect2, u: float, v: float, h: float, a: float, crouch: bool = false) -> void:
	if a <= 0.0:
		return
	var H := h * r.size.y
	var b := _p(r, u, v)
	var c := Color(LAN_BLUE, a)
	var head := b + Vector2(0, -H * (0.62 if crouch else 0.9))
	var hr := H * 0.09
	draw_arc(head, hr, 0, TAU, 24, c, 2.0)
	for s in [-1.0, 1.0]:
		draw_polyline(PackedVector2Array([head + Vector2(s * hr * 0.8, -hr * 0.4), head + Vector2(s * hr * 1.9, hr * 0.3), head + Vector2(s * hr * 1.6, hr * 1.6)]), c, 2.0)
	var neck := head + Vector2(0, hr)
	var hem := -H * (0.12 if crouch else 0.3)
	draw_polyline(PackedVector2Array([neck, b + Vector2(-H * 0.16, hem), b + Vector2(H * 0.16, hem), neck]), c, 2.0)
	if crouch:
		draw_polyline(PackedVector2Array([b + Vector2(-H * 0.08, hem), b + Vector2(-H * 0.14, 0), b + Vector2(H * 0.06, 0)]), c, 2.0)
	else:
		draw_line(b + Vector2(-H * 0.06, hem), b + Vector2(-H * 0.06, 0), c, 2.0)
		draw_line(b + Vector2(H * 0.06, hem), b + Vector2(H * 0.06, 0), c, 2.0)

func _flower(r: Rect2, u: float, v_sill: float, h: float, k: int) -> void:
	var H := h * r.size.y
	var sill := _p(r, u, v_sill)
	var pw := H * 0.28
	draw_colored_polygon(PackedVector2Array([sill + Vector2(-pw * 0.4, 0), sill + Vector2(pw * 0.4, 0), sill + Vector2(pw * 0.55, -pw * 0.7), sill + Vector2(-pw * 0.55, -pw * 0.7)]), INK)
	var base := sill + Vector2(0, -pw * 0.7)
	var droop := 1.0 - flower_red
	var side := 1.0 if k % 2 == 0 else -1.0
	var mid := base + Vector2(side * H * 0.05, -H * 0.45)
	var head := base + Vector2(side * H * 0.42 * droop, -H * (0.85 - 0.6 * droop))
	draw_polyline(PackedVector2Array([base, mid, head]), INK, 2.0)
	draw_line(mid, mid + Vector2(side * H * 0.18, -H * 0.04), INK, 3.0)
	var col := INK.lerp(SPOT_RED, flower_red)
	var pr := H * 0.12
	for i in 5:
		var a := TAU * i / 5.0 + k
		draw_circle(head + Vector2(cos(a), sin(a)) * pr * 0.9, pr * 0.72, col)
	draw_circle(head, pr * 0.42, PAPER if flower_red > 0.5 else Color(PAPER, 0.25))

func _gear(c: Vector2, rad: float, col: Color) -> void:
	for i in 8:
		var a := TAU * i / 8.0
		draw_line(c + Vector2(cos(a), sin(a)) * rad * 0.8, c + Vector2(cos(a), sin(a)) * rad * 1.2, col, rad * 0.35)
	draw_circle(c, rad, col)
	draw_circle(c, rad * 0.35, PAPER)

func _parts_pile(r: Rect2, u: float, v: float, w: float, col: Color) -> void:
	var b := _p(r, u, v)
	var W := w * r.size.x
	for i in 7:
		var x := fmod(i * 0.37, 1.0) - 0.5
		var y := -absf(0.5 - absf(x)) * 0.5 - 0.05 * (i % 3)
		_gear(b + Vector2(x * W, y * W), W * (0.05 + 0.02 * (i % 3)), col)
	for i in 3:
		var s := b + Vector2((i - 1) * W * 0.25, -W * 0.08)
		var zz := PackedVector2Array()
		for j in 7:
			zz.append(s + Vector2((-1.0 if j % 2 == 0 else 1.0) * W * 0.03, -j * W * 0.025))
		draw_polyline(zz, col, 2.0)

func _bed(r: Rect2, x0: float, x1: float, v: float) -> void:
	draw_rect(Rect2(_p(r, x0, v - .1), r.size * Vector2(x1 - x0, .1)), INK)
	draw_rect(Rect2(_p(r, x0, v - .28), r.size * Vector2(.03, .28)), INK)
	draw_rect(Rect2(_p(r, x0 + .04, v - .15), r.size * Vector2(.12, .05)), PRINT_BLUE.lightened(0.2))
	draw_line(_p(r, x0 + .01, v), _p(r, x0 + .01, v + .04), INK, 3.0)
	draw_line(_p(r, x1 - .01, v), _p(r, x1 - .01, v + .04), INK, 3.0)

func _lake_l_rect() -> Rect2:
	return Rect2(BOOK_POS + Vector2(.06, .06) * PAGE, Vector2(.94, .88) * PAGE)

func _mouse_pos() -> Vector2:
	var r := _lake_l_rect()
	var a := _p(r, .62, .5)
	if mouse_jump < 0.0:
		return a
	var b := _p(r, .86, .74)
	return a.lerp(b, mouse_jump) + Vector2(0, -sin(PI * mouse_jump) * 60.0)

func _draw_mouse(pos: Vector2, s: float) -> void:
	if s <= 0.0:
		return
	var wash := sin(time * 7.0) * 2.0 if mouse_jump < 0.0 else 0.0
	draw_polyline(PackedVector2Array([pos + Vector2(14, 4) * s, pos + Vector2(30, 0) * s, pos + Vector2(38, -10) * s]), INK, 1.5)
	_ellipse(pos, 16 * s, 10 * s, PAPER)
	_ellipse(pos, 16 * s, 10 * s, INK, false, 1.5)
	var head := pos + Vector2(-15, -4 + wash) * s
	draw_circle(head, 7 * s, PAPER)
	draw_arc(head, 7 * s, 0, TAU, 16, INK, 1.5)
	draw_circle(head + Vector2(2, -8) * s, 4 * s, PAPER)
	draw_arc(head + Vector2(2, -8) * s, 4 * s, 0, TAU, 12, INK, 1.2)
	draw_circle(head + Vector2(-2, -1) * s, 1.3 * s, INK)
	for k in 2:
		draw_line(head + Vector2(-6, 1) * s, head + Vector2(-15, -1 + k * 4) * s, INK, 1.0)


## --- Panels ------------------------------------------------------------------------------------
func _bulb_pos(r: Rect2) -> Vector2:
	var rise := (1.0 - box_open) * r.size.y * 0.4
	return _p(r, .5, .6) + Vector2(0, (3 - bulb_turns) * 3.0 + rise)

func _bulb_r(r: Rect2) -> float:
	return r.size.x * 0.1

func _tape_rect(r: Rect2) -> Rect2:
	return Rect2(_p(r, .14, .68), r.size * Vector2(.72, .06))

func _latch_pos(r: Rect2, i: int) -> Vector2:
	return _p(r, .3 + .4 * i, .47)

func _case_book_rect(r: Rect2) -> Rect2:
	return Rect2(_p(r, .34, .53) - Vector2(0, ease(book_lift, -2.0) * r.size.y * 0.4), r.size * Vector2(.32, .2))

func _box_rect(r: Rect2) -> Rect2:
	var shake := Vector2(sin(time * 40.0) * rattle_t * 5.0, -absf(sin(time * 20.0)) * rattle_t * 6.0)
	return Rect2(_p(r, .38, .6) + shake, r.size * Vector2(.24, .22))

func _draw_panel(p_name: String, r: Rect2) -> void:
	draw_rect(r, PAPER)
	match p_name:
		"feet": _art_feet(r)
		"window_l": _art_window_l(r)
		"door": _art_door(r)
		"sign": _art_sign(r)
		"window": _art_window(r)
		"lamp": _art_lamp(r)
		"flower": _art_flower(r)
		"crouch": _art_crouch(r)
		"guard": _art_guard(r)
		"case": _art_case(r)
		"upstairs": _art_upstairs(r)
		"night": _art_night(r)
		"book": _art_book(r)
		"lake_l": _art_lake(r, true)
		"lake_r": _art_lake(r, false)
		"dress": _art_dress(r)
		"front_door": _art_front_door(r)
		"bar_wipe": _art_bar_wipe(r)
		"bar_serve": _art_bar_serve(r)
		"bar_pay": _art_bar_pay(r)
		"bar_job": _art_bar_job(r)
		"hotel_hall": _art_hotel_hall(r)
		"toilet": _art_toilet(r)
		"shaft": _art_shaft(r)
		"valve": _art_valve(r)
		"night_counter": _art_night_counter(r)
		"night_photo": _art_night_photo(r)
	draw_rect(r, INK, false, 2.0)

## Iron shins and feet walking over the stones; the stones slide by, each landing rings.
func _art_feet(r: Rect2) -> void:
	var scroll := fmod(time * 0.18, 0.2)
	draw_line(_p(r, 0, .82), _p(r, 1, .82), INK, 2.0)
	for i in 8:
		var u := fmod(i * 0.2 - scroll + 1.0, 1.6) - 0.1
		draw_arc(_p(r, u, .9), r.size.x * 0.05, PI, TAU, 10, INK, 1.5)
		draw_arc(_p(r, u + .1, .97), r.size.x * 0.05, PI, TAU, 10, INK, 1.0)
	for side in 2:
		var s := float(side)
		var ph: float = time * 4.0 + s * PI
		var lift := maxf(0.0, sin(ph)) * 0.16
		var x := 0.5 + (s - 0.5) * 0.16 + cos(ph) * 0.06
		var foot := _p(r, x, .82 - lift)
		draw_line(foot, _p(r, x - 0.02, -0.05), INK, r.size.x * 0.05)
		draw_rect(Rect2(foot + Vector2(-r.size.x * .04, -r.size.y * .07), r.size * Vector2(.1, .07)), INK)
		for k in 2:
			draw_circle(foot + Vector2(-r.size.x * .01 + k * r.size.x * .04, -r.size.y * .035), 2.0, PAPER)
		if lift < 0.01:
			for k in 3:
				var a := PI * (1.15 + k * 0.35)
				draw_line(foot + Vector2(cos(a), sin(a)) * r.size.x * 0.07, foot + Vector2(cos(a), sin(a)) * r.size.x * 0.1, PRINT_BLUE, 2.0)

## Graham's back at the window; the curtain is shut until it is dragged aside, and the street is behind it.
func _art_window_l(r: Rect2) -> void:
	_hlines(r, 0, 1, 8.0, Color(INK, 0.12))
	var win := Rect2(_p(r, .3, .06), r.size * Vector2(.64, .76))
	draw_rect(win, PAPER)
	var y := 0.0
	var gap := 0.03
	while y < 0.45:
		draw_line(_p(win, 0, y), _p(win, 1, y), PRINT_BLUE, 1.0)
		y += gap
		gap *= 1.15
	_shape(win, [Vector2(0, .7), Vector2(0, .5), Vector2(.2, .42), Vector2(.4, .5), Vector2(.6, .38), Vector2(.8, .46), Vector2(1, .4), Vector2(1, .7)], INK)
	draw_line(_p(win, 0, .9), _p(win, 1, .9), INK, 1.5)
	_robot(win, .35 + 0.25 * curtain_open, .9, .32, "purkinje", 1.0)
	draw_rect(Rect2(_p(win, .29 + 0.25 * curtain_open, .62), win.size * Vector2(.12, .08)), PAPER)
	draw_line(_p(win, .5, 0), _p(win, .5, 1), INK, 3.0)
	draw_rect(win, INK, false, 4.0)
	# the two halves of the curtain, folds drawn as lines
	var half := win.size.x * 0.5 * (1.0 - 0.82 * curtain_open)
	for side in [0, 1]:
		var x0 := win.position.x if side == 0 else win.end.x - half
		var c := Rect2(Vector2(x0, win.position.y - 4), Vector2(half, win.size.y + 10))
		draw_rect(c, PRINT_BLUE.darkened(0.25))
		var folds := 4 + int(6 * curtain_open)
		for k in folds:
			var fx := c.position.x + c.size.x * (k + 0.5) / folds
			draw_line(Vector2(fx, c.position.y), Vector2(fx, c.end.y), Color(INK, 0.5), 1.5)
	draw_line(_p(r, .26, .04), _p(r, .98, .04), INK, 3.0)
	_graham(r, .2, 1.0, 1.0, "back")

func _art_door(r: Rect2) -> void:
	_hlines(r, 0, 1, 7.0, Color(INK, 0.15))
	var door := Rect2(_p(r, .3, .1), r.size * Vector2(.4, .72))
	draw_rect(door, PAPER)
	draw_rect(door, INK, false, 3.0)
	draw_circle(_p(r, .64, .5), 4.0, INK)
	draw_line(_p(r, .22, .82), _p(r, .78, .82), INK, 4.0)
	var box := _box_rect(r)
	draw_rect(box, PAPER)
	draw_rect(box, INK, false, 2.5)
	draw_line(box.position + Vector2(box.size.x * .5, 0), box.position + Vector2(box.size.x * .5, box.size.y), PRINT_BLUE, 4.0)
	var label := Rect2(box.position + box.size * Vector2(.08, .45), box.size * Vector2(.3, .35))
	draw_rect(label, PRINT_BLUE, false, 1.5)
	for k in 3:
		draw_line(label.position + label.size * Vector2(.12, .25 + k * .25), label.position + label.size * Vector2(.88, .25 + k * .25), INK, 1.0)
	if rattle_t > 0.0:
		# something glass inside clinks
		for k in 4:
			var a := -PI * (0.2 + k * 0.2)
			var c := box.get_center() + Vector2(0, -box.size.y * 0.5)
			draw_line(c + Vector2(cos(a), sin(a)) * box.size.x * 0.6, c + Vector2(cos(a), sin(a)) * box.size.x * 0.8, Color(PRINT_BLUE, rattle_t), 2.0)
	draw_line(_p(r, .13, .76), _p(r, .12, .3), INK, r.size.x * .04)
	draw_rect(Rect2(_p(r, .06, .76), r.size * Vector2(.13, .06)), INK)

## Purkinje's iron hand holding out the clipboard to sign.
func _art_sign(r: Rect2) -> void:
	_hlines(r, 0, 1, 8.0, Color(INK, 0.1))
	draw_rect(Rect2(_p(r, 0, .35), r.size * Vector2(.42, .16)), INK)
	var board := Rect2(_p(r, .4, .14), r.size * Vector2(.24, .76))
	draw_rect(board, PAPER)
	draw_rect(board, INK, false, 2.0)
	draw_rect(Rect2(_p(r, .47, .08), r.size * Vector2(.1, .1)), INK)
	for k in 4:
		draw_line(_p(r, .43, .3 + k * .12), _p(r, .6, .3 + k * .12), Color(INK, 0.5), 1.0)
	draw_line(_p(r, .44, .78), _p(r, .58, .74), PRINT_BLUE, 2.0)

func _art_window(r: Rect2) -> void:
	var win := Rect2(_p(r, .1, .06), r.size * Vector2(.8, .44))
	_hlines(win, 0, 1, 5.0, Color(PRINT_BLUE, 0.7), 1.2)
	draw_rect(win, INK, false, 4.0)
	draw_line(_p(win, .5, 0), _p(win, .5, 1), INK, 3.0)
	draw_rect(Rect2(_p(r, .04, .66), r.size * Vector2(.92, .04)), INK)
	for k in 4:
		_flower(r, .16 + k * .22, .66, .3, k)
	_hlines(r, .74, 1, 9.0, Color(INK, 0.12))

## The box arrives taped shut; cut the tape and the flaps fall open and the grow lamp comes up out of it.
func _art_lamp(r: Rect2) -> void:
	var o := ease(box_open, -2.0)
	if box_open > 0.0:
		var rise := (1.0 - box_open) * 0.4
		draw_line(_p(r, .5, .76), _p(r, .5, .4 + rise), INK, 3.0)
		_shape(r, [Vector2(.3, .5 + rise), Vector2(.7, .5 + rise), Vector2(.6, .36 + rise), Vector2(.4, .36 + rise)], INK)
		var bulb := _bulb_pos(r)
		var br := _bulb_r(r)
		if lamp_lit:
			for k in 7:
				var a := PI * (0.15 + 0.7 * k / 6.0)
				draw_line(bulb + Vector2(cos(a), sin(a)) * br * 1.4, bulb + Vector2(cos(a), sin(a)) * br * (2.4 + 0.3 * sin(time * 5.0 + k)), Color(PRINT_BLUE, 0.8), 2.0)
		draw_circle(bulb, br, PAPER)
		draw_arc(bulb, br, 0, TAU, 24, INK, 2.0)
		var spin := bulb_turns + (1.0 - bulb_spin)
		for k in 3:
			var yy := -br * 0.9 + k * br * 0.25
			var tilt := sin(spin * 2.0 + k) * br * 0.15
			draw_line(bulb + Vector2(-br * 0.45, yy - tilt), bulb + Vector2(br * 0.45, yy + tilt), INK, 1.5)
	# the box itself, drawn over the lamp's foot
	_shape(r, [Vector2(.1, .72), Vector2(.9, .72), Vector2(.85, .98), Vector2(.15, .98)], PAPER)
	draw_polyline(PackedVector2Array([_p(r, .1, .72), _p(r, .9, .72), _p(r, .85, .98), _p(r, .15, .98), _p(r, .1, .72)]), INK, 2.0)
	if o > 0.0:
		draw_line(_p(r, .1, .72), _p(r, .1 - .08 * o, .72 - .12 * o), INK, 2.0)
		draw_line(_p(r, .9, .72), _p(r, .9 + .08 * o, .72 - .12 * o), INK, 2.0)
	else:
		draw_line(_p(r, .1, .72), _p(r, .5, .69), INK, 2.0)
		draw_line(_p(r, .9, .72), _p(r, .5, .69), INK, 2.0)
	if not box_cut:
		draw_rect(_tape_rect(r), PRINT_BLUE)
	else:
		draw_rect(Rect2(_p(r, .1, .72), r.size * Vector2(.05, .05)), PRINT_BLUE)
		draw_rect(Rect2(_p(r, .85, .72), r.size * Vector2(.05, .05)), PRINT_BLUE)

func _art_flower(r: Rect2) -> void:
	_hlines(r, 0, .8, 8.0, Color(INK, 0.1))
	draw_rect(Rect2(_p(r, 0, .92), r.size * Vector2(1, .08)), INK)
	_flower(r, .5, .92, .75, 2)

func _art_crouch(r: Rect2) -> void:
	_hlines(r, 0, .82, 8.0, Color(INK, 0.1))
	draw_line(_p(r, 0, .86), _p(r, 1, .86), INK, 2.0)
	_graham(r, .3, .86, .9, "crouch")
	_robot(r, .72, .86, .85, "purkinje", -1.0)

## The upstairs room as one wide picture: window and bed on the left, the two of them in the middle,
## Kent's parts in the corner and the stairs down on the right. r is the whole picture (wider than its frame).
func _art_room_wide(r: Rect2) -> void:
	_hlines(r, 0, .84, 9.0, Color(INK, 0.1))
	_shape(r, [Vector2(0, 0), Vector2(.4, 0), Vector2(0, .3)], INK)
	var win := Rect2(_p(r, .1, .16), r.size * Vector2(.1, .22))
	_hlines(win, 0, 1, 5.0, Color(PRINT_BLUE, 0.6))
	draw_rect(win, INK, false, 3.0)
	draw_line(_p(r, 0, .88), _p(r, 1, .88), INK, 2.0)
	_bed(r, .04, .26, .78)
	var look := clampf((pan - 0.5) * 2.4, -1.0, 1.0)
	_robot(r, .46, .88, .7, "purkinje", look)
	_graham(r, .6, .88, .75, "stand")
	_parts_pile(r, .8, .88, .2, INK)
	# a tin of screws on the floor by the stairs: each knock at the door makes them jump
	var tin := Rect2(_p(r, .855, .845), r.size * Vector2(.032, .035))
	for i in 6:
		var jump := knock_hit * (0.5 + 0.5 * absf(sin(i * 1.9 + 0.4))) * r.size.y * 0.035
		var sp := tin.position + Vector2(tin.size.x * (0.12 + i * 0.14), -jump - 2.0)
		draw_rect(Rect2(sp, Vector2(2.5, 5.0)), INK)
		draw_rect(Rect2(sp - Vector2(1.2, 0), Vector2(5.0, 1.6)), INK)
	draw_rect(tin, PAPER)
	draw_rect(tin, INK, false, 1.5)
	var shake := Vector2(sin(time * 70.0) * knock_t * 3.0, 0)
	for i in 5:
		var st := Rect2(_p(r, .9 + i * .02, .6 + i * .056), r.size * Vector2(.1 - i * .02, .056))
		draw_rect(st, INK)
	var door := Rect2(_p(r, .955, .3) + shake, r.size * Vector2(.04, .3))
	draw_rect(door, PAPER)
	draw_rect(door, INK, false, 2.0)
	if knock_t > 0.0:
		for k in 5:
			var a := PI * (0.7 + k * 0.15)
			var c := door.get_center()
			draw_line(c + Vector2(cos(a), sin(a)) * door.size.y * 0.5, c + Vector2(cos(a), sin(a)) * door.size.y * 0.7, Color(INK, knock_t), 2.0)

func _art_guard(r: Rect2) -> void:
	_hlines(r, 0, 1, 8.0, Color(INK, 0.1))
	_robot(r, .5, .96, .95, "guard")
	var hand_l := _p(r, .18, .66)
	draw_rect(Rect2(hand_l, r.size * Vector2(.16, .16)), PRINT_BLUE)
	draw_arc(hand_l + r.size * Vector2(.08, 0), r.size.x * .035, PI, TAU, 10, INK, 3.0)
	var env := Rect2(_p(r, .76, .62), r.size * Vector2(.12, .07))
	draw_rect(env, PAPER)
	draw_rect(env, INK, false, 1.5)
	draw_polyline(PackedVector2Array([env.position, env.position + env.size * Vector2(.5, .6), env.position + Vector2(env.size.x, 0)]), INK, 1.0)
	draw_rect(Rect2(_p(r, .12, .1), r.size * Vector2(.76, .9)), INK, false, 5.0)

func _art_case(r: Rect2) -> void:
	draw_line(_p(r, 0, .82), _p(r, 1, .82), INK, 3.0)
	var body := Rect2(_p(r, .15, .45), r.size * Vector2(.7, .37))
	draw_rect(body, INK)
	if case_open > 0.0:
		var lift := ease(case_open, 0.5) * 0.32
		_shape(r, [Vector2(.15, .45), Vector2(.85, .45), Vector2(.82, .45 - lift), Vector2(.18, .45 - lift)], INK.lightened(0.15))
		draw_rect(Rect2(_p(r, .19, .49), r.size * Vector2(.62, .29)), PAPER.darkened(0.2))
		var book := _case_book_rect(r)
		draw_rect(book, PRINT_BLUE)
		draw_line(book.position + book.size * Vector2(.25, .4), book.position + book.size * Vector2(.75, .4), PAPER, 2.0)
		if case_open >= 1.0 and book_lift <= 0.0 and closeup == "case":
			draw_rect(book.grow(5), Color(PRINT_BLUE, 0.35 + 0.3 * sin(time * 4.0)), false, 2.0)
	else:
		draw_arc(_p(r, .5, .45), r.size.x * .07, PI, TAU, 12, INK, 4.0)
	for i in 2:
		var lp := _latch_pos(r, i)
		var lr := Rect2(lp - Vector2(8, 6), Vector2(16, 12))
		draw_rect(lr, PAPER if latches[i] else PRINT_BLUE)
		draw_rect(lr, PAPER, false, 1.0)

## The guard goes down one stair at a time, each iron boot ringing on the step; then Graham carries the book up.
func _art_upstairs(r: Rect2) -> void:
	var pts: Array = [Vector2(1, 1)]
	for i in 6:
		pts.append(Vector2(1 - i * .1, .25 + i * .13))
		pts.append(Vector2(1 - (i + 1) * .1, .25 + i * .13))
	pts.append(Vector2(.4, 1))
	_shape(r, pts, Color(INK, 0.35))
	if descend_t < 1.0:
		var d := maxf(0.0, descend_t) * 7.0
		var k := int(d)
		if k <= 5:
			var u := 0.95 - k * 0.1
			var v := 0.25 + k * 0.13
			_robot(r, u, v, .9, "guard")
			var since := d - k
			if descend_t > 0.0 and since < 0.35:
				var foot := _p(r, u, v)
				for j in 3:
					var a := PI * (1.1 + j * 0.4)
					draw_line(foot + Vector2(cos(a), sin(a)) * 14.0, foot + Vector2(cos(a), sin(a)) * 22.0, Color(PRINT_BLUE, 1.0 - since / 0.35), 2.0)
	elif carry_t < 0.0:
		_graham(r, .62, .72, .7, "carry")
	elif carry_t < 1.0:
		# up the stairs with the book, and out of the picture at the top
		var t := ease(carry_t, -1.6)
		_graham(r, lerpf(.62, .97, t), lerpf(.72, .25, t), .7, "carry", Color(INK, 1.0 - smoothstep(.75, 1.0, carry_t)))

## Outside the shop as day goes to night; the upstairs window lights and the view pushes in through it.
func _art_nightfall(r: Rect2) -> void:
	draw_rect(r, PAPER.lerp(NIGHT, dusk))
	var y := 0.0
	var gap := 0.02
	while y < 0.6:
		draw_line(_p(r, 0, y), _p(r, 1, y), Color(PRINT_BLUE, 0.3 + 0.5 * dusk), 1.2)
		y += gap
		gap *= 1.08
	draw_circle(_p(r, .84, .45 - .3 * dusk), r.size.y * .05, Color(PAPER, dusk))
	_shape(r, [Vector2(0, .9), Vector2(0, .5), Vector2(.12, .44), Vector2(.24, .5), Vector2(.24, .9)], INK)
	_shape(r, [Vector2(.76, .9), Vector2(.76, .48), Vector2(.88, .42), Vector2(1, .48), Vector2(1, .9)], INK)
	# the shop: two floors, tin roof
	_shape(r, [Vector2(.44, .2), Vector2(.6, .1), Vector2(.76, .2), Vector2(.76, .9), Vector2(.44, .9)], INK)
	var win := Rect2(_p(r, .56, .28), r.size * Vector2(.08, .16))
	draw_rect(win, NIGHT.lerp(PAPER, window_lit) if dusk > 0.5 else PAPER.darkened(0.1))
	draw_line(_p(win, .5, 0), _p(win, .5, 1), INK, 2.0)
	draw_rect(Rect2(_p(r, .5, .62), r.size * Vector2(.1, .28)), PRINT_BLUE.darkened(0.3))
	draw_rect(Rect2(_p(r, .48, .55), r.size * Vector2(.2, .04)), PRINT_BLUE)
	draw_line(_p(r, 0, .9), _p(r, 1, .9), INK, 2.0)
	var lamp := _p(r, .34, .48)
	draw_line(lamp, _p(r, .34, .9), INK, 3.0)
	if dusk > 0.4:
		for k in 3:
			draw_arc(lamp, 8.0 + k * 8.0, 0, TAU, 20, Color(PRINT_BLUE.lightened(0.4), (dusk - 0.4) * (0.6 - k * 0.15)), 2.0)
	draw_circle(lamp, 6.0, PAPER if dusk > 0.4 else INK)

func _art_night(r: Rect2) -> void:
	draw_rect(r, NIGHT)
	var win := Rect2(_p(r, .58, .08), r.size * Vector2(.28, .26))
	draw_rect(win, PRINT_BLUE)
	draw_circle(_p(win, .65, .35), win.size.x * .14, PAPER)
	draw_rect(win, INK, false, 4.0)
	draw_line(_p(win, .5, 0), _p(win, .5, 1), INK, 3.0)
	draw_line(_p(r, 0, .86), _p(r, 1, .86), Color(PRINT_BLUE, 0.6), 2.0)
	_bed(r, .04, .56, .76)
	if asleep < 0.5:
		_graham(r, .36, .86, .6, "sit", Color(INK, 1.0 - asleep * 2.0))
	else:
		# lying down: head on the pillow, the rest along the bed
		var a := Color(INK, (asleep - 0.5) * 2.0)
		draw_circle(_p(r, .14, .6), r.size.y * .045, a)
		draw_rect(Rect2(_p(r, .19, .585), r.size * Vector2(.33, .07)), a)
	_parts_pile(r, .84, .86, .26, INK)
	draw_rect(Rect2(_p(r, .76, .7), r.size * Vector2(.16, .05)), PRINT_BLUE.lightened(0.15))

func _art_book(r: Rect2) -> void:
	draw_rect(r, NIGHT)
	_parts_pile(r, .5, .92, .7, INK)
	# the book: as it melts it goes flat and spreads out like water
	var melt := clampf(flood * 2.5, 0.0, 1.0)
	var book := Rect2(_p(r, .32 - .2 * melt, .6 + .1 * melt), r.size * Vector2(.36 + .4 * melt, .12 * (1.0 - melt * 0.7)))
	draw_rect(book, PRINT_BLUE.lightened(0.1 + 0.15 * moon_x * (1.0 - melt)))
	if melt < 0.5:
		draw_rect(book, INK, false, 2.0)

func _art_lake(r: Rect2, left: bool) -> void:
	for k in 6:
		_flower(r, (k + 0.5) / 6.0, .2, .12, k + (0 if left else 6))
	draw_line(_p(r, 0, .2), _p(r, 1, .2), INK, 2.0)
	var shore := 0.55
	_hlines(r, shore, 1, 6.0, Color(PRINT_BLUE, 0.75), 1.4)
	draw_line(_p(r, 0, shore), _p(r, 1, shore), PRINT_BLUE, 2.5)
	if ripple >= 0.0:
		var c := _p(_lake_l_rect(), .86, .74)
		var water := Rect2(_p(r, 0, shore), r.size * Vector2(1, 1 - shore))
		for k in 5:
			var rad := ripple * 260.0 - k * 46.0
			if rad > 0.0:
				_ring(c, rad, Color(PRINT_BLUE.darkened(0.3), maxf(0.0, 1.0 - ripple / 4.0)), water, 2.5)
	if left:
		_lan(r, .38, .52, .5, 1.0, true)
		if ripple < 0.0:
			_draw_mouse(_mouse_pos(), 1.0 - maxf(0.0, mouse_jump - 0.7) / 0.3)


## --- Fonts -------------------------------------------------------------------------------------
func _load_fonts() -> void:
	var system_font := load(UI_FONT_PATH) as Font
	font_speech = _load_face(FONT_SPEECH_PATH, system_font)
	font_narration = _load_face(FONT_NARRATION_PATH, system_font)
	if font_speech == null:
		font_speech = ThemeDB.fallback_font
	if font_narration == null:
		font_narration = font_speech

func _load_face(path: String, fallback: Font) -> Font:
	if not ResourceLoader.exists(path):
		return fallback
	var f := load(path) as Font
	if f == null:
		return fallback
	if fallback and f is FontFile:
		var fb: Array[Font] = []
		fb.append(fallback)
		(f as FontFile).fallbacks = fb
	return f


## --- 序章二 ---------------------------------------------------------------------------------------
func _art_dress(r: Rect2) -> void:
	_hlines(r, 0, 1, 8.0, Color(INK, 0.1))
	draw_line(_p(r, .2, .12), _p(r, .34, .12), INK, 3.0)
	draw_line(_p(r, .27, .12), _p(r, .27, .2), INK, 2.0)
	_graham(r, .5, .96, .86, "carry")
	draw_circle(_p(r, .5, .3), 3.0, PAPER)
	draw_circle(_p(r, .5, .36), 3.0, PAPER)

## The shop's front door from the inside; its handle turns the page.
func _art_front_door(r: Rect2) -> void:
	_hlines(r, 0, 1, 8.0, Color(INK, 0.1))
	var door := Rect2(_p(r, .15, .06), r.size * Vector2(.7, .9))
	draw_rect(door, PAPER)
	draw_rect(door, INK, false, 4.0)
	var win := Rect2(_p(r, .3, .12), r.size * Vector2(.4, .2))
	_hlines(win, 0, 1, 4.0, Color(PRINT_BLUE, 0.6))
	draw_rect(win, INK, false, 3.0)
	draw_rect(Rect2(_p(r, .25, .42), r.size * Vector2(.5, .44)), Color(INK, 0.6), false, 2.0)
	draw_circle(_p(r, .78, .52), 8.0, INK)
	draw_line(_p(r, .78, .52), _p(r, .7, .52), INK, 4.0)

## Stone Street as one long picture: tin roofs, iron fences, iron people on the steps, the bar's crooked
## sign at the far end. r is the whole street (wider than its frame); pan walks along it.
func _art_street_wide(r: Rect2) -> void:
	var y := 0.0
	var gap := 0.02
	while y < 0.4:
		draw_line(_p(r, 0, y), _p(r, 1, y), Color(PRINT_BLUE, 0.5), 1.0)
		y += gap
		gap *= 1.15
	for i in 11:
		var u := i * 0.085
		var top := 0.3 + 0.06 * float((i * 7) % 3)
		_shape(r, [Vector2(u, .82), Vector2(u, top + .04), Vector2(u + .04, top), Vector2(u + .08, top + .04), Vector2(u + .08, .82)], INK)
		for k in 4:
			draw_line(_p(r, u + k * .02, top + .03), _p(r, u + k * .02 + .005, top + .1), Color(PAPER, 0.25), 1.0)
		draw_rect(Rect2(_p(r, u + .02, .62), r.size * Vector2(.03, .2)), PRINT_BLUE.darkened(0.3))
	for i in 40:
		var fu := i * 0.022
		draw_line(_p(r, fu, .7), _p(r, fu, .82), Color(INK, 0.7), 2.0)
	draw_line(_p(r, 0, .72), _p(r, .88, .72), Color(INK, 0.7), 2.0)
	draw_line(_p(r, 0, .82), _p(r, 1, .82), INK, 2.0)
	for i in 60:
		draw_circle(_p(r, fmod(i * 0.137, 1.0), .84 + fmod(i * 0.071, 0.14)), 1.5, Color(INK, 0.5))
	for u in [.2, .4, .62, .76]:
		_robot(r, u, .82, .3, "sitter")
	# the bar at the end, its sign hanging crooked
	_shape(r, [Vector2(.88, .82), Vector2(.88, .3), Vector2(1, .26), Vector2(1, .82)], INK)
	var sign := PackedVector2Array([_p(r, .89, .22), _p(r, .99, .25), _p(r, .985, .31), _p(r, .885, .28)])
	draw_colored_polygon(sign, PRINT_BLUE)
	var door := Rect2(_p(r, .9, .45), r.size * Vector2(.06, .37))
	draw_rect(door, PRINT_BLUE.darkened(0.4))
	draw_rect(door, PAPER, false, 1.5)
	# Graham walking, kept a little left of the middle of the frame
	var bob := sin(walk_bob * 0.3) * 3.0
	_graham(r, _graham_street_u(), .86, .5, "stand")
	draw_rect(Rect2(_p(r, _graham_street_u(), .58) + Vector2(-4, bob), Vector2(8, 10)), PRINT_BLUE)


## --- 序章二: the bar by day (the bartender reaches into every panel) -------------------------------
func _his_head() -> Vector2:
	return Vector2(BOOK_POS.x + PAGE.x, BOOK_POS.y + PAGE.y * 0.47)

func _bar_bg(r: Rect2) -> void:
	draw_rect(r, PAPER.darkened(0.14))
	_hlines(r, 0, .62, 5.0, Color(INK, 0.22))
	draw_rect(Rect2(_p(r, 0, .755), r.size * Vector2(1, .245)), PAPER.darkened(0.42))
	for k in 9:
		draw_line(_p(r, k * .125, .755), _p(r, k * .125, 1), Color(INK, 0.25), 1.0)
	draw_rect(Rect2(_p(r, 0, .72), r.size * Vector2(1, .035)), INK)

func _wd40(c: Vector2, sc: float) -> void:
	var can := Rect2(c - Vector2(7, 12) * sc, Vector2(14, 24) * sc)
	draw_rect(can, PAPER)
	draw_rect(Rect2(can.position + Vector2(0, can.size.y * 0.3), Vector2(can.size.x, can.size.y * 0.4)), PRINT_BLUE)
	draw_rect(can, INK, false, 1.5)
	draw_line(can.position + Vector2(can.size.x * 0.5, 0), can.position + Vector2(can.size.x * 0.5, -5 * sc), INK, 2.0)

## Where each tentacle's tip is now: resting, or partway through its job.
func _tentacle_tip(job: String) -> Vector2:
	var t := maxf(float(bar_act[job]), 0.0)
	var sway := Vector2(sin(time * 1.7 + job.length()) * 4.0, cos(time * 1.3 + job.length()) * 3.0)
	match job:
		"wipe":
			var r := _rect_of("bar_wipe")
			var u := 0.5 + (sin(t * TAU * 2.0) * 0.22 if t > 0.0 and t < 1.0 else 0.0)
			return _p(r, u, .7) + sway * 0.3
		"serve":
			var r := _rect_of("bar_serve")
			return _p(r, .82, .22).lerp(_p(r, .5, .5), ease(t, -2.0) if t < 1.0 else 0.0) + sway
		"pay":
			var r := _rect_of("bar_pay")
			var rest := _p(r, .18, .2)
			var coins := _p(r, .55, .68)
			if t <= 0.0 or t >= 1.0:
				return rest + sway
			return rest.lerp(coins, t * 2.0) if t < 0.5 else coins.lerp(rest, (t - 0.5) * 2.0)
		"job":
			var r := _rect_of("bar_job")
			if waiting != "job" and t <= 0.0:
				return _p(r, .1, .1) + sway
			return _p(r, .62, .56).lerp(_p(r, .42, .66), ease(t, -2.0)) + sway * (1.0 - t)
	return _his_head()

func _tentacle(from: Vector2, to: Vector2, w: float) -> void:
	var mid := (from + to) * 0.5 + Vector2(sin(time * 1.2 + to.x * 0.01) * 18.0, -30.0)
	var prev := from
	for i in range(1, 13):
		var t := i / 12.0
		var q := from.lerp(mid, t).lerp(mid.lerp(to, t), t)
		draw_line(prev, q, INK, lerpf(w, 2.5, t))
		prev = q

func _draw_bartender() -> void:
	var head := _his_head()
	draw_line(Vector2(head.x, BOOK_POS.y - 6), head, INK, 22.0)
	var left := head + Vector2(-46, 46)
	var right := head + Vector2(46, 46)
	draw_line(head, left, INK, 14.0)
	draw_line(head, right, INK, 14.0)
	draw_circle(head, 15.0, INK)
	draw_circle(head + Vector2(-6, -3), 3.0, PRINT_BLUE.lightened(0.3))
	draw_circle(head + Vector2(6, -3), 3.0, PRINT_BLUE.lightened(0.3))
	for k in 6:
		var base := left if k % 2 == 0 else right
		var a := PI * (0.3 + 0.08 * k) if k % 2 == 1 else PI * (0.62 - 0.08 * k)
		var tip := base + Vector2(cos(a), sin(a)) * (50.0 + 12.0 * (k % 3)) + Vector2(sin(time * 1.5 + k) * 6.0, 0)
		_tentacle(base, tip, 5.0)
	for job in ["wipe", "serve", "pay", "job"]:
		var base := left if job in ["wipe", "serve"] else right
		var tip := _tentacle_tip(job)
		_tentacle(base, tip, 8.0)
		var t := float(bar_act[job])
		match job:
			"wipe":
				draw_rect(Rect2(tip - Vector2(12, 5), Vector2(24, 12)), PRINT_BLUE.lightened(0.3))
			"serve":
				if t < 1.0:
					_wd40(tip + Vector2(0, 10), 1.0)
			"pay":
				if t >= 0.5 and t < 1.0:
					draw_circle(tip, 6.0, PAPER)
					draw_arc(tip, 6.0, 0, TAU, 12, INK, 1.5)
			"job":
				if waiting == "job" or (t > 0.0 and t < 1.0):
					var slip := Rect2(tip - Vector2(13, 9), Vector2(26, 18))
					draw_rect(slip, PAPER)
					draw_rect(slip, INK, false, 1.2)
					for k in 3:
						draw_line(tip + Vector2(-10, -4 + k * 4), tip + Vector2(10, -4 + k * 4), Color(INK, 0.5), 1.0)

func _art_bar_wipe(r: Rect2) -> void:
	_bar_bg(r)
	_drinker(r, .3, .62, "slump")
	var t := float(bar_act["wipe"])
	var ring := _p(r, .55, .7)
	if t < 1.0:
		_ellipse(ring, 22.0, 6.0, Color(PRINT_BLUE.lightened(0.3), 1.0 - maxf(t, 0.0)), false, 3.0)
	else:
		for k in 3:
			draw_line(ring + Vector2(-20 + k * 16, -2), ring + Vector2(-12 + k * 16, -8), Color(PAPER, 0.6), 2.0)

func _art_bar_serve(r: Rect2) -> void:
	_bar_bg(r)
	_drinker(r, .4, .62, "stool")
	if float(bar_act["serve"]) >= 1.0:
		_wd40(_p(r, .5, .64), 1.0)
		if fmod(time, 2.0) < 0.3:
			draw_line(_p(r, .3, .45), _p(r, .25, .41), INK, 2.0)
			draw_line(_p(r, .3, .5), _p(r, .24, .5), INK, 2.0)
	else:
		draw_line(_p(r, .47, .5), _p(r, .52, .4), INK, 4.0)

func _art_bar_pay(r: Rect2) -> void:
	_bar_bg(r)
	_drinker(r, .3, .62, "tilt")
	_wd40(_p(r, .46, .66), 1.0)
	if float(bar_act["pay"]) < 0.5:
		for k in 3:
			draw_circle(_p(r, .56 + k * .03, .7 - k * .01), 6.0, PAPER)
			draw_arc(_p(r, .56 + k * .03, .7 - k * .01), 6.0, 0, TAU, 12, INK, 1.5)

func _art_bar_job(r: Rect2) -> void:
	_bar_bg(r)
	_graham(r, .26, .9, .78, "sit")
	draw_rect(Rect2(_p(r, .24, .5), Vector2(8, 10)), PRINT_BLUE)
	if float(bar_act["job"]) >= 1.0:
		var slip := Rect2(_p(r, .42, .66) - Vector2(13, 9), Vector2(26, 18))
		draw_rect(slip, PAPER)
		draw_rect(slip, INK, false, 1.2)


## --- 序章二: the hotel upstream, the water elevator ------------------------------------------------
func _person(r: Rect2, u: float, v: float, h: float) -> void:
	var H := h * r.size.y
	var b := _p(r, u, v)
	draw_circle(b + Vector2(0, -H * 0.9), H * 0.08, INK)
	draw_rect(Rect2(b + Vector2(-H * 0.13, -H * 0.8), Vector2(H * 0.26, H * 0.5)), INK)
	draw_colored_polygon(PackedVector2Array([b + Vector2(-H * 0.03, -H * 0.8), b + Vector2(H * 0.03, -H * 0.8), b + Vector2(0, -H * 0.62)]), PRINT_BLUE)

func _art_hotel_hall(r: Rect2) -> void:
	for k in 8:
		draw_line(_p(r, 0, .74 + k * .035), _p(r, 1, .74 + k * .035), Color(INK, 0.12), 1.0)
	for k in 10:
		draw_line(_p(r, k * .1, .74), _p(r, k * .1 - .05, 1), Color(INK, 0.12), 1.0)
	var c := _p(r, .5, .14)
	draw_line(_p(r, .5, 0), c, INK, 1.5)
	for k in 5:
		draw_line(c, c + Vector2((k - 2) * 14.0, 18.0), INK, 1.0)
		draw_circle(c + Vector2((k - 2) * 14.0, 20.0), 3.0, PRINT_BLUE)
	var desk := Rect2(_p(r, .6, .52), r.size * Vector2(.34, .22))
	_person(r, .78, .54, .32)
	draw_rect(desk, PAPER)
	draw_rect(desk, INK, false, 2.0)
	draw_rect(Rect2(_p(r, .3, .9), r.size * Vector2(.22, .03)), PAPER.darkened(0.25))
	_graham(r, .41, .9, .5, "stand")
	draw_rect(Rect2(_p(r, .45, .78), r.size * Vector2(.08, .06)), PRINT_BLUE)
	var back := Rect2(_p(r, .04, .34), r.size * Vector2(.12, .5))
	draw_rect(back, INK, false, 2.0)
	draw_circle(_p(r, .14, .6), 3.0, INK)

func _art_toilet(r: Rect2) -> void:
	for k in 9:
		draw_line(_p(r, 0, k * .11), _p(r, 1, k * .11), Color(INK, 0.1), 1.0)
		draw_line(_p(r, k * .125, 0), _p(r, k * .125, 1), Color(INK, 0.1), 1.0)
	draw_rect(Rect2(_p(r, .32, .2), r.size * Vector2(.36, .2)), PAPER)
	draw_rect(Rect2(_p(r, .32, .2), r.size * Vector2(.36, .2)), INK, false, 2.5)
	_shape(r, [Vector2(.4, .7), Vector2(.6, .7), Vector2(.56, .9), Vector2(.44, .9)], PAPER.darkened(0.06))
	_ellipse(_p(r, .5, .6), r.size.x * .2, r.size.y * .1, PAPER)
	_ellipse(_p(r, .5, .6), r.size.x * .2, r.size.y * .1, INK, false, 2.5)
	_ellipse(_p(r, .5, .62), r.size.x * .13, r.size.y * .055, Color(PRINT_BLUE, 0.6))
	if toilet_t >= 0.0:
		var down := clampf(toilet_t * 2.0, 0.0, 1.0)
		var up := clampf(toilet_t * 2.0 - 1.0, 0.0, 1.0)
		var hand := _p(r, .2, -0.05).lerp(_p(r, .5, .62), down).lerp(_p(r, .8, .34), up)
		draw_line(_p(r, 0, 0), hand, INK, 10.0)
		draw_circle(hand, 8.0, INK)
		if up > 0.0:
			# a lens, someone's eye: a dark ring, blue glass, a torn wire hanging off it, dripping
			var w := hand + Vector2(0, 14)
			draw_circle(w, 10.0, INK)
			draw_circle(w, 6.5, PRINT_BLUE)
			draw_circle(w + Vector2(-2, -2), 2.0, Color(PAPER, 0.8))
			draw_polyline(PackedVector2Array([w + Vector2(6, 7), w + Vector2(9, 15), w + Vector2(6, 22), w + Vector2(10, 27)]), INK, 1.5)
			var d := fmod(time * 0.9, 1.0)
			draw_circle(w + Vector2(0, 11 + d * 22.0), 2.0, Color(PRINT_BLUE, (1.0 - d) * up))

## The shaft: upstream's waste water holds the old cabin up; open the valve and it sinks with the water.
func _art_shaft(r: Rect2) -> void:
	draw_rect(r, PAPER.darkened(0.2))
	_hlines(r, 0, 1, 6.0, Color(INK, 0.25))
	var shaft := Rect2(_p(r, .3, 0), r.size * Vector2(.4, 1))
	draw_rect(shaft, PAPER.darkened(0.05))
	var cy := lerpf(.06, .72, ease(valve_turn, -1.6))
	var cabin := Rect2(_p(r, .33, cy), r.size * Vector2(.34, .18))
	var water := Rect2(Vector2(shaft.position.x, cabin.end.y), Vector2(shaft.size.x, shaft.end.y - cabin.end.y))
	draw_rect(water, Color(PRINT_BLUE, 0.55))
	_hlines(water, 0, 1, 5.0, Color(PRINT_BLUE.darkened(0.3), 0.8))
	draw_rect(cabin, INK)
	draw_rect(Rect2(cabin.position + cabin.size * Vector2(.15, .2), cabin.size * Vector2(.3, .45)), PAPER.darkened(0.3))
	draw_line(shaft.position, Vector2(shaft.position.x, shaft.end.y), INK, 3.0)
	draw_line(Vector2(shaft.end.x, shaft.position.y), shaft.end, INK, 3.0)
	# the waste pipe pouring in at the top
	draw_rect(Rect2(_p(r, .7, .04), r.size * Vector2(.3, .05)), INK)
	for k in 4:
		var y := fmod(time * 60.0 + k * 20.0, 60.0)
		draw_line(_p(r, .72, .09) + Vector2(-4, y), _p(r, .72, .09) + Vector2(-8, y + 8), Color(PRINT_BLUE, 0.8), 2.0)
	# Stone Street's roofs at the bottom, where it comes out
	_shape(r, [Vector2(0, 1), Vector2(0, .9), Vector2(.1, .86), Vector2(.2, .9), Vector2(.2, 1)], INK)
	_shape(r, [Vector2(.8, 1), Vector2(.8, .9), Vector2(.9, .85), Vector2(1, .9), Vector2(1, 1)], INK)

func _art_valve(r: Rect2) -> void:
	draw_rect(r, PAPER.darkened(0.2))
	_hlines(r, 0, 1, 6.0, Color(INK, 0.25))
	draw_rect(Rect2(_p(r, 0, .78), r.size * Vector2(1, .1)), INK)
	var c := _p(r, .5, .48)
	var rad := r.size.x * 0.26
	draw_line(c, _p(r, .5, .78), INK, 12.0)
	var turn := valve_turn * TAU * 2.0
	for k in 6:
		var a := turn + TAU * k / 6.0
		draw_line(c, c + Vector2(cos(a), sin(a)) * rad, INK, 5.0)
	draw_arc(c, rad, 0, TAU, 40, INK, 9.0)
	draw_circle(c, 12.0, INK)
	if valve_turn > 0.0 and valve_turn < 1.0 and (dragging or Input.is_key_pressed(KEY_E)):
		for k in 5:
			var y := fmod(time * 90.0 + k * 14.0, 70.0)
			draw_line(_p(r, .1 + k * .05, .88) + Vector2(0, y * 0.4), _p(r, .1 + k * .05, .88) + Vector2(-6, y * 0.4 + 10), Color(PRINT_BLUE, 0.8), 2.0)


## --- 序章二: the bar at night ---------------------------------------------------------------------
func _glass_rect(r: Rect2) -> Rect2:
	return Rect2(_p(r, .44, .6), r.size * Vector2(.06, .12))

func _art_night_counter(r: Rect2) -> void:
	draw_rect(r, PAPER.darkened(0.4))
	_hlines(r, 0, .62, 5.0, Color(INK, 0.3))
	draw_rect(Rect2(_p(r, 0, .72), r.size * Vector2(1, .1)), INK)
	_drinker(r, .13, .36, "slump", Color(INK.lightened(0.18), 0.85))
	_graham(r, .2, .9, .8, "sit")
	var g := _glass_rect(r)
	var level := 0.6 * (1.0 - sip_t) + 0.1
	draw_rect(Rect2(g.position + Vector2(0, g.size.y * (1.0 - level)), Vector2(g.size.x, g.size.y * level)), Color(PRINT_BLUE.lightened(0.4), 0.8))
	draw_rect(g, PAPER, false, 2.0)
	var bottle := Rect2(_p(r, .58, .46), r.size * Vector2(.07, .26))
	draw_rect(bottle, INK)
	draw_rect(Rect2(bottle.position + Vector2(0, bottle.size.y * 0.4), Vector2(bottle.size.x, bottle.size.y * 0.25)), PRINT_BLUE)
	draw_rect(Rect2(bottle.position + Vector2(bottle.size.x * 0.3, -14), Vector2(bottle.size.x * 0.4, 14)), INK)
	_tentacle(_p(r, 1.02, .05), bottle.position + Vector2(bottle.size.x * 0.5, 10), 7.0)
	var book := Rect2(_p(r, .7, .66), r.size * Vector2(.16, .06))
	draw_rect(book, PRINT_BLUE)
	draw_rect(book, INK, false, 1.5)
	if drunk > 0.0 and lan_true <= 0.0:
		draw_rect(Rect2(book.position + Vector2(14, -6) * drunk, book.size), Color(PRINT_BLUE, 0.5 * drunk), false, 2.0)

func _photo_frame(r: Rect2) -> Rect2:
	return Rect2(_p(r, .18, .12), r.size * Vector2(.64, .5))

func _art_night_photo(r: Rect2) -> void:
	draw_rect(r, PAPER.darkened(0.4))
	_hlines(r, 0, 1, 5.0, Color(INK, 0.3))
	var f := _photo_frame(r)
	draw_rect(f.grow(10), INK)
	_art_winter_photo(f)
	var plate := Rect2(_p(r, .4, .66), r.size * Vector2(.2, .05))
	draw_rect(plate, PAPER.darkened(0.1))
	draw_line(plate.position + plate.size * Vector2(.2, .5), plate.position + plate.size * Vector2(.8, .5), INK, 1.5)
	draw_line(_p(r, 0, .94), _p(r, 1, .94), INK, 2.0)

## The photo named 开幕日 that shows winter: the red house in snow, someone up a ladder at the door,
## a little white bear on the ground (as in chapter one's S01 winter photo).
func _art_winter_photo(r: Rect2) -> void:
	draw_rect(r, PAPER.darkened(0.04))
	_shape(r, [Vector2(.3, .7), Vector2(.3, .36), Vector2(.52, .18), Vector2(.74, .36), Vector2(.74, .7)], Color(INK, 0.85))
	draw_rect(Rect2(_p(r, .47, .48), r.size * Vector2(.1, .22)), PAPER.darkened(0.04))
	draw_line(_p(r, .6, .7), _p(r, .64, .42), INK, 2.0)
	draw_line(_p(r, .66, .7), _p(r, .7, .42), INK, 2.0)
	for k in 5:
		draw_line(_p(r, .605 + k * .007, .66 - k * .055), _p(r, .665 + k * .007, .66 - k * .055), INK, 1.5)
	draw_circle(_p(r, .67, .37), r.size.y * .03, INK)
	_shape(r, [Vector2(0, 1), Vector2(0, .72), Vector2(.3, .68), Vector2(.7, .7), Vector2(1, .66), Vector2(1, 1)], PAPER)
	_hlines(Rect2(_p(r, 0, .8), r.size * Vector2(1, .2)), 0, 1, 6.0, Color(PRINT_BLUE, 0.25))
	var bear := _p(r, .3, .84)
	var look := 6.0 if lan_run >= 1.0 else 0.0
	_ellipse(bear, r.size.x * .06, r.size.y * .045, PAPER)
	_ellipse(bear, r.size.x * .06, r.size.y * .045, INK, false, 1.5)
	var bh := bear + Vector2(r.size.x * .05, -r.size.y * .04) + Vector2(look * 0.5, -look * 0.3)
	draw_circle(bh, r.size.y * .03, PAPER)
	draw_arc(bh, r.size.y * .03, 0, TAU, 14, INK, 1.5)
	draw_circle(bh + Vector2(2, -1), 1.5, INK)
	for i in 30:
		var x := fmod(i * 0.173, 1.0)
		var y := fmod(i * 0.311 + time * 0.03 * (1 + i % 3), 1.0)
		draw_circle(_p(r, x, y), 1.3, Color(PAPER, 0.9))
	draw_rect(r, INK, false, 1.0)

## LAN as she is, seen only by a drunk Graham: white hair, two tails, blue eyes, a blue dress.
func _lan_true_pos() -> Vector2:
	var a := _p(_rect_of("night_counter"), .74, .66)
	var b := _p(_rect_of("night_photo"), .54, .94)
	var t := ease(lan_run, -1.8)
	return a.lerp(b, t) + Vector2(0, -sin(PI * t) * 90.0 - absf(sin(t * PI * 4.0)) * 14.0 * (1.0 - t))

func _lan_true_h() -> float:
	return lerpf(0.26, 0.46, ease(lan_run, -1.8)) * _rect_of("night_counter").size.y

func _lan_hand() -> Vector2:
	var p := _lan_true_pos()
	var H := _lan_true_h()
	if lan_run >= 1.0:
		return _p(_photo_frame(_rect_of("night_photo")), .44, .86)
	return p + Vector2(H * 0.2, -H * 0.55)

func _draw_night_overlay() -> void:
	if lan_true <= 0.0:
		return
	var p := _lan_true_pos()
	var H := _lan_true_h()
	var a := lan_true
	var crouch := lan_run <= 0.0
	var head := p + Vector2(0, -H * (0.62 if crouch else 0.88))
	var hr := H * 0.11
	var hem := p + Vector2(0, -H * (0.12 if crouch else 0.3))
	draw_line(hem + Vector2(-H * 0.05, 0), p + Vector2(-H * 0.07, 0), Color(INK, a), 3.0)
	draw_line(hem + Vector2(H * 0.05, 0), p + Vector2(H * 0.07, 0), Color(INK, a), 3.0)
	draw_colored_polygon(PackedVector2Array([head + Vector2(0, hr), hem + Vector2(-H * 0.17, 0), hem + Vector2(H * 0.17, 0)]), Color(LAN_BLUE, a))
	draw_line(head + Vector2(0, hr * 1.6), _lan_hand(), Color(PAPER, a), 3.0)
	draw_circle(_lan_hand(), 4.0, Color(PAPER, a))
	for s in [-1.0, 1.0]:
		var tail := PackedVector2Array([head + Vector2(s * hr * 0.7, -hr * 0.6), head + Vector2(s * hr * 2.0, hr * 0.2), head + Vector2(s * hr * 1.7, hr * 1.8), head + Vector2(s * hr * 1.2, hr * 0.3)])
		draw_colored_polygon(tail, Color(PAPER, a))
		draw_polyline(tail, Color(INK, a * 0.6), 1.2)
	draw_circle(head, hr, Color(PAPER, a))
	draw_arc(head, hr, PI * 1.05, PI * 1.95, 12, Color(PAPER.darkened(0.05), a), hr * 0.6)
	draw_arc(head, hr, 0, TAU, 24, Color(INK, a * 0.6), 1.2)
	var look := 0.4 if lan_run > 0.0 else -0.2
	for s in [-1.0, 1.0]:
		draw_circle(head + Vector2(s * hr * 0.36 + look * hr * 0.3, hr * 0.1), maxf(1.6, hr * 0.13), Color(LAN_BLUE, a))

## The snow comes out of the photo over everything, then the page goes white into chapter one.
func _draw_snow_out() -> void:
	var src := _photo_frame(_rect_of("night_photo"))
	var full := Rect2(Vector2(-20, -20), VIEW + Vector2(40, 40))
	var e := ease(water_rise, -2.2)
	var r := Rect2(src.position.lerp(full.position, e), src.size.lerp(full.size, e))
	draw_rect(r, Color(PAPER, 0.92))
	for i in 160:
		var x := fmod(i * 0.173, 1.0)
		var y := fmod(i * 0.311 + time * 0.08 * (1 + i % 3), 1.0)
		draw_circle(_p(r, x, y), 1.6 + (i % 3), Color(PRINT_BLUE, 0.35))
	if fade > 0.0:
		draw_rect(Rect2(Vector2.ZERO, VIEW), Color(PAPER, fade))
