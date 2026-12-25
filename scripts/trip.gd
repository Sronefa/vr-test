class_name Trip
extends RefCounted
## From where she caught you to the dollhouse, in her hand and awake for all of it. She
## picks you up, walks through the house, and stops whenever she feels like doing
## something with you. The things she does in her hand are run by Captivity.
##
## Being carried moves you without your say, so your view never turns and never bobs with
## her steps, speeds change slowly, and the edges darken while you move.

enum Step { BACK, KNEEL, CLOSE, LIFT, WALK, ACT, PUT, HOME }

const IN_HAND := ["squeeze", "squeeze", "taste", "smear", "snot", "bell", "collar"]
const APART := 7.5  # layout units between her and what she kneels down for
const LOW := 6.0  # she kneels for anything below this
const PACE := 5.0  # slower than her usual walk
const TURN := 1.0  # radians a second
const AHEAD := 5.0  # where she carries you, from the middle of her
const DETOUR := 45.0  # shorter ways than this she makes longer
const NEXT_LINE := Vector2(5.0, 8.0)
const PICKED_UP := ["Up you go~", "Got you. All of you. In one hand.", "Shh. Stop shaking. It tickles."]
const FOUND := ["Look who fell asleep on my floor~", "Good morning. Guess whose hand this is."]
const ON_THE_WAY := [
	"Look down. That's how high up I live.", "You weigh nothing. I keep checking if you're still there.",
	"You ran so far! That was, what, three steps?", "I have the perfect place for you.",
	"Nobody is looking for you. I checked.", "I can feel your heart. So fast. So tiny.",
	"What should I do with you first?", "Don't wriggle. It's a long way down.",
]
const AGAIN := ["Wait. I'm not done with you.", "Hmm. One more thing.", "You know what? I can't wait until we get there."]
const UNDER := ["Let me put you down for a second. Right... there.", "Down you go. I want to see something."]
const WELCOME := [[1.5, "This is your room now, little one."], [5.0, "I painted you a door! Isn't it cute?"], [8.5, "Be good, or it's the jar~"]]
const UP := 4.5  # seconds from the floor to her face
const DRAG := 6.0  # layout units a second, out from under something
const HOVER := 5.0  # seconds her sole hangs over you
const RUB := 7.0

var step := Step.BACK
var time := 0.0
var stops := 0  # how many things she still wants to do before you get there
var act := ""  # what she does right now, or the last thing she did
var _c: Captivity
var _p: Player
var _f: Friend
var _game: Node3D
var _done: Array[String] = []
var _spot := Vector3.ZERO  # where she stands to pick you up, or to put you in
var _from := Vector3.ZERO
var _open := Vector3.ZERO  # where nothing is above you any more
var _crouch_from := 0.0
var _hand := Vector3.ZERO
var _way := 0.0  # how far there was to walk
var _next_stop := 0.0
var _line_in := 6.0
var _glance := 0.0
var _speed := 0.0
var _eyes := 0.0  # how high her eyes are when she stands, without the bobbing
var _stroke := 0
var _woke := false


func _init(c: Captivity, game: Node3D) -> void:
	_c = c
	_game = game
	_p = game.player
	_f = game.friend


## `woke`: you passed out, and come to in her hand.
func begin(woke: bool) -> void:
	_woke = woke
	stops = 2 + randi() % 2
	_p.free_from_pin()
	_c._hold()
	_p.fx.clear()
	_game.sfx.muffle(0.0)
	_game.sfx.set_loop(_game.sfx.heart, true, -4.0, 1.2)
	_game.kitchen.bars.visible = false
	var at := _p.global_position
	if woke:
		_spot = _beside(at)
		_f.stage(_spot, at * Vector3(1, 0, 1), 0.0)
		_f.body.settle()
		_eyes = _f.body.eye().y
		_p.global_position = _carried()
		_p.fx.blackout = 1.0
		_say(FOUND)
		_set_off()
		return
	_f.enabled = false
	_f.pin = null
	_f._path.clear()
	_f._set_state(Friend.State.IDLE)
	_hand = _f.body.hand_rest()
	# From under the furniture she drags you out first, so she needs room in front of it.
	at = _game.kitchen.way_out(at)
	var gap := _f._flat(at).length() / Kitchen.K
	if at.y >= LOW * Kitchen.K or gap > 5.5 and gap < 13.0:
		_spot = _f.body.ground
	else:
		_spot = _beside(at)
	_go(Step.BACK)


