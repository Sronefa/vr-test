class_name StuckTricks
extends RefCounted
## You stick to her right foot while she lives her life, and she has no idea: to her wet sole,
## in her flip-flop, as a pebble in her slipper, on her foot file, as a splinter in her heel,
## under the plaster on her blister, or in the cream she sleeps in. You swing with every step,
## and your hands can still pull and scratch.


static func all(game: Node3D) -> Array[Trick]:
	return [WetFloor.new(game), FlipFlop.new(game), Pebble.new(game), FootFile.new(game), Splinter.new(game), Plaster.new(game), NightCream.new(game)]


# --- What they share ------------------------------------------------------

## The way you swing under a walking foot is the one from Walkies, only without a thread.
class Ride extends Walkies:
	var landed := Callable()

	func _init(trick: SoleTricks.OnYou) -> void:
		super(null, trick._game)
		press = trick.press
		way = "toe"
		sticks = true

	func take() -> void:
		_true = _f.body.feet[1] * Vector3(1, 0, 1)
		_f.body.feet[1] = _true
		_f.body.feet[0].y = 0.0
		_f.body.foot_lay = [null, null]
		_f.body.foot_yaw = [_f.body.yaw, _f.body.yaw]
		_yaw = _f.body.yaw
		_from = _p.head()
		_t = TIES + 1.3
		_down = true
		_measure()

	## Where her walk wants that foot, without what is added to it.
	func give_back() -> void:
		_f.body.feet[1] = _true
		_f.body.foot_lay[1] = null

	## The foot as she walks on it, tilted the way a foot is. `up` is what lies under it.
	func goes_on(dt: float, up := 0.0, more := 0.0) -> Transform3D:
		_t += dt
		_true = _f.body.feet[1]
		_roll = lerpf(_roll, _tilts() + more, minf(1.0, dt * 14.0))
		_keep_wide(true, dt)
		var flat := Basis(Vector3.UP, _f.body.foot_yaw[1])
		var lay := flat * Basis(Vector3.RIGHT, -_roll)
		var pivot := Vector3(0, 0, SoleRoll.under_toes(_f.body).y if _roll > 0.0 else 1.6) * Kitchen.K
		return Transform3D(lay, _true + flat * pivot - lay * pivot + Vector3.UP * (0.02 + up) + flat.x * _wide * Kitchen.K)

	func _step_on(_at_foot: Transform3D) -> void:
		steps += 1
		landed.call()


class Stuck extends SoleTricks.OnYou:
	const TREADS := 2.0
	const STROLLS := Walkies.SPEED
	const HIDES := 45.0  # layout units; what she suddenly wears must not appear before your eyes
	const SITS := Vector3(-23, 0, -12)  # layout units, with the open floor of the kitchen before her
	const DRAWN_UP := 8.4
	const DOWN := 2.4
	const LAPS := 1.8

	var _ride: Ride
	var _places: Array = []  # layout units, where she goes with you
	var _rest := 0.0
	var _homeward := false  # on her way to where she sits down
	var _carried := Vector3.ZERO  # where your eyes are on that foot, as it takes you along
	var _carried_at := -9
	var _line := 0.0
	var _talk := ""  # what she says on the way
	var _limp := 0.0
	var _sits := 0.0  # how far she sits on the floor
	var _across := 0.0  # and how far that foot is in her lap
	var _props: Array[Node3D] = []
	var _tool: Node3D
	var _was_up := false

	func begin(her: Friend) -> void:
		super(her)
		way = ""
		_ride = null
		_rest = 0.0
		_homeward = false
		_line = 4.0
		_limp = 0.0
		_sits = 0.0
		_across = 0.0
		_count = 0

	func stop(her: Friend) -> void:
		if _ride != null:
			_ride.give_back()
			_ride = null
		var sat := _sits > 0.1
		super(her)
		her.body.lounge = 0.0
		her.body.bow = 0.0
		her.body.lean_on = null
		her.body.grasp = null
		her.body.crossed = [0.0, 0.0]
		her.body.toe_grip = [0.0, 0.0]
		_sits = 0.0
		if sat:
			her._place_at(her.body.ground, her.body.yaw)
		_game.sfx.muffle(0.0)
		for layer: String in ["shadow", "sides"]:
			_p.fx.set_layer(layer, 0.0)
		for n in _props:
			n.queue_free()
		_props.clear()
		_tool = null

	func _keep(n: Node3D) -> Node3D:
		_game.add_child(n)
		_props.append(n)
		return n

	func _is_near(far := 45.0) -> bool:
		return _in_reach() and _p.global_position.distance_to(_f.body.ground) < far * _k and Kitchen._between_walls(_p.global_position) == Kitchen._between_walls(_f.body.ground)

	## You don't see her feet right now.
	func _unseen() -> bool:
		var to := _f.body.ground - _p.head()
		return to.length() > HIDES * _k or to.normalized().dot(-_p.camera.global_basis.z) < 0.5

	# Getting you

	func comes(dt: float) -> bool:
		_f._walk(dt, 6.6 * _k)
		_f.body.look_at_point = _f.body.ground + (_f._forward() * 30.0 + Vector3(0, 12, 0)) * _k
		if not _f._path.is_empty():
			_t = 0.0
			return false
		if not _still_there():
			return true
		if _lines_up(dt) and _t > 0.5:
			_go("treads")
		return _t > 9.0

	func treads(_dt2: float) -> bool:
		_f.body.look_at_point = _f.body.ground + (_f._forward() * 30.0 + Vector3(0, 13, 0)) * _k
		if _tread(TREADS):
			if _holds:
				_f.body.jolt(1, 0.3)
				_dirty()
				_lands()
			_go("settles")
		return false

	## What the first contact does.
	func _lands() -> void:
		_creak(0.3)

	func settles(_dt2: float) -> bool:
		if _holds:
			press.spare_you(Vector3.UP)
		if not _settle(0.9):
			return false
		if not _holds:
			return true  # you got away
		_set_off()
		return false

	## From here on you go where that foot goes.
	func _set_off() -> void:
		press.put(1, _foot)
		_ride = Ride.new(self)
		_ride.landed = _landed
		_ride.take()
		_p.active = true
		_p.collision_mask = 0
		_go("walks")

	func _landed() -> void:
		_count += 1

	# On the way

	## Along her places. True when there is none left.
	func _wanders(dt: float, stops := 1.6) -> bool:
		var body := _f.body
		_f._grace = 2.0
		_line -= dt
		if _talk != "" and _line <= 0.0 and _f.quiet(0.5):
			_line = randf_range(8.0, 13.0)
			_say(_talk)
		if _f._path.is_empty():
			_rest -= dt
			_f._walk(dt * Walkies.PACE, 0.0)
			if _rest > 0.0:
				return false
			if _places.is_empty():
				return _f._swing_foot < 0
			_f._path = _f.kitchen.path(body.ground, _places.pop_front() * _k)
			_rest = stops
		body.look_at_point = body.ground + (_f._forward() * 30.0 + Vector3(0, 12, 0)) * _k
		_f._walk(dt * Walkies.PACE, STROLLS * _k)
		return false

	## Another round through the room you are in, `n` places long.
	func _round(n: int) -> void:
		var here := _f.body.ground / _k
		var near := Kitchen.SPOTS.map(func(s: Dictionary) -> Vector3: return s.pos)
		near = near.filter(func(p: Vector3) -> bool: return p.distance_to(here) > 14.0)
		near.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_to(here) < b.distance_to(here))
		near = near.slice(0, 5)
		near.shuffle()
		_places.append_array(near.slice(0, n))

	## You hang under that sole. Call it after her walk.
	func _hangs_on(dt: float, up := 0.0) -> void:
		var foot := _ride.goes_on(dt, up, _limp)
		press.put(1, foot)
		_foot = foot
		_ride._under(_skin(foot), foot, dt)
		press.spare_you(Vector3.UP, 0.9, SolePress.EYES, [0, 1] if _f.body.step[0] >= 0.0 else [1])

	## The spot on her sole where you are, in the world.
	func _skin(foot: Transform3D, off := 0.0) -> Vector3:
		return foot * (Vector3(_on.x, _low(_on), _on.y) * _k - Vector3(0, off, 0))

	func _low(on: Vector2) -> float:
		var sole: Footprint.Sole = Footprint.soles[1]
		var low := sole.under(on.x, on.y) if sole != null else 0.0
		return low if low < INF else 0.0

	func _in_the_air() -> bool:
		return _f.body.step[1] >= 0.0 and _f.body.step[1] < 0.8

	## 0 to 1: how hard you work with your hands.
	func _works() -> float:
		return clampf((maxf(_p.hand_speed(), _p.struggle_speed() * 0.6) - 0.7) / 1.3, 0.0, 1.0)

	func _eyes(at: Vector3) -> void:
		_p.global_position += at - _p.head()

	## Off that foot, which goes on without you.
	func _falls_off() -> void:
		_let_you()
		_p.velocity = Vector3.ZERO
		_f._grace = 4.0
		_buzz(0.6, 0.2)
		_game.sfx.play("foot_peel", _p.head(), 0.0, 1.1)

	## Without you to her next place, and then it is over.
	func alone(dt: float) -> bool:
		if _ride != null:
			_ride.give_back()
			_ride = null
			_f._path.clear()
			_places = [_f.body.ground / _k + _f._forward() * 16.0]
			_rest = 0.3
		if not _holds and not _p.is_pinned and not _p.held and _p.global_position.y < 3.0:
			for i in 2:
				var foot := SolePress.foot_of(_f.body, i)
				if foot.origin.y < 3.0:
					Footprint.keep_out(_p, foot, i, dt)
		return _wanders(dt, 0.2) or _t > 9.0

	## She has come to a stop, and her foot comes up from you.
	func leaves(_dt2: float) -> bool:
		return _leave()

	## Flat, for good.
	func flat(_dt2: float) -> bool:
		press.put(1, _foot)
		press.spare_you(Vector3.UP, 0.9)
		_f.body.ground = _ground + _right() * 1.2 * _k * smoothstep(0.0, 2.0, _t)
		_crush(clampf(_t / 2.6, 0.0, 1.0), _cause())
		return _t > 5.0

	func _cause() -> String:
		return "stuck to her sole"

	# Sitting on the floor with that foot in her lap

	func _towards() -> Vector3:
		return _f._forward()

	## As in Teasing.leg(): that foot lies across her other thigh with the sole turned to her hand.
	func _lap(i: int, up: float) -> Transform3D:
		var body := _f.body
		var fwd := _towards()
		var out := _right() * (1.0 if i == 1 else -1.0)
		var on_floor := Basis(Vector3.UP, body.yaw + PI / 2.0) * Basis(Vector3.BACK, -0.16) * Basis(Vector3.RIGHT, 0.3 if i == 1 else -0.3) * Basis(Vector3.BACK, Vector3.LEFT, Vector3.DOWN)
		var long: float = (body.rig.leg[0] + body.rig.leg[1]) * 0.995 if body.rig != null else 13.0
		var down := body.ground * Vector3(1, 0, 1) + (fwd * long + out * 2.4) * _k
		down.y = body.lying_height(i, on_floor) + 0.02
		var turn := Teasing.TURNED if i == 1 else -Teasing.TURNED
		var toes := (out.rotated(Vector3.UP, turn) + Vector3.UP * 0.12).normalized()
		var into := -fwd.rotated(Vector3.UP, turn)
		into = (into - toes * into.dot(toes)).normalized()
		var over := Basis(into.cross(-toes), into, -toes)
		var ankle := body.ground * Vector3(1, 0, 1) + (fwd * Teasing.ACROSS.z - out * Teasing.ACROSS.x + Vector3.UP * Teasing.ACROSS.y) * _k
		var at := ankle - over * Vector3(0, FriendBody.ANKLE, 1.1) * _k
		var lay := Basis(on_floor.get_rotation_quaternion().slerp(over.get_rotation_quaternion(), smoothstep(0.0, 0.9, up)))
		return Transform3D(lay, down.lerp(at, up) + (Vector3.UP * 2.2 + out * 1.0) * sin(up * PI) * _k)

	## Walks to where she can sit. True when she stands there.
	func _to_seat(dt: float) -> bool:
		if not _homeward:
			# Straight there, wherever else she wanted to go.
			_homeward = true
			_places.clear()
			_f._path.clear()
			_rest = 0.0
		if _f._path.is_empty() and _f.body.ground.distance_to(SITS * _k) > 4.0 * _k and _places.is_empty() and _rest <= 0.0:
			_places = [SITS]
		if not _wanders(dt, 0.4):
			return false
		var at := SITS * _k + Vector3(20, 0, 0) * _k
		_f._face(at, dt)
		return _f._facing(at) and _f._swing_foot < 0

	## Down on the floor, both feet before her.
	func _sit_down() -> bool:
		var body := _f.body
		var t := smoothstep(0.0, 1.0, _t / DOWN)
		_sits = t
		_f._speed = 0.0
		body.lounge = t
		body.ground = _ground
		body.look_at_point = body.ground + (_towards() * 9.0 + Vector3(0, 5.0, 0)) * _k
		for i in 2:
			var out := smoothstep(0.0, 1.0, clampf((t - 0.3 * i) / 0.7, 0.0, 1.0))
			var home := body.ground * Vector3(1, 0, 1) + (_towards() * DRAWN_UP + _right() * (1.9 if i == 1 else -1.9)) * _k
			press.put(i, Transform3D(_from[i].basis.orthonormalized().slerp(Basis(Vector3.UP, body.yaw), out), _from[i].origin.lerp(home, out) + Vector3.UP * sin(out * PI) * 1.2 * _k))
		return _t > DOWN + 0.2

	## That foot into her lap, or down again with `up` from 1 to 0.
	func _hold_lap(up: float) -> void:
		var body := _f.body
		_across = up
		body.lounge = 1.0
		body.ground = _ground
		body.crossed = [0.0, smoothstep(0.0, 0.7, up)]
		body.bow = lerpf(0.0, Teasing.BENT, smoothstep(0.2, 1.0, up))
		for i in 2:
			press.put(i, _from[i].interpolate_with(_lap(i, up * float(i == 1)), smoothstep(0.0, 0.6, up)) if phase == "crosses" else _lap(i, up * float(i == 1)))
		_foot = press.now(1)
		if up > 0.5:
			body.look_at_point = _skin(_foot)
			body.lean_on = _foot * (Vector3(0, 1.0, 2.3) * _k) + Vector3.UP * 0.9 * _k

	## Upright, held against that sole and turned with it.
	func _stand_you_up() -> void:
		var eyes := _p.head()
		_p.held = true
		_p.squashed = INF
		_p._set_prone(false, _p.facing())
		_p.trampled = false
		_p._apply_shape()
		_p._blink = maxf(_p._blink, 1.0)
		_p._tilt()
		_p.origin.position.y = _p.lift  # at once, or your view creeps up into her skin
		_eyes(eyes)

	## `off` metres before her sole, which stays out of your eyes.
	func _at_sole(off: float) -> void:
		var foot := press.now(1)
		# You go along with that foot, and only drift over its skin.
		var frame := Engine.get_physics_frames()
		var eyes := _p.head() if _carried_at < frame - 1 else foot * _carried
		_eyes(eyes.move_toward(_skin(foot, off), 9.0 * _dt))
		_carried = foot.affine_inverse() * _p.head()
		_carried_at = frame
		_p.skin_near(off * 0.8)
		press.spare_eyes(foot.basis.y, 0.6, SolePress.EYES, [1])
		press.spare_between(_p.head(), foot.basis.y)

	func gets_up(_dt2: float) -> bool:
		const UP := 2.2
		var body := _f.body
		if _t <= _dt:
			body.lean_on = null
			body.reach_point = null
			body.grasp = null
		var t := smoothstep(0.0, 1.0, _t / UP)
		_sits = 1.0 - t
		_across = maxf(0.0, 1.0 - _t / 0.8)
		body.lounge = 1.0 - t
		body.bow = Teasing.BENT * (1.0 - smoothstep(0.0, 0.6, t))
		body.crossed = [0.0, _across]
		body.ground = _ground
		body.look_at_point = body.ground + (_towards() * 20.0 + Vector3(0, 12, 0)) * _k
		for i in 2:
			var drawn := Transform3D(Basis(Vector3.UP, body.yaw), body.ground * Vector3(1, 0, 1) + (_towards() * DRAWN_UP + _right() * (1.9 if i == 1 else -1.9)) * _k)
			var home := Transform3D(drawn.basis, drawn.origin - _towards() * DRAWN_UP * _k)
			var half := clampf(_t / 1.1, 0.0, 1.0)
			press.swing(i, _from[i] if half < 1.0 else drawn, drawn if half < 1.0 else home, half if half < 1.0 else clampf((_t - 1.1) / 1.1, 0.0, 1.0), 0.6 * _k)
		return _t > UP + 0.2

	## Down to the floor beside her, at the end of what she holds. True once you lie there.
	func _put_down(from: Vector3, t: float) -> bool:
		var to := _ground * Vector3(1, 0, 1) + (_towards() * 6.0 + _right() * 7.5) * _k + Vector3.UP * (_p.head().y - _p.global_position.y + 0.06)
		var at := from.lerp(to, smoothstep(0.0, 1.0, t))
		_eyes(at)
		return t >= 1.0


