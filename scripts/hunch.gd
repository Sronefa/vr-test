class_name Hunch
extends RefCounted
## Her idea of where you could be: spots all over the floor, each with a chance.
##
## When she loses you it spreads from there as fast as you can run, further the way you were
## going. Where she looks and finds nothing the chance drops, and what she hears or finds
## raises it again. She searches where most of it is. It only ever knows what she saw, heard
## or found: nothing in here may ask where you really are.
##
## The spots and the ways between them are measured in the finished house, so new rooms and
## furniture are part of it by themselves. Friend feeds it, and MapView draws it for testing.

const PITCH := 3.0  # layout units from one spot to the next
const REGION := Rect2(-60, -30, 171, 123)  # units: the whole house
const LOW := 0.3  # metres: how high you are when you crawl
const AROUND := 7.0  # units that she sees from one place
const FADES := 20.0  # units over which a spot gets less likely
const RUNS := Vector2(5.5, 2.2)  # metres a second: running, and once you are out of breath
const BREATH := 11.0  # seconds until then
const LIMPS := 1.0  # if she saw you limp or crawl
const RAYS := 24  # looks for each tick
const SCAN := 110  # spots for each tick
const MEASURE := 90  # spots for each tick, while the map is made
const ROWS := 3  # and rows of them, before that
const LASTS := 240.0  # seconds after which it says nothing any more, unless she is searching
const MOVED_ON := 0.03  # how quickly you could be back where she has looked, for each second
const GLANCE := 0.3  # seconds of looking somewhere that she notices
const GLANCED := 6.0  # and for how long that counts
const WIDE := 0.42  # radians either side of where a noise seemed to come from

var on := false
var spots := PackedVector3Array()  # in metres
var heading := Vector3.ZERO
var speed := 0.0  # how fast you were
var slow := false  # you limped when she last saw you
var from := Vector3.ZERO  # where that was
var time := 0.0  # seconds since then
var places: Array[Dictionary] = []  # at, and which spots she sees from there
var _ways: Array[PackedInt32Array] = []
var _far: Array[PackedFloat32Array] = []  # metres to each of those
var _cover := PackedInt32Array()  # what it is under, see Kitchen.covers, or -1
var _room := PackedInt32Array()  # which walls are around it
var _to_place: Array[Vector3] = []  # places still to be made
var _wall: PackedByteArray  # beside one
var _likely := PackedFloat32Array()  # -1 where you can't have got to yet
var _open := PackedFloat32Array()  # 0 where she has just looked, 1 where she hasn't
var _run := PackedFloat32Array()  # metres you would have to run there
var _edge := PackedInt32Array()
var _next := 0
var _most := 0.0  # the largest sum of all chances so far
var _kitchen: Kitchen
var _covers := -1
var _whole := false
var _made := 0  # spots that are measured
var _row := 0  # rows that are laid out
var _grid := {}  # Vector2i: spot
var _hole := -1
var _pending := false  # you were seen a moment ago
var _glances := {}  # place: seconds
var _glanced := {}  # place: seconds ago
var _to_glance := 0.0


# --- The house --------------------------------------------------------------

func ready() -> bool:
	return _whole and _covers == _kitchen.covers.size()


## A part of it for each tick, or all of it at once if she needs it now.
func measure(her: Friend, at_once := false) -> void:
	_kitchen = her.kitchen
	if _covers != _kitchen.covers.size():
		_begin()
	while not _whole:
		_measure(her.get_world_3d().direct_space_state)
		if not at_once:
			return


func _measure(space: PhysicsDirectSpaceState3D) -> void:
	var rows := int(REGION.size.y / PITCH)
	if _row < rows:
		for i in ROWS:
			if _row < rows:
				_lay_out(space, _row)
				_row += 1
	elif _made < spots.size():
		var to := mini(spots.size(), _made + MEASURE)
		for i in range(_made, to):
			_connect(space, i)
		_made = to
		if _made == spots.size():
			_finish()
			_made = spots.size()
	elif not _to_place.is_empty():
		_place(_to_place.pop_back())
	else:
		_place(Wits.door_of(_kitchen, Kitchen.HOME), _hole)
		for a: PackedFloat32Array in [_likely, _open, _run]:
			a.resize(spots.size())
		_forget()
		_whole = true


