class_name Housing
extends Owning
## The dollhouse as her toy: which rooms she lets you use, what is in the toy kitchen, the
## pictures that eat your mind, washing without water, the attic, and moving the whole
## house to another place with you inside.

const LIST := ["fetch", "spit", "attic", "move"]
const SAY := {
	"fetch": ["Out of there. To your window. Now.", "Hiding? I can see all your rooms, you know. Window!"],
	"spit": ["You're filthy. Get into your bathroom.", "Bath time~ Bathroom. Go on."],
	"attic": ["Up into the attic. In the dark. With my dirty socks.", "Bad dolls go in the attic."],
}
const MOVING := {
	"kitchen": ["Back to the kitchen with you. I want you near while I cook."],
	"bedroom": ["You're moving! I want you next to my bed.", "Tonight I want to hear you breathe. You're coming to my bedroom."],
	"living": ["I'm bored in the evenings. You're moving to the living room table.", "You'll look so cute on my coffee table."],
}
const THERE := {
	"kitchen": "There. Same old counter.", "bedroom": "There. Now you're the last thing I see before I sleep.",
	"living": "There. You can watch TV with me. Or I watch you.",
}
const BLOCK := ["Ah ah. Not that way.", "Four fingers. That's all it takes.", "Where do you think you're going?"]
const NO_BED := ["No bed for you. You can sleep on my sock.", "I took your bed. I wore that sock all week, so enjoy."]
const AT_THE_WINDOW := ["order", "gift", "simon", "fists", "housewarming"]
const OUT := 2.4  # seconds a room takes to come out
const PEER := 4.0  # and how long she looks into it
const COME := 14.0  # seconds to do what she says
const MOVE_EVERY := 4  # visits at least between two moves
const SPIT_AT := 3.0  # seconds after you got there
const WATCH := 26.0  # seconds she looks on while you clean yourself
const PACE := 4.5  # layout units a second, with a house in her hands
const TURN := 0.7  # radians a second
const LIFT := 3.5  # seconds
const REACH := 6.6  # layout units it is away from her
const HELD := 21.0  # layout units from the floor to the house, while she carries it
const RUB := {"snot": 0.045, "dirt": 0.026}  # share that a metre of rubbing takes off
const LOOKING := Vector2(3.5, 9.0)  # points of mind a second, at first and after a while
const REAL := 0.55  # how often one piece of the toy food is real
const FOUL := 0.4  # and how often that piece is dirty

var pending := ""  # what she came for, before she had to call you
var since_move := 0
var _seen := 0.0  # seconds at the picture that changes
var _unseen := 0.0
var stared := 0.0  # seconds at the pictures
var above := 0.7  # how often she takes the roof off and gets you out from above
var lids: Lids
var _house: Dollhouse
var _in := 0.0  # seconds you have been where she wants you
var _spat := -1.0
var _was_messy := 0.0
var _to := ""
var _from := Vector3.ZERO
var _phase := 0
var _beat := 0.0
var _speed := 0.0
var _stood := Vector3.ZERO  # where she was a moment ago
var _line_in := 0.0
var _slide := PackedVector3Array()
var _food: Array[Item] = []
var drawer := 0.6  # how often she pulls the room out instead of tipping the house
var _pull := -1.0  # seconds since she took hold of the room
var _room := ""
var fence: Visit  # her fingers before a door, while what she was doing waits
var _staggers := false
var _gone := 0.0  # seconds you have been out of the bedroom


func _init(c: Captivity, game: Node3D) -> void:
	super(c, game)
	_house = game.kitchen.dollhouse
	lids = Lids.new(game)


func acts() -> Array:
	return LIST


func lines(what: String) -> Array:
	return MOVING[_to] if what == "move" else SAY[what]


func possible(what: String) -> bool:
	match what:
		"spit": return _c.place == "dollhouse" and maxf(_p.marks.snot, _p.marks.dirt) > 0.2
		"attic": return _c.place != "attic"
		"move":
			if _c.place != "dollhouse" or since_move < MOVE_EVERY:
				return false
			var others := Kitchen.HOUSE_SPOTS.keys().filter(func(s: String) -> bool: return s != Kitchen.house_at)
			_to = others[randi() % others.size()]
			return true
	return false  # nobody chooses to fetch you


