class_name FootChores
extends RefCounted
## Ordinary things in the house that she does with her bare feet, over and over, in a rhythm
## that you can learn: she dances, rolls her foot over a wooden roller, blocks the drain with
## her heel, bathes her feet, warms them at the heater, and kicks in her sleep. She doesn't
## know that you are there.


static func all(game: Node3D) -> Array[Trick]:
	return [Dance.new(game), Roller.new(game), Drain.new(game), FootBath.new(game), Radiator.new(game), BedEnd.new(game)]


# --- The dance ------------------------------------------------------------

## Barefoot to a record. A step comes with every beat, and the same steps come round again.
class Dance extends StuckTricks.Stuck:
	const FLOOR := Vector3(52.5, 0, 64)  # layout units, the free floor by the record player
	const WIDE := Vector2(3.5, 3.6)  # as far from there as she goes
	const BEATS := Vector2(1.25, 0.72)  # seconds from one to the next, at first and at last
	const ROUNDS := 7
	const COUNTS := 8
	const CAUSE := "danced on, under her bare foot"
	## Which foot comes down on which count, and where: across and ahead of her middle.
	const STEPS := [
		[[1, 1.9, 0.0], [0, -1.9, 0.0], [1, 1.9, 4.2], [0, -1.9, 0.0], [1, 1.9, 0.0], [0, -1.9, -3.6], [1, 1.9, 0.0], [0, -1.9, 0.0]],
		[[1, 5.2, 0.0], [0, 1.0, 0.6], [1, 4.8, 0.0], [0, 1.0, 0.0], [0, -5.2, 0.0], [1, -1.0, 0.6], [0, -4.8, 0.0], [1, 1.9, 0.0]],
		[[1, 1.9, 3.8], [0, -1.9, 3.8], [1, 5.0, 3.8], [0, -4.6, 3.8], [1, 1.9, 0.0], [0, -1.9, 0.0], [1, 1.9, -3.4], [0, -1.9, 0.0]],
	]

	var _beat := 0
	var _part := 0.0  # of this one
	var _long := 1.25
	var _plan: Array = STEPS[0]
	var _middle := Vector3.ZERO
	var _was_mid := Vector3.ZERO
	var _yaw := 0.0
	var _lay_from := Transform3D()
	var _lay_to := Transform3D()
	var _hit := -1  # the foot that has you
	var _hits := 0
	var _shove := Vector3.ZERO  # out of the way of the foot that comes down next to you
	var _near := false

	func _init(game: Node3D) -> void:
		super(game)
		id = "dance"

	func _fits() -> bool:
		var d := _p.global_position / _k - FLOOR
		return _in_reach() and absf(d.x) < WIDE.x + 4.0 and absf(d.z) < WIDE.y + 6.0

	func blind() -> bool:
		return true

	func begin(her: Friend) -> void:
		super(her)
		_hit = -1
		_hits = 0
		_beat = 0
		_middle = FLOOR * _k
		_places = [FLOOR]
		_plan = STEPS.pick_random()
		_say("dance comes")
		_go("fetches")

	func stop(her: Friend) -> void:
		super(her)
		her.kitchen.living.lounge.music = 0.0
		_hit = -1

	func fetches(dt: float) -> bool:
		if not _wanders(dt, 0.6):
			return _t > 40.0
		_f.kitchen.living.lounge.play_record()
		_say("dance begins")
		_game.hint("She steps on every beat, and the same steps come round again.\nLearn them.", 6.0)
		_f.body.foot_lay = [null, null]
		_middle = _f.body.ground
		_was_mid = _middle
		_yaw = _f.body.yaw
		_go("dances")
		_part = -2.0 * BEATS.x
		_long = BEATS.x
		_beat = -1
		return false

	func _next_beat() -> void:
		_beat += 1
		var round_ := _beat / COUNTS
		_long = lerpf(BEATS.x, BEATS.y, clampf(float(_beat) / (ROUNDS * COUNTS), 0.0, 1.0))
		var at: Array = _plan[_beat % COUNTS]
		if _beat % COUNTS == 0 and _beat > 0:
			# Turned another way, and nearer to you. The steps stay the same.
			_was_mid = _middle
			_turns_to_you()
			if round_ % 2 == 1:
				_say("dance sings", 3.5)
		var i: int = at[0]
		var lay := Basis(Vector3.UP, _yaw + (0.12 if i == 0 else -0.12))
		_near = false
		_lay_from = press.now(i)
		_lay_from.origin.y = 0.0
		_lay_to = Transform3D(lay, _middle + Basis(Vector3.UP, _yaw) * Vector3(at[1], 0, -at[2]) * _k)

	## A new round starts wherever one of its first steps comes down on you.
	func _turns_to_you() -> void:
		var you := _p.global_position * Vector3(1, 0, 1)
		var least := INF
		var from := _yaw
		for turn: float in [PI / 2.0, -PI / 2.0, PI]:
			for n in 4:
				var to := you - Basis(Vector3.UP, from + turn) * Vector3(_plan[n][1], 0, -_plan[n][2] - 0.4) * _k
				var off := (to / _k - FLOOR).clamp(Vector3(-WIDE.x, 0, -WIDE.y), Vector3(WIDE.x, 0, WIDE.y))
				var goal := ((FLOOR + off) * _k) * Vector3(1, 0, 1)
				var worse := goal.distance_to(to * Vector3(1, 0, 1)) + 0.5 * n + randf() * 0.4
				if worse < least:
					least = worse
					_middle = goal
					_yaw = from + turn

	func _step_of() -> int:
		return _plan[_beat % COUNTS][0]

	func dances(dt: float) -> bool:
		var body := _f.body
		_f._grace = 2.0
		_f._speed = 0.0
		_part += dt
		if _part >= 0.0 and _beat < 0:
			_next_beat()
			_part = 0.0
		if _beat < 0:
			for i in 2:
				press.put(i, press.now(i))
			return false
		var i := _step_of()
		var t := clampf(_part / _long, 0.0, 1.0)
		_move(i, t)
		var weight := press.now(1 - i).origin.lerp(press.now(i).origin, 0.5) * Vector3(1, 0, 1)
		body.ground = body.ground.lerp(weight, minf(1.0, dt * 6.0))
		body.yaw = rotate_toward(body.yaw, _yaw, dt * 3.0)
		_f.lean(Vector2(0.05 * sin(_t * 2.0), 0.12 * sin(PI * float(_beat) + t * PI)))
		body.look_at_point = body.ground + (_f._forward() * 20.0 + Vector3(0, 17.0 + 2.0 * sin(_t * 2.6), 0)) * _k
		body.reach_point = body.ground + (_right() * 7.0 + _f._forward() * 3.0 + Vector3(0, 19.0 + 3.0 * sin(_t * 2.6), 0)) * _k
		if _part < _long:
			return false
		_part -= _long
		_comes_down(i)
		if _p.health.dead:
			_go("notices")
		elif _beat + 1 >= ROUNDS * COUNTS:
			_go("bows")
		else:
			_next_beat()
		return false

	## Up, over, and straight down on the beat.
	func _move(i: int, t: float) -> void:
		var lay := Basis(_lay_from.basis.get_rotation_quaternion().slerp(_lay_to.basis.get_rotation_quaternion(), smoothstep(0.1, 0.7, t)))
		var at := _lay_from.origin.lerp(_lay_to.origin, smoothstep(0.12, 0.72, t))
		at.y = 0.02 + 1.7 * _k * smoothstep(0.0, 0.3, t) * (1.0 - smoothstep(0.62, 1.0, t))
		press.put(i, Transform3D(lay, at))
		_f.body.toe_grip[i] = 0.4 * (1.0 - t)
		if _hit == i:
			press.spare_you(Vector3.UP, 1.6, SolePress.EYES, [i])
			if t > 0.3 and _hits > 0:
				_let_you()
				_hit = -1
		elif _hit < 0 and t > 0.62 and not _p.held and _p.active and _p.global_position.y < 0.5 and _under_it(_p.head(), _lay_to, i):
			if at.y - (_p.head().y - _p.global_position.y) < 2.2:
				_hit = i
				_hold_you(Footprint.heel_way(_lay_to.basis.get_euler().y))
				_near = false
		if _hit < 0:
			if t > 0.6:
				_makes_room(i, t)
			for n in 2:
				if (n != i or t < 0.5) and press.now(n).origin.y < 1.7 and not _p.is_pinned and not _p.held and _p.global_position.y < 0.5:
					Footprint.keep_out(_p, press.now(n), n, _dt)
		if _hit >= 0:
			press.spare_you(Vector3.UP, 1.6, SolePress.EYES, [_hit])

	## A foot that comes down right next to you pushes you aside while it does.
	func _makes_room(i: int, t: float) -> void:
		if _p.held or not _p.active or _p.is_pinned or _p.global_position.y > 0.5:
			return
		if not _near:
			for n in 8:
				_near = _near or _under_it(_p.head() + Vector3(BRUSH, 0, 0).rotated(Vector3.UP, n * TAU / 8.0), _lay_to, i)
			if not _near or _under_it(_p.head(), _lay_to, i):
				_near = false
				return
			var out := Footprint.way_out(_p.global_position, _lay_to.origin * Vector3(1, 0, 1), _lay_to.basis.get_euler().y, i)
			_shove = out.normalized() * (minf(out.length(), 3.2) + BRUSH)
			_p.knock_down()
		if t < 0.95:
			_p.move_and_collide(_shove * _dt / (_long * 0.3))

	func _comes_down(i: int) -> void:
		var foot := press.now(i)
		_f.body.jolt(i, 0.5)
		_f.stepped.emit(foot.origin, 0.8)
		if _hit != i:
			_game.sfx.play("stomp", foot.origin, -3.0, Sfx.vary(0.95, 1.1))
			if _near:
				_buzz(1.0, 0.4)
				_p.mind.hurt(1.0)
			_near = false
			return
		_hits += 1
		_game.sfx.tread(_p.head(), 2.0, 0.9)
		_buzz(1.0, 0.6)
		_dirty()
		_p.mind.hurt(6.0)
		if _hits >= 2 or _p.health.hp[BodyHealth.Part.THORAX] < 25.0:
			_game.sfx.play("crush", _p.head(), 4.0, 0.9)
			_f.bloody(i, _p.under_middle(), 0.6)
			_p.health.damage(BodyHealth.Part.THORAX, 999.0, CAUSE)
			return
		_snap([BodyHealth.Part.L_ARM, BodyHealth.Part.R_ARM].pick_random(), CAUSE)
		_hurt(BodyHealth.Part.THORAX, 32.0, CAUSE)
		_hurt(BodyHealth.Part.STOMACH, 20.0, CAUSE)
		_hurt([BodyHealth.Part.L_LEG, BodyHealth.Part.R_LEG].pick_random(), 20.0, CAUSE)

	func notices(_dt2: float) -> bool:
		if _hit >= 0:
			press.spare_you(Vector3.UP, 1.6, SolePress.EYES, [_hit])
		if _passes(1.0):
			_say("dance crunch")
		return _t > 4.0

	func bows(_dt2: float) -> bool:
		var body := _f.body
		if _passes(0.2):
			_say("dance ends")
			body.reach_point = null
			_f.lean(Vector2.ZERO)
		if _hit >= 0:
			press.spare_you(Vector3.UP, 1.6, SolePress.EYES, [_hit])
		if _t < 1.0:
			return false
		var i := 0 if _hit != 0 else 1
		var other := press.now(1 - i).origin
		body.ground = _ground.lerp((other + _right() * (1.9 if i == 1 else -1.9) * _k * 1.0) * Vector3(1, 0, 1), smoothstep(1.0, 2.0, _t))
		if _step(i, Transform3D(Basis(Vector3.UP, body.yaw), (other + _right() * (3.8 if i == 1 else -3.8) * _k) * Vector3(1, 0, 1)), _t - 1.0, 1.0):
			if _hit >= 0:
				_let_you()
				_hit = -1
			return _t > 2.4
		return false


