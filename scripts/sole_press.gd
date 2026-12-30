class_name SolePress
extends RefCounted
## Her bare foot right on you. Her foot is firm: there are bones in it, and her toes are hard as
## well. You are what gives way. A scene puts the foot where it wants it, tells this every tick
## which way her foot has to keep off your eyes, and calls send(). That moves the whole foot
## just as far as it takes, and presses your body flat under it (shaders/sole_give.gdshaderinc).

const EYES := 0.008  # metres from your eyes to her skin, from the one that is nearer to it
const APART := Player.EYE + 0.002  # half the way from one eye to the other, at most
const DEEP := 0.75  # how far her sole may be past you before it is moved
const RIM := 0.016  # around each eye, where her skin has to keep off as well
const AROUND := 9.0  # metres from the middle of her foot to where its skin may still be on your face
const SINKS := 0.5  # metres a second that a foot comes back down once there is room
const MOST_SAG := 0.035  # all that the soft part of her sole gives
const HAND := 0.045  # half as thick as your hand
const ALONG := Vector2(-0.3, 1.8)  # metres of you that are pressed, from your eyes to your feet
const SLICES := 8  # as in the shader
const FREE := 9.0

var sag_at := Vector4.ZERO
var sag_way := Vector4(0, 1, 0, 1)
var glow := Vector4.ZERO  # a light under her sole, in metres, and how far it reaches
var toe_at := Vector4.ZERO  # between two of her toes: where they part, and how far ahead of that they have moved all the way
var toe_out := Vector3.RIGHT  # to the big one
var toe_ahead := Vector3.FORWARD
var toe_by := Vector2.ZERO  # how far the big one and the others go
var turn := 0.0  # radians that you have been rolled around your own length
var _p: Player
var _f: Friend
var _rules: Array[Dictionary] = []  # to, deep, far, feet
var _pressed := {}  # base, to, axis, both: the slab in which your body lies
var _high := PackedFloat32Array()  # how much room every slice of you has, along `to`
var _low := PackedFloat32Array()  # and against it
var _next := 0
var _lift := [0.0, 0.0]
var _way := [Vector3.UP, Vector3.UP]
var _sent := [Vector3.INF, Vector3.INF]
var _asked := [Vector3.ZERO, Vector3.ZERO]


func _init(player: Player, friend: Friend) -> void:
	_p = player
	_f = friend


## Starts over, once a tick.
func fresh() -> void:
	_rules.clear()
	_pressed = {}
	sag_at = Vector4.ZERO
	toe_at = Vector4.ZERO
	for h in _p.hands:
		h.pushed = Vector3.ZERO


## Her skin stays off both your eyes, by moving that foot along `to`.
func spare_eyes(to: Vector3, deep := DEEP, far := EYES, feet := [0, 1]) -> void:
	_rules.append({to = to.normalized(), deep = deep, far = far, feet = feet})


## All of you: your eyes, and your body and hands go flat between her foot and the floor.
func spare_you(to: Vector3, deep := DEEP, eyes := EYES, feet := [0, 1]) -> void:
	spare_eyes(to, deep, eyes, feet)
	var points := _p.body_points()
	var axis := ((points[BodyHealth.Part.STOMACH] as PackedVector3Array)[-1] - _p.head()) * Vector3(1, 0, 1)
	axis = axis.normalized() if axis.length() > 0.2 else -_p.prone_dir
	# Stuck to a foot that tilts, what presses you flat tilts along.
	var up := _p.leaning.y.normalized()
	_pressed = {base = _p.head() - up * (_p.head().y - _p.global_position.y), to = up, axis = _p.leaning * axis, both = false}


## Only your hands, which stay out of her foot.
func spare_hands() -> void:
	for h in _p.hands:
		h.pushed = Vector3.ZERO
		for i in 2:
			var foot := now(i)
			if h.trapped != null or foot.origin.distance_to(h.global_position) > AROUND:
				continue
			# In there it comes out under her sole.
			var on := Vector3(h.global_position.x, _p.global_position.y, h.global_position.z)
			var most := skin_from(i, foot, on, Vector3.UP, 0.05, 1.5) - HAND
			var top := foot.origin.y + 1.2 * Kitchen.K
			if h.global_position.y > on.y + most and h.global_position.y < top:
				h.pushed.y = minf(h.pushed.y, on.y + maxf(most, 0.02) - h.global_position.y)


## The same standing up, between two soles that come from `to` and from the other side.
func spare_between(middle: Vector3, to: Vector3) -> void:
	_pressed = {base = middle, to = to, axis = Vector3.DOWN, both = true}


## Where her sole is soft it gives a little against `to`: that is her weight.
func sag(there: Vector3, much: float, to: Vector3, wide: float) -> void:
	sag_at = Vector4(there.x, there.y, there.z, minf(much, MOST_SAG))
	sag_way = Vector4(to.x, to.y, to.z, wide)


