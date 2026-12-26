class_name Tremor
extends RefCounted
## What your hands feel of her steps. They come through whatever you stand on, so you know
## how near she is, and on which side, before you see her. Small steps are two pulses, the
## heel and then the toes; a stomp rolls on for a while.

const REACH := 60.0  # layout units, at her usual walk
const REACH_STOMP := 95.0
const REACH_CREEP := 16.0  # on her toes she has to be close before you feel anything
const FAINT := 0.13  # below this a controller hardly moves
const STEP := 0.8  # the most that an ordinary step does
const CREEP := 0.3
const SIDE := 0.5  # how much weaker it is in the hand that is turned away from her
const BESIDE := 6.0  # layout units; closer than that she is on both sides
## How much of it reaches you, by what you hang on to or lie on.
const LYING := 1.25
const HANGING := 0.5
const RAISED := 0.6  # on a table, or in a house that stands on one
const IN_HAND := 0.4

var _due: Array[Array] = []  # [seconds from now, left, right, how long]


## Call this as her foot lands.
func step(p: Player, pos: Vector3, weight: float) -> void:
	var near := closeness(p, pos, weight)
	if near <= 0.0:
		return
	var s := strength(near, weight) * passes(p)
	var each := sides(p, pos)
	if weight >= 1.0:
		_add(0.0, s, each, lerpf(0.12, 0.26, near))
		_add(0.3, s * 0.5, each, 0.14)
		_add(0.5, s * 0.25, each, 0.12)
		return
	_add(0.0, s, each, lerpf(0.05, 0.12, near))
	if weight >= 0.5 and near > 0.3:
		_add(0.17, s * 0.55, each, 0.06)


func tick(p: Player, dt: float) -> void:
	for d in _due:
		d[0] -= dt
		if d[0] <= 0.0:
			for i in 2:
				p.hands[i].buzz(d[1 + i], d[3])
	_due = _due.filter(func(d: Array) -> bool: return d[0] > 0.0)


func stop() -> void:
	_due.clear()


## 1 is right on top of you, 0 is too far to feel.
static func closeness(p: Player, pos: Vector3, weight: float) -> float:
	var off := (pos - p.global_position) / Kitchen.K
	var reach := REACH_STOMP if weight >= 1.0 else (REACH if weight >= 0.5 else REACH_CREEP)
	return clampf(1.0 - Vector2(off.x, off.z).length() / reach, 0.0, 1.0)


## Grows faster the closer she gets.
static func strength(near: float, weight: float) -> float:
	var most := 1.0 if weight >= 1.0 else (STEP if weight >= 0.5 else CREEP)
	return lerpf(FAINT, most, pow(near, 2.2)) if near > 0.0 else 0.0


static func passes(p: Player) -> float:
	return _body(p) * (1.0 - p.rest.away())


static func _body(p: Player) -> float:
	if p.held:
		return IN_HAND
	if p.hands.any(func(h: Hand) -> bool: return h.climbing != null):
		return HANGING
	if p.is_pinned or p.prone:
		return LYING
	if not p.is_on_floor() and p.active and not p.rest.on:
		return 0.0
	return RAISED if p.global_position.y > 3.0 * Kitchen.K else 1.0


## How much of it the left and the right hand get.
static func sides(p: Player, pos: Vector3) -> Vector2:
	var to := (pos - p.head()) * Vector3(1, 0, 1)
	var right := p.facing().cross(Vector3.UP).normalized()
	var turned := to.normalized().dot(right) * clampf(to.length() / (BESIDE * Kitchen.K), 0.0, 1.0)
	return Vector2(1.0 - SIDE * maxf(turned, 0.0), 1.0 - SIDE * maxf(-turned, 0.0))


func _add(after: float, s: float, each: Vector2, seconds: float) -> void:
	if s > 0.0:
		_due.append([after, minf(s, 1.0) * each.x, minf(s, 1.0) * each.y, seconds])
