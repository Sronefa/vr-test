class_name Wires
extends Node3D
## Loose wires that you connect by hand: squeeze an end, bring it to the terminal of its own
## colour, and let go or hold it there. The wrong one bites.

signal joined(which: int)
signal bitten(h: Hand)

const COLORS := [Color("e0405a"), Color("ffd166"), Color("2ec8c8")]
const REACH := 0.16
const TOUCH := 0.11

var roots: Array[Vector3] = []
var sockets: Array[Vector3] = []
var tips: Array[Vector3] = []
var done: Array[bool] = []
var live := false  # there is current on them already
var _held := [-1, -1]  # by each hand
var _rest: Array[Vector3] = []
var _balls: Array[MeshInstance3D] = []
var _cords: Array[MeshInstance3D] = []
var _sore := 0.0
var _drawn: Array[Vector3] = []


## Everything in the space of this node. Each end starts at `hangs`.
func setup(from: Array, hangs: Array, to: Array, already := 0) -> void:
	for c in get_children():
		c.queue_free()
	roots.assign(from)
	_rest.assign(hangs)
	tips.assign(hangs)
	sockets.assign(to)
	done.clear()
	_balls.clear()
	_cords.clear()
	_drawn.clear()
	for i in roots.size():
		done.append(i < already)
		var look := Toon.mat(COLORS[i], 0.004)
		var cup := Toon.cylinder(0.045, 0.05, look, 0.036)
		cup.position = sockets[i]
		add_child(cup)
		var hole := Toon.cylinder(0.022, 0.054, Toon.mat(Color("15161b")))
		hole.position = sockets[i]
		add_child(hole)
		var ball := Toon.cylinder(0.024, 0.07, Toon.mat(Color("d99a5b"), 0.004), 0.018)
		add_child(ball)
		_balls.append(ball)
		var cord := Toon.mesh(null, look)
		add_child(cord)
		_cords.append(cord)
		_drawn.append(Vector3.INF)
		if done[i]:
			tips[i] = sockets[i]
	_draw_all()
	Toon.by_lamp(self)


func count() -> int:
	return done.count(true)


func all_done() -> bool:
	return not done.is_empty() and count() == done.size()


## Whether this hand has an end. `h` is free and squeezes.
func tick(dt: float, hands: Array[Hand], flat: bool) -> void:
	_sore = maxf(0.0, _sore - dt)
	for h in hands:
		var i: int = _held[h.index]
		var at := to_local(h.global_position)
		if not h.gripping or h.item != null:
			_held[h.index] = -1
			if i >= 0 and not done[i]:
				_let_go(i)
			continue
		if i < 0:
			if _sore > 0.0:
				continue
			for n in tips.size():
				if not done[n] and n not in _held and tips[n].distance_to(at) < (0.6 if flat else REACH):
					_held[h.index] = n
					h.buzz(0.4, 0.05)
					break
			continue
		tips[i] = at
		for n in sockets.size():
			if sockets[n].distance_to(at) > (0.35 if flat else TOUCH) or done[n]:
				continue
			if n == i:
				done[i] = true
				tips[i] = sockets[i]
				_held[h.index] = -1
				h.buzz(0.8, 0.12)
				joined.emit(i)
				break
			elif not flat:
				_sore = 0.8
				_held[h.index] = -1
				_let_go(i)
				bitten.emit(h)
				break
	for i in tips.size():
		if not done[i] and i not in _held:
			tips[i] = tips[i].lerp(_rest[i], minf(1.0, dt * 6.0))
	_draw_all()


func holds(h: Hand) -> bool:
	return _held[h.index] >= 0


func _let_go(_i: int) -> void:
	pass


func _draw_all() -> void:
	for i in tips.size():
		if _drawn[i].distance_to(tips[i]) < 0.004:
			continue
		_drawn[i] = tips[i]
		_balls[i].position = tips[i]
		var points := PackedVector3Array()
		var long := roots[i].distance_to(tips[i])
		var most := roots[i].distance_to(_rest[i]) + 0.25
		for s in 9:
			var t := s / 8.0
			points.append(roots[i].lerp(tips[i], t) - Vector3(0, sin(t * PI) * maxf(0.03, (most - long) * 0.4), 0))
		_cords[i].mesh = Carry.tube(points, 0.013)
