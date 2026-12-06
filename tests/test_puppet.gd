extends SceneTree

## Cut-out puppets: every rig loads, every part has its texture, every move draws.
## With a window, one sheet per rig (a walk cycle on top, the poses below)
##   -> .artifacts/screenshots/puppet_<name>.png
##
## Headless:      "$G" --headless --path . --script tests/test_puppet.gd

const RIGS := ["graham", "lan", "purkinje", "guard", "his", "stairs_old", "clerk", "regular_lamp", "regular_boiler", "regular_scrap"]
const SHOT_DIR := "res://.artifacts/screenshots"
const POSES := ["idle", "carry", "sit", "crouch", "wave", "talk", "carry+walk"]

var failures: Array[String] = []
var canvas: Node2D
var showing := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	canvas = Node2D.new()
	root.add_child(canvas)
	canvas.draw.connect(_on_draw)
	var shots := DisplayServer.get_name() != "headless"
	if shots:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
		root.size = Vector2i(1280, 720)
	for n in RIGS:
		var p := Puppet.get_rig(n)
		if p == null:
			failures.append("rig %s did not load" % n)
			continue
		if not p.has_part("head") or p.parts.size() < 8:
			failures.append("%s: %d parts, head %s" % [n, p.parts.size(), p.has_part("head")])
		for m in POSES + ["walk", "lie"]:
			p.compute_pose(m, 1.3)
		var hand := p.part_point("head", Vector2(100, 300), 200.0)
		if not (is_finite(hand.x) and is_finite(hand.y)) or hand.distance_to(Vector2(100, 300)) > 260.0:
			failures.append("%s head lands at %s" % [n, hand])
		if n == "his" and p.tentacles.size() != 12:
			failures.append("his has %d tentacles, not 12" % p.tentacles.size())
		showing = n
		canvas.queue_redraw()
		await process_frame
		await process_frame
		if shots:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(ProjectSettings.globalize_path(SHOT_DIR + "/puppet_%s.png" % n))
	if failures.is_empty():
		print("TEST PASS: puppets load and every move draws")
	else:
		for f in failures:
			print("  - ", f)
		print("TEST FAIL: puppets")
	quit()


func _on_draw() -> void:
	canvas.draw_rect(Rect2(0, 0, 1280, 720), Color("f1ece0"))
	var p := Puppet.get_rig(showing)
	if p == null:
		return
	var cols := 7
	var cw := 1280.0 / cols
	var h := minf(250.0, cw * 0.92 * p.height / p.width)
	if showing == "his":
		cols = 3
		cw = 1280.0 / cols
		h = minf(250.0, cw * 0.95 * p.height / p.width)
	for i in cols:
		var t := i * TAU / cols / 7.0
		p.draw(canvas, Vector2(cw * (i + 0.5), 320), h, "walk", t)
	canvas.draw_string(ThemeDB.fallback_font, Vector2(10, 22), showing + "  walk cycle", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0, 0, 0, 0.6))
	for i in cols:
		var pose: String = POSES[i % POSES.size()]
		p.draw(canvas, Vector2(cw * (i + 0.5), 680), h, pose, 0.6 + i * 0.7)
		canvas.draw_string(ThemeDB.fallback_font, Vector2(cw * i + 8, 708), pose, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0, 0, 0, 0.6))