func run(dt: float) -> void:
	var before := time
	time += dt
	_f._grace = 1.0  # she knows where you are
	_f.body.smug = 1.0
	for door: SwingDoor in [_game.kitchen.door, _game.kitchen.bedroom.door, _game.kitchen.hall.door, _game.kitchen.living.door]:
		door.watch(_f)
		door.swing(dt, _p, _game.sfx)
	if _woke:
		_p.fx.blackout = maxf(0.0, _p.fx.blackout - dt / 2.0)
	match step:
		Step.BACK: _step_back(dt)
		Step.KNEEL: _kneel(dt)
		Step.CLOSE: _close(before)
		Step.LIFT: _lift(dt)
		Step.WALK: _walk(dt)
		Step.ACT: _act(dt, before)
		Step.PUT: _put_in(dt)
		Step.HOME: _welcome(before)


## Leaves nothing of hers in an odd pose.
func clear() -> void:
	_f.body.palm_way = Vector3.ZERO
	_f.body.reach_point = null
	_f.body.toe_grip[1] = 0.0
	_f._path.clear()
	_p.fx.set_layer("carried", 0.0)
	_p.fx.set_layer("tease", 0.0)
	_p.fx.set_layer("grip", 0.0)
	_p.fx.set_layer("shadow", 0.0)
	_p.fx.blackout = 0.0
	_game.sfx.muffle(0.0)
	_game.sfx.set_loop(_game.sfx.heart, false)
	_set_bars(1.0)


## True while you are at her feet instead of in her hand.
func at_her_feet() -> bool:
	return act == "underfoot" and step in [Step.ACT, Step.BACK, Step.KNEEL, Step.CLOSE]


## Straight to the end, for tests and for whoever has to skip it.
func arrive() -> void:
	_f._path.clear()
	_inside()


func _go(to: Step) -> void:
	step = to
	time = 0.0
	_open = _game.kitchen.way_out(_p.global_position)
	_from = _p.global_position
	_crouch_from = _f.body.crouch


func _say(lines: Array, seconds := 4.0) -> void:
	_f.say(lines[randi() % lines.size()], seconds)


## The nearest place to stand from which she can reach down to `at`.
func _beside(at: Vector3) -> Vector3:
	var best := Vector3.INF
	for i in 24:
		var p := at * Vector3(1, 0, 1) + Vector3(0, 0, APART * Kitchen.K).rotated(Vector3.UP, i * TAU / 24.0)
		if _game.kitchen.can_stand(p) and Kitchen._between_walls(p) == Kitchen._between_walls(at) \
				and p.distance_to(_f.body.ground) < best.distance_to(_f.body.ground):
			best = p
	if best == Vector3.INF:
		var free: Vector2i = _game.kitchen._nearest_free(at)
		best = Vector3(free.x, 0, free.y) * Kitchen.CELL
	return best


# --- Picking you up -------------------------------------------------------

## Off you, and far enough away to kneel.
func _step_back(dt: float) -> void:
	_f._walk(dt, 0.0)
	_f._face(_p.global_position, dt)
	_f.body.look_at_point = _p.head()
	var left := _f.body.ground.distance_to(_spot)
	_speed = move_toward(_speed, minf(5.0 * Kitchen.K, left * 2.5 + 0.2 * Kitchen.K), dt * 8.0 * Kitchen.K)
	_f.body.ground = _f.body.ground.move_toward(_spot, _speed * dt)
	if (left < 0.05 and _f._facing(_p.global_position) and _f._swing_foot < 0) or time > 6.0:
		_speed = 0.0
		_f._crouch_goal = 1.0 if _p.global_position.y < LOW * Kitchen.K else 0.0
		_hand = _f.body.hand_rest()
		_go(Step.KNEEL)


## Down on her knees, and her hand comes for you.
func _kneel(dt: float) -> void:
	_f.body.look_at_point = _p.head()
	if absf(_f.body.crouch - _f._crouch_goal) > 0.25:
		_hand = _f.body.hand_rest()
		return
	var to := _p.global_position + Vector3(0, 0.6, 0) - _f.body.palm()
	_hand = _hand.move_toward(to, dt * (3.0 * Kitchen.K + _hand.distance_to(to) * 1.5))
	var shoulder := _f.body.right_shoulder()
	_hand = shoulder + (_hand - shoulder).limit_length(_f.body.arm_length())
	_hand.y = maxf(_hand.y, 0.9 * Kitchen.K)
	_f.body.reach_point = _hand
	if _hand.distance_to(to) < 0.4 * Kitchen.K and _f.body.crouch == _f._crouch_goal or time > 4.0:
		_go(Step.CLOSE)