func _begin() -> void:
	_covers = _kitchen.covers.size()
	_whole = false
	_row = 0
	_made = 0
	on = false
	spots.clear()
	places.clear()
	_to_place.clear()
	_cover.clear()
	_room.clear()
	_ways.clear()
	_far.clear()
	_grid.clear()


func _lay_out(space: PhysicsDirectSpaceState3D, z: int) -> void:
	var inside := PhysicsPointQueryParameters3D.new()
	inside.collision_mask = Layers.WORLD
	for x in int(REGION.size.x / PITCH):
		var middle := Vector3(REGION.position.x + (x + 0.5) * PITCH, 0, REGION.position.y + (z + 0.5) * PITCH) * Kitchen.K
		middle.y = LOW
		for off: Vector3 in [Vector3.ZERO, Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
			inside.position = middle + off * Kitchen.K
			if Kitchen.in_hole(inside.position, 0.0) or not space.intersect_point(inside, 1).is_empty():
				continue
			_grid[Vector2i(x, z)] = spots.size()
			_add(inside.position)
			break


func _add(p: Vector3) -> int:
	spots.append(p)
	_ways.append(PackedInt32Array())
	_far.append(PackedFloat32Array())
	_cover.append(_kitchen.cover_at(p))
	_room.append(Kitchen._between_walls(p))
	return spots.size() - 1


func _connect(space: PhysicsDirectSpaceState3D, i: int) -> void:
	var at_ := (spots[i] / Kitchen.K - Vector3(REGION.position.x, 0, REGION.position.y)) / PITCH
	var c := Vector2i(int(at_.x), int(at_.z))
	for way: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1)]:
		var n: int = _grid.get(c + way, -1)
		if n >= 0 and space.intersect_ray(PhysicsRayQueryParameters3D.create(spots[i], spots[n], Layers.WORLD)).is_empty():
			_join(i, n, spots[i].distance_to(spots[n]))


func _join(a: int, b: int, far: float) -> void:
	_ways[a].append(b)
	_ways[b].append(a)
	_far[a].append(far)
	_far[b].append(far)


## What no way leads to is outside, or inside something. Then the places above the floor, the
## mouse hole, and everything she can look under or behind.
func _finish() -> void:
	var known := PackedByteArray()
	known.resize(spots.size())
	var todo := PackedInt32Array([nearest(Kitchen.SPOTS[0].pos * Kitchen.K)])
	known[todo[0]] = 1
	while not todo.is_empty():
		var i := todo[-1]
		todo.remove_at(todo.size() - 1)
		for n in _ways[i]:
			if known[n] == 0:
				known[n] = 1
				todo.append(n)
	for i in spots.size():
		if known[i] == 0:
			_ways[i].clear()
	var floor_ := spots.size()
	var high := PackedInt32Array()
	for nook: Vector3 in Kitchen.NOOKS:
		var p := nook * Kitchen.K
		if p.y < 1.5:
			continue
		var below := nearest(p, floor_)
		var i := _add(p)
		_join(i, below, Vector2(p.x - spots[below].x, p.z - spots[below].z).length() + p.y * 1.5)
		for h in high:
			if absf(spots[h].y - p.y) < 2.0 * Kitchen.K and spots[h].distance_to(p) < 14.0 * Kitchen.K:
				_join(i, h, spots[h].distance_to(p))
		high.append(i)
	var door := Wits.door_of(_kitchen, Kitchen.HOME)
	_hole = _add(Vector3(-Kitchen.HALF_X - 1.5, LOW, Kitchen.HOME.z))
	_join(_hole, nearest(door, floor_), 4.0)
	_wall.resize(spots.size())
	for i in spots.size():
		_wall[i] = int(i < floor_ and _ways[i].size() < 7)
	for room: int in [Kitchen.KITCHEN, Kitchen.BEDROOM, Kitchen.HALL, Kitchen.LIVING, -1]:
		_to_place.append_array(Sweep.places(_kitchen, room))
	# And every piece of furniture that stands so close to another one that it was left out.
	var has := {}
	for p in _to_place:
		has[_kitchen.cover_at(p)] = true
	for i in _kitchen.covers.size():
		var middle := (_kitchen.covers[i].rect as Rect2).get_center()
		var p := Vector3(middle.x, 0.5, middle.y)
		if not has.has(i) and _kitchen.cover_at(p) == i and not Kitchen.in_hole(p):
			_to_place.append(p)


