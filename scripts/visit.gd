class_name Visit
extends InHand
## One of her visits that takes you out of where she keeps you. She lifts you out, does
## what she came for in her hand, on the floor or in some box, and puts you back. You are
## with her every second of it: nothing jumps.

const IN_HAND := ["squeeze", "taste", "smear", "tooth", "hotcold", "snot", "bell", "collar", "dress", "nurse", "stare", "eat limb", "stuffed", "tongue", "needle", "bud", "glue", "mask", "five", "awake", "sewn back", "dinner", "good day", "last visit"]
const SITTING := ["scrub", "lick", "tease", "book", "spun"]
var _turned := 0.0  # how she had you turned when this step began, and how far she was bent
var _bow := 0.0
const WITH_FEET := ["rag", "savour", "dried on"]  # she sits, and keeps you in her hand
const ON_THE_FLOOR := ["crush", "wipe", "hover", "nudge", "music", "redlight", "flypaper", "leash", "ceiling", "toes", "nail", "cramp", "workout", "demo", "break", "tape", "ear", "blind", "stuck"]
const BOXES := ["ice", "shaker"]
const MOVES := {"jar": "jar", "shoe": "boot", "attic": "attic", "bedtime": "sock"}  # and where that is
## On the floor with your own legs under you. The others hold you down.
const LOOSE := ["scrub", "lick", "tease", "book", "spun", "hover", "nudge", "leash", "workout"]
const FACING := -PI / 2.0  # how she stands and sits on the kitchen floor: along the counter
const LEGS := 13.0  # layout units from her hips to the sole in front of you
const DRAWN_UP := 8.4  # and with her knees up
const LANDING := Vector3(1.0, 0, -0.75)  # where she puts you down in the attic, clear of the honey
const STROLL := 6.5
const NEAR_FOOT := 2.2  # layout units from where she put you down

var what := ""
var after := Callable()  # called at the end instead of going back to nothing, see `begin_fence`
var dest := ""  # where you end up
var steps: Array[Array] = []  # what is left to do: a step's name and what it needs
## Where she takes you out from above, in each room of the dollhouse: a spot on its floor with
## nothing around it, and how her hand is turned so that it fits between the walls there, and
## beside the attic. Every hand is another size, so this was measured for each of them.
const PICK := {
	"evelyn": {"kitchen": [Vector3(-4.29, 0, 0.1), Vector3(-0.17, 0.0, -0.02)], "bathroom": [Vector3(4.9, 0, 0.39), Vector3(-0.27, 0.33, -0.4)],
		"living": [Vector3(1.25, 0, -3.78), Vector3(-0.36, 1.94, -0.4)], "bedroom": [Vector3(0.3, 0, -0.2), Vector3.ZERO]},
	"kafka": {"kitchen": [Vector3(-4.35, 0, -0.03), Vector3(-0.12, 0.15, 0.15)], "bathroom": [Vector3(4.95, 0, 0.29), Vector3(-0.24, 0.24, -0.25)],
		"living": [Vector3(1.05, 0, -4.0), Vector3(-0.56, 1.88, -0.28)], "bedroom": [Vector3(0.3, 0, -0.2), Vector3.ZERO]},
}
const LOWEST := 1.3  # metres above the floor, where her fingertips meet
## How her pointing finger leans, so that her fist stays clear of the attic beside it.
const LEANS := {"kitchen": Vector3(0.7, -1, -0.1), "bathroom": Vector3(-0.45, -1, -0.1), "living": Vector3(-0.1, -1, 0.3), "bedroom": Vector3(0, -1, -0.12)}
const KEEPS := 7.0  # seconds her fingers stay before a door
const PUSH_FROM := 0.45  # nearer than this to that spot, she can take you right away
const PUSHES := 1.3  # metres a second, with one finger on your head
const OVER_HEAD := 0.75  # metres from your eyes to that fingertip
const FOUND := ["Found you~", "There you are. Hold still.", "Peekaboo! No roof!", "Did you think a wall would help?"]