func prepare(what: String) -> void:
	match what:
		"spit": _p.marks.smear("dirt", 0.6)
		"move":
			_to = _c.asked_for()
			if _to == "":
				_to = Kitchen.HOUSE_SPOTS.keys().filter(func(s: String) -> bool: return s != Kitchen.house_at).pick_random()


func start(what: String) -> void:
	_in = 0.0
	_spat = -1.0
	_phase = 0
	_beat = 0.0
	_speed = 0.0
	_line_in = 6.0
	_slide.clear()
	_pull = -1.0
	match what:
		"spit":
			if _house.taped.bathroom:
				_house.tape("bathroom", false)
				_rip("bathroom")
		"move":
			if _to == "" or _to == Kitchen.house_at:
				_to = "bedroom" if Kitchen.house_at != "bedroom" else "living"
				_f.say(MOVING[_to][0], 4.0)
			_game.hint("She is going to pick up the whole house.\nHold on to something, or lie down.", 5.0)


func run(what: String, dt: float) -> void:
	match what:
		"fetch": _run_fetch(dt)
		"spit": _run_spit(dt)
		"move": _run_move(dt)
		"attic":
			if _c.time > 5.0:
				_c._finish(0.0, -0.5)


func mock(_dt: float) -> void:
	pass


func clear() -> void:
	_end_fence()
	_p.fx.set_layer("goo", 0.0)
	_p.fx.set_layer("carried", 0.0)
	if _p.ground_layer != Layers.WORLD:
		_aboard(false)
		_release()
	if _pull >= 0.0:
		_release()
		_pull = -1.0
	_house.pull("", Vector3.ZERO)


## You got away, or the run is over: the house stands in the kitchen again, empty.
func leave() -> void:
	clear()
	lids.put_down()
	_hold_doors(false)
	_p.fx.set_layer("pictures", 0.0)
	_p.fx.set_layer("attic", 0.0)
	for i in _food:
		if is_instance_valid(i) and i.holder == null:
			i.queue_free()
	_food.clear()
	_house.settle()
	_game.kitchen.house_to("kitchen")


# --- All the time ---------------------------------------------------------

func tick(dt: float) -> void:
	var here := _where()
	_p.fx.set_layer("attic", 0.35 if _c.place == "attic" else 0.0, Color(0.02, 0.01, 0.03))
	_look_at_pictures(dt)
	if here == "bathroom":
		_wash(dt)
	_block_door(dt)
	if _c.place == "dollhouse" and (_c.act == "" or _c.act in ["fetch", "spit"]):
		if _house.pull_tape(_p, dt):
			_rip(_house.peeled.back())
			_game.hint("The tape is off. She will notice.", 3.0)
			_c.alone_for -= 6.0


func _where() -> String:
	return _house.room_at(_p.global_position) if _c.place in ["dollhouse", "attic"] else ""


## You are somewhere she can't get at you through the bedroom window.
func out_of_reach() -> bool:
	return _c.place == "dollhouse" and _where() not in ["bedroom", ""]


## While she is busy with you at the window, you don't walk out on her.
func _block_door(dt: float) -> void:
	if fence != null:
		if _c.act not in AT_THE_WINDOW:
			_end_fence()
			return
		if _staggers and fence.time > 0.35:
			# Both her hands come down on the table, and your floor jumps.
			_staggers = false
			_game.sfx.play("thud", _p.head(), 4.0, 1.2)
			for h in _p.hands:
				h.buzz(1.0, 0.4)
			if not _p.prone and not _p.hands.any(func(h: Hand) -> bool: return h.gripping):
				_p.knock_down()
		_gone = _gone + dt if _where() != "bedroom" else 0.0
		if _gone > 0.4 and fence.steps[0][0] in ["take lid", "fence"]:
			# You got out before her fingers were there. Then from above.
			var held_up := _c.act
			_gone = 0.0
			_house.block("")
			if fence.steps[0][0] == "fence":
				# Up over the walls first, then home.
				fence.time = maxf(fence.time, Visit.KEEPS)
				fence.steps.assign([["fence"], ["lid back"]])
			else:
				fence.steps.assign([["lid back"]])
			fence.after = func() -> void:
				var here := _where()
				_end_fence()
				if here in Visit.LEANS and here != "bedroom":
					_c.from_above(held_up, here)
		return
	if _c.hurry or _c.place != "dollhouse" or _c.act not in AT_THE_WINDOW or _c.visit != null:
		_gone = 0.0
		return
	if _where() in Visit.LEANS and _where() != "bedroom" and _c.act in ["order", "gift", "simon"]:
		# Too late for that. Then she comes and gets you.
		_gone += dt
		if _gone > 1.5:
			_gone = 0.0
			_c.from_above(_c.act, _where())
		return
	_gone = 0.0
	if _where() != "bedroom" or _c.act == "fists":
		return
	for d: String in Dollhouse.DOORS:
		var at: Vector3 = _house.position + Dollhouse.DOORS[d][0]
		if not _house.taped[d] and (_p.global_position - at).length() < 2.3 and _p.velocity.dot(Dollhouse.DOORS[d][1]) > 0.4:
			_staggers = true
			_f.say(BLOCK.pick_random(), 3.0)
			fence = Visit.new(_c, _game)
			fence.begin_fence(d, _end_fence)
			return