# --- The wet floor --------------------------------------------------------

## Fresh out of the shower. Her wet sole peels you up and presses you down again, a bit flatter
## in every footprint.
class WetFloor extends Stuck:
	const SPLATS := 18
	const PEELS := 4.5  # seconds of pulling, while her foot is up
	const CAUSE := "flat under her wet sole"
	const BREAKS := {5: BodyHealth.Part.L_ARM, 9: BodyHealth.Part.R_LEG, 13: BodyHealth.Part.R_ARM, 16: BodyHealth.Part.THORAX}

	func _init(game: Node3D) -> void:
		super(game)
		id = "wetfloor"

	func _cause() -> String:
		return CAUSE

	func _fits() -> bool:
		return _is_near() and Kitchen._between_walls(_p.global_position) == -1

	func begin(her: Friend) -> void:
		super(her)
		_on = SolePress.spot(1, 0.6)
		_talk = "wet walks"
		_say("wet comes")
		_go("comes" if _approach() else "nowhere")

	func nowhere(_dt2: float) -> bool:
		return true

	func _lands() -> void:
		_game.sfx.play("squelch", _p.head(), 0.0, 0.8)
		_hurt(BodyHealth.Part.THORAX, 6.0, CAUSE)
		_print()

	func _set_off() -> void:
		super()
		_ride.hangs = 0.4
		_round(4)
		_game.hint("You stick to her wet sole.\nPull yourself off while her foot is up.", 6.0)

	## Two shining rounds where her heel and the ball of her foot were.
	func _print() -> void:
		var at := press.now(1)
		var both := Node3D.new()
		var wet := Toon.mat(Color("bfe3f2"))
		for z: Array in [[-1.0, 0.85], [1.45, 0.62]]:
			var disc := Toon.cylinder(z[1] * _k, 0.02, wet)
			disc.position = Vector3(0, 0.012, z[0] * _k)
			both.add_child(disc)
		_keep(both)
		both.transform = Transform3D(Basis(Vector3.UP, _f.body.foot_yaw[1]), at.origin * Vector3(1, 0, 1))
		if _props.size() > 9:
			_props.pop_front().queue_free()

	func _landed() -> void:
		super()
		var share := clampf(float(_count) / SPLATS, 0.0, 1.0)
		_f.body.jolt(1, 0.4)
		_game.sfx.play("squelch", _p.head(), 0.0, Sfx.vary(0.7, 0.9))
		_print()
		_buzz(1.0, 0.3)
		_p.flattened = 0.75 * share
		_p.mind.hurt(1.5)
		_hurt([BodyHealth.Part.THORAX, BodyHealth.Part.STOMACH, BodyHealth.Part.L_ARM, BodyHealth.Part.R_LEG].pick_random(), 3.0 + 5.0 * share, CAUSE)
		_hurt(BodyHealth.Part.HEAD, 1.0, CAUSE)
		if BREAKS.has(_count):
			_snap(BREAKS[_count], CAUSE)
		elif _count % 3 == 0:
			_creak(share)

	func walks(dt: float) -> bool:
		_ride.give_back()
		if _wanders(dt, 0.8):
			_round(3)
		_hangs_on(dt)
		var up := _in_the_air()
		if up and not _was_up:
			_game.sfx.play("foot_peel", _p.head(), -2.0, Sfx.vary(0.85, 1.0))
		_was_up = up
		if up:
			_free += dt * _works() / PEELS
			_buzz(0.5 * _works(), 0.03)
		if _free >= 1.0 and _f.body.step[1] > 0.3 and _f.body.step[1] < 0.5:
			_falls_off()
			_p.flattened = 0.0
			_say("wet off")
			_go("alone")
		elif _count >= SPLATS and _f.body.step[1] < 0.0 and _f._swing_foot < 0:
			_say("wet flat")
			_foot = Transform3D(Basis(Vector3.UP, _f.body.foot_yaw[1]), _ride._true + Vector3.UP * 0.02)
			_go("flat")
		return false


# --- Something she wears --------------------------------------------------

