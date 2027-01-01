class_name Walkies
extends RefCounted
## Tied to her right foot with a thread while she goes about her day.
##
## At her ankle you hang beside her heel and your feet just reach the floor. She takes real
## steps, so every one of them lifts you up and swings you after her.
##
## At her big toe there is hardly any thread at all. You go with her foot, you touch the floor,
## and then the foot comes down on you, every single time. Whoever is hurt when it begins dies
## of it. Everybody else has an even chance that she stops just before that.

const PACE := 0.55  # how fast time goes for her legs. She strolls, with steps as long as ever.
const SPEED := 6.2  # layout units a second, before that
const TIES := 3.2  # seconds until you hang there
const FASTEST := 62.0  # metres a second that you are thrown about
const STOPS := 6.5  # seconds at each place
const ROUNDS := {"ankle": 5, "toe": 99}  # places she goes to
const LASTS := 88.0  # seconds, at her ankle
## Ankle
const REACH := Vector3(0.42, 1.12, 1.1)  # where the knot is on her foot, in layout units, if there is no skin to measure
const COLLAR := 0.22  # metres from your eyes down to your collar
const TOUCHES := 1.44  # metres from the floor to your collar with your feet just on it
const OUTSIDE := 0.24  # metres from her foot to the middle of you: your shoulder is on her skin
const STEPS_OF := 6  # small steps in every tick, so that you slide along her feet
const COMES_DOWN := 0.2  # layout units under her sole from where on you get out of its way
const COMES_NEAR := 0.1  # and beside it
const SKIN := 0.01  # metres from either eye to her skin when you are up against it
const REACHES := 0.07  # layout units around you in which that has to be known
const KNOCKED := 1.2  # metres in a tick, where both her feet have you between them
const LAG := 0.045  # how much of what her foot does you are too late for
const SWAY := 2.5  # radians a second
const DAMP := 1.5
## Toe
const HANGS := 0.85  # metres from her toe down to your eyes, when there is room for it
const WIDE := 0.45  # layout units she sets that foot further out than usual
const OUT := 0.9  # and on its way past the other one
const LIES := 0.28  # metres from the floor to your eyes
const LEAVES := 0.15  # radians her foot tilts over her toes while they are on you. More, and their tips would be in the floor
const STEPS := 26  # how often she steps on you before she stops, or doesn't
const HURT := 12  # and how often if you were hurt already
const BREAKS := {4: BodyHealth.Part.L_ARM, 9: BodyHealth.Part.R_LEG, 14: BodyHealth.Part.R_ARM, 19: BodyHealth.Part.L_LEG}
const CAUSE := "tied under her toe, one step after the other"

var way := "ankle"
var steps := 0  # how often she has stepped on you
var fatal := false
var over := -1.0  # since when she is through with it
var gone := false  # the thread is cut
var most := STEPS
var swung := 0.0  # metres you have been carried, for tests
var press: SolePress
var _c: Captivity
var _p: Player
var _f: Friend
var _game: Node3D
var _t := 0.0
var _rope: MeshInstance3D
var _loop: MeshInstance3D
var _knot := REACH
var _from := Vector3.ZERO
var _yaw := 0.0
var _off := Vector3.ZERO  # how far you hang behind the knot, sideways
var _speed := Vector3.ZERO
var _was := Vector3.INF
var _moving := Vector3.ZERO
var _stop := 0.0
var _spot := -1
var _done: Array[int] = []
var _at := 0
var _true := Vector3.ZERO  # where her steps want her right foot, without what I add to it
var _roll := 0.0
var _down := false
var _grind := 0.0
var _raised := 0.0
var _hit_wait := 0.0
var _came_from := Vector3.ZERO  # your eyes before this tick
var _lies := false
var _wide := 0.0  # how far out she sets that foot, in layout units
var _toes_at := Vector2(0, -1.4)  # the line through her left foot, x and z in layout units
var _heel_at := Vector2(0, 1.15)
var _wide_of := 0.7  # and how far her skin is from it
var _full: Array[float] = []
var hangs := HANGS  # for whoever sticks to her foot without a thread, see stuck_tricks.gd
var sticks := false  # to her skin itself: you don't swing
var floor_at := 0.0  # metres, if there is something under you