func _end_fence() -> void:
	if fence == null:
		return
	fence.clear()
	fence = null


func _rip(door: String) -> void:
	_game.sfx.play("slap", _house.position + Dollhouse.DOORS[door][0] + Vector3(0, 1.1, 0), 0.0, 1.7)


## Every moment you look at them costs you more of your mind. It stops when you look away.
func _look_at_pictures(dt: float) -> void:
	var before := stared
	var at := -1
	if _c.place == "dollhouse" and not _c.eyes_covered():
		at = _house.looked_at(_p.head(), -_p.camera.global_basis.z)
	# One of them moves on, but never while you see it.
	if at == Dollhouse.CHANGING:
		_seen += dt
		_unseen = 0.0
	else:
		_unseen += dt
		if _seen > 0.6 and _unseen > 1.5:
			_seen = 0.0
			_house.change_picture(_house.changed + 1)
	_c.filth.see(at, dt)
	if at >= 0:
		stared += dt
		_p.mind.hurt(lerpf(LOOKING.x, LOOKING.y, minf(1.0, stared / 4.0)) * dt)
		if int(stared / 0.7) != int(before / 0.7):
			_game.sfx.play("heart", _p.head(), -4.0, 1.0 + 0.1 * minf(stared, 4.0))
			for h in _p.hands:
				h.buzz(0.4, 0.1)
		if before == 0.0:
			_game.hint("The pictures pull at your eyes.\nLook away.", 3.0)
	else:
		stared = maxf(0.0, stared - dt * 4.0)
	_p.fx.set_layer("pictures", 0.7 * minf(1.0, stared / 4.0), Color(0.3, 0.06, 0.28))


## No water in here. What she left on you takes the rest off, if you rub hard enough. The
## spit itself stays on you until it dries.
func _wash(dt: float) -> void:
	var m := _p.marks
	if m.saliva < 0.25 or maxf(m.snot, m.dirt) <= 0.0:
		return
	var spots := _p.body_points()
	for h in _p.hands:
		if h.item != null:
			continue
		var work := h.velocity.length() * dt
		if _p.flat:
			work = 2.0 * dt if Input.is_key_pressed(KEY_E) else 0.0
		if work < 0.2 * dt:
			continue
		var at := h.global_position
		if not _p.flat and not (at.distance_to(_p.head()) > 0.28 and spots.any(func(points: PackedVector3Array) -> bool:
				return points[1].distance_to(at) < 0.38)):
			continue
		work = minf(work, 2.5 * dt)
		m.snot = maxf(0.0, m.snot - work * RUB.snot)
		m.dirt = maxf(0.0, m.dirt - work * RUB.dirt)
		if m.dirt < 0.03:
			m.dirt = 0.0
		_p.mind.hurt(work * 0.35)
		h.buzz(0.15, 0.03)


# --- Your rooms -----------------------------------------------------------