## A sandal or a slipper hangs from her toes. As she steps back without looking, its open end
## slides in under you.
class Slipper extends Stuck:
	const THICK := 0.1  # layout units
	const BACK := 1.5  # seconds for that step
	const AHEAD := 5.2  # layout units she stands away from you before it
	const OPENS := 0.3  # radians

	var _worn: Array[Node3D] = []  # stays where she leaves it, until you look away
	var _open := 0.03
	var _raise := 0.0  # metres from its sole to hers, at her toes
	var _shut := 0.034  # radians that it stays open with you in there
	var _lean := 0.0
	var _seat := Transform3D()  # the top of its sole
	var _gone := false
	var _on_seat := Vector2.ZERO
	var _back_to := Vector3.ZERO

	func _build(_i: int) -> Node3D:
		return Node3D.new()

	func watch(her: Friend, dt: float) -> void:
		if not _worn.is_empty() and _p.head().distance_to(_worn[0].global_position) > 12.0 * _k and _out_of_view(_worn[0].global_position):
			_throw_away()
		super(her, dt)

	func _out_of_view(at: Vector3) -> bool:
		return (at - _p.head()).normalized().dot(-_p.camera.global_basis.z) < 0.3

	func _throw_away() -> void:
		for n in _worn:
			if is_instance_valid(n):
				n.queue_free()
		_worn.clear()

	## Its sole seen from above: hers with a rim around it.
	func _outline(i: int, rim: float, y: float) -> PackedVector3Array:
		var sole: Footprint.Sole = Footprint.soles[i]
		var ring := PackedVector3Array()
		const N := 14
		var front := sole.origin.y if sole != null else -2.4
		var back := front + (sole.length * Footprint.Sole.CELL if sole != null else 4.8)
		for side in 2:
			for n in N:
				var t := float(n) / (N - 1)
				var a := lerpf(-1.0, 1.0, t if side == 0 else 1.0 - t)
				var z := lerpf(front - rim, back + rim, 0.5 + 0.5 * sin(a * PI / 2.0))
				var at := clampf(z, front + 0.35, back - 0.35)
				var row := _row(sole, at)
				var ends := 1.0 - pow(clampf(absf(z - at) / (0.35 + rim), 0.0, 1.0), 2.2)
				var mid := (row.x + row.y) * 0.5
				var half := (row.y - row.x) * 0.5 + rim
				ring.append(Vector3(mid + (1.0 if side == 0 else -1.0) * half * sqrt(maxf(ends, 0.0)), y, z) * _k)
		return ring

	## As wide as the widest nearby, so that the edge is smooth.
	func _row(sole: Footprint.Sole, z: float) -> Vector2:
		if sole == null:
			return Vector2(-0.9, 0.9)
		var row := sole.across(z)
		for n in 5:
			var more := sole.across(z + (n - 2) * 0.15)
			row = Vector2(minf(row.x, more.x), maxf(row.y, more.y))
		return row

	func _slab(i: int, top: Material, side: Material) -> Node3D:
		var out := Node3D.new()
		var rings: Array[PackedVector3Array] = [_outline(i, 0.1, -THICK), _outline(i, 0.16, -THICK * 0.5), _outline(i, 0.14, -0.004)]
		out.add_child(Toon.loft(rings, side))
		var face: Array[PackedVector3Array] = []
		for share: float in [1.0, 0.5, 0.02]:
			face.append(_shrunk(_outline(i, 0.14, 0.0), share))
		out.add_child(Toon.loft(face, top))
		var under: Array[PackedVector3Array] = []
		for share: float in [0.02, 1.0]:
			under.append(_shrunk(_outline(i, 0.1, -THICK), share))
		out.add_child(Toon.loft(under, side))
		return out

	func _shrunk(ring: PackedVector3Array, share: float) -> PackedVector3Array:
		var mid := Vector3.ZERO
		for p in ring:
			mid += p / ring.size()
		var out := PackedVector3Array()
		for p in ring:
			out.append(mid + (p - mid) * share)
		return out

	## How high her foot is there, in layout units.
	func _top(i: int, z: float) -> float:
		var high := 0.5
		for p in _f.body.foot_skin[i]:
			if absf(p.z - z) < 0.22:
				high = maxf(high, p.y)
		return minf(high, 2.2)

	func begin(her: Friend) -> void:
		super(her)
		_throw_away()
		for i in 2:
			var n := _build(i)
			_game.add_child(n)
			_worn.append(n)
		_open = _shut
		_lean = 0.0
		_gone = false
		_out = INF
		_tried = 0.0
		_other = null
		_on_seat = _on
		if not her.posed.is_connected(_wear):
			her.posed.connect(_wear)
		_go("comes" if _find_back() else "nowhere")

	func nowhere(_dt2: float) -> bool:
		_throw_away()
		return true

	func stop(her: Friend) -> void:
		if her.posed.is_connected(_wear):
			her.posed.disconnect(_wear)
		super(her)

	## Where it is once she has her pose. Before you are in it, it sits on her foot as it should.
	func _wear() -> void:
		if _gone or _worn.is_empty():
			return
		for i in 2:
			if i == 1 and phase not in ["comes", "turns"]:
				_worn[1].global_transform = _seat
				continue
			var foot := SolePress.foot_of(_f.body, i)
			_worn[i].global_transform = foot

	## In front of you with her back to you, and room to step back.
	func _find_back() -> bool:
		_aim = _p.global_position * Vector3(1, 0, 1)
		_stand = Vector3.INF
		for n in 24:
			var yaw := n * TAU / 24.0
			var lay := Basis(Vector3.UP, yaw)
			var foot := _aim - lay * Vector3(_on.x, 0, _on.y) * _k
			var ends := foot - lay.x * 1.9 * _k
			var from := ends - lay.z * AHEAD * _k
			if from.distance_to(_f.body.ground) < _stand.distance_to(_f.body.ground) and _f.kitchen.can_stand(from) and _f.kitchen.can_stand(ends) \
					and Kitchen._between_walls(from) == Kitchen._between_walls(_aim) and _clear(foot, lay):
				_stand = from
				_back_to = foot
		if _stand == Vector3.INF:
			return false
		_f._path = _f.kitchen.path(_f.body.ground, _stand)
		return true

	func comes(dt: float) -> bool:
		_f._walk(dt, 6.6 * _k)
		_f.body.look_at_point = _f.body.ground + (_f._forward() * 30.0 + Vector3(0, 12, 0)) * _k
		if _f._path.is_empty():
			_go("turns")
		return false

	func turns(dt: float) -> bool:
		var ahead := (_stand - _back_to) * Vector3(1, 0, 1)
		var lay := Basis(Vector3.UP, _f.body.yaw)
		var to := _stand + (_stand - _aim) * 3.0
		_f._walk(dt, 0.0)
		_f._face(to, dt)
		_f.body.ground = _f.body.ground.move_toward(_stand, minf(3.5 * _k, _f.body.ground.distance_to(_stand) * 2.5 + 0.2) * dt)
		_f.body.look_at_point = _f.body.ground + (ahead.normalized() * 20.0 + Vector3(0, 15, 0)) * _k
		if _t > 1.2 and _f._facing(to) and _f._swing_foot < 0 and _f.body.ground.distance_to(_stand) < 0.15:
			if not _still_there():
				_gone = true
				return true
			var foot := _p.global_position * Vector3(1, 0, 1) - lay * Vector3(_on.x, 0, _on.y) * _k
			_back_to = foot
			_ground = _f.body.ground
			_go("steps_back")
		return _t > 9.0

	## Her foot and what hangs from it, with the seat `lean` radians up at the heel.
	func _hang(at: Vector3, yaw: Basis, lean: float, open: float) -> Transform3D:
		var toes := SoleRoll.under_toes(_f.body)
		var hinge := Vector3(toes.x, _low(toes), toes.y) * _k
		var seat := yaw * Basis(Vector3.RIGHT, -lean)
		var lay := yaw * Basis(Vector3.RIGHT, -(lean + open))
		var pivot := Vector3(0, 0, toes.y if lean > 0.0 else 1.6) * _k
		var from := at + yaw * pivot - seat * pivot + Vector3.UP * (THICK * _k + 0.01)
		var low := INF
		for z: float in [-2.7, 2.7]:
			low = minf(low, from.y + (seat * Vector3(0, -THICK, z) * _k).y)
		from.y += maxf(0.0, 0.01 - low)
		_seat = Transform3D(seat, from)
		var there := from + seat * Vector3(hinge.x, _raise, hinge.z)
		return Transform3D(lay, there - lay * hinge)

	func _lie_on_it(up := 1.0) -> Vector3:
		return _seat * Vector3(_on_seat.x * _k, Walkies.LIES * up, _on_seat.y * _k)

	func steps_back(_dt2: float) -> bool:
		var t := smoothstep(0.0, 1.0, _t / BACK)
		var yaw := Basis(Vector3.UP, _f.body.yaw)
		var at := _from[1].origin.lerp(_back_to, t) * Vector3(1, 0, 1)
		_open = lerpf(_shut, OPENS, smoothstep(0.0, 0.35, _t / BACK))
		var foot := _hang(at, yaw, 0.0, _open)
		press.put(1, foot)
		_foot = foot
		_f.body.ground = _ground.lerp(_over(_back_to), 0.6 * t)
		_f.body.look_at_point = _f.body.ground + (_f._forward() * 20.0 + Vector3(0, 15, 0)) * _k
		var here := _seat.affine_inverse() * _p.head() / _k
		if not _holds and here.z < 3.1 and here.z > -2.0 and absf(here.x) < 1.2 and _p.global_position.y < 0.5 and not _p.held:
			_hold_you(Footprint.heel_way(_f.body.yaw) * -1.0)
			_p._blink = maxf(_p._blink, 1.2)
			_game.sfx.play("scrape", _p.head(), -2.0, 1.2)
		if _holds:
			var up := smoothstep(3.0, 2.65, here.z)
			var eyes := _p.head()
			eyes.y = lerpf(maxf(Walkies.LIES, 0.0), _seat.origin.y + Walkies.LIES, up)
			_p.global_position.y += move_toward(_p.head().y, eyes.y, 24.0 * _dt) - _p.head().y
			press.spare_you(Vector3.UP)
		if _t < BACK + 0.1:
			return false
		if not _holds:
			_leave_it()
			return true
		_on_seat = Vector2(here.x, here.z)
		_go("slips_in")
		return false

	## Down comes her heel, with you in between.
	func slips_in(_dt2: float) -> bool:
		var t := smoothstep(0.0, 1.0, _t / 0.7)
		_on_seat = _on_seat.lerp(_on, minf(1.0, _dt * 5.0))
		_open = lerpf(OPENS, _shut, t * t)
		press.put(1, _hang(_back_to, Basis(Vector3.UP, _f.body.yaw), 0.0, _open))
		_eyes(_p.head().lerp(_lie_on_it(), minf(1.0, _dt * 12.0)))
		press.spare_you(Vector3.UP)
		_f.body.ground = _ground.lerp(_over(_back_to), 0.6)
		var beside := Transform3D(Basis(Vector3.UP, _f.body.yaw), _back_to - _right() * 3.8 * _k)
		var there := _step(0, beside, _t - 0.3, 0.8, 0.6)
		if _t < 1.3 or not there:
			return false
		_slap()
		_foot = Transform3D(Basis(Vector3.UP, _f.body.yaw), _back_to)
		_set_off()
		return false

	func _slap() -> void:
		pass

	## A step in it. How far it hangs open depends on where her foot is in that step.
	func _flaps(dt: float, opens: float) -> void:
		var tilt := _ride._tilts()
		var step := _f.body.step[1]
		var wide := opens * (smoothstep(0.08, 0.38, tilt) if step < 0.0 else 1.0 - smoothstep(0.5, 0.72, step))
		var was := _open
		_open = move_toward(_open, maxf(wide, _shut), dt * (2.2 if wide > _open else 3.4))
		_ride.goes_on(dt)
		var flat_ := Basis(Vector3.UP, _f.body.foot_yaw[1])
		var at := _ride._true + flat_.x * _ride._wide * _k
		_lean = _ride._roll - maxf(0.0, _open - _shut) * smoothstep(-0.05, 0.15, _ride._roll)
		press.put(1, _hang(at, flat_, _lean, _open))
		_foot = press.now(1)
		_f.body.feet[0].y += THICK * _k
		if was > _shut + 0.09 and _open <= _shut + 0.09:
			_slap()

	func _sit_in_it(dt: float) -> void:
		_p.go_with(_seat.basis, 1.0)
		_ride._eyes_to(_lie_on_it(), dt)
		press.spare_you(Vector3.UP, 0.9, SolePress.EYES, [1])

	func _give_back() -> void:
		_ride.give_back()
		_f.body.feet[0].y = maxf(0.0, _f.body.feet[0].y - THICK * _k) if _started else 0.0
		_started = true

	var _started := false

	func _set_off() -> void:
		super()
		_started = false

	## She steps out of them and leaves them there.
	func _leave_it() -> void:
		_gone = true
		if _worn.is_empty():
			return
		for n in _worn:
			var at := n.global_transform
			n.global_transform = Transform3D(Basis(Vector3.UP, at.basis.get_euler().y), at.origin * Vector3(1, 0, 1) + Vector3.UP * (THICK * _k + 0.01))

	var _other: Variant = null  # the room her other foot takes, in layout units
	var _out := INF  # how far to the side you come down, across her foot

	var _tried := 0.0  # seconds she has been about to stop and shake it out

	## Whether she can stop here to shake it out. In the middle of a step her other foot may be
	## right where you come out, so she finishes that first.
	func _stops(dt: float) -> bool:
		_tried += dt
		if _tried > 3.0:
			return true
		var yaw := Basis(Vector3.UP, _f.body.foot_yaw[1])
		for z: float in [0.0, 1.2, 2.4, 3.6]:
			if _in_other(yaw, Vector2(_on.x, z)):
				return false
		return true

	func _in_other(yaw: Basis, on: Vector2) -> bool:
		if _other == null:
			var all := AABB()
			for p in _f.body.foot_skin[0]:
				all = all.expand(p)
			_other = all.grow(0.5)
		var at := SolePress.foot_of(_f.body, 0).affine_inverse() * (_ride._true + yaw * Vector3(on.x, 0.0, on.y) * _k) / _k
		return at.x > _other.position.x and at.x < _other.end.x and at.z > _other.position.z and at.z < _other.end.z

	## Her other foot may stand right behind the slipper. Then you come down beside it.
	func _way_past(yaw: Basis) -> float:
		for i in 14:
			for side: float in [1.0, -1.0]:
				var x := _on.x + side * i * 0.3
				if not _in_other(yaw, Vector2(x, 3.6)):
					return x
		return _on.x

	## Off you go over the back of it, as she shakes it out.
	func shakes(dt: float) -> bool:
		const SLIDES := 1.0
		var yaw := Basis(Vector3.UP, _f.body.foot_yaw[1])
		var t := smoothstep(0.0, 0.8, _t) * (1.0 - smoothstep(2.4, 3.0, _t))
		_open = lerpf(_shut, OPENS + 0.05, t)
		var at := _ride._true + Vector3.UP * 0.9 * _k * t
		press.put(1, _hang(at, yaw, -0.22 * t + 0.03 * sin(_t * 21.0) * t, _open))
		var slides := clampf((_t - 0.9) / SLIDES, 0.0, 1.0)
		if _holds:
			if _out == INF:
				_out = _way_past(yaw)
			_on_seat = Vector2(lerpf(_on.x, _out, pow(slides, 4.0)), lerpf(_on.y, 3.6, slides * slides))
			var eyes := _lie_on_it()
			_p.go_with(_seat.basis, 1.0)
			_eyes(_p.head().move_toward(eyes, 24.0 * dt))
			press.spare_you(Vector3.UP)
			if slides >= 1.0:
				_falls_off()
		elif not _p.is_pinned and not _p.held and _p.global_position.y < 3.0:
			Footprint.keep_out(_p, SolePress.foot_of(_f.body, 0), 0, dt)
		if _t > 3.1:
			_leave_it()
			_f.body.feet[1] = _ride._true
			_f.body.feet[0].y = 0.0
			_go("alone")
		return false


