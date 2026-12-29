class_name SoleRoll
extends RefCounted
## She rolls you under her bare foot like a pencil, there and back, until you are under her heel
## or under her toes, and presses down. Under her heel it hurts twice as much. Under her toes it
## hurts less, but that is where she smells most.
##
## You lie across her foot for it. As something round between two plates you go half as far as
## her foot does, and all of you turns with it, your view as well.

const TURNS := 1.4  # seconds until you lie across
const PACE := 1.15  # radians a second that you turn: slow enough to see her skin go by
const SHORTEST := 1.2  # seconds for one stroke
const ROUND := 0.42  # metres; how thick you are. She turns you once at most and drags you the rest of the way
const PRESSES := 2.4
const HEEL := 0.13  # along her sole, from 0 at her heel to 1 at her toes
const TOES := 0.86
const LOOSE := 0.12  # metres between her sole and your eyes that she leaves you while you roll
const HURTS := {heel = 2.0, toes = 0.5}

var end := "heel"  # or toes
var on := Vector2.ZERO  # the spot of her sole over your eyes now
var foot := Transform3D()
var phase := ""  # across, rolls, presses, done
var share := 0.0  # of the pressing: how hard she does it
var hits := 0
var _press: SolePress
var _p: Player
var _f: Friend
var _game: Node3D
var _t := 0.0
var _slip := 0.0  # 0 you go half as far as her foot does, 1 you only spin
var _stops: Array[float] = []
var _from := 0.0
var _at := Vector3.ZERO  # your eyes on the floor
var _began := Vector3.ZERO
var _way := Vector3.FORWARD  # where your feet point before
var _to := Vector3.RIGHT  # and after
var _turned := 0.0
var _whole := 0.0
var _grips := 0.0
var _ends: Array[float] = []  # when each stroke is over


func _init(press: SolePress, game: Node3D) -> void:
	_press = press
	_game = game
	_p = game.player
	_f = game.friend


## `from` is how her foot lies on you now, with the spot `there` over your eyes. `where` is heel,
## toes, or nothing if she may choose.
func begin(from: Transform3D, there: Vector2, where := "", slip := 0.0) -> void:
	end = where if where in HURTS else ["heel", "toes"].pick_random()
	foot = from
	on = there
	_slip = slip
	_t = 0.0
	hits = 0
	_turned = 0.0
	phase = "across"
	var goal := SolePress.spot(1, HEEL if end == "heel" else TOES).y
	var far := goal - there.y
	# A run-up the other way, once back, and all the way.
	_stops = [there.y - far * 0.25, there.y + far * 0.5, there.y + far * 0.15, goal]
	_whole = 0.0
	var was := there.y
	for z in _stops:
		_whole += (z - was) * Kitchen.K / ROUND
		was = z
	# So much of that you really turn: once around, or not at all if it is no way to speak of.
	_grips = TAU / absf(_whole) if absf(_whole) > PI else 0.0
	_ends = []
	was = there.y
	var till := 0.0
	for z in _stops:
		till += maxf(SHORTEST, absf(z - was) * Kitchen.K / ROUND * _grips / PACE)
		_ends.append(till)
		was = z
	_began = _p.head()
	_way = -_p.prone_dir
	var side := foot.basis.x * Vector3(1, 0, 1)
	_to = side.normalized() * (1.0 if side.dot(_way) >= 0.0 else -1.0)


## Whether her foot has the room to do that: `free` says if it may lie there.
func fits(from: Transform3D, there: Vector2, where: String, free: Callable) -> bool:
	begin(from, there, where)
	var far := _stops[3] - there.y
	return free.call(from.origin - from.basis.z * far * (2.0 - _slip) * Kitchen.K)


## One tick of it. True once she has pressed down and let up again.
func tick(dt: float) -> bool:
	_t += dt
	match phase:
		"across":
			var t := clampf(_t / TURNS, 0.0, 1.0)
			_lay_across(smoothstep(0.0, 1.0, t))
			# Her foot rubs you round.
			var rub := sin(t * PI)
			_put(Basis(Vector3.UP, -0.14 * rub * signf(_way.cross(_to).y)), LOOSE * rub)
			_press.spare_you(Vector3.UP)
			if t >= 1.0:
				_next("rolls")
				_from = on.y
				_at = _p.head()
		"rolls":
			var n := 0
			while n < _stops.size() - 1 and _t >= _ends[n]:
				n += 1
			var since := _ends[n - 1] if n > 0 else 0.0
			var part := clampf((_t - since) / (_ends[n] - since), 0.0, 1.0)
			if n > 0:
				_from = _stops[n - 1]
			var was := on.y
			on.y = lerpf(_from, _stops[n], smoothstep(0.0, 1.0, part))
			var by := (on.y - was) * Kitchen.K
			on.x = lerpf(on.x, _middle(on.y), minf(1.0, dt * 5.0))
			# Your feet lie to the side of her foot, so toward her heel you turn one way.
			var back := foot.basis.z * Vector3(1, 0, 1)
			_p.global_position -= back * by * (1.0 - _slip)
			_turned += by / ROUND
			_spin(_turned * _grips)
			_put(Basis.IDENTITY, LOOSE * 0.4)
			_press.spare_you(Vector3.UP)
			_p.fx.set_layer("sides", 0.35 * sin(part * PI), Color(0.05, 0.0, 0.02))
			if int(_t / 0.6) != int((_t - dt) / 0.6):
				_game.sfx.play(["crawl", "slap", "rustle"].pick_random(), _p.head(), 0.0, randf_range(0.7, 0.95))
				for h in _p.hands:
					h.buzz(0.8, 0.12)
			if _t >= _ends[-1]:
				_spin(0.0)
				_p.fx.set_layer("sides", 0.0)
				_next("presses")
		"presses":
			var t := clampf(_t / PRESSES, 0.0, 1.0)
			share = smoothstep(0.0, 0.22, t) * (1.0 - smoothstep(0.75, 1.0, t))
			_p.squashed = lerpf(0.3, 0.17, share)
			_p.flattened = 0.0
			_put(Basis(Vector3.RIGHT, (0.05 if end == "heel" else -0.05) * share), 0.0)
			_f.body.toe_grip[1] = share if end == "toes" else 0.0
			_press.spare_you(Vector3.UP)
			_p.fx.set_layer("sole", 0.3 * share, Color(0.3, 0.0, 0.03))
			if end == "toes":
				_f.sniffed = 1.0 - smoothstep(0.7, 1.0, t)
			for when: float in [0.2, 0.42, 0.62]:
				if t >= when and (_t - dt) / PRESSES < when:
					hits += 1
					_hit(hits)
			if t >= 1.0:
				_next("done")
	return phase == "done"


