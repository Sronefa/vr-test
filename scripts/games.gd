class_name Games
extends Owning
## Her deadly little games. They share one set of rules: every round is faster than the
## last, a mistake hurts, she changes a rule when she feels like it, and she cheats once
## you are about to win. Winning gets you fed and left alone for longer, but win too
## often and she wants to play all the time.

const GAMES := ["music", "redlight", "simon", "stare"]
const INVITE := {
	"music": ["Musical feet! My feet, your music.", "Dance for me. When it stops, find your square."],
	"redlight": ["Red light, green light. Come to me, if you can.", "Come and touch my toe. But only when I'm not looking."],
	"simon": ["Simon says! I'm Simon. Obviously.", "Do as Simon says. Only as Simon says."],
	"stare": ["Staring contest. Look into my eyes. Don't you dare look away.", "First one to look away loses. I never lose."],
}
const LOST := ["You lose~ My favourite part.", "Too slow, too small, too bad.", "And the loser gets..."]
const WON := ["...Fine. You win. This time.", "Beginner's luck.", "Hmph. We play again soon."]
const FORFEITS := ["ice", "shaker", "flypaper", "squeeze", "crush"]  # what losing gets you, at once
const ROUNDS := 4
const MISSES := 2  # so many mistakes lose the game

const COLORS := {"red": Color("ff5a5f"), "blue": Color("4d8dff"), "yellow": Color("ffd23f"), "green": Color("4fcf7a")}
const SQUARE := 5.0
const APART := 6.6  # wider than her foot
const FLAT := 0.1  # seconds into her stamp when you go down under it
const START_LINE := 13.0  # from you to her toe
const ORDERS := {"up": "hands up", "head": "touch your head", "eyes": "cover your eyes", "down": "lie down",
	"wave": "wave at me", "still": "don't move", "away": "turn around"}

var round_ := 0
var missed := 0
var owed := ""  # set this and losing costs you that
var streak := 0  # games won in a row
var called := ""  # the square, the light or the order of this round
var forbidden := false  # a changed rule: anywhere but there
var truly := true  # Simon really said it
var cheated := false
var _phase := ""
var _clock := 0.0
var _limit := 0.0
var _idle := 0.0
var _squares := {}
var _foot_at := Vector3.ZERO
var _foot_now := Vector3.ZERO  # on its way there
var _foot_high := 0.0
var _finish_line := Vector3.ZERO
var _pushed_from := Vector3.ZERO
var _start_at := Vector3.ZERO
var _away_for := 0.0
var _drift := 0.0


func acts() -> Array:
	return GAMES


func lines(what: String) -> Array:
	return INVITE[what]


func possible(_what: String) -> bool:
	return true


## Winning too often has a price.
func insists() -> bool:
	return streak >= 2 and randf() < 0.5


func start(what: String) -> void:
	round_ = 0
	missed = 0
	cheated = false
	forbidden = false
	_away_for = 0.0
	_drift = 0.0
	_enter("wait", 4.0)
	match what:
		"music": _lay_squares()
		"redlight": _take_places()


func clear() -> void:
	super()
	for s: Node3D in _squares.values():
		s.queue_free()
	_squares.clear()
	_foot_solid(true)
	_f.body.stare = 0.0


func mock(_dt: float) -> void:
	pass  # she is busy playing


func run(what: String, dt: float) -> void:
	_clock += dt
	match what:
		"music": _run_music(dt)
		"redlight": _run_light(dt)
		"simon": _run_simon(dt)
		"stare": _run_stare(dt)


func _enter(phase: String, limit: float) -> void:
	_phase = phase
	_clock = 0.0
	_limit = limit


func _done() -> bool:
	return _clock >= _limit


## Seconds to react: less every round.
func _hurry(first: float, last: float) -> float:
	return lerpf(first, last, clampf(round_ / float(ROUNDS), 0.0, 1.0))


func _hurt(points: float, source: String) -> void:
	missed += 1
	for limb: int in [BodyHealth.Part.L_ARM + randi() % 2, BodyHealth.Part.L_LEG + randi() % 2]:
		_p.health.damage(limb, points, source)
	_p.health.damage(BodyHealth.Part.THORAX, points * 0.4, source)
	for h in _p.hands:
		h.buzz(1.0, 0.5)


