class_name Wits
extends RefCounted
## What she has learned about you in this run: where you turn up and at what time, where you
## go when she loses you, what you leave behind and what you like to eat. She only ever
## learns from what she could see, hear or find.
##
## Nothing in here knows the rooms, hiding places or things by name. Anything built with
## Kitchen._cover() is searched, like the places in Kitchen.NOOKS, every place in Kitchen.SPOTS is visited, and every item you
## move can give you away, so whatever is added later is part of it by itself.

const SAME := 7.0  # layout units within which it is the same place to her
const MOST := 24  # places she remembers
const FULL := 6.0
const FADE := 0.85  # what a night leaves of it
const TRACES := 14
const PARTS := 4  # of the day, for her idea of when you are where
const RECENT := 240.0  # seconds before she looks at the same place again
const FAR := 14.0  # units over which a hiding place gets less likely
const ENOUGH := 2  # noises from one room before she turns it inside out
const LONG_AGO := 300.0  # seconds after which she no longer counts one
const APART := 5.0  # seconds of silence between two noises, or it is still the same one
const SIGHT := 24.0  # units from which she notices a trace
const LINES := {  # before and after she knows it is you
	"food": [["Crumbs? We don't have mice, do we?", "Something's been nibbling here."], ["You've been eating here~", "Crumbs. Messy little thing."]],
	"blood": [["Ew. What is that red stuff?"], ["Is that... yours? Poor thing~", "You're leaking. I can follow that, you know."]],
	"hair": [["Is that my hair? How did it get up there?"], ["You've been climbing. On MY hair."]],
	"figure": [["Hey. There's a piece missing. That one was EXPENSIVE."], ["My figure! You BROKE it! Do you know what that cost?", "First my food, now my figures? Oh, you'll pay for that~"]],
	"moved": [["Huh. I didn't leave that there."], ["You moved this. I notice things~", "That was somewhere else this morning."]],
	"bait": [["The food is gone. So there IS something."], ["You took it! I knew you would~"]],
}

## Each {pos, sure, hours, looked}, with pos in layout units and looked in seconds ago.
var habits: Array[Dictionary] = []
var tastes := {}  # kind of food: how often she found crumbs of it
var used := {}  # id of a trick: how often she did it
var last := ""
var hour := 0.0  # share of the day, set by Game
var baits: Array[Item] = []
var heading := Vector3.ZERO  # which way you ran when she last saw you
var _traces: Array[Dictionary] = []  # what you left and she hasn't seen: kind, pos, food
var _searched: Array[Vector3] = []  # since she lost you, in units
var _from := Vector3.ZERO  # where that was
var _lost := INF  # seconds ago
var _rooms := {}  # seconds since she was in each
var _noises := {}  # room: how many seconds ago she heard something there, for each time
var _next_look := 0.0
var _looked_under := {}  # covers she has been to, by their place


## In metres, like all places that come in or go out.
func note(pos: Vector3, amount: float) -> void:
	var at := pos / Kitchen.K
	var h := _habit(pos)
	if h.is_empty():
		h = {pos = at, sure = 0.0, hours = [0.0, 0.0, 0.0, 0.0], looked = INF}
		habits.append(h)
	# The middle of it moves to where you are most.
	h.pos = (h.pos as Vector3).lerp(at, clampf(amount / (h.sure + amount), 0.0, 0.5))
	h.sure = minf(FULL, h.sure + amount)
	h.hours[_part()] = minf(FULL, h.hours[_part()] + amount)
	if habits.size() > MOST:
		habits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.sure > b.sure)
		habits.pop_back()


## 0 is no idea, about 1 is caught you there once, FULL is always there.
func how_sure(pos: Vector3) -> float:
	var h := _habit(pos)
	return 0.0 if h.is_empty() else h.sure


## All of it, for how cunning she can be.
func total() -> float:
	var sum := 0.0
	for h in habits:
		sum += h.sure
	return sum


## She has been there now. Finding nothing makes her less sure.
func checked(pos: Vector3, found := false) -> void:
	var h := _habit(pos)
	if not h.is_empty():
		h.looked = 0.0
		if not found:
			h.sure *= 0.75


## A place she would look for you at this time of day, or INF if she has none.
func haunt(rng: RandomNumberGenerator, least := 0.5) -> Vector3:
	var weights: Array[float] = []
	for h in habits:
		var now: float = h.hours[_part()] / maxf(h.sure, 0.1)
		weights.append(0.0 if h.sure < least else h.sure * (0.4 + minf(now, 1.0)) * (0.1 if h.looked < RECENT else 1.0))
	var i := draw(weights, rng)
	return habits[i].pos * Kitchen.K if i >= 0 else Vector3.INF


## Something to give you away, until she comes across it.
func trace(kind: String, pos: Vector3, food := "") -> void:
	for t in _traces:
		if t.kind == kind and (t.pos * Kitchen.K).distance_to(pos) < SAME * Kitchen.K:
			return
	_traces.append({kind = kind, pos = pos / Kitchen.K, food = food})
	if _traces.size() > TRACES:
		_traces.pop_front()