# --- The foot roller ------------------------------------------------------

## A wooden roller with ridges, forward and back under her foot, for a whole film. You lie in
## its way.
class Roller extends SoleTricks.OnSofa:
	const ROUND := 0.42  # layout units
	const RIDGE := 0.035
	const HALF := 1.7  # half as long as it is
	const SWINGS := 1.25  # and how far it goes to either side
	const PERIOD := Vector2(5.2, 3.0)  # seconds there and back
	const PASSES := 26
	const SLIPS := 9.0  # seconds of crawling, while it is at the far end
	const CAUSE := "rolled out flat under her foot roller"
	const BREAKS := {5: BodyHealth.Part.R_LEG, 10: BodyHealth.Part.L_ARM, 15: BodyHealth.Part.L_LEG, 20: BodyHealth.Part.R_ARM}

	var _wood: Node3D
	var _turn := 0.0
	var _at_z := 0.0  # metres, where it is
	var _y := 0.0
	var _angle := 0.0
	var _mid := Vector3.ZERO  # of its path
	var _x := 0.0
	var _side := 1.0
	var _last := 0.0

	func _init(game: Node3D) -> void:
		super(game)
		id = "roller"

	func begin(her: Friend) -> void:
		super(her)
		way = "plain"
		_angle = 0.0
		_last = 0.0
		_say("roller comes")

	func stop(her: Friend) -> void:
		super(her)
		her.kitchen.living.lounge.switch_tv(false)
		_game.sfx.muffle(0.0)
		if _wood != null:
			_wood.queue_free()
			_wood = null

	func _build() -> void:
		_wood = Node3D.new()
		_game.add_child(_wood)
		var beech := Toon.room(Toon.Kind.WOOD, Color("d99a5c"), Color("c07f45"), 0.8)
		var dark := Toon.room(Toon.Kind.WOOD, Color("a86a38"))
		var profile := PackedVector2Array([Vector2(0.001, -HALF)])
		var n := 0
		var y := -HALF
		while y < HALF - 0.01:
			# Ridge after ridge.
			profile.append(Vector2(ROUND, y + 0.02))
			profile.append(Vector2(ROUND + RIDGE, y + 0.07))
			profile.append(Vector2(ROUND + RIDGE, y + 0.12))
			profile.append(Vector2(ROUND, y + 0.17))
			y += 0.2
			n += 1
		profile.append(Vector2(0.001, HALF))
		var scaled := PackedVector2Array()
		for p in profile:
			scaled.append(p * _k)
		var roll := Toon.lathe(scaled, beech, 28)
		roll.rotation.z = -PI / 2.0
		_wood.add_child(roll)
		for i in 6:
			var strip := Toon.box(Vector3(HALF * 1.98, 0.03, 0.05) * _k, dark)
			strip.rotation.x = i * TAU / 6.0
			strip.position = Vector3(0, cos(i * TAU / 6.0), sin(i * TAU / 6.0)) * (ROUND + 0.005) * _k
			_wood.add_child(strip)

	func sat(_dt2: float) -> bool:
		_f.body.look_at_point = Vector3(75, 16, 40) * _k
		if _passes(0.05):
			_say("roller sits")
			_f.kitchen.living.lounge.switch_tv(true)
			_build()
			# It comes out from under the sofa with her toes.
			_mid = Vector3(_p.global_position.x if _here() else 70.4 * _k, 0, clampf(_p.global_position.z if _here() else 75.6 * _k, 75.0 * _k, 76.2 * _k))
			_x = _mid.x
			_side = 1.0 if _mid.x < 70.4 * _k else -1.0
			_at_z = 80.0 * _k
		if _t < 0.4:
			return false
		var t := smoothstep(0.4, 2.6, _t)
		_at_z = lerpf(80.0 * _k, _mid.z + SWINGS * _k, t)
		_lift(true)
		_under_foot(t)
		if _t > 2.7:
			_go("rolls")
		return false

	## As high as it has to be to go over you.
	func _lift(yours: bool) -> void:
		var out := (ROUND + RIDGE) * _k + 0.02
		_y = out
		if yours and _p.global_position.y < 0.5 and not _p.held:
			var d := _p.head() - Vector3(_mid.x, 0, _at_z)
			if absf(d.x) < (HALF + 0.12) * _k:
				var near := absf(d.z)
				if near < out:
					_y = maxf(_y, _p.head().y + sqrt(out * out - near * near) + 0.012)
				var far := Vector2(d.y - _y, d.z).length() - (ROUND + RIDGE) * _k
				_p.skin_near(maxf(0.008, far))
		_wood.global_transform = Transform3D(Basis(Vector3.RIGHT, _angle), Vector3(_mid.x, _y, _at_z))

	## Her sole goes twice as far as the wood under it.
	func _under_foot(t := 1.0) -> void:
		var d := _at_z - _mid.z
		var on := SolePress.spot(1, clampf(0.52 + d / (4.8 * _k), 0.12, 0.8))
		var lay := Basis(Vector3.UP, 0.05) * Basis(Vector3.RIGHT, 0.1 * sin(d / _k))
		var there := Vector3(_mid.x, _y + (ROUND + RIDGE) * _k + 0.02, _at_z)
		var goal := Transform3D(lay, SolePress.over(1, lay, on, there, 0.0))
		press.put(1, goal if t >= 1.0 else press.now(1).interpolate_with(goal, minf(1.0, _dt * 3.0 + t * t)))
		_f.body.toe_grip[1] = 0.2 + 0.2 * sin(_t * 2.0)
		_f.body.ground = Sofa.SEAT * _k

	func rolls(dt: float) -> bool:
		_f.body.look_at_point = Vector3(75 + 3.0 * sin(_t * 0.4), 16, 40) * _k
		var share := clampf(float(_count) / PASSES, 0.0, 1.0)
		_turn += dt * TAU / lerpf(PERIOD.x, PERIOD.y, share)
		var was := _at_z
		_at_z = _mid.z + SWINGS * _k * cos(_turn)
		_angle += (_at_z - was) / (ROUND * _k)
		if not _holds and _p.global_position.y < 0.5 and not _p.held and _p.active and not _p.health.dead:
			var d := _p.head() - Vector3(_mid.x, 0, _at_z)
			if absf(d.x) < (HALF + 0.25) * _k and absf(d.z) < 2.6:
				_hold_you(Vector3.RIGHT * -_side)
				_free = 0.0
				_x = _p.head().x
				_game.hint("Her roller. Crawl aside while it is at the far end.", 5.0)
		if _holds:
			_beneath(dt, was, share)
		_lift(true)
		_under_foot()
		if int(_turn / 0.7) != int((_turn - dt) / 0.7):
			_game.sfx.play("roll", Vector3(_mid.x, 0, _at_z), -4.0, Sfx.vary(0.7, 0.8))
		if _passes(20.0) or _passes(52.0):
			_say("roller on")
		if _p.health.dead:
			return _t > 4.0 and _over_for(dt)
		if _t > (74.0 if _count > 0 else 26.0) and cos(_turn) > 0.95 and not _holds:
			_say("roller ends")
			_go("rolls_away")
		return false

	var _dead_for := 0.0

	func _over_for(dt: float) -> bool:
		_dead_for += dt
		return _dead_for > 4.0

	func _beneath(dt: float, was: float, share: float) -> void:
		var d := _p.head().z - _at_z
		var before := _p.head().z - was
		var on_you := 1.0 - smoothstep(0.35, 1.5, absf(d))
		_p.squashed = lerpf(0.34, 0.2, on_you)
		_p.flattened = maxf(0.6 * share, lerpf(0.4, 0.5, on_you))
		_p.fx.set_layer("sole", 0.35 * on_you, Color(0.3, 0.05, 0.02))
		_game.sfx.muffle(0.4 * on_you)
		if on_you > 0.3:
			_buzz(on_you, 0.05)
		if absf(d) > 0.7 * _k:
			_free = minf(1.0, _free + dt * _works() / SLIPS)
		var x := _x + _side * (HALF + 0.3) * _k * _free
		_p.global_position.x += clampf(x - _p.head().x, -6.0 * dt, 6.0 * dt)
		if signf(d) != signf(before):
			_count += 1
			var part: int = [BodyHealth.Part.THORAX, BodyHealth.Part.STOMACH, BodyHealth.Part.L_ARM, BodyHealth.Part.R_LEG, BodyHealth.Part.THORAX].pick_random()
			_game.sfx.play("press", _p.head(), 0.0, Sfx.vary(0.75, 0.95))
			_game.sfx.play("strain", _p.head(), -2.0, Sfx.vary(0.8, 1.0))
			_hurt(part, 3.0 + 6.0 * share, CAUSE)
			_hurt(BodyHealth.Part.HEAD, 1.0 + 1.5 * share, CAUSE)
			_p.mind.hurt(2.0)
			if BREAKS.has(_count):
				_snap(BREAKS[_count], CAUSE)
			if _count >= PASSES:
				_game.sfx.play("crush_slow", _p.head(), 3.0)
				_f.bloody(1, _p.under_middle(), 0.4)
				_p.health.damage(BodyHealth.Part.THORAX, 999.0, CAUSE)
				_say("roller crunch")
				_dead_for = 0.0
				return
		if _free >= 1.0 and absf(d) > 0.7 * _k and absf(_p.head().x - x) < 0.1:
			_let_you()
			_game.hint("You are out from under it.", 3.0)

	func _works() -> float:
		return clampf((maxf(_p.hand_speed(), _p.struggle_speed() * 0.6) - 0.7) / 1.3, 0.0, 1.0)

	## Back under the sofa with it.
	func rolls_away(_dt2: float) -> bool:
		var was := _at_z
		_at_z = lerpf(_mid.z + SWINGS * _k, 80.0 * _k, smoothstep(0.0, 1.6, _t))
		_angle += (_at_z - was) / (ROUND * _k)
		_lift(true)
		if _t < 1.0:
			_under_foot()
		else:
			press.swing(1, _from[1], Transform3D(Basis(), _home(1).origin), clampf((_t - 1.0) / 0.9, 0.0, 1.0), 0.5 * _k)
			if _t - _dt < 1.0:
				_from[1] = press.now(1)
		if _t > 2.0:
			_wood.visible = false
			_f.kitchen.living.lounge.switch_tv(false)
			_go("rises")
		return false


