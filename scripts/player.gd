extends CharacterBody2D

class_name GrahamSteel

@export var speed := 230.0
@export var ground_y := 520.0
@export var ground_top := 410.0
var input_locked := false
# Set by the room (S02's conveyor belt): added to the walking velocity every physics frame.
var push_x := 0.0

func _ready() -> void:
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 14.0
	shape.shape = circle
	add_child(shape)
	queue_redraw()

func _physics_process(_delta: float) -> void:
	if input_locked:
		velocity = Vector2.ZERO
	else:
		# Keep movement on a narrow floor strip: WASD remains usable for positioning,
		# but the player cannot walk upward into the walls or artwork.
		var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		velocity = direction * speed
		velocity.x += push_x
	move_and_slide()
	global_position.x = clamp(global_position.x, 0.0, 1120.0)
	global_position.y = clamp(global_position.y, ground_top, ground_y)
	queue_redraw()

## Until the character art is in: a solid silhouette (tools/art/s01_style_sample.py → s01_graham_mask.png, white, tinted here),
## 64 px tall, feet where the old placeholder's feet were, turned the way she last walked.
const SILHOUETTE := "res://assets/style_sample/s01_graham_mask.png"
const HEIGHT := 64.0
var _silhouette: Texture2D
var _facing := 1.0

func _process(_delta: float) -> void:
	if absf(velocity.x - push_x) > 5.0:
		_facing = signf(velocity.x - push_x)

func _draw() -> void:
	if _silhouette == null and ResourceLoader.exists(SILHOUETTE):
		_silhouette = load(SILHOUETTE)
	if _silhouette:
		var sz := _silhouette.get_size()
		var w := HEIGHT * sz.x / sz.y
		var r := Rect2(-w * 0.5, 25.0 - HEIGHT, w, HEIGHT)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(_facing, 1.0))
		# a thin cold rim so she still reads against the dark rooms, then the figure itself
		draw_texture_rect(_silhouette, Rect2(r.position + Vector2(-1.2, -1.0), r.size), false, Color(0.78, 0.84, 0.92, 0.55))
		draw_texture_rect(_silhouette, r, false, Color(0.22, 0.26, 0.34))
		draw_set_transform(Vector2.ZERO)
		return
	draw_circle(Vector2.ZERO, 14.0, Color("#f2c6a0"))
	draw_circle(Vector2(0, -4), 15.0, Color("#2b3547"))
	draw_rect(Rect2(-10, 7, 20, 18), Color("#4b79a8"), true)
	draw_circle(Vector2(-5, -5), 2.0, Color("#17202e"))
	draw_circle(Vector2(5, -5), 2.0, Color("#17202e"))