## Light, slap, light, slap, all the way to the kitchen.
class FlipFlop extends Slipper:
	const SLIPS := 6.0  # seconds of crawling, while it hangs open
	const CAUSE := "slapped flat in her flip-flop"
	const LEGS := [BodyHealth.Part.THORAX, BodyHealth.Part.L_ARM, BodyHealth.Part.R_LEG, BodyHealth.Part.STOMACH, BodyHealth.Part.R_ARM, BodyHealth.Part.L_LEG]

	func _init(game: Node3D) -> void:
		super(game)
		id = "flipflop"

	func _fits() -> bool:
		return _is_near() and _unseen()

	func _build(i: int) -> Node3D:
		var rubber := Toon.room(Toon.Kind.PAINT, Color("ff7fa8"))
		var n := _slab(i, Toon.room(Toon.Kind.CLOTH, Color("ffd9e6"), Color("ffb9d0"), 0.5), rubber)
		# The straps go from between her toes over her foot to both sides.
		var toes := SoleRoll.under_toes(_f.body) * Vector2(1.0 if i == 1 else -1.0, 1.0)
		var knot := Vector3(toes.x + (0.3 if i == 1 else -0.3), 0.0, toes.y + 0.2)
		var above := knot + Vector3(0, _top(i, knot.z) + 0.1, 0.12)
		n.add_child(Toon.cord(PackedVector3Array([knot * _k, above * _k]), 0.05 * _k, rubber))
		for side: float in [-1.0, 1.0]:
			var row := _row(Footprint.soles[i], 0.5)
			var end := Vector3(row.x - 0.1 if side < 0.0 else row.y + 0.1, 0.0, 0.5)
			var points := PackedVector3Array()
			for s in 9:
				var t := s / 8.0
				var z := lerpf(above.z, end.z, t)
				var x := lerpf(above.x, end.x, 1.0 - pow(1.0 - t, 1.6))
				points.append(Vector3(x, lerpf(maxf(above.y, _top(i, z) + 0.1), 0.0, pow(t, 3.0)), z) * _k)
			n.add_child(Toon.cord(points, 0.09 * _k, rubber))
		return n

	func begin(her: Friend) -> void:
		_on = SolePress.spot(1, 0.13)
		_raise = 0.0
		_shut = 0.036
		_talk = "flip walks"
		super(her)
		_say("flip comes")

	func _set_off() -> void:
		super()
		_places = [Vector3(-10, 0, -8)] if Kitchen.room_of(_f.body.ground) != Kitchen.KITCHEN else []
		_round(3 if _places.is_empty() else 1)
		_game.hint("You lie in her flip-flop, under her heel.\nCrawl to its edge while it hangs open.", 6.0)

	func _slap() -> void:
		_count += 1
		_f.body.jolt(1, 0.4)
		_game.sfx.play("slap", _p.head(), 3.0, Sfx.vary(0.75, 0.9))
		_buzz(1.0, 0.25)
		_dirty()
		_p.mind.hurt(1.5)
		var part: int = LEGS[_count % LEGS.size()]
		if _count in [7, 15]:
			_snap(part, CAUSE)
		else:
			_hurt(part, minf(8.0, 3.5 + 0.3 * _count), CAUSE)

	func walks(dt: float) -> bool:
		_give_back()
		var over := _wanders(dt, 1.2) or _count >= 26
		_flaps(dt, OPENS)
		var light := smoothstep(0.06, 0.2, _open)
		_p.squashed = lerpf(0.25, 0.34, light)
		_p.fx.set_layer("shadow", 0.3 * (1.0 - light))
		_game.sfx.muffle(0.55 * (1.0 - light))
		if light > 0.3:
			_free = minf(1.0, _free + dt * _works() / SLIPS)
		# Toward the outer edge of it, as far as you have come.
		_on_seat = Vector2(_on.x + 0.95 * _free, _on.y)
		_sit_in_it(dt)
		if _free >= 1.0 and light > 0.8 and _f.body.step[1] > 0.25:
			_say("flip off")
			_go("rolls_off")
		elif over and _stops(dt):
			_say("flip shakes")
			_go("shakes")
		return false

	## Over the edge, and it goes on without you.
	func rolls_off(dt: float) -> bool:
		_give_back()
		_wanders(dt)
		_flaps(dt, OPENS)
		_on_seat.x += 7.0 * dt
		var eyes := _lie_on_it()
		_p.go_with(_seat.basis, 1.0)
		_ride._eyes_to(eyes, dt)
		press.spare_you(Vector3.UP, 0.9, SolePress.EYES, [1])
		if _t > 0.22:
			_falls_off()
			_go("walks_on")
		return false

	func walks_on(dt: float) -> bool:
		_give_back()
		var over := _wanders(dt, 0.2) and _f._swing_foot < 0
		_places.clear()
		_flaps(dt, OPENS)
		if _t < 2.5 or not over and _t < 14.0:
			return false
		_leave_it()
		return true


