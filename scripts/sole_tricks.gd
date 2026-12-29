class_name SoleTricks
extends RefCounted
## Scenes with her bare sole right on you, and she doesn't know it: a phone call, the scale in
## the bathroom, a wait at the window with you under her arch, a nap with her heel over the
## edge of the sofa, and an evening with her feet up on something that tickles. All of them
## are rare, and all can be seen coming. How her skin bends around you is in sole_press.gd.

const REST := Vector2(420.0, 900.0)  # seconds between two of them
const FIRST := Vector2(200.0, 500.0)


static func all(game: Node3D) -> Array[Trick]:
	var clock := {left = randf_range(FIRST.x, FIRST.y)}
	var out: Array[Trick] = [PhoneCall.new(game), Weighing.new(game), Arch.new(game), Nap.new(game), Ticklish.new(game)]
	out.append_array(StuckTricks.all(game))
	out.append_array(FootChores.all(game))
	for t: OnYou in out:
		t.clock = clock
	return out


# --- What they share ------------------------------------------------------

class OnYou extends Trick:
	const AWAY := 6.5  # layout units she stands from you before the last step
	const LOCKS := 1.5  # seconds before it lands her foot no longer follows you
	const BRUSH := 0.9  # metres from the edge of her foot where it still throws you over
	const FOLLOWS := 3.0  # m/s
	const ROLLS := 0.4  # how often she rolls you, in the scenes that have the room for it

	var press: SolePress
	var clock := {left = INF}  # until the next of these, shared by all
	var asked := false  # from the menu, so without much ado
	var phase := ""
	var _game: Node3D
	var _p: Player
	var _f: Friend
	var _t := 0.0  # in this phase
	var _dt := 0.0
	var _from: Array[Transform3D] = [Transform3D(), Transform3D()]
	var _ground := Vector3.ZERO
	var _on := Vector2.ZERO  # the spot of her sole that comes to your eyes
	var _at := Vector3.ZERO  # and where that is
	var _aim := Vector3.ZERO  # where you are, as she comes
	var _stand := Vector3.ZERO  # and the place from which she takes that step
	var _foot := Transform3D()  # her right foot on you
	var _lies := 1.0  # your feet point to her heel, or to her toes with -1
	var _holds := false
	var _k := Kitchen.K
	var _count := 0
	var _free := 0.0  # how far you have wriggled out, 1 is out
	var way := ""  # roll: at some point she rolls you to her heel or her toes. plain: she doesn't
	var _roll: SoleRoll
	var _low_at := 0.7  # metres her skin is above your eyes when it takes you down
	var _level := 0.0  # metres, the floor that both of you are on
	var _much := 1.0  # how much of it gets to you: twice as much under her heel, half under her toes

	func _init(game: Node3D) -> void:
		_game = game
		_p = game.player
		_f = game.friend
		press = SolePress.new(_p, _f)

	## True if you are where this one could happen.
	func _fits() -> bool:
		return false

	## Only one of them looks at the clock, or it would run five times as fast.
	func watch(her: Friend, dt: float) -> void:
		if her.state != Friend.State.ROUTINE:
			return
		clock.left -= dt / 5.0
		if clock.left > 0.0 or her.body.rig == null or her.suspicion.level != Suspicion.Level.CALM or her.talking():
			return
		if not _p.active or _p.held or _p.is_pinned or _p.riding or not _fits():
			return
		if her.perform(self):
			clock.left = randf_range(REST.x, REST.y)

	func begin(_her: Friend) -> void:
		_count = 0
		_free = 0.0
		_holds = false
		_roll = null
		_much = 1.0
		if way == "":
			way = "roll" if randf() < ROLLS else "plain"
		_go("")

	func deaf() -> bool:
		return true

	func blind() -> bool:
		return _holds

	func tick(her: Friend, dt: float) -> bool:
		_dt = dt
		_t += dt
		press.fresh()
		var over: bool = has_method(phase) and call(phase, dt)
		if over or her.trick != self:
			return over
		if _holds and not _p.health.dead:
			her.suspicion.calm()
			if _much < 1.0:
				her.sniffed = 1.0
			if _roll == null or _roll.phase == "done":
				press.turn_along(1)
		press.send()
		return false

	func stop(her: Friend) -> void:
		if _roll != null:
			_roll.stop()
			_roll = null
		press.clear()
		_let_you()
		asked = false
		way = ""
		her.body.reach_point = null
		her.body.perch = 0.0
		her.body.ground.y = 0.0
		her.body.foot_lay = [null, null]
		for i in 2:
			her.body.feet[i].y = maxf(her.body.feet[i].y, 0.0)
			her.body.foot_yaw[i] = her.body.foot_yaw[i] if absf(angle_difference(her.body.foot_yaw[i], her.body.yaw)) < 0.5 else her.body.yaw
		her._swing_foot = -1
		her._grace = maxf(her._grace, 7.0)
		her.lean(Vector2.ZERO)

	func _go(to: String) -> void:
		phase = to
		_t = 0.0
		_ground = _f.body.ground
		for i in 2:
			_from[i] = press.now(i)

	## True in the tick in which this phase gets that old.
	func _passes(when: float) -> bool:
		return _t >= when and _t - _dt < when

	func _say(moment: String, time := 4.0) -> void:
		_f.say(Talk.pick(moment), time)

	# Her feet

	func _right() -> Vector3:
		return Vector3.RIGHT.rotated(Vector3.UP, _f.body.yaw)

	## Where she stands with her right foot there.
	func _over(foot: Vector3) -> Vector3:
		return (foot - _right() * 1.9 * _k) * Vector3(1, 0, 1)

	## In the open, where she can put a foot on you.
	func _in_reach() -> bool:
		var p := _p.global_position
		return p.y < _level + 0.5 and not _f.kitchen.is_covered(p) and not _p.held and _p.active and not _p.in_water

	## A step with one foot, over `takes` seconds. True once it is down.
	func _step(i: int, to: Transform3D, since: float, takes: float, high := 1.0) -> bool:
		var t := clampf(since / takes, 0.0, 1.0)
		press.swing(i, _from[i], to, t, high * _k)
		if since >= takes and since - _dt < takes:
			_f.body.jolt(i, 0.25)
			_f.sfx.step(to.origin, false, false)
			_f.stepped.emit(to.origin, 0.5)
			if to.origin.y < _level + 0.3:
				_brush(to, i)
			_from[i] = to
		return t >= 1.0

	## Whether that spot of her right sole can come down on `at` with her at `from`: nothing in
	## the way of her foot, and room for all of her behind it.
	func _room_at(at: Vector3, from: Vector3) -> bool:
		var d := (at - from) * Vector3(1, 0, 1)
		var lay := Basis(Vector3.UP, atan2(-d.x, -d.z))
		var foot := SolePress.over(1, lay, _on, at * Vector3(1, 0, 1), 0.0)
		if not _f.kitchen.can_stand((foot - lay.x * 1.9 * _k) * Vector3(1, 0, 1)):
			return false
		return _clear(foot, lay)

	func _clear(foot: Vector3, lay: Basis) -> bool:
		var ask := PhysicsShapeQueryParameters3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(2.4, 1.0, 5.4) * _k
		ask.shape = box
		ask.transform = Transform3D(lay, foot * Vector3(1, 0, 1) + Vector3(0, 0.8, 0) * _k)
		ask.collision_mask = Layers.WORLD
		return _f.get_world_3d().direct_space_state.intersect_shape(ask, 1).is_empty()

	## Off to one step in front of you, looking somewhere else. False if there is no room.
	func _approach() -> bool:
		_aim = _p.global_position * Vector3(1, 0, 1)
		_stand = Vector3.INF
		for far: float in [AWAY, 5.4, 8.0]:
			for n in 24:
				var p := _aim + Vector3(0, 0, far * _k).rotated(Vector3.UP, n * TAU / 24.0)
				if p.distance_to(_f.body.ground) < _stand.distance_to(_f.body.ground) and _f.kitchen.can_stand(p) \
						and Kitchen._between_walls(p) == Kitchen._between_walls(_aim) and _room_at(_aim, p):
					_stand = p
			if _stand != Vector3.INF:
				break
		if _stand == Vector3.INF:
			return false
		_f._path = _f.kitchen.path(_f.body.ground, _stand)
		return true

	## The last bit of that way, until she stands right and faces you. False if you moved.
	func _lines_up(dt: float) -> bool:
		_f._walk(dt, 0.0)
		_f._face(_aim, dt)
		_f.body.ground = _f.body.ground.move_toward(_stand, minf(3.5 * _k, _f.body.ground.distance_to(_stand) * 2.5 + 0.2) * dt)
		return _f._facing(_aim) and _f._swing_foot < 0 and _f.body.ground.distance_to(_stand) < 0.1

	func _still_there() -> bool:
		return _in_reach() and _p.global_position.distance_to(_aim) < 1.2 * _k

	## The step onto you: her foot swings forward and comes down heel first. True when it is
	## over; `_holds` then says whether you are under it.
	func _tread(takes: float) -> bool:
		var yaw := _f.body.yaw
		var lay := Basis(Vector3.UP, yaw)
		if _t <= _dt:
			_at = _p.head()
		if _t < takes - LOCKS:
			_at = _at.move_toward(_p.head(), FOLLOWS * _dt) if _t > 0.3 else _p.head()
		var land := SolePress.over(1, lay, _on, _at * Vector3(1, 0, 1), 0.0)
		land.y = _level + 0.02
		_foot = Transform3D(lay, land)
		var t := clampf(_t / takes, 0.0, 1.0)
		if t < 1.0:
			# High enough that you see all of it before it comes down.
			var along := smoothstep(0.0, 0.72, t)
			var from := _from[1].origin
			var there := from.lerp(land, along)
			there.y = land.y + 1.5 * _k * smoothstep(0.0, 0.35, t) * (1.0 - smoothstep(0.45, 1.0, t))
			var tip := 0.22 * smoothstep(0.2, 0.5, t) * (1.0 - smoothstep(0.8, 1.0, t))
			var tilted := lay * Basis(Vector3.RIGHT, tip)
			there.y = maxf(there.y, _level + _f.body.lying_height(1, tilted) + 0.02)
			press.put(1, Transform3D(tilted, there))
		else:
			press.put(1, _foot)
		if not _holds and t > 0.5 and _p.global_position.y < _level + 0.5 and not _p.held and _under_it(_p.head()):
			var skin := _f.body.feet[1].y - (_p.head().y - _p.global_position.y)
			if skin < _low_at:
				_hold_you(Footprint.heel_way(yaw) * _lies)
		if _holds:
			press.spare_you(Vector3.UP)
		elif _t >= takes and _t - _dt < takes:
			_brush()
		_f.body.ground = _ground.lerp(_over(_foot.origin), 0.55 * smoothstep(0.1, 1.0, t))
		return t >= 1.0

	## Without a thought she rolls you under her foot, as anybody would a pencil. True while she
	## does, and from then on you lie under her heel or her toes. `slip` as in SoleRoll.
	func _rolling(dt: float, slip := 0.0) -> bool:
		if way != "roll" or not _holds or _p.health.dead:
			return false
		if _roll == null:
			_roll = SoleRoll.new(press, _game)
			var ends := ["heel", "toes"]
			ends.shuffle()
			var free := func(at: Vector3) -> bool: return _clear(at, _foot.basis)
			if slip < 1.0 and not _roll.fits(_foot, _on, ends[0], free):
				ends.reverse()
				if not _roll.fits(_foot, _on, ends[0], free):
					slip = 1.0  # not there, so you only spin on the spot
			_roll.begin(press.now(1), _on, ends[0], slip)
			_p.fx.set_layer("sole", 0.0)
		if _roll.phase == "done":
			return false
		_f.body.ground = _f.body.ground.lerp(_ground - _right() * 0.6 * _k, minf(1.0, dt * 3.0))
		if _roll.tick(dt):
			_on = _roll.on
			_foot = _roll.lies()
			_much = SoleRoll.HURTS[_roll.end]
			_ground = _f.body.ground
		return true

	func _under_it(p: Vector3, foot := _foot, i := 1) -> bool:
		return Footprint.contains(p * Vector3(1, 0, 1), foot.origin * Vector3(1, 0, 1), foot.basis.get_euler().y, i)

	## A foot that comes down on you or right next to you, without staying there: it knocks you
	## off your feet and out of its way.
	func _brush(foot := _foot, i := 1) -> void:
		if _holds or _p.global_position.y > _level + 0.5 or _p.held or not _p.active or _p.health.dead:
			return
		var hit := _under_it(_p.head(), foot, i)
		var near := hit
		for n in 8:
			near = near or _under_it(_p.head() + Vector3(BRUSH, 0, 0).rotated(Vector3.UP, n * TAU / 8.0), foot, i)
		if not near:
			return
		var out := Footprint.way_out(_p.global_position, foot.origin * Vector3(1, 0, 1), foot.basis.get_euler().y, i)
		_p.knock_down()
		_p.move_and_collide(out.normalized() * (minf(out.length(), 3.2) + BRUSH))
		_buzz(1.0, 0.4)
		if hit:
			_game.sfx.play("crack", _p.head(), 0.0)
			_hurt([BodyHealth.Part.L_LEG, BodyHealth.Part.R_LEG].pick_random(), 12.0, "her bare foot")

	## Her other foot comes up next to it, and all of her weight with it.
	func _settle(takes := 1.0) -> bool:
		var t := clampf(_t / takes, 0.0, 1.0)
		var goal := _over(_foot.origin)
		_f.body.ground = _ground.lerp(goal, smoothstep(0.0, 1.0, t))
		press.put(1, _foot)
		var beside := _foot.origin - _right() * 3.8 * _k
		beside.y = _level
		return _step(0, Transform3D(_foot.basis, beside), _t, takes, 0.6)

	## And off you again: her right foot goes on, as if there had been nothing.
	func _leave(takes := 1.3) -> bool:
		var lay := Basis(Vector3.UP, _f.body.yaw)
		var ahead := _f._forward()
		var goal := _ground - ahead * 5.0 * _k
		if not _f.kitchen.can_stand(goal):
			goal = _ground - _right() * 4.5 * _k
		if not _f.kitchen.can_stand(goal):
			goal = _ground
		_f.body.ground = _ground.lerp(goal, smoothstep(0.0, takes, _t))
		var to := goal + _right() * 1.9 * _k
		if _holds and _t < takes * 0.8:
			press.spare_you(Vector3.UP)
		var done := _step(1, Transform3D(lay, to), _t, takes, 1.3)
		if _t > takes * 0.55:
			_let_you()
		return done and _step(0, Transform3D(lay, goal - _right() * 1.9 * _k), _t - takes, 0.8, 0.8)

	## Her foot lies on you with that much of a tilt: above 0 her heel is up, below 0 her toes.
	func _tilt(by: float) -> void:
		var pivot := Vector3(0, 0, -1.7 if by > 0.0 else 2.0) * _k
		var lay := _foot.basis * Basis(Vector3.RIGHT, -by)
		var at := _foot * pivot - lay * pivot
		at.y = maxf(_foot.origin.y, _f.body.lying_height(1, lay) + 0.02)
		press.put(1, Transform3D(lay, at))

	# You

	## On your back, with your feet toward her heel, and still able to breathe and gag.
	func _hold_you(feet: Vector3) -> void:
		if _holds:
			return
		_holds = true
		_f.in_your_face = true
		for h in _p.hands:
			h.let_go()
			h.buzz(1.0, 0.5)
		_p.is_pinned = true
		_p.lie_back(feet)
		_p.velocity = Vector3.ZERO
		_p.collision_mask = _p.ground_layer
		_p.squashed = 0.3
		_f._grace = 4.0
		_game.sfx.play("press", _p.head(), -2.0, 0.7)

	func _let_you() -> void:
		if not _holds:
			return
		_holds = false
		_f.in_your_face = false
		_p.fx.set_layer("sole", 0.0)
		if _p.health.dead:
			return
		_p.free_from_pin()
		_p.trampled = false
		_p.squashed = INF
		_p.flattened = 0.0

	func _buzz(hard: float, seconds: float) -> void:
		for h in _p.hands:
			h.buzz(hard, seconds)

	## Hurts, but this is not what kills you.
	func _hurt(part: int, amount: float, source: String) -> void:
		amount *= _much
		_p.health.damage(part, minf(amount, _p.health.hp[part] - 6.0), source)

	func _creak(hard: float) -> void:
		_game.sfx.play("strain", _p.head(), lerpf(-8.0, 2.0, hard), randf_range(0.85, 1.1))
		_buzz(0.3 + 0.7 * hard, 0.3)

	func _snap(part: int, source: String) -> void:
		_game.sfx.play("bone", _p.head(), 2.0, randf_range(0.85, 1.0))
		_buzz(1.0, 0.8)
		_p.health.break_bone(part)
		_hurt(part, 16.0, source)

	## The rest of you, all at once. Call it every tick, `t` runs from 0 to 1.
	func _crush(t: float, source: String) -> void:
		_p.flattened = t
		_p.squashed = lerpf(0.3, 0.2, t)
		_p.fx.set_layer("sole", 0.7 * t, Color(0.35, 0.0, 0.03))
		_buzz(0.4 + 0.6 * t, 0.05)
		if t < 1.0 or _p.health.dead:
			return
		_game.sfx.play("crush", _p.head(), 4.0, 0.85)
		_f.bloody(1, _p.under_middle(), 0.6)
		_p.health.damage(BodyHealth.Part.THORAX, 999.0, source)

	func _dirty() -> void:
		_p.marks.smear("dirt", minf(1.0, _p.marks.dirt + 0.1 * _f.dirt))


