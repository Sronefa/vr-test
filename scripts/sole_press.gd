class_name SolePress
extends RefCounted
## Her bare sole right on you. Her skin gives way to your head, your hands and your body as
## something soft does, and closes around them: shaders/sole_give.gdshaderinc bends it. A scene
## moves the foot, tells this every tick which way her skin has to go, and calls send().

const EYES := 0.008  # metres from your eyes to her skin, from the one that is nearer to it
const APART := Player.EYE + 0.002  # half the way from one eye to the other, at most
const HAND := 0.12
const BODY := 0.2
const DEEP := 0.75  # how far her sole may be past you before it is bent
const MOST := 8
const AROUND := 9.0  # metres from the middle of her foot to where its skin may still be on your face
# The same as in the shader.
const FLAT := 0.22
const SLOPE := 1.5
const ROUND := 0.12
const SOFT := 0.1
const AS_EYES := 0.08
const EYES_FLAT := 0.46
const EYES_SOFT := 0.008
const CLOSE := Vector3(1.0, 0.45, 0.95)  # how far around them her flesh closes over your face, and from which distance

var at := PackedVector4Array()
var way := PackedVector4Array()
var sag_at := Vector4.ZERO
var sag_way := Vector4(0, 1, 0, 1)
var pinch_at := Vector4.ZERO
var pinch_way := Vector4(1, 0, 0, 1)
var close := CLOSE
var glow := Vector4.ZERO  # a light under her sole, in metres, and how far it reaches
var _p: Player
var _f: Friend


func _init(player: Player, friend: Friend) -> void:
	_p = player
	_f = friend


## Starts over, once a tick.
func fresh() -> void:
	at.clear()
	way.clear()
	sag_at = Vector4.ZERO
	pinch_at = Vector4.ZERO


## Her skin stays `far` metres from there, by going along `to`.
func spare(there: Vector3, far: float, to: Vector3, deep := DEEP) -> void:
	if at.size() < MOST:
		at.append(Vector4(there.x, there.y, there.z, far))
		way.append(Vector4(to.x, to.y, to.z, deep))


## Both your eyes, after everything else. With your head tilted one of them is closer to her skin than its middle.
func spare_eyes(to: Vector3, deep := DEEP, far := EYES) -> void:
	spare(_p.camera.global_position, far + APART * absf(_p.camera.global_basis.x.normalized().dot(to)), to, deep)


## All of you: your hands, and your trunk and knees if you lie under it. Your eyes come
## last, so that nothing else moves her skin once it keeps off them.
func spare_you(to: Vector3, deep := DEEP, eyes := EYES, body := true) -> void:
	for h in _p.hands:
		spare(h.global_position, HAND, to, deep)
	if body:
		var parts := _p.body_points()
		spare((parts[BodyHealth.Part.THORAX] as PackedVector3Array)[0], BODY, to, deep)
		spare((parts[BodyHealth.Part.STOMACH] as PackedVector3Array)[-1], BODY, to, deep)
		var knees := ((parts[BodyHealth.Part.L_LEG] as PackedVector3Array)[1] + (parts[BodyHealth.Part.R_LEG] as PackedVector3Array)[1]) / 2.0
		spare(knees, BODY, to, deep)
	spare_eyes(to, deep, eyes)


## Her sole bulges out against `to` there: that is her weight, or a hollow that goes flat.
func sag(there: Vector3, much: float, to: Vector3, wide: float) -> void:
	sag_at = Vector4(there.x, there.y, there.z, much)
	sag_way = Vector4(to.x, to.y, to.z, wide)


## Two toes close from both sides of that place, or spread if `much` is negative. `axis` leads
## from one to the other.
func pinch(there: Vector3, much: float, axis: Vector3, wide: float) -> void:
	pinch_at = Vector4(there.x, there.y, there.z, much)
	pinch_way = Vector4(axis.x, axis.y, axis.z, wide)


func send() -> void:
	if _f.body.rig == null:
		return
	# The camera has to draw what is that close.
	for i in 2:
		if foot_of(_f.body, i).origin.distance_to(_p.head()) < AROUND and not at.is_empty():
			_p.skin_near(EYES)
	var there := at.duplicate()
	var ways := way.duplicate()
	there.resize(MOST)
	ways.resize(MOST)
	_f.body.rig._look.give({give_at = there, give_way = ways, sag_at = sag_at, sag_way = sag_way, pinch_at = pinch_at, pinch_way = pinch_way, give_glow = glow, give_close = close})


func clear() -> void:
	fresh()
	close = CLOSE
	glow = Vector4.ZERO
	if _f.body.rig != null:
		_f.body.rig._look.give({})


# --- The same sums as in the shader ---------------------------------------

static func _v(v: Vector4) -> Vector3:
	return Vector3(v.x, v.y, v.z)


## Where a point of her skin goes.
func bent(p: Vector3) -> Vector3:
	if pinch_at.w != 0.0:
		var d := p - _v(pinch_at)
		var u := d.dot(_v(pinch_way))
		p -= _v(pinch_way) * signf(u) * minf(absf(u) * 0.96, pinch_at.w) * (1.0 - smoothstep(0.4 * pinch_way.w, pinch_way.w, d.length()))
	if sag_at.w != 0.0:
		var d := p - _v(sag_at)
		var a := d.dot(_v(sag_way))
		p -= _v(sag_way) * sag_at.w * (1.0 - smoothstep(0.0, sag_way.w, (d - a * _v(sag_way)).length())) * (1.0 - smoothstep(0.3 * sag_way.w, sag_way.w, a))
	for i in at.size():
		var to := _v(way[i])
		var d := p - _v(at[i])
		var a := d.dot(to)
		if a < -way[i].w:
			continue
		var eyes := at[i].w < AS_EYES
		var aside := (d - a * to).length()
		var s := maxf(0.0, aside - (EYES_FLAT if eyes else FLAT))
		var h := at[i].w - SLOPE * (sqrt(s * s + ROUND * ROUND) - ROUND)
		if eyes and a > h:
			var shut := (1.0 - smoothstep(EYES_FLAT, close.x, aside)) * (1.0 - smoothstep(close.y, close.z, a - h))
			p -= to * (a - h) * shut
			a -= (a - h) * shut
		var soft := EYES_SOFT if eyes else SOFT
		var x := maxf(0.0, soft - absf(a - h)) / soft
		p += to * (maxf(a, h) + x * x * soft * 0.25 - a)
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
		var a := bent(foot * (skin[t] * Kitchen.K))
		var b := bent(foot * (skin[t + 1] * Kitchen.K))
		var c := bent(foot * (skin[t + 2] * Kitchen.K))
		out = minf(out, eyes.distance_to(_closest(eyes, a, b, c)))
	return out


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
