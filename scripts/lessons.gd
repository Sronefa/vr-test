class_name Lessons
extends RefCounted
## What she has learned from her own tricks, and from yours. What nearly worked comes back
## better, what failed is dropped for some days, and what you have fooled her with once won't
## fool her again. `friend.lessons`, new in every run.

const AFTER := 25.0  # seconds after a trick in which what happens still counts for it
const FAILS := 2  # times in a row until she drops it
const DROPPED := 3  # days
const SAME := 9.0  # layout units: the same way out
const ONE_SIDE := 3  # dodges to the same side until she counts on it

var tried := {}  # id: {near, bad, back}, where back is the day she tries it again
var ways_out: Array = []  # {pos, way}: where you slipped out and in which direction, in layout units
var dodges := {-1: 0, 1: 0}  # to her left and to her right, in a row
var decoys := 0  # noises that turned out to be something you had thrown
var _now := ""
var _left := 0.0
var _seen := false


func begin(id: String) -> void:
	_judge("")
	_now = id
	_seen = false
	_left = AFTER


## Each moment. `day` is the day of the run.
func tick(her: Friend, dt: float) -> void:
	if _now == "":
		return
	if her.sees_player > 0.05:
		_seen = true
	if her.trick != null and her.trick.id == _now or her.suspicion.level == Suspicion.Level.HUNTING:
		_left = AFTER
		return
	_left -= dt
	if _left <= 0.0:
		_judge("near" if _seen else "bad", her.past.day)


func worked(day: int) -> void:
	_judge("near", day)


func _judge(how: String, day := 1) -> void:
	if _now == "" or how == "":
		_now = ""
		return
	var t: Dictionary = tried.get_or_add(_now, {near = 0, bad = 0, back = 0})
	if how == "near":
		t.near += 1
		t.bad = 0
	else:
		t.bad += 1
		if t.bad >= FAILS:
			t.back = day + DROPPED
			t.bad = 0
			t.near = 0
	_now = ""


## Times as much as usual that she feels like it.
func weight(id: String, day: int) -> float:
	if not tried.has(id):
		return 1.0
	return 0.0 if day < int(tried[id].back) else 1.0 + 0.8 * mini(tried[id].near, 3)


func better(id: String) -> bool:
	return tried.has(id) and int(tried[id].near) > 0


## You got away from `pos` in the direction `way`, before her eyes.
func slipped(pos: Vector3, way: Vector3) -> void:
	if way.length() < 0.1:
		return
	var at := pos / Kitchen.K
	for w: Dictionary in ways_out:
		if (w.pos as Vector3).distance_to(at) < SAME:
			w.way = way.normalized()
			return
	ways_out.append({pos = at, way = way.normalized()})
	if ways_out.size() > 12:
		ways_out.pop_front()


## Which way you went from here the last time, or ZERO.
func way_from(pos: Vector3) -> Vector3:
	for w: Dictionary in ways_out:
		if (w.pos as Vector3).distance_to(pos / Kitchen.K) < SAME:
			return w.way
	return Vector3.ZERO


## You jumped out from under her foot, to her left (-1) or her right (1).
func dodged(side: int) -> void:
	dodges[side] += 1
	dodges[-side] = 0


## The side you always jump to, or 0.
func side() -> int:
	for s: int in dodges:
		if dodges[s] >= ONE_SIDE:
			return s
	return 0


func to_dict() -> Dictionary:
	return {tried = tried.duplicate(true), ways_out = ways_out.duplicate(true), dodges = dodges.duplicate(), decoys = decoys}


func from_dict(d: Dictionary) -> void:
	for what: String in d:
		set(what, d[what])