## A pebble in her slipper. She feels something, and can't be bothered to stop.
class Pebble extends Slipper:
	const LASTS := 30  # steps
	const STAMPS := [6, 13, 20, 26]  # with which of them she has enough of it for a moment
	const SLIPS := 7.0  # seconds of crawling back, while her heel is up
	const CAUSE := "a pebble in her slipper, under her foot"
	const BREAKS := {8: BodyHealth.Part.R_LEG, 15: BodyHealth.Part.L_ARM, 22: BodyHealth.Part.R_ARM}

	var _ball := Vector2.ZERO
	var _entry := Vector2.ZERO
	var _slid := 0.0
	var _air := false

	func _init(game: Node3D) -> void:
		super(game)
		id = "pebble"

	func _cause() -> String:
		return CAUSE

	func _fits() -> bool:
		return _is_near() and _unseen()

	func _build(i: int) -> Node3D:
		var felt := Toon.room(Toon.Kind.CLOTH, Color("8c6bb8"), Color("77589f"), 0.5)
		var lining := Toon.room(Toon.Kind.CLOTH, Color("e6d6c2"), Color("d3bfa5"), 0.35)
		var n := _slab(i, lining, Toon.room(Toon.Kind.PAINT, Color("4a3f58")))
		var sole: Footprint.Sole = Footprint.soles[i]
		var front := sole.origin.y if sole != null else -2.4
		var rings: Array[PackedVector3Array] = []
		const AROUND := 13
		for z_: float in [0.35, 0.0, -0.4, -0.8, -1.2, -1.6, 99.0, 98.0, 97.0]:
			var z := z_ if z_ < 90.0 else front + (0.25 if z_ > 98.5 else 0.0 if z_ > 97.5 else -0.14)
			var at := maxf(z, front + 0.35)
			var row := _row(sole, at)
			var ends := 1.0 if z_ < 90.0 else [1.0, 0.8, 0.35][99 - int(z_)] as float
			var half := ((row.y - row.x) * 0.5 + 0.15) * ends
			var high := (_top(i, at) + 0.2) * (1.0 if z_ < 90.0 else [0.95, 0.75, 0.3][99 - int(z_)] as float)
			var ring := PackedVector3Array()
			for s in AROUND:
				var a := PI * s / (AROUND - 1)
				# Square enough at the sides that no toe comes through.
				var c := signf(cos(a)) * pow(absf(cos(a)), 0.6)
				ring.append(Vector3((row.x + row.y) * 0.5 + half * c, high * pow(sin(a), 0.6), z) * _k)
			rings.append(ring)
		n.add_child(Toon.loft(rings, felt, true))
		rings.reverse()
		n.add_child(Toon.loft(rings, lining, true))
		return n

	func begin(her: Friend) -> void:
		_entry = SolePress.spot(1, 0.13)
		_ball = SolePress.spot(1, 0.68)
		_on = _entry
		_raise = 0.3
		_shut = 0.0
		_slid = 0.0
		_talk = "pebble walks"
		super(her)
		_say("pebble comes")

	func _set_off() -> void:
		super()
		_round(3)
		_game.hint("You are in her slipper. Crawl back to its open end\nwhile her heel is up.", 6.0)

	func _slap() -> void:
		if _ride == null:
			_game.sfx.play("press", _p.head(), -2.0, 0.8)
			_creak(0.3)

	func walks(dt: float) -> bool:
		_give_back()
		if _wanders(dt, 1.4):
			_round(2)
		_flaps(dt, 0.16)
		var body := _f.body
		# The first steps shake you forward to where it is narrow, dark and closed.
		var down := body.step[1] < 0.0
		_slid = minf(1.0, _slid + dt / 5.0)
		if not down:
			_free = minf(1.0, _free + dt * _works() / SLIPS)
		elif _air:
			_land()
		_air = not down
		_free = maxf(0.0, _free - dt * 0.012)
		_on = _entry.lerp(_ball, smoothstep(0.0, 1.0, _slid) * (1.0 - _free))
		_on_seat = _on
		_sit_in_it(dt)
		var dark := smoothstep(_entry.y, _ball.y, _on.y)
		_p.squashed = 0.26
		_p.fx.set_layer("shadow", 0.35 * dark + 0.1 * float(down))
		_game.sfx.muffle(0.3 + 0.5 * dark)
		body.toe_grip[1] = 0.3 + 0.3 * sin(_t * 3.0)
		if _tried > 0.0 or _free > 0.98 and _slid >= 1.0:
			if not _stops(dt):
				_free = 1.0
				return false
			_say("pebble out")
			_go("shakes")
		elif _count >= LASTS and down:
			_say("pebble end")
			_foot = press.now(1)
			_go("grinds")
		elif _count in STAMPS and down and _due != _count:
			_due = _count
			_say("pebble stamps", 3.5)
			_f._path.clear()
			_f._swing_foot = -1
			_go("stamps")
		return false

	var _due := 0

	func _land() -> void:
		_count += 1
		var share := float(_count) / LASTS
		var there := smoothstep(0.3, 1.0, _slid) * (1.0 - 0.6 * _free)
		_f.body.jolt(1, 0.3)
		_game.sfx.play("sole_press", _p.head(), -1.0, Sfx.vary(0.75, 0.9))
		_buzz(0.9, 0.25)
		_dirty()
		_p.mind.hurt(1.2)
		_hurt([BodyHealth.Part.THORAX, BodyHealth.Part.STOMACH, BodyHealth.Part.L_LEG, BodyHealth.Part.R_ARM].pick_random(), (2.0 + 5.0 * share) * there, CAUSE)
		if BREAKS.has(_count):
			_snap(BREAKS[_count], CAUSE)
		elif _count % 3 == 0:
			_creak(share)

	## Three hard stamps on the spot, and her toes feel for what is in there.
	func stamps(dt: float) -> bool:
		const EACH := 0.75
		var n := int(_t / EACH)
		var part := fmod(_t, EACH) / EACH
		_f._walk(dt, 0.0)
		_f._grace = 2.0
		var up := 0.0
		if n < 3:
			up = sin(PI * smoothstep(0.0, 1.0, minf(1.0, part / 0.8))) * 1.1
			if part >= 0.8 and part - dt / EACH < 0.8:
				_f.body.jolt(1, 0.9)
				_game.sfx.play("stomp", _p.head(), 1.0, 0.9)
				_game.sfx.play("press", _p.head(), 2.0, 0.7)
				_buzz(1.0, 0.4)
				_hurt([BodyHealth.Part.THORAX, BodyHealth.Part.STOMACH, BodyHealth.Part.HEAD].pick_random(), 6.0, CAUSE)
				_creak(0.8)
		else:
			_f.body.toe_grip[1] = 0.5 + 0.5 * sin(_t * 9.0)
			_free = maxf(0.0, _free - dt * 0.05)
			if int(_t / 0.5) != int((_t - dt) / 0.5):
				_game.sfx.play("toes", _p.head(), -2.0, Sfx.vary(0.8, 1.0))
				_hurt(BodyHealth.Part.L_ARM + randi() % 4, 2.0, CAUSE)
		var yaw := Basis(Vector3.UP, _f.body.foot_yaw[1])
		_open = 0.0
		press.put(1, _hang(_ride._true + yaw.x * _ride._wide * _k + Vector3.UP * up * _k, yaw, 0.0, 0.0))
		_p.go_with(_seat.basis, 1.0)
		_ride._eyes_to(_lie_on_it(), dt)
		press.spare_you(Vector3.UP, 0.9, SolePress.EYES, [1])
		_f.body.look_at_point = _f.body.ground + (_f._forward() * 12.0 + Vector3(0, 6, 0)) * _k
		if _t > EACH * 3.0 + 1.8:
			_count += 1
			_go("walks")
		return false

	## All of her on the ball of that foot, turning.
	func grinds(dt: float) -> bool:
		var t := clampf(_t / 3.0, 0.0, 1.0)
		var turned := 0.16 * sin(_t * 5.0) * (1.0 - t)
		var yaw := Basis(Vector3.UP, _f.body.foot_yaw[1] + turned)
		_raise = 0.3 - 0.12 * t
		press.put(1, _hang(_ride._true + yaw.x * _ride._wide * _k, yaw, 0.0, 0.0))
		_p.go_with(_seat.basis, 1.0)
		_ride._eyes_to(_lie_on_it(), dt)
		press.spare_you(Vector3.UP, 0.9, SolePress.EYES, [1])
		if int(_t / 0.35) != int((_t - dt) / 0.35):
			_game.sfx.play("grind", _p.head(), 0.0, Sfx.vary(0.8, 1.0))
		_crush(t, CAUSE)
		return _t > 5.0


# --- In her lap -----------------------------------------------------------

## The foot file is in her hand, and you stick to its rough side.
class FootFile extends Stuck:
	const STROKES := 30
	const SLIPS := 5.5  # seconds of tearing at the glue, while she blows on her heel
	const RESTS := [6, 12, 18, 24]
	const BLOWS := 3.4
	const OFF := 0.035  # metres from your eyes to her skin
	const BACK := 0.34  # and to the file behind you
	const LONG := 3.6  # layout units
	const CAUSE := "worn away on her foot file"

	var _along := 0.0
	var _blows := -1.0
	var _here := Vector3.ZERO

	func _init(game: Node3D) -> void:
		super(game)
		id = "file"

	func _cause() -> String:
		return CAUSE

	func _fits() -> bool:
		var from := SITS * _k + Vector3(6.0, 0, 3.0) * _k
		return _in_reach() and _p.global_position.distance_to(from) < 5.0 * _k

	func begin(her: Friend) -> void:
		super(her)
		_blows = -1.0
		_along = 0.0
		_on = SolePress.spot(1, 0.15)
		_places = [SITS]
		_say("file comes")
		_build_file()
		_go("fetches")

	func _build_file() -> void:
		_tool = _keep(Node3D.new())
		var grit := Toon.room(Toon.Kind.PAPER, Color("b08a6a"), Color("7d5a44"), 0.12)
		var wood := Toon.room(Toon.Kind.WOOD, Color("e6b07a"), Color("cf925c"), 1.0)
		var board := Toon.bevel(Vector3(1.0, LONG, 0.14) * _k, wood, 0.05 * _k)
		_tool.add_child(board)
		var face := Toon.bevel(Vector3(0.94, LONG * 0.72, 0.03) * _k, grit, 0.01 * _k)
		face.position = Vector3(0, -0.13 * LONG, 0.08) * _k
		_tool.add_child(face)

	## In her hand, wherever that is.
	func _carry() -> void:
		var hand := _f.body.grip_point()
		var up := (hand - _here).normalized() if _here.distance_to(hand) > 0.5 else Vector3.UP
		_tool.global_transform = Transform3D(Basis(_right(), Vector3.UP, _right().cross(Vector3.UP)), hand - Vector3.UP * (LONG * 0.5 - 0.4) * _k)
		_here = hand - up

	func fetches(dt: float) -> bool:
		_f.body.reach_point = _f.body.hand_rest() + (_f._forward() * 3.0 + Vector3.UP * 4.0) * _k
		_carry()
		if _to_seat(dt):
			_go("sits")
		return _t > 40.0

	func sits(_dt2: float) -> bool:
		_f.body.reach_point = _f.body.ground + (_towards() * 4.2 + _right() * 6.0 + Vector3(0, 7.0, 0)) * _k
		_carry()
		if _sit_down():
			_say("file sits")
			_go("reaches")
		return false

	## She feels for it beside her, and you are what she picks up with it.
	func reaches(_dt2: float) -> bool:
		const DOWN_THERE := 1.5
		var body := _f.body
		body.lounge = 1.0
		body.ground = _ground
		body.bow = 0.35 * smoothstep(0.0, DOWN_THERE, _t) * (1.0 - smoothstep(DOWN_THERE, 2.6, _t))
		var rest := body.ground + (_towards() * 4.2 + _right() * 6.0 + Vector3(0, 7.0, 0)) * _k
		var you := _p.global_position if _in_reach() or _holds else rest
		var far := (you - body.ground) * Vector3(1, 0, 1)
		var low := you * Vector3(1, 0, 1) + Vector3(0, (LONG * 0.9) * _k, 0)
		var t := smoothstep(0.0, DOWN_THERE, _t) * (1.0 - smoothstep(DOWN_THERE + 0.3, 2.9, _t))
		if not _holds:
			_at = low
		body.reach_point = rest.lerp(_at, t)
		if _holds:
			_eyes(_p.head().move_toward(_tool.global_position + _tool.global_basis.z * BACK - Vector3.UP * 0.1 * _k, 26.0 * _dt))
		_carry()
		if _passes(DOWN_THERE):
			if far.length() > 10.0 * _k or not _in_reach():
				_go("gets_up")  # she thinks better of it
				return false
			_catch()
		if _t > 2.9:
			_go("crosses")
		return false

	func _catch() -> void:
		_holds = true
		_f.in_your_face = true
		for h in _p.hands:
			h.let_go()
		_p.is_pinned = true
		_p.velocity = Vector3.ZERO
		_p.collision_mask = 0
		_p._blink = 1.6
		_p.fx.blackout = 1.0
		_stand_you_up()
		_game.sfx.play("scrape", _p.head(), 0.0, 0.8)
		_hurt(BodyHealth.Part.THORAX, 4.0, CAUSE)
		_game.hint("You stick to her foot file.\nTear yourself loose while she looks at her heel.", 6.0)

	func _hold_file(at: Vector3) -> void:
		var foot := press.now(1)
		var up := foot.basis.x * signf(foot.basis.x.y)
		var out := -foot.basis.y
		var back := at + out * (OFF + BACK + 0.08 * _k)
		_tool.global_transform = Transform3D(Basis(up.cross(-out), up, -out).orthonormalized(), back + up * 0.45 * _k)
		_f.body.reach_point = _tool.global_position + up * (LONG * 0.5 - 0.15) * _k

	func crosses(_dt2: float) -> bool:
		var t := smoothstep(0.0, 1.0, _t / LAPS)
		_hold_lap(t)
		var there := _skin(_foot)
		var out := -_foot.basis.y
		var far := lerpf(5.0 * _k, 0.6, smoothstep(0.0, 1.3, _t / LAPS))
		var was := _p.head()
		var eyes := was.lerp(there + out * far, smoothstep(0.0, 1.0, _t / LAPS))
		_eyes(_p.head().move_toward(eyes, 28.0 * _dt))
		_hold_file(_p.head() - out * OFF)
		press.spare_eyes(_foot.basis.y, 0.6, SolePress.EYES, [1])
		if _t > LAPS + 0.2:
			_say("file begins")
			_go("files")
		return false

	func files(dt: float) -> bool:
		_hold_lap(1.0)
		var share := clampf(float(_count) / STROKES, 0.0, 1.0)
		var was := _along
		if _blows >= 0.0:
			_look_it_over(dt)
			return false
		_along += dt * lerpf(1.7, 3.0, share)
		var ahead := 0.48 - 0.38 * cos(_along)
		_on = SolePress.spot(1, ahead, 0.3 * sin(_along * 0.37))
		var firm := smoothstep(0.0, 1.2, _t)
		_at_sole(lerpf(0.6, OFF, firm))
		_hold_file(_skin(press.now(1)))
		_p.fx.set_layer("shadow", 0.2)
		_game.sfx.muffle(0.3)
		if int(_along * 6.0 / PI) != int(was * 6.0 / PI):
			_buzz(0.5 + 0.4 * share, 0.06)
		if int(_along / PI) != int(was / PI):
			_count += 1
			_game.sfx.play("foot_rag", _p.head(), 2.0, Sfx.vary(1.0, 1.2))
			_game.sfx.play("scrape", _p.head(), 0.0, Sfx.vary(0.7, 0.9))
			_p.marks.smear("dirt", minf(1.0, _p.marks.dirt + 0.08))
			_p.mind.hurt(1.5)
			for part: int in [BodyHealth.Part.THORAX, BodyHealth.Part.L_ARM + randi() % 4]:
				_hurt(part, 1.5 + 5.0 * share, CAUSE)
			_hurt(BodyHealth.Part.HEAD, 0.7 + share, CAUSE)
			if _count % 7 == 3:
				_say("file on")
			if _count == 11:
				_snap(BodyHealth.Part.L_ARM, CAUSE)
			if _count == 21:
				_snap(BodyHealth.Part.R_LEG, CAUSE)
			if _count in RESTS:
				_blows = 0.0
			if _count >= STROKES:
				_game.sfx.play("grind", _p.head(), 4.0, 0.8)
				_game.sfx.play("crush_slow", _p.head(), 2.0, 1.0)
				_say("file dust", 5.0)
				_p.health.damage(BodyHealth.Part.THORAX, 999.0, CAUSE)
				_go("done_for")
		return false

	func done_for(_dt2: float) -> bool:
		_hold_lap(1.0)
		return _t > 4.0

	## She turns her heel to the light and blows the dust off, and off you.
	func _look_it_over(dt: float) -> void:
		var was := _blows
		_blows += dt
		var away := smoothstep(0.0, 0.7, _blows) * (1.0 - smoothstep(BLOWS - 0.7, BLOWS, _blows))
		_at_sole(lerpf(OFF, 1.6 * _k, away))
		_hold_file(_skin(press.now(1), 1.6 * _k * away))
		_free += dt * _works() / SLIPS
		_game.sfx.muffle(0.3 * (1.0 - away))
		_p.fx.set_layer("shadow", 0.2 * (1.0 - away))
		if was < 1.1 and _blows >= 1.1:
			_game.sfx.play("breath", _f.body.eye(), 2.0, 1.1)
			_say("file blows", 3.0)
		if _blows > BLOWS:
			_blows = -1.0
		elif _free >= 1.0 and away > 0.9:
			_say("file off")
			_at = _p.head()
			_go("drops")

	## Loose, over her leg and down to the floor. She takes you for a flake of skin.
	func drops(_dt2: float) -> bool:
		_hold_lap(1.0)
		_f.body.reach_point = _at + Vector3(0, 1.5, 0) * _k
		_tool.global_position = _tool.global_position.lerp(_at + Vector3.UP * 1.2 * _k, 0.1)
		if _holds and _put_down(_at, (_t - 0.1) / 1.7):
			_falls_off()
		if _t > 4.0:
			_go("gets_up")
		return false

	func stop(her: Friend) -> void:
		super(her)
		_blows = -1.0