## She leaves. Before that she decides which rooms you have earned.
func close_doors() -> void:
	since_move += 1
	_house.puddle.visible = false
	if _c.place != "dollhouse":
		return
	var mean := _c.anger > 0.45
	if mean and not _house.no_bed and randf() < 0.6 or not mean and _house.no_bed:
		_house.take_bed(mean)
		_game.sfx.play("thud", _house.position + Vector3(-2.4, 0.5, 0.9), 0.0, 1.3)
		_f.say(NO_BED.pick_random() if mean else "You can have your bed back. I want my sock.", 4.0)
	var here := _where()
	var shut: Array[String] = []
	if _c.anger > 0.55:
		shut.assign(Dollhouse.DOORS.keys())
		if randf() < 0.4:
			shut.erase("bathroom")  # she'd like you to see the pictures
	elif _c.anger > 0.35 or _c.boredom > 0.55:
		shut.append(["kitchen", "bathroom", "living"][randi() % 3])
	var was := _house.taped.values().count(true)
	for d: String in Dollhouse.DOORS:
		var on: bool = d in shut and d != here
		if on != _house.taped[d]:
			_house.tape(d, on)
			_rip(d)
	_house.peeled.clear()
	var now := _house.taped.values().count(true)
	if now > was:
		_f.say("No %s for you. I taped it shut." % ", no ".join(shut.map(_named)) if now < 3 else "I taped all your doors shut. Think about what you did.", 4.0)
	elif now < was:
		_f.say("You were good. You can have your rooms back." if now == 0 else "Fine. You get one room back.", 4.0)
	lay_food()


static func _named(door: String) -> String:
	return "living room" if door == "living" else door


## She finds the tape you took off.
func check_tape() -> void:
	if _house.peeled.is_empty():
		return
	_c.anger = minf(1.0, _c.anger + 0.2 * _house.peeled.size())
	_house.peeled.clear()


## Plastic food on its shelves again. One piece may be real, and a treat lies in the living room.
func lay_food() -> void:
	for i in _food:
		if is_instance_valid(i) and i.holder == null:
			i.queue_free()
	_food.clear()
	var special := randi() % Dollhouse.SHELVES.size() if randf() < REAL else -1
	for i in Dollhouse.SHELVES.size():
		var kind := "toy_"
		if i == special:
			kind = "foul_" if randf() < FOUL else "real_"
		_food.append(_game._add_item(kind + Dollhouse.TOYS[i], _house.position + Dollhouse.SHELVES[i] + Vector3(0, 0.12, 0)))
	if randf() < 0.5:
		_food.append(_game._add_item(["sugar", "crumb", "water"][randi() % 3], _house.position + Dollhouse.SNACK + Vector3(0, 0.1, 0)))


# --- Called to the window -------------------------------------------------

func _run_fetch(dt: float) -> void:
	_f.body.look_at_point = _p.head()
	if _slide.is_empty():
		if _where() == "bedroom" and _c.time > 1.0:
			_go_on(0.0)
		elif _pull >= 0.0:
			_run_drawer(dt)
		elif _c.time > COME and _where() in Visit.LEANS and randf() < above:
			_c.from_above(pending, _where())
			pending = ""
		elif _c.time > COME and _house.wings.has(_where()) and randf() < drawer:
			_room = _where()
			_pull = 0.0
			_f.say("Fine. Then I take the whole room.", 3.0)
			_house.pull(_room, Vector3.ZERO)
			_jolt(true)
		elif _c.time > COME:
			# She tips the house, and you slide back to where she wants you.
			_slide = _house.way_back(_where())
			_c._hold()
			_f.say("Fine. Then I shake you out.", 3.0)
			_game.sfx.play("thud", _p.head(), 4.0, 1.4)
			_p.health.damage(BodyHealth.Part.L_ARM + randi() % 4, 4.0, "being shaken out of a dollhouse")
			for h in _p.hands:
				h.buzz(1.0, 0.4)
		return
	_p.fx.set_layer("carried", 0.4)
	_p.global_position = _p.global_position.move_toward(_slide[0], 3.0 * dt)
	if _p.global_position.distance_to(_slide[0]) < 0.05:
		_slide.remove_at(0)
		if _slide.is_empty():
			_p.fx.set_layer("carried", 0.0)
			_c._let_go()
			_go_on(0.12)


