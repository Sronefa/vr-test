class_name Visit
extends InHand
## One of her visits that takes you out of where she keeps you. She lifts you out, does
## what she came for in her hand, on the floor or in some box, and puts you back. You are
## with her every second of it: nothing jumps.

const IN_HAND := ["squeeze", "taste", "smear", "snot", "bell", "collar", "dress", "nurse", "stare"]
const SITTING := ["scrub", "lick", "tease", "book"]
const WITH_FEET := ["rag"]  # she sits, and keeps you in her hand
const ON_THE_FLOOR := ["crush", "wipe", "hover", "nudge", "music", "redlight", "flypaper", "leash", "ceiling", "toes", "nail"]
const BOXES := ["ice", "shaker"]
const MOVES := {"jar": "jar", "shoe": "boot", "attic": "attic", "bedtime": "sock"}  # and where that is
## On the floor with your own legs under you. The others hold you down.
const LOOSE := ["scrub", "lick", "tease", "book", "hover", "nudge", "leash"]
const FACING := -PI / 2.0  # how she stands and sits on the kitchen floor: along the counter
const LEGS := 13.0  # layout units from her hips to the sole in front of you
const DRAWN_UP := 8.4  # and with her knees up
const LANDING := Vector3(1.0, 0, -0.75)  # where she puts you down in the attic, clear of the honey
const STROLL := 6.5
const NEAR_FOOT := 2.2  # layout units from where she put you down

var what := ""
var dest := ""  # where you end up
var steps: Array[Array] = []  # what is left to do: a step's name and what it needs
var _act_on := false
var _feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]  # where they were when this step began
var _lays: Array[Quaternion] = [Quaternion.IDENTITY, Quaternion.IDENTITY]


static func needed(act: String, place: String) -> bool:
	return act in IN_HAND + SITTING + WITH_FEET + ON_THE_FLOOR + BOXES or act in MOVES or place != "dollhouse"


func begin(act: String) -> void:
	what = act
	_p.fx.set_layer("carried", 0.0)
	_f.enabled = false
	_f.pin = null
	_out_of(_c.place)
	_set_out()


## The same, but you are in her hand already, and she stands where the rest of it begins.
func begin_held(act: String) -> void:
	what = act
	_plan()
	var pose: Dictionary = _game.window_pose()
	if steps[0][0] == "walk":
		seize(steps[0][1], steps[0][2])
		steps.pop_front()
	else:
		seize(pose.at, 0.0)
	_next()


## You lost. She doesn't take you home first: she picks you up and does this to you now.
func go_on(act: String) -> void:
	var seated := what in SITTING and act in WITH_FEET
	_end_act()
	what = act
	if seated:
		# She stays where she is, and only shows you the foot again.
		_c.choose_posture(what)
		if steps[1][0] == "pick by foot":
			steps.pop_back()
			steps.insert(0, ["say", _c.lines_for(act).pick_random()])
			steps.append_array([["show foot"], ["act"]])
			_next()
			return
	steps.append(["say", _c.lines_for(act).pick_random()])
	if what in BOXES:
		steps.append(["walk", _game.window_pose().at, 0.0])
	_set_out()


## From her hand to wherever it is going to happen.
func _set_out() -> void:
	_plan()
	_next()


func _plan() -> void:
	var k := Kitchen.K
	_c.choose_posture(what)
	var lay := Captivity.LAY * k
	if what in UnderSole.LIST:
		_c.under_sole.set_stage(what)
	if what in BOXES:
		steps.append_array([["swap"], ["top in"]])
	elif what in SITTING:
		steps.append_array([["walk", lay - Vector3(LEGS, 0, 0) * k, FACING], ["sit"], ["set by foot"], ["show foot"]])
	elif what in WITH_FEET:
		steps.append_array([["walk", lay - Vector3(LEGS, 0, 0) * k, FACING], ["sit"], ["show foot"]])
	elif what == "redlight":
		steps.append_array([["walk", lay + Vector3(2.6, 0, 0) * k, -FACING], ["down", lay + Vector3(-Games.START_LINE, 0.05, 0)]])
	elif what in ON_THE_FLOOR:
		var to := lay + Vector3(0, 0.05, Games.APART * 0.5 if what == "music" else 0.0)
		steps.append_array([["walk", lay - Vector3(APART, 0, 0) * k, FACING], ["down", to]])
		if what == "leash":
			steps.append(["close up"])
	elif what in MOVES:
		_put_away(MOVES[what])
		return
	elif what not in IN_HAND:
		# Something for the window, but you were somewhere else.
		_put_away("dollhouse")
	steps.append(["act"])