func _init(c: Captivity, game: Node3D) -> void:
	_c = c
	_game = game
	_p = game.player
	_f = game.friend
	press = SolePress.new(_p, _f)


func begin(how: String) -> void:
	way = how
	_from = _p.head()
	_yaw = _f.body.yaw
	_full.assign(_p.health.hp)
	var hurt := false
	for i in _full.size():
		hurt = hurt or _p.health.fractured[i] or _full[i] < 0.6 * float(BodyHealth.MAX_HP[i])
	fatal = way == "toe" and (hurt or randf() < 0.5)
	most = HURT if hurt else STEPS
	_c._clear_walls()
	_f.posed.connect(_stay_out)
	_true = _f.body.feet[1]
	for foot in _f._foot_bodies:
		_p.add_collision_exception_with(foot)
	var red := Toon.mat(Color("e0405a"), 0.002)
	_rope = Toon.mesh(null, red)
	_c.add_child(_rope)
	_loop = Toon.mesh(null, red)
	_c.add_child(_loop)
	_tie()
	_measure()
	for i in 6:
		_f.body.foot_zone(i)  # so that they are there in time
	for i in 2:
		_f.body.skin_near(i)
	_take()
	if way == "toe":
		_p.lie_back(Footprint.heel_way(_f.body.foot_yaw[1]))
		_from = _p.head()
	_f.say(Talk.pick("walkies " + way), 4.5)
	_game.hint("Tied to her ankle. Your feet just reach the floor." if way == "ankle" else "Tied to her big toe.\nShe is not going to walk around you.", 5.0)


## From here on you go where the thread goes.
func _take() -> void:
	_c._hold()
	_p.velocity = Vector3.ZERO
	_p.limp = false
	if way == "ankle":
		_p.held = true
		_p.prone = false
		_p._apply_shape()
	else:
		_p.active = true  # you can still breathe, and hold your nose


func run(dt: float) -> void:
	_t += dt
	_f._grace = 1.0  # what lands on you here is no accident
	press.fresh()
	if way == "ankle":
		_ankle(dt)
	else:
		_toe(dt)
	if not gone and _rope != null:
		_draw()
	press.send()
	_f.body.toes_still = [true, true]


func stop() -> void:
	if _f.posed.is_connected(_stay_out):
		_f.posed.disconnect(_stay_out)
	for n: Node3D in [_rope, _loop]:
		if n != null:
			n.queue_free()
	_rope = null
	_loop = null
	press.clear()
	_f.body.foot_lay[1] = null
	_f.body.reach_point = null
	_f.in_your_face = false
	_f.sniffed = 0.0
	_p.held = false
	_p.squashed = INF
	for layer: String in ["sole", "shadow"]:
		_p.fx.set_layer(layer, 0.0)
	for foot in _f._foot_bodies:
		_p.remove_collision_exception_with(foot)


# --- Her day --------------------------------------------------------------