## Over. The loser goes straight on to a punishment, the winner gets fed.
func _end(won: bool) -> void:
	_game.sfx.set_loop(_game.sfx.hum, false)
	if _p.health.dead:
		return
	if won:
		streak += 1
		_f.past.note("won")
		_f.say(WON[randi() % WON.size()], 4.0)
		_c.peace = 1.8
		_c._finish(-0.5, -0.1)
		if _c.place != "sock":
			for kind: String in ["crumb", "water"]:
				_game._add_item(kind, Kitchen.DOLLHOUSE + Vector3(-0.4 if kind == "crumb" else 0.4, 0.8, 1.2))
		_game.hint("You won. Food, and some peace.", 4.0)
	else:
		streak = 0
		_f.past.note("lost")
		_f.say(LOST[randi() % LOST.size()], 4.0)
		var price: String = FORFEITS.pick_random() if owed == "" else owed
		if _c.visit != null and not Captivity.hurry:
			_c.forfeit = price
			_c._finish(-0.45, 0.1)
			return
		_c._finish(-0.45, 0.1)
		_c.next = price
		_c.alone_for = 8.0


## You are there already if she carried you.
func _on_the_floor(at: Vector3, yaw := PI / 2.0) -> void:
	_c._let_go()
	if Captivity.hurry:
		_c._clear_walls()
		_p.put(at, yaw)


# --- Musical feet ---------------------------------------------------------

func _lay_squares() -> void:
	var middle := Captivity.LAY * Kitchen.K
	_on_the_floor(middle + Vector3(0, 0.05, APART * 0.5))
	var i := 0
	for name_: String in COLORS:
		var tile := Toon.box(Vector3(SQUARE, 0.03, SQUARE), Toon.mat(COLORS[name_], 0.02))
		tile.position = middle + Vector3(0, 0.02, APART * (i - 1))
		_c.add_child(tile)
		_squares[name_] = tile
		i += 1
	if Captivity.hurry:
		_c._stand_over()
	_foot_at = middle + Vector3(-6.0 * Kitchen.K, 0, 0)


## The square you stand on, or "".
func _on_square() -> String:
	for name_: String in _squares:
		var off: Vector3 = _p.global_position - _squares[name_].position
		if absf(off.x) < SQUARE / 2.0 and absf(off.z) < SQUARE / 2.0:
			return name_
	return ""


func safe() -> bool:
	var here := _on_square()
	return here != "" and (here != called if forbidden else here == called)


func _run_music(dt: float) -> void:
	_f.body.look_at_point = _p.head()
	var high := 5.0
	match _phase:
		"wait":
			if _done():
				_game.sfx.hum.stream = _game.sfx.sounds.hum_a  # the one without a pause
				_enter("music", randf_range(4.0, 8.0))
				_game.hint("Keep moving while she hums.\nWhen it stops, run to the square she names.", 5.0)
		"music":
			_game.sfx.set_loop(_game.sfx.hum, true, 0.0, 1.0 + 0.12 * round_)
			# Her foot taps along, somewhere above you.
			high = 4.0 + sin(_clock * 6.0) * 0.5
			_foot_at = _foot_at.lerp(_p.global_position, minf(1.0, dt * 1.2))
			_idle = _idle + dt if _p.motion() < 0.12 else 0.0
			if _idle > 2.5:
				_idle = 0.0
				_f.cut_in("Dance!", 1.5)
				_p.mind.hurt(3.0)
			if _at_clock(0.6, dt):
				_foot_solid(true)  # it is well above you again
			if _done():
				_game.sfx.set_loop(_game.sfx.hum, false)
				_call_square()
		"run":
			high = 5.0
			if not cheated and round_ == ROUNDS - 1 and missed == 0 and _clock > 1.0:
				# You were about to win.
				cheated = true
				var other := COLORS.keys().filter(func(c: String) -> bool: return c != called)
				called = other[randi() % other.size()]
				forbidden = false
				_f.cut_in("I mean %s!" % called, 3.0)
				_limit += 1.0
			if _done():
				_foot_at = _p.global_position if not safe() else _squares[_wrong_square()].position
				_foot_solid(false)
				_enter("stomp", 0.9)
		"stomp":
			# Flat on the floor, or on what is left of you.
			high = lerpf(5.0, 0.25 if _p.prone or _p.is_pinned else 0.0, smoothstep(0.0, 0.35, _clock))
			if _clock < 0.25 and not safe():
				_foot_at = _p.global_position
			if _at_clock(FLAT, dt) and not safe() and not _p.prone and _under_it():
				_p.knock_down()  # before it is there, or it would come down through your eyes
			if _at_clock(0.35, dt):
				_game.sfx.play("thud", _foot_at, 8.0, 0.8)
				_game._on_step(_foot_at, 1.0)
				if not safe():
					# Thrown clear at the last moment, you lose the round but keep your ribs.
					if _under_it():
						if not _p.prone:
							_p.knock_down()
						_hurt(17.0, "musical feet")
						_f.cut_in("Squish~", 2.0)
					else:
						missed += 1
						_f.cut_in("Slippery little thing.", 2.0)
				else:
					_f.say(["Oh, clever.", "Lucky.", "Faster, then."][randi() % 3], 2.0)
			if _done():
				round_ += 1
				if missed >= MISSES or round_ >= ROUNDS:
					_end(missed < MISSES)
					return
				_enter("music", randf_range(3.0, 6.5))
	_foot_now = _foot_at if Captivity.hurry or not _c._on_you else _foot_now.move_toward(_foot_at, 34.0 * Kitchen.K * dt)
	# Down it comes as fast as she likes, but it doesn't jump back up.
	_foot_high = high if Captivity.hurry or not _c._on_you else minf(high, _foot_high + 12.0 * dt)
	_c.step_to(Footprint.landing(_foot_now * Vector3(1, 0, 1), _f.body.foot_yaw[1]) + Vector3(0, _foot_high, 0))