# --- The phone call -------------------------------------------------------

## Her phone rings, and she wanders about with it. Where she stops is where she stands for the
## next few minutes, on whatever is there.
class PhoneCall extends OnYou:
	const STANDS := Vector2(5.0, 8.0)  # seconds in one place
	const LEGS := 5  # places before she hangs up, if you keep out of her way
	const TREADS := 2.2
	const SHIFTS := 6
	const EACH := Vector2(15.0, 10.0)  # seconds from one to the next, at first and at last
	const CAUSE := "her foot, during a phone call"
	const BREAKS := [BodyHealth.Part.L_ARM, BodyHealth.Part.R_LEG, BodyHealth.Part.THORAX, BodyHealth.Part.R_ARM, BodyHealth.Part.L_LEG, BodyHealth.Part.THORAX]

	var _prop: Node3D
	var _took := false  # the one from the table
	var _wait := 0.0
	var _line := 0.0
	var _due := 0.0
	var _ear := 0.0

	func _init(game: Node3D) -> void:
		super(game)
		id = "phone"

	func _fits() -> bool:
		return _in_reach() and _p.global_position.distance_to(_f.body.ground) < 45.0 * _k and Kitchen.room_of(_p.global_position) == Kitchen.room_of(_f.body.ground)

	func begin(her: Friend) -> void:
		super(her)
		_ear = 0.0
		_line = 0.0
		_on = SolePress.spot(1, 0.62)
		if her.kitchen.phone.here:
			_took = true
			her.kitchen.phone.show_up(false)
		_prop = Node3D.new()
		var case := Toon.bevel(Vector3(2.1, 0.18, 4.3) * _k, Toon.room(Toon.Kind.PAINT, Color("ff9eb5")), 0.06 * _k)
		_prop.add_child(case)
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.albedo_color = Color("8fa4ff")
		var glass := Toon.box(Vector3(1.9, 0.01, 4.0) * _k, glow)
		glass.position.y = 0.095 * _k
		_prop.add_child(glass)
		_prop.visible = false
		_game.add_child(_prop)
		_game.sfx.play("buzz", her.body.ground + Vector3(0, 10, 0) * _k, 4.0)
		_go("answer")

	func stop(her: Friend) -> void:
		super(her)
		if _prop != null:
			_prop.queue_free()
			_prop = null
		if _took:
			_took = false
			her.kitchen.phone.show_up(true)

	func tick(her: Friend, dt: float) -> bool:
		if phase != "":
			_hold_phone(dt)
		return super(her, dt)

	## From the bag on her hip to her right ear, and it stays there.
	func _hold_phone(dt: float) -> void:
		var body := _f.body
		var goal := 1.0 if not (phase == "answer" and _t < 1.2) and phase != "hangs_up" else 0.0
		_ear = move_toward(_ear, goal, dt / 1.1)
		var right := _right()
		var ahead := _f._forward()
		var hip := body.hand_rest() + (ahead * 0.6 + Vector3.UP * 1.5) * _k
		var up := (body.gaze() - body.gaze() * Vector3(1, 0, 1)) * 0.0 + Vector3.UP
		var ear := body.eye() + (right * 2.5 - ahead * 1.3 - up * 1.5) * _k
		body.reach_point = hip.lerp(ear, smoothstep(0.0, 1.0, _ear)) + right * 1.6 * _k * sin(PI * smoothstep(0.0, 1.0, _ear))
		_prop.visible = _ear > 0.02
		# It lies against her cheek, with the glass to it and its lower end at her mouth.
		var long := (Vector3.DOWN * 0.9 + ahead * 0.55).normalized()
		var glass := (-right - long * (-right).dot(long)).normalized()
		_prop.global_transform = Transform3D(Basis(glass.cross(long), glass, long), body.grip_point() - right * 0.25 * _k)

	func _chat(moment: String, dt: float, pause := Vector2(2.5, 5.0)) -> void:
		_line -= dt
		if _line <= 0.0 and _f.quiet(0.3):
			_line = randf_range(pause.x, pause.y) + 3.5
			_say(moment, 3.8)

	func answer(dt: float) -> bool:
		_f._walk(dt, 0.0)
		_f.body.look_at_point = _f.body.ground + (_f._forward() * 20.0 + Vector3(0, 14, 0)) * _k
		if _passes(1.0):
			_game.sfx.play("buzz", _f.body.ground + Vector3(0, 12, 0) * _k, 2.0)
		if _passes(2.4):
			_say("phone answer")
		if _t < 5.5:
			return false
		_line = 1.0
		_next_place()
		return false

	## A few steps, half of the way to where you are. She never looks down.
	func _next_place() -> void:
		_go("wander")
		_wait = randf_range(STANDS.x, STANDS.y)
		var you := _p.global_position * Vector3(1, 0, 1)
		var near := _in_reach() and you.distance_to(_f.body.ground) < 45.0 * _k
		if near and (asked or _count >= 1 or randf() < 0.4) and _approach():
			_due = 1.0
		else:
			var to := _f.body.ground.lerp(you, 0.5) + Vector3(randf_range(-10, 10), 0, randf_range(-10, 10)) * _k
			_f._path = _f.kitchen.path(_f.body.ground, to)
			_due = 0.0
		_count += 1

	func wander(dt: float) -> bool:
		_chat("phone chat", dt)
		_f.body.look_at_point = _f.body.ground + (_f._forward() * 30.0 + Vector3(0, 13, 0)) * _k
		_f._walk(dt, 5.5 * _k)
		if not _f._path.is_empty():
			_t = 0.0
			return false
		if _due > 0.0 and _still_there() and _t < 6.0:
			if _lines_up(dt) and _t > 0.8:
				_go("treads")
			return false
		if _t < _wait:
			return false
		if _count >= LEGS:
			_say("phone hangs up")
			_go("hangs_up")
		else:
			_next_place()
		return false

	func treads(dt: float) -> bool:
		_chat("phone chat", dt)
		_f.body.look_at_point = _f.body.ground + (_f._forward() * 30.0 + Vector3(0, 13, 0)) * _k
		if _tread(TREADS):
			if _holds:
				_f.sfx.step(_foot.origin, false, false)
				_f.body.jolt(1, 0.3)
				_hurt(BodyHealth.Part.THORAX, 8.0, CAUSE)
				_creak(0.4)
				_dirty()
			_go("settles")
		return false

	func settles(_dt2: float) -> bool:
		if _holds:
			press.spare_you(Vector3.UP)
		if not _settle():
			return false
		_count = LEGS if not _holds else 0
		_wait = 4.0
		if _holds:
			_due = EACH.x * 0.7
			_go("stands")
		else:
			_f.body.foot_lay = [null, null]
			_go("wander")
			_due = 0.0
		return false

	## The whole call, on top of you.
	func stands(dt: float) -> bool:
		var body := _f.body
		if _count >= 2 and _t - _due < -3.0 and _rolling(dt):
			_due += dt  # that does not count as standing
			_chat("phone chat", dt)
			return false
		var since := _t - _due
		var hard := clampf(float(_count) / (SHIFTS - 1), 0.0, 1.0)
		# Between two shifts she stands on the other leg, and her toes play with what is there.
		var weight := smoothstep(-0.35, 0.0, since) * (1.0 - smoothstep(2.6, 4.2, since))
		var idle := (1.0 - weight) * smoothstep(0.0, 2.0, _t)
		_tilt(0.075 * idle * maxf(0.0, sin(_t * 0.83)))
		body.toe_grip[1] = clampf(0.35 + 0.35 * sin(_t * 1.7) * idle + 0.5 * weight, 0.0, 1.0)
		body.ground = _ground + _right() * lerpf(-0.7, 1.1, weight) * _k * smoothstep(0.0, 1.0, _t)
		var deep := lerpf(0.0, 0.16, hard) + lerpf(0.12, 0.28, hard) * weight
		_p.squashed = lerpf(0.36, 0.22, clampf(deep / 0.42, 0.0, 1.0))
		press.sag(_p.head() + Vector3.UP * 0.4, deep, Vector3.UP, 2.6)
		press.spare_you(Vector3.UP, 0.9)
		_p.fx.set_layer("sole", 0.35 * weight * (0.5 + 0.5 * hard), Color(0.3, 0.0, 0.03))
		body.look_at_point = body.ground + (_f._forward() * 26.0 + _right() * 9.0 * sin(_t * 0.31) + Vector3(0, 13 + 1.5 * sin(_t * 0.7), 0)) * _k
		if since < -1.0 and _t > 1.5:
			_chat("phone on you" if randf() < 0.3 else "phone chat", dt, Vector2(1.0, 3.0))
		if since >= 0.0 and since - dt < 0.0:
			body.jolt(1, 0.5)
			_game.sfx.play("press", _p.head(), -4.0, 0.6)
			_game.sfx.play("weight", _p.head(), 0.0, Sfx.vary(0.85, 0.95))
			var part: int = BREAKS[_count % BREAKS.size()]
			if part == BodyHealth.Part.THORAX:
				_creak(1.0)
				_game.sfx.play("bone", _p.head(), 0.0, 0.8)
				_hurt(part, 18.0, CAUSE)
			else:
				_snap(part, CAUSE)
			_hurt(BodyHealth.Part.STOMACH, 6.0, CAUSE)
			_p.mind.hurt(4.0)
			_dirty()
		elif weight > 0.8 and int(since / 0.9) != int((since - dt) / 0.9):
			_creak(0.3 + 0.7 * hard)
			_hurt(BodyHealth.Part.THORAX, 1.0 + 2.0 * hard, CAUSE)
		if since > 1.3 and since - dt <= 1.3 and _count % 2 == 1:
			_say("phone shift", 3.5)
			_line = 5.0
		if since > 4.4:
			_count += 1
			if _count >= SHIFTS:
				_say("phone joke", 5.0)
				_go("laughs")
			else:
				_due = _t + lerpf(EACH.x, EACH.y, hard) - 4.4
		return false

	## The last joke. She laughs so hard that she bounces.
	func laughs(dt: float) -> bool:
		const BEGINS := 5.4
		const TAKES := 3.4
		var body := _f.body
		var since := _t - BEGINS
		var t := clampf(since / TAKES, 0.0, 1.0)
		var bounce := absf(sin(since * 7.0)) * smoothstep(0.0, 0.5, since)
		body.ground = _ground + _right() * lerpf(0.0, 1.2, smoothstep(0.0, 1.0, t)) * _k
		_tilt(0.06 * bounce * (1.0 - t))
		press.sag(_p.head() + Vector3.UP * 0.4, 0.2 + 0.25 * t + 0.1 * (1.0 - bounce), Vector3.UP, 2.6)
		press.spare_you(Vector3.UP, 0.9)
		body.look_at_point = body.ground + (_f._forward() * 18.0 + Vector3(0, 16 + 5.0 * smoothstep(0.0, 1.0, since), 0)) * _k
		if since < 0.0:
			return false
		body.gape = 0.55 + 0.35 * bounce
		_f.lean(Vector2(0.12 * smoothstep(0.0, 1.0, since) + 0.05 * bounce, 0.0))
		if since - dt < 0.0:
			_say("phone laugh", 3.4)
		if not _p.health.dead:
			if int(since * 7.0 / PI) != int((since - dt) * 7.0 / PI):
				body.jolt(1, 0.45)
				_game.sfx.play("bone" if randf() < 0.6 else "strain", _p.head(), 0.0, randf_range(0.8, 1.05))
				_hurt([BodyHealth.Part.THORAX, BodyHealth.Part.STOMACH, BodyHealth.Part.HEAD].pick_random(), 5.0, CAUSE)
			_crush(t, CAUSE)
		return since > TAKES + 4.0

	func hangs_up(dt: float) -> bool:
		_f._walk(dt, 0.0)
		return _t > 2.0