func _next(to: String) -> void:
	phase = to
	_t = 0.0


## Whatever she does with her weight, `HURTS` says how much of it gets to you there.
func _hit(n: int) -> void:
	var much: float = HURTS[end]
	var why := "her heel, after rolling you there" if end == "heel" else "her toes, after rolling you there"
	_game.sfx.play("press" if n == 1 else "strain", _p.head(), 0.0, 0.7)
	_game.sfx.play("crack" if end == "heel" else "squelch", _p.head(), -3.0, randf_range(0.8, 0.95))
	for h in _p.hands:
		h.buzz(1.0, 0.4)
	for part: int in [BodyHealth.Part.THORAX, BodyHealth.Part.STOMACH, BodyHealth.Part.L_ARM + randi() % 4]:
		_p.health.damage(part, minf(7.0 * much, _p.health.hp[part] - 6.0), why)
	_p.marks.smear("dirt", minf(1.0, _p.marks.dirt + (0.06 if end == "heel" else 0.16) * _f.dirt))
	if end == "toes":
		_p.mind.hurt(4.0)


## The middle of her sole there. At her toes it is the middle of the big one: with your face
## between two of them there would be nothing to press on it.
func _middle(z: float) -> float:
	var sole: Footprint.Sole = Footprint.soles[1]
	if sole == null:
		return 0.0
	var row := sole.across(z)
	if row.y <= row.x:
		return on.x
	var toes := smoothstep(SolePress.spot(1, 0.7).y, SolePress.spot(1, 0.8).y, z)
	return lerpf((row.x + row.y) * 0.5, under_toes(_f.body).x, toes)


## The pad of her right big toe.
static func under_toes(body: FriendBody) -> Vector2:
	var on := SolePress.spot(1, TOES)
	var skin := body.sole_skin(1)
	if skin != null and Footprint.soles[1] != null:
		on.x = ((Footprint.soles[1] as Footprint.Sole).across(on.y).x + skin.cleft(on.y, -1.0)) * 0.5
	return on


func _put(turned: Basis, off: float) -> void:
	var lay := foot.basis * turned
	var at := SolePress.over(1, lay, on, _p.head(), off)
	at.y = maxf(at.y, _f.body.lying_height(1, lay) + 0.02)
	_press.put(1, Transform3D(lay, at))


## Turns the rest of you around your head, and your view with it.
func _lay_across(t: float) -> void:
	var angle := _way.signed_angle_to(_to, Vector3.UP) * t
	var eyes := _p.head()
	_p.prone_dir = -_way.rotated(Vector3.UP, angle)
	_p.spin = Basis(Vector3.UP, angle)
	_p._tilt()
	_p.global_position += (eyes - _p.head()) * Vector3(1, 0, 1)
	if t >= 1.0:
		# From here on it is simply where you look.
		_p.spin = Basis.IDENTITY
		var pivot := _p._eyes()
		_p.origin.rotate_y(angle)
		var shift := pivot - _p._eyes()
		_p.origin.position += Vector3(shift.x, 0, shift.z)
		_p._tilt()


## You turn the way her sole drags your upper side.
func _spin(angle: float) -> void:
	var by := angle * signf(_to.dot(foot.basis.x))
	_p.spin = Basis(_to, -by) if by != 0.0 else Basis.IDENTITY
	_press.turn = by
	_p._tilt()


## Afterwards her foot still lies there: scenes go on from this.
func lies() -> Transform3D:
	var at := SolePress.over(1, foot.basis, on, _p.head() * Vector3(1, 0, 1), 0.0)
	at.y = maxf(at.y, 0.02)
	return Transform3D(foot.basis, at)


func stop() -> void:
	_p.spin = Basis.IDENTITY
	_press.turn = 0.0
	_f.sniffed = 0.0
	for layer: String in ["sides", "sole"]:
		_p.fx.set_layer(layer, 0.0)
