class_name Schemes
extends RefCounted
## Her cunning tricks: those that lie to you, and those that lead her to where you live. Some
## are steps of a Plan. What a trick is, is in trick.gd; the plain ones are in tricks.gd.


static func all() -> Array[Trick]:
	return [WorstHour.new(), HumPhone.new(), PlayDumb.new(), FalseLeave.new(), LetGo.new(), Follow.new(),
		LayFlour.new(), ReadFlour.new(), Weak.new(), OtherSide.new(), WaitOut.new(), Ponder.new()]


static func _ahead(her: Friend, high := 10.0) -> Vector3:
	return her.body.ground + (her._forward() * 30.0 + Vector3(0, high, 0)) * Kitchen.K


## Where you come out: the way out of the place she believes in most, or of one you often use.
static func your_door(her: Friend) -> Vector3:
	var t := her.theories.top()
	if not t.is_empty():
		return t.pos * Kitchen.K
	return her.wits.haunt(her.rng, 0.8)


## She has learned when you go out, and is already standing there.
class WorstHour extends Tricks.Ambush:
	func _init() -> void:
		id = "worst hour"

	func appeal(her: Friend) -> float:
		if not her.knows or not _any(her) or her.wits.busiest() < 0:
			return 0.0
		return 2.5 if her.wits.busiest() == her.wits._part() else 0.0

	func begin(her: Friend) -> void:
		if at == Vector3.INF:
			var home := Schemes.your_door(her)
			if home != Vector3.INF:
				at = Wits.door_of(her.kitchen, home)
		super(her)
		_wait = her.rng.randf_range(70.0, 170.0) * minf(1.3, float(her.traits.patience))


## Her phone hums in the kitchen, and it is her voice. She stands behind the way out that she
## thinks is yours. Nothing gives it away.
class HumPhone extends Tricks.Ambush:
	const SETS := 4.0  # seconds until it plays
	var _step := 0
	var _t := 0.0
	var _home := Vector3.INF

	func _init() -> void:
		id = "hum phone"

	func appeal(her: Friend) -> float:
		return 1.0 if her.knows and not her.theories.top().is_empty() and her.kitchen.phone.here else 0.0

	func begin(her: Friend) -> void:
		_step = 0
		_t = 0.0
		_home = Schemes.your_door(her)
		_there = false
		if _home == Vector3.INF:
			return
		var phone: Vector3 = her.kitchen.phone.global_position
		her._path = her.kitchen.path(her.body.ground, her._beside(phone))

	func tick(her: Friend, dt: float) -> bool:
		if _home == Vector3.INF:
			return true
		if _step == 2:
			return super(her, dt)
		her._walk(dt, 7.5 * Kitchen.K)
		if not her._path.is_empty():
			her.body.look_at_point = Schemes._ahead(her, 12.0)
			return false
		var phone: Vector3 = her.kitchen.phone.global_position
		her._face(phone, dt)
		her.body.look_at_point = phone
		_t += dt
		if _t < SETS:
			return false
		_step = 2
		her.phone_hums = true
		at = Wits.door_of(her.kitchen, _home)
		_wait = 0.0
		super.begin(her)
		_wait = her.rng.randf_range(60.0, 150.0)
		return false

	func stop(her: Friend) -> void:
		super(her)
		her.phone_hums = false

	func waiting() -> bool:
		return _step == 2 and _there

	func mute() -> void:
		pass  # not even her breath


