class_name Doodle
extends Pose
## On your stomach with your feet in the air, a scrap of paper under your nose and some
## crumbs of crayon next to it. What you draw stays behind, and she can find it.

const COLORS := [Color("3b3347"), Color("e0405a"), Color("3f7fe0"), Color("f0a92e")]
const REACH := 0.17
const CRAYON := 0.1  # metres
const ABOVE := 0.014  # so close to the paper it draws, and anywhere below
const FROM := 0.4  # from under your eyes to the middle of the sheet
const KEEP := 0.25  # metres of line worth leaving behind
const JOY := 1.6  # points of mind for a metre of line
const ROOM_AHEAD := Vector3(0.6, 0.25, 0.5)

var sheet: Drawing
var crayons: Array[Node3D] = []
var holds: Array[int] = [-1, -1]  # which crayon is in each hand
var _last: Array[Vector3] = [Vector3.INF, Vector3.INF]  # where each touched the paper
var _beat := 0.0
var _kick := 1.0


func _init() -> void:
	trunk = Trunk.LIE
	seat = 0.1
	eyes = Vector2(0.3, 0.72)
	tip = "Squeeze a crayon and draw on the paper\nYour drawing stays here when you get up"


func begin() -> String:
	var f := p.facing()
	if not r.room(f * 0.4, ROOM_AHEAD) or not r.room(f * -0.55, Vector3(0.45, 0.25, 1.0)):
		return "There is no room to lie down here"
	if hit(f * 0.55 + Vector3(0, 0.3, 0), f * 0.55 - Vector3(0, 0.1, 0)).is_empty():
		return "Your paper would fall off here"
	sheet = Drawing.new()
	show(sheet)
	for c: Color in COLORS:
		var crayon := Node3D.new()
		var stub := Toon.cylinder(0.011, CRAYON * 0.8, Toon.mat(c, 0.0015))
		stub.position.y = CRAYON * 0.6
		var point := Toon.cylinder(0.002, CRAYON * 0.2, Toon.mat(c, 0.0015), 0.011)
		point.position.y = CRAYON * 0.1
		crayon.add_child(stub)
		crayon.add_child(point)
		show(crayon)
		crayons.append(crayon)
	_lay_out()
	return ""


func end() -> void:
	for c in crayons:
		c.queue_free()
	if sheet.ink >= KEEP and p.ground_layer == Layers.WORLD:
		sheet.finish()
		p.drew.emit(sheet)
	if sheet.get_parent() == p:
		sheet.queue_free()


func eye() -> float:
	return 0.5 * r.size()


func shows() -> float:
	return 0.5


func shaken(force: float) -> void:
	if force > 0.25:
		_kick = 0.0  # your feet stop in the air


func _lay_out() -> void:
	var turned := Basis.looking_at(r.way)
	# Lying down, your middle sinks a little below the floor, so the floor itself is asked.
	var under := hit(r.way * FROM + Vector3(0, 0.3, 0), r.way * FROM - Vector3(0, 0.1, 0))
	var y: float = under.position.y if not under.is_empty() else p.global_position.y
	sheet.global_transform = Transform3D(turned, Vector3(0, y + 0.008, 0) + (p.global_position + r.way * FROM) * Vector3(1, 0, 1))
	for i in crayons.size():
		if i in holds:
			continue
		var side := 1.0 if i % 2 == 0 else -1.0
		var spot := Vector3(side * (Drawing.SIZE.x / 2.0 + 0.05 + 0.035 * (i / 2)), 0.012, 0.03 - 0.03 * (i / 2))
		crayons[i].global_transform = Transform3D(turned * Basis(Vector3.UP, side * 0.25) * Basis(Vector3.RIGHT, -PI / 2.0), sheet.global_transform * spot)


func take(h: Hand) -> bool:
	if h.item != null:
		return false
	var near := REACH
	for i in crayons.size():
		if i in holds:
			continue
		var gap := h.global_position.distance_to(crayons[i].global_position + crayons[i].global_basis.y * CRAYON / 2.0)
		if gap < near:
			near = gap
			holds[h.index] = i
	if holds[h.index] < 0:
		return false
	h.around = 0.8
	h.buzz(0.3, 0.04)
	return true


func let_go(h: Hand) -> void:
	holds[h.index] = -1
	_last[h.index] = Vector3.INF
	h.around = 0.0


## Held like a pen in a fist: the point comes out below your little finger, a bit ahead.
func pen(h: Hand) -> Transform3D:
	var f := h.fingers()
	var down := (-f.y + f.x * 0.45).normalized()
	var point := h.global_position + f.x * 0.045 + down * 0.085
	return Transform3D(Basis(Quaternion(Vector3.UP, -down)), point)


func tick(dt: float, by_key: bool) -> void:
	_time += dt
	_beat -= dt
	_kick = move_toward(_kick, 1.0, dt * 0.4)
	_lay_out()
	var into := sheet.global_transform.affine_inverse()
	for h in p.hands:
		var which := holds[h.index]
		if which < 0:
			continue
		var held := pen(h)
		var here := into * held.origin
		if here.y < ABOVE and here.y > -0.14 and Drawing.on_paper(here):
			# A real hand can't feel the floor. The crayon stops at it.
			held.origin += sheet.global_basis.y * maxf(0.0, -here.y)
			_draw(h.index, Vector3(here.x, 0, here.z), COLORS[which], h)
		else:
			_last[h.index] = Vector3.INF
		crayons[which].global_transform = held
	if by_key:
		# Without a headset: a flower, round and round.
		var a := _time * 2.0
		var petal := (0.06 + 0.05 * sin(a * 2.5)) * 1.1
		_draw(0, Vector3(cos(a) * petal, 0, sin(a) * petal), COLORS[int(_time / 6.0) % 4], p.hands[0])
	elif p.flat:
		_last[0] = Vector3.INF


func _draw(i: int, here: Vector3, color: Color, h: Hand) -> void:
	var from := here if _last[i] == Vector3.INF else _last[i]
	var gap := from.distance_to(here)
	if _last[i] != Vector3.INF and gap < 0.0015:
		return
	sheet.line(from, here, color)
	_last[i] = here
	r.unwind(gap * JOY)
	if _beat <= 0.0 and gap > 0.0:
		_beat = 0.12
		h.buzz(0.08, 0.04)
		p.sfx.play("wipe", sheet.global_position, -30.0, 2.0)


## Knees on the floor, shins up, swinging past each other.
func leg(own: OwnBody, k: int) -> Array:
	var s := r.size()
	var hip := own._hip(k)
	var knee: Vector3 = hip - r.way * own.rig.leg[0] * 0.96 + r.side(k) * 0.03 * s
	knee.y = p.global_position.y + 0.07 * s
	var angle := 0.25 + (0.42 * sin(_time * 1.9 + k * PI)) * _kick
	var shin: Vector3 = (Vector3.UP * cos(angle) + r.way * sin(angle)).normalized()
	var toes := (shin - r.way * 0.55).normalized()
	return [knee + shin * own.rig.leg[1] * 0.98, Basis.looking_at(toes, -shin - r.way), -r.way + Vector3.DOWN * 0.6]