# --- The bathroom scale ---------------------------------------------------

## She doesn't believe the number. Every time she steps on it, its springs give a bit more.
class Weighing extends OnYou:
	const FROM := Vector3(58.8, 0, 24)  # layout units; the number is on the far side
	const LOADED: Array[float] = [1.45, 0.95, 0.62, 0.42, 0.27]  # metres left under the glass
	const EMPTY: Array[float] = [2.3, 1.9, 1.35, 1.0, 0.85]
	const ON := 6.2  # seconds on it
	const OFF := 3.6  # and next to it
	const OFF_GLASS := 0.05  # from your eyes to its underside once it is on your face
	const HEAD := 1.95  # you can't stand under it any lower than this
	const CAUSE := "the bathroom scale, under her feet"

	var _low := 0.0  # m/s the glass moves
	var _goal := 2.3
	var _was_under := false
	var _stands := Vector2.ZERO  # layout units, how far from the middle of the glass

	func _init(game: Node3D) -> void:
		super(game)
		id = "scale"

	func _scale() -> BathScale:
		return _f.kitchen.bath_scale

	func appeal(her: Friend) -> float:
		return 0.7 if her.body.rig != null and _under() else 0.0

	func _under() -> bool:
		return _scale().covers(_p.global_position)

	func _fits() -> bool:
		return _under()

	func begin(her: Friend) -> void:
		super(her)
		_goal = BathScale.REST * _k
		_low = 0.0
		her._path = her.kitchen.path(her.body.ground, FROM * _k)
		_say("scale comes")
		_go("comes")

	func stop(her: Friend) -> void:
		super(her)
		_scale().under = BathScale.REST
		_scale().lit = 0.0
		_scale()._plate.collision_layer = Layers.WORLD
		_free_you()

	func tick(her: Friend, dt: float) -> bool:
		_spring(dt)
		var over := super(her, dt)
		if not over and her.trick == self:
			_squeeze(dt)
		return over

	## The glass on its springs, a little too soft.
	func _spring(dt: float) -> void:
		var now := _scale().under * _k
		_low += ((_goal - now) * 150.0 - _low * 13.0) * dt
		var on := phase in ["reads", "bounces"] or phase == "steps_on" and _t > 0.95 or phase == "steps_off" and _t < 1.2
		_scale().lit = move_toward(_scale().lit, float(on), dt * 3.0)
		press.glow = Vector4(BathScale.AT.x * _k, -4.0, BathScale.AT.z * _k, 24.0 * _scale().lit)
		_scale().under = clampf((now + _low * dt) / _k, 0.07, BathScale.REST)

	## What it does to you.
	func _squeeze(_dt2: float) -> void:
		var room := _scale().under * _k
		var in_there := _under() and not _p.held and _p.global_position.y < 1.0
		# It comes down on you by itself, not by pushing you through the floor.
		_scale()._plate.collision_layer = 0 if in_there and room < 2.2 else Layers.WORLD
		if not in_there or _p.health.dead:
			if _was_under:
				_free_you()
			return
		_was_under = true
		_f.in_your_face = true
		_f.suspicion.calm()
		if room < HEAD and not _p.prone:
			_p.knock_down()
			_game.sfx.play("crack", _p.head(), 0.0, 0.8)
			_hurt(BodyHealth.Part.HEAD, 6.0, CAUSE)
		_p.squashed = maxf(Player.PRONE_RANGE.x, room - OFF_GLASS) if room < HEAD else INF
		if room < 0.55 and not _holds:
			_hold_you(-_p.facing())
		elif room > 0.7 and _holds:
			_let_you()

	func _free_you() -> void:
		_was_under = false
		_f.in_your_face = false
		_let_you()
		_p.squashed = INF

	func comes(dt: float) -> bool:
		_f._walk(dt, 7.0 * _k)
		var at := BathScale.AT * _k
		if not _f._path.is_empty():
			_f.body.look_at_point = _f.body.ground + (_f._forward() * 30.0 + Vector3(0, 12, 0)) * _k
			_t = 0.0
			return false
		_stand = FROM * _k
		_aim = at
		_f.body.look_at_point = at
		if _lines_up(dt) and _t > 0.8:
			_f.body.yaw = -PI / 2.0
			_go("steps_on")
		return _t > 12.0

	## Where a foot stands on the glass.
	func _on_glass(i: int) -> Transform3D:
		return Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(BathScale.AT.x + _stands.x, 0, BathScale.AT.z + _stands.y + (1.25 if i == 1 else -1.25)) * _k + Vector3.UP * (_scale().top() + 0.01))

	func _beside(i: int) -> Transform3D:
		return Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(FROM.x, 0, FROM.z + (1.9 if i == 1 else -1.9)) * _k)

	func _look_down() -> void:
		_f.body.look_at_point = Vector3(BathScale.AT.x + 2.0, 0.8, BathScale.AT.z) * _k

	## She stands where she likes, and that is where you see a sole and not the gap between two.
	func _choose() -> void:
		var d := _p.head() / _k - BathScale.AT if _under() else Vector3(0.3, 0, 0.4)
		var i := 1.0 if d.z > 0.0 else -1.0
		_stands = Vector2(clampf(d.x - 0.8, -0.4, 0.4), clampf(d.z - 1.25 * i, -0.7, 0.7))

	func _middle() -> Vector3:
		return (BathScale.AT + Vector3(_stands.x, 0, _stands.y)) * _k

	func steps_on(_dt2: float) -> bool:
		const EACH := 0.95
		var body := _f.body
		_look_down()
		if _t <= _dt:
			_choose()
		var top := _on_glass(1).origin.y
		var t := smoothstep(0.25, EACH * 2.0, _t)
		body.ground = (FROM * _k).lerp(_middle() + Vector3.UP * top, t)
		body.perch = body.ground.y / _k
		var last := _count >= LOADED.size() - 1
		if _step(1, _on_glass(1), _t, EACH, 0.7):
			press.put(1, _on_glass(1))
			_step(0, _on_glass(0), _t - EACH, EACH, 0.7)
		if _passes(EACH):
			_goal = lerpf(EMPTY[_count], LOADED[_count], 0.45)
			_creaks(0.6)
		if _t < EACH * 2.0:
			return false
		_goal = LOADED[_count]
		_low -= 1.2
		_creaks(1.0)
		body.jolt(0, 0.4)
		if _was_under and _holds and not last:
			_hurt(BodyHealth.Part.THORAX, 10.0 + 5.0 * _count, CAUSE)
		_go("reads")
		return false

	func _creaks(hard: float) -> void:
		_game.sfx.play("scale" if hard != 0.6 else "springs", BathScale.AT * _k, lerpf(-4.0, 4.0, hard), randf_range(0.85, 1.0))
		if _was_under:
			_buzz(0.4 + 0.6 * hard, 0.4)

	## She stands on it and looks at the number, while you look at her soles through the glass.
	func reads(dt: float) -> bool:
		var body := _f.body
		_look_down()
		for i in 2:
			press.put(i, _on_glass(i))
		body.ground = _middle() + Vector3.UP * _on_glass(1).origin.y + Vector3(0, 0, 0.5 * sin(_t * 1.1)) * _k
		body.perch = _on_glass(1).origin.y / _k
		body.toe_grip = [0.4 + 0.4 * sin(_t * 2.1), 0.4 + 0.4 * sin(_t * 1.7 + 1.0)]
		var wobble := 0.05 * sin(_t * 1.1) * clampf(LOADED[_count], 0.0, 1.0)
		_goal = LOADED[_count] + wobble
		if _passes(1.2):
			_say("scale reads" if _count < LOADED.size() - 1 else "scale last")
		if _holds and int(_t / 0.9) != int((_t - dt) / 0.9):
			_creak(float(_count) / LOADED.size())
			_hurt(BodyHealth.Part.THORAX, 1.0 + 1.5 * _count, CAUSE)
			_hurt(randi_range(BodyHealth.Part.L_ARM, BodyHealth.Part.R_LEG), 2.0 * _count, CAUSE)
		if _count == LOADED.size() - 2 and _passes(2.0) and _holds:
			_snap([BodyHealth.Part.L_ARM, BodyHealth.Part.R_ARM].pick_random(), CAUSE)
		if _count == LOADED.size() - 1 and _t > 3.6:
			# She bends her knees and lets herself drop, to be quite sure.
			_go("bounces")
			return false
		if _t > ON:
			_go("steps_off")
		return false

	func steps_off(_dt2: float) -> bool:
		const EACH := 0.8
		var body := _f.body
		_look_down()
		body.ground = _ground.lerp(FROM * _k, smoothstep(0.0, EACH * 2.0, _t))
		body.perch = body.ground.y / _k
		if _step(0, _beside(0), _t, EACH, 0.7):
			_step(1, _beside(1), _t - EACH, EACH, 0.7)
		else:
			press.put(1, _on_glass(1))
		if _t < EACH * 1.3:
			_goal = LOADED[_count] + 0.1
		elif _goal < EMPTY[_count + 1]:
			_goal = EMPTY[_count + 1]
			_creaks(0.4)
		if _t > EACH * 2.0:
			_go("doubts")
		return false

	func doubts(_dt2: float) -> bool:
		_look_down()
		_f.body.perch = 0.0
		if _passes(0.4):
			_say("scale doubts")
		if _t > OFF:
			_count += 1
			if _count >= LOADED.size():
				return true
			_go("steps_on")
		return false

	func bounces(dt: float) -> bool:
		const TAKES := 2.2
		var body := _f.body
		_look_down()
		for i in 2:
			press.put(i, _on_glass(i))
		var t := clampf(_t / TAKES, 0.0, 1.0)
		var sinks := smoothstep(0.35, 1.0, t)
		_goal = lerpf(LOADED[-1], 0.2, sinks) + 0.06 * absf(sin(_t * 6.0)) * (1.0 - t)
		body.ground = _middle() + Vector3.UP * _on_glass(1).origin.y
		body.perch = body.ground.y / _k
		if int(_t * 6.0 / PI) != int((_t - dt) * 6.0 / PI) and t < 1.0:
			body.jolt(1, 0.7)
			_creaks(1.0)
			if _holds:
				_game.sfx.play("bone", _p.head(), 1.0, randf_range(0.8, 1.0))
		if _was_under and _holds and not _p.health.dead:
			_crush(t, CAUSE)
			_p.squashed = maxf(Player.PRONE_RANGE.x, _scale().under * _k - OFF_GLASS)
			if _p.health.dead:
				_say("scale crunch")
		if _t < TAKES + 2.0:
			return false
		if not _p.health.dead:
			_say("scale gives up")
		_go("goes")
		return false

	func goes(_dt2: float) -> bool:
		const EACH := 0.8
		_f.body.ground = _ground.lerp(FROM * _k, smoothstep(0.0, EACH * 2.0, _t))
		_f.body.perch = _f.body.ground.y / _k
		_goal = BathScale.REST * _k
		if _step(0, _beside(0), _t, EACH, 0.7):
			return _step(1, _beside(1), _t - EACH, EACH, 0.7)
		return false