func run(dt: float) -> void:
	time += dt
	_f._grace = 1.0
	doors(dt)
	if steps.is_empty():
		return
	var now: Array = steps[0]
	if _run_step(now, dt):
		steps.pop_front()
		if steps.is_empty():
			_c.visit_over()
		else:
			_next()


## What she came for is done, and you are wherever it left you.
func act_over(where: String) -> void:
	_end_act()
	_put_away(where)
	_next()


## You are back in her hand, from wherever it left you.
func _end_act() -> void:
	_act_on = false
	_p.legs_up = 0.0
	steps.clear()
	if what in BOXES:
		steps.append_array([["top out"], ["swap back"]])
	elif what in SITTING and _p.global_position.distance_to(by_foot()) < NEAR_FOOT * Kitchen.K:
		steps.append_array([["hide foot"], ["pick by foot"], ["stand"]])
	elif what in SITTING:
		# You have walked too far for her to reach you from where she sits.
		steps.append_array([["hide foot"], ["stand"], ["beside"], ["reach"], ["close"], ["lift"]])
	elif what in WITH_FEET:
		steps.append_array([["back up"], ["hide foot"], ["stand"]])
	elif not _p.held:
		_p.active = false
		_p.is_pinned = true
		steps.append_array([["beside"], ["reach"], ["close"], ["lift"]])


func clear() -> void:
	let_go()
	_f.body.bow = 0.0
	_f.body.lounge = 0.0
	_f.body.foot_lay = [null, null]
	_f._path.clear()
	_p.fx.set_layer("carried", 0.0)
	set_bars(1.0)


# --- Planning -------------------------------------------------------------

func _out_of(place: String) -> void:
	match place:
		"dollhouse": steps.append_array([["window out"]])
		"jar": steps.append_array([["lid off"], ["top out"], ["no jar"]])
		"attic": steps.append_array([["roof out"], ["roof on"]])
		_: steps.append_array([["pull out", place], ["close"], ["lift"]])


func _put_away(where: String) -> void:
	dest = where
	var pose: Dictionary = _game.window_pose()
	match where:
		"dollhouse":
			steps.append_array([["walk", pose.at, 0.0], ["window in"], ["settle"]])
		"jar":
			steps.append_array([["walk", pose.at, 0.0], ["jar"], ["top in"], ["settle"]])
		"attic":
			steps.append_array([["walk", pose.at, 0.0], ["roof in"], ["roof on"], ["settle"]])
		_:
			var at := _mouth(where)
			steps.append_array([["walk to", at], ["down", at], ["push in", where], ["settle"]])


## Just outside the opening of the sock or the boot.
func _mouth(where: String) -> Vector3:
	var line: PackedVector3Array = _game.kitchen.smells.line(where)
	if line.size() < 2:
		return _p.global_position
	var way := ((line[1] - line[0]) * Vector3(1, 0, 1)).normalized()
	return line[0] * Vector3(1, 0, 1) - way * 1.3 + Vector3(0, 0.05, 0)


func _next() -> void:
	_open = _game.kitchen.way_out(_p.global_position)
	_fresh()
	for i in 2:
		_feet[i] = _f.body.feet[i]
		_lays[i] = (_f.body.foot_lay[i] as Basis).get_rotation_quaternion() if _f.body.foot_lay[i] != null \
			else Quaternion(Vector3.UP, _f.body.foot_yaw[i])
	if steps.is_empty():
		return
	var now: Array = steps[0]
	match now[0]:
		"walk":
			_f._path = _route(_f.body.ground, now[1])
		"walk to":
			_f._path = _route(_f.body.ground, _beside(now[1]))
		"beside":
			_spot = _f.body.ground if _f._flat(_p.global_position).length() > 5.5 * Kitchen.K and _f._flat(_p.global_position).length() < 8.8 * Kitchen.K \
				else _beside(_p.global_position)
		"window out", "top out", "roof out":
			_chest = _chest_now()
			take_hold()
		"act":
			_act_on = true
			if what in LOOSE and not _p.held:
				_c._let_go()
			_c.begin_act(what)


