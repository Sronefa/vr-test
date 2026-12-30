class_name Tricks
extends RefCounted
## What she comes up with between her chores to catch you. What a trick is, and how to add
## one, is in trick.gd. Where to do it she takes from wits.gd.

const ROOMS := {Kitchen.KITCHEN: "the kitchen", Kitchen.BEDROOM: "my bedroom", Kitchen.HALL: "the hallway", Kitchen.LIVING: "the living room", -1: "the bathroom"}


static func all() -> Array[Trick]:
	return [Check.new(), Ambush.new(), DoubleBack.new(), Bait.new(), Listen.new()]


## She walks up to a hiding place and looks under it. Mostly one of yours, now and then any.
class Check extends Trick:
	const LOOK := 5.0
	var at := Vector3.INF
	var line := ""  # said on arrival, for something she found
	var _down := -1.0  # seconds since she got there, or -1
	var _repath := 0.0

	func _init() -> void:
		id = "check"

	func appeal(her: Friend) -> float:
		return 1.0 + minf(her.wits.total(), 4.0) * 0.15

	func begin(her: Friend) -> void:
		_down = -1.0
		if at == Vector3.INF:
			if her.rng.randf() > 0.25:
				at = her.wits.haunt(her.rng)
			if at == Vector3.INF:
				at = her.wits.curious(her)
		if at == Vector3.INF:
			return
		var goal := at if not Kitchen.in_hole(at) else Wits.door_of(her.kitchen, at)
		her._path = her.kitchen.path(her.body.ground, her.kitchen.lookout(goal))

	func tick(her: Friend, dt: float) -> bool:
		if at == Vector3.INF:
			return true
		if _down < 0.0:
			# Not a glance at where she is going, until she is there.
			her.body.look_at_point = her.body.ground + (her._forward() * 30.0 + Vector3(0, 12, 0)) * Kitchen.K
			her._walk(dt, 7.5 * Kitchen.K)
			if not her._path.is_empty():
				return false
			her._face(at, dt)
			if not her._facing(at) or her._swing_foot >= 0:
				return false
			_down = 0.0
			her._crouch_goal = 1.0 if at.y < 6.0 * Kitchen.K else 0.0
			if line != "":
				her.say(line, 3.5)
			elif her.rng.randf() < 0.6:
				her.say(_words(her))
			return false
		_down += dt
		her._walk(dt, 0.0)
		var side := her._forward().cross(Vector3.UP) * sin(_down * 1.4) * 8.0 * Kitchen.K
		her.body.look_at_point = at + side + Vector3(0, 0.5, 0)
		if _down < LOOK:
			return false
		if her.sees_player > 0.05:
			her.suspicion.last_known = her.player.global_position
			her.suspicion.value = maxf(her.suspicion.value, Suspicion.SEARCH_AT + 15.0)
			return true  # and she goes on from there by herself
		if line == "":
			her.wits.checked(at)
		return true

	func stop(_her: Friend) -> void:
		at = Vector3.INF
		line = ""

	func _words(her: Friend) -> String:
		if not her.knows:
			return ["Is it under here?", "Nothing better be living under here."][her.rng.randi() % 2]
		if her.wits.how_sure(at) > 2.0:
			return ["You like it here, don't you?", "Your favourite spot~", "Home again?"][her.rng.randi() % 3]
		return ["Peekaboo~", "Just checking~", "What about... here?"][her.rng.randi() % 3]


