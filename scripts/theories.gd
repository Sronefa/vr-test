class_name Theories
extends RefCounted
## Her guesses about where you live, each with how sure she is. They grow out of what she sees,
## hears and finds, so they can be wrong, and you can feed her a wrong one. Before she trusts a
## guess she tests it, with flour for example. `friend.theories`, new in every run.

const SAME := 9.0  # layout units within which it is the same place to her
const MOST := 6
const FADE := 0.85  # what a night leaves of one she hasn't tested
const WORTH := 0.3  # from here on she would test it
const PROVEN := 0.95
const CLUES := {"lost": 0.22, "food": 0.13, "blood": 0.12, "moved": 0.06, "hair": 0.05, "bait": 0.1, "noise": 0.04, "followed": 0.6, "told": 0.35}

var all: Array[Dictionary] = []  # {pos, sure, why, tested}, with pos in layout units


## Something points to a place near `pos`. She thinks of the nearest one you could live in.
func clue(kitchen: Kitchen, kind: String, pos: Vector3) -> void:
	add(lair(kitchen, pos), CLUES.get(kind, 0.05), kind)


func add(at: Vector3, much: float, why: String) -> void:
	if at == Vector3.INF:
		return
	var t := near(at)
	if t.is_empty():
		t = {pos = at / Kitchen.K, sure = 0.0, why = why, tested = false}
		all.append(t)
	# The surer she is, the less another crumb adds to it.
	t.sure = minf(PROVEN - 0.05, t.sure + much * (1.0 - t.sure)) if t.sure < PROVEN else t.sure
	t.why = why
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.sure > b.sure)
	if all.size() > MOST:
		all.pop_back()


func near(at: Vector3) -> Dictionary:
	for t in all:
		if Kitchen.in_hole(at) == Kitchen.in_hole(t.pos * Kitchen.K) and (t.pos as Vector3).distance_to(at / Kitchen.K) < SAME:
			return t
	return {}


## The place to live in that is closest: under something, or the hole in the wall, if she has
## seen you near it.
static func lair(kitchen: Kitchen, pos: Vector3) -> Vector3:
	if Wits._hole_near(pos):
		return Kitchen.HOME
	var best := Vector3.INF
	var least := 16.0 * Kitchen.K
	for c in kitchen.covers:
		var r: Rect2 = c.rect
		var at := Vector2(pos.x, pos.z)
		var d := at.distance_to(at.clamp(r.position, r.end))
		var middle := Vector3(r.get_center().x, 0.5, r.get_center().y)
		if d < least and Kitchen._between_walls(middle) == Kitchen._between_walls(pos):
			least = d
			best = middle
	return best


## The one she believes in most, or {}.
func top() -> Dictionary:
	return {} if all.is_empty() or all[0].sure < WORTH else all[0]


## The best one she hasn't looked into yet, or {}.
func untested() -> Dictionary:
	for t in all:
		if not t.tested and t.sure >= WORTH:
			return t
	return {}


## There were prints of yours, or there were none.
func tested(at: Vector3, right: bool) -> void:
	var t := near(at)
	if t.is_empty():
		return
	t.tested = true
	t.sure = 1.0 if right else t.sure * 0.25
	t.why = "flour"
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.sure > b.sure)


func proven() -> bool:
	return not all.is_empty() and all[0].sure >= PROVEN


func sleep() -> void:
	for t in all:
		if t.sure < PROVEN:
			t.sure *= FADE
	all = all.filter(func(t: Dictionary) -> bool: return t.sure > 0.05)


static func name_of(at: Vector3) -> String:
	if Kitchen.in_hole(at):
		return "the hole in the wall"
	var room: String = Tricks.ROOMS.get(Kitchen._between_walls(at), "somewhere")
	return "%s (%d, %d)" % [room.trim_prefix("the ").trim_prefix("my "), roundi(at.x / Kitchen.K), roundi(at.z / Kitchen.K)]


func words() -> String:
	return "none yet" if all.is_empty() else "%s %d %%" % [name_of(all[0].pos * Kitchen.K), roundi(all[0].sure * 100.0)]


func to_dict() -> Dictionary:
	return {all = all.duplicate(true)}


func from_dict(d: Dictionary) -> void:
	all.assign(d.get("all", []))