## Her foot is right on your face, so when it turns you turn with it.
func turn_along(i: int) -> void:
	var foot := now(i)
	if not _p.goes_along() and foot.origin.distance_to(_p.head()) < AROUND and skin_from(i, foot, _p.head(), foot.basis.y, DEEP, 0.35) < 0.3:
		_p.go_with(foot.basis)


func send() -> void:
	if _f.body.rig == null:
		return
	var dt := _f.get_physics_process_delta_time()
	# The camera has to draw what is that close.
	for i in 2:
		if not _rules.is_empty() and now(i).origin.distance_to(_p.head()) < AROUND:
			_p.skin_near(EYES)
			_p.close_up = 1.5
		_keep_off(i, dt)
	var centres := PackedVector4Array()
	var ways := PackedVector4Array()
	for i in 2:
		var at: Vector3 = _f.body.feet[i]
		var on := _rules.any(func(r: Dictionary) -> bool: return i in r.feet)
		_f.body.toes_still[i] = on
		centres.append(Vector4(at.x, at.y, at.z, 1.0 if on else 0.0))
		ways.append(Vector4(_way[i].x, _way[i].y, _way[i].z, 0.0))
	_f.body.rig._look.give({follow_at = centres, follow_way = ways, follow_eye = _p.camera.global_position, sag_at = sag_at, sag_way = sag_way,
		toe_at = toe_at, toe_out = toe_out, toe_ahead = toe_ahead, toe_by = toe_by, give_glow = glow})
	_press_you()


func clear() -> void:
	fresh()
	glow = Vector4.ZERO
	turn = 0.0
	_p.spin = Basis.IDENTITY
	_lift = [0.0, 0.0]
	_sent = [Vector3.INF, Vector3.INF]
	_high.clear()
	for h in _p.hands:
		h.pushed = Vector3.ZERO
	_f.body.toes_still = [false, false]
	if _f.body.rig != null:
		_f.body.rig._look.give({})
	if _p.own != null:
		_p.own.rig._look.give({})


# --- Her foot keeps off your eyes -----------------------------------------

## Moves that foot along the way it was told until nothing of it is on your eyes. Up at once,
## and down again slowly, so that it rides on your face as you turn your head.
func _keep_off(i: int, dt: float) -> void:
	# A scene that leaves her foot where it is must not have it moved twice.
	if _f.body.feet[i] == _sent[i]:
		_f.body.feet[i] = _asked[i]
	_asked[i] = _f.body.feet[i]
	var need := 0.0
	var to: Vector3 = _way[i]
	for r in _rules:
		if i in r.feet:
			to = r.to
			need = maxf(need, _in_the_way(i, r.to, r.deep, r.far))
	if to != _way[i]:
		_lift[i] = 0.0
	_way[i] = to
	_lift[i] = maxf(need, _lift[i] - SINKS * dt)
	_f.body.feet[i] += to * _lift[i]
	_sent[i] = _f.body.feet[i]


## How many metres further along `to` that foot has to be.
func _in_the_way(i: int, to: Vector3, deep: float, far: float) -> float:
	var foot := now(i)
	if foot.origin.distance_to(_p.head()) > AROUND:
		return 0.0
	var side := to.cross(Vector3.UP if absf(to.y) < 0.8 else Vector3.RIGHT).normalized()
	var over := to.cross(side)
	var out := -INF
	for eye in _p.eyes():
		out = maxf(out, far + 0.002 - skin_from(i, foot, eye, to, deep, far + 0.1))
		for rim: Vector3 in [side, -side, over, -over]:
			out = maxf(out, far * 0.6 - skin_from(i, foot, eye + rim * (RIM + far * 0.6), to, deep, far + 0.1))
	return out + sag_at.w * maxf(0.0, to.dot(_v(sag_way))) if out > -INF else 0.0


## Metres from there to the skin of that foot along `to`, below 0 if it is already past it.
func skin_from(i: int, foot: Transform3D, at: Vector3, to: Vector3, back: float, ahead: float) -> float:
	var skin := _f.body.sole_skin(i)
	if skin == null:
		return INF
	var k := Kitchen.K
	return skin.meets(foot.affine_inverse() * at / k, foot.basis.inverse() * to, back / k, ahead / k) * k


# --- You go flat ----------------------------------------------------------