## Out of the house like a drawer, with you in it, up to her eyes, and back in.
func _run_drawer(dt: float) -> void:
	var before := _pull
	_pull += dt
	var out := smoothstep(0.0, 1.0, _pull / OUT)
	var up := smoothstep(0.0, 1.0, (_pull - OUT) / 1.6)
	var back := OUT + 1.6 + PEER
	if _pull > back:
		up = 1.0 - smoothstep(0.0, 1.0, (_pull - back) / 1.6)
		out = 1.0 - smoothstep(0.0, 1.0, (_pull - back - 1.6) / OUT)
	var side := (Dollhouse.DOORS[_room][1] as Vector3).x
	var by := _house.pull(_room, Vector3(side * 4.3 * out, 1.1 * up, 1.4 * up))
	for i in _things(_room):
		i.global_position += by
	for h in _p.hands:
		h.anchor += by
	_p.global_position += by
	_p.fx.set_layer("carried", 0.4 if by.length() > 0.001 else 0.2)
	_f.body.look_at_point = _p.head()
	# By the ridge of its little roof, between her fingertips.
	_grip(_house.position + _house.pulled_by + Vector3(side * 4.9, 5.0, 0.6), smoothstep(0.0, 0.5, _pull))
	var pose: Dictionary = _game.window_pose()
	_f._walk(dt, 0.0)
	_f.body.ground = _f.body.ground.lerp(pose.at + Vector3(side * 6.0 * smoothstep(0.0, 1.0, out), 0, 0), minf(1.0, dt * 2.0))
	_f._crouch_goal = pose.crouch
	var there := OUT + 1.8
	if before < there and _pull >= there:
		_f.cut_in(["Found you~ Did you think a door would stop me?", "It comes out, see? Every room does. You can't hide in a toy."].pick_random(), 3.8)
		_p.mind.hurt(6.0)
		_game.sfx.play("heart", _p.head(), 0.0, 1.4)
	if _pull > back + 1.6 + OUT:
		_house.pull("", Vector3.ZERO)
		_aboard(false)
		_release()
		_pull = -1.0
		_slide = _house.way_back(_room)
		_c._hold()
		_game.sfx.play("thud", _p.head(), 4.0, 1.4)


func _go_on(angrier: float) -> void:
	_c.anger = minf(1.0, _c.anger + angrier)
	var what := pending
	pending = ""
	_c.act = ""
	_c.start(what)


# --- Her bath -------------------------------------------------------------

func _run_spit(dt: float) -> void:
	# To the window of the bathroom, and back when she is done.
	var pose: Dictionary = _game.window_pose()
	_f._walk(dt, 0.0)
	_f.body.ground = _f.body.ground.lerp(pose.at + Vector3(Dollhouse.BATH_WINDOW, 0, 0), minf(1.0, dt * 1.5))
	_f._crouch_goal = pose.crouch
	_f.body.look_at_point = _p.head()
	var there := _where() == "bathroom"
	if _spat < 0.0:
		_in = _in + dt if there else 0.0
		if _in >= 1.2 and _in - dt < 1.2:
			_f.say("No water, silly. It's a toy. But I can help~", 3.0)
		if _in >= SPIT_AT:
			_spat = 0.0
			_was_messy = _p.marks.snot + _p.marks.dirt
			_game.sfx.play("slap", _p.head(), 0.0, 0.5)
			_f.cut_in("Ptoo.", 1.5)
			_p.marks.smear("saliva")
			_p.mind.hurt(Marks.MOCKERY)
			_house.puddle.visible = true
			for h in _p.hands:
				h.buzz(1.0, 0.4)
			_game.hint("Rub it all over yourself.\nIt takes the rest off.", 6.0)
		elif _c.time > COME + 4.0 and not there:
			_f.say("Then stay dirty. I don't care.", 3.5)
			_c._finish(0.0, 0.15)
		return
	_spat += dt
	_p.fx.set_layer("goo", 0.65 * clampf(_spat * 6.0, 0.0, 1.0) * clampf(3.0 - _spat, 0.0, 1.0), Color(0.55, 0.62, 0.66))
	var left := _p.marks.snot + _p.marks.dirt
	if left <= 0.02:
		_f.say("All clean! Well. Covered in me. Even better.", 4.0)
		_c._finish(-0.15, -0.2)
	elif _spat > WATCH:
		_f.say("Missed a spot. Not my problem." if left < _was_messy * 0.6 else "You don't want my help? Rude.", 4.0)
		_c._finish(0.0, 0.0 if left < _was_messy * 0.6 else 0.15)


# --- Moving house ---------------------------------------------------------