## Pressed into the hard skin of her heel. She limps, she sits down, and she has a needle.
class Splinter extends Stuck:
	const WALKS := 20.0
	const PRODS := 5
	const EACH := 3.2
	const DIGS := Vector2(1.3, 2.5)  # of those seconds, the needle is in
	const STILL := 0.55  # m/s
	const CAUSE := "her needle"

	var _beside := Vector2.ZERO
	var _jabbed := false
	var _out := 0.0
	var _hold := Vector3.ZERO

	func _init(game: Node3D) -> void:
		super(game)
		id = "splinter"

	func _fits() -> bool:
		return _is_near() and Kitchen.room_of(_p.global_position) == Kitchen.KITCHEN and _p.global_position.x < 30.0 * _k

	func begin(her: Friend) -> void:
		super(her)
		_out = 0.0
		_low_at = 1.5
		_on = SolePress.spot(1, 0.13)
		_go("comes" if _approach() else "nowhere")

	func nowhere(_dt2: float) -> bool:
		return true

	func _lands() -> void:
		_game.sfx.play("crack", _p.head(), 0.0, 0.8)
		_snap(BodyHealth.Part.L_LEG, "her heel")
		_say("splinter ow", 3.0)

	func _set_off() -> void:
		super()
		_ride.hangs = 0.12
		_talk = "splinter walks"
		_round(2)
		_game.hint("You are stuck in the hard skin of her heel.", 5.0)

	func _landed() -> void:
		super()
		_game.sfx.play("press", _p.head(), 0.0, Sfx.vary(0.7, 0.85))
		_buzz(1.0, 0.3)
		_dirty()
		_hurt([BodyHealth.Part.THORAX, BodyHealth.Part.STOMACH, BodyHealth.Part.R_ARM, BodyHealth.Part.R_LEG].pick_random(), 5.0, "her heel")
		if _count % 3 == 1:
			_game.sfx.play("nail_dig", _p.head(), -2.0, 0.9)

	func walks(dt: float) -> bool:
		_ride.give_back()
		# It hurts, so she keeps that heel off the floor as long as she can.
		var step := _f.body.step[1]
		_limp = 0.3 * (1.0 - smoothstep(0.55, 0.95, step)) if step >= 0.0 else move_toward(_limp, 0.0, dt * 1.1)
		var there := _to_seat(dt) if _t > WALKS or _places.is_empty() else _wanders(dt, 0.8) and false
		_hangs_on(dt)
		if there and _f.body.step[1] < 0.0:
			_foot = press.now(1)
			_ride.give_back()
			_ride = null
			press.put(1, _foot)
			_say("splinter sits")
			_go("sits")
		return _t > 90.0

	func sits(_dt2: float) -> bool:
		var over := _sit_down()
		if _holds:
			_lies_under(0.03)
		if over:
			_go("crosses")
		return false

	func _lies_under(off: float) -> void:
		var at := _skin(press.now(1), off)
		at.y = maxf(at.y, Walkies.LIES)
		_eyes(at)
		press.spare_you(Vector3.UP)

	## Her foot comes up into her lap with you. There is no room to be upright before it is high.
	func _comes_up(off: float) -> void:
		const ROOM := 2.2
		_hold_lap(smoothstep(0.0, 1.0, _t / LAPS))
		if _p.prone and _skin(press.now(1)).y < ROOM:
			_lies_under(0.03)
			return
		if _p.prone:
			_stand_you_up()
		_at_sole(off)

	func crosses(_dt2: float) -> bool:
		_comes_up(lerpf(0.03, 0.16, smoothstep(0.0, 1.0, _t / LAPS)))
		if _t > LAPS + 0.6:
			_after_lap()
		return false

	func _after_lap() -> void:
		_tool = _keep(Node3D.new())
		var steel := Toon.room(Toon.Kind.METAL, Color("d5dbe6"))
		var points := PackedVector3Array()
		for n in 7:
			points.append(Vector3(0, n * 0.55, 0) * _k)
		var needle := Toon.cylinder(0.035 * _k, 3.0 * _k, steel)
		needle.position.y = 1.85 * _k
		_tool.add_child(needle)
		var tip := Toon.cylinder(0.035 * _k, 0.35 * _k, steel, 0.002 * _k)
		tip.rotation.x = PI
		tip.position.y = 0.175 * _k
		_tool.add_child(tip)
		var eye := Toon.ball(0.06 * _k, steel)
		eye.position.y = 3.35 * _k
		_tool.add_child(eye)
		_say("splinter needle")
		_count = 0
		_jabbed = false
		_pick_spot()
		_game.hint("A needle. Hold still while it digs, or it finds you.", 6.0)
		_go("needles")

	func _pick_spot() -> void:
		var side := 1.0 if _count % 2 == 0 else -1.0
		_beside = Vector2(side * randf_range(0.3, 0.4), randf_range(-0.12, 0.2)) / _k

	## The needle with its point there, coming from the side her hand is on.
	func _point(at: Vector3) -> void:
		var foot := press.now(1)
		var up := foot.basis.x * signf(foot.basis.x.y)
		var way_ := (-foot.basis.y * 1.0 + up * 0.75).normalized()
		_tool.global_transform = Transform3D(Basis(foot.basis.z.cross(way_).normalized(), way_, foot.basis.z.cross(way_).normalized().cross(way_)).orthonormalized(), at)
		_f.body.reach_point = at + way_ * 3.0 * _k

	func needles(dt: float) -> bool:
		_hold_lap(1.0)
		_at_sole(0.16)
		_f.body.look_at_point = _p.head()
		var part := fmod(_t, EACH)
		var foot := press.now(1)
		var spot := foot * (Vector3(_on.x + _beside.x, _low(_on + _beside), _on.y + _beside.y) * _k)
		var out := -foot.basis.y
		var in_ := smoothstep(0.2, DIGS.x, part) * (1.0 - smoothstep(DIGS.y, EACH - 0.2, part))
		var digs := part > DIGS.x and part < DIGS.y
		var at := spot + out * lerpf(1.4 * _k, 0.015, in_) + foot.basis.x * 0.03 * sin(_t * 11.0) * float(digs)
		_point(at)
		_p.fx.set_layer("shadow", 0.1)
		if digs:
			if int(_t / 0.3) != int((_t - dt) / 0.3):
				_game.sfx.play("nail_dig", _p.head(), -2.0, Sfx.vary(1.1, 1.3))
				_buzz(0.5, 0.1)
			if not _jabbed and _p.hand_speed() > STILL:
				_jabbed = true
				_game.sfx.play("crack", _p.head(), 0.0, 1.3)
				_buzz(1.0, 0.6)
				_hurt([BodyHealth.Part.L_ARM, BodyHealth.Part.R_ARM, BodyHealth.Part.STOMACH].pick_random(), 14.0, CAUSE)
				_p.mind.hurt(4.0)
				_say("splinter jab", 3.0)
		if int(_t / EACH) != int((_t - dt) / EACH):
			_count += 1
			_jabbed = false
			_pick_spot()
			if _count == 2:
				_say("splinter digs")
			if _count >= PRODS:
				_hold = _p.head()
				_game.sfx.play("foot_peel", _p.head(), 2.0, 1.3)
				_buzz(1.0, 0.5)
				_hurt(BodyHealth.Part.THORAX, 6.0, CAUSE)
				_go("looks")
		return false

	## Out you come, on the point of it, and up before her eyes.
	func looks(_dt2: float) -> bool:
		_hold_lap(1.0)
		var body := _f.body
		var face := body.eye() + body.gaze() * 3.2 * _k
		var t := smoothstep(0.0, 1.6, _t)
		var at := _hold.lerp(face, t) - press.now(1).basis.y * sin(t * PI) * 1.5 * _k
		_eyes(_p.head().move_toward(at, 28.0 * _dt))
		_point(_p.head() + _right() * 0.35 + Vector3.DOWN * 0.4)
		body.look_at_point = _p.head()
		if _passes(2.2):
			_say("splinter seen" if _f.hostile else "splinter out", 5.0)
		if _t < 5.2:
			return false
		_hold = _p.head()
		if _f.hostile:
			_p._blink = 1.6
			_f.sees_player = 1.0
			_f._end_trick()
			_f.knows = true
			_f._caught()
			return false
		_go("wipes")
		return false

	func wipes(_dt2: float) -> bool:
		_hold_lap(1.0)
		if _holds:
			var over := _put_down(_hold, _t / 1.9)
			_point(_p.head() + _right() * 0.35 + Vector3.DOWN * 0.1)
			if over:
				_falls_off()
		if _t > 3.2:
			_go("gets_up")
		return false