# --- Doing it -------------------------------------------------------------

func _run_step(now: Array, dt: float) -> bool:
	if now[0] != "act":
		_f.body.look_at_point = _p.head()
	if _p.held and now[0] != "act":
		_p.fx.set_layer("carried", move_toward(_p.fx.narrow_of("carried"), 0.35, dt))
	else:
		_p.fx.set_layer("carried", move_toward(_p.fx.narrow_of("carried"), 0.0, dt * 0.6))
	match now[0]:
		"act":
			_c.perform(what, dt)
			if _act_on and _p.held:
				hold(dt, _c.pinching)
			return false  # Captivity says when it is over
		"window out":
			set_bars(1.0 - clampf(time / 0.4, 0.0, 1.0))
			return window(dt, false, 3.0, 2.2)
		"window in":
			set_bars(0.0)
			return window(dt, true, 3.0, 2.2)
		"top out": return over_the_top(dt, false)
		"top in": return over_the_top(dt, true)
		"roof out", "roof in":
			if _c.quiet:
				_p.fx.blackout = 1.0 - smoothstep(0.6, 3.5, time)
			if _game.kitchen.dollhouse.roof.visible:
				_game.kitchen.dollhouse.roof.visible = false
				_game.sfx.play("creak", Kitchen.DOLLHOUSE + Vector3(0, 5.0, 0), 4.0, 0.8)
			return over_the_top(dt, now[0] == "roof in", 3.0, 2.2, Dollhouse.ATTIC, LANDING if now[0] == "roof in" else Vector3(0, 0, 0.2))
		"roof on":
			_game.kitchen.dollhouse.roof.visible = true
			_game.sfx.play("thud", Kitchen.DOLLHOUSE + Vector3(0, 5.0, 0), 0.0, 1.4)
			return true
		"lid off":
			if _c._jar != null and _c._jar.lid.visible:
				_c._jar.lid.visible = false
				_game.sfx.play("creak", Kitchen.DOLLHOUSE + Vector3(0, Jar.TALL, 0), 2.0, 1.5)
			return time > 0.7
		"no jar":
			_c.build("dollhouse")
			set_bars(1.0)
			return true
		"jar":
			_c.build("jar")
			return true
		"swap":
			_c.punishments.build_box(what)
			return true
		"swap back":
			_c.punishments.clear()
			_c.build("dollhouse")
			return true
		"walk":
			return carry(dt, STROLL * Kitchen.K) and turn_to(now[2], dt)
		"walk to":
			if not carry(dt, STROLL * Kitchen.K):
				return false
			var to: Vector3 = now[1] - _f.body.ground
			return turn_to(atan2(-to.x, -to.z), dt)
		"down":
			if not set_down(dt, now[1], 4.5):
				return false
			_p.velocity = Vector3.ZERO
			return true
		"close up":
			_f._path = PackedVector3Array([_p.global_position * Vector3(1, 0, 1) - _forward() * 1.2 * Kitchen.K - _right() * 1.9 * Kitchen.K])
			_f._walk(dt, 3.0 * Kitchen.K)
			return _f.body.feet[1].distance_to(_p.global_position) < 2.6 * Kitchen.K or time > 4.0
		"beside": return step_beside(dt)
		"reach": return reach_for_you(dt)
		"close": return close_fingers(dt)
		"say":
			_f.say(now[1], 4.0)
			return true
		"lift": return lift(dt)
		"pull out": return _pull_out(now[1], dt)
		"push in": return _push_in(now[1], dt)
		"sit": return _sit(dt)
		"back up": return _back_up(dt)
		"set by foot": return _set_by_foot(dt)
		"show foot": return _show_foot(dt, false)
		"hide foot": return _show_foot(dt, true)
		"pick by foot": return _pick_by_foot(dt)
		"stand": return _stand(dt)
		"settle":
			let_go()
			set_bars(1.0)
			_c.settle(dest)
			return true
	return true