## She picks the house up and walks off with it. You are inside and free to move, and
## through the windows you see the rooms go by. The house never turns, only she does.
func _run_move(dt: float) -> void:
	if _c.time < 3.5:
		return
	var k := Kitchen.K
	_beat += dt
	_f._grace = 1.0
	_hold_doors(_phase < 3)
	InHand.swing_doors(_game, dt)
	_f.body.look_at_point = _house.position + Vector3(0, 1.5, 0)
	match _phase:
		0:
			# Up, and in against her.
			if _beat - dt <= 0.0:
				_from = _house.position
				_jolt(true)
				_f.rise()
			_f._walk(dt, 0.0)
			var t := smoothstep(0.0, 1.0, _beat / LIFT)
			_shift(_from.lerp(_hold_place(), t) - _house.position)
			if _beat > LIFT + 0.3:
				_game.kitchen.house_to(_to, true)
				var goal: Vector3 = _game.window_pose().at
				_f._path = _way_to(goal)
				_next_phase()
		1:
			var facing := _f.body.yaw
			var turn := _way_ahead()
			var off := absf(angle_difference(facing, turn))
			_speed = move_toward(_speed, PACE * k * (1.0 - smoothstep(0.08, 0.5, off)), dt * 4.0 * k)
			_f._walk(dt, _speed)
			_f.body.yaw = rotate_toward(facing, turn, TURN * dt)
			_follow(dt)
			_line_in -= dt
			if _line_in < 0.0 and _f.quiet():
				_line_in = randf_range(8.0, 12.0)
				_f.say(["Don't be sick in there. You'd have to clean it.", "You weigh less than my phone. House included.",
					"Look out of the window! Isn't it pretty?", "Oops. Nearly dropped you."][randi() % 4], 3.5)
			if _f._path.is_empty() or _beat > 90.0:
				_next_phase()
		2:
			_f._walk(dt, 0.0)
			_f.body.ground = _f.body.ground.lerp(_game.window_pose().at, minf(1.0, dt * 2.0))
			_f.body.yaw = rotate_toward(_f.body.yaw, 0.0, TURN * dt)
			_follow(dt)
			if absf(angle_difference(_f.body.yaw, 0.0)) < 0.02 and _house.position.distance_to(_hold_place()) < 0.4 * k:
				_from = _house.position
				_next_phase()
		3:
			_f._walk(dt, 0.0)
			var pose: Dictionary = _game.window_pose()
			_f.body.ground = _f.body.ground.lerp(pose.at, minf(1.0, dt * 2.0))
			var t := smoothstep(0.0, 1.0, _beat / LIFT)
			_f._crouch_goal = pose.crouch
			_shift(_from.lerp(Kitchen.house_stands(_to), t) - _house.position)
			if _beat > LIFT:
				_shift(Kitchen.house_stands(_to) - _house.position)
				_game.kitchen.house_to(_to)
				_jolt(false)
				_release()
				since_move = 0
				_c.filth.new_home = true
				_f.say(THERE[_to], 4.0)
				_c._finish(-0.3, -0.1)
				return
	_grip(_house.position + Vector3(0, Dollhouse.RIDGE + 0.2, 0), minf(1.0, _beat * 2.0) if _phase == 0 else 1.0)


## A roof between her fingertips. Her arm stays above the house and out of its rooms.
func _grip(ridge: Vector3, close: float) -> void:
	_f.body.grasp = ridge
	_f.body.grasp_above = true
	_f.body.grasp_close = close


func _release() -> void:
	_hold_doors(false)
	_f.body.grasp_above = false
	_f.body.grasp = null
	_f.body.grasp_close = 0.0


func _next_phase() -> void:
	_phase += 1
	_stood = _f.body.ground
	_beat = 0.0


## Where the house is while she carries it: in front of her, clear of her own body.
func _hold_place() -> Vector3:
	return _f.body.ground * Vector3(1, 0, 1) + _f._forward() * _reach() + Vector3(0, HELD * Kitchen.K, 0)


## How far away from her.
func _reach() -> float:
	return maxf(REACH * Kitchen.K, 5.0 + 3.4 * Kitchen.K)