func _place(p: Vector3, more := -1) -> void:
	var room := Kitchen._between_walls(p)
	var cover := _kitchen.cover_at(p)
	var flat := Vector2(p.x, p.z)
	var near := AROUND * Kitchen.K
	var seen := PackedInt32Array()
	for i in spots.size():
		if _room[i] != room or i == _hole or absf(spots[i].y - p.y) > 3.0 * Kitchen.K or _ways[i].is_empty():
			continue
		# Under a long counter she sees more of it than of what lies beside it.
		var gap := Vector2(spots[i].x, spots[i].z).distance_to(flat)
		if gap < near or gap < near * 1.4 and cover >= 0 and _cover[i] == cover:
			seen.append(i)
	if more >= 0:
		seen.append(more)
	if not seen.is_empty():
		places.append({at = p, sees = seen})


func nearest(p: Vector3, among := -1) -> int:
	var best := 0
	var least := INF
	var room := Kitchen._between_walls(p)
	for i in (among if among >= 0 else spots.size()):
		var d := spots[i].distance_squared_to(p) + (0.0 if _room[i] == room else 1e6)
		if d < least and not _ways[i].is_empty():
			least = d
			best = i
	return best


# --- What she learns ----------------------------------------------------------

func _forget() -> void:
	_likely.fill(-1.0)
	_open.fill(1.0)
	_run.fill(INF)
	_edge.clear()
	_most = 0.0
	_next = 0


func stop() -> void:
	on = false
	_pending = false
	_glances.clear()
	_glanced.clear()


## Her eyes are on you: there is nothing to guess, but plenty to notice.
func seen(her: Friend, dt: float) -> void:
	var you := her.player
	on = false
	_pending = true
	from = you.global_position
	slow = you.health.locomotion() != BodyHealth.Move.NORMAL
	var way := you.velocity * Vector3(1, 0, 1)
	speed = way.length()
	if speed > 0.3:
		heading = way.normalized()
	_to_glance -= dt
	if _to_glance > 0.0 or not her.knows or not ready():
		return
	_to_glance = 0.1
	_watch_your_eyes(her, 0.1)


## Which way out you look at, unless it is her you look at.
func _watch_your_eyes(her: Friend, dt: float) -> void:
	var eye := her.player.head()
	var look := her.player.facing()
	var to_her := her._flat(eye) * -1.0
	if to_her.length() > Friend.VIEW_RANGE * 0.6 or look.angle_to(to_her) < 0.35:
		return
	var room := Kitchen._between_walls(eye)
	var best := -1
	var least := 0.2
	for i in places.size():
		var d: Vector3 = (places[i].at - eye) * Vector3(1, 0, 1)
		if d.length() < 2.0 or d.length() > 30.0 * Kitchen.K or Kitchen._between_walls(places[i].at) != room:
			continue
		var off := look.angle_to(d) + d.length() * 0.001
		if off < least:
			least = off
			best = i
	if best >= 0:
		_glances[best] = _glances.get(best, 0.0) + dt
		_glanced[best] = 0.0


## She knows that you were at `pos`, `ago` seconds ago.
func at(her: Friend, pos: Vector3, ago := 0.0, way := Vector3.ZERO) -> void:
	if not ready():
		measure(her, true)
	_forget()
	_pending = false
	on = true
	from = pos
	heading = way
	time = ago
	if pos.y > 1.5:
		for i in range(spots.size() - 1, -1, -1):
			if spots[i].y > 1.5 and absf(spots[i].y - pos.y) < 3.0 * Kitchen.K and spots[i].distance_to(pos) < 10.0 * Kitchen.K:
				_reach(her, i, 0.0)
	_reach(her, _hole if Kitchen.in_hole(pos) else nearest(pos), 0.0)
	_spread(her)