## Under the plaster on her blister. She forgets about it for a long time, and then she is quick.
class Plaster extends Splinter:
	const DEEP := 0.36  # metres from her skin to it
	const TIMES := 3
	const ROUND := 13.0
	const DARK := 3.0
	const PATCH := Vector2(0.72, 0.95)  # layout units, half of it
	const COUNTS := 3.4
	const RIP := 0.38

	var _night := -1.0
	var _left: Node3D
	var _patch := Transform3D()

	func _init(game: Node3D) -> void:
		super(game)
		id = "plaster"

	func begin(her: Friend) -> void:
		super(her)
		if _left != null and is_instance_valid(_left):
			_left.queue_free()
		_left = null
		_night = -1.0
		_say("plaster comes")

	func _lands() -> void:
		_game.sfx.play("squelch", _p.head(), -2.0, 0.9)
		_hurt(BodyHealth.Part.THORAX, 4.0, "her heel")

	func _set_off() -> void:
		super()
		_ride.hangs = 0.03
		_ride.floor_at = 0.1
		_talk = "plaster walks"
		_left = _sheet()
		_game.add_child(_left)
		if not _f.posed.is_connected(_wear):
			_f.posed.connect(_wear)
		_say("plaster on")
		_game.hint("You are under her plaster, on the blister.", 5.0)

	func stop(her: Friend) -> void:
		if her.posed.is_connected(_wear):
			her.posed.disconnect(_wear)
		super(her)
		if phase not in ["gets_up", "drops"] and _left != null and is_instance_valid(_left):
			_left.queue_free()
			_left = null

	## It goes where her heel goes, until she tears it off.
	func _wear() -> void:
		if _left != null and phase not in ["rips", "gets_up", "drops"]:
			_patch = SolePress.foot_of(_f.body, 1)
			_left.global_transform = _patch

	## A soft sheet over her heel with room for you in the middle of it.
	func _sheet() -> Node3D:
		const N := 12
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for a in N + 1:
			for b in N + 1:
				var u := Vector2(2.0 * a / N - 1.0, 2.0 * b / N - 1.0)
				var on := _on + u * PATCH
				var low := 0.0
				var sole: Footprint.Sole = Footprint.soles[1]
				if sole != null:
					var row := sole.across(clampf(on.y, sole.origin.y + 0.2, sole.origin.y + sole.length * Footprint.Sole.CELL - 0.3))
					var inside := Vector2(clampf(on.x, row.x + 0.1, row.y - 0.1), on.y)
					low = _low(inside)
					# Around the edge of her heel it comes up with the skin.
					low += 0.5 * maxf(0.0, absf(on.x - inside.x) - 0.05)
				var bulge := (1.0 - pow(absf(u.x), 4.0)) * (1.0 - pow(absf(u.y), 4.0))
				st.set_uv(Vector2(u.x, u.y))
				st.add_vertex(Vector3(on.x, low - 0.012 - DEEP / _k * bulge, on.y) * _k)
		for a in N:
			for b in N:
				var i := a * (N + 1) + b
				for v: int in [i, i + N + 1, i + 1, i + N + 1, i + N + 2, i + 1]:
					st.add_index(v)
		st.generate_normals()
		var stuff := StandardMaterial3D.new()
		stuff.albedo_color = Color("e2ab82", 0.93)
		stuff.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		stuff.cull_mode = BaseMaterial3D.CULL_DISABLED
		stuff.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var out := Node3D.new()
		var m := Toon.mesh(st.commit(), stuff)
		out.add_child(m)
		return out

	func walks(dt: float) -> bool:
		_ride.give_back()
		_p.fx.set_layer("plaster", 0.22, Color(0.32, 0.14, 0.06))
		_game.sfx.muffle(0.5)
		var there := false
		if _night >= 0.0:
			_f._walk(dt * Walkies.PACE, 0.0)
			_night += dt
			_p.fx.blackout = 1.0
			if _night > DARK:
				_night = -1.0
		elif _count >= TIMES:
			there = _to_seat(dt)
		else:
			_wanders(dt, 0.8)
		_hangs_on(dt, 0.1)
		if _t > ROUND * (_count + 1) + DARK * _count and _count < TIMES and _night < 0.0:
			_count += 1
			_time_goes()
		if there and _f.body.step[1] < 0.0:
			_foot = press.now(1)
			_ride.give_back()
			_ride = null
			press.put(1, _foot)
			_say("plaster sits")
			_go("sits")
		return _t > 140.0

	func _landed() -> void:
		_buzz(0.6, 0.2)
		_game.sfx.play("squelch", _p.head(), -8.0, Sfx.vary(0.7, 0.9))
		_hurt([BodyHealth.Part.THORAX, BodyHealth.Part.STOMACH, BodyHealth.Part.R_ARM, BodyHealth.Part.R_LEG].pick_random(), 2.2, "her heel")

	func _time_goes() -> void:
		_night = 0.0
		_places.clear()
		_f._path.clear()
		if _count < TIMES:
			_round(2)  # after the last one she sits down
		for what: String in ["food", "water"]:
			_p.needs.level[what] = maxf(minf(_p.needs.level[what], 14.0), _p.needs.level[what] - 16.0)
		_p.mind.hurt(6.0)
		_game.hint(["The plaster stays on. It gets warmer in here.", "She slept with it on. You did not.", "Another day under there. You have lost count."][_count - 1], 5.0)

	func crosses(_dt2: float) -> bool:
		_comes_up(lerpf(0.03, 0.05, smoothstep(0.0, 1.0, _t / LAPS)))
		if _t > LAPS + 0.6:
			_say("plaster counts", 3.6)
			_go("counts")
		return false

	## By its edge, at the back of her heel.
	func _edge() -> Vector3:
		return _patch * (Vector3(_on.x, 0.0, _on.y + PATCH.y) * _k)

	func counts(_dt2: float) -> bool:
		_hold_lap(1.0)
		_at_sole(0.05)
		_f.body.reach_point = _f.body.reach_point.lerp(_edge(), 0.08) if _f.body.reach_point != null else _f.body.hand_rest()
		if _t > COUNTS:
			_hold = _p.head()
			_go("rips")
			_game.sfx.play("foot_peel", _p.head(), 6.0, 1.4)
			_game.sfx.play("scrape", _p.head(), 4.0, 1.6)
			_p.voice.cry("hurt")
			_buzz(1.0, 0.8)
			for part in [BodyHealth.Part.THORAX, BodyHealth.Part.STOMACH, BodyHealth.Part.L_ARM, BodyHealth.Part.R_ARM, BodyHealth.Part.L_LEG, BodyHealth.Part.R_LEG]:
				_hurt(part, 11.0, "ripped off with her plaster")
			_p.mind.hurt(8.0)
			_p.fx.set_layer("plaster", 0.0)
			_game.sfx.muffle(0.0)
		return false

	## Off with it, before you hear "two".
	func rips(_dt2: float) -> bool:
		_hold_lap(1.0)
		var foot := press.now(1)
		var body := _f.body
		var off := _hold - foot.basis.y * 2.6 * _k
		var face := body.eye() + body.gaze() * 3.4 * _k
		var t := clampf(_t / RIP, 0.0, 1.0)
		var at := _hold.lerp(off, t).lerp(face, smoothstep(RIP, 2.0, _t))
		_eyes(at)
		_left.global_transform = Transform3D(_patch.basis, _patch.origin + _p.head() - _hold)
		body.reach_point = _left.global_transform * (Vector3(_on.x, 0.0, _on.y + PATCH.y) * _k)
		body.look_at_point = _p.head() if _t > 0.8 else _skin(foot)
		if _passes(2.4):
			_say("plaster off", 5.0)
		if _t > 5.4:
			_hold = _p.head()
			_patch = _left.global_transform
			_go("drops")
		return false

	func drops(_dt2: float) -> bool:
		_hold_lap(1.0)
		if _holds:
			var over := _put_down(_hold, _t / 1.9)
			_left.global_position = _patch.origin + _p.head() - _hold
			_f.body.reach_point = _patch.origin + (_p.head() - _hold) * 0.5 + _patch.basis * (Vector3(_on.x, 0, _on.y + PATCH.y) * _k)
			if over:
				_falls_off()
				_left.global_transform = Transform3D(Basis(Vector3.UP, 0.7), _p.global_position * Vector3(1, 0, 1) + Vector3(1.2 * _k, 0.4, 0.3 * _k) - Basis(Vector3.UP, 0.7) * (Vector3(_on.x, 0, _on.y) * _k))
		if _t > 3.2:
			_go("gets_up")
		return false


# --- In her bed -----------------------------------------------------------

class InBed extends Stuck:
	const SITS_IN := 1.6
	const LIES_IN := 2.4
	const STANDS_IN := 1.2

	var _stop := Bed.NIGHTSTAND_SIDE

	func _bed() -> Bed:
		return _f.kitchen.bedroom.bed

	func seated() -> bool:
		return phase in ["perches", "lies", "night", "wakes"]

	func stop(her: Friend) -> void:
		var was_in := her.body.bed > 0.0 or her.body.sit > 0.1
		super(her)
		her.body.loose_feet = false
		her.body.bed = 0.0
		her.body.sit = 0.0
		her.body.drowsy = 0.0
		_bed().phase = Bed.Phase.OUT
		_bed().friend = her
		_bed()._smooth_over()
		if was_in:
			her._place_at(Bed.BESIDE * _k, -PI / 2.0)

	## Beside her bed, with her back to it.
	func _at_the_bed(dt: float) -> bool:
		if _f._path.is_empty() and _f.body.ground.distance_to(Bed.BESIDE * _k) > 4.0 * _k and _places.is_empty() and _rest <= 0.0:
			_places = [Bed.BESIDE]
		if not _wanders(dt, 0.3):
			return false
		var away := _f.body.ground + Vector3(20, 0, 0) * _k
		_f._face(away, dt)
		return _f._facing(away) and _f._swing_foot < 0

	## Where that foot lies in her sleep.
	func _asleep_lay(i: int) -> Transform3D:
		var body := _f.body
		var front := body.lying_front()
		var up := body.lying_up()
		var lay := Basis(front.cross(up), up, -front) * Basis(Vector3.RIGHT, -0.7)
		lay = lay.orthonormalized()
		var high: float = body.rig.ankle_height if body.rig != null else FriendBody.ANKLE
		return Transform3D(lay, (body.bed_ankle(i) - lay * Vector3(0, high, 1.1)) * _k)

	func _perch(t: float) -> void:
		var body := _f.body
		body.ground = Vector3(lerpf(Bed.BESIDE.x, Bed.EDGE.x, t), 0, Bed.EDGE.z) * _k
		body.yaw = lerp_angle(body.yaw, -PI / 2.0, minf(1.0, _dt * 4.0))
		body.sit = t
		body.look_at_point = Vector3(4, 14, 68) * _k

	func _beside_bed(i: int) -> Vector3:
		return (Bed.BESIDE + Vector3(0, 0, 1.9 if i == 1 else -1.9)) * _k

	func perches(_dt2: float) -> bool:
		var t := smoothstep(0.0, 1.0, minf(1.0, _t / SITS_IN))
		_perch(t)
		var lay := Basis(Vector3.UP, -PI / 2.0)
		for i in 2:
			press.swing(i, _from[i], Transform3D(lay, _beside_bed(i)), t, 0.2 * _k)
		_in_there()
		if _t > SITS_IN:
			_f.sfx.play("thud", Bed.EDGE * _k, 2.0, 0.9)
			_f.body.edge_feet = [_beside_bed(0), _beside_bed(1)]
			_f.body.foot_yaw = [-PI / 2.0, -PI / 2.0]
			_f.body.bed_x = Bed.STOPS[_stop].x
			_f.body.bed_turn = Bed.STOPS[_stop].y
			_bed().friend = _f
			_go("lies")
		return false

	func lies(_dt2: float) -> bool:
		var body := _f.body
		body.sit = 1.0
		body.bed = smoothstep(0.0, 1.0, minf(1.0, _t / LIES_IN))
		body.loose_feet = true
		for i in 2:
			press.put(i, _asleep_lay(i))
		_in_there()
		_bed()._drape()
		if _t > LIES_IN + 0.1:
			_f.sfx.play("thud", Bed.STOPS[_stop].x * Vector3.RIGHT * _k, 4.0, 0.7)
			_go("night")
		return false

	func night(_dt2: float) -> bool:
		_go("wakes")
		return false

	func wakes(_dt2: float) -> bool:
		const UP := 1.8
		var body := _f.body
		if _t < UP:
			body.bed = 1.0 - smoothstep(0.0, 1.0, _t / UP)
			for i in 2:
				press.put(i, _asleep_lay(i))
			_bed()._drape()
			_in_there()
			return false
		body.bed = 0.0
		body.loose_feet = false
		var t := smoothstep(0.0, 1.0, minf(1.0, (_t - UP) / STANDS_IN))
		_perch(1.0 - t)
		for i in 2:
			press.put(i, Transform3D(Basis(Vector3.UP, -PI / 2.0), _beside_bed(i)))
		_in_there()
		if t < 1.0:
			return false
		body.sit = 0.0
		_bed()._smooth_over()
		_up_again()
		return false

	## Where you are while she moves. For whoever is on her foot.
	func _in_there() -> void:
		pass

	func _up_again() -> void:
		_go("alone")