func _press_you() -> void:
	if _p.own == null:
		return
	if _pressed.is_empty():
		if not _high.is_empty():
			_high.clear()
			_p.own.rig._look.give({})
		return
	var to: Vector3 = _pressed.to
	var new := _high.is_empty()
	if new:
		_high.resize(SLICES)
		_low.resize(SLICES)
		_high.fill(FREE)
		_low.fill(-FREE if _pressed.both else 0.0)
	# Two slices a tick are enough, once all are known.
	for n in SLICES if new else 2:
		_next = (_next + 1) % SLICES
		var at: Vector3 = _pressed.base + _pressed.axis * lerpf(ALONG.x, ALONG.y, float(_next) / (SLICES - 1))
		_high[_next] = _room(at, to)
		if _pressed.both:
			_low[_next] = -_room(at, -to)
	for h in _p.hands:
		h.pushed = Vector3.ZERO
		if h.trapped != null:
			continue
		var p := h.global_position
		var a: float = (p - _pressed.base).dot(to)
		var on := p - to * a
		var most := _room(on, to, 0.0) - HAND
		var least := -_room(on, -to, 0.0) + HAND if _pressed.both else HAND * 0.5
		h.pushed = to * (maxf(minf(a, most), minf(least, most)) - a) if a > most or a < least else Vector3.ZERO
	_p.own.rig._look.give({slab_base = _pressed.base, slab_to = to, slab_axis = _pressed.axis, slab_along = ALONG, slab_high = _high, slab_low = _low, slab_turn = turn, slab_on = true})


## How far it is from there to the nearest of her soles.
func _room(at: Vector3, to: Vector3, wide := 0.14) -> float:
	var out := FREE
	var side: Vector3 = to.cross(_pressed.axis) * wide
	for i in 2:
		var foot := now(i)
		if foot.origin.distance_to(at) > AROUND:
			continue
		for off: float in [-1.0, 1.0] if wide > 0.0 else [0.0]:
			out = minf(out, skin_from(i, foot, at + side * off, to, 0.05, 1.2))
	return maxf(out, 0.03)


# --- The same sums as in the shader ---------------------------------------

static func _v(v: Vector4) -> Vector3:
	return Vector3(v.x, v.y, v.z)


const TOE_NEAR := 0.16


## Where a point of her skin goes that faces `n`.
func bent(p: Vector3, n := Vector3.ZERO) -> Vector3:
	if toe_at.w > 0.0:
		var d := p - _v(toe_at)
		var share := clampf(d.dot(toe_ahead) / toe_at.w, 0.0, 1.4) * float(d.length() < 4.0)
		p += toe_out * share * (toe_by.x if d.dot(toe_out) / TOE_NEAR - n.dot(toe_out) > 0.0 else -toe_by.y)
	if sag_at.w != 0.0:
		var d := p - _v(sag_at)
		var a := d.dot(_v(sag_way))
		p -= _v(sag_way) * sag_at.w * (1.0 - smoothstep(0.0, sag_way.w, (d - a * _v(sag_way)).length())) * (1.0 - smoothstep(0.3 * sag_way.w, sag_way.w, a))
	return p


## How far that foot's skin is from a place, bent as it is now, triangle by triangle. For the
## tests: it is far too slow to do all the time.
func nearest(i: int, eyes: Vector3) -> float:
	const NEAR := 2.5
	var foot := foot_of(_f.body, i)
	var skin := _f.body.foot_skin[i]
	var here := foot.affine_inverse() * eyes / Kitchen.K
	var out := 9.0
	for t in range(0, skin.size(), 3):
		if skin[t].distance_squared_to(here) > NEAR * NEAR:
			continue
		var n := foot.basis * (skin[t + 2] - skin[t]).cross(skin[t + 1] - skin[t]).normalized()
		var a := bent(foot * (skin[t] * Kitchen.K), n)
		var b := bent(foot * (skin[t + 1] * Kitchen.K), n)
		var c := bent(foot * (skin[t + 2] * Kitchen.K), n)
		out = minf(out, eyes.distance_to(_closest(eyes, a, b, c)))
	return out


## How far the skin that is drawn around those eyes is from where all of this takes it to be. As
## slow, and for the tests as well. Only for a foot that keeps off them.
func drawn_off(i: int, eyes: Vector3) -> float:
	const NEAR := 0.5
	if not _f.body.toes_still[i]:
		return 0.0
	var foot := foot_of(_f.body, i)
	var rig := _f.body.rig
	var drawn := rig.skin_of(["leftFoot", "rightFoot"][i], PackedInt32Array(), PackedFloat32Array(), true)
	var skin := _f.body.foot_skin[i]
	var out := 0.0
	for n in skin.size():
		var at := foot * (skin[n] * Kitchen.K)
		if at.distance_to(eyes) < NEAR:
			out = maxf(out, at.distance_to(rig.global_transform * drawn[n]))
	return out