## From one thing to do to the next, as on any other day. `slow` makes her steps slower.
func _goes(dt: float) -> bool:
	if _f._path.is_empty() and _stop <= 0.0:
		_at += 1
		if _at > ROUNDS[way]:
			return false
		# Near ones first: what counts is the way there.
		var here := _f.body.ground
		var near: Array = range(Kitchen.SPOTS.size()).filter(func(n: int) -> bool: return n != _spot and (way == "toe" or n not in _done) and n < (8 if way == "ankle" else 6))
		near.shuffle()
		near.sort_custom(func(a: int, b: int) -> bool: return absf((Kitchen.SPOTS[a].pos * Kitchen.K).distance_to(here) - 34.0 * Kitchen.K) < absf((Kitchen.SPOTS[b].pos * Kitchen.K).distance_to(here) - 34.0 * Kitchen.K))
		_spot = near[randi() % mini(3, near.size())]
		_done.append(_spot)
		_f._path = _f.kitchen.path(here, Kitchen.SPOTS[_spot].pos * Kitchen.K)
		_stop = STOPS if way == "ankle" else 2.2
	var spot: Dictionary = Kitchen.SPOTS[_spot]
	if _f._path.is_empty():
		if _stop >= (STOPS if way == "ankle" else 2.2):
			_f.say(spot.text if way == "ankle" or randf() < 0.4 else Talk.pick("walkies toe on"), 3.5)
		_stop -= dt
		_f._face(spot.look * Kitchen.K, dt)
		_f._walk(dt, 0.0)
		_f.body.look_at_point = (spot.look + Vector3(0, 14, 0)) * Kitchen.K
		if way == "ankle":
			# Something up there wants wiping, or stirring, or finding.
			var busy := smoothstep(0.6, 1.6, STOPS - _stop) * smoothstep(0.0, 1.0, _stop)
			var ahead := _f._forward()
			var work := _f.body.ground + (ahead * 6.0 + ahead.cross(Vector3.UP) * (2.0 + 1.4 * sin(_t * 1.9)) + Vector3(0, 17.5 + 0.5 * sin(_t * 3.1), 0)) * Kitchen.K
			_f.body.reach_point = _f.body.hand_rest().lerp(work, busy) if busy > 0.0 else null
	else:
		_f.body.reach_point = null
		_f.body.look_at_point = _f.body.ground + (_f._forward() * 30.0 + Vector3(0, 12, 0)) * Kitchen.K
		_f._walk(dt * PACE, SPEED * Kitchen.K)
	return true


## You turn with her, as anything on a string does.
func _turn_along() -> void:
	var turn := angle_difference(_yaw, _f.body.yaw)
	_yaw = _f.body.yaw
	if absf(turn) < 0.00001:
		return
	var eyes := _p.head()
	_p.origin.rotate_y(turn)
	_p.prone_dir = _p.prone_dir.rotated(Vector3.UP, turn)
	_p._tilt()
	_p.global_position += (eyes - _p.head()) * Vector3(1, 0, 1)


func _eyes_to(at: Vector3, dt: float) -> void:
	var from := _p.head()
	_came_from = from
	if _t <= TIES:
		at = from.move_toward(at, FASTEST * dt)
	elif way == "toe":
		# In small steps, so that you slide around that foot. Where her legs cross, the thread
		# pulls you to its other side, and the straight way there goes through it.
		var goal := _off_other(at)
		var there := _off_other(from)
		for n in 6:
			there = _off_other(there.move_toward(goal, FASTEST * dt / 6.0))
		at = from.move_toward(there, FASTEST * 1.05 * dt)
	else:
		at = _between_feet(from, at, dt)
	swung += at.distance_to(_p.head())
	_p.global_position += at - _p.head()


## Both her feet and shins are solid. You slide along them, and one that swings into you takes you along.
func _between_feet(from: Vector3, goal: Vector3, dt: float) -> Vector3:
	var feet := []
	var zones := _solids(feet)
	if zones.is_empty():
		return from.move_toward(goal, FASTEST * dt)
	var most := FASTEST * 0.85 * dt
	# Out from under one that comes down, before it is there.
	var there := from.move_toward(FootZone.beside(from, zones, feet, COMES_DOWN, COMES_NEAR), most * 0.5)
	there = FootZone.beside(there, zones, feet)
	var hit := there.distance_to(from)
	var step := maxf(0.0, most - hit) / STEPS_OF
	for n in STEPS_OF:
		var next := there.move_toward(goal, step)
		var free := FootZone.beside(next, zones, feet)
		if free != next and there.distance_to(goal) > step:
			hit = maxf(hit, free.distance_to(next))
		there = free
	_hit_wait -= dt
	if hit > 0.1 and _hit_wait <= 0.0:
		_hit_wait = 0.45
		var hard := clampf(hit / 0.6, 0.0, 1.0)
		_game.sfx.play("slap", there, lerpf(-10.0, 0.0, hard), randf_range(0.6, 0.75))
		_buzz(lerpf(0.4, 1.0, hard), 0.15)
	return there


## All of her down there that is solid by now, and where it is.
func _solids(feet: Array) -> Array:
	var zones := []
	for i in 6:
		var zone := _f.body.foot_zone(i)
		if zone != null and zone.done():
			zones.append(zone)
			feet.append(_f.body.zone_frame(i))
	return zones