# --- The drain ------------------------------------------------------------

## In the shower. Her heel stands on the drain and you are under it, and the water has nowhere
## to go.
class Drain extends StuckTricks.Stuck:
	const OUTSIDE := Vector3(63.5, 0, 3.5)
	const RISES := 0.05  # metres a second
	const SHIFTS := [10.0, 12.0, 14.0]  # seconds until she stands on the other leg
	const LIGHT := 3.2  # seconds she does that for
	const SLIPS := 5.0
	const DEEPEST := 0.72
	const CAUSE := "drowned in the shower, under her heel"

	var _pool: MeshInstance3D
	var _rain: Node3D
	var _deep := 0.0
	var _breath := Player.AIR
	var _due := 0.0
	var _gulp := 0.0

	func _init(game: Node3D) -> void:
		super(game)
		id = "drain"

	func _fits() -> bool:
		var at := _p.global_position
		return absf(at.y - _top()) < 0.6 and ((at - Bathroom.DRAIN * _k) * Vector3(1, 0, 1)).length() < 2.0 * _k and _p.active and not _p.held

	func _top() -> float:
		return 0.35 * _k

	func begin(her: Friend) -> void:
		super(her)
		_level = _top()
		_low_at = 1.5
		_on = SolePress.spot(1, 0.14)
		_deep = 0.0
		_breath = Player.AIR
		_say("drain comes")
		her._path = her.kitchen.path(her.body.ground, OUTSIDE * _k)
		_go("walks_in")

	func stop(her: Friend) -> void:
		var inside := her.body.perch > 0.0 or phase in ["steps_in", "steps_out"]
		super(her)
		_pool = null
		_rain = null
		_level = 0.0
		if inside:
			her._place_at(OUTSIDE * _k, PI / 2.0)

	func walks_in(dt: float) -> bool:
		_f._walk(dt, 6.6 * _k)
		_f.body.look_at_point = _f.body.ground + (_f._forward() * 30.0 + Vector3(0, 12, 0)) * _k
		if not _f._path.is_empty():
			_t = 0.0
			return false
		var to := Vector3(80, 0, -4) * _k
		_f._face(to, dt)
		if _f._facing(to) and _f._swing_foot < 0 and _t > 0.4:
			_f.body.yaw = -PI / 2.0
			_go("steps_in")
		return _t > 8.0

	func _stands() -> Vector3:
		return Vector3(Bathroom.DRAIN.x - 5.4, 0, Bathroom.DRAIN.z - 1.9) * _k

	func steps_in(_dt2: float) -> bool:
		const EACH := 1.0
		var body := _f.body
		var lay := Basis(Vector3.UP, -PI / 2.0)
		var goal := _stands()
		body.yaw = -PI / 2.0
		var t := smoothstep(0.2, EACH * 2.0, _t)
		body.ground = _ground.lerp(goal, t) * Vector3(1, 0, 1) + Vector3.UP * _top() * t
		body.perch = body.ground.y / _k
		body.look_at_point = Vector3(82, 20, -4) * _k
		if _step(0, Transform3D(lay, goal - _right() * 1.9 * _k + Vector3.UP * _top()), _t, EACH, 1.4):
			_step(1, Transform3D(lay, goal + _right() * 1.9 * _k + Vector3.UP * _top()), _t - EACH, EACH, 1.4)
		if _t < EACH * 2.0 + 0.3:
			return false
		_aim = _p.global_position * Vector3(1, 0, 1)
		_go("treads")
		return false

	func treads(_dt2: float) -> bool:
		if not _fits() and not _holds and _t < 0.1:
			_at = Bathroom.DRAIN * _k
		if _t <= _dt:
			_water_on()
		_p.skin_near(SolePress.EYES)
		if _tread(TREADS):
			if _holds:
				_f.body.jolt(1, 0.3)
				_creak(0.4)
				_hurt(BodyHealth.Part.THORAX, 6.0, CAUSE)
				_game.hint("Her heel is on the drain, and on you.\nWriggle when she lifts it.", 6.0)
			_go("settles")
		_f.body.ground.y = _top()
		return false

	func settles(_dt2: float) -> bool:
		if _holds:
			press.spare_you(Vector3.UP)
		if not _settle(1.0):
			return false
		_f.body.ground.y = _top()
		_due = SHIFTS[0]
		_count = 0
		_say("drain washes")
		_go("washes")
		return false

	func _water_on() -> void:
		var wet := StandardMaterial3D.new()
		wet.albedo_color = Color(0.55, 0.78, 0.86, 0.42)
		wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wet.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		wet.cull_mode = BaseMaterial3D.CULL_DISABLED
		_pool = Toon.mesh(null, wet)
		var ball := SphereMesh.new()
		ball.radius = 1.0
		ball.height = 2.0
		ball.is_hemisphere = false
		_pool.mesh = ball
		_keep(_pool)
		_rain = _keep(Node3D.new())
		var drop := StandardMaterial3D.new()
		drop.albedo_color = Color(0.85, 0.95, 1.0, 0.55)
		drop.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		drop.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		for i in 26:
			var line := Toon.mesh(null, drop)
			var long := CylinderMesh.new()
			long.top_radius = 0.02 * _k
			long.bottom_radius = 0.03 * _k
			long.height = 3.2 * _k
			long.radial_segments = 5
			line.mesh = long
			line.set_meta("at", Vector2.RIGHT.rotated(i * 2.4) * sqrt(i / 26.0) * 3.6 + Vector2(78.4, -4.0))
			line.set_meta("off", randf() * 30.0)
			_rain.add_child(line)

	func _waters(dt: float) -> void:
		if _pool == null:
			return
		# At this size it stands like a drop, and does not run off.
		_pool.global_position = Vector3(Bathroom.DRAIN.x + 0.6, 0.35, Bathroom.DRAIN.z) * _k
		var wide := 2.0 + 5.2 * smoothstep(0.0, 0.4, _deep)
		_pool.scale = Vector3(wide * _k, maxf(0.01, _deep * 1.02), wide * _k)
		_pool.visible = _deep > 0.015
		for line in _rain.get_children():
			var at: Vector2 = line.get_meta("at")
			var y := 36.0 - fmod(line.get_meta("off") + _f._time * 62.0, 34.0)
			line.global_position = Vector3(at.x, y, at.y) * _k
			line.visible = not (Vector2(_p.head().x, _p.head().z).distance_to(at * _k) < 1.2 and y < 6.0)
		if int(_f._time / 0.8) != int((_f._time - dt) / 0.8):
			_game.sfx.play("spray", Vector3(78, 6, -4) * _k, -6.0, Sfx.vary(0.85, 0.95))

	func tick(her: Friend, dt: float) -> bool:
		var over := super(her, dt)
		if not over and her.trick == self:
			_waters(dt)
		return over

	func washes(dt: float) -> bool:
		var body := _f.body
		body.ground.y = _top()
		body.perch = body.ground.y / _k
		var since := _t - _due
		var up := smoothstep(0.0, 0.5, since) * (1.0 - smoothstep(LIGHT - 0.5, LIGHT, since))
		# She lets her weight off that heel, and what was held back runs away.
		_tilt(0.3 * up)
		var blocked := up < 0.1 and _holds
		_deep = clampf(_deep + dt * (RISES if blocked else -0.32), 0.0, DEEPEST)
		body.ground = _ground - _right() * 0.7 * up * _k
		body.ground.y = _top()
		var scrub := Vector3(sin(_t * 5.0), cos(_t * 5.0) * 0.6, 0.0) * 0.7
		body.reach_point = body.eye() + (_right() * 2.2 - _f._forward() * 1.0 + Vector3.UP * 1.6 + scrub) * _k
		body.look_at_point = body.ground + (_f._forward() * 14.0 + Vector3(0, 23, 0)) * _k
		if _passes(15.0) or _passes(34.0):
			_say("drain sings")
		if _holds:
			press.spare_you(Vector3.UP, 0.9)
			_p.squashed = lerpf(0.27, 0.34, up)
			if up > 0.4:
				_free += dt * _works() / SLIPS
				_buzz(0.4 * _works(), 0.03)
			_under_water(dt)
			if _free >= 1.0:
				_go("slips_out")
				return false
		if since > LIGHT:
			_count += 1
			_due = _t + (SHIFTS[_count] if _count < SHIFTS.size() else 30.0)
			if _holds:
				_f.body.jolt(1, 0.3)
				_creak(0.5)
				_hurt(BodyHealth.Part.THORAX, 7.0, "her heel")
		if _p.health.dead:
			if _gulp <= 0.0:
				_gulp = _t
				_say("drain clogged")
			return _t > _gulp + 5.0
		if _t > 50.0 and not _holds:
			_go("steps_out")
		return false

	func _under_water(dt: float) -> void:
		var under := _p.head().y - _p.global_position.y < _deep
		_p.fx.set_layer("water", 0.4 if under else 0.0, Color(0.1, 0.35, 0.45))
		_game.sfx.muffle(0.8 if under else 0.0)
		if not under:
			_breath = minf(Player.AIR, _breath + dt * 3.0)
			return
		_breath -= dt
		_p.air = maxf(0.0, _breath)
		if int(_t / 0.9) != int((_t - dt) / 0.9):
			_game.sfx.play("splash", _p.head(), -12.0, Sfx.vary(0.5, 0.6))
		if _breath < 0.0:
			_p.health.damage(BodyHealth.Part.THORAX, 9.0 * dt, CAUSE)
			_p.health.damage(BodyHealth.Part.HEAD, 9.0 * dt, CAUSE)
			_buzz(0.7, 0.03)

	## Out from under her heel, across her arch.
	func slips_out(dt: float) -> bool:
		_tilt(0.3)
		_deep = maxf(0.0, _deep - dt * 0.32)
		press.spare_you(Vector3.UP, 0.9)
		_p.global_position += (-_right() * 1.6 + -_f._forward() * 0.6).normalized() * -5.0 * dt
		_f.body.ground.y = _top()
		if _t < 0.9:
			return false
		_p.fx.set_layer("water", 0.0)
		_let_you()
		_say("drain runs")
		_go("finishes")
		return false

	func finishes(_dt2: float) -> bool:
		_deep = maxf(0.0, _deep - _dt * 0.3)
		var t := smoothstep(0.0, 0.6, _t)
		_f.body.reach_point = null
		_tilt(0.3 * (1.0 - t))
		_f.body.ground.y = _top()
		if _t > 2.5:
			_go("steps_out")
		return false

	func steps_out(_dt2: float) -> bool:
		const EACH := 1.0
		var body := _f.body
		var lay := Basis(Vector3.UP, -PI / 2.0)
		var goal := OUTSIDE * _k
		_deep = maxf(0.0, _deep - _dt * 0.3)
		var t := smoothstep(0.2, EACH * 2.0, _t)
		body.reach_point = null
		body.ground = (_ground * Vector3(1, 0, 1)).lerp(goal, t) + Vector3.UP * _top() * (1.0 - t)
		body.perch = body.ground.y / _k
		body.look_at_point = body.ground + (_f._forward() * 20.0 + Vector3(0, 14, 0)) * _k
		if _step(1, Transform3D(lay, goal + _right() * 1.9 * _k), _t, EACH, 1.4):
			_step(0, Transform3D(lay, goal - _right() * 1.9 * _k), _t - EACH, EACH, 1.4)
		if _t < EACH * 2.0 + 0.2:
			return false
		body.perch = 0.0
		return true