# --- The arch -------------------------------------------------------------

## You fit exactly into the hollow of her foot. Nothing happens to you while she stands still.
class Arch extends OnYou:
	const TREADS := 2.4
	const STILL := 13.0
	const ROCKS := 8
	const EACH := 5.2  # seconds for one rock from her heel to her toes and back
	const EASY := 1.2  # m/s that is a good wriggle
	const WORK := 4.6  # seconds of it that get you out, only while her heel is up
	const CAUSE := "the arch of her foot"

	func _init(game: Node3D) -> void:
		super(game)
		id = "arch"
		_lies = -1.0

	func _fits() -> bool:
		return _in_reach() and _p.global_position.distance_to(_f.body.ground) < 30.0 * _k and Kitchen._between_walls(_p.global_position) == Kitchen._between_walls(_f.body.ground)

	func begin(her: Friend) -> void:
		super(her)
		_say("arch comes")
		_on = SolePress.hollow(1)
		if not _approach():
			_aim = Vector3.INF
		_go("comes")

	func _look_out() -> void:
		_f.body.look_at_point = _f.body.ground + (_f._forward() * 30.0 + Vector3(0, 14, 0)) * _k

	func comes(dt: float) -> bool:
		_look_out()
		_f._walk(dt, 6.0 * _k)
		if not _f._path.is_empty():
			_t = 0.0
			return false
		if not _still_there() and _count < 3 and _approach():
			_count += 1
			return false
		if not _still_there() or _t > 6.0:
			return true
		if _lines_up(dt) and _t > 0.7:
			_count = 0
			_go("treads")
		return false

	func treads(_dt2: float) -> bool:
		_look_out()
		if _tread(TREADS):
			_go("settles")
		return false

	func settles(_dt2: float) -> bool:
		if _holds:
			press.spare_you(Vector3.UP)
		if _settle(1.1):
			_go("stands")
		return false

	func stands(_dt2: float) -> bool:
		_look_out()
		press.put(1, _foot)
		_f.body.toe_grip[1] = 0.25 + 0.2 * sin(_t * 0.9)
		if not _holds:
			if _passes(1.0):
				_say("arch waits")
			if _t > 6.0:
				_go("leaves")
			return false
		_p.squashed = 0.34
		press.spare_you(Vector3.UP)
		if _passes(2.0):
			_say("arch waits")
			_game.hint("The hollow under her foot. You just fit.", 4.0)
		if _passes(8.0):
			_say("arch waits")
		if _t > STILL:
			if _rolling(_dt):
				return false
			_go("rocks")
		return false

	func rocks(dt: float) -> bool:
		_look_out()
		var n := int(_t / EACH)
		var part := _t / EACH - n
		var hard := clampf(float(n + 1) / ROCKS, 0.0, 1.0)
		# Back onto her heels and flat, which presses the hollow down, then up onto her toes.
		var down := smoothstep(0.0, 0.18, part) * (1.0 - smoothstep(0.42, 0.55, part))
		var up := smoothstep(0.5, 0.68, part) * (1.0 - smoothstep(0.86, 1.0, part))
		_tilt(_heel_up() * (0.3 * up - 0.07 * smoothstep(0.0, 0.1, part) * (1.0 - smoothstep(0.1, 0.25, part))))
		_f.body.ground = _ground + _f._forward() * _k * _heel_up() * (1.3 * up - 0.7 * down)
		_f.body.toe_grip[1] = 0.8 * up
		var deep := lerpf(0.15, 0.75, hard) * down + 0.1 * hard
		_p.squashed = lerpf(0.34, 0.2, clampf(deep / 0.7, 0.0, 1.0))
		press.sag(_p.head() + Vector3.UP * 0.5, deep, Vector3.UP, 3.0)
		press.spare_you(Vector3.UP, 0.9)
		_p.fx.set_layer("sole", 0.4 * down * hard, Color(0.3, 0.0, 0.03))
		if part * EACH < dt:
			_game.sfx.play("weight", _p.head(), lerpf(-6.0, 0.0, hard), Sfx.vary(0.85, 0.95))
			if n == 0 or n == 3 or n == 5:
				_say("arch rocks")
			if n == 1:
				_game.hint("When her %s up, wriggle." % ("heel is" if _heel_up() > 0.0 else "toes are"), 4.0)
		if down > 0.9 and int(_t / 0.7) != int((_t - dt) / 0.7):
			_creak(hard)
			_hurt(BodyHealth.Part.THORAX, lerpf(1.0, 6.0, hard), CAUSE)
			_dirty()
		if _count < n + 1 and down > 0.95:
			_count = n + 1
			_f.body.jolt(1, 0.2 + 0.3 * hard)
			if n in [3, 5]:
				_snap(BodyHealth.Part.L_ARM if n == 3 else BodyHealth.Part.R_LEG, CAUSE)
		if up > 0.4:
			var work := clampf(_p.struggle_speed() / EASY, 0.0, 1.5)
			if work > 0.4:
				_free += work * dt / WORK
				if int(_t / 0.35) != int((_t - dt) / 0.35):
					_game.sfx.play("crawl", _p.head(), -4.0, 0.9)
			if _free >= 1.0:
				_go("slips")
				return false
		if n >= ROCKS - 1 and down > 0.0:
			_crush(clampf((part - 0.02) / 0.3, 0.0, 1.0), CAUSE)
			if _p.health.dead:
				_say("arch crunch")
				_go("after")
		return false

	## Rolled to her toes you lie at the other end, so there it is her toes that come up.
	func _heel_up() -> float:
		return -1.0 if _roll != null and _roll.end == "toes" else 1.0

	## Out between her heel and the floor, on your back, before it comes down again.
	func slips(dt: float) -> bool:
		var t := clampf(_t / 1.1, 0.0, 1.0)
		_look_out()
		if _t <= dt:
			_game.sfx.play("scrape", _p.head(), -4.0, 1.2)
		var side := _right()
		_tilt(0.3 * _heel_up())
		press.spare_you(Vector3.UP, 1.5)
		_p.global_position += side * 2.1 * _k / 1.1 * dt * (1.0 if t < 1.0 else 0.0)
		if t >= 1.0:
			_let_you()
			_f.sfx.step(_foot.origin, false, false)
			_go("puts_down")
		return false

	func puts_down(_dt2: float) -> bool:
		_look_out()
		_tilt(0.3 * _heel_up() * (1.0 - smoothstep(0.0, 0.35, _t)))
		if _t > 2.5:
			_say("arch goes")
			_go("leaves")
		return false

	func after(_dt2: float) -> bool:
		press.put(1, _foot)
		press.spare_you(Vector3.UP, 0.9)
		return _t > 4.0

	func leaves(_dt2: float) -> bool:
		return _leave()