## She searches the wrong place, sighs and gives up. She has known all along.
class PlayDumb extends Trick:
	const LOOK := 5.0
	var real := Vector3.INF
	var wrong := Vector3.INF
	var _step := 0
	var _t := 0.0

	func _init() -> void:
		id = "play dumb"

	func appeal(her: Friend) -> float:
		return 1.2 if her.knows and her.hunch.on and her.hunch.sure() > 0.3 else 0.0

	func begin(her: Friend) -> void:
		_step = 0
		_t = 0.0
		if real == Vector3.INF:
			real = her.hunch.best(her)
		if real == Vector3.INF:
			return
		wrong = Vector3.INF
		var most := 0.0
		for p in her.hunch.places:
			var d: float = (p.at as Vector3).distance_to(real) / Kitchen.K
			if d < 13.0 or d > 40.0 or Kitchen._between_walls(p.at) != Kitchen._between_walls(real):
				continue
			# The wronger the better, but not with a long walk.
			var worth := her.rng.randf() + 1.0 - her._flat(p.at).length() / (50.0 * Kitchen.K)
			if worth > most:
				most = worth
				wrong = p.at
		if wrong != Vector3.INF:
			her._path = her.kitchen.path(her.body.ground, her.kitchen.lookout(wrong))
			her.say(["Hmm. It went THIS way, I think.", "Over here, maybe?", "I bet you're in here."][her.rng.randi() % 3])

	func tick(her: Friend, dt: float) -> bool:
		if real == Vector3.INF or wrong == Vector3.INF:
			return true
		_t += dt
		match _step:
			0:  # to the wrong place
				her._walk(dt, 7.5 * Kitchen.K)
				her.body.look_at_point = Schemes._ahead(her)
				if her._path.is_empty():
					her._face(wrong, dt)
					if her._facing(wrong) and her._swing_foot < 0:
						_next(1)
						her._crouch_goal = 1.0 if wrong.y < Friend.LOW * Kitchen.K else 0.0
			1:  # and a good look at nothing
				her._walk(dt, 0.0)
				her.body.look_at_point = wrong + her._forward().cross(Vector3.UP) * sin(_t * 1.4) * 8.0 * Kitchen.K
				if _t > LOOK:
					her._crouch_goal = 0.0
					her.voice.utter("annoyed")
					her.say(["*sigh* Nothing. I'm getting old.", "I could have sworn... Oh well.", "Gone. You win, little thing."][her.rng.randi() % 3], 3.5)
					_next(2)
					var away := her.body.ground + (her.body.ground - real).normalized() * 14.0 * Kitchen.K
					her._path = her.kitchen.path(her.body.ground, away)
			2:  # off, with a hum
				her._walk(dt, 7.0 * Kitchen.K)
				her.body.look_at_point = Schemes._ahead(her, 14.0)
				if her._path.is_empty() and _t > 3.0 or _t > 14.0:
					_next(3)
					her.quiet_feet = true
					her._path = her.kitchen.path(her.body.ground, her.kitchen.lookout(real))
			3:  # and back, on tiptoe
				her._walk(dt, 5.0 * Kitchen.K)
				her.body.look_at_point = Schemes._ahead(her)
				if her._path.is_empty():
					her.suspicion.last_known = real
					her.suspicion.persistent = true
					her.suspicion.value = Suspicion.SEARCH_AT + 15.0
					her.suspicion.level = Suspicion.Level.SEARCHING
					her._patience = maxf(her._patience, 20.0)
					her._set_state(Friend.State.INVESTIGATE)
					return true
		return false

	func _next(step: int) -> void:
		_step = step
		_t = 0.0

	func stop(_her: Friend) -> void:
		real = Vector3.INF

	func deaf() -> bool:
		return true

	## Where her eyes flick to while she pretends: anywhere but the right place.
	func lie() -> Vector3:
		return wrong


## She goes out at the same time every day. Today the door closes, and she is still inside.
class FalseLeave extends Tricks.Ambush:
	var _step := 0
	var _t := 0.0

	func _init() -> void:
		id = "false leave"

	func appeal(_her: Friend) -> float:
		return 0.0  # Friend._routine starts it when it is time for her errand

	func begin(her: Friend) -> void:
		_step = 0
		_t = 0.0
		_there = false
		her.say("Just popping out for a minute~")
		her._path = her.kitchen.path(her.body.ground, Friend.DOOR)
		her._path.append(Friend.DOOR.lerp(Friend.OUTSIDE, 0.35))

	func tick(her: Friend, dt: float) -> bool:
		_t += dt
		if _step == 2:
			return super(her, dt)
		her._walk(dt, 7.0 * Kitchen.K if _step == 0 else 5.0 * Kitchen.K)
		her.body.look_at_point = Schemes._ahead(her, 14.0)
		if not her._path.is_empty():
			return false
		if _step == 0:
			# Back in before it falls shut.
			_step = 1
			_t = 0.0
			her.quiet_feet = true
			her._path = her.kitchen.path(Friend.DOOR, Friend.DOOR + (Friend.DOOR - Friend.OUTSIDE).normalized() * 9.0 * Kitchen.K)
			return false
		if _t < 6.0:
			return false  # not a breath, until the house believes it
		_step = 2
		var home := Schemes.your_door(her)
		if home == Vector3.INF:
			return true
		at = Wits.door_of(her.kitchen, home)
		super.begin(her)
		_wait = her.rng.randf_range(60.0, 140.0)
		return false

	func waiting() -> bool:
		return _step == 2 and _there

	func mute() -> void:
		pass