## Which way she has to turn so that the house, too, goes where she is about to walk. Her way
## leads through the middle of the doors, and she doesn't cut the corners with it.
func _way_ahead() -> float:
	var from := _f.body.ground * Vector3(1, 0, 1)
	var a := from
	var on := _f._forward()
	for p in _f._path:
		var b := p * Vector3(1, 0, 1)
		if b.distance_to(from) >= _reach():
			# The last place on this piece of the way that is as far as her arms hold it.
			var along := (b - a).normalized()
			var near := (from - a).dot(along)
			var side := (a + along * near).distance_to(from)
			on = a + along * (near + sqrt(maxf(0.0, _reach() * _reach() - side * side))) - from
			return atan2(-on.x, -on.z)
		if a.distance_to(b) > 0.01:
			on = b - a
		a = b
	# Past the end of it, straight on.
	on = a + on.normalized() * _reach() - from
	return atan2(-on.x, -on.z)


## Smoothly, without her steps in it.
func _follow(dt: float) -> void:
	# It keeps up with her, or she would walk into it.
	var step := (_f.body.ground - _stood) * Vector3(1, 0, 1)
	_stood = _f.body.ground
	_shift(step + (_hold_place() - _house.position - step) * minf(1.0, dt * 6.0))


## Straight through the middle of every door on her way, with room to turn before and after it.
func _way_to(goal: Vector3) -> PackedVector3Array:
	var k := Kitchen.K
	var house: Kitchen = _game.kitchen
	var from := _f.body.ground
	var out := PackedVector3Array()
	var a := from
	for b in house.path(from, goal) + PackedVector3Array([goal]):
		for door in _doors():
			var middle := (door.hinge * Vector3(1, 0, 1) - Vector3(0, 0, door.wide / 2.0).rotated(Vector3.UP, door.turn)) * k
			var through := Vector3.RIGHT.rotated(Vector3.UP, door.turn)
			var here := (a - middle).dot(through)
			var there := (b - middle).dot(through)
			if (here > 0.0) == (there > 0.0) or a.lerp(b, here / (here - there)).distance_to(middle) > door.wide * k:
				continue
			through *= signf(there - here)
			for side: float in [-1.0, 1.0]:
				var far := 10.0
				while far > 4.0 and not house.can_stand(middle + through * side * far * k):
					far -= 1.0
				var spot := middle + through * side * far * k
				if side < 0.0:
					out.append_array(house.path(from, spot))
				out.append(spot)
				from = spot
		a = b
	out.append_array(house.path(from, goal))
	out.append(goal)
	return out


func _doors() -> Array[SwingDoor]:
	return [_game.kitchen.door, _game.kitchen.bedroom.door, _game.kitchen.hall.door, _game.kitchen.living.door]


## A door that is open stays open until the house is well past it.
func _hold_doors(on: bool) -> void:
	for door in _doors():
		var away := (door.position - _house.position) * Vector3(1, 0, 1)
		door.held = on and door.angle > 0.0 and away.length() < 18.0 * Kitchen.K


## What lies about in one room, or anywhere in the house.
func _things(room := "") -> Array[Item]:
	var out: Array[Item] = []
	for i: Variant in _game._items:  # some of them are gone already
		if is_instance_valid(i) and i.holder == null:
			var here := _house.room_at(i.global_position)
			if here != "" and (room == "" or here == room):
				out.append(i)
	return out


## The house and everything in it, you included.
func _shift(by: Vector3) -> void:
	for i in _things():
		i.global_position += by
	_house.position += by
	Kitchen.house_carried = _house.position
	for h in _p.hands:
		h.anchor += by
	for w in _c._walls:
		w.position += by
	if _c._weak != null:
		_c._weak.position += by
	_p.global_position += by


## Nothing outside can bump into you while the house is in the air.
func _aboard(on: bool) -> void:
	var layer := Layers.HOUSE if on else Layers.WORLD
	_p.ground_layer = layer
	for i in _things():
		i.collision_mask = layer if i.kind == "tiny" else layer | Layers.ITEM


## Whoever stands about without holding on falls over.
func _jolt(up: bool) -> void:
	_aboard(up)
	_game.sfx.play("thud", _p.head(), 6.0, 1.2 if up else 0.9)
	for h in _p.hands:
		h.buzz(1.0, 0.4)
	if _p.prone or _p.hands.any(func(h: Hand) -> bool: return h.gripping):
		return
	_p.knock_down()
	_p.health.damage(BodyHealth.Part.L_ARM + randi() % 4, 5.0, "a fall in a dollhouse")
