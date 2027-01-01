class_name Underfoot
extends RefCounted
## Her foot on you while she goes about her day and no scene is running: after a stomp, or
## while you stick to her sole. You lie where it caught you, with your head under it. Her foot
## keeps out of your eyes as in SolePress, until it has gone somewhere else.
##
## Her steps must not know what this adds to that foot, so it is given back before she thinks.

const HANGS := 0.12  # metres from her skin to your eyes while that foot is in the air
const SETTLES := 9.0  # metres a second, behind your closed eyes
const WIDE := 0.45  # layout units she sets that foot further out with you on it, as in Walkies
const OUT := 0.9  # and on its way past the other one
const GONE := 1.2  # metres from your eyes to her sole when it is no longer any matter
const LONGEST := 4.0  # seconds

var foot := -1
var sticks := false  # you go where it goes
var room := WIDE  # how much further out she sets it with you on it
var _press: SolePress
var _p: Player
var _f: Friend
var _true := Vector3.ZERO
var _put := Vector3.INF
var _lay := Basis.IDENTITY
var _wide := 0.0
var _aside := Vector3.ZERO  # and so far around her other leg
var _at := Vector3.INF  # your eyes, as that foot sees them
var _since := 0.0  # she has let go of you


func _init(player: Player, friend: Friend) -> void:
	_p = player
	_f = friend
	_press = SolePress.new(player, friend)


func begin(i: int, stuck := false) -> void:
	if foot >= 0 and foot != i:
		stop()
	foot = i
	sticks = stuck
	_since = 0.0
	_aside = Vector3.ZERO
	_at = Vector3.INF
	_f.in_your_face = true


func stop() -> void:
	if foot < 0:
		return
	give_back()
	_press.clear()
	_f.in_your_face = false
	foot = -1
	sticks = false
	_wide = 0.0


## The spot of her sole that belongs on your face: the pad of her big toe.
func spot() -> Vector2:
	return SoleRoll.under_toes(_f.body) * Vector2(1.0 if foot == 1 else -1.0, 1.0)


## Where the middle of that foot has to stand for it.
func over_you() -> Vector3:
	return SolePress.over(foot, Basis(Vector3.UP, _f.body.foot_yaw[foot]), spot(), _p.head(), 0.0) * Vector3(1, 0, 1)


## Her foot as her steps left it.
func give_back() -> void:
	if foot < 0 or _put == Vector3.INF:
		return
	var body := _f.body
	if body.feet[foot] == _put:
		body.feet[foot] = _true
	if body.foot_lay[foot] != null and (body.foot_lay[foot] as Basis).is_equal_approx(_lay):
		body.foot_lay[foot] = null
	_put = Vector3.INF


## Before she takes her pose.
func tick(dt: float, pressing: bool) -> void:
	if foot < 0:
		return
	var body := _f.body
	if body.foot_lay[foot] != null or _f.away or body.bed > 0.0 or _p.held:
		stop()  # a scene has taken that foot over
		return
	_since = 0.0 if pressing or sticks else _since + dt
	_true = body.feet[foot]
	var t: float = body.step[foot]
	var wide := room + (OUT * sin(PI * clampf(t / 0.86, 0.0, 1.0)) if t >= 0.0 else 0.0)
	_wide = lerpf(_wide, wide * float(sticks), minf(1.0, dt * 9.0))
	var there := body.foot_there(foot)
	there.origin += Basis(Vector3.UP, body.foot_yaw[foot]).x * (1.0 if foot == 1 else -1.0) * _wide * Kitchen.K
	_press.fresh()
	_press.put(foot, there)
	var feet := [foot]
	if sticks:
		there = _carry(there, dt)
		_press.put(foot, there)
		if body.step[1 - foot] >= 0.0:
			feet = [0, 1]
	_press.spare_you(Vector3.UP, 0.9, SolePress.EYES, feet)
	_press.send()
	_put = body.feet[foot]
	_lay = there.basis
	if _since > 0.0 and (_since > LONGEST or _clear()):
		stop()


## Where that foot goes with you on it: over the floor by your thickness, and around her other
## leg. You are fixed to it, so its place is yours.
func _carry(there: Transform3D, dt: float) -> Transform3D:
	var on := spot()
	var sole: Footprint.Sole = Footprint.soles[foot]
	var low := sole.under(on.x, on.y) if sole != null else 0.0
	var skin := there * (Vector3(on.x, low if low < INF else 0.0, on.y) * Kitchen.K)
	var free := skin.y - Walkies.LIES
	_p.go_with(there.basis, smoothstep(0.02, 0.45, free))
	var eyes := skin - there.basis.y * lerpf(0.02, HANGS, smoothstep(0.0, HANGS, free))
	var up := maxf(0.0, Walkies.LIES - eyes.y)
	eyes.y += up
	_aside = _aside.lerp(Vector3.ZERO, minf(1.0, dt * 6.0))
	var zones := []
	var frames := []
	for i in 6:
		if i % 2 != foot:
			var zone := _f.body.foot_zone(i)
			if zone != null and zone.done():
				zones.append(zone)
				frames.append(_f.body.zone_frame(i))
	if not zones.is_empty():
		# Always out to its own side, or you would flip over to the other side of her leg.
		var out := Basis(Vector3.UP, _f.body.foot_yaw[foot]).x * (1.0 if foot == 1 else -1.0)
		_aside += FootZone.beside(eyes + _aside, zones, frames, 0.0, 0.05, out) - eyes - _aside
	eyes += _aside
	_p.squashed = Walkies.LIES
	_p.velocity = Vector3.ZERO
	there.origin += _aside + Vector3.UP * up
	# As fast as it goes, and from where it caught you to that spot in a moment.
	var was := there * _at if _at != Vector3.INF else _p.head()
	eyes = was.lerp(eyes, minf(1.0, dt * 6.0)).move_toward(eyes, SETTLES * dt)
	_at = there.affine_inverse() * eyes
	_p.global_position += eyes - _p.head()
	return there


## Whether that foot is off you for good.
func _clear() -> bool:
	var now := _press.now(foot)
	return _press.skin_from(foot, now, _p.head(), Vector3.UP, 0.9, GONE) == INF and not Footprint.contains(_p.head() * Vector3(1, 0, 1), now.origin * Vector3(1, 0, 1), now.basis.get_euler().y, foot) \
		or now.origin.y > GONE + 2.4  # her toes hang down while it swings