## How she bows over the dollhouse, on each table it stands on: how far she kneels, how far she
## bends and squats, and how much nearer she comes than at its window, in metres.
const BOWED := {"kitchen": [0.0, Vector2(0.45, 1.0), 2.4], "bedroom": [0.27, Vector2(0.5, 0.0), 0.0], "living": [0.5, Vector2(0.5, 0.0), 3.5]}

var _act_on := false
var _spare := 0.0  # metres her finger gives way above your eyes
var _shuts := false
var _tip := Vector3.ZERO  # that finger's end
var _back := Vector3.ZERO  # from your head to your back, once you lie under it
var _door := ""  # the one she blocks
var _bowed := false  # she is bent over the dollhouse
var _room := ""
var _feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]  # where they were when this step began
var _lays: Array[Quaternion] = [Quaternion.IDENTITY, Quaternion.IDENTITY]


static func needed(act: String, place: String) -> bool:
	return act in IN_HAND + SITTING + WITH_FEET + ON_THE_FLOOR + BOXES + ["burnt"] or act in MOVES or place != "dollhouse"


func begin(act: String) -> void:
	what = act
	_p.fx.set_layer("carried", 0.0)
	_f.enabled = false
	_f.pin = null
	_out_of(_c.place)
	_set_out()


## You are in one of the other rooms. She takes its roof off and gets you out from above.
func begin_above(act: String, room: String) -> void:
	what = act
	_room = room
	_p.fx.set_layer("carried", 0.0)
	_f.enabled = false
	_f.pin = null
	steps.append_array([["take lid", room], ["found"]])
	if room != "bedroom":
		steps.append(["push"])
	steps.append_array([["grab above"], ["lid back"]])
	_set_out()


## You head for a door while she is busy with you at the window. Off comes the attic, and four
## fingers come down in front of it.
func begin_fence(door: String, done: Callable) -> void:
	what = "fence"
	_room = "bedroom"
	_door = door
	after = done
	steps.append_array([["take lid", "bedroom"], ["fence"], ["lid back"], ["bend down"]])
	_c.housing.lids.haste = 2.0
	_next()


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
	elif what in FootPlay.PLAY:
		_c.foot_play.set_stage(what)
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
	elif what == "burnt":
		# Head first, and she doesn't let go.
		var at := _mouth("boot")
		steps.append_array([["walk to", at], ["down", at], ["push in", "boot"]])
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
			if after.is_valid():
				after.call()
			else:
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
		if what == "break":
			# By the broken one. And then she wants to see you walk.
			_p.held_by = _c.breaking.limb
			var there := Captivity.LAY * Kitchen.K + Vector3(0, 0.05, 0)
			steps.append_array([["say", Breaking.LIFTS.pick_random()], ["dangle"], ["down", there], ["walk for me"], ["beside"], ["reach"], ["close"], ["lift"]])


func clear() -> void:
	let_go()
	_p.held_by = -1
	_p.one_leg = -1
	_game.kitchen.dollhouse.block("")
	_c.housing.lids.put_down()
	_stand_up()
	_f.body.bow = 0.0
	_f.body.lounge = 0.0
	_f.body.foot_lay = [null, null]
	_f.body.crossed = [0.0, 0.0]
	_f.body.lean_on = null
	_f._path.clear()
	_p.fx.set_layer("carried", 0.0)
	set_bars(1.0)


# --- Planning -------------------------------------------------------------