# --- On the sofa ----------------------------------------------------------

## What the nap and the evening with a book have in common: she sits down, with her right
## foot on whatever lies in front of the sofa.
class OnSofa extends OnYou:
	const REACH := Rect2(66.6, 73.6, 7.6, 4.6)  # where that foot can go, in layout units
	const SITS := 2.0
	const RISES := 1.8
	const ASIDE := 3.6  # how far to the side of you her feet stay until one of them comes for you

	var _aside := 0.0

	func seated() -> bool:
		return phase not in ["", "comes"]

	func _here() -> bool:
		var p := _p.global_position / _k
		return p.y < 0.3 and REACH.has_point(Vector2(p.x, p.z)) and _p.active and not _p.held

	func _fits() -> bool:
		var p := _p.global_position / _k
		return p.y < 0.3 and REACH.grow(3.0).has_point(Vector2(p.x, p.z)) and not _f.kitchen.is_covered(_p.global_position)

	func begin(her: Friend) -> void:
		super(her)
		_aside = -ASIDE if _p.global_position.x > Sofa.SEAT.x * _k else ASIDE
		_stand = (Sofa.STAND + Vector3(_aside, 0, 0)) * _k
		_aim = _stand + Vector3(0, 0, -20) * _k
		her._path = her.kitchen.path(her.body.ground, _stand)
		_go("comes")

	func stop(her: Friend) -> void:
		var on_sofa := her.body.sit > 0.1 or her.body.bed > 0.0
		super(her)
		her.body.bed = 0.0
		her.body.couch = false
		her.body.drowsy = 0.0
		if on_sofa:
			her._place_at(_stand, 0.0)
			her.body.sit = 0.0

	func _home(i: int) -> Transform3D:
		return Transform3D(Basis(), (Sofa.FEET + Vector3(Sofa._side(i) + _aside, 0, 0)) * _k)

	func comes(dt: float) -> bool:
		_f._walk(dt, 7.0 * _k)
		_f.body.look_at_point = _f.body.ground + (_f._forward() * 30.0 + Vector3(0, 12, 0)) * _k
		_f._grace = maxf(_f._grace, 0.5)  # her foot is to come down on you, but not like that
		if not _f._path.is_empty():
			_t = 0.0
			return false
		if _lines_up(dt) and _t > 0.5:
			_go("sits")
		return _t > 9.0

	func sits(_dt2: float) -> bool:
		var body := _f.body
		var t := smoothstep(0.0, 1.0, minf(1.0, _t / SITS))
		body.sit = t
		body.yaw = rotate_toward(body.yaw, 0.0, _dt * 2.6)
		body.ground = _ground.lerp(Sofa.SEAT * _k, t)
		body.look_at_point = Vector3(75, 16, 40) * _k
		for i in 2:
			press.swing(i, _from[i], _home(i), clampf((_t - 0.2 * i) / (SITS - 0.3), 0.0, 1.0), 0.35 * _k)
		if _t >= SITS + 0.3:
			_f.sfx.play("thud", Sofa.SEAT * _k, 2.0, 0.7)
			_go("sat")
		return false

	## Up again, beside you.
	func rises(_dt2: float) -> bool:
		var body := _f.body
		var t := smoothstep(0.0, 1.0, minf(1.0, _t / RISES))
		body.bed = 0.0
		if _t <= _dt:
			_f.body.look_at_point = Vector3(66, 12, 50) * _k
		# First her feet go to where she will stand, then her weight.
		for i in 2:
			var there := Transform3D(Basis(), _stand + Vector3(Sofa._side(i), 0, 0) * _k)
			_step(i, there, _t - 0.55 * (1 - i if there.origin.x < _from[i].origin.x else i), 0.8, 0.9)
		body.sit = 1.0 - smoothstep(1.2, 1.2 + RISES, _t)
		body.ground = (Sofa.SEAT * _k).lerp(_stand, smoothstep(0.8, 1.2 + RISES, _t))
		if _t > 1.4 + RISES:
			body.sit = 0.0
		return t >= 1.0 and _t > 1.4 + RISES


