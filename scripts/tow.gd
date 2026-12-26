class_name Tow
extends Node3D
## A thread tied to something heavy. Its other end is the reel in your hand, or on your belt.
## Walk, and the thing comes along. Over an edge the trigger lets it down, a little at a time.
## Let go, and it falls.

const SHORT := 1.3  # metres of thread between you and it at least
const SPEED := {"den_tv": 1.9, "den_computer": 2.1, "den_console": 3.0, "den_printer": 0.6, "battery": 2.2, "lid": 2.4}
const SLEDDED := 1.9
const TIES := 0.32  # metres from it, to tie or untie
const SLIPS := 5.0  # metres it may lag behind until it pulls the reel out of your hand
static var PAYS: float:  # metres a second, with the trigger all the way
	get: return clampf(1.15 * Kitchen.K, 2.2, 4.2)

var to: Item
var reel: Item
var long := SHORT
var _h: Heists
var _g: Node3D
var _p: Player
var _line: MeshInstance3D
var _down := false
var _near := false
var _last := []


func setup(h: Heists, g: Node3D) -> void:
	_h = h
	_g = g
	_p = g.player
	top_level = true
	_line = Toon.mesh(null, Toon.mat(Color("e0405a"), 0.004))
	add_child(_line)


func clear() -> void:
	to = null
	reel = null
	long = SHORT
	if _line != null:
		_line.visible = false


func held() -> bool:
	return is_instance_valid(reel) and reel.holder != null


## Whether the thread carries the weight of `i`.
func hangs(i: Item) -> bool:
	return to == i and held() and end().distance_to(i.global_position) > long - 0.5


## The end that you hold.
func end() -> Vector3:
	return reel.holder.global_position if held() else reel.global_position


func _tied() -> bool:
	return is_instance_valid(to) and is_instance_valid(reel) and not to.is_queued_for_deletion() and not reel.is_queued_for_deletion()


func tick(dt: float) -> void:
	if to != null and not _tied():
		clear()
	_tie()
	if not _tied():
		return
	if to.holder != null:
		long = maxf(SHORT, end().distance_to(to.global_position))
		_draw_line()
		return
	if held():
		_pull(dt)
	else:
		_trail()
	_draw_line()


func _pressed(h: Hand) -> bool:
	return h.trigger() > 0.6 or _p.flat and Input.is_key_pressed(KEY_T)


func _tie() -> void:
	var by: Hand = null
	for h in _p.hands:
		if h.item != null and h.item.kind == "thread" and (reel == null or h.item == reel):
			by = h
	var down := by != null and _pressed(by)
	var now := down and not _down
	_down = down
	if by == null:
		return
	var at := by.global_position
	if to != null:
		if now and to.gap_to(at) < TIES:
			_g.sfx.play("cloth", at, -8.0, 1.6)
			_g.hint("Untied.", 1.5)
			clear()
		return
	var best: Item = null
	for i: Item in get_tree().get_nodes_in_group("items"):
		if SPEED.has(i.kind) and i.visible and not i.is_queued_for_deletion() and i.gap_to(at) < TIES and (best == null or i.gap_to(at) < best.gap_to(at)):
			best = i
	if best == null or best.kind == "den_computer" and not _h.loose.den_computer:
		_near = false
		return
	if not _near:
		_near = true
		by.buzz(0.3, 0.04)
		_g.hint("Trigger: tie the thread to it.", 2.0)
	if not now:
		return
	to = best
	reel = by.item
	long = maxf(SHORT, at.distance_to(to.global_position))
	by.buzz(0.7, 0.1)
	_g.sfx.play("cloth", at, -6.0, 1.3)
	_g.hint("Tied. Walk, and it comes along. The reel fits on your belt.\nOver an edge, squeeze the trigger to let it down.", 6.0)
	if to.freeze and (not Heists.ORIGINS.has(to.kind) or _h.loose[to.kind] or to.kind == "den_tv"):
		_h.loose[to.kind] = true
		_free()


func _free() -> void:
	to.freeze = false
	to.touched = true
	to.sleeping = false


func _pull(dt: float) -> void:
	if to.kind == "den_printer" and not _h.loose.den_printer:
		return  # the boot has it, see Heists
	var hand := reel.holder as Hand
	var paying := hand.trigger() if hand != null and not _p.flat else float(_p.flat and Input.is_key_pressed(KEY_T))
	var gap := end() - to.global_position
	var far := gap.length()
	var below := gap.y > 1.4 and gap.y > Vector2(gap.x, gap.z).length() * 0.8
	if paying > 0.15 and to.gap_to(end()) > TIES:
		long += PAYS * paying * dt
		if hand != null and Engine.get_physics_frames() % 12 == 0:
			hand.buzz(0.25, 0.03)
	elif far < long:
		long = maxf(SHORT, far)  # you take up the slack
	if far <= long:
		if below and far > long - 0.5:  # it runs through your fingers, it doesn't fall
			to.linear_velocity.y = maxf(to.linear_velocity.y, -PAYS * paying - 0.4)
		return
	if to.freeze:
		if far < long + 0.4:
			return
		_free()
	to.sleeping = false
	var way := gap / far
	var most: float = SLEDDED if _h.sledded(to) else SPEED[to.kind]
	var v := to.linear_velocity
	var along := v.dot(way)
	var wanted := (far - long) * 7.0
	if below:
		# All of its weight is on the thread now.
		v -= way * minf(along, 0.0)
		v += way * maxf(0.0, minf(wanted, 1.2) - maxf(along, 0.0))
		v.x *= 1.0 - 1.5 * dt
		v.z *= 1.0 - 1.5 * dt
	else:
		var flat := Vector3(way.x, 0, way.z).normalized() * minf(wanted, most)
		v = Vector3(flat.x, minf(v.y, 1.0), flat.z)
	to.linear_velocity = v
	if far > long + SLIPS and not below:
		_g.hint("The thread slips out of your fingers.\nIt can't keep up with you.", 3.0)
		reel.release(Vector3.ZERO)


## Nobody holds the reel. It stays with the thing, wherever that ends up.
func _trail() -> void:
	var gap := to.global_position - reel.global_position
	if gap.length() > maxf(long, 2.2):
		reel.sleeping = false
		reel.linear_velocity = gap.normalized() * minf(12.0, (gap.length() - long) * 6.0)


func _draw_line() -> void:
	_line.visible = true
	var a := end()
	var b := to.global_position + (a - to.global_position).normalized() * 0.2
	b.y = maxf(b.y, to.global_position.y - to._size.y * 0.2)
	var key := [(a * 60.0).round(), (b * 60.0).round()]
	if key == _last:
		return
	_last = key
	var slack := maxf(0.0, long - a.distance_to(b))
	var points := PackedVector3Array()
	for i in 9:
		var t := i / 8.0
		points.append(a.lerp(b, t) - Vector3(0, sin(t * PI) * minf(slack * 0.5, 0.5), 0))
	# Twice around whatever it is.
	for i in 13:
		var turn := TAU * i / 6.0
		points.append(to.to_global(Vector3(cos(turn) * to._size.x * 0.52, 0.02 * i - 0.12, sin(turn) * to._size.z * 0.55)))
	_line.mesh = Carry.tube(points, 0.013)