func _out_of(place: String) -> void:
	match place:
		"dollhouse": steps.append_array([["window out"]])
		"jar": steps.append_array([["lid off"], ["top out"], ["no jar"]])
		"attic": steps.append_array([["take lid", "roof"], ["roof out"], ["lid back"]])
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
			steps.append_array([["walk", pose.at, 0.0], ["take lid", "roof"], ["roof in"], ["lid back"], ["settle"]])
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
	_turned = aside
	_bow = _f.body.bow
	for i in 2:
		_feet[i] = _f.body.feet[i]
		_lays[i] = (_f.body.foot_lay[i] as Basis).get_rotation_quaternion() if _f.body.foot_lay[i] != null \
			else Quaternion(Vector3.UP, _f.body.foot_yaw[i])
	if steps.is_empty():
		return
	var now: Array = steps[0]
	if _bowed and now[0] not in ["take lid", "lid back", "found", "push", "grab above", "roof in", "roof out", "fence"]:
		_stand_up()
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
			# On her thread you are held by her foot, and that turns you already.
			if _act_on and _p.held and what != "leash":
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
			return over_the_top(dt, now[0] == "roof in", 3.0, 2.2, Dollhouse.ATTIC, LANDING if now[0] == "roof in" else Vector3(0, 0, 0.2))
		"take lid": return _take_lid(now[1], dt)
		"lid back":
			_f._walk(dt, 0.0)
			if dest == "attic":
				# You stay in there, and her hand has to be out before the roof comes down.
				if _p.held:
					let_go()
				return time > 1.1 and _c.housing.lids.back(dt)
			_keep_aside(dt)
			return _c.housing.lids.back(dt)
		"found":
			_f.cut_in(Talk.instead(FOUND.pick_random()), 3.0)
			return true
		"push": return _push(dt)
		"fence": return _fence(dt)
		"bend down": return _bend_down(dt)
		"grab above": return _grab_above(dt)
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
		"dangle":
			carry(dt, 0.0)
			return time > 2.5
		"walk for me":
			_p.held_by = -1
			_f._walk(dt, 0.0)
			_f.body.look_at_point = _p.head()
			if time <= dt:
				_c._let_go()
				_f.say(["Now walk.", "Off you go. Walk.", "Show me how you walk."].pick_random(), 3.0)
			if time < 8.0:
				return false
			_f.say(["Look at that. You can't.", "Hm. That's not walking.", "Good. That's as far as you go from now on."].pick_random(), 3.5)
			_p.active = false
			_p.is_pinned = true
			return true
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


## She stands over the dollhouse, bowed, with her right shoulder near the room she wants.
func _stand_over(dt: float) -> void:
	var pose: Dictionary = _game.window_pose()
	_f._walk(dt, 0.0)
	var at: Vector3 = pose.at
	var room: float = (_spot_in(_room)[0] as Vector3).x if _room in LEANS else 0.0
	at.x = Kitchen.DOLLHOUSE.x + room * 0.7 - 3.6
	var how: Array = BOWED[Kitchen.house_at]
	at.z = pose.at.z - how[2] - (2.4 if _room == "living" else 0.0)  # that one is behind the others
	_f.body.ground = _f.body.ground.lerp(at, minf(1.0, dt * 2.0))
	_f.body.yaw = lerp_angle(_f.body.yaw, 0.0, minf(1.0, dt * 4.0))
	_f._crouch_goal = how[0]
	_f.lean(how[1] + (Vector2(0.12, 0.0) if _room == "living" else Vector2.ZERO))
	_bowed = true
	var edge := Kitchen.house_edge() - 1.4
	_f.body.rest_on[0] = Vector3(Kitchen.DOLLHOUSE.x - 9.6, Kitchen.DOLLHOUSE.y, edge)
	# In the kitchen the sink is on that side.
	_f.body.rest_on[1] = Vector3(Kitchen.DOLLHOUSE.x + (4.2 if Kitchen.house_at == "kitchen" else 9.0), Kitchen.DOLLHOUSE.y, edge)
	_eyes = _f.body.eye().y


func _stand_up() -> void:
	_bowed = false
	_f.lean(Vector2.ZERO)
	_f.body.rest_on = [null, null]