## She sees you and does nothing. She wants to know where you live, so she only looks, until
## you have gone home, or until you have looked back at her for too long.
class Stalk extends Trick:
	const LOOKED := 3.0  # seconds, all together
	const NEAR := 11.0  # layout units: at that distance she'd rather have you
	const GONE := 9.0  # seconds out of her sight until she believes that you are home
	const DAWDLE := 45.0  # and in it, going nowhere
	var looked := 0.0
	var _gone := 0.0
	var _here := 0.0
	var _from := Vector3.ZERO
	var _went_in := false

	func begin(her: Friend) -> void:
		looked = 0.0
		_gone = 0.0
		_here = 0.0
		_went_in = false
		_from = her.player.global_position
		her.hush()

	func deaf() -> bool:
		return true

	func blind() -> bool:
		return true

	func staring() -> bool:
		return true

	func tick(her: Friend, dt: float) -> bool:
		var you := her.player
		_move(her, dt)
		her.body.look_at_point = her.suspicion.last_known + Vector3(0, 0.8, 0)
		if her.sees_player <= 0.0:
			_gone += dt
			# She sees you go in there, and nothing else that small is alive in here.
			if _gone < 0.5 and Kitchen.in_hole(you.global_position):
				_went_in = true
			if _gone < GONE:
				return false
			_learn(her)
			return true
		_gone = 0.0
		var to_her := her.body.eye() - you.head()
		if you.facing().angle_to(to_her * Vector3(1, 0, 1)) < 0.45:
			looked += dt
		if you.global_position.distance_to(_from) > 4.0 * Kitchen.K:
			_from = you.global_position
			_here = 0.0
		_here += dt
		if looked > LOOKED or _here > DAWDLE or her._flat(you.global_position).length() < NEAR * Kitchen.K:
			her.moods.saw("brave" if looked > LOOKED else "obedient", 0.1)
			her.cut_in(["You're not going home, are you?", "Clever. Then I'll have you now.", "Fine. No walk home for you."][her.rng.randi() % 3], 2.5)
			her.suspicion.value = Suspicion.HUNT_AT
			her.suspicion.level = Suspicion.Level.HUNTING
			her._set_state(Friend.State.HUNT)
			return true
		return false

	func _move(her: Friend, dt: float) -> void:
		her._walk(dt, 0.0)
		her._face(her.suspicion.last_known, dt * 0.5)

	## You are gone. She has seen where.
	func _learn(her: Friend) -> void:
		var at := Kitchen.HOME if _went_in else her.suspicion.last_known
		her.theories.clue(her.kitchen, "followed", at)
		if _went_in:
			her.theories.tested(Kitchen.HOME, true)
			her.found_home.emit()
		her.lessons.worked(her.past.day)
		her.suspicion.calm()
		her.hunch.stop()
		her._scheme_in = her.rng.randf_range(8.0, 20.0)


class LetGo extends Stalk:
	func _init() -> void:
		id = "let go"


## The escape was too easy. She is somewhere behind you, and stands still when you turn round.
class Follow extends Stalk:
	const BEHIND := 24.0
	var _repath := 0.0

	func _init() -> void:
		id = "follow"

	func begin(her: Friend) -> void:
		super(her)
		her.quiet_feet = true

	func _move(her: Friend, dt: float) -> void:
		var to := her.suspicion.last_known
		var far := her._flat(to).length() / Kitchen.K
		var you := her.player
		var turned := her.sees_player > 0.0 and you.facing().angle_to((her.body.eye() - you.head()) * Vector3(1, 0, 1)) < 0.9
		_repath -= dt
		if turned or far < BEHIND:
			her._path.clear()
		elif _repath <= 0.0:
			_repath = 0.8
			her._path = her.kitchen.path(her.body.ground, to)
		her._walk(dt, 6.0 * Kitchen.K)
		if her._path.is_empty():
			her._face(to, dt * 0.5)

	func _learn(her: Friend) -> void:
		super(her)
		her.quiet_feet = false