func favourite(rng: RandomNumberGenerator) -> String:
	var kinds := tastes.keys().filter(func(k: String) -> bool:
		return Item.KINDS.has(k) and Needs.GIVES.has(k) and not Mind.VILE.has(k) and k != "tiny")
	if kinds.is_empty():
		return "cheese"
	var weights: Array[float] = []
	for k: String in kinds:
		weights.append(float(tastes[k]))
	return kinds[draw(weights, rng)]


## A noise that made her prick up her ears.
func heard(pos: Vector3) -> void:
	if Kitchen.in_hole(pos):
		return  # behind the wall, which is no room of hers
	var there: Array = _noises.get_or_add(Kitchen._between_walls(pos), [])
	if there.is_empty() or there[-1] > APART:
		there.append(0.0)
	else:
		there[-1] = 0.0


## The same room, again and again.
func fed_up(pos: Vector3) -> bool:
	return not Kitchen.in_hole(pos) and (_noises.get(Kitchen._between_walls(pos), []) as Array).size() >= ENOUGH


func calm_about(room: int) -> void:
	_noises.erase(room)


func sleep() -> void:
	_noises.clear()
	for h in habits:
		h.sure *= FADE
		for i in PARTS:
			h.hours[i] *= FADE
		h.looked = INF
	habits = habits.filter(func(h: Dictionary) -> bool: return h.sure > 0.15)
	baits.clear()
	give_up()


func give_up() -> void:
	_searched.clear()
	_lost = INF


# --- While she is about -----------------------------------------------------

func tick(her: Friend, dt: float) -> void:
	_lost += dt
	for h in habits:
		h.looked += dt
	for room: int in _rooms:
		_rooms[room] += dt
	_rooms[Kitchen._between_walls(her.body.ground)] = 0.0
	for room: int in _noises:
		_noises[room] = _noises[room].map(func(t: float) -> float: return t + dt).filter(func(t: float) -> bool: return t < LONG_AGO)
	if not her.hostile:
		return
	var p := her.player.global_position
	if her.sees_player > 0.0:
		if _lost < 120.0 and p.distance_to(_from) > 4.0 * Kitchen.K:
			note(p, 1.5)  # so this is where you go
			give_up()
		note(p, dt * 0.4)
		var way := her.player.velocity * Vector3(1, 0, 1)
		if way.length() > 0.3:
			heading = way.normalized()
	_next_look -= dt
	if _next_look <= 0.0:
		_next_look = 0.5
		_look_about(her)


## She lost sight of you.
func lost(her: Friend) -> void:
	_from = her.suspicion.last_known
	_searched.clear()
	_lost = 0.0
	if _hole_near(_from):
		note(Kitchen.HOME, 0.7)


static func _hole_near(p: Vector3) -> bool:
	return Kitchen.in_hole(p) or p.distance_to(door_of(null, Kitchen.HOME)) < 7.0 * Kitchen.K


## Where to look next: near where you vanished, the way you were running, where you have hidden
## before, and not where she just was. INF when nothing is left.
func guess(her: Friend) -> Vector3:
	var k := Kitchen.K
	if _searched.is_empty() and _lost == INF:
		_from = her.suspicion.last_known
		heading = Vector3.ZERO
	_searched.append(her.suspicion.last_known / k)
	var places: Array[Vector3] = []
	for c in her.kitchen.covers:
		var r: Rect2 = c.rect
		var near := Vector2(_from.x, _from.z).clamp(r.position, r.end)
		# A little inside, where you would be.
		near = near.move_toward(r.get_center(), minf(2.0 * k, minf(r.size.x, r.size.y) / 2.0))
		places.append(Vector3(near.x, 0.5, near.y))
	for n: Vector3 in Kitchen.NOOKS:
		places.append(n * k)
	for h in habits:
		if h.sure > 0.5:
			places.append(h.pos * k)
	var weights: Array[float] = []
	var room := Kitchen._between_walls(_from)
	for p in places:
		var d := (p - _from) * Vector3(1, 0, 1)
		var w: float = exp(-d.length() / (FAR * k)) * (1.0 + how_sure(p) * 0.8)
		if d.length() > 2.0 * k:
			w *= 1.0 + 0.7 * d.normalized().dot(heading)
		if Kitchen._between_walls(p) != room:
			w *= 0.35
		for s in _searched:
			# From a hiding place she sees all of it, but not what is under the one beside it.
			var gap := (s * k).distance_to(p) / k
			if gap < 2.0 or gap < SAME and her.kitchen.cover_at(s * k) == her.kitchen.cover_at(p):
				w = 0.0
		weights.append(w if w > 0.02 else 0.0)
	var i := draw(weights, her.rng)
	return places[i] if i >= 0 else Vector3.INF


## The next chore: rather in a room she has not been in for long, or where you tend to be.
func next_spot(her: Friend, now: int) -> int:
	var rooms := {}
	for i in Kitchen.SPOTS.size():
		if i != now:
			rooms.get_or_add(Kitchen._between_walls(Kitchen.SPOTS[i].pos * Kitchen.K), []).append(i)
	var weights: Array[float] = []
	for room: int in rooms:
		var w: float = 0.3 + minf(float(_rooms.get(room, 200.0)) / 200.0, 1.5) + 0.08 * rooms[room].size()
		if her.hostile:
			for h in habits:
				if Kitchen._between_walls(h.pos * Kitchen.K) == room:
					w += 0.12 * h.sure
		weights.append(w)
	var there: Array = rooms.values()[draw(weights, her.rng)]
	return there[her.rng.randi() % there.size()]