## Her fingers close around you.
func _close(before: float) -> void:
	_f.body.reach_point = _hand
	_p.fx.set_layer("carried", 0.4 * smoothstep(0.0, 0.8, time))
	if before < 0.3 and time >= 0.3:
		_buzz(0.8, 0.5)
		_game.sfx.play("slap", _p.head(), -6.0, 0.6)
	if time > 1.0:
		_say(PICKED_UP)
		_go(Step.LIFT)


## Up along the front of her, first clear of her knees and then in to her face.
func _lift(dt: float) -> void:
	var drag := minf(3.0, _from.distance_to(_open) / (DRAG * Kitchen.K))
	if time < drag:
		_p.global_position = _from.lerp(_open, smoothstep(0.0, 1.0, time / drag))
		_f.body.look_at_point = _p.head()
		_hold_hand(0.0)
		return
	var since := time - drag
	var t := smoothstep(0.0, 1.0, since / UP)
	_f.body.crouch = _crouch_from * (1.0 - t)
	_f._crouch_goal = _f.body.crouch
	if t < 1.0:
		_eyes = _f.body.eye().y
	var to := _carried()
	var out := _p_ahead(_open)
	var at := _f.body.ground + _forward() * lerpf(out, AHEAD * Kitchen.K, smoothstep(0.45, 1.0, t))
	var aside := (_open - _f.body.ground).dot(_right()) * (1.0 - t)
	at += _right() * aside
	at.y = lerpf(_open.y, to.y, t)
	_p.global_position = at
	_f.body.look_at_point = _p.head()
	_hold_hand(smoothstep(0.0, 0.35, t))
	if since > UP and _p.global_position.distance_to(to) < 0.5 * Kitchen.K or since > UP + 1.0:
		_set_off()


# --- On the way -----------------------------------------------------------

func _set_off() -> void:
	if _way == 0.0:
		_plan()
	elif _f._path.is_empty():
		_f._path = _route(_f.body.ground, _game.window_pose().at)
	_go(Step.WALK)


## The first stop comes soon, the last one just before you are there.
func _plan() -> void:
	var k := Kitchen.K
	var here := _f.body.ground
	var goal: Vector3 = _game.window_pose().at
	_f._path = _route(here, goal)
	if _length() < DETOUR * k:
		# So close? Then she shows you around first.
		var spots := Kitchen.SPOTS.slice(0, 6).filter(func(s: Dictionary) -> bool:
			return (s.pos * k).distance_to(here) > 20.0 * k and (s.pos * k).distance_to(here) < 60.0 * k)
		if not spots.is_empty():
			var by: Vector3 = spots[randi() % spots.size()].pos * k
			_f._path = _route(here, by) + _route(by, goal)
	_way = maxf(_length(), 1.0)
	_next_stop = 0.9 * _way


func _route(a: Vector3, b: Vector3) -> PackedVector3Array:
	var out: PackedVector3Array = _game.kitchen.path(a, b)
	out.append(b * Vector3(1, 0, 1))
	return out


func _length() -> float:
	var sum := 0.0
	var at := _f.body.ground
	for p in _f._path:
		sum += at.distance_to(p)
		at = p
	return sum