## Her feet roll and turn a little more as she takes her pose, after you have been moved.
func _stay_out() -> void:
	if way != "ankle" or _t <= TIES or gone:
		return
	var feet := []
	var zones := _solids(feet)
	var eyes := _p.head()
	_p.global_position += FootZone.beside(eyes, zones, feet) - eyes
	_touch(zones, feet)
	for h in _p.hands:
		if h.trapped == null:
			var there: Vector3 = h.global_position
			h.pushed = FootZone.beside(there, zones, feet, 0.0, SolePress.HAND / Kitchen.K) - there
	if _p.head().distance_to(_came_from) > KNOCKED:
		_p._blink = maxf(_p._blink, 1.0)  # everything goes black for a moment, it hit you that hard


## And to the centimetre: her skin as it is drawn, right up to your eyes but not into them.
func _touch(zones: Array, feet: Array) -> void:
	var at := _p.head()
	if FootZone.free_at(at, zones, feet, FootZone.HEAD * 0.5, REACHES):
		return
	var rig := _f.body.rig
	var here := rig.global_transform.affine_inverse() * at
	var skins := []
	for i in 2:
		if not _f.body.skin_near(i).done():
			continue
		var skin := rig.global_transform * _f.body.skin_near(i).around(here)
		if not skin.is_empty():
			skins.append(skin)
	var near := INF
	for n in 8:
		near = INF
		var push := Vector3.ZERO
		for eye in _p.eyes():
			for skin: PackedVector3Array in skins:
				var out := SkinNear.out_of(eye, skin)
				near = minf(near, out.w)
				if out.w < SKIN:
					var by := Vector3(out.x, out.y, out.z) * (SKIN + 0.001 - out.w)
					if by.length_squared() > push.length_squared():
						push = by
		if push == Vector3.ZERO:
			break
		_p.global_position += push
	if near < 1.0:
		_p.skin_near(maxf(near, 0.0))


## Out around her other leg with that foot, since you are on it.
func _keep_wide(on: bool, dt: float) -> void:
	var t := _f.body.step[1]
	var wide := WIDE + (OUT * sin(PI * clampf(t / 0.86, 0.0, 1.0)) if t >= 0.0 else 0.0)
	# Gently at first, or that foot is faster than you are and catches up with you.
	_wide = lerpf(_wide, wide * float(on), minf(1.0, dt * 9.0 * smoothstep(TIES - 0.05, TIES + 0.8, _t)))


## Her legs pass close to each other, and closer still where she turns. You go around the other one.
func _off_other(at: Vector3) -> Vector3:
	var foot := SolePress.foot_of(_f.body, 0)
	var here := foot.affine_inverse() * at / Kitchen.K
	var up := smoothstep(0.7, 1.5, here.y)  # from there on it is only her leg
	var spot := Vector2(here.x, here.z)
	var line := Geometry2D.get_closest_point_to_segment(spot, _toes_at.lerp(_heel_at, up * 0.95), _heel_at)
	var away := spot - line
	var wide := _wide_of + 0.3 / Kitchen.K
	if here.y > 5.0 or away.length() >= wide:
		return at
	var way_ := away.normalized() if away.length() > 0.02 else Vector2.RIGHT
	var to := line + way_ * wide
	var out := foot * (Vector3(to.x, here.y, to.y) * Kitchen.K)
	return Vector3(out.x, at.y, out.z)


## How wide and long her left foot is, as a line with a round pad around it. It points outward,
## so her heel is further in than her toes.
func _measure() -> void:
	var skin := _f.body.foot_skin[0]
	if skin.is_empty():
		return
	var front := Vector2(INF, -INF)
	var back := Vector2(INF, -INF)
	var ends := Vector2(INF, -INF)
	for p in skin:
		ends = Vector2(minf(ends.x, p.z), maxf(ends.y, p.z))
		if p.z < -0.3:
			front = Vector2(minf(front.x, p.x), maxf(front.y, p.x))
		elif p.z > 0.8:
			back = Vector2(minf(back.x, p.x), maxf(back.y, p.x))
	if front.x == INF or back.x == INF:
		return
	_toes_at = Vector2((front.x + front.y) * 0.5, -0.8)
	_heel_at = Vector2((back.x + back.y) * 0.5, 1.1)
	_wide_of = 0.0
	for p in skin:
		var on := Vector2(p.x, clampf(p.z, _toes_at.y, _heel_at.y))
		_wide_of = maxf(_wide_of, on.distance_to(Geometry2D.get_closest_point_to_segment(on, _toes_at, _heel_at)))
	# And no longer than it is at either end.
	_toes_at = _toes_at.lerp(_heel_at, minf(0.0, (ends.x + _wide_of * 0.7 - _toes_at.y) / (_heel_at.y - _toes_at.y)))
	_heel_at.y = maxf(_heel_at.y, ends.y - _wide_of)


