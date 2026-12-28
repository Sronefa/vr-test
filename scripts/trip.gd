class_name Trip
extends InHand
## From where she caught you to the dollhouse, in her hand and awake for all of it. She
## picks you up, walks through the house, and stops whenever she feels like doing
## something with you. The things she does in her hand are run by Captivity.
##
## The edges of your view darken while you move. How she holds you is in InHand.

enum Step { BACK, KNEEL, CLOSE, LIFT, WALK, ACT, PUT, HOME }

const IN_HAND := ["squeeze", "squeeze", "taste", "smear", "snot", "bell", "collar"]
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
const HOVER := 5.0  # seconds her sole hangs over you
const RUB := 7.0

var step := Step.BACK
var stops := 0  # how many things she still wants to do before you get there
var act := ""  # what she does right now, or the last thing she did
var _done: Array[String] = []
var _way := 0.0  # how far there was to walk
var _next_stop := 0.0
var _line_in := 6.0
var _glance := 0.0
var _stroke := 0
var _woke := false


## `woke`: you passed out, and come to in her hand.
func begin(woke: bool) -> void:
	_woke = woke
	stops = 2 + randi() % 2
	if _p.held:
		_carry_on()
		return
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
		take_hold()
		_off = 0.0
		_p.origin.rotate_y(_off_all)
		put_head(_carried())
		hold(1.0)
		_f.body.settle()
		_p.fx.blackout = 1.0
		say(FOUND)
		_set_off()
		return
	var has: Variant = _f.body.grasp  # her fingers are around you already
	_f.enabled = false
	_f.pin = null
	_f._path.clear()
	_f._set_state(Friend.State.IDLE)
	# From under the furniture she drags you out first, so she needs room in front of it.
	at = _game.kitchen.way_out(at)
	var gap := _f._flat(at).length() / Kitchen.K
	if at.y >= LOW * Kitchen.K or gap > 5.5 and gap < 13.0:
		_spot = _f.body.ground
	else:
		_spot = _beside(at)
	if has != null:
		_f.body.grasp = has
		_hand = has
	_go(Step.BACK)


## She has you between her fingers already, on her knees: up from here.
func _carry_on() -> void:
	var head := _p.head()
	_p.free_from_pin()
	_p.is_pinned = true
	_p.active = false
	_p.held = false
	_game.sfx.muffle(0.0)
	_game.sfx.set_loop(_game.sfx.heart, true, -4.0, 1.2)
	_game.kitchen.bars.visible = false
	take_hold()
	put_head(head)
	_chest = _chest_now()
	_f.enabled = false
	_f.pin = null
	_f._path.clear()
	_f._set_state(Friend.State.IDLE)
	_f._crouch_goal = _f.body.crouch
	_spot = _f.body.ground
	hold(0.0)
	say(PICKED_UP)
	_go(Step.LIFT)


## Never mind the way: she does this now, and then takes you home.
func stop_for(what: String) -> void:
	stops = 1
	_start(what)


func run(dt: float) -> void:
	var before := time
	time += dt
	_f._grace = 1.0  # she knows where you are
	_f.body.smug = 1.0
	doors(dt)
	if _woke:
		_p.fx.blackout = maxf(0.0, _p.fx.blackout - dt / 2.0)
	match step:
		Step.BACK:
			if step_beside(dt):
				_f._crouch_goal = 1.0 if _p.global_position.y < LOW * Kitchen.K else 0.0
				_go(Step.KNEEL)
		Step.KNEEL:
			if reach_for_you(dt):
				_go(Step.CLOSE)
		Step.CLOSE:
			_p.fx.set_layer("carried", 0.4 * smoothstep(0.0, 0.8, time))
			if close_fingers(dt):
				say(PICKED_UP)
				_go(Step.LIFT)
		Step.LIFT:
			if time > 2.0:
				_f.body.grasp_thumb = move_toward(_f.body.grasp_thumb, 1.0, dt * 0.5)
			if lift(dt):
				_set_off()
		Step.WALK: _walk(dt)
		Step.ACT: _act(dt, before)
		Step.PUT: _put_in(dt)
		Step.HOME: _welcome(before)


## Leaves nothing of hers in an odd pose.
func clear() -> void:
	let_go()
	_c.trample.clear()
	_f.body.reach_point = null
	_f._path.clear()
	_p.fx.set_layer("carried", 0.0)
	_p.fx.set_layer("tease", 0.0)
	_p.fx.set_layer("grip", 0.0)
	_p.fx.set_layer("shadow", 0.0)
	_p.fx.blackout = 0.0
	_game.sfx.muffle(0.0)
	_game.sfx.set_loop(_game.sfx.heart, false)
	set_bars(1.0)


