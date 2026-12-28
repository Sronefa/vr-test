class_name Sweep
extends Trick
## Something in one room keeps making noise, so she goes over all of it on her knees: under
## every piece of furniture, one after the other, and behind and on top of what stands there.
## Wits.heard() decides when it is enough. Whatever is built with Kitchen._cover() or stands
## in Kitchen.NOOKS is part of it.

const STRIDE := 20.0  # units she sees of a long gap from one place
const LOOK := 3.4  # seconds on her knees
const GLANCE := 2.0  # for what she sees standing up
const SAME := 7.0  # places closer together are one

var at := Vector3.INF  # where the last noise came from
var left: Array[Vector3] = []
var seen := 0
var _room := 0
var _spot := Vector3.INF  # what she is looking at, or on her way to
var _down := -1.0  # seconds since she got there, or -1
var _quiet := 0.0  # since she last said something


func _init() -> void:
	id = "sweep"


func begin(her: Friend) -> void:
	_room = Kitchen._between_walls(at)
	left = places(her.kitchen, _room)
	seen = 0
	_spot = Vector3.INF
	_quiet = 0.0
	her.wits.calm_about(_room)
	her.cut_in(Talk.pick("same room again" if her.knows else "same room, bug"), 3.5)
	her.suspicion.calm()
	_next(her, at)


## Everything she can look under or behind in a room, in metres.
static func places(kitchen: Kitchen, room: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for c in kitchen.covers:
		var r: Rect2 = c.rect
		var middle := r.get_center()
		var long := maxf(r.size.x, r.size.y)
		var along := Vector2.RIGHT if r.size.x > r.size.y else Vector2.DOWN
		var parts := maxi(1, ceili(long / (STRIDE * Kitchen.K)))
		for i in parts:
			var p := middle + along * long * ((i + 0.5) / parts - 0.5)
			_add(out, Vector3(p.x, 0.5, p.y), room)
	for n: Vector3 in Kitchen.NOOKS:
		_add(out, n * Kitchen.K, room)
	return out


static func _add(out: Array[Vector3], p: Vector3, room: int) -> void:
	if Kitchen._between_walls(p) == room and not Kitchen.in_hole(p) \
			and out.all(func(o: Vector3) -> bool: return o.distance_to(p) > SAME * Kitchen.K):
		out.append(p)


## Always the nearest one, so that she works her way round the room.
func _next(her: Friend, from: Vector3) -> void:
	_down = -1.0
	her._crouch_goal = 0.0
	var best := -1
	for i in left.size():
		if best < 0 or left[i].distance_to(from) < left[best].distance_to(from):
			best = i
	if best < 0:
		_spot = Vector3.INF
		return
	_go(her, left.pop_at(best))


func _go(her: Friend, to: Vector3) -> void:
	_spot = to
	_down = -1.0
	her._crouch_goal = 0.0
	her._path = her.kitchen.path(her.body.ground, her.kitchen.lookout(to))


## Another noise while she is at it: there first.
func heard(her: Friend, p: Vector3) -> void:
	if Kitchen._between_walls(p) != _room or _spot.distance_to(p) < STRIDE * 0.5 * Kitchen.K:
		return
	if _spot != Vector3.INF and _down < LOOK * 0.5:
		left.append(_spot)
	_go(her, p)
	her.wits.note(p, 0.3)


func tick(her: Friend, dt: float) -> bool:
	if _spot == Vector3.INF:
		her.say(Talk.pick("room searched"), 3.5)
		her.suspicion.calm()
		return true
	_quiet += dt
	if her.sees_player > 0.05:
		her.suspicion.last_known = her.player.global_position
		her.suspicion.value = maxf(her.suspicion.value, Suspicion.SEARCH_AT + 15.0)
		return true  # and she goes on from there by herself
	var low := _spot.y < 6.0 * Kitchen.K
	if _down < 0.0:
		her.body.look_at_point = her.body.ground + (her._forward() * 24.0 + Vector3(0, 8, 0)) * Kitchen.K
		her._walk(dt, 8.0 * Kitchen.K)
		if not her._path.is_empty():
			return false
		her._face(_spot, dt)
		if not her._facing(_spot) or her._swing_foot >= 0:
			return false
		_down = 0.0
		her._crouch_goal = 1.0 if low else 0.0
		if _quiet > 14.0 and her.rng.randf() < 0.5:
			_quiet = 0.0
			her.say(Talk.pick("just checking" if her.knows else "checks a spot, unknowing"))
		return false
	_down += dt
	her._walk(dt, 0.0)
	var side := her._forward().cross(Vector3.UP) * sin(_down * 1.7) * (7.0 if low else 3.0) * Kitchen.K
	her.body.look_at_point = _spot + side
	# The first second and a half is the way down.
	if _down > (LOOK + 1.5 if low else GLANCE):
		seen += 1
		her.wits.checked(_spot)
		_next(her, _spot)
	return false


func stop(_her: Friend) -> void:
	at = Vector3.INF
	left.clear()


## Smaller noises don't turn her round; heard() has a look at those.
func deaf() -> bool:
	return true