# --- At her ankle ---------------------------------------------------------

## The loop goes around her ankle where her skin is. The knot is on the outside.
func _tie() -> void:
	var skin := _f.body.sole_skin(1)
	var line := PackedVector3Array()
	var middle := Vector3(0, REACH.y, REACH.z)
	for n in 25:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * n / 24.0)
		var far := skin.meets(middle + out * 2.0, -out, 0.0, 2.0) if skin != null else INF
		var at := middle + out * ((2.0 - far if far < 1.95 else 0.42) + 0.012)
		if n == 0:
			_knot = at
		line.append(at * Kitchen.K)
	if way == "ankle":
		_loop.mesh = Carry.tube(line, 0.02)
	else:
		# Around her big toe, just behind its pad.
		var on := SoleRoll.under_toes(_f.body)
		var ring := PackedVector3Array()
		var heart := Vector3(on.x, 0.2, on.y + 0.16)
		for n in 25:
			var out := Vector3.RIGHT.rotated(Vector3.BACK, TAU * n / 24.0)
			var far := skin.meets(heart + out * 0.6, -out, 0.0, 0.6) if skin != null else INF
			ring.append((heart + out * ((0.6 - far if far < 0.58 else 0.24) + 0.008)) * Kitchen.K)
		_loop.mesh = Carry.tube(ring, 0.014)
		_knot = Vector3(on.x, _lowest(on), on.y + 0.16)


func _lowest(on: Vector2) -> float:
	var sole: Footprint.Sole = Footprint.soles[1]
	var low := sole.under(on.x, on.y) if sole != null else 0.0
	return low if low < INF else 0.0


func knot() -> Vector3:
	return _foot() * (_knot * Kitchen.K)


func _foot() -> Transform3D:
	return SolePress.foot_of(_f.body, 1)


## How far out her foot reaches there, in layout units.
func _edge(z: float) -> float:
	var zone := _f.body.foot_zone(1)
	if zone != null and zone.done():
		var there := zone.edge(z, OUTSIDE / Kitchen.K, (TOUCHES + COLLAR) / Kitchen.K)
		if there > -INF:
			return there
	var sole: Footprint.Sole = Footprint.soles[1]
	if sole == null:
		return Footprint.HALF.x
	var most := _knot.x
	for n in 5:
		most = maxf(most, sole.across(z + (n - 2) * 0.12).y)
	return most