## Out of the sock or the boot: her fingers wait at the opening, and you are pulled to them.
func _pull_out(where: String, dt: float) -> bool:
	const SLIDE := 2.4
	var at := _mouth(where)
	if where == "sock":
		_game.kitchen.smells.sock.knot = 0.0
	if _f.body.grasp == null and time < 0.5:
		_p.active = false
		_p.is_pinned = true
	_f._crouch_goal = 1.0
	if absf(_f.body.crouch - 1.0) > 0.25 and time < 4.0:
		_hand = _f.body.grip_point()
		return false
	_shuffle(move_toward(_in, _too_far(at), dt * 2.5 * Kitchen.K))
	if _f.body.grasp == null:
		_hand = _f.body.grip_point()
		_speed = 0.0
	_hand = _hand.move_toward(at + Vector3(0, 0.35, 0), dt * 6.0 * Kitchen.K)
	_f.body.grasp = _hand
	_speed += dt
	var t := smoothstep(0.0, 1.0, (_speed - 1.0) / SLIDE)
	_p.global_position = _from.lerp(at, t)
	if t < 1.0:
		return false
	_speed = 0.0
	return true


## Feet first, on your belly. One finger does the last bit.
func _push_in(where: String, dt: float) -> bool:
	const SLIDE := 3.0
	var line: PackedVector3Array = _game.kitchen.smells.line(where)
	var way := ((line[1] - line[0]) * Vector3(1, 0, 1)).normalized()
	var inside: Vector3 = _game.kitchen.smells.bed(where)
	if time - dt <= 0.0:
		_c._hold()
		_p.prone_dir = -way
	_f._crouch_goal = 1.0
	var t := smoothstep(0.0, 1.0, (time - 0.6) / SLIDE)
	_p.global_position = _from.lerp(inside, t)
	var at := _p.global_position - way * 0.9 + Vector3(0, 0.3, 0)
	var far := (at - line[0]).dot(way)
	_f.body.grasp = at - way * maxf(0.0, far - 1.0)
	_f.body.grasp_close = 0.7
	if time < SLIDE + 0.8:
		return false
	# Out from under there before she gets up.
	if _in > 0.0:
		_f.body.grasp = null
		_shuffle(move_toward(_in, 0.0, dt * 2.5 * Kitchen.K))
		return false
	_f.rise()
	return true


# --- Sitting with you -----------------------------------------------------

## Down on the floor with her knees up, and you still in front of her face.
func _sit(dt: float) -> bool:
	const DOWN := 2.6
	var t := smoothstep(0.0, 1.0, time / DOWN)
	_f._speed = 0.0
	_f.body.lounge = t
	for i in 2:
		var out := clampf((t - 0.3 * i) / 0.7, 0.0, 1.0)
		_f.body.feet[i] = _feet[i].lerp(_f._foot_home(i) + _forward() * DRAWN_UP * Kitchen.K, out) + Vector3(0, sin(out * PI) * 1.2 * Kitchen.K, 0)
	put_head(head_now().lerp(_before_face(), minf(1.0, dt * 3.0)))
	hold(dt)
	return time > DOWN + 0.4


## Follows her face while she sits down or gets up.
func _before_face() -> Vector3:
	var eye := _f.body.eye()
	return eye * Vector3(1, 0, 1) + _forward() * 3.4 * Kitchen.K + Vector3(0, maxf(2.0, eye.y - CHIN * Kitchen.K), 0)


## In front of where her sole is going to be.
static func by_foot() -> Vector3:
	return Captivity.LAY * Kitchen.K + Vector3(1.6 + 1.2 * Kitchen.K, 0.05, 0)