func _walk(dt: float) -> void:
	var due := stops > 0 and (_length() <= _next_stop or _f._path.is_empty())
	# She slows down before a stop instead of halting at once.
	var pace := 0.0 if due else PACE * Kitchen.K * smoothstep(0.0, 1.5, time)
	var was := _f.body.ground
	var facing := _f.body.yaw
	_f._walk(dt, pace)
	# You swing round with her, so she turns slowly.
	_f.body.yaw = rotate_toward(facing, _f.body.yaw, TURN * dt)
	var moved := _f.body.ground - was
	_p.global_position += moved
	_p.global_position = _p.global_position.lerp(_carried(), minf(1.0, dt * 2.5 * smoothstep(0.0, 2.0, time)))
	_hold_hand()
	_p.fx.set_layer("carried", 0.4)
	_glance -= dt
	if _glance < -4.0:
		_glance = randf_range(3.0, 5.0)
	_f.body.look_at_point = _p.head() if _glance < 0.0 or due else _f.body.ground + _forward() * 30.0 * Kitchen.K + Vector3(0, _eyes, 0)
	_talk(dt)
	if _f._speed > 0.5 or _f._swing_foot >= 0:
		return
	if due:
		_start(_choose())
	elif _f._path.is_empty():
		# There already: she turns to the counter.
		var goal := Kitchen.DOLLHOUSE * Vector3(0, 0, 1) + _f.body.ground * Vector3(1, 0, 0)
		_f._face(goal, dt * TURN / 2.6)
		if _f._facing(goal) and absf(wrapf(_f.body.yaw, -PI, PI)) < 0.02:
			_game.sfx.play("pop", _p.head(), -6.0, 0.7)
			_f.say("Here we are. Home sweet home~", 4.0)
			_go(Step.PUT)


func _talk(dt: float) -> void:
	_line_in -= dt
	if _line_in > 0.0 or _f.talking():
		return
	_line_in = randf_range(NEXT_LINE.x, NEXT_LINE.y)
	_say(ON_THE_WAY)
	_p.mind.hurt(Marks.MOCKERY * 0.5)


func _choose() -> String:
	var can := IN_HAND.filter(func(a: String) -> bool:
		return a not in _done and (a not in ["bell", "collar"] or _c.owning.possible(a)))
	if "underfoot" not in _done and _room_below():
		can.append_array(["underfoot", "underfoot"])
	return can[randi() % can.size()] if not can.is_empty() else IN_HAND[0]


## Clear floor in front of her, to put you down on.
func _below() -> Vector3:
	return _f.body.ground + _forward() * APART * Kitchen.K + Vector3(0, 0.05, 0)


func _room_below() -> bool:
	return _game.kitchen.can_stand(_below()) and not _game.kitchen.is_covered(_below())


func _start(what: String) -> void:
	act = what
	_done.append(what)
	stops -= 1
	_next_stop = _length() * 0.5 if stops > 1 else 0.0
	_p.fx.set_layer("carried", 0.0)
	_face_her()
	_go(Step.ACT)
	if what == "underfoot":
		_say(UNDER)
		_stroke = 0
		_hand = _f.body.reach_point
	else:
		_c.start(what)
		if _done.size() > 1:
			_say(AGAIN, 2.4)


## Captivity is done with what it did in her hand.
func act_over() -> void:
	_hold_hand()
	_set_off()


func _act(dt: float, before: float) -> void:
	if act == "underfoot":
		_underfoot(dt, before)
		return
	_f._walk(dt, 0.0)
	if _c.time < 3.0:
		_p.global_position = _p.global_position.lerp(_carried(), minf(1.0, dt * 2.5))
		_f.body.look_at_point = _p.head()
		_hold_hand()
	_c.perform(act, dt)


## She turns you round in her fingers. One quick turn is easier on the stomach than a slow one.
func _face_her() -> void:
	var to := (_f.body.ground - _p.head()) * Vector3(1, 0, 1)
	var off := _p.facing().signed_angle_to(to.normalized(), Vector3.UP)
	if absf(off) < 1.0:
		return
	var head := _p.head()
	_p.origin.rotate_y(off)
	_p.global_position += (head - _p.head()) * Vector3(1, 0, 1)
	_p.prone_dir = _p.prone_dir.rotated(Vector3.UP, off)
	_buzz(0.6, 0.2)


# --- Under her foot -------------------------------------------------------