func _ankle(dt: float) -> void:
	_f.body.neck_speed = 5.0
	_f.body.feet[1] = _true  # without what I add to it
	if _t > TIES and over < 0.0:
		if not _goes(dt) or _t > LASTS and _f._path.is_empty():
			over = _t
			_f._path.clear()
			_f.say(Talk.pick("walkies ankle ends"), 4.5)
	elif over < 0.0:
		_f.body.look_at_point = _p.head()
	else:
		_f._walk(dt * PACE, 0.0)
		_f.body.reach_point = null
	_true = _f.body.feet[1]
	_keep_wide(_t > TIES and over < 0.0, dt)
	_f.body.feet[1] += Vector3.RIGHT.rotated(Vector3.UP, _f.body.foot_yaw[1]) * _wide * Kitchen.K
	_turn_along()
	var at := knot()
	var foot := _foot()
	if _was == Vector3.INF:
		_was = at
	# What hangs on a thread comes after whatever holds the thread.
	var moving := (at - _was) / dt
	_was = at
	var pull := (moving - _moving) / dt * Vector3(1, 0, 1)
	_moving = moving
	var out := (foot.basis.x * Vector3(1, 0, 1)).normalized()
	var long := maxf(0.6, _knot.y * Kitchen.K - TOUCHES + 0.25)
	var rest := out * OUTSIDE * 0.9
	_speed += (-(_off - rest) * SWAY * SWAY - _speed * DAMP - pull * LAG) * dt
	_off += _speed * dt
	if _off.length() > long * 0.86:
		_off = _off.limit_length(long * 0.86)
		_speed = _speed.slide(_off.normalized())
	var collar := at + _off - Vector3.UP * sqrt(maxf(0.0, long * long - _off.length_squared()))
	# Never through her foot, whichever way that is turned now.
	for pass_ in 2:
		var here := foot.affine_inverse() * collar / Kitchen.K
		var free := _edge(clampf(here.z, -1.6, 1.6)) + OUTSIDE / Kitchen.K
		if here.x < free:
			collar += out * (free - here.x) * Kitchen.K
	var low := collar.y < TOUCHES
	if low:
		if not _down:
			_bump(-moving.y + 2.0)
		collar.y = TOUCHES
	_down = low
	var eyes := collar + Vector3.UP * COLLAR
	eyes = _clear_of_things(eyes)
	if _t < TIES:
		# Around the outside of her toes, not through them.
		var t := smoothstep(0.0, 1.0, _t / TIES)
		var corner := foot * (Vector3(_edge(-0.6) + 1.1, 0, -2.6) * Kitchen.K) * Vector3(1, 0, 1) + Vector3.UP * eyes.y
		eyes = _from.lerp(corner, t).lerp(corner.lerp(eyes, t), t)
	_eyes_to(eyes, dt)
	if over >= 0.0 and _t > over + 1.6 and _down:
		gone = true
		var there := _p.global_position
		_c._let_go()
		_p.held = false
		_p.global_position = Vector3(there.x, maxf(there.y, 0.05), there.z)
		_c._finish(-0.25, -0.2)


## Your feet find the floor again, and not gently.
func _bump(fast: float) -> void:
	if _t < TIES or fast < 3.0:
		return
	_game.sfx.play("slap" if fast > 9.0 else "crawl", _p.global_position, clampf(fast - 14.0, -12.0, -2.0), randf_range(0.8, 1.05))
	for h in _p.hands:
		h.buzz(clampf(fast / 12.0, 0.2, 0.9), 0.15)
	if fast > 6.0:
		var part: int = [BodyHealth.Part.L_LEG, BodyHealth.Part.R_LEG].pick_random()
		_p.health.damage(part, minf(1.2, maxf(0.0, _p.health.hp[part] - 20.0)), "dragged along on her thread")


## Up over whatever lies in the way.
func _clear_of_things(eyes: Vector3) -> Vector3:
	var ask := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.32
	ask.shape = ball
	ask.collision_mask = Layers.WORLD
	var want := 0.0
	for n in 12:
		ask.transform.origin = eyes + Vector3.UP * (n * 0.25)
		if _game.get_world_3d().direct_space_state.intersect_shape(ask, 1).is_empty():
			want = n * 0.25
			break
	_raised = move_toward(_raised, want, 0.2)
	return eyes + Vector3.UP * _raised


# --- Under her toe --------------------------------------------------------

## Her steps set her foot down flat. This is how it is tilted on the way: her heel leaves the
## floor first and her weight goes out over her toes, and it lands heel first.
func _tilts() -> float:
	var t := _f.body.step[1]
	if t >= 0.0:
		return lerpf(LEAVES, -0.3, smoothstep(0.0, 0.6, t)) * (1.0 - smoothstep(0.72, 1.0, t))
	if _f._path.is_empty():
		return 0.0
	var behind := (_f.body.ground - _true).dot(_f._forward()) / maxf(_f.body.stride * Kitchen.K, 5.0 * Kitchen.K)
	return LEAVES * smoothstep(0.14, 0.36, behind)


