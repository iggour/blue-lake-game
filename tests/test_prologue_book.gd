extends SceneTree

## Prologue one, the picture book: every line it asks for exists, and a player can page from the cover
## to the end doing each spread's one thing the way a player would (click, screw, latch, keep still, click).
##
## Headless:      "$G" --headless --path . --script tests/test_prologue_book.gd
## With a window: "$G" --path . res://scenes/prologue/prologue_book.tscn   (to play it)

const BookScene := preload("res://scenes/prologue/prologue_book.tscn")

var book: Node2D
var failures: Array[String] = []
var seen := {}
## With a window, a screenshot of every spread and every new thing the book asks for (-> .artifacts/screenshots/).
const SHOT_DIR := "res://.artifacts/screenshots"
var shots_on := false
var shot_n := 0
var last_spread := -1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	book = BookScene.instantiate()
	root.add_child(book)
	await _frames(3)
	book.turn_time = 0.05
	book.leave_to_scene = false
	shots_on = DisplayServer.get_name() != "headless"
	if shots_on:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	for id in ["p1.cover.title", "p2.title", "p2.hint.grab", "p2.hint.drink", "select.prologue2", "select.s06", book.NARRATOR_ID, "p1.hint.still", "select.title", "select.prologue"]:
		if not book.lines.has(id):
			failures.append("no line " + id)
	for sp in book.spreads:
		for s in sp["steps"]:
			if s.has("t") and not book.lines.has(s["t"]):
				failures.append("no line " + s["t"])
			if s.has("at") and not (s["at"][0] in ["screen", "graham_street", "bartender", "lan_true"]):
				var found := false
				for p in sp["panels"]:
					found = found or p["name"] == s["at"][0]
				if not found:
					failures.append("%s speaks from panel %s, which is not on that spread" % [s["t"], s["at"][0]])
	var start := Time.get_ticks_msec()
	while true:
		if Time.get_ticks_msec() - start > 90000:
			failures.append("stuck at spread %s step %d waiting '%s'" % [book.spreads[book.spread_i]["id"], book.step_i, book.waiting])
			break
		if book.turning:
			await _frames(1)
			continue
		if book.finished:
			break
		if book.spread_i != last_spread:
			last_spread = book.spread_i
			await _shot("spread_" + str(book.spreads[book.spread_i]["id"]))
		if book.waiting != "":
			if not seen.has(book.waiting):
				seen[book.waiting] = true
				await _shot("ask_" + book.waiting)
				await _do(book.waiting)
			await _frames(1)
			continue
		if book.text_id != "":
			book._primary()  # finish typing
			book._primary()  # next
		elif book.can_turn:
			if book.spreads[book.spread_i].has("turn_at"):
				# a door is the page here: click its handle
				if not book._click_world(book._turn_rect().get_center()):
					failures.append("the door on %s did not turn the page" % book.spreads[book.spread_i]["id"])
					book._start_turn()
			else:
				book._start_turn()
		await _frames(1)
	for w in ["intro", "curtain", "door", "box", "lamp", "look", "knock", "case", "descend", "carry", "nightfall", "moon_face", "moon_book", "moon_face2", "moon_book2", "lie", "moon_sleep", "moon_melt", "flood", "wake", "mouse", "walk_half", "walk_end", "bar", "job", "toilet", "valve", "drink", "drink_more", "drunk", "lan_run", "grab", "sink", "fade"]:
		if not seen.has(w):
			failures.append("the book never asked for '%s'" % w)
	if book.flower_red < 1.0:
		failures.append("the flowers never turned red")
	if book.merge < 1.0:
		failures.append("the two panels of the upstairs room never merged")
	if not book.night_in:
		failures.append("the night spread never pushed in through the window")
	if book.sips < 3:
		failures.append("Graham did not get her three drinks")
	if book.valve_turn < 1.0:
		failures.append("the valve never opened")
	if failures.is_empty():
		print("TEST PASS: prologue book, cover to end")
	else:
		for f in failures:
			print("TEST FAIL: " + f)
	quit(0 if failures.is_empty() else 1)