## Whether her foot is going to land on some of you.
func _under_it() -> bool:
	var under := Footprint.landing(_foot_at * Vector3(1, 0, 1), _f.body.foot_yaw[1])
	return Footprint.coverage(_p.body_points(), under, _f.body.foot_yaw[1]).max() > 0.0


## While it stamps, her foot doesn't shove you: it would push you down through the floor.
func _foot_solid(on: bool) -> void:
	for foot in _f._foot_bodies:
		if on:
			_p.remove_collision_exception_with(foot)
		else:
			_p.add_collision_exception_with(foot)


func _at_clock(t: float, dt: float) -> bool:
	return _clock >= t and _clock - dt < t


func _call_square() -> void:
	# Never the one you are on, and never too far to reach.
	var here := _on_square()
	var names := COLORS.keys()
	var near := names.filter(func(c: String) -> bool:
		return c != here and absf(_squares[c].position.z - _p.global_position.z) < APART * 1.6)
	if near.is_empty():
		near = names
	called = near[randi() % near.size()]
	forbidden = round_ >= 1 and here != "" and randf() < 0.3
	if forbidden:
		called = here
	_f.cut_in("Anywhere but %s!" % called if forbidden else "%s!" % called.capitalize(), 3.0)
	for name_: String in _squares:
		(_squares[name_] as MeshInstance3D).scale = Vector3.ONE
	_enter("run", _hurry(5.2, 3.4))


func _wrong_square() -> String:
	var here := _on_square()
	for name_: String in _squares:
		if name_ != here and (forbidden or name_ != called):
			return name_
	return called


# --- Red light, green light -----------------------------------------------

func _take_places() -> void:
	var at := Captivity.LAY * Kitchen.K
	_on_the_floor(at + Vector3(-START_LINE, 0.05, 0), -PI / 2.0)
	_start_at = _p.global_position
	if Captivity.hurry:
		_f.stage(at + Vector3(2.6 * Kitchen.K, 0, 0), _start_at, 0.0)
	_finish_line = at


func _look_away() -> void:
	_f.body.stare = 0.0
	_f.body.look_at_point = _finish_line + Vector3(0, 40.0, 30.0) * Kitchen.K


func _run_light(dt: float) -> void:
	var there := absf(_p.global_position.x - _finish_line.x) < 1.6 or _p.global_position.x > _finish_line.x
	match _phase:
		"wait":
			_look_away()
			if _done():
				_game.hint("Reach her toes. When the humming stops, freeze:\nhead, hands and feet.", 6.0)
				_game.sfx.hum.stream = _game.sfx.sounds.hum_a
				_enter("green", 3.0)
		"green":
			called = "green"
			_look_away()
			_game.sfx.set_loop(_game.sfx.hum, true, 0.0, 1.0 + 0.1 * round_)
			if there:
				_end(true)
				return
			if _done():
				round_ += 1
				_game.sfx.set_loop(_game.sfx.hum, false)
				_f.cut_in("Red light!", 1.5)
				_enter("red", 0.55 + randf_range(1.8, 3.5))
			elif not cheated and _clock > 0.8 and _finish_line.x - _p.global_position.x < START_LINE * 0.3:
				# So close. She stops in the middle of a note.
				cheated = true
				_limit = _clock
		"red":
			called = "red"
			_f.body.look_at_point = _p.head()
			_f.body.stare = 1.0
			# Half a second to stop. After that she sees everything.
			if _clock > 0.55 and (_p.hand_speed() > 0.45 or Vector2(_p.velocity.x, _p.velocity.z).length() > 0.25):
				_hurt(9.0, "red light")
				_f.cut_in(["I saw that!", "Moved again. Once more, and you'll be sorry.", ""][mini(missed, 3) - 1], 3.0)
				_game.sfx.play("slap", _p.head(), 2.0, 0.7)
				if missed >= MISSES + 1:
					_end(false)
					return
				_pushed_from = _p.global_position
				_p.active = false
				_enter("back", 1.4)
			elif _done():
				_f.cut_in("Green light~", 1.5)
				_enter("green", randf_range(1.4, 3.4) * _hurry(1.1, 0.8))
		"back":
			# One finger pushes you all the way back to the start.
			_p.global_position = _pushed_from.lerp(_start_at, smoothstep(0.0, 1.0, _clock / _limit))
			_f.body.reach_point = _p.global_position + Vector3(0.5 * Kitchen.K, 1.4 * Kitchen.K, 0)
			if _done():
				_f.body.reach_point = null
				_p.active = true
				_enter("wait", 2.5)
	if _c.time > 90.0:
		_f.say("I'm bored of waiting.", 3.0)
		_end(false)