func _toe(dt: float) -> void:
	var body := _f.body
	_f.in_your_face = true
	_f.sniffed = 0.5
	# Her steps don't know what I add to that foot.
	body.feet[1] = _true
	body.foot_lay[1] = null
	var up := 0.0
	if _t < TIES + 1.2:
		# First she lifts that foot over you.
		body.look_at_point = _p.head()
		up = smoothstep(0.0, 1.4, _t) * (1.0 - smoothstep(TIES, TIES + 0.9, _t))
	elif over < 0.0 and not _p.health.dead:
		if not _goes(dt):
			over = _t
	elif over >= 0.0:
		_f._walk(dt * PACE, 0.0)
		body.look_at_point = _p.head()
	_true = body.feet[1]
	var want := _tilts() if up == 0.0 else -0.22 * up
	_roll = lerpf(_roll, want, minf(1.0, dt * 14.0))
	var flat := Basis(Vector3.UP, body.foot_yaw[1])
	var lay := flat * Basis(Vector3.RIGHT, -_roll)
	var on := SoleRoll.under_toes(body)
	var pivot := Vector3(0, 0, on.y if _roll > 0.0 else 1.6) * Kitchen.K
	var gone_up := up * 1.1 * Kitchen.K
	if over >= 0.0:
		gone_up = _off_you()
	_keep_wide(_t > TIES + 1.2 and over < 0.0, dt)
	var foot := Transform3D(lay, _true + flat * pivot - lay * pivot + Vector3.UP * (gone_up + 0.02) + flat.x * _wide * Kitchen.K)
	# On its heel or on its toes, the ends of it stay out of the floor.
	foot.origin.y = maxf(foot.origin.y, body.lying_height(1, lay) + floor_at)
	press.put(1, foot)
	var skin := foot * (Vector3(on.x, _lowest(on), on.y) * Kitchen.K)
	if over < 0.0 or _t < over + 0.4:
		_under(skin, foot, dt)
	# The foot she stands on stays down: you go around that one. Lifted, it would come up into your eyes.
	press.spare_you(Vector3.UP, 0.9, SolePress.EYES, [0, 1] if body.step[0] >= 0.0 else [1])
	if over >= 0.0 and _t > over + 5.2:
		gone = true
		body.foot_lay[1] = null
		body.feet[1] = _true  # _off_you has taken it back already
		_c._let_go()
		_c._finish(-0.45, -0.45)


func _back() -> Vector3:
	return -_f._forward() * 2.6 * Kitchen.K


## She stops and takes that foot away, to have a look at what is left.
func _off_you() -> float:
	var t := _t - over
	if t - _f.get_physics_process_delta_time() < 1.4 and t >= 1.4:
		_f.say(Talk.pick("walkies toe stops"), 5.0)
	var goes := smoothstep(1.6, 4.4, t)
	_true += _back() * (goes - _grind)
	_grind = goes
	return 1.3 * Kitchen.K * sin(PI * smoothstep(1.4, 4.8, t))


func _under(skin: Vector3, foot: Transform3D, dt: float) -> void:
	var low := LIES + floor_at
	var free := skin.y - low
	# You belong to that foot, not to her: you turn as it turns, and lean as it leans once you are
	# off the floor.
	_p.go_with(foot.basis, smoothstep(0.02, 0.45, free))
	var eyes := skin
	# Behind her toe while it flies, and right under it when it lands.
	if _was == Vector3.INF:
		_was = skin
	var moving := (skin - _was) / dt
	_was = skin
	var pull := (moving - _moving) / dt * Vector3(1, 0, 1)
	_moving = moving
	_speed += (-_off * 30.0 - _speed * 5.0 - pull * LAG) * dt
	_off = (_off + _speed * dt).limit_length(0.55)
	var loose := smoothstep(0.1, 1.2, free)
	if sticks:
		eyes = skin - foot.basis.y * lerpf(0.02, hangs, smoothstep(0.0, hangs, free))
		eyes.y = maxf(low, eyes.y)
	else:
		eyes += _off * loose
		eyes.y = maxf(low, skin.y - lerpf(0.02, hangs, smoothstep(0.0, hangs, free)))
	if _t < TIES:
		eyes = _from.lerp(eyes, smoothstep(1.0, TIES, _t))
		eyes.y = maxf(eyes.y, low)
	_p.squashed = lerpf(0.24, LIES, smoothstep(0.0, 0.5, free))
	_eyes_to(eyes, dt)
	var touches := eyes.y <= low + 0.005
	if touches and not _lies and _t > TIES:
		# First the floor.
		_game.sfx.play("slap", _p.head(), -6.0, randf_range(0.85, 1.0))
		_buzz(0.6, 0.1)
	_lies = touches
	var pressed := free < 0.06
	if pressed and not _down and _t > TIES:
		_step_on(foot)
	_down = pressed
	var weight := 1.0 - smoothstep(0.0, 0.25, free)
	_p.fx.set_layer("sole", 0.3 * weight, Color(0.3, 0.0, 0.03))
	_p.fx.set_layer("shadow", 0.12 * (1.0 - smoothstep(0.2, 2.5, free)))
	_game.sfx.muffle(0.55 * weight)
	if weight > 0.9 and _roll > 0.12 and int(_t / 0.22) != int((_t - dt) / 0.22):
		# All of her goes out over her toes, and you are what they push off from.
		_game.sfx.play("grind", _p.head(), -4.0, randf_range(0.8, 1.0))
		_buzz(0.9, 0.12)