## On tiptoe to a place where you come out sooner or later, and then not a sound.
class Ambush extends Trick:
	const TIPTOE := 5.0
	var at := Vector3.INF  # what she watches
	var spot := Vector3.INF  # where she stands
	var _wait := 0.0
	var _there := false
	var _haunt := Vector3.INF

	func _init() -> void:
		id = "ambush"

	func appeal(her: Friend) -> float:
		return 0.6 + minf(her.wits.total(), 6.0) * 0.2 if her.knows and _any(her) else 0.0

	func _any(her: Friend) -> bool:
		return her.wits.habits.any(func(h: Dictionary) -> bool: return h.sure >= 0.8)

	func begin(her: Friend) -> void:
		_there = false
		if at == Vector3.INF:
			_haunt = her.wits.haunt(her.rng, 0.8)
			if _haunt == Vector3.INF:
				return
			at = Wits.door_of(her.kitchen, _haunt)
		else:
			_haunt = at
		spot = stand(her, _haunt, at)
		_wait = her.rng.randf_range(25.0, 80.0) * float(her.traits.patience)
		her.quiet_feet = true
		her._path = her.kitchen.path(her.body.ground, spot)

	func tick(her: Friend, dt: float) -> bool:
		if at == Vector3.INF:
			return true
		her._walk(dt, TIPTOE * Kitchen.K)
		if not her._path.is_empty():
			her.body.look_at_point = her.body.ground + (her._forward() * 30.0 + Vector3(0, 8, 0)) * Kitchen.K
			return false
		_there = true
		her._face(at, dt)
		her.body.look_at_point = at + Vector3(0, 0.5, 0)
		_wait -= dt
		if _wait > 0.0:
			return false
		her.wits.checked(_haunt)
		if her.rng.randf() < 0.5:
			her.say(["Hmph. Not today, then.", "My legs hurt. You win this one.", "I was SO sure."][her.rng.randi() % 3])
		return true

	func stop(_her: Friend) -> void:
		at = Vector3.INF
		_there = false

	func deaf() -> bool:
		return true

	func waiting() -> bool:
		return _there

	## Where she sees `door` and you, inside at `from`, don't see her feet.
	static func stand(her: Friend, from: Vector3, door: Vector3) -> Vector3:
		var k := Kitchen.K
		var space := her.get_world_3d().direct_space_state
		var way_out := (door - from) * Vector3(1, 0, 1)
		var best := door
		var most := -INF
		for gap: float in [8.0, 11.0, 15.0]:
			for i in 16:
				var p := door * Vector3(1, 0, 1) + Vector3(gap * k, 0, 0).rotated(Vector3.UP, TAU * i / 16.0)
				if not her.kitchen.can_stand(p) or Kitchen._between_walls(p) != Kitchen._between_walls(door):
					continue
				var eye := p + Vector3(0, 27.0 * k, 0)
				if not space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, door + Vector3(0, 0.6, 0), Layers.WORLD)).is_empty():
					continue
				var worth := her.rng.randf()
				var slipped := her.lessons.way_from(door)
				if slipped != Vector3.ZERO:
					# You got away over there the last time.
					worth += 2.2 * (PI - slipped.angle_to(p - door)) / PI
				if way_out.length() > 0.1:
					worth += way_out.angle_to(p - door)  # beside or behind it, not in front
				if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from + Vector3(0, 0.6, 0), p + Vector3(0, 0.6 * k, 0), Layers.WORLD)).is_empty():
					worth += 2.0
				if worth > most:
					most = worth
					best = p
		return best


## Off to another room, loudly. Then back without a sound.
class DoubleBack extends Trick:
	var _back := Vector3.INF
	var _turn := 0.0
	var _step := 0

	func _init() -> void:
		id = "double back"

	func appeal(her: Friend) -> float:
		return 0.8 if her.knows else 0.0

	func begin(her: Friend) -> void:
		_step = 0
		_turn = her.rng.randf_range(3.0, 9.0)
		var here := Kitchen._between_walls(her.body.ground)
		_back = her.wits.haunt(her.rng)
		if _back == Vector3.INF or Kitchen._between_walls(_back) != here:
			_back = her.body.ground
		var others := Kitchen.SPOTS.filter(func(s: Dictionary) -> bool: return Kitchen._between_walls(s.pos * Kitchen.K) != here)
		var goal: Vector3 = others[her.rng.randi() % others.size()].pos * Kitchen.K
		her.say("Well, I'll be in %s~" % ROOMS.get(Kitchen._between_walls(goal), "the other room"), 3.5)
		her._path = her.kitchen.path(her.body.ground, goal)

	func tick(her: Friend, dt: float) -> bool:
		her._walk(dt, (5.0 if _step == 2 else 8.0) * Kitchen.K)
		if not her._path.is_empty():
			her.body.look_at_point = her.body.ground + (her._forward() * 30.0 + Vector3(0, 10, 0)) * Kitchen.K
			return false
		_turn -= dt
		match _step:
			0, 1:
				_step = 1
				if _turn <= 0.0:
					_step = 2
					her.quiet_feet = true
					her._path = her.kitchen.path(her.body.ground, her.kitchen.lookout(Wits.door_of(her.kitchen, _back)))
					_turn = 7.0
			2:
				her._face(_back, dt)
				var side := her._forward().cross(Vector3.UP) * sin(_turn * 1.2) * 12.0 * Kitchen.K
				her.body.look_at_point = _back + side + her._forward() * 6.0 * Kitchen.K
				if _turn <= 0.0:
					her.wits.checked(_back)
					return true
		return false

	func deaf() -> bool:
		return true