# --- Simon says -----------------------------------------------------------

## Is this what your real body is doing?
func doing(order: String) -> bool:
	var head := _p.head()
	match order:
		"up": return _p.hands.all(func(h: Hand) -> bool: return h.global_position.y > head.y + 0.1)
		"head": return _p.hands.any(func(h: Hand) -> bool:
			return h.global_position.distance_to(head + Vector3(0, 0.08, 0)) < 0.28)
		"eyes": return _c.eyes_covered()
		"down": return _p.prone or _p.camera.position.y < 0.9
		"wave": return _p.hand_speed() > 0.9
		"still": return _p.hand_speed() < 0.2 and _p.motion() < 0.08
		"away": return _p.facing().dot(Vector3.BACK) < -0.4
	return false


func _pick_order() -> void:
	# On a flat screen your hands can't do much.
	var all: Array = ["down", "still", "away", "eyes"] if _p.flat else ORDERS.keys()
	var pool := all.filter(func(o: String) -> bool: return o != called and not doing(o))
	if pool.is_empty():
		pool = all
	called = pool[randi() % pool.size()]
	truly = round_ == 0 or randf() < 0.6
	var text: String = ORDERS[called]
	_f.cut_in("Simon says %s!" % text if truly else "%s!" % text.capitalize(), 3.0)
	_enter("do", _hurry(4.0, 2.2))


func _run_simon(dt: float) -> void:
	match _phase:
		"wait":
			if _done():
				_pick_order()
		"do":
			var did := doing(called)
			if not truly:
				# Time to stop what you were already doing, then any slip counts.
				_away_for = _away_for + dt if did and _clock > 0.8 else 0.0
				if _away_for > 0.35:
					_wrong("Simon didn't say that~")
				elif _done():
					_right()
			elif did and _clock > 0.4:
				_right()
			elif _done():
				_wrong("Simon said. You didn't.")


func _right() -> void:
	round_ += 1
	_away_for = 0.0
	if round_ < ROUNDS + 2:
		_enter("wait", _hurry(1.6, 0.7))
	elif missed == 0 and not cheated and randf() < 0.6:
		cheated = true
		_wrong("Simon says you didn't say please.")
	else:
		_end(true)


func _wrong(why: String) -> void:
	_away_for = 0.0
	_hurt(8.0, "Simon's finger")
	_game.sfx.play("slap", _p.head(), 2.0, 0.7)
	_f.cut_in(why, 2.5)
	round_ += 1
	if missed >= MISSES or round_ >= ROUNDS + 3:
		_end(missed < MISSES)
	else:
		_enter("wait", 2.6)


# --- Staring contest ------------------------------------------------------

func _run_stare(dt: float) -> void:
	_held(dt, 2.8)
	if _phase == "wait":
		if _done():
			_f.body.stare = 1.0
			_game.hint("Look into her eyes. Don't look away.", 4.0)
			_enter("stare", randf_range(17.0, 25.0))
		return
	# She doesn't blow you over, only off to the side, so you have to follow.
	for t: float in [6.0, 11.0, 15.0]:
		if _at_clock(t, dt):
			_drift = 1.0 if randf() < 0.5 else -1.0
			_f.cut_in("Fffffuuu~", 1.5)
			_game.sfx.play("sneeze", _p.head(), -8.0, 0.35)
			for h in _p.hands:
				h.buzz(0.6, 0.6)
			cheated = true
	_drift = move_toward(_drift, 0.0, dt * 0.5)
	_p.global_position += _f.body.gaze().cross(Vector3.UP).normalized() * _drift * dt * 3.5
	_p.fx.set_layer("goo", 0.35 * absf(_drift), Color(0.75, 0.8, 0.85))
	_p.mind.hurt(0.35 * dt)
	var toward := (_f.body.eye() - _p.head()).normalized()
	var looking := -_p.camera.global_basis.z.dot(toward) > 0.9 and not _c.eyes_covered()
	_away_for = 0.0 if looking else _away_for + dt
	if _away_for > (0.6 if _clock > 2.5 else 2.5):
		_hurt(6.0, "her fingers")
		_f.cut_in("You looked away~", 3.0)
		_end(false)
	elif _done():
		_f.say("...Ow. My eyes. That doesn't count!", 3.0)
		_end(true)