## Something came from over there, as far away as `reach` at most.
func toward(her: Friend, way: Vector3, reach: float) -> void:
	if not ready():
		measure(her, true)
	var fresh := not on
	if fresh:
		_forget()
		on = true
		from = Vector3.INF
		heading = Vector3.ZERO
		slow = false
		time = 0.0
	_pending = false
	for i in spots.size():
		if _ways[i].is_empty():
			continue
		var d := her._flat(spots[i])
		var there := d.length() < reach and (d.length() < 4.0 * Kitchen.K or d.angle_to(way) < WIDE)
		if there:
			if _likely[i] < 0.0:
				_reach(her, i, 0.0)
			_open[i] = maxf(_open[i], 0.7)
			if not fresh:
				_likely[i] *= 1.5
		elif _likely[i] > 0.0:
			_likely[i] *= 0.1
	_most = total()


## She found something of yours. The fresher it is, the larger `much`.
func trace(pos: Vector3, much: float) -> void:
	if not on:
		return
	for i in spots.size():
		if _likely[i] >= 0.0 and spots[i].distance_to(pos) < 8.0 * Kitchen.K:
			_likely[i] *= 1.0 + much
			_open[i] = maxf(_open[i], 0.6)


# --- While she thinks ---------------------------------------------------------

func tick(her: Friend, dt: float) -> void:
	if not ready():
		measure(her)
		return
	for i: int in _glanced.keys():
		_glanced[i] += dt
		if _glanced[i] > GLANCED:
			_glanced.erase(i)
			_glances.erase(i)
	if _pending and her.sees_player <= 0.0 and her.suspicion.unseen > 0.2:
		at(her, from, her.suspicion.unseen, heading)
	if not on:
		return
	time += dt
	if time > LASTS and her.suspicion.level < Suspicion.Level.SEARCHING:
		stop()
		return
	_spread(her)
	_look(her)


## How far you can have come by now.
func circle() -> float:
	if slow:
		return 4.0 + time * LIMPS
	return 4.0 + minf(time, BREATH) * RUNS.x + maxf(0.0, time - BREATH) * RUNS.y


func _spread(her: Friend) -> void:
	var r := circle()
	var later := PackedInt32Array()
	var todo := _edge
	_edge = PackedInt32Array()
	for i in todo:
		if _run[i] <= r:
			_reach(her, i, _run[i])
		else:
			later.append(i)
	_edge.append_array(later)


## You could be here by now.
func _reach(her: Friend, i: int, run: float) -> void:
	_run[i] = minf(_run[i], run)
	if _likely[i] < 0.0:
		_likely[i] = _worth(her, i)
	for n in _ways[i].size():
		var to := _ways[i][n]
		var far := _run[i] + _far[i][n]
		if far < _run[to] - 0.01:
			_run[to] = far
			if not _edge.has(to):
				_edge.append(to)


## How likely you go to a spot, before she has looked there.
func _worth(her: Friend, i: int) -> float:
	var p := spots[i]
	var w := 0.35
	if i == _hole:
		# Only if she has an idea that there is something behind the wall.
		return minf(3.0, her.wits.how_sure(Kitchen.HOME) * 1.5)
	if _cover[i] >= 0:
		w = 1.0
	elif p.y > 1.5:
		w = 1.2
	elif not her.knows:
		# Until she knows what she is looking for she does as people do: along the walls and in
		# the corners, and never in the middle.
		w = 0.6 if _wall[i] else 0.2
	elif _wall[i]:
		w = 0.5
	w += 0.8 * her.wits.how_sure(p) * maxf(w, 0.35)
	if from != Vector3.INF:
		w *= maxf(0.05, exp(-_run[i] / (FADES * Kitchen.K)))
		var d := (p - from) * Vector3(1, 0, 1)
		if d.length() > 2.0 * Kitchen.K and heading != Vector3.ZERO:
			w *= 1.0 + 0.8 * d.normalized().dot(heading)
	return w