func _take_lid(which: String, dt: float) -> bool:
	if time <= dt and what != "fence" and which != "roof":
		_f.say(["Coming to look at you~", "Off with the lid~"].pick_random(), 2.5)
	_stand_over(dt)
	_keep_aside(dt)
	if _c.housing.lids.part == "" and _f.body.right_shoulder().y < Kitchen.DOLLHOUSE.y + 2.5 * Kitchen.K:
		return false  # she has to get up first
	if what == "fence" and _c.housing.lids.clear():
		return true  # her other hand is in a hurry
	return _c.housing.lids.take(which, dt) and (not _p.held or head_now().distance_to(_aside()) < 0.5)


## Out on her right, while her left arm is busy in front of her.
func _aside() -> Vector3:
	return Kitchen.DOLLHOUSE + Vector3(10.0, 9.0, 8.5)


func _keep_aside(dt: float) -> void:
	if _p.held:
		var to := _aside()
		_speed = move_toward(_speed, minf(9.0, head_now().distance_to(to) * 2.0), dt * 9.0)
		put_head(head_now().move_toward(to, _speed * dt))
		hold(dt)


## A spot in that room, in the world.
func _pick() -> Vector3:
	return Kitchen.DOLLHOUSE + (_spot_in(_room)[0] as Vector3) + Vector3(0, 0.05, 0)


func _spot_in(room: String) -> Array:
	return PICK.get(Character.chosen, PICK.evelyn)[room]


## One fingertip on your head, and you go where it goes: to the middle of the room.
func _push(dt: float) -> bool:
	const DOWN := 1.1
	_stand_over(dt)
	var b := _f.body
	if b.probe == null and ((_pick() - _p.global_position) * Vector3(1, 0, 1)).length() < PUSH_FROM:
		return true
	b.probe_one = true
	b.probe_way = LEANS[_room]
	b.probe_palm = Vector3(0, -0.12, 1)
	b.probe_hook = 0.12
	if time <= dt:
		_f.say("Out of the corner. Go on.", 2.5)
		_speed = 0.0
		_spare = 0.0
		_back = -_p.facing()
		_tip = _p.head() + Vector3(0, OVER_HEAD, 0)
	# On your head first. Under it you go down, and then it lies on your back.
	var goal := _p.head() + Vector3(0, OVER_HEAD, 0)
	if _speed > 0.0:
		goal = _p.head() * Vector3(1, 0, 1) + _back * 0.8 + Vector3(0, maxf(_p.global_position.y + 0.38, _p.head().y - 0.1), 0)
	# Never into your eyes, however you hold your head.
	var room := b.eye_room(_p.eyes())
	_spare = clampf(_spare + (0.8 if room < 0.08 else -0.05) * dt, 0.0, 0.5)
	var walls: Rect2 = (Dollhouse.ROOMS[_room] as Rect2).grow(-0.6)
	goal.x = clampf(goal.x, Kitchen.DOLLHOUSE.x + walls.position.x, Kitchen.DOLLHOUSE.x + walls.end.x)
	goal.z = clampf(goal.z, Kitchen.DOLLHOUSE.z + walls.position.y, Kitchen.DOLLHOUSE.z + walls.end.y)
	_tip = _tip.lerp(goal, minf(1.0, dt * 9.0))
	var on := _tip + Vector3(0, _spare, 0)
	if _speed <= 0.0:
		# It comes after you, whatever you do.
		b.probe = on + Vector3(0, 5.5 * (1.0 - smoothstep(0.8, 0.8 + DOWN, time)), 0)
		if time > 0.9 + DOWN and b._probes >= 1.0:
			_speed = dt
			_p.active = false
			_p.is_pinned = true
			_p.velocity = Vector3.ZERO
			_from = _p.global_position
			buzz(0.9, 0.3)
			_game.sfx.play("pat", _p.head(), 2.0, 0.6)
		return false
	_speed += dt
	var to := _pick()
	var way := (to - _p.global_position) * Vector3(1, 0, 1)
	if way.length() > 0.06 and _speed < 7.0:
		var pace := minf(PUSHES * smoothstep(0.0, 0.5, _speed), way.length() * 4.0 + 0.1)
		_p.velocity = way.normalized() * pace + Vector3(0, -1.0, 0)
		_p.move_and_slide()
		if _speed > 3.5:
			# Round the corner of whatever is in the way.
			_p.global_position = _p.global_position.move_toward(to, dt * 0.8)
		b.probe = on
		if fmod(_speed, 0.35) < dt:
			_game.sfx.play("scrape", _p.global_position, -12.0, 1.8)
			buzz(0.3, 0.1)
		return false
	# Up again, and only then does her hand open.
	_p.velocity = Vector3.ZERO
	if _far <= 0.0:
		_far = time
	b.probe = on + Vector3(0, 5.5 * smoothstep(0.0, 0.8, time - _far), 0)
	if time - _far > 0.3 and _p.is_pinned:
		_p.is_pinned = false
		_p.prone = false
		_p._apply_shape()
	if time - _far < 0.8:
		return false
	b.probe = null
	return true


