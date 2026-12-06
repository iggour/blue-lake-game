extends Node2D

## S01 style sample (winter, just walked in). Standalone: does not touch main.gd or the chapter flow.
## Art: tools/art/s01_style_sample.py -> assets/style_sample/s01_*.png (2x the 1152x648 view).
## Graham is a solid silhouette, to fix her height against the room before any character art.
## A/D or arrows walk; W/S step nearer or back on the carpet; Tab cycles normal / grey / stamp-size grey.

const ART := "res://assets/style_sample/"
const TEX_SCALE := 0.5
const FLOOR_TOP := 545.0
const FLOOR_BOTTOM := 600.0
const SPEED := 200.0

var bg: Sprite2D
var grey: Sprite2D
var stamp: Sprite2D
var graham: Sprite2D
var graham_pos := Vector2(230, 588)
var check_mode := 0

func _ready() -> void:
	bg = _sprite("s01_normal.png")
	grey = _sprite("s01_check_gray.png")
	grey.visible = false
	stamp = Sprite2D.new()
	stamp.texture = load(ART + "s01_check_stamp.png")
	stamp.centered = false
	stamp.scale = Vector2(2.0, 2.0)
	stamp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stamp.visible = false
	add_child(stamp)
	graham = Sprite2D.new()
	graham.texture = load(ART + "s01_graham.png")
	graham.centered = false
	graham.scale = Vector2(TEX_SCALE, TEX_SCALE)
	add_child(graham)
	_place_graham()

func _sprite(file: String) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load(ART + file)
	s.centered = false
	s.scale = Vector2(TEX_SCALE, TEX_SCALE)
	add_child(s)
	return s

func _process(delta: float) -> void:
	var v := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		v.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		v.x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		v.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		v.y += 1
	if v != Vector2.ZERO:
		move(v * SPEED * delta)

func _unhandled_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k and k.pressed and not k.echo and k.keycode == KEY_TAB:
		cycle_check()
	elif k and k.pressed and k.keycode == KEY_ESCAPE:
		get_tree().quit()

## Public so the test can drive it.
func move(d: Vector2) -> void:
	graham_pos.x = clampf(graham_pos.x + d.x, 40.0, 1112.0)
	graham_pos.y = clampf(graham_pos.y + d.y, FLOOR_TOP, FLOOR_BOTTOM)
	_place_graham()

func cycle_check() -> void:
	check_mode = (check_mode + 1) % 3
	bg.visible = check_mode == 0
	grey.visible = check_mode == 1
	stamp.visible = check_mode == 2
	graham.visible = check_mode != 2

func _place_graham() -> void:
	var size := graham.texture.get_size() * TEX_SCALE
	graham.position = graham_pos - Vector2(size.x * 0.5, size.y)
	queue_redraw()

func _draw() -> void:
	if check_mode != 2:
		draw_set_transform(graham_pos + Vector2(2, 0), 0.0, Vector2(1.0, 0.24))
		draw_circle(Vector2.ZERO, 26.0, Color(0, 0, 0, 0.45))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