func _buzz(hard: float, seconds: float) -> void:
	for h in _p.hands:
		h.buzz(hard, seconds)


## And then her foot. It is meant to be too much in the end, but not one step too early.
func _step_on(_at_foot: Transform3D) -> void:
	steps += 1
	_f.body.jolt(1, 0.5)
	_game.sfx.play("press", _p.head(), 0.0, randf_range(0.6, 0.75))
	_game.sfx.play("strain", _p.head(), -4.0, randf_range(0.8, 1.0))
	_buzz(1.0, 0.35)
	_p.mind.hurt(2.5)
	_p.marks.smear("dirt", minf(1.0, _p.marks.dirt + 0.05 * _f.dirt))
	var h := _p.health
	var share := clampf(float(steps) / most, 0.0, 1.0)
	for part in _full.size():
		# Down to almost nothing, all of it a little further with every step.
		var least := {BodyHealth.Part.HEAD: 0.3, BodyHealth.Part.THORAX: 0.1}.get(part, 0.12) as float
		var goal := _full[part] * lerpf(1.0, least, share)
		h.damage(part, maxf(0.0, minf(h.hp[part] - goal, h.hp[part] - 4.0)), CAUSE)
	var breaks: int = BREAKS.get(steps, -1)
	if breaks >= 0 and not h.fractured[breaks]:
		h.break_bone(breaks)
		_game.sfx.play("bone", _p.head(), 1.0, randf_range(0.85, 1.0))
	elif steps > 6 and randf() < 0.35:
		_game.sfx.play("crack", _p.head(), -4.0, randf_range(0.8, 1.0))
	if steps > 8:
		_f.bloody(1, _p.under_middle(), 0.1)
	if steps in [3, 8, 13, 18, 23] and _f.quiet(0.5):
		_f.say(Talk.pick("walkies toe on"), 3.5)
	if h.dead or steps < most:
		return
	if fatal:
		_game.sfx.play("crush_slow", _p.head(), 3.0)
		_f.bloody(1, _p.under_middle(), 0.6)
		h.damage(BodyHealth.Part.THORAX, 999.0, CAUSE)
	else:
		over = _t
		_f._path.clear()


# --- The thread -----------------------------------------------------------

func _draw() -> void:
	_loop.global_transform = _foot()
	var b := knot()
	var head := _p.head()
	var front := _p.front() * Vector3(1, 0, 1)
	var a := head + Vector3(0, -0.62, 0) + front.normalized() * 0.16
	if way == "toe":
		a = head - _p.prone_dir * 0.55 + Vector3(0, 0.05, 0)
	var line := PackedVector3Array()
	for i in 13:
		var at := a.lerp(b, i / 12.0)
		# Around your face, not through it.
		var off := at - head
		if off.length() < 0.2:
			at = head + (off.normalized() if off.length() > 0.01 else Vector3.DOWN) * 0.2
		at.y = maxf(at.y, 0.02)
		line.append(at)
	_rope.mesh = Carry.tube(line, 0.007)