# --- The foot bath --------------------------------------------------------

## A tub of hot, cloudy water before the sofa. You come into it on her sole.
class FootBath extends SoleTricks.OnSofa:
	const TUB := Vector3(3.6, 1.75, 3.2)  # layout units: half its width, its height, half its length
	const BESIDE := 10.0
	const LEVELS := [0.95, 1.2, 1.45, 1.62]
	const PLUNGE := Vector2(7.0, 4.6)  # seconds from one foot that comes down in it to the next
	const CLIMBS := 6.0  # seconds of climbing, once it is full
	const FLOATS := 0.16  # metres from the water to your eyes
	const CAUSE := "her foot bath"
	const MILK := Color(0.93, 0.86, 0.9, 0.93)

	var _tub: Node3D
	var _water: MeshInstance3D
	var _kettle: Node3D
	var _stream: MeshInstance3D
	var _at_tub := Vector3.ZERO
	var _full := 0.0  # layout units
	var _next := 0.0
	var _foot_up := -1
	var _up_since := 0.0
	var _dunk := 0.0
	var _breath := Player.AIR
	var _pours := -1.0
	var _here_now := Vector3.ZERO
	var _drift := Vector3.ZERO

	func _init(game: Node3D) -> void:
		super(game)
		id = "footbath"

	func begin(her: Friend) -> void:
		super(her)
		way = "plain"
		_on = SolePress.spot(1, 0.55)
		_full = LEVELS[0]
		_dunk = 0.0
		_breath = Player.AIR
		_pours = -1.0
		_foot_up = -1
		_build_tub()
		_say("bath comes")

	func stop(her: Friend) -> void:
		super(her)
		for n in [_tub, _kettle]:
			if n != null:
				n.queue_free()
		_tub = null
		_kettle = null
		_game.sfx.muffle(0.0)
		_p.fx.set_layer("water", 0.0)

	func _build_tub() -> void:
		_tub = Node3D.new()
		_game.add_child(_tub)
		var tin := Toon.room(Toon.Kind.PAINT, Color("8fc7d9"))
		var inside := Toon.room(Toon.Kind.PAINT, Color("f6fbfd"))
		var ring := func(grow: float, y: float) -> PackedVector3Array:
			return Toon.slab(Vector2(TUB.x + grow, TUB.z + grow) * _k, 1.2 * _k, Vector3(0, y, 0) * _k, 7)
		var outer: Array[PackedVector3Array] = [ring.call(-0.3, 0.0), ring.call(0.12, TUB.y), ring.call(0.22, TUB.y + 0.08), ring.call(0.0, TUB.y + 0.08)]
		_tub.add_child(Toon.loft(outer, tin))
		var inner: Array[PackedVector3Array] = [ring.call(0.0, TUB.y + 0.08), ring.call(-0.35, 0.12)]
		_tub.add_child(Toon.loft(inner, inside))
		var floor_ := Toon.box(Vector3((TUB.x - 0.5) * 2.0, 0.1, (TUB.z - 0.5) * 2.0) * _k, inside)
		floor_.position.y = 0.09 * _k
		_tub.add_child(floor_)
		var milk := StandardMaterial3D.new()
		milk.albedo_color = MILK
		milk.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		milk.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		milk.cull_mode = BaseMaterial3D.CULL_DISABLED
		_water = Toon.box(Vector3((TUB.x - 0.12) * 2.0, 0.02, (TUB.z - 0.12) * 2.0) * _k, milk)
		_tub.add_child(_water)
		# A towel hangs over its edge. That is your way down.
		var towel := Toon.bevel(Vector3(0.12, TUB.y + 0.1, 2.0) * _k, Toon.room(Toon.Kind.CLOTH, Color("ffd9a8"), Color.WHITE, 0.7), 0.05 * _k)
		towel.position = Vector3(TUB.x + 0.3, TUB.y * 0.5 + 0.1, 0) * _k
		_tub.add_child(towel)
		_kettle = Node3D.new()
		_game.add_child(_kettle)
		var enamel := Toon.room(Toon.Kind.PAINT, Color("e86a5c"))
		var pot := Toon.ball(1.5 * _k, enamel)
		pot.scale = Vector3(1, 0.9, 1)
		_kettle.add_child(pot)
		_kettle.add_child(Toon.cord(PackedVector3Array([Vector3(-1.0, 0.2, 0) * _k, Vector3(-2.0, 0.7, 0) * _k, Vector3(-2.7, 1.4, 0) * _k]), 0.22 * _k, enamel))
		var bow := PackedVector3Array()
		for i in 9:
			var a := PI * i / 8.0
			bow.append(Vector3(cos(a) * 1.1, 1.2 + sin(a) * 1.0, 0) * _k)
		_kettle.add_child(Toon.cord(bow, 0.12 * _k, Toon.room(Toon.Kind.PAINT, Color("3a3040"))))
		_stream = Toon.cylinder(0.16 * _k, 1.0, milk)
		_game.add_child(_stream)
		_stream.visible = false
		_stream.reparent(_kettle)
		_kettle.visible = false

	## In front of her in both arms, on the way.
	func _carry_tub(low := 0.0) -> void:
		var ahead := _f._forward()
		_at_tub = _f.body.ground + (ahead * 5.6 + Vector3(0, lerpf(9.0, 0.0, low), 0)) * _k
		_tub.global_transform = Transform3D(Basis(Vector3.UP, _f.body.yaw), _at_tub)
		_f.body.reach_point = _at_tub + (_right() * (TUB.x + 0.1) + Vector3(0, TUB.y, 0)) * _k
		_level_out()

	func _level_out() -> void:
		_water.position.y = _full * _k

	func comes(dt: float) -> bool:
		var over := super(dt)
		_carry_tub()
		return over

	func sits(_dt2: float) -> bool:
		# It goes down beside where her feet will be, before she lets herself drop.
		const PUTS := 1.5
		if _t < PUTS + 0.2:
			var t := smoothstep(0.0, PUTS, _t)
			_f.body.bend = 0.75 * t
			var side := Vector3((Sofa.FEET.x + BESIDE) * _k, 0, 75.0 * _k)
			if _t <= _dt:
				_here_now = _tub.global_position
			_at_tub = _here_now.lerp(side, t)
			_at_tub.y = lerpf(_here_now.y, 0.02, t)
			_tub.global_transform = Transform3D(Basis(), _at_tub)
			_f.body.reach_point = _at_tub + Vector3(-TUB.x, TUB.y, 0) * _k
			_level_out()
			if _t + _dt >= PUTS + 0.2:
				_f.sfx.play("thud", _at_tub, 0.0, 0.9)
				_f.body.bend = 0.0
				_f.body.reach_point = null
				_sit_from = _t + _dt
			return false
		_t -= _sit_from
		var over := super(_dt2)
		if phase == "sits":
			_t += _sit_from
		return over

	var _sit_from := 0.0

	func sat(_dt2: float) -> bool:
		_f.body.look_at_point = _at_tub
		if _passes(0.2):
			_say("bath sits")
		if _t < 1.2:
			return false
		if not _here():
			if _t > 12.0:
				_go("dips")
			return false
		_go("treads")
		return false

	## On her way into the tub that foot comes down once more, and you stay on it.
	func treads(_dt2: float) -> bool:
		var over := _tread(1.9)
		_f.body.ground = Sofa.SEAT * _k
		if over:
			if _holds:
				_game.sfx.play("sole_press", _p.head(), 0.0, 0.9)
				_hurt(BodyHealth.Part.THORAX, 6.0, CAUSE)
				_dirty()
			_go("dips")
		return false

	func _in_tub(i: int) -> Transform3D:
		return Transform3D(Basis(Vector3.UP, 0.08 if i == 0 else -0.08), Vector3(Sofa.FEET.x + (1.45 if i == 1 else -1.45), 0.16, Sofa.FEET.z + 0.15) * _k)

	## Both feet up, the tub slides in under them, and down they go.
	func dips(dt: float) -> bool:
		const UP := 1.3
		const SLIDES := 3.1
		const DOWN := 5.2
		var body := _f.body
		body.ground = Sofa.SEAT * _k
		body.look_at_point = _at_tub
		if _t < SLIDES:
			for i in 2:
				var above := _in_tub(i)
				above.origin.y = (TUB.y + 1.5) * _k
				var t := smoothstep(0.0, 1.0, clampf(_t / UP, 0.0, 1.0))
				var at := _from[i].origin.lerp(above.origin, smoothstep(0.35, 1.0, t))
				at.y = lerpf(_from[i].origin.y, above.origin.y, smoothstep(0.0, 0.7, t))
				press.put(i, Transform3D(Basis(_from[i].basis.get_rotation_quaternion().slerp(above.basis.get_rotation_quaternion(), t)), at))
		else:
			var t := smoothstep(SLIDES, DOWN, _t)
			for i in 2:
				var there := _in_tub(i)
				there.origin.y = lerpf((TUB.y + 1.5) * _k, there.origin.y, t)
				press.put(i, there)
		var slid := smoothstep(UP, SLIDES - 0.1, _t)
		var side := Vector3((Sofa.FEET.x + BESIDE) * _k, 0.02, 75.0 * _k)
		_at_tub = side.lerp(Vector3(Sofa.FEET.x * _k, 0.02, Sofa.FEET.z * _k), slid)
		_tub.global_position = _at_tub
		if _t > 0.6 and _t < SLIDES + 0.3:
			body.reach_point = _at_tub + Vector3(TUB.x, TUB.y, 0) * _k
		else:
			body.reach_point = null
		_level_out()
		if _passes(UP):
			_game.sfx.play("scrape", _at_tub, 0.0, 0.6)
		if _holds:
			_rides(dt)
		if _t < DOWN + 0.4:
			return false
		if not _holds:
			_say("bath ahh")
			_go("alone")
			return false
		_say("bath ahh")
		_next = 5.0
		_count = 0
		_free = 0.0
		_game.hint("Keep your arms moving, or you go under.", 6.0)
		_go("bathes")
		return false

	## The surface, in metres.
	func _surface() -> float:
		return _at_tub.y + _full * _k

	## Where you float: in front of her toes, between them and the edge.
	func _berth() -> Vector3:
		return _at_tub + Vector3(0.0, 0, -(TUB.z - 0.62) * _k)

	func _rides(dt: float) -> void:
		var foot := press.now(1)
		var low := Footprint.soles[1].under(_on.x, _on.y) as float
		var skin := foot * (Vector3(_on.x, low if low < INF else 0.0, _on.y) * _k)
		var at := skin - Vector3.UP * 0.12
		var wet := _surface() + FLOATS
		if _t > 3.4 and at.y < wet + 0.3:
			_drift = Vector3.ONE if _drift == Vector3.ZERO else _drift
			if _here_now != Vector3.INF:
				_game.sfx.play("splash", _p.head(), 2.0, 0.8)
				_p.marks.rinse(0.5)
				_here_now = Vector3.INF
			# The water takes you off it, toward the front.
			var berth := _berth() + Vector3.UP * wet
			berth.y = wet
			_eyes(_p.head().move_toward(berth, 13.0 * dt))
			press.spare_eyes(Vector3.UP, 0.4, SolePress.EYES, [0, 1])
			return
		at.y = maxf(at.y, 0.28)
		_eyes(_p.head().move_toward(at, 30.0 * dt))
		press.spare_you(Vector3.UP)

	func _eyes(at: Vector3) -> void:
		_p.global_position += at - _p.head()

	func _works() -> float:
		return clampf((maxf(_p.hand_speed(), _p.struggle_speed() * 0.6) - 0.5) / 1.2, 0.0, 1.0)

	func bathes(dt: float) -> bool:
		var body := _f.body
		body.ground = Sofa.SEAT * _k
		body.look_at_point = Vector3(72 + 3.0 * sin(_t * 0.3), 15, 45) * _k
		var goal: float = LEVELS[mini(_count, LEVELS.size() - 1)]
		_full = move_toward(_full, goal, dt * 0.09)
		_level_out()
		_plunges(dt)
		_pour(dt)
		# You: waves, her feet, and how well you keep yourself up.
		var works := _works()
		var up := _free
		_dunk = maxf(0.0, _dunk - dt * (0.35 + 0.5 * works))
		var tired := 0.22 * (1.0 - works)
		var wave := 0.07 * sin(_t * 2.3) + 0.05 * sin(_t * 3.7 + 1.0)
		var berth := _berth()
		var y := _surface() + FLOATS + wave - tired * 1.1 - 0.9 * smoothstep(0.0, 1.0, _dunk)
		var side := Vector3(TUB.x - 0.45, 0, -(TUB.z - 1.2)) * _k
		var at := berth.lerp(_at_tub + side, smoothstep(0.0, 1.0, up)) + Vector3(0.25 * sin(_t * 0.6), 0, 0.12 * sin(_t * 0.9))
		at.y = y
		_eyes(_p.head().move_toward(at, 9.0 * dt))
		press.spare_eyes(Vector3(0, 0.4, 1), 0.3, SolePress.EYES, [0, 1])
		var under := _p.head().y < _surface() + 0.02
		_p.fx.set_layer("water", 0.75 if under else 0.0, Color(0.72, 0.62, 0.66))
		_game.sfx.muffle(0.8 if under else 0.1)
		if under:
			_breath -= dt
			_p.air = maxf(0.0, _breath)
			if _breath <= 0.0:
				# You swallow some of it, and it carries you up again.
				_breath = 3.0
				_dunk = 0.0
				_p.mind.hurt(8.0)
				_p.needs.sick = maxf(_p.needs.sick, 25.0)
				_hurt(BodyHealth.Part.THORAX, 8.0, CAUSE)
				_game.sfx.play("gag", _p.head(), 0.0)
		else:
			_breath = minf(Player.AIR, _breath + dt * 3.0)
		# It is hot, and it gets hotter.
		if int(_t / 2.0) != int((_t - dt) / 2.0):
			_hurt([BodyHealth.Part.L_LEG, BodyHealth.Part.R_LEG, BodyHealth.Part.STOMACH, BodyHealth.Part.THORAX].pick_random(), 1.0 + 0.8 * _count, CAUSE)
		if _passes(11.0) or _passes(39.0):
			_say("bath on")
		if _count >= LEVELS.size() - 1 and _full > LEVELS[-1] - 0.05:
			if not under:
				_free = minf(1.0, _free + dt * works / CLIMBS)
			if _free >= 1.0:
				_here_now = _p.head()
				_go("climbs")
				return false
		if _t > 105.0:
			_say("bath ends")
			_here_now = _p.head()
			_go("climbs")
		return false

	## One foot comes up, drips, and goes down again. The wave is what gets you.
	func _plunges(dt: float) -> void:
		_next -= dt
		for i in 2:
			press.put(i, _in_tub(i))
			_f.body.toe_grip[i] = 0.3 + 0.3 * sin(_t * 1.9 + i * 2.0)
		if _next <= 0.0 and _foot_up < 0:
			_foot_up = randi() % 2
			_up_since = 0.0
		if _foot_up < 0:
			return
		var was := _up_since
		_up_since += dt
		var up := smoothstep(0.0, 1.3, _up_since) * (1.0 - smoothstep(2.0, 2.5, _up_since))
		var there := _in_tub(_foot_up)
		there.origin.y += (_full + 0.25) * _k * up
		there.origin.z += 0.9 * _k * up
		press.put(_foot_up, Transform3D(there.basis * Basis(Vector3.RIGHT, 0.3 * up), there.origin))
		if was < 2.35 and _up_since >= 2.35:
			_game.sfx.play("splash", _at_tub + Vector3.UP * _full * _k, 4.0, Sfx.vary(0.6, 0.75))
			_buzz(0.8, 0.4)
			_dunk = 1.0 + 0.25 * _count
			_p.mind.hurt(2.0)
		if _up_since > 2.6:
			_foot_up = -1
			_next = lerpf(PLUNGE.x, PLUNGE.y, clampf(_t / 60.0, 0.0, 1.0)) - 2.6

	## More hot water. It lands behind you, and what is in the tub rises.
	func _pour(dt: float) -> void:
		const TAKES := 5.0
		if _pours < 0.0:
			if _count < LEVELS.size() - 1 and (_passes(8.0) or _passes(26.0) or _passes(44.0)):
				_pours = 0.0
				_say("bath pours")
				_kettle.visible = true
			return
		var was := _pours
		_pours += dt
		var body := _f.body
		var over := _at_tub + Vector3(TUB.x - 0.2, TUB.y + 3.4, 0.6) * _k
		var rest := body.hand_rest() + Vector3(1.5, 3.0, -2.0) * _k
		var t := smoothstep(0.0, 1.2, _pours) * (1.0 - smoothstep(TAKES - 1.1, TAKES, _pours))
		var at := rest.lerp(over, t)
		var tips := smoothstep(1.2, 1.7, _pours) * (1.0 - smoothstep(3.3, 3.8, _pours))
		body.reach_point = at + Vector3(0, 2.2, 0) * _k
		body.look_at_point = at
		_kettle.global_transform = Transform3D(Basis(Vector3.BACK, 0.75 * tips), at)
		_stream.visible = tips > 0.8
		if _stream.visible:
			var spout := _kettle.global_transform * (Vector3(-2.7, 1.4, 0) * _k)
			var end := Vector3(spout.x, _surface(), spout.z)
			_stream.global_transform = Transform3D(Basis().scaled(Vector3(1, spout.y - end.y, 1)), (spout + end) * 0.5)
			if int(_pours / 0.4) != int(was / 0.4):
				_game.sfx.play("spray", end, 0.0, 0.7)
				_hurt(BodyHealth.Part.STOMACH, 1.2, CAUSE)
		if was < 1.9 and _pours >= 1.9:
			_count += 1
		if _pours >= TAKES:
			_pours = -1.0
			_kettle.visible = false
			body.reach_point = null

	## Over the edge and down the towel.
	func climbs(dt: float) -> bool:
		for i in 2:
			press.put(i, _in_tub(i))
		_f.body.ground = Sofa.SEAT * _k
		_p.fx.set_layer("water", 0.0)
		_game.sfx.muffle(0.0)
		var edge := _at_tub + Vector3(TUB.x + 0.1, TUB.y + 0.35, -0.2) * _k
		var side := _at_tub + Vector3(TUB.x + 0.75, TUB.y + 0.2, -0.2) * _k
		var down := _at_tub * Vector3(1, 0, 1) + Vector3(TUB.x + 0.9, 0, -0.2) * _k + Vector3.UP * (_p.head().y - _p.global_position.y + 0.05)
		if _holds:
			var at := _here_now.lerp(edge, smoothstep(0.0, 1.0, _t))
			at = at.lerp(side, smoothstep(0.9, 1.5, _t)).lerp(down, smoothstep(1.4, 2.9, _t))
			_eyes(_p.head().move_toward(at, 12.0 * dt))
			press.spare_eyes(Vector3(-1, 0, 0), 0.3, SolePress.EYES, [1])
			if _t > 3.3:
				_let_you()
				_p.marks.rinse(1.0)
				_game.hint("Out of the tub. You smell of her feet and lavender.", 4.0)
				_say("bath ends")
		if _t > 5.0:
			_go("dries")
		return false

	func alone(dt: float) -> bool:
		for i in 2:
			press.put(i, _in_tub(i))
		_f.body.ground = Sofa.SEAT * _k
		if _t > 14.0:
			_go("dries")
		return false

	## Feet out, the tub pushed aside, and up.
	func dries(_dt2: float) -> bool:
		var side := Vector3((Sofa.FEET.x + BESIDE * -signf(_aside)) * _k, 0.02, 75.0 * _k)
		_f.body.ground = Sofa.SEAT * _k
		_f.body.look_at_point = _at_tub
		var up := smoothstep(0.0, 1.1, _t) * (1.0 - smoothstep(2.6, 3.6, _t))
		for i in 2:
			var there := _in_tub(i) if _t < 2.4 else Transform3D(Basis(), (Sofa.FEET + Vector3(Sofa._side(i), 0, 0)) * _k)
			there.origin.y += (TUB.y + 1.2) * _k * up
			press.put(i, there)
		if _t > 1.2:
			var was := Vector3(Sofa.FEET.x * _k, 0.02, Sofa.FEET.z * _k)
			_tub.global_position = was.lerp(side, smoothstep(1.2, 2.5, _t))
		if _t > 3.8:
			for i in 2:
				_from[i] = press.now(i)
			_go("rises")
		return false