## Every spot before her eyes that nothing hides from her loses its chance.
func _look(her: Friend) -> void:
	var eye := her.body.eye()
	var gaze := her.body.gaze()
	var blind := her.away or her.in_bed()
	var space := her.get_world_3d().direct_space_state
	var rays := 0
	var between := float(spots.size()) / SCAN / 72.0  # seconds from one look at a spot to the next
	for n in mini(SCAN, spots.size()):
		_next = (_next + 1) % spots.size()
		var i := _next
		if _likely[i] <= 0.0:
			continue
		if _open[i] < 1.0:
			# From beside it you could have come back.
			var most := 0.0
			for to in _ways[i]:
				if _likely[to] > 0.0:
					most = maxf(most, _open[to])
			if most > _open[i]:
				_open[i] = move_toward(_open[i], most, MOVED_ON * between)
		if blind or _open[i] <= 0.0 or rays >= RAYS:
			continue
		var d := spots[i] - eye
		var far := d.length()
		if far > Friend.VIEW_RANGE or gaze.angle_to(d) > Friend.VIEW_ANGLE:
			continue
		var near := 1.0 - far / (Friend.VIEW_RANGE * 1.2)
		if i == _hole:
			near *= smoothstep(16.0 * Kitchen.K, 7.0 * Kitchen.K, far)
		rays += 1
		if near > 0.0 and space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, spots[i] + Vector3(0, 0.2, 0), Layers.WORLD)).is_empty():
			_open[i] *= 1.0 - 0.7 * near
			if _open[i] < 0.03:
				_open[i] = 0.0


# --- What she makes of it -------------------------------------------------------

func chance(i: int) -> float:
	return maxf(0.0, _likely[i]) * _open[i] if on else 0.0


func total() -> float:
	var sum := 0.0
	if on:
		for i in spots.size():
			if _likely[i] > 0.0:
				sum += _likely[i] * _open[i]
	return sum


## The share of it around a place.
func share(pos: Vector3) -> float:
	var sum := 0.0
	for i in spots.size():
		if on and _likely[i] > 0.0 and spots[i].distance_to(pos) < AROUND * Kitchen.K:
			sum += _likely[i] * _open[i]
	return sum / maxf(0.001, total())


## Nothing left to find around here.
func done_with(pos: Vector3) -> bool:
	return on and ready() and share(pos) < 0.02


## How much of it lies at the best place, 0 to 1.
func sure() -> float:
	if not on or not ready():
		return 0.0
	var all := total()
	var most := 0.0
	for p in places:
		var sum := 0.0
		for i: int in p.sees:
			sum += chance(i)
		most = maxf(most, sum)
	return most / maxf(0.001, all)


## Where to look next: where most of it is for the time it takes her, rather at the edge of
## how far you can have come than in the middle. INF when nothing is left.
func best(her: Friend) -> Vector3:
	if not ready() or not on:
		at(her, her.suspicion.last_known)
	var all := total()
	_most = maxf(_most, all)
	if all < _most * 0.04:
		return Vector3.INF
	var pick := Vector3.INF
	var most := 0.0
	var r := circle()
	for p in places:
		var sum := 0.0
		var run := INF
		for i: int in p.sees:
			sum += chance(i)
			run = minf(run, _run[i])
		if sum < all * 0.004:
			continue
		var takes := 5.0 + her._flat(p.at).length() / (7.5 * Kitchen.K)
		var worth := sum / takes * (0.6 + 0.8 * minf(1.0, run / r)) * her.rng.randf_range(0.88, 1.12)
		if worth > most:
			most = worth
			pick = p.at
	return pick


## The place your eyes went to before you ran, or INF.
func gave_away() -> Vector3:
	var best_ := -1
	for i: int in _glances:
		if _glances[i] >= GLANCE and _glanced[i] < GLANCED and (best_ < 0 or _glances[i] > _glances[best_]):
			best_ = i
	if best_ < 0 or from.distance_to(places[best_].at) > circle() + 12.0 * Kitchen.K:
		return Vector3.INF
	return places[best_].at


## For the cheat page: the room she thinks you are in, and how sure she is of it.
func words() -> String:
	if not on:
		return "no idea"
	var rooms := {}
	var all := 0.0
	for i in spots.size():
		var c := chance(i)
		if c > 0.0:
			var room := _room[i]
			rooms[room] = rooms.get(room, 0.0) + c
			all += c
	if all <= 0.0:
		return "nowhere left"
	var top: int = rooms.keys().reduce(func(a: int, b: int) -> int: return a if rooms[a] >= rooms[b] else b)
	return "%s %d %%" % [Tricks.ROOMS[top].trim_prefix("the ").trim_prefix("my "), roundi(100.0 * rooms[top] / all)]


## She has had a good look around `pos`. What her eyes didn't get to there is not worth a
## second time so soon.
func looked(pos: Vector3) -> void:
	if not on:
		return
	for p in places:
		if (p.at as Vector3).distance_to(pos) < 1.0 * Kitchen.K:
			for i: int in p.sees:
				_open[i] *= 0.15