## Flour, where she thinks that you come out. You hear the sieve, if you are awake.
class LayFlour extends Trick:
	const SIEVES := 7.0
	var _at := Vector3.INF
	var _t := 0.0

	func _init() -> void:
		id = "flour"

	func appeal(her: Friend) -> float:
		return 1.6 if her.knows and not her.flour.on and not her.theories.untested().is_empty() else 0.0

	func begin(her: Friend) -> void:
		_t = 0.0
		var t := her.theories.untested()
		_at = Vector3.INF
		if t.is_empty():
			return
		_at = Wits.door_of(her.kitchen, t.pos * Kitchen.K) * Vector3(1, 0, 1)
		her._path = her.kitchen.path(her.body.ground, Tricks.Bait.beside(her, _at))

	func tick(her: Friend, dt: float) -> bool:
		if _at == Vector3.INF:
			return true
		her._walk(dt, 6.5 * Kitchen.K)
		if not her._path.is_empty():
			her.body.look_at_point = Schemes._ahead(her)
			return false
		her._face(_at, dt)
		her.body.look_at_point = _at
		if _t == 0.0 and not her._facing(_at):
			return false
		var before := _t
		_t += dt
		her._crouch_goal = 0.6 if _t < SIEVES - 1.0 else 0.0
		var shakes := Vector3(sin(_t * 9.0) * 0.5, 7.0, cos(_t * 1.1) * 1.5) * Kitchen.K
		her.body.reach_point = her.body.hand_rest().lerp(_at + shakes, smoothstep(0.4, 1.6, _t) * (1.0 - smoothstep(SIEVES - 1.0, SIEVES, _t)))
		if before < 1.8 and _t >= 1.8:
			her.flour.lay(her.theories.untested().get("pos", _at / Kitchen.K) * Kitchen.K, _at, her.kitchen)
		if _t > 1.8 and _t < SIEVES - 1.0:
			her.flour.cover = clampf((_t - 1.8) / (SIEVES - 2.8), 0.0, 1.0)
			if int(_t * 4.0) != int(before * 4.0):
				her.sfx.play("rustle", _at + Vector3(0, 6.0 * Kitchen.K, 0), -6.0, Sfx.vary(1.5, 1.9))
		if _t < SIEVES:
			return false
		her.flour.cover = 1.0
		return true

	func stop(her: Friend) -> void:
		her.body.reach_point = null

	func deaf() -> bool:
		return true


## She bends down to it in the morning and reads what you have written there.
class ReadFlour extends Trick:
	var _t := 0.0

	func _init() -> void:
		id = "read flour"

	func appeal(her: Friend) -> float:
		return 6.0 if her.flour.on and her.flour.age > Flour.WAITS else 0.0

	func begin(her: Friend) -> void:
		_t = 0.0
		if her.flour.on:
			her._path = her.kitchen.path(her.body.ground, Tricks.Bait.beside(her, her.flour.middle))

	func tick(her: Friend, dt: float) -> bool:
		if not her.flour.on:
			return true
		her._walk(dt, 7.5 * Kitchen.K)
		if not her._path.is_empty():
			her.body.look_at_point = Schemes._ahead(her)
			return false
		her._face(her.flour.middle, dt)
		her.body.look_at_point = her.flour.middle
		_t += dt
		her._crouch_goal = 1.0 if _t < 4.0 else 0.0
		if _t < 5.0:
			return false
		var right := her.flour.trodden()
		her.theories.tested(her.flour.home, right)
		her.lessons.worked(her.past.day) if right else null
		if right:
			her.say(["Tiny feet. In and out, in and out~", "There you are. Written all over my floor.", "I KNEW it. Look at those little toes."][her.rng.randi() % 3], 4.0)
			her.wits.note(her.flour.home, 2.0)
			if Kitchen.in_hole(her.flour.home):
				her.found_home.emit()
		else:
			her.say(["Hm. Not a single print.", "Nobody? Then where...", "So it's not here."][her.rng.randi() % 3], 3.0)
		her.flour.sweep_up()
		return true


## You bleed, or you limp. You will need food and something to tie around it, and she knows
## where those are.
class Weak extends Tricks.Ambush:
	func _init() -> void:
		id = "weak"

	func appeal(her: Friend) -> float:
		return 5.0 if her.knows and her.weak_for > 0.0 else 0.0

	func begin(her: Friend) -> void:
		var best := Vector3.INF
		var near := INF
		for i: Item in her.get_tree().get_nodes_in_group("items"):
			if i.holder != null or i.stowed or Kitchen.in_hole(i.global_position) or i.global_position.y > 1.5:
				continue
			if i.kind not in ["bandage", "tissue", "thread", "water"] and not (i.is_food() and i.kind != "tiny"):
				continue
			var d := i.global_position.distance_to(her.weak_at)
			if d < near:
				near = d
				best = i.global_position
		if best == Vector3.INF:
			return
		at = best * Vector3(1, 0, 1) + Vector3(0, 0.3, 0)
		super(her)
		_wait = her.rng.randf_range(35.0, 80.0)