func _set_by_foot(dt: float) -> bool:
	const DOWN := 2.6
	var t := smoothstep(0.0, 1.0, time / DOWN)
	_f.body.bow = t
	var to := by_foot()
	var at := _from.lerp(to, t)
	at.y += sin(t * PI) * 0.8 * Kitchen.K  # over her knees
	_p.global_position = at
	hold(dt, 1.0 - smoothstep(DOWN - 0.3, DOWN, time))
	if time < DOWN:
		return false
	let_go()
	return true


## Her leg stretches out and the sole stops right in front of you. `back` draws it up again.
func _show_foot(dt: float, back: bool) -> bool:
	const SLIDE := 1.7
	var t := smoothstep(0.0, 1.0, time / SLIDE)
	if back:
		_p.active = false
		_p.is_pinned = true
	else:
		_f.body.bow = minf(_f.body.bow, 1.0 - smoothstep(0.0, 0.8, time / SLIDE))
	for i in 2:
		var goal := _c.shown_foot(i, what != "tease")
		if back:
			goal = Transform3D(Basis(Vector3.UP, _f.body.yaw), _f._foot_home(i) + _forward() * DRAWN_UP * Kitchen.K)
		var turned := Basis(_lays[i].slerp((goal.basis as Basis).get_rotation_quaternion(), smoothstep(0.3, 1.0, t) if back else smoothstep(0.0, 0.7, t)))
		_f.body.foot_lay[i] = turned
		var at := _feet[i].lerp(goal.origin, t)
		at.y = _f.body.lying_height(i, turned) + 0.02 + sin(t * PI) * 0.5 * Kitchen.K
		_f.body.feet[i] = at
	if _p.held:
		bring(_before_face(), dt)
		hold(dt)
	return time > SLIDE


## Away from her sole and up to her face again.
func _back_up(dt: float) -> bool:
	const UP_AGAIN := 2.4
	var t := smoothstep(0.0, 1.0, time / UP_AGAIN)
	_f.body.bow = 1.0 - t
	_f.body.grasp_thumb = maxf(_f.body.grasp_thumb, smoothstep(0.1, 0.8, t))
	put_head((_from + _above()).lerp(_before_face(), t) + Vector3(0, sin(t * PI) * 0.8 * Kitchen.K, 0))
	hold(dt)
	return time > UP_AGAIN


func _pick_by_foot(dt: float) -> bool:
	const DOWN := 1.8
	for i in 2:
		_f.body.foot_lay[i] = null
	_f.body.bow = smoothstep(0.0, 1.0, time / DOWN) if time < DOWN else 1.0
	if not _p.held:
		if time < 0.6:
			_hand = _f.body.grip_point()
			return false
		var to := _p.head() + _chest_now()
		_hand = _hand.move_toward(to, dt * (4.0 * Kitchen.K + _hand.distance_to(to) * 1.5))
		_f.body.grasp = _hand
		if _hand.distance_to(to) < 0.05 * Kitchen.K and time > DOWN and _f.body.out_of_reach(to).length() < 0.1 or time > 4.0:
			_from = _p.global_position
			_chest = _chest_now()
			take_hold()
			buzz(0.8, 0.5)
			_speed = time
		return false
	var t := smoothstep(0.0, 1.0, (time - _speed - 0.4) / 3.2)
	hold(dt, smoothstep(0.0, 0.35, time - _speed))
	_f.body.bow = 1.0 - t
	var up := _before_face() - _above()
	_p.global_position = _from.lerp(up, t) + Vector3(0, sin(t * PI) * 0.8 * Kitchen.K, 0)
	hold(dt)
	if t < 1.0:
		return false
	_speed = 0.0
	return true


func _stand(dt: float) -> bool:
	const RISE := 2.4
	var t := smoothstep(0.0, 1.0, time / RISE)
	_f.body.lounge = 1.0 - t
	for i in 2:
		_f.body.feet[i] = _f._foot_home(i) + _forward() * DRAWN_UP * Kitchen.K * (1.0 - t)
	_f.body.bow = 0.0
	if _p.held:
		put_head(head_now().lerp(_before_face(), minf(1.0, dt * 3.0)))
		hold(dt)
	_eyes = _f.body.eye().y
	return time > RISE + 0.2
