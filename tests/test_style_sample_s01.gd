extends SceneTree

## S01 style sample: the art loads, Graham walks, Tab cycles the grey checks.
## Headless:      "$G" --headless --path . --script tests/test_style_sample_s01.gd
## With a window: "$G" --path . --script tests/test_style_sample_s01.gd   (screenshots -> .artifacts/screenshots/)

const SampleScene := preload("res://scenes/style_sample/s01_style_sample.tscn")
const SHOT_DIR := "res://.artifacts/screenshots"

var s: Node2D
var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	s = SampleScene.instantiate()
	root.add_child(s)
	await process_frame
	await process_frame
	for sp in [s.bg, s.grey, s.stamp, s.graham]:
		_check(sp.texture != null, "texture loaded")
	await _shot("sample_s01_1_normal")
	var x0: float = s.graham_pos.x
	s.move(Vector2(400, 0))
	_check(s.graham_pos.x > x0 + 300.0, "Graham walks along the carpet")
	s.move(Vector2(0, -500))
	_check(s.graham_pos.y == s.FLOOR_TOP, "she stays on the floor")
	await _shot("sample_s01_2_at_the_door")
	s.cycle_check()
	_check(s.grey.visible and not s.bg.visible, "Tab: grey")
	await _shot("sample_s01_3_grey")
	s.cycle_check()
	_check(s.stamp.visible and not s.graham.visible, "Tab: stamp-size grey (is the wall a face?)")
	await _shot("sample_s01_4_stamp")
	if failures.is_empty():
		print("TEST PASS: style sample S01")
	else:
		for f in failures:
			print("TEST FAIL: " + f)
	quit()

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)

func _shot(n: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await process_frame
	await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(SHOT_DIR + "/" + n + ".png"))