# --- The heater -----------------------------------------------------------

## Her soles are cold and the bars are hot, and you are what is in between.
class Radiator extends StuckTricks.Stuck:
	const BARS := 44.42  # layout units, where the rods before them end
	const SEAT := Vector3(57.6, 0, 52.4)
	const THICK := 0.3  # metres of you
	const HIGH := 3.2  # layout units
	const LASTS := 66.0
	const HOT := 5.0  # seconds until it is too hot for her
	const PULLS := 2.4
	const SLIPS := 3.0
	const CAUSE := "her heater"

	var _z := 50.6
	var _hot := 0.0
	var _off := -1.0
	var _far := 0.0

	func _init(game: Node3D) -> void:
		super(game)
		id = "radiator"

	func _fits() -> bool:
		var d := _p.global_position / _k - Lounge.HEATER
		return _in_reach() and d.x > 0.0 and d.x < 5.0 and absf(d.z - 1.5) < 3.4

	func begin(her: Friend) -> void:
		super(her)
		_on = SolePress.spot(1, 0.6)
		_hot = 0.0
		_off = -1.0
		_places = [SEAT]
		_say("radiator comes")
		_go("arrives")

	func _towards() -> Vector3:
		return Basis(Vector3.UP, _f.body.yaw) * Vector3.FORWARD

	func arrives(dt: float) -> bool:
		if not _wanders(dt, 0.4):
			return _t > 40.0
		var to := Vector3(BARS, 0, _z + 1.4) * _k
		_f._face(to, dt)
		if _f._facing(to) and _f._swing_foot < 0:
			_go("sits")
		return false

	func sits(_dt2: float) -> bool:
		var over := _sit_down()
		_f.body.ground = _ground.lerp(SEAT * _k, smoothstep(0.0, 1.0, _t / DOWN))
		if over:
			_say("radiator sits")
			_z = clampf(_p.head().z / _k, 48.4, 51.2) if _fits() else 50.6
			var lounge := _f.kitchen.living.lounge
			lounge._clock = Lounge.HEATER_CYCLE.x - 11.0
			_go("comes_closer")
		return false

	## Upright on its heel, with the sole to the bars, `far` metres before them.
	func _sole(i: int, far: float, tilt := 0.0) -> Transform3D:
		var lay := Basis(Vector3.FORWARD, Vector3.RIGHT, Vector3.DOWN)
		lay = lay * Basis(Vector3.RIGHT, tilt)
		var on := SolePress.spot(i, 0.6)
		var at := Vector3(BARS, HIGH, _z + (0.0 if i == 1 else 2.35)) * _k + Vector3.RIGHT * far
		return Transform3D(lay, SolePress.over(i, lay, on, at, 0.0))

	func comes_closer(_dt2: float) -> bool:
		const TAKES := 2.6
		var body := _f.body
		body.lounge = 1.0
		body.ground = SEAT * _k
		body.look_at_point = Vector3(BARS, 5, _z) * _k
		var t := smoothstep(0.0, 1.0, _t / TAKES)
		for i in 2:
			var far := lerpf(4.0 * _k, THICK + 0.05, t)
			var goal := _sole(i, far)
			var lift := smoothstep(0.0, 0.5, _t / TAKES)
			press.put(i, Transform3D(Basis(_from[i].basis.get_rotation_quaternion().slerp(goal.basis.get_rotation_quaternion(), lift)), _from[i].origin.lerp(goal.origin, lift)))
		if not _holds and _t > 0.5 and _fits() and absf(_p.head().z / _k - _z) < 1.4:
			_catch()
		if _holds:
			# Her toes take you up along the bars, and then her sole is there.
			var at := Vector3(BARS * _k + THICK, HIGH * _k, _z * _k)
			at.y = lerpf(_at.y, HIGH * _k, smoothstep(0.5, 2.2, _t))
			at.x = lerpf(_at.x, at.x, smoothstep(0.5, 1.2, _t))
			at.z = lerpf(_at.z, at.z, smoothstep(0.5, 1.2, _t))
			_eyes(_p.head().move_toward(at, 14.0 * _dt))
			press.spare_eyes(Vector3.RIGHT, 0.9, SolePress.EYES, [0, 1])
		if _t > TAKES + 0.2:
			if _holds:
				_game.hint("Between her cold soles and the hot bars.\nWriggle when she pulls them back.", 6.0)
			_go("warms")
		return false

	func _catch() -> void:
		_holds = true
		_f.in_your_face = true
		for h in _p.hands:
			h.let_go()
		_p.is_pinned = true
		_p.velocity = Vector3.ZERO
		_p.collision_mask = 0
		_stand_you_up()
		_at = _p.head()
		_game.sfx.play("sole_press", _p.head(), 0.0, 0.8)
		_hurt(BodyHealth.Part.THORAX, 4.0, "her cold soles")
		_dirty()

	func warms(dt: float) -> bool:
		var body := _f.body
		body.lounge = 1.0
		body.ground = SEAT * _k
		body.look_at_point = Vector3(48, 12 + 3.0 * sin(_t * 0.4), 40) * _k
		var lounge := _f.kitchen.living.lounge
		if _p.held:
			lounge.glow_on(dt, _game.sfx)
		var heat := lounge.heater_on()
		_hot = _hot + dt if heat > 0.7 else maxf(0.0, _hot - dt * 3.0)
		if _hot > HOT and _off < 0.0:
			_off = 0.0
			_hot = 0.0
			_say("radiator hot", 3.0)
		var away := 0.0
		if _off >= 0.0:
			_off += dt
			away = smoothstep(0.0, 0.35, _off) * (1.0 - smoothstep(PULLS - 0.6, PULLS, _off))
			if _off > PULLS:
				_off = -1.0
				if _holds:
					_game.sfx.play("sole_press", _p.head(), 0.0, 0.9)
					_creak(0.5)
					_hurt(BodyHealth.Part.THORAX, 5.0, "her cold soles")
		# She rubs them up and down a little, for the warmth.
		var rub := 0.35 * sin(_t * 1.4) * (1.0 - away)
		for i in 2:
			var at := _sole(i, THICK + 0.02 + 0.9 * _k * away, 0.0)
			at.origin.y += rub * (1.0 if i == 1 else -1.0) * 0.35 * _k
			press.put(i, at)
			body.toe_grip[i] = clampf(0.3 + 0.4 * heat * sin(_t * 6.0 + i), 0.0, 1.0)
		if _holds:
			_between(dt, heat, away)
		if _passes(14.0) or _passes(47.0):
			_say("radiator on")
		if _t > (LASTS if _holds or _count > 0 else 24.0):
			_say("radiator ends")
			_at = _p.head()
			_go("lets_go")
		elif _holds and _free >= 1.0:
			_count = 1
			_at = _p.head()
			_say("radiator off")
			_go("lets_go")
		return false

	func _between(dt: float, heat: float, away: float) -> void:
		var at := Vector3(BARS * _k + THICK, HIGH * _k - 0.5 * smoothstep(0.0, 1.0, _free), _z * _k)
		_eyes(_p.head().move_toward(at, 6.0 * dt))
		press.spare_eyes(Vector3.RIGHT, 0.6, SolePress.EYES, [0, 1])
		press.spare_between(_p.head(), Vector3.RIGHT)
		_p.fx.set_layer("sides", 0.1 + 0.32 * heat, Color(0.55, 0.12, 0.0).lerp(Color(0.05, 0.12, 0.25), 1.0 - heat))
		_game.sfx.muffle(0.4 * (1.0 - away))
		if away > 0.5:
			_free = minf(1.0, _free + dt * _works() / SLIPS)
		if int(_t / 1.5) == int((_t - dt) / 1.5):
			return
		if heat > 0.3:
			# Your back, at the bars.
			_game.sfx.play("crackle", _p.head(), -6.0, Sfx.vary(0.9, 1.1))
			_buzz(0.8, 0.3)
			for part: int in [BodyHealth.Part.THORAX, [BodyHealth.Part.L_LEG, BodyHealth.Part.R_LEG, BodyHealth.Part.L_ARM, BodyHealth.Part.R_ARM].pick_random()]:
				_hurt(part, 3.5 * heat * (0.6 if away > 0.5 else 1.0), CAUSE)
			_p.mind.hurt(1.5)
		else:
			# Ice in your face.
			_p.health.use_stamina(6.0)
			_buzz(0.3, 0.2)
			_game.sfx.play("soles_rub", _p.head(), -6.0, Sfx.vary(0.9, 1.0))

	## Down along the bars, and her feet go back to the floor.
	func lets_go(dt: float) -> bool:
		var body := _f.body
		body.lounge = 1.0
		body.ground = SEAT * _k
		var t := smoothstep(0.0, 1.4, _t)
		for i in 2:
			press.put(i, _sole(i, THICK + 0.02 + 3.2 * _k * t))
		if _holds:
			var down := Vector3((BARS + 0.7) * _k, _p.head().y - _p.global_position.y + 0.05, _z * _k)
			var at := _at.lerp(down, smoothstep(0.3, 2.4, _t))
			_eyes(_p.head().move_toward(at, 14.0 * dt))
			press.spare_eyes(Vector3.RIGHT, 0.6, SolePress.EYES, [0, 1])
			if _t > 2.6:
				_falls_off()
		if _t > 3.0:
			_go("gets_up")
		return false