## What she does instead of a chore, or null.
func scheme(her: Friend) -> Trick:
	var weights: Array[float] = []
	for t in her.tricks:
		var w: float = t.appeal(her)
		if t.id == last:
			w *= 0.2
		if not used.has(t.id):
			w *= 4.0
		if t.id == her.traits.get("favourite", ""):
			w *= 2.0
		weights.append(w)
	var i := draw(weights, her.rng)
	return her.tricks[i] if i >= 0 else null


func did(id: String) -> void:
	used[id] = used.get(id, 0) + 1
	last = id


## A hiding place anywhere, rather one she has never looked under.
func curious(her: Friend) -> Vector3:
	var weights: Array[float] = []
	for c in her.kitchen.covers:
		weights.append(0.15 if _looked_under.has((c.rect as Rect2).get_center()) else 1.0)
	var i := draw(weights, her.rng)
	if i < 0:
		return Vector3.INF
	var middle := (her.kitchen.covers[i].rect as Rect2).get_center()
	_looked_under[middle] = true
	return Vector3(middle.x, 0.5, middle.y)


# --- Traces -------------------------------------------------------------------

func _look_about(her: Friend) -> void:
	for bait: Variant in baits.duplicate():
		if not is_instance_valid(bait):
			baits.erase(bait)
		elif bait.touched:
			baits.erase(bait)
			trace("bait", bait.laid, bait.kind)
	if her.state != Friend.State.ROUTINE or her.body.sit > 0.1:
		return
	for item: Item in her.get_tree().get_nodes_in_group("items"):
		if item.touched and item.holder == null and not item.stowed and not item.is_food() and not item.found \
				and not Kitchen.in_hole(item.global_position) and _sees(her, item.global_position):
			item.found = true
			her.find("moved", item.global_position)
			return
	for t in _traces:
		if _sees(her, t.pos * Kitchen.K):
			_traces.erase(t)
			if t.food != "":
				tastes[t.food] = tastes.get(t.food, 0) + 1
			her.find(t.kind, t.pos * Kitchen.K)
			return


func _sees(her: Friend, p: Vector3) -> bool:
	var d := her._flat(p)
	if d.length() > SIGHT * Kitchen.K or Kitchen._between_walls(p) != Kitchen._between_walls(her.body.ground):
		return false
	if d.length() > 6.0 * Kitchen.K and her._forward().angle_to(d) > 1.0:
		return false
	var ray := PhysicsRayQueryParameters3D.create(her.body.eye(), p + Vector3(0, 0.4, 0), Layers.WORLD)
	return her.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


## What she says about it. A kind nobody wrote lines for is still something you moved.
func remark(kind: String, knows: bool, rng: RandomNumberGenerator) -> String:
	var lines: Array = LINES.get(kind, LINES.moved)[1 if knows else 0]
	return lines[rng.randi() % lines.size()]


# --- Helpers ------------------------------------------------------------------

## Where you come out of a hiding place, on the side where she can stand.
static func door_of(kitchen: Kitchen, p: Vector3) -> Vector3:
	if Kitchen.in_hole(p):
		return Vector3(-Kitchen.HALF_X + 2.0 * Kitchen.K, 0.3, Kitchen.HOME.z)
	return kitchen.way_out(p)


## An index, by weight, or -1 if all are 0.
static func draw(weights: Array[float], rng: RandomNumberGenerator) -> int:
	var sum := 0.0
	for w in weights:
		sum += w
	if sum <= 0.0:
		return -1
	var r := rng.randf() * sum
	for i in weights.size():
		r -= weights[i]
		if r < 0.0 and weights[i] > 0.0:
			return i
	return weights.find(weights.max())


func _part() -> int:
	return clampi(int(hour * PARTS), 0, PARTS - 1)


func _habit(pos: Vector3) -> Dictionary:
	var at := pos / Kitchen.K
	var home := Kitchen.in_hole(pos)
	var best := {}
	var best_d := SAME
	for h in habits:
		if home and Kitchen.in_hole(h.pos * Kitchen.K):
			return h
		var d := at.distance_to(h.pos)
		if d < best_d and Kitchen._between_walls(pos) == Kitchen._between_walls(h.pos * Kitchen.K) and not home and not Kitchen.in_hole(h.pos * Kitchen.K):
			best = h
			best_d = d
	return best


func to_dict() -> Dictionary:
	return {habits = habits.duplicate(true), tastes = tastes.duplicate(), used = used.duplicate(), last = last, traces = _traces.duplicate(true)}


func from_dict(d: Dictionary) -> void:
	habits.assign(d.get("habits", []))
	tastes = d.get("tastes", {})
	used = d.get("used", {})
	last = d.get("last", "")
	_traces.assign(d.get("traces", []))