## Your favourite food in the open, and her where you don't see her.
class Bait extends Trick:
	var _at := Vector3.INF
	var _down := 0.0
	var _laid := false
	var _watch := Ambush.new()

	func _init() -> void:
		id = "bait"

	func appeal(her: Friend) -> float:
		return 0.9 if her.knows and her.wits.haunt(her.rng) != Vector3.INF and her.wits.baits.is_empty() else 0.0

	func begin(her: Friend) -> void:
		_laid = false
		_down = 0.0
		var haunt := her.wits.haunt(her.rng)
		_at = Vector3.INF
		if haunt == Vector3.INF:
			return
		var door := Wits.door_of(her.kitchen, haunt)
		# In the open nearby, where she can put it and you have to come out for it.
		for i in 24:
			var p := door * Vector3(1, 0, 1) + Vector3(her.rng.randf_range(3.0, 9.0) * Kitchen.K, 0, 0).rotated(Vector3.UP, her.rng.randf() * TAU)
			if her.kitchen.can_stand(p) and not her.kitchen.is_covered(p) and Kitchen._between_walls(p) == Kitchen._between_walls(door):
				_at = p
				break
		if _at != Vector3.INF:
			her._path = her.kitchen.path(her.body.ground, beside(her, _at))

	func tick(her: Friend, dt: float) -> bool:
		if _at == Vector3.INF:
			return true
		if _laid:
			return _watch.tick(her, dt)
		her._walk(dt, 7.0 * Kitchen.K)
		if not her._path.is_empty():
			her.body.look_at_point = her.body.ground + (her._forward() * 30.0 + Vector3(0, 10, 0)) * Kitchen.K
			return false
		her._face(_at, dt)
		her.body.look_at_point = _at
		if _down == 0.0 and not her._facing(_at):
			return false
		_down += dt
		her._crouch_goal = 1.0 if _down < 3.0 else 0.0
		her.body.reach_point = her.body.hand_rest().lerp(_at + Vector3(0, 1.0 * Kitchen.K, 0), smoothstep(1.2, 2.6, _down) * (1.0 - smoothstep(3.0, 4.0, _down)))
		if _down - dt < 2.8 and _down >= 2.8:
			her.lay(her.wits.favourite(her.rng), _at + Vector3(0, 0.6, 0))
			her.say(["Oops, I dropped something~", "There. Somebody must be hungry.", "Just a little snack. For nobody."][her.rng.randi() % 3], 3.5)
		if _down > 4.5:
			her.body.reach_point = null
			_laid = true
			_watch.at = _at
			_watch.begin(her)
		return false

	func stop(her: Friend) -> void:
		her.body.reach_point = null
		_laid = false
		_watch.stop(her)

	func deaf() -> bool:
		return true

	func waiting() -> bool:
		return _laid and _watch.waiting()

	static func beside(her: Friend, p: Vector3) -> Vector3:
		var way := (her.body.ground - p) * Vector3(1, 0, 1)
		return p + (way.normalized() if way.length() > 0.1 else Vector3.FORWARD) * 7.0 * Kitchen.K


## She stops wherever she is, and listens.
class Listen extends Trick:
	var _left := 0.0

	func _init() -> void:
		id = "listen"

	func appeal(_her: Friend) -> float:
		return 0.7

	func begin(her: Friend) -> void:
		_left = her.rng.randf_range(7.0, 14.0)
		her.listening = true
		if her.rng.randf() < 0.4:
			her.say("Shh..." if her.knows else "What's that scratching?", 2.5)

	func tick(her: Friend, dt: float) -> bool:
		_left -= dt
		her._walk(dt, 0.0)
		her.body.look_at_point = her.body.ground + (her._forward().rotated(Vector3.UP, 0.7 * sin(_left * 0.6)) * 20.0 + Vector3(0, 10, 0)) * Kitchen.K
		return _left <= 0.0


## In the middle of a walk she stops and looks behind her.
class TurnRound extends Trick:
	var _left := 0.0
	var _behind := Vector3.ZERO

	func _init() -> void:
		id = "turn round"

	func appeal(_her: Friend) -> float:
		return 0.0  # Friend._routine starts it on the way

	func begin(her: Friend) -> void:
		_left = her.rng.randf_range(2.5, 4.0)
		_behind = her.body.ground - her._forward() * 20.0 * Kitchen.K

	func tick(her: Friend, dt: float) -> bool:
		her._walk(dt, 0.0)
		her._face(_behind, dt)
		her.body.look_at_point = _behind
		if her._facing(_behind):
			_left -= dt
		return _left <= 0.0