## True while you are at her feet instead of in her hand.
func at_her_feet() -> bool:
	return act == "underfoot" and step in [Step.ACT, Step.BACK, Step.KNEEL, Step.CLOSE]


## Straight to the end, for tests and for whoever has to skip it.
func arrive() -> void:
	_f._path.clear()
	_c.go_to("dollhouse")
	_inside()


func _go(to: Step) -> void:
	step = to
	_open = _game.kitchen.way_out(_p.global_position)
	_fresh()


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
	var still := carry(dt, pace)
	_p.fx.set_layer("carried", 0.4)
	_glance -= dt
	if _glance < -4.0:
		_glance = randf_range(3.0, 5.0)
	_f.body.look_at_point = _p.head() if _glance < 0.0 or due else _f.body.ground + _forward() * 30.0 * Kitchen.K + Vector3(0, _eyes, 0)
	_talk(dt)
	if not still:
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
	if _line_in > 0.0 or not _f.quiet():
		return
	_line_in = randf_range(NEXT_LINE.x, NEXT_LINE.y)
	say(ON_THE_WAY)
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
	_go(Step.ACT)
	if what == "underfoot":
		say(UNDER)
		_stroke = 0
		_c.trample.choose_way()
	else:
		_c.start(what)
		if _done.size() > 1:
			say(AGAIN, 2.4)


## Captivity is done with what it did in her hand.
func act_over() -> void:
	_p.legs_up = 0.0
	_set_off()


func _act(dt: float, before: float) -> void:
	if act == "underfoot":
		_underfoot(dt, before)
		return
	_f._walk(dt, 0.0)
	if _c.time < 3.0:
		put_head(head_now().lerp(_carried(), minf(1.0, dt * 2.5)))
		_f.body.look_at_point = _p.head()
	_c.perform(act, dt)
	if step == Step.ACT:
		hold(dt, _c.pinching)


# --- Under her foot -------------------------------------------------------

## She sets you down, and stands over you. Her sole is all there is to see. Looking at it is
## what she wants. Then it comes down, not hard enough to finish you.
func _underfoot(dt: float, before: float) -> void:
	const DOWN := 5.5
	var over := time - DOWN
	_f.body.look_at_point = _p.head()
	if over < 0.0 and _p.held:
		if set_down(dt, _below(), DOWN - 0.1) or time + dt >= DOWN:
			let_go()
			_c._hold()
			_p.lie_back(Footprint.heel_way(_f.body.yaw))
		return
	if over < 2.0:
		return
	if _c.trample.way != "flat":
		if _c.trample.step_on(over - 2.0, dt):
			_spot = _f.body.ground
			_go(Step.BACK)
		return
	var foot := _f.body.feet[1]
	var above := _c.trample.on_chest(_f.body.yaw)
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
		foot = above + Vector3(0, lerpf(high, 0.0, press), 0)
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
		foot.y = 3.0 * Kitchen.K * sin(t * PI)
		if t >= 1.0:
			foot.y = 0.0
			_f.body.foot_lay[1] = null
			_f.body.feet[1] = foot
			_spot = _f.body.ground
			_go(Step.BACK)
			return
	_f.body.foot_yaw[1] = lerp_angle(_f.body.foot_yaw[1], _f.body.yaw, minf(1.0, dt * 6.0))
	_c.trample.press_on(foot, _f.body.foot_yaw[1], foot.y)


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
		_f.bloody(1, _p.under_middle(), 0.05)
		buzz(0.8, 0.3)
	# From your body down to your feet and back, never over your face.
	return _forward() * (0.5 * cos(stroke) - 0.5) * 1.2 * Kitchen.K + Vector3(0, 0.03 * (1.0 + cos(stroke * 2.0)), 0)


# --- There ----------------------------------------------------------------

## She bends down to the dollhouse and pushes you in through the window.
func _put_in(dt: float) -> void:
	_p.fx.set_layer("carried", 0.4)
	if window(dt, true, 5.0, 2.5):
		_inside()


func _inside() -> void:
	clear()
	_c.settle_in()
	set_bars(0.0)
	_go(Step.HOME)


func _welcome(before: float) -> void:
	const SHUT := 1.0
	if before < SHUT:
		set_bars(clampf((time - 0.6) / (SHUT - 0.6), 0.0, 1.0))
		if time >= SHUT:
			_game.sfx.play("crack", Kitchen.DOLLHOUSE + Vector3(0, 1.0, 2.2), 0.0, 0.7)
	for line: Array in WELCOME:
		if before < line[0] and time >= line[0]:
			_f.say(line[1], 3.2)
			if line[0] > 7.0:
				_game.sfx.play("thud", _p.head(), 2.0, 2.2)
	if time > 11.5:
		_c.trip_over()