## She sets you down, and stands over you. Her sole is all there is to see. Looking at it is
## what she wants. Then it comes down, not hard enough to finish you.
func _underfoot(dt: float, before: float) -> void:
	const DOWN := 5.5
	var over := time - DOWN
	_f.body.look_at_point = _p.head()
	if over < 0.0:
		_f._walk(dt, 0.0)
		var t := smoothstep(0.8, DOWN - 0.5, time)
		_f.body.crouch = t
		_f._crouch_goal = t
		var to := _below()
		var out := lerpf(_p_ahead(_from), APART * Kitchen.K, smoothstep(0.0, 0.55, t))
		_p.global_position = _f.body.ground + _forward() * out + _right() * (_from - _f.body.ground).dot(_right()) * (1.0 - t)
		_p.global_position.y = lerpf(_from.y, to.y, t)
		_hold_hand(1.0 - smoothstep(0.6, 1.0, t))
		return
	if before < DOWN:
		_f.body.reach_point = null
		_f.body.palm_way = Vector3.ZERO
		_f.rise()
	if over < 2.0:
		return
	var foot := _f.body.feet[1]
	var above := Footprint.landing(_p.global_position * Vector3(1, 0, 1), _f.body.yaw, 1)
	var dirty := _f.dirt > 0.15
	over -= 2.0
	var high := 5.5 * Kitchen.K
	if before < DOWN + 2.0:
		_from = foot
		_f.say("Look up. Go on. Look at it." if not dirty else "Look up. See how dirty they are?", 4.0)
	if over < 1.5:
		var t := smoothstep(0.0, 1.0, over / 1.5)
		foot = _from.lerp(above, t)
		foot.y = high * sin(t * PI / 2.0)
	elif over < 1.5 + HOVER + RUB:
		var press := smoothstep(1.5 + HOVER - 2.0, 1.5 + HOVER, over)
		foot = above + Vector3(0, lerpf(high, 0.5, press), 0)
		_f.body.toe_grip[1] = 0.5 + 0.5 * sin(time * 2.0)
		_p.fx.set_layer("shadow", press * 0.35)
		_game.sfx.muffle(press * 0.6)
		_draw_eyes(dt, foot, press)
		if over > 1.5 + HOVER:
			foot += _rub(over - 1.5 - HOVER, dirty)
	else:
		var t := smoothstep(0.0, 1.0, (over - 1.5 - HOVER - RUB) / 1.4)
		if _p.fx.narrow_of("grip") > 0.0:
			_p.fx.set_layer("grip", 0.0)
			_p.fx.set_layer("shadow", 0.0)
			_p.fx.set_layer("tease", 0.0)
			_game.sfx.muffle(0.0)
			_f.say("Much cleaner. Me, I mean." if dirty else "Still in one piece? Good. I need you.", 3.5)
		_f.body.toe_grip[1] = 0.0
		foot = above.lerp(_f._foot_home(1), t)
		foot.y = 3.0 * Kitchen.K * sin(t * PI) + 0.5 * (1.0 - t)
		if t >= 1.0:
			foot.y = 0.0
			_f.body.feet[1] = foot
			_spot = _f.body.ground
			_go(Step.BACK)
			return
	_f.body.feet[1] = foot
	_f.body.foot_yaw[1] = lerp_angle(_f.body.foot_yaw[1], _f.body.yaw, minf(1.0, dt * 6.0))


## Looking up at her sole costs you your mind, as always. Look away.
func _draw_eyes(dt: float, foot: Vector3, press: float) -> void:
	var up := (foot - _p.head()).normalized()
	var looks := press < 0.9 and not _c.eyes_covered() and (-_p.camera.global_basis.z).angle_to(up) < 0.7
	if looks:
		_p.mind.hurt(6.0 * dt)
	_p.fx.set_layer("tease", move_toward(_p.fx.narrow_of("tease"), 0.5 if looks else 0.0, dt * 0.5), Color(0.3, 0.06, 0.28))


## To and fro over you, and what was on her sole ends up on you.
func _rub(t: float, dirty: bool) -> Vector3:
	_p.fx.set_layer("grip", 0.45 + 0.1 * sin(t * 3.0), Color(0.25, 0.0, 0.03))
	var stroke := t * 2.4
	if int(stroke / PI) != _stroke:
		_stroke = int(stroke / PI)
		_game.sfx.play("slap", _p.head(), -6.0, 0.5)
		if dirty:
			_p.marks.smear("dirt", minf(0.35 + 0.65 * _f.dirt, 0.2 * _stroke))
			_f.dirt *= 0.95
		_p.health.damage(BodyHealth.Part.L_ARM + randi() % 4, lerpf(1.5, 4.0, _c._struggle), "her bare foot, slowly")
		_buzz(0.8, 0.3)
	return _forward() * sin(stroke) * 0.7 * Kitchen.K + Vector3(0, 0.06 * (1.0 + cos(stroke * 2.0)), 0)


# --- There ----------------------------------------------------------------