func _do(w: String) -> void:
	match w:
		"intro", "look", "knock", "descend", "nightfall", "lie", "flood", "wake", "drunk", "lan_run", "sink", "fade":
			# little films: let them play out on their own
			var t0 := Time.get_ticks_msec()
			while book.waiting == w:
				if Time.get_ticks_msec() - t0 > 10000:
					failures.append("the %s film never finished" % w)
					return
				await _frames(1)
		"curtain":
			var r: Rect2 = book._rect_of("window_l")
			for i in 5:
				book._click_world(book._p(r, .6, .4))
				book.dragging = false
				await _frames(1)
			if book.curtain_open < 1.0:
				failures.append("five tugs did not open the curtain")
		"box":
			if book._click_world(book._bulb_pos(book._rect_of("lamp"))):
				failures.append("the bulb answered before the box was open")
			book._click_world(book._tape_rect(book._rect_of("lamp")).get_center())
			if not book.box_cut:
				failures.append("clicking the tape did not cut it")
		"door":
			book._click_world(book._rect_of("door").get_center())
			await _frames(2)
			if book.closeup != "door":
				failures.append("clicking the door panel did not open a closeup")
			book._close_closeup()
		"lamp":
			if book._click_world(book._rect_of("flower").get_center()):
				failures.append("the flower panel reacted to a click while the lamp was the thing to do")
			for i in 3:
				book._click_world(book._bulb_pos(book._rect_of("lamp")))
				await _frames(1)
			if not book.lamp_lit:
				failures.append("three turns of the bulb did not light the lamp")
		"case":
			book._click_world(book._rect_of("case").get_center())
			await _frames(2)
			book._close_closeup()
			if book.waiting != "case":
				failures.append("closing the suitcase closeup before opening it moved the story on")
			book._click_world(book._rect_of("case").get_center())
			await _frames(2)
			var r: Rect2 = book._closeup_rect()
			for i in 2:
				book._closeup_click(book._latch_pos(r, i))
			var t1 := Time.get_ticks_msec()
			while book.case_open < 1.0 and Time.get_ticks_msec() - t1 < 4000:
				await _frames(1)
			if book.case_open < 1.0:
				failures.append("both latches did not open the suitcase")
				return
			if not book._closeup_click(book._case_book_rect(r).get_center()):
				failures.append("the book in the open suitcase could not be taken out")
		"still":
			var t0 := Time.get_ticks_msec()
			while book.lan_alpha < 1.0 or book.lan_hold < 0.8:
				if Time.get_ticks_msec() - t0 > 12000:
					failures.append("keeping still never brought the outline out")
					return
				await _frames(1)
			book._on_activity()
		"walk_half", "walk_end", "valve":
			# hold the button down and wait
			var where: Vector2 = book._wide_rect().get_center() if w != "valve" else book._p(book._rect_of("valve"), .5, .48)
			if not book._click_world(where):
				failures.append("pressing on the %s did nothing" % w)
			var t2 := Time.get_ticks_msec()
			while book.waiting == w and Time.get_ticks_msec() - t2 < 12000:
				await _frames(1)
			book.dragging = false
			if book.waiting == w:
				failures.append("holding the button never got through '%s'" % w)
		"bar":
			if book._click_world(book._rect_of("bar_job").get_center()):
				failures.append("the job panel answered before the bartender had served everyone")
			for job in ["wipe", "serve", "pay"]:
				book._click_world(book._rect_of("bar_" + job).get_center())
		"job":
			book._click_world(book._rect_of("bar_job").get_center())
		"toilet":
			book._click_world(book._p(book._rect_of("toilet"), .5, .62))
		"drink", "drink_more":
			var t3 := Time.get_ticks_msec()
			while book.waiting == w and Time.get_ticks_msec() - t3 < 8000:
				book._click_world(book._glass_rect(book._rect_of("night_counter")).get_center())
				await _frames(1)
		"grab":
			if not book._click_world(book._lan_hand()):
				failures.append("LAN's hand at the photo could not be grabbed")
		"moon_face", "moon_book", "moon_face2", "moon_book2", "moon_sleep", "moon_melt":
			# grab the light where it lands and drag it all the way to Graham or to the book
			if not book._click_world(book._moon_spot()):
				failures.append("the moonlight could not be grabbed at '%s'" % w)
			var to_book: bool = book._moon_wants_book()
			for i in 40:
				book._drag(30.0 if to_book else -30.0)
			book.dragging = false
			var t5 := Time.get_ticks_msec()
			while book.waiting == w and Time.get_ticks_msec() - t5 < 6000:
				await _frames(1)
			if book.waiting == w:
				failures.append("letting the moonlight go never got through '%s'" % w)
		"carry":
			var r: Rect2 = book._rect_of("upstairs")
			if not book._click_world(book._p(r, .62, .5)):
				failures.append("clicking Graham at the foot of the stairs did nothing")
			var t4 := Time.get_ticks_msec()
			while book.waiting == "carry" and Time.get_ticks_msec() - t4 < 5000:
				await _frames(1)
		"mouse":
			if not book._click_world(book._mouse_pos()):
				failures.append("clicking the mouse did nothing")

func _shot(name: String) -> void:
	if not shots_on:
		return
	await _frames(2)
	shot_n += 1
	root.get_texture().get_image().save_png(SHOT_DIR + "/p_%02d_%s.png" % [shot_n, name])

func _frames(count: int) -> void:
	for i in range(count):
		await process_frame