# --- The end of her bed ---------------------------------------------------

## Under the duvet, between her soles and the end of the bed. She kicks in her sleep.
class BedEnd extends StuckTricks.InBed:
	const LASTS := 78.0
	const LOOKS := 1.45  # metres from the mattress to your eyes
	const TENT := 1.6  # layout units; as much room as there is for you under the duvet
	const EASY := Vector2(0.12, 0.9)  # m/s that gets you along without waking her feet
	const WORK := 30.0  # seconds of that until you are out
	const KICK := 1.0
	const NEAR := 0.55  # metres from your eyes to her soles when they lie still
	const ASIDE := 5.2  # layout units you crawl, away from her other foot
	const CAUSE := "a kick in her sleep"

	var _kick := -1.0
	var _next := 6.0
	var _spot := Vector3.ZERO
	var _hits := 0
	var _twitch := 0.0

	func _init(game: Node3D) -> void:
		super(game)
		id = "bedend"

	func _fits() -> bool:
		return Bed.on_bed(_p.global_position) and _p.global_position.z < 60.0 * _k and _p.active and not _p.held

	func blind() -> bool:
		return true

	func begin(her: Friend) -> void:
		super(her)
		_kick = -1.0
		_next = 7.0
		_hits = 0
		_twitch = 0.0
		_places = [Bed.BESIDE]
		_say("bedend comes")
		_go("to_bed")

	func to_bed(dt: float) -> bool:
		if _at_the_bed(dt):
			_go("perches")
		return _t > 45.0

	func lies(dt: float) -> bool:
		# The duvet comes over you before her feet do.
		if not _holds and _t > 0.2 and Bed.on_bed(_p.global_position):
			_holds = true
			for h in _p.hands:
				h.let_go()
			_p.is_pinned = true
			_p.velocity = Vector3.ZERO
			_p.collision_mask = 0
			_p.lie_back(Vector3.BACK)
			_stand_you_up()
			_f.in_your_face = true
			_game.sfx.play("cloth", _p.head(), 4.0, 0.7)
			_game.hint("Her feet are in front of you, all night.\nCrawl to the side slowly. Quick moves make her kick.", 7.0)
		if _holds:
			var foot := _asleep_lay(1)
			var far := _before(1, foot).z - NEAR
			_spot = Vector3(foot.origin.x, Bed.TOP * _k + LOOKS, minf(far, _spot.z) if _t > 0.3 else far)
			_keep_off(dt)
		return super(dt)

	## Where the skin of that sole is, at the height of your eyes.
	func _before(i: int, foot: Transform3D) -> Vector3:
		var at := Vector3(foot.origin.x, Bed.TOP * _k + LOOKS, 49.0 * _k)
		var far := press.skin_from(i, foot, at, Vector3.BACK, 0.0, 24.0)
		return at + Vector3.BACK * (far if far < 24.0 else 14.0)

	## You lie as far from her soles as there is room for.
	func _keep_off(dt: float) -> void:
		if minf(press.nearest(0, _spot), press.nearest(1, _spot)) < NEAR:
			_spot.z -= 4.0 * dt

	func _in_there() -> void:
		if not _holds:
			return
		_eyes(_p.head().move_toward(_spot, 9.0 * _dt))
		press.spare_between(_p.head(), Vector3.BACK)
		_p.fx.set_layer("shadow", 0.55)
		_game.sfx.muffle(0.45)
		_tent()

	## The duvet over you.
	func _tent() -> void:
		var lumps := _f.body.lumps
		if not lumps.is_empty() and lumps[-1].size() > 3:
			lumps.pop_back()
		var at := _p.head() / _k
		at.y = Bed.TOP + 0.3
		lumps.append([at - Vector3(0, 0, 0.4), at + Vector3(0, 0, 1.4), TENT, "you"])

	func _comes_out() -> void:
		var lumps := _f.body.lumps
		if not lumps.is_empty() and lumps[-1].size() > 3:
			lumps.pop_back()
		_p.fx.blackout = 1.0  # while the duvet falls flat again
		_p._blink = maxf(_p._blink, 1.0)
		_p.fx.set_layer("shadow", 0.0)
		_game.sfx.muffle(0.0)
		_let_you()

	## A foot that has been pushed that many metres toward the end of the bed.
	func _pushed(i: int, by: float) -> Transform3D:
		var foot := _asleep_lay(i)
		foot.origin.z -= by
		return foot

	func night(dt: float) -> bool:
		var body := _f.body
		body.bed = 1.0
		var fast := _p.hand_speed()
		_next -= dt
		if _kick < 0.0 and _free <= 0.0:
			_keep_off(dt)
		if int(_t / 4.6) != int((_t - dt) / 4.6):
			_game.sfx.play("snore", body.eye(), -6.0, randf_range(0.95, 1.05))
		if _holds and _kick < 0.0:
			if fast > EASY.x and fast < EASY.y:
				_free += dt / WORK
				if int(_t / 1.1) != int((_t - dt) / 1.1):
					_game.sfx.play("cloth", _p.head(), -12.0, 0.9)
			elif fast > EASY.y * 1.5:
				_twitch += dt * 1.6
		_twitch = maxf(0.0, _twitch - dt * 0.4)
		if _kick < 0.0 and (_twitch > 0.7 or _next < 0.0):
			_kick = 0.0
			_twitch = 0.0
			_next = randf_range(9.0, 14.0)
		var out := 0.0
		if _kick >= 0.0:
			var was := _kick
			_kick += dt / KICK
			# First back a little, then out.
			out = -0.5 * smoothstep(0.0, 0.3, _kick) + 1.58 * smoothstep(0.32, 0.46, _kick) - 1.08 * smoothstep(0.6, 1.0, _kick)  # as far as her leg is long
			if was < 0.45 and _kick >= 0.45 and _holds:
				_lands_on_you()
			if _kick >= 1.0:
				_kick = -1.0
				out = 0.0
		var x := lerpf(_asleep_lay(1).origin.x, _asleep_lay(1).origin.x + ASIDE * _k * signf(_asleep_lay(1).origin.x - _asleep_lay(0).origin.x), smoothstep(0.0, 1.0, _free))
		for i in 2:
			var breath := 0.03 * sin(_t * 1.366 + i)
			press.put(i, _pushed(i, breath + out * (1.0 if i == 1 or _free > 1.0 else 0.35)))
			body.toe_grip[i] = clampf(0.15 + 0.4 * maxf(0.0, out), 0.0, 1.0)
		if _holds:
			_tent()
		_bed()._drape()
		if _holds:
			# Pressed into the tucked end of the duvet, and out of it again.
			var give := maxf(0.0, out - NEAR + 0.1) * (1.0 - smoothstep(0.55, 0.8, _free))
			var goal := Vector3(x, _spot.y, _spot.z - give)
			_eyes(_p.head().move_toward(goal, (26.0 if give > 0.0 else 4.0) * dt))
			press.spare_eyes(Vector3.BACK, 1.2, SolePress.EYES, [0, 1])
			press.spare_between(_p.head(), Vector3.BACK)
			var close := 1.0 - smoothstep(0.02, 0.6, NEAR - out)
			_p.fx.set_layer("shadow", 0.55)
			_p.fx.set_layer("sole", 0.15 * close, Color(0.2, 0.0, 0.03))
			_game.sfx.muffle(0.45)
			if _free >= 1.0:
				_comes_out()
				_game.hint("Out from under the duvet.", 3.0)
				_t = maxf(_t, LASTS - 6.0)
		if _passes(20.0) or _passes(50.0):
			_say("bedend talks")
		if _t > LASTS and _kick < 0.0:
			_say("bedend wakes")
			_go("wakes")
		return false

	func _lands_on_you() -> void:
		if _free > 0.8:
			return
		_hits += 1
		_game.sfx.play("slap", _p.head(), 2.0, Sfx.vary(0.65, 0.8))
		_game.sfx.play("sole_press", _p.head(), 1.0, 0.8)
		_buzz(1.0, 0.5)
		_dirty()
		_p.mind.hurt(4.0)
		var part: int = [BodyHealth.Part.THORAX, BodyHealth.Part.L_ARM, BodyHealth.Part.STOMACH, BodyHealth.Part.R_LEG, BodyHealth.Part.HEAD][_hits % 5]
		_hurt(part, 10.0, CAUSE)
		if _hits in [2, 5] and part != BodyHealth.Part.THORAX and part != BodyHealth.Part.STOMACH and part != BodyHealth.Part.HEAD:
			_snap(part, CAUSE)
		_free = maxf(0.0, _free - 0.12)

	func _up_again() -> void:
		if _holds:
			_comes_out()
		_f._place_at(_f.body.ground, _f.body.yaw)
		_f.body.foot_lay = [null, null]
		_places = [_f.body.ground / _k + Vector3(9, 0, 0)]
		_go("walks_off")

	func walks_off(dt: float) -> bool:
		return _wanders(dt, 0.2) or _t > 9.0