## Stuck in the cream on her sole, inside a woollen sock, until morning.
class NightCream extends InBed:
	const PULLS := 3.6  # seconds the sock takes
	const LASTS := 46.0
	const STUFFY := 15.0  # seconds that the air in there lasts
	const PULL := 7.0  # and of pulling at the wool to get all of it back
	const CAUSE := "no air inside her sock"
	const CREAM := Color("fff3e6")

	var _air := 1.0
	var _sock: Node3D
	var _faints := 0
	var _dream := 0.0

	func _init(game: Node3D) -> void:
		super(game)
		id = "cream"

	func _fits() -> bool:
		return _is_near(30.0) and Kitchen.room_of(_p.global_position) == Kitchen.BEDROOM

	func begin(her: Friend) -> void:
		super(her)
		_air = 1.0
		_faints = 0
		_sock = null
		_on = SolePress.spot(1, 0.55)
		_say("cream comes")
		_go("comes" if _approach() else "nowhere")

	func nowhere(_dt2: float) -> bool:
		return true

	func _lands() -> void:
		_game.sfx.play("squelch", _p.head(), 2.0, 0.7)
		_p.goo.splat("spit", 0.35)
		_p.goo.shade(CREAM)
		_hurt(BodyHealth.Part.THORAX, 3.0, CAUSE)

	func _set_off() -> void:
		super()
		_ride.hangs = 0.12
		_talk = "cream walks"
		_places = [Bed.BESIDE]
		_game.hint("Foot cream. You stick in it.", 4.0)

	func _landed() -> void:
		super()
		_game.sfx.play("squelch", _p.head(), -3.0, Sfx.vary(0.6, 0.8))
		_buzz(0.6, 0.2)
		_hurt(BodyHealth.Part.THORAX, 1.5, CAUSE)

	func walks(dt: float) -> bool:
		_ride.give_back()
		var there := _at_the_bed(dt)
		_hangs_on(dt)
		if there and _f.body.step[1] < 0.0:
			_foot = press.now(1)
			_ride.give_back()
			_ride = null
			press.put(1, _foot)
			_say("cream sock")
			_build_sock()
			_go("pulls_on")
		return _t > 60.0

	## Knitted rings around her foot, wide enough for you under it.
	func _build_sock() -> void:
		_sock = _keep(Node3D.new())
		var wool := Toon.room(Toon.Kind.CLOTH, Color("f4ead8"), Color("d9b9a0"), 0.4)
		var sole: Footprint.Sole = Footprint.soles[1]
		var front := sole.origin.y if sole != null else -2.4
		var back := front + (sole.length * Footprint.Sole.CELL if sole != null else 4.8)
		var rings: Array[PackedVector3Array] = []
		const AROUND := 20
		const ALONG := 16
		for n in ALONG + 1:
			var t := float(n) / ALONG
			var z := lerpf(front - 0.18, back + 0.1, t)
			var row := sole.across(clampf(z, front + 0.4, back - 0.3)) if sole != null else Vector2(-0.9, 0.9)
			var high := minf(_top_of(z), 1.9) + 0.12
			var low := -0.42 / _k
			var ends := sqrt(clampf((z - front + 0.2) / 0.5, 0.0, 1.0))
			var ring := PackedVector3Array()
			for s in AROUND:
				var a := -TAU * s / AROUND
				var x := (row.x + row.y) * 0.5 + ((row.y - row.x) * 0.5 + 0.14) * ends * signf(cos(a)) * pow(absf(cos(a)), 0.7)
				var y := lerpf(low, high, 0.5) + (high - low) * 0.5 * ends * signf(sin(a)) * pow(absf(sin(a)), 0.7)
				ring.append(Vector3(x, y, z) * _k)
			rings.append(ring)
		_sock.add_child(Toon.loft(rings, wool))
		rings.reverse()
		_sock.add_child(Toon.loft(rings, wool))

	func _top_of(z: float) -> float:
		var high := 0.5
		for p in _f.body.foot_skin[1]:
			if absf(p.z - z) < 0.25:
				high = maxf(high, p.y)
		return high

	## Standing on her other leg, she pulls it over her toes, and over you.
	func pulls_on(_dt2: float) -> bool:
		var body := _f.body
		var up := smoothstep(0.0, 0.9, _t)
		var lay := _from[1].basis.orthonormalized() * Basis(Vector3.RIGHT, 0.12 * up)
		var foot := Transform3D(lay, _from[1].origin + (_f._forward() * 2.6 + Vector3.UP * 3.0) * _k * up)
		press.put(1, foot)
		body.ground = _ground - _right() * 1.2 * _k * up
		_f.lean(Vector2(0.25 * up, 0))
		body.look_at_point = foot.origin
		_eyes(_skin(foot, 0.1))
		press.spare_you(Vector3.UP)
		var t := smoothstep(0.9, PULLS, _t)
		_sock.global_transform = foot * Transform3D(Basis(), Vector3(0, 0, -5.4 * (1.0 - t)) * _k)
		_sock.visible = _t > 0.5
		body.reach_point = _sock.global_transform * (Vector3(0.9, 0.8, 2.3) * _k)
		if _passes(1.6) or _passes(2.6):
			_game.sfx.play("in_sock", _p.head(), 0.0, 0.9)
			_buzz(0.4, 0.3)
		_dark(smoothstep(0.55, 1.0, t))
		if _t > PULLS + 0.3:
			_say("cream night")
			_f.lean(Vector2.ZERO)
			body.reach_point = null
			_go("perches")
		return false

	func _dark(much: float) -> void:
		_p.fx.set_layer("sock", 0.96 * much, Color(0.02, 0.01, 0.015))
		_game.sfx.muffle(0.85 * much)

	func _in_there() -> void:
		if not _holds:
			return
		var foot := press.now(1) if phase in ["perches", "night"] else SolePress.foot_of(_f.body, 1)
		if _sock != null:
			_sock.global_transform = foot
			_sock.visible = _f.body.bed <= 0.0 or _f.body.bed >= 1.0
		var at := _skin(foot, 0.1 + 0.02 * sin(_t * 1.3))
		_eyes(_p.head().move_toward(at, 26.0 * _dt))
		_p.skin_near(SolePress.EYES)
		if phase in ["perches", "night"]:
			press.spare_eyes(foot.basis.y, 0.5, SolePress.EYES, [1])
		if phase != "wakes":
			_dark(1.0)

	func night(dt: float) -> bool:
		_f.body.bed = 1.0
		for i in 2:
			press.put(i, _asleep_lay(i))
		_bed()._drape()
		if _t <= dt:
			_dream = 6.0
			_game.hint("No air in here. Pull at the wool in front of your mouth.", 6.0)
		_in_there()
		if int(_t / 4.6) != int((_t - dt) / 4.6):
			_game.sfx.play("snore", _f.body.eye(), -8.0, randf_range(0.95, 1.05))
		_air = clampf(_air - dt / STUFFY + dt * _works() / PULL, 0.0, 1.0)
		_p.air = _air * Player.AIR
		if _works() > 0.4 and int(_t / 0.6) != int((_t - dt) / 0.6):
			_game.sfx.play("rustle", _p.head(), -8.0, 0.8)
		_dream -= dt
		if _dream <= 0.0:
			# She rubs her feet together in her sleep.
			_dream = randf_range(5.0, 9.0)
			_game.sfx.play("in_sock", _p.head(), 2.0, Sfx.vary(0.8, 0.95))
			_game.sfx.play("squelch", _p.head(), -4.0, 0.6)
			_buzz(0.8, 0.5)
			_hurt([BodyHealth.Part.THORAX, BodyHealth.Part.L_ARM, BodyHealth.Part.R_ARM].pick_random(), 5.0, CAUSE)
			_p.mind.hurt(3.0)
		if _air <= 0.0:
			_faints += 1
			_air = 0.75
			_p.fx.blackout = 1.0
			_p._blink = 3.0
			_p.mind.hurt(9.0)
			_hurt(BodyHealth.Part.THORAX, 9.0, CAUSE)
			_p.voice.cry("gasp")
			_game.hint("You passed out. It is still dark.", 3.0)
		if _t > LASTS:
			_say("cream morning")
			_go("wakes")
		return false

	func _up_again() -> void:
		_go("pulls_off")

	func pulls_off(_dt2: float) -> bool:
		var body := _f.body
		var up := smoothstep(0.0, 0.7, _t) * (1.0 - smoothstep(3.0, 3.8, _t))
		var lay := Basis(Vector3.UP, body.yaw)
		var foot := Transform3D(lay * Basis(Vector3.RIGHT, 0.12 * up), _from[1].origin * Vector3(1, 0, 1) + (_f._forward() * 2.6 + Vector3.UP * 1.2) * _k * up)
		press.put(1, foot)
		body.look_at_point = foot.origin
		var t := smoothstep(0.7, 2.0, _t)
		_sock.global_transform = foot * Transform3D(Basis(), Vector3(0, 0, -5.6 * t) * _k)
		_sock.visible = t < 1.0
		if _holds:
			_dark(1.0 - smoothstep(0.2, 0.8, t))
			var falls := smoothstep(2.1, 2.7, _t)
			var at := _skin(foot, 0.1)
			at.y = lerpf(at.y, 0.4, falls)
			_eyes(_p.head().move_toward(at, 26.0 * _dt))
			press.spare_you(Vector3.UP)
			if falls >= 1.0:
				_p.fx.set_layer("sock", 0.0)
				_falls_off()
				_say("cream off")
		if _t > 4.0:
			_f._place_at(body.ground, body.yaw)
			body.foot_lay = [null, null]
			_go("alone")
		return false

	func stop(her: Friend) -> void:
		super(her)
		_p.fx.set_layer("sock", 0.0)
