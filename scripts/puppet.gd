class_name Puppet
extends RefCounted
## A cut-out paper puppet: one texture per body part, hung on pivots, read from
## res://assets/characters/<name>/rig.json (made by tools/art/puppet/cut.py from the AI sheets).
##
## It draws itself inside any CanvasItem's _draw():
##     Puppet.get_rig("graham").draw(self, foot_pos, 120.0, "walk", time)
## `foot_pos` is the ground point between the feet, `h` the height in pixels.
## Moves are procedural, by part name, so every rig that has the part gets them:
##   idle (always on), walk, sit, crouch, carry, lie, wave, talk.  Combine with "+", e.g. "carry+walk".
## opts: flip (bool), color (Color, multiplies the art), outer (Transform2D the caller is already drawing with),
##       speed (walk speed, default 7), look (-1..1 head turn), phase (offset so two puppets don't move in step).

const ROOT := "res://assets/characters/%s/"

static var _cache := {}

var rig_name := ""
var height := 1.0
var width := 1.0
var kind := "biped"
var parts: Array = []      # {name, parent:int, pivot:Vector2, tl:Vector2, tip:Vector2, z:int, tex:Texture2D}
var index := {}            # name -> int
var order: Array[int] = [] # draw order
var tentacles: Array[int] = []  # k of every t<k>_a part (the bartender's arms)
var pose := {}             # name -> [rotation, Vector2 scale]
var root_off := Vector2.ZERO


static func get_rig(n: String) -> Puppet:
	if not _cache.has(n):
		var p := Puppet.new()
		_cache[n] = p if p._load(n) else null
	return _cache[n]


func _load(n: String) -> bool:
	var txt := FileAccess.get_file_as_string(ROOT % n + "rig.json")
	var data = JSON.parse_string(txt)
	if typeof(data) != TYPE_DICTIONARY:
		push_error("Puppet: no rig for %s" % n)
		return false
	rig_name = n
	height = float(data["height"])
	width = float(data["width"])
	kind = str(data.get("kind", "biped"))
	for d in data["parts"]:
		var tex: Texture2D = load(ROOT % n + str(d["name"]) + ".png")
		if tex == null:
			push_error("Puppet: missing part %s/%s" % [n, d["name"]])
			return false
		index[str(d["name"])] = parts.size()
		parts.append({
			"name": str(d["name"]),
			"parent": index.get(str(d["parent"]), -1),
			"pivot": Vector2(d["pivot"][0], d["pivot"][1]),
			"tl": Vector2(d["tl"][0], d["tl"][1]),
			"tip": Vector2(d["tip"][0], d["tip"][1]),
			"z": int(d["z"]),
			"tex": tex,
		})
	for nm in index:
		if nm.begins_with("t") and nm.ends_with("_a") and nm.substr(1, nm.length() - 3).is_valid_int():
			tentacles.append(int(nm.substr(1, nm.length() - 3)))
	var keyed: Array = []
	for i in parts.size():
		keyed.append([parts[i]["z"] * 1000 + i, i])
	keyed.sort_custom(func(a, b): return a[0] < b[0])
	for k in keyed:
		order.append(k[1])
	return true


func has_part(n: String) -> bool:
	return index.has(n)


## Draw the puppet. Leaves the canvas transform as `opts.outer` (identity if not given).
func draw(ci: CanvasItem, foot: Vector2, h: float, anim := "idle", t := 0.0, opts := {}) -> void:
	var outer: Transform2D = opts.get("outer", Transform2D.IDENTITY)
	var k := h / height
	var fl := -1.0 if opts.get("flip", false) else 1.0
	var mod: Color = opts.get("color", Color.WHITE)
	compute_pose(anim, t + float(opts.get("phase", 0.0)), opts)
	var base := outer * Transform2D(0.0, Vector2(k * fl, k), 0.0, foot) * Transform2D(0.0, root_off)
	var xf: Array[Transform2D] = []
	xf.resize(parts.size())
	for i in parts.size():
		var p: Dictionary = parts[i]
		var par: int = p["parent"]
		var pv: Array = pose.get(p["name"], [0.0, Vector2.ONE])
		var rel: Vector2 = p["pivot"] - (parts[par]["pivot"] if par >= 0 else Vector2.ZERO)
		var local := Transform2D(pv[0], pv[1], 0.0, rel)
		xf[i] = (base if par < 0 else xf[par]) * local
	for i in order:
		ci.draw_set_transform_matrix(xf[i])
		ci.draw_texture(parts[i]["tex"], parts[i]["tl"] - parts[i]["pivot"], mod)
	ci.draw_set_transform_matrix(outer)