## She bends down to the dollhouse and pushes you in through the window.
func _put_in(dt: float) -> void:
	const BEND := 5.0
	const IN := 2.5
	var pose: Dictionary = _game.window_pose()
	var t := smoothstep(0.0, 1.0, time / BEND)
	_f._walk(dt, 0.0)
	_f.body.ground = _f.body.ground.lerp(pose.at, minf(1.0, dt * 2.0))
	_f.body.yaw = lerp_angle(_f.body.yaw, 0.0, minf(1.0, dt * 4.0))
	_f.body.crouch = pose.crouch * t
	_f._crouch_goal = _f.body.crouch
	_f.body.look_at_point = _p.head()
	_p.fx.set_layer("carried", 0.4)
	var outside := Kitchen.DOLLHOUSE + Vector3(0, 0.95, 4.2)
	var inside := Kitchen.DOLLHOUSE + Vector3(0, 0.95, 0.4)
	var in_t := smoothstep(0.0, 1.0, (time - BEND) / IN)
	_p.global_position = _from.lerp(outside, t) if time < BEND else outside.lerp(inside, in_t)
	_hold_hand()
	# Her hand is bigger than the window, so the last bit is one finger.
	_hand.z = maxf(_hand.z, Kitchen.DOLLHOUSE.z + 2.4 + _f.body.palm().length())
	_f.body.reach_point = _hand
	if time > BEND + IN:
		_inside()


func _inside() -> void:
	clear()
	_c.settle_in(Vector3(0, 0.95, 0.4))
	_set_bars(0.0)
	_go(Step.HOME)


## The bars come down behind you: 0 is open, 1 is shut.
func _set_bars(shut: float) -> void:
	_game.kitchen.bars.visible = shut > 0.0
	_game.kitchen.bars.position.y = 1.7 * (1.0 - shut)
	if _c._weak != null:
		_c._weak.visible = shut >= 1.0


func _welcome(before: float) -> void:
	const SHUT := 1.0
	if before < SHUT:
		_set_bars(clampf((time - 0.6) / (SHUT - 0.6), 0.0, 1.0))
		if time >= SHUT:
			_game.sfx.play("crack", Kitchen.DOLLHOUSE + Vector3(0, 1.0, 2.2), 0.0, 0.7)
	for line: Array in WELCOME:
		if before < line[0] and time >= line[0]:
			_f.say(line[1], 3.2)
			if line[0] > 7.0:
				_game.sfx.play("thud", _p.head(), 2.0, 2.2)
	if time > 11.5:
		_c.trip_over()


# --- Holding you ----------------------------------------------------------

func _forward() -> Vector3:
	return _f._forward()


func _right() -> Vector3:
	return _forward().cross(Vector3.UP)


func _p_ahead(at: Vector3) -> float:
	return (at - _f.body.ground).dot(_forward())


## In front of her chin. Follows her smoothly, not step by step.
func _carried() -> Vector3:
	var chest := _f.body.ground * Vector3(1, 0, 1) + Vector3(0, _eyes - 2.4 * Kitchen.K, 0)
	# In a corner she holds you closer, or your head would be in the wall.
	var ray := PhysicsRayQueryParameters3D.create(chest, chest + _forward() * (AHEAD + 1.2) * Kitchen.K, Layers.WORLD)
	var hit: Dictionary = _game.get_world_3d().direct_space_state.intersect_ray(ray)
	var ahead := AHEAD if hit.is_empty() else clampf(chest.distance_to(hit.position) / Kitchen.K - 1.2, 2.6, AHEAD)
	return chest + _forward() * ahead * Kitchen.K


## Her palm under you and her fingers around you. `share` below 1 is on the way there.
func _hold_hand(share := 1.0) -> void:
	var under := _p.global_position + (-_forward() * 1.5 - _right() * 0.75 + Vector3(0, -0.35, 0)) * Kitchen.K
	var above := _p.global_position + Vector3(0, 0.6, 0) - _f.body.palm()
	above.y = maxf(above.y, 0.9 * Kitchen.K)
	_hand = above.lerp(under, share)
	_hand.y = maxf(_hand.y, 0.9 * Kitchen.K)
	_f.body.palm_way = Vector3.UP if share > 0.5 else Vector3.ZERO
	_f.body.reach_point = _hand


func _buzz(strength: float, seconds: float) -> void:
	for h in _p.hands:
		h.buzz(strength, seconds)