## You look at her foot at the front, while her hand comes in at the back.
class OtherSide extends Trick:
	var at := Vector3.INF
	var _back := Vector3.INF
	var _step := 0
	var _t := 0.0

	func _init() -> void:
		id = "other side"

	func appeal(_her: Friend) -> float:
		return 0.0  # Friend._investigate starts it, in front of something you are under

	func begin(her: Friend) -> void:
		_step = 0
		_t = 0.0
		_back = behind(her, at)
		if _back != Vector3.INF:
			her.say(["Come out, come out~", "I can wait right HERE.", "Is there somebody under there?"][her.rng.randi() % 3])

	static func behind(her: Friend, p: Vector3) -> Vector3:
		if p == Vector3.INF:
			return Vector3.INF
		var front := (her.body.ground - p) * Vector3(1, 0, 1)
		var best := Vector3.INF
		var most := 1.5  # radians round it at least
		for gap: float in [8.0, 10.0, 12.0]:
			for i in 16:
				var to := p * Vector3(1, 0, 1) + Vector3(gap * Kitchen.K, 0, 0).rotated(Vector3.UP, TAU * i / 16.0)
				var turn := front.angle_to(to - p)
				if turn > most and her.kitchen.can_stand(to) and Kitchen._between_walls(to) == Kitchen._between_walls(p):
					most = turn
					best = to
		return best

	func tick(her: Friend, dt: float) -> bool:
		if _back == Vector3.INF:
			return true
		var before := _t
		_t += dt
		her._walk(dt, 5.0 * Kitchen.K)
		match _step:
			0:
				her._face(at, dt)
				her.body.look_at_point = at
				# So that you hear where she is.
				for tap: float in [0.8, 1.5, 2.2]:
					if before < tap and _t >= tap:
						her.sfx.play("step_tile", her.body.feet[1], -4.0, Sfx.vary(0.95, 1.05))
						her.stepped.emit(her.body.feet[1], 0.3)
				if _t > 3.0:
					_step = 1
					her.quiet_feet = true
					her._path = her.kitchen.path(her.body.ground, _back)
			1:
				her.body.look_at_point = Schemes._ahead(her, 6.0)
				if her._path.is_empty():
					her._face(at, dt)
					if her._facing(at) and her._swing_foot < 0:
						_step = 2
						_t = 0.0
						her._crouch_goal = 1.0
			2:
				her.body.look_at_point = at + her._forward().cross(Vector3.UP) * sin(_t * 1.5) * 6.0 * Kitchen.K
				if her.sees_player > 0.05 and her.body.crouch > 0.9:
					her.body.look_at_point = her.player.head()
					her.suspicion.last_known = her.player.global_position
					if her._can_reach():
						her._start_reach()
						return true
				if _t > 7.0:
					her.wits.checked(at)
					her.hunch.looked(at)
					return true
		return false

	func stop(_her: Friend) -> void:
		at = Vector3.INF

	func deaf() -> bool:
		return true


## She can't get at you, so she stands by until you have no breath left.
class WaitOut extends Tricks.Ambush:
	func _init() -> void:
		id = "wait out"

	func appeal(_her: Friend) -> float:
		return 0.0  # Friend._peek starts it

	func begin(her: Friend) -> void:
		super(her)
		_wait = her.rng.randf_range(30.0, 100.0) * minf(1.5, float(her.traits.patience))

	func tick(her: Friend, dt: float) -> bool:
		if _there and her.ears.last in ["breath", "gasp"] and her.ears.ago < 0.3:
			her.cut_in(["Out of breath?", "There. I heard that~", "You breathe so LOUD."][her.rng.randi() % 3], 2.5)
			her.suspicion.persistent = true
			her._set_state(Friend.State.INVESTIGATE)
			return true
		return super(her, dt)


## You were there, and now you aren't. She doesn't move at all, and then she looks at the side
## where you did not run to.
class Ponder extends Trick:
	var _left := 0.0
	var _other := Vector3.ZERO

	func _init() -> void:
		id = "ponder"

	func appeal(_her: Friend) -> float:
		return 0.0  # Friend._react starts it

	## She is after you already, so only the sight of you ends it.
	func deaf() -> bool:
		return true

	func begin(her: Friend) -> void:
		_left = her.rng.randf_range(2.5, 6.5)
		_other = her.body.ground - her.hunch.heading * 20.0 * Kitchen.K
		her.listening = true

	func tick(her: Friend, dt: float) -> bool:
		_left -= dt
		her._walk(dt, 0.0)
		if _left > 1.6:
			her.body.look_at_point = her.suspicion.last_known
		else:
			her._face(_other, dt * 0.6)
			her.body.look_at_point = _other
		if _left > 0.0:
			return false
		her._set_state(Friend.State.INVESTIGATE)
		return true