## Where a part's pivot ends up on screen for the last draw-less pose (e.g. to put a book in her hands).
func part_point(n: String, foot: Vector2, h: float, along := 1.0, opts := {}) -> Vector2:
	if not index.has(n):
		return foot
	var k := h / height
	var fl := -1.0 if opts.get("flip", false) else 1.0
	var chain: Array[int] = []
	var i: int = index[n]
	while i >= 0:
		chain.push_front(i)
		i = parts[i]["parent"]
	var x := Transform2D(0.0, Vector2(k * fl, k), 0.0, foot) * Transform2D(0.0, root_off)
	for j in chain:
		var p: Dictionary = parts[j]
		var par: int = p["parent"]
		var pv: Array = pose.get(p["name"], [0.0, Vector2.ONE])
		x = x * Transform2D(pv[0], pv[1], 0.0, p["pivot"] - (parts[par]["pivot"] if par >= 0 else Vector2.ZERO))
	var p2: Dictionary = parts[index[n]]
	return x * ((p2["tip"] - p2["pivot"]) * along)


func _r(n: String, rot: float) -> void:
	if index.has(n):
		var pv: Array = pose.get(n, [0.0, Vector2.ONE])
		pose[n] = [pv[0] + rot, pv[1]]


func _s(n: String, sc: Vector2) -> void:
	if index.has(n):
		var pv: Array = pose.get(n, [0.0, Vector2.ONE])
		pose[n] = [pv[0], pv[1] * sc]


## Rotation sign: positive turns a part clockwise on screen. For a part hanging down on the
## viewer's left ("_l") that swings it outward; on the right ("_r") inward.
func compute_pose(anim: String, t: float, opts := {}) -> void:
	pose = {}
	root_off = Vector2.ZERO
	var moves := anim.split("+")
	# idle: breathe, sway a little. Always on, so nobody is ever a cardboard cut-out standing still.
	var b := sin(t * 1.7)
	_s("torso", Vector2(1.0, 1.0 + 0.012 * b))
	_r("head", 0.035 * sin(t * 0.9) + 0.12 * float(opts.get("look", 0.0)))
	_r("arm_l", 0.04 * sin(t * 1.7 + 0.5))
	_r("arm_r", -0.04 * sin(t * 1.7 + 0.5))
	_r("hair_l", 0.06 * sin(t * 1.3))
	_r("hair_r", -0.06 * sin(t * 1.3 + 0.4))
	_r("bulb", 0.09 * sin(t * 1.1))
	_r("bag", 0.05 * sin(t * 1.7 + 1.0))
	_r("trunk", 0.012 * sin(t * 0.7))
	for k in tentacles:
		# each tentacle curls on its own beat: inner part slow, outer part following late
		_r("t%d_a" % k, 0.09 * sin(t * 1.2 + k * 0.9))
		_r("t%d_b" % k, 0.22 * sin(t * 1.2 + k * 0.9 - 0.9))
	for m in moves:
		match m:
			"walk":
				var ph := t * float(opts.get("speed", 7.0))
				var s := sin(ph)
				var ll := maxf(0.0, s)
				var lr := maxf(0.0, -s)
				root_off.y -= height * 0.016 * absf(s)
				_r("torso", 0.035 * s)
				_r("head", -0.03 * s)
				_s("leg_l", Vector2(1.0, 1.0 - 0.13 * ll))
				_s("shin_l", Vector2(1.0, 1.0 - 0.06 * ll))
				_r("leg_l", -0.04 * s)
				_s("leg_r", Vector2(1.0, 1.0 - 0.13 * lr))
				_s("shin_r", Vector2(1.0, 1.0 - 0.06 * lr))
				_r("leg_r", -0.04 * s)
				_r("foot_l", -0.18 * ll)
				_r("foot_r", 0.18 * lr)
				if not moves.has("carry"):
					_r("arm_l", 0.10 * s)
					_r("arm_r", 0.10 * s)
					_r("fore_l", 0.08 * s)
					_r("fore_r", 0.08 * s)
				_r("hair_l", 0.08 * s)
				_r("hair_r", 0.08 * s)
			"carry":
				_r("arm_l", -0.25)
				_r("fore_l", -1.25)
				_r("hand_l", -0.3)
				_r("arm_r", 0.25)
				_r("fore_r", 1.25)
				_r("hand_r", 0.3)
			"sit":
				root_off.y += height * 0.2
				_s("leg_l", Vector2(1.0, 0.22))
				_s("leg_r", Vector2(1.0, 0.22))
				_r("leg_l", 0.25)
				_r("leg_r", -0.25)
				_r("shin_l", -0.25)
				_r("shin_r", 0.25)
				_r("arm_l", -0.15)
				_r("arm_r", 0.15)
			"crouch":
				root_off.y += height * 0.12
				_s("leg_l", Vector2(1.0, 0.7))
				_s("leg_r", Vector2(1.0, 0.7))
				_r("leg_l", 0.2)
				_r("leg_r", -0.2)
				_r("shin_l", -0.2)
				_r("shin_r", 0.2)
				_r("head", 0.12)
			"lie":
				# drawn standing then turned on its side by the caller's `outer`; here just go limp
				_r("arm_l", -0.1)
				_r("arm_r", 0.1)
				_r("head", -0.2)
			"wave":
				_r("arm_r", -2.3 + 0.1 * sin(t * 3.0))
				_r("fore_r", -0.6 + 0.45 * sin(t * 8.0))
			"talk":
				_r("head", 0.05 * sin(t * 9.0))
				_s("torso", Vector2(1.0, 1.0 + 0.006 * sin(t * 9.0)))