## Her four fingers in front of the door, as thick as you are and side by side. They never land
## on you: with you right there they wait over your head.
func _fence(dt: float) -> bool:
	const FROM := 7.0
	_stand_over(dt)
	if time <= KEEPS:
		_c.housing.lids.take("bedroom", dt)
	var b := _f.body
	var way: Vector3 = Dollhouse.DOORS[_door][1]
	b.probe_one = false
	b.probe_pads = true
	b.probe_way = Vector3(0, -1, 0)
	b.probe_palm = Vector3.LEFT if way.x != 0.0 else Vector3.BACK
	if way.dot(b.probe_palm) <= 0.0:
		b.probe_way += way * 0.18  # or her knuckles are in the wall
	# The pads of her fingers go there, and the rest of them is behind that.
	var spot: Vector3 = Dollhouse.DOORS[_door][0] - way * (0.35 if way.dot(b.probe_palm) > 0.0 else 1.1)
	if way.x != 0.0:
		spot.z = clampf(spot.z, -0.4, 0.4)  # her hand is wider than the door
		b.probe_way.z = -0.08  # and her thumb needs room in the corner
	b.probe_hook = 0.02
	if time <= dt:
		_tip.y = FROM
	var off := (_p.head() - Kitchen.DOLLHOUSE - spot) * Vector3(1, 0, 1)
	var along := (off - way * off.dot(way)).length()
	var low := 0.5 if _door == "kitchen" and not _game.kitchen.dollhouse.no_bed else 0.08  # the bed is in the way there
	var shut_at := low + 0.35
	if (Dollhouse.DOORS[_door][0] - _p.head() + Kitchen.DOLLHOUSE).dot(way) < 1.45 and along < 2.0:
		low = _p.head().y - Kitchen.DOLLHOUSE.y + 0.4
	var up := time > KEEPS
	# Over the wall first, then down behind it.
	var to := FROM if up or b._probes < 1.0 else low
	_tip.y = move_toward(_tip.y, to, clampf(absf(_tip.y - to) * 5.0, 0.4, 9.0) * dt * (smoothstep(0.0, 0.7, time - KEEPS) if up else 1.0))
	# High up her fingers lean over the wall, so they come and go a little further in.
	spot -= way * 0.9 * smoothstep(0.3, 1.8, _tip.y)
	b.probe = Kitchen.DOLLHOUSE + spot * Vector3(1, 0, 1) + Vector3(0, _tip.y, 0)
	var shut := b._probes >= 1.0 and _tip.y < shut_at
	if shut and not _shuts:
		_game.sfx.play("thud", b.probe, 4.0, 1.1)
		buzz(1.0, 0.3)
	_shuts = shut
	_game.kitchen.dollhouse.block(_door if shut else "")
	if up and _tip.y >= FROM - 0.01:
		b.probe = null
		return true
	return false