# --- She fell asleep ------------------------------------------------------

## Her heel hangs over the edge of the sofa, above your face. The blanket has slid down on
## you with its fringe, and every quick movement of yours goes up through it to her.
class Nap extends OnSofa:
	const DOWN := 3.0  # seconds until she lies
	const HIGH := 2.0  # metres from your eyes to her heel at first
	const LOW := -0.12
	const TWITCH := Vector2(5.0, 9.0)
	const SLIPS := 0.17  # metres with every twitch
	const EASY := Vector2(0.12, 0.9)  # m/s that loosens the fringe without waking her
	const WORK := 42.0  # seconds of that until you are loose
	const LASTS := 125.0
	const ON_YOU := 9.0  # seconds with her heel on your face until she wakes
	const HEEL := 0.1  # how far along her sole
	const CAUSE := "her heel, asleep"
	const STRANDS := 12

	var _gap := HIGH
	var _goal := HIGH
	var _next := 0.0
	var _blanket: Node3D
	var _strands: Array[MeshInstance3D] = []
	var _touching := 0.0
	var _spot := Vector3.ZERO
	var _kick := 0.0
	var _loose := false

	func _init(game: Node3D) -> void:
		super(game)
		id = "asleep"

	func _lay(high: float) -> Transform3D:
		# Her toes point up and a little outward, as they do on a sleeping foot.
		var lay := Basis(Vector3.UP, 0.12 + 0.04 * sin(_f._time * 0.7)) * Basis(Vector3.RIGHT, 0.42 + 0.5 * _kick)
		var on := SolePress.spot(1, HEEL)
		return Transform3D(lay, SolePress.over(1, lay, on, _spot + Vector3.UP * high, 0.0))

	func sat(_dt2: float) -> bool:
		if _passes(0.8):
			_say("asleep lies down")
		if _t > 2.2:
			var body := _f.body
			body.couch = true
			body.edge_feet = [body.feet[0], body.feet[1]]
			body.bed_turn = 0.0
			_gap = HIGH
			_goal = HIGH
			_kick = 0.0
			_touching = 0.0
			_loose = false
			_spot = _p.head() if _here() else Vector3(70.4, 0, 76.6) * _k + Vector3.UP * 0.4
			_go("lies_down")
		return false

	func lies_down(_dt2: float) -> bool:
		var body := _f.body
		body.bed = smoothstep(0.0, 1.0, minf(1.0, _t / DOWN))
		if _here() and _t < DOWN * 0.6:
			_spot = _spot.lerp(_p.head(), minf(1.0, _dt * 4.0))
		press.put(1, _lay(HIGH + 1.0 * (1.0 - body.bed)))
		if _t > DOWN * 0.5 and _blanket == null:
			var caught := _here() and ((_p.head() - _spot) * Vector3(1, 0, 1)).length() < 2.5
			_lay_blanket()
			if caught:
				_p.knock_down()
				_game.sfx.play("cloth", _p.head(), 2.0, 0.7)
				_hold_you(Vector3.BACK)
				_p.squashed = INF
				_game.hint("The fringe of her blanket is around your legs.\nWork it loose slowly. Quick pulls wake her foot.", 7.0)
		if _t > DOWN + 0.5:
			_next = 4.0
			_go("sleeps")
		return false

	func sleeps(dt: float) -> bool:
		var body := _f.body
		body.bed = 1.0
		if _holds:
			_spot = _spot.lerp(_p.head(), minf(1.0, dt * 3.0))
		_next -= dt
		if int(_t / 4.6) != int((_t - dt) / 4.6):
			_game.sfx.play("snore", body.eye(), -8.0, randf_range(0.95, 1.05))
		if _next <= 0.0:
			_next = randf_range(TWITCH.x, TWITCH.y)
			_twitch(1.0)
		_kick = move_toward(_kick, 0.0, dt * 1.6)
		_goal -= dt * 0.006
		_gap = lerpf(_gap, maxf(_goal, LOW), minf(1.0, dt * 3.5))
		var breath := 0.035 * sin(_t * 1.366)
		press.put(1, _lay(_gap + breath * smoothstep(-0.1, 0.5, _gap) + 0.5 * _kick * smoothstep(0.1, 0.6, _gap)))
		body.toe_grip[1] = 0.2 + 0.8 * _kick
		if _gap < 1.2:
			press.spare_you(Vector3.UP, 0.8)
		if _holds:
			_untangle(dt)
			var close := 1.0 - smoothstep(0.1, 1.2, _gap)
			_p.fx.set_layer("sole", 0.12 * close, Color(0.2, 0.0, 0.03))
			_p.squashed = lerpf(Player.PRONE_RANGE.y, 0.24, 1.0 - smoothstep(-0.1, 0.25, _gap))
			if _gap < 0.12:
				_on_your_face(dt)
		if _passes(12.0) or _passes(38.0) or _passes(70.0):
			_say("asleep talks", 4.0)
		if _t > LASTS or _touching > ON_YOU or (not _holds and _loose and _t > 20.0 and _next < 1.0):
			_say("asleep wakes" if _touching > 0.0 else "asleep turns")
			_go("wakes")
		return false

	func _twitch(hard: float) -> void:
		_kick = clampf(0.35 + 0.35 * hard, 0.0, 1.0)
		_goal = maxf(LOW, _goal - SLIPS * randf_range(0.7, 1.2) * hard)
		_game.sfx.play("cloth", SolePress.foot_of(_f.body, 1).origin, -6.0, randf_range(0.8, 0.95))
		if _holds and _gap < 1.0:
			_buzz(0.3, 0.1)

	func _untangle(dt: float) -> void:
		var fast := _p.hand_speed()
		if fast > EASY.x and fast < EASY.y:
			_free += dt / WORK
			if int(_t / 0.9) != int((_t - dt) / 0.9):
				_game.sfx.play("yarn", _p.head(), -10.0, 0.9)
		elif fast > EASY.y * 1.4 and _next > 0.5 and _kick <= 0.0:
			_twitch(clampf(fast / EASY.y - 0.6, 0.6, 1.6))
		var left := ceili(STRANDS * (1.0 - _free))
		for i in STRANDS:
			if _strands[i].visible and i >= left:
				_strands[i].visible = false
				_game.sfx.play("yarn", _p.head(), -2.0, 1.2)
				_buzz(0.4, 0.1)
		if _free >= 1.0:
			_loose = true
			_let_you()
			_next = 9.0
			_game.hint("You are loose.", 3.0)

	func _on_your_face(dt: float) -> void:
		if _touching == 0.0:
			_game.sfx.play("sole_press", _p.head(), -2.0, 0.9)
			_dirty()
		_touching += dt
		press.sag(_p.head() + Vector3.UP * 0.3, 0.12, Vector3.UP, 1.6)
		if int(_touching / 1.4) != int((_touching - dt) / 1.4):
			_creak(clampf(_touching / ON_YOU, 0.0, 1.0))
			_hurt(BodyHealth.Part.HEAD, 3.0, CAUSE)
			_p.mind.hurt(2.0)

	func wakes(_dt2: float) -> bool:
		var body := _f.body
		var t := smoothstep(0.8, 0.8 + DOWN, _t)
		body.bed = 1.0 - t
		body.edge_feet = [_home(0).origin, _home(1).origin]
		# Up and away from you first.
		var up := smoothstep(0.0, 1.1, _t)
		press.put(1, _lay(lerpf(_gap, HIGH + 1.0, up)))
		if _gap < 1.2 and up < 0.9 and _holds:
			press.spare_you(Vector3.UP, 0.8)
		if _t > 1.3 and _holds:
			_let_you()
		if _t < 0.9 + DOWN:
			return false
		body.couch = false
		body.bed = 0.0
		body.sit = 1.0
		body.ground = Sofa.SEAT * _k
		body.feet = [body.edge_feet[0], body.edge_feet[1]]
		body.foot_lay = [Basis(), Basis()]
		_go("rises")
		return false

	func stop(her: Friend) -> void:
		super(her)
		if _blanket != null:
			_blanket.queue_free()
			_blanket = null
		_strands.clear()

	## From the seat over its edge and across your legs, with a fringe that has caught them.
	func _lay_blanket() -> void:
		_blanket = Node3D.new()
		_game.add_child(_blanket)
		var mid := _spot * Vector3(1, 0, 1) / _k
		var line := PackedVector2Array([Vector2(82.0, 9.12), Vector2(79.4, 9.12), Vector2(78.75, 8.8), Vector2(78.6, 7.0), Vector2(78.62, 4.0), Vector2(78.55, 1.2), Vector2(78.3, 0.42)])
		var ends := mid.z + 0.36  # over your shins
		for n in 5:
			line.append(Vector2(lerpf(78.0, ends, n / 4.0), 0.2 + 0.05 * sin(n * 2.0)))
		var wide := 3.2
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		const ACROSS := 18
		for a in ACROSS + 1:
			var x := lerpf(-wide, wide, float(a) / ACROSS)
			for n in line.size():
				var fold := 0.09 * sin(x * 4.2 + n * 0.5) * (1.0 if n > 1 else 0.3)
				var z := line[n].x + (fold if n > 1 and n < 7 else 0.0)
				var y := line[n].y + (fold * 0.4 if n >= 7 else 0.0)
				if n >= line.size() - 3:
					y = 0.03 + 0.09 * exp(-x * x * 18.0) + maxf(0.0, fold * 0.2)  # over your legs
				st.set_uv(Vector2(x, n))
				st.add_vertex(Vector3(mid.x + x, maxf(0.03, y), z) * _k)
		for a in ACROSS:
			for n in line.size() - 1:
				var i := a * line.size() + n
				var j := i + line.size()
				for v: int in [i, j, i + 1, j, j + 1, i + 1, i, i + 1, j, j, i + 1, j + 1]:
					st.add_index(v)
		st.generate_normals()
		var wool := Toon.room(Toon.Kind.CLOTH, Color("7fb6d8"), Color("5f93bd"), 0.8)
		_blanket.add_child(Toon.mesh(st.commit(), wool))
		_strands.clear()
		var yarn := Toon.room(Toon.Kind.CLOTH, Color("e9f3ff"))
		for i in STRANDS:
			# Out from under its edge, across your legs and around them.
			var z := lerpf(ends, mid.z + 0.17, (i % 6 + 0.5) / 6.0)
			var way := 1.0 if i % 2 == 0 else -1.0
			var slant := randf_range(-0.05, 0.05)
			var points := PackedVector3Array([Vector3(mid.x + way * randf_range(0.28, 0.4), 0.03, ends + 0.03) * _k])
			for n in 13:
				var a := PI * n / 12.0
				var out := 0.155 + 0.006 * (i / 6)
				points.append(Vector3(mid.x + way * out * cos(a), 0.012 + 0.082 * sin(a), z + slant * cos(a) + 0.008 * sin(a * 3.0 + i)) * _k)
			var strand := Toon.cord(points, 0.008 * _k, yarn, 5)
			_blanket.add_child(strand)
			_strands.append(strand)


