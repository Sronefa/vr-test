class_name Housing
extends Owning
## The dollhouse as her toy: which rooms she lets you use, what is in the toy kitchen, the
## pictures that eat your mind, washing without water, the attic, and moving the whole
## house to another place with you inside.

const LIST := ["fetch", "spit", "attic", "move"]
const SAY := {
	"fetch": ["Out of there. To your window. Now.", "Hiding? I can see all your rooms, you know. Window!"],
	"spit": ["You're filthy. Get into your bathroom.", "Bath time~ Bathroom. Go on."],
	"attic": ["Up into the attic. In the dark. With my old insoles.", "Bad dolls go in the attic."],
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
const COME := 14.0  # seconds to do what she says
const MOVE_EVERY := 4  # visits at least between two moves
const SPIT_AT := 3.0  # seconds after you got there
const WATCH := 26.0  # seconds she looks on while you clean yourself
const PACE := 4.5  # layout units a second, with a house in her hands
const TURN := 0.7  # radians a second
const LIFT := 3.5  # seconds
const HELD := 21.0  # layout units from the floor to the house, while she carries it
const RUB := {"snot": 0.045, "dirt": 0.026}  # share that a metre of rubbing takes off
const LOOKING := Vector2(3.5, 9.0)  # points of mind a second, at first and after a while
const REAL := 0.55  # how often one piece of the toy food is real
const FOUL := 0.4  # and how often that piece is dirty

var pending := ""  # what she came for, before she had to call you
var since_move := 0
var stared := 0.0  # seconds at the pictures
var _house: Dollhouse
var _in := 0.0  # seconds you have been where she wants you
var _spat := -1.0
var _was_messy := 0.0
var _to := ""
var _from := Vector3.ZERO
var _phase := 0
var _beat := 0.0
var _speed := 0.0
var _line_in := 0.0
var _slide := PackedVector3Array()
var _food: Array[Item] = []


func _init(c: Captivity, game: Node3D) -> void:
	super(c, game)
	_house = game.kitchen.dollhouse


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


func start(what: String) -> void:
	_in = 0.0
	_spat = -1.0
	_phase = 0
	_beat = 0.0
	_speed = 0.0
	_line_in = 6.0
	_slide.clear()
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
	_p.fx.set_layer("goo", 0.0)
	_p.fx.set_layer("carried", 0.0)
	if _p.ground_layer != Layers.WORLD:
		_aboard(false)


## You got away, or the run is over: the house stands in the kitchen again, empty.
func leave() -> void:
	clear()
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


func _rip(door: String) -> void:
	_game.sfx.play("slap", _house.position + Dollhouse.DOORS[door][0] + Vector3(0, 1.1, 0), 0.0, 1.7)


## Every moment you look at them costs you more of your mind. It stops when you look away.
func _look_at_pictures(dt: float) -> void:
	var before := stared
	if _c.place == "dollhouse" and not _c.eyes_covered() and _house.looked_at(_p.head(), -_p.camera.global_basis.z) >= 0:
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
	var here := _where()
	var shut: Array[String] = []
	if _c.anger > 0.55:
		shut.assign(Dollhouse.DOORS.keys())
		if randf() < 0.4:
			shut.erase("living")  # she'd like you to go in there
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


## Plastic food on its shelves again. One piece may be real, and a treat lies below the pictures.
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
			_f.say("Ptoo.", 1.5)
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
	InHand.swing_doors(_game, dt)
	_f.body.look_at_point = _house.position + Vector3(0, 1.5, 0)
	var under := _house.position + Vector3(0, -0.5, 0)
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
				_f._path = _game.kitchen.path(_f.body.ground, goal)
				_f._path.append(goal)
				_next_phase()
		1:
			_speed = move_toward(_speed, PACE * k, dt * 2.0 * k)
			var facing := _f.body.yaw
			_f._walk(dt, _speed)
			_f.body.yaw = rotate_toward(facing, _f.body.yaw, TURN * dt)
			_follow(dt)
			_line_in -= dt
			if _line_in < 0.0 and not _f.talking():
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
				_f.body.reach_point = null
				since_move = 0
				_f.say(THERE[_to], 4.0)
				_c._finish(-0.3, -0.1)
				return
	_f.body.reach_point = under


func _next_phase() -> void:
	_phase += 1
	_beat = 0.0


## Where the house is while she carries it: in front of her, clear of her own body.
func _hold_place() -> Vector3:
	var out := maxf(6.0 * Kitchen.K, 5.0 + 2.6 * Kitchen.K)
	return _f.body.ground * Vector3(1, 0, 1) + _f._forward() * out + Vector3(0, HELD * Kitchen.K, 0)


## Smoothly, without her steps in it.
func _follow(dt: float) -> void:
	_shift((_hold_place() - _house.position) * minf(1.0, dt * 2.0))


## The house and everything in it, you included.
func _shift(by: Vector3) -> void:
	for i: Item in _game._items:
		if is_instance_valid(i) and i.holder == null and _house.room_at(i.global_position) != "":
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
	for i: Item in _game._items:
		if is_instance_valid(i) and i.holder == null and _house.room_at(i.global_position) != "":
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