## Whether that place is inside of that foot. As slow, and for the tests as well.
func inside(i: int, at: Vector3) -> bool:
	var foot := foot_of(_f.body, i)
	var skin := _f.body.foot_skin[i]
	var most := 0
	# Toward her sole and her toes, since her skin ends open at her ankle.
	for way: Vector3 in [foot.basis * Vector3(0.1, -1.0, 0.13), foot.basis * Vector3(0.31, -0.7, -0.6), foot.basis * Vector3(-0.35, -0.8, -0.41)]:
		var times := 0
		for t in range(0, skin.size(), 3):
			var n := foot.basis * (skin[t + 2] - skin[t]).cross(skin[t + 1] - skin[t]).normalized()
			if Geometry3D.ray_intersects_triangle(at, way.normalized(), bent(foot * (skin[t] * Kitchen.K), n), bent(foot * (skin[t + 1] * Kitchen.K), n), bent(foot * (skin[t + 2] * Kitchen.K), n)) != null:
				times += 1
		most += times % 2
	return most == 3  # her leggings have an open band around the arch, which can fool one of them


static func _closest(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var n := (b - a).cross(c - a)
	if n.length_squared() > 1e-12:
		n = n.normalized()
		var on := p - n * n.dot(p - a)
		if (b - a).cross(on - a).dot(n) >= 0.0 and (c - b).cross(on - b).dot(n) >= 0.0 and (a - c).cross(on - c).dot(n) >= 0.0:
			return on
	var best := Geometry3D.get_closest_point_to_segment(p, a, b)
	for edge: Array in [[b, c], [c, a]]:
		var other := Geometry3D.get_closest_point_to_segment(p, edge[0], edge[1])
		if other.distance_squared_to(p) < best.distance_squared_to(p):
			best = other
	return best


# --- Where her foot goes --------------------------------------------------

func now(i: int) -> Transform3D:
	var lay: Basis = _f.body.foot_lay[i] if _f.body.foot_lay[i] != null else Basis(Vector3.UP, _f.body.foot_yaw[i])
	return Transform3D(lay, _f.body.feet[i])


func put(i: int, there: Transform3D) -> void:
	_f.body.foot_lay[i] = there.basis
	_f.body.feet[i] = there.origin


## Part of the way from where it stood, over an arch `high` metres up.
func swing(i: int, from: Transform3D, to: Transform3D, t: float, high := 0.0) -> void:
	var turn := from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), smoothstep(0.0, 1.0, t))
	var there := from.origin.lerp(to.origin, smoothstep(0.0, 1.0, t))
	there.y += high * sin(PI * smoothstep(0.0, 1.0, t))
	there.y = maxf(there.y, _f.body.lying_height(i, Basis(turn)) if t > 0.0 and t < 1.0 and high > 0.0 else -INF)
	put(i, Transform3D(Basis(turn), there))



## From the middle of a sole to the world, in metres: x across, y up into her foot, -z to her toes.
static func foot_of(body: FriendBody, i: int) -> Transform3D:
	return body.sole_frame(i).affine_inverse()


## Where the middle of a foot has to be for the spot `on` of its sole, in layout units, to
## come down on `there`, with the skin `off` metres from it.
static func over(i: int, lay: Basis, on: Vector2, there: Vector3, off: float) -> Vector3:
	var sole: Footprint.Sole = Footprint.soles[i]
	var low := sole.under(on.x, on.y) if sole != null else 0.0
	if low == INF:
		low = 0.0
	return there + lay.y * off - lay * Vector3(on.x, low, on.y) * Kitchen.K


## A place on a sole, in layout units: `ahead` from 0 at her heel to 1 at the tips of her toes,
## `across` from -1 to 1.
static func spot(i: int, ahead: float, across := 0.0) -> Vector2:
	var sole: Footprint.Sole = Footprint.soles[i]
	if sole == null:
		return Vector2(across, lerpf(2.4, -2.4, ahead))
	var z := lerpf(sole.origin.y + sole.length * Footprint.Sole.CELL, sole.origin.y, ahead)
	var row := sole.across(z)
	return Vector2(lerpf(row.x, row.y, 0.5 + 0.5 * across), z)


## The deepest point under the front of her arch. Further back the strap of her leggings goes
## around it.
static func hollow(i: int) -> Vector2:
	var sole: Footprint.Sole = Footprint.soles[i]
	if sole == null:
		return Vector2.ZERO
	var best := Vector2.ZERO
	var most := -INF
	for step in 12:
		for side in 7:
			var on := spot(i, 0.5 + 0.01 * step, -0.24 + 0.08 * side)
			var high := INF
			for n in 5:
				var by := Vector2.ZERO if n == 4 else Vector2.RIGHT.rotated(n * PI / 2.0) * 0.12
				high = minf(high, sole.under(on.x + by.x, on.y + by.y))
			if high < INF and high > most:
				most = high
				best = on
	return best