# --- Ticklish -------------------------------------------------------------

## Her foot rests on you while she watches something. Hold still.
class Ticklish extends OnSofa:
	const COMES := 2.2
	const LASTS := 55.0
	const CALM := 0.28  # m/s she doesn't feel
	const FEELS := 0.75
	const KICK := 1.15
	const CAUSE := "her foot, tickled"
	const LIMBS := [BodyHealth.Part.L_ARM, BodyHealth.Part.R_LEG, BodyHealth.Part.THORAX, BodyHealth.Part.R_ARM, BodyHealth.Part.L_LEG]

	var _itch := 0.0
	var _kicking := -1.0
	var _side_way := 1.0
	var _line := 0.0
	var _rested := 0.0

	func _init(game: Node3D) -> void:
		super(game)
		id = "ticklish"

	func sat(dt: float) -> bool:
		_f.body.look_at_point = Vector3(75, 16, 40) * _k
		if _t - dt <= 0.0:
			_say("ticklish sits")
			_f.kitchen.living.lounge.switch_tv(true)
		if _t < 1.5:
			return false
		_itch = 0.0
		_kicking = -1.0
		_line = 6.0
		_on = SolePress.spot(1, 0.6)
		if not _here():
			if _t > 14.0:
				_go("rises")
			return false
		_go("rests")
		return false

	func rests(_dt2: float) -> bool:
		var over := _tread(COMES)
		_f.body.ground = Sofa.SEAT * _k
		if not over:
			return false
		if not _holds:
			_go("sat")
			return false
		_hurt(BodyHealth.Part.THORAX, 4.0, CAUSE)
		_dirty()
		_game.hint("She is ticklish. Hold still.", 5.0)
		_rested = 0.0
		_go("tickles")
		return false

	func tickles(dt: float) -> bool:
		var body := _f.body
		_rested += dt
		_line -= dt
		body.look_at_point = Vector3(75 + 3.0 * sin(_t * 0.4), 16, 40) * _k
		if _kicking >= 0.0:
			_kicks(dt)
			return false
		# It itched there, so she rubs that foot over whatever it is. Only so far, she is sitting.
		if (_count > 0 or _rested > 18.0) and _rolling(dt, 1.0):
			_itch = 0.0
			return false
		# What she feels: your hands, your head, and every sound that shakes you.
		var moves := maxf(_p.hand_speed(), _p.struggle_speed() * 0.5)
		if _t > 1.5:
			_itch += dt * (FEELS * clampf((moves - CALM) / 0.8, 0.0, 1.6) - 0.12)
		_itch = clampf(_itch, 0.0, 1.0)
		var squirm := smoothstep(0.15, 0.8, _itch)
		_tilt(0.1 * maxf(0.0, sin(_t * 0.9)) * (1.0 - squirm) + 0.06 * squirm * sin(_t * 17.0) + 0.06 * squirm)
		body.toe_grip[1] = clampf(0.25 + 0.2 * sin(_t * 1.3) + squirm * (0.4 + 0.4 * sin(_t * 15.0)), 0.0, 1.0)
		_p.squashed = 0.33
		press.spare_you(Vector3.UP)
		_p.fx.set_layer("sole", 0.15 * squirm, Color(0.3, 0.0, 0.03))
		if _itch > 0.35 and _line <= 0.0 and _f.quiet(0.5):
			_line = 7.0
			_say("ticklish itches", 3.0)
		if _itch >= 1.0:
			_kicking = 0.0
			_side_way = -_side_way
			_say("ticklish kicks", 3.0)
			_line = 6.0
		if _rested > LASTS:
			_say("ticklish goes")
			_go("lifts")
		return false

	## Up it jerks, and down again, flat and hard.
	func _kicks(dt: float) -> void:
		var was := _kicking
		_kicking += dt / KICK
		var up := smoothstep(0.0, 0.3, _kicking) * (1.0 - smoothstep(0.42, 0.62, _kicking))
		var lay := _foot.basis * Basis(Vector3.RIGHT, 0.35 * up) * Basis(Vector3.BACK, 0.18 * up * _side_way)
		press.put(1, Transform3D(lay, _foot.origin + Vector3(0.25 * _side_way * up, 1.05 * up, -0.35 * up) * _k))
		_f.body.toe_grip[1] = 1.0 - up
		press.spare_you(Vector3.UP, 0.9)
		_p.squashed = lerpf(0.33, 0.24, smoothstep(0.55, 0.62, _kicking) * (1.0 - smoothstep(0.8, 1.0, _kicking)))
		if _kicking >= 0.62 and was < 0.62:
			_count += 1
			_f.body.jolt(1, 0.5)
			_game.sfx.play("slap", _p.head(), 4.0, randf_range(0.7, 0.85))
			_buzz(1.0, 0.4)
			var part: int = LIMBS[_count % LIMBS.size()]
			if _count % 3 == 0 and part != BodyHealth.Part.THORAX:
				_snap(part, CAUSE)
			else:
				_creak(0.7)
				_hurt(part, 9.0, CAUSE)
			_hurt(BodyHealth.Part.HEAD, 2.0, CAUSE)
			_p.mind.hurt(3.0)
			_dirty()
		if _kicking >= 1.0:
			_kicking = -1.0
			_itch = 0.25

	func lifts(_dt2: float) -> bool:
		if _holds:
			press.spare_you(Vector3.UP)
		press.swing(1, _from[1], Transform3D(Basis(Vector3.RIGHT, 0.2), _foot.origin + Vector3(0, 2.0, -1.0) * _k), clampf(_t / 1.0, 0.0, 1.0))
		if _t > 0.9:
			_let_you()
		if _t > 1.0:
			_f.kitchen.living.lounge.switch_tv(false)
			_go("rises")
		return false

	func stop(her: Friend) -> void:
		super(her)
		her.kitchen.living.lounge.switch_tv(false)