## Back to your window.
func _bend_down(dt: float) -> bool:
	var pose: Dictionary = _game.window_pose()
	_f._walk(dt, 0.0)
	_f.body.ground = _f.body.ground.lerp(pose.at, minf(1.0, dt * 2.5))
	_f._crouch_goal = pose.crouch
	_f.body.look_at_point = _p.head()
	return absf(_f.body.crouch - pose.crouch) < 0.03 and _f.body.ground.distance_to(pose.at) < 0.1 or time > 5.0


## Her thumb and two fingers come down on you from above, and up you go, out over the walls.
func _grab_above(dt: float) -> bool:
	const RISES := 2.4
	var b := _f.body
	b.grasp_above = true
	b.grasp_turn = _spot_in(_room)[1]
	if time <= dt:
		_f.say("Here comes the crane~", 2.5)
	if not _p.held:
		_stand_over(dt)
		var room: Rect2 = Dollhouse.ROOMS[_room]
		var to := _p.head() + _chest_now()
		to.y = maxf(to.y, Kitchen.DOLLHOUSE.y + LOWEST)
		if b.grasp == null:
			_hand = Vector3(to.x, Kitchen.DOLLHOUSE.y + 8.0, to.z)
			_speed = 0.0
		# Between the walls there is not much room for a hand.
		var away := (to - _hand) * Vector3(1, 0, 1)
		_hand += away.limit_length(dt * (2.5 + time))
		var over := absf(away.x) < 0.25 and absf(away.z) < 0.25
		if b._probes > 0.0:
			over = false  # one hand, one thing at a time
		_hand.y = move_toward(_hand.y, to.y if over else maxf(to.y + 1.2, _hand.y), dt * (3.0 + _hand.y - to.y))
		b.grasp = _hand
		b.grasp_close = 0.0
		if time > 1.0 and _hand.distance_to(to) < 0.9 and _p.active:
			_p.active = false
			_p.velocity = Vector3.ZERO
			_p.prone = false
			_p._apply_shape()
		if _hand.distance_to(to) > 0.06 or b._holds < 1.0:
			return false
		_game.sfx.play("slap", _p.head(), -4.0, 0.6)
		buzz(1.0, 0.5)
		_chest = to - _p.head()
		take_hold()
		_from = _p.global_position
		_far = time
		return room.size.x < 0.0
	var t := time - _far
	hold(dt, smoothstep(0.0, 0.35, t))
	if t < 0.5:
		return false
	var up := smoothstep(0.0, 1.0, (t - 0.5) / RISES)
	var high := _from + Vector3(0, 6.2, 0)
	var face := _aside() - _above()
	if up < 1.0:
		_p.global_position = _from.lerp(high, up)
		_from.x = move_toward(_from.x, _pick().x, dt * 0.2)
	else:
		b.grasp_above = false
		b.grasp_turn = b.grasp_turn.lerp(Vector3.ZERO, minf(1.0, dt * 3.0))
		var over := smoothstep(0.0, 1.0, (t - 0.5 - RISES) / 2.0)
		_p.global_position = high.lerp(face, over)
	hold(dt)
	_eyes = b.eye().y
	return t > 0.5 + RISES + 2.0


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
		_p.prone_dir = way if what == "burnt" else -way
	_f._crouch_goal = 1.0
	var t := smoothstep(0.0, 1.0, (time - 0.6) / SLIDE)
	_p.global_position = _from.lerp(inside, t)
	if what == "burnt":
		_p.face_along(way, dt * 2.6)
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
		if what in WITH_FEET:
			at.y += sin(t * PI) * (2.0 if i == 1 else 0.4) * Kitchen.K  # over her other leg
			_f.body.crossed[i] = float(i == 1) * (1.0 - t if back else t)
		else:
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
	aside = lerpf(_turned, 0.0, t)
	_f.body.bow = lerpf(_bow, 0.0, t)
	_f.body.lean_on = null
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
		if _hand.distance_to(to) < 0.05 * Kitchen.K and time > DOWN and _f.body.out_of_reach(to, false).length() < 0.1 or time > 4.0:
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
