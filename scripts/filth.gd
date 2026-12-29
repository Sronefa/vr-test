class_name Filth
extends Owning
## What makes the dollhouse disgusting: her collection of nail clippings, the shoe in the
## picture, the mould in the bathroom, your pillow, and what she does for a housewarming.

const LIST := ["housewarming"]
const SAY := ["A new home needs a housewarming. I have a little... tickle... in my nose.", "Knock knock~ I brought you a housewarming present. Ah..."]
const THROUGH := 6.4  # when it comes, in seconds
const ASIDE := Vector3(-3.0, 0, 0)  # so that her nose is in front of the window, not her eye
const RUB := 3.0  # metres of rubbing for one blob
const NEAR := 0.45
const TOLERATED := 0.12  # share of it she overlooks
const SHOCK := 14.0  # points of mind for the shoe, once
const SPORES := 24.0  # seconds of breathing next to the mould until you are sick
const STINK := {  # how strong, how near it is that strong, and where it ends
	"nails": [0.5, 0.4, 1.5],
	"mould": [0.6, 0.8, 2.8],
	"pad": [0.42, 0.35, 1.4],
	"coat": [0.3, 0.4, 1.5],
}

var new_home := true  # she has not been to see it yet
var breathed := 0.0
var shocked := false
var left_on := PackedFloat32Array()  # of each blob in your bedroom, 1 to 0
var pillow: Item
var _stare := 0.0
var _due := false  # she comes to see whether it is clean
var _went := 0
var _later := ""
var _later_in := 0.0


func _init(c: Captivity, game: Node3D) -> void:
	super(c, game)
	left_on.resize(Dollhouse.COATED.size())
	left_on.fill(0.0)


func acts() -> Array:
	return LIST


func lines(_what: String) -> Array:
	return SAY


func possible(_what: String) -> bool:
	return new_home and _c.place == "dollhouse" and mess() <= 0.0


func start(_what: String) -> void:
	new_home = false


func mock(_dt: float) -> void:
	pass


func leave() -> void:
	clear()
	if is_instance_valid(pillow) and pillow.holder == null:
		pillow.queue_free()
	pillow = null


func _house() -> Dollhouse:
	return _game.kitchen.dollhouse


## Where the mould is now: she can pull that room out of the house.
func _mould() -> Vector3:
	var h := _house()
	return h.position + Dollhouse.MOULD + (h.pulled_by if h.pulled == "bathroom" else Vector3.ZERO)


# --- All the time ---------------------------------------------------------

func tick(dt: float) -> void:
	if _later != "":
		_later_in -= dt
		if _later_in <= 0.0:
			_game.hint(_later, 5.0)
			_later = ""
	if _c.place != "dollhouse":
		return
	if not is_instance_valid(pillow):
		pillow = _game._add_item("pad", _house().position + Dollhouse.PILLOW)
	_breathe(dt)
	_wipe(dt)
	for i in left_on.size():
		if left_on[i] > 0.0 and _c.act != "housewarming":
			_p.goo.near(_house().position + Dollhouse.COATED[i][0], Dollhouse.COATED[i][1], Dollhouse.COATED[i][2] * left_on[i])


## Something you notice once she has finished talking.
func tell(text: String) -> void:
	_later = text
	_later_in = 4.5


## The strongest of what stinks in the room you are in.
func smell(pos: Vector3) -> Dictionary:
	var h := _house()
	var room := h.room_at(pos)
	var out := {strength = 0.0, from = Vector3.INF}
	var add := func(what: String, at: Vector3, share := 1.0) -> void:
		var s: Array = STINK[what]
		var strong: float = s[0] * share * (1.0 - smoothstep(s[1], s[2], pos.distance_to(at)))
		if strong > out.strength:
			out.strength = strong
			out.from = at
	match room:
		"living": add.call("nails", h.position + Dollhouse.COLLECTION)
		"bathroom": add.call("mould", _mould())
		"bedroom":
			for i in left_on.size():
				if left_on[i] > 0.0:
					add.call("coat", h.position + Dollhouse.COATED[i][0], left_on[i])
	if is_instance_valid(pillow) and (pillow.holder != null or h.room_at(pillow.global_position) == room):
		add.call("pad", pillow.global_position)
	return out


## It doesn't grow, but it gets into you. A hand over your mouth and nose keeps it out.
func _breathe(dt: float) -> void:
	var before := breathed
	if _house().room_at(_p.head()) == "bathroom" and _p.head().distance_to(_mould()) < STINK.mould[2] and not _p.mouth_covered:
		breathed += dt * (1.0 - 0.7 * smoothstep(STINK.mould[1], STINK.mould[2], _p.head().distance_to(_mould())))
	else:
		breathed = maxf(0.0, breathed - dt * 0.4)
	if before < SPORES * 0.4 and breathed >= SPORES * 0.4:
		_game.hint("The mould scratches in your throat.\nCover your mouth, or get out.", 4.0)
		if not _p.voice.cry("cough"):
			_game.sfx.play("breath", _p.head(), -6.0, 1.3)
	if breathed >= SPORES:
		breathed = 0.0
		_p.needs.sick = 75.0
		_game.hint("You breathed in too much of it.\nYou are sick.", 4.0)


## `at` is the picture you are looking at, or -1. In two of them there is a shoe.
func see(at: int, dt: float) -> void:
	_stare = _stare + dt if at >= Dollhouse.FILTHY else 0.0
	if shocked or _stare < 0.9:
		return
	shocked = true
	_p.mind.hurt(SHOCK)
	_game.sfx.play("heart", _p.head(), 4.0, 0.8)
	for h in _p.hands:
		h.buzz(1.0, 0.4)
	_game.hint("That shoe is stuck there.\nIt is your size. It isn't hers.", 5.0)


# --- Your pillow ----------------------------------------------------------

func on_the_pad() -> bool:
	if not is_instance_valid(pillow) or pillow.holder != null:
		return false
	var off: Vector3 = pillow.global_position - _p.head()
	return Vector2(off.x, off.z).length() < 0.6 and absf(off.y) < 0.6


## The morning after a night in the dollhouse.
func slept() -> void:
	if _c.place != "dollhouse":
		return
	if on_the_pad():
		_p.mind.hurt(10.0)
		_later = "The pad was stuck to your cheek.\nIt smells of her ears."
	else:
		_p.health.damage(BodyHealth.Part.HEAD, 4.0, "a night without a pillow")
		_p.health.damage(BodyHealth.Part.THORAX, 6.0, "a night without a pillow")
		_p.needs.level.energy = minf(_p.needs.level.energy, 75.0)
		_later = "Your neck hurts. You slept without a pillow."
	_later_in = 4.5


# --- Housewarming ---------------------------------------------------------

func mess() -> float:
	var sum := 0.0
	for one in left_on:
		sum += one
	return sum / left_on.size()


func _show(i: int) -> void:
	var blob := _house().coat[i]
	blob.visible = left_on[i] > 0.0
	(blob.material_override as ShaderMaterial).set_shader_parameter("alone", _house().coat_looks(i, left_on[i]))


## All over your bedroom, and over you unless you got out of its way.
func run(_what: String, dt: float) -> void:
	var t := _c.time
	var pose: Dictionary = _game.window_pose()
	_f._walk(dt, 0.0)
	_f.body.ground = _f.body.ground.lerp(pose.at + ASIDE, minf(1.0, dt * 1.5))
	_f._crouch_goal = pose.crouch - 0.05  # a little higher than when she looks in
	var middle := _house().position + Vector3(0, 1.5, 0)
	if _sneeze == null:
		_sneeze = Sneeze.new(_game)
		_sneeze.face = false
		_game.add_child(_sneeze)
		for w: StaticBody3D in _c._walls:
			var off: Vector3 = w.position - _house().position - Vector3(0, 1.6, 2.25)
			if off.length() < 0.3:
				_sneeze.through.append(w.get_rid())
	var back := smoothstep(3.6, 5.9, t) * (1.0 - smoothstep(THROUGH - 0.15, THROUGH - 0.05, t))
	_f.body.look_at_point = middle + Vector3(0, 3.4 * back * Kitchen.K, 0)
	_f.body.neck_speed = 16.0 if absf(t - THROUGH) < 0.4 else 5.0
	_f.body.gape = 0.55 * back + 0.35 * smoothstep(THROUGH - 0.1, THROUGH, t) * (1.0 - smoothstep(THROUGH + 0.3, THROUGH + 0.9, t))
	if t < THROUGH:
		_sneeze.hang(1.3 * smoothstep(2.6, 5.4, t) * (1.0 - smoothstep(5.8, 6.1, t)))
	if _at(3.8, dt):
		_f.cut_in("Ah... aaah...", 2.0)
		_game.hint("Get away from the window!", 2.5)
	if _at(THROUGH - 0.65, dt):
		_game.sfx.play("sneeze", _f.body.eye(), 3.0, 0.8)
	if _at(THROUGH, dt):
		_f.cut_in("CHOO!", 1.5)
		_f.body.jolt(1, 0.8)
		_sneeze.burst(middle + Vector3(0, 1.2, 0), 0.45)
		_went = 0
	# One after the other, the far ones last.
	var since := t - THROUGH - 0.25
	while _went < left_on.size() and since > 0.09 * _went:
		left_on[_went] = 1.0
		_show(_went)
		_game.sfx.play("splat", _house().position + Dollhouse.COATED[_went][0], -4.0, randf_range(0.8, 1.2))
		_went += 1
	if _at(THROUGH + 0.35, dt) and _house().room_at(_p.head()) == "bedroom":
		_p.marks.smear("snot")
		_p.goo.splat("snot", 0.6)
		for h in _p.hands:
			h.buzz(1.0, 0.9)
	if t > THROUGH + 3.5:
		_f.say("Oops~ All over your nice room. I want it clean when I come back.", 4.5)
		_game.hint("Rub it all off with your hands\nbefore she comes back.", 6.0)
		_c._finish(-0.35, -0.1)


## Rub on a blob until it is gone.
func _wipe(dt: float) -> void:
	if mess() <= 0.0 or _c.act == "housewarming":
		return
	for h in _p.hands:
		if h.item != null:
			continue
		var work := minf(h.velocity.length(), 2.5) * dt
		var at := h.global_position
		var near := NEAR
		if _p.flat:
			work = 2.0 * dt if Input.is_key_pressed(KEY_E) else 0.0
			at = _p.global_position
			near = 1.3
		if work < 0.2 * dt:
			continue
		for i in left_on.size():
			var spot: Array = Dollhouse.COATED[i]
			if left_on[i] <= 0.0 or at.distance_to(_house().position + spot[0]) > near + (0.0 if _p.flat else spot[2] * 0.5):
				continue
			left_on[i] = maxf(0.0, left_on[i] - work / RUB)
			if left_on[i] < 0.03:
				left_on[i] = 0.0
				_game.sfx.play("squelch", at, -4.0, 1.3)
				_p.mind.hurt(0.8)
				if mess() <= 0.0:
					_game.hint("That was the last of it.", 3.0)
			_show(i)
			_p.health.use_stamina(1.5 * dt)
			h.buzz(0.2, 0.03)
			break


## She leaves, and next time she wants to see it clean.
func left() -> void:
	_due = _due or mess() > 0.0


func inspect() -> void:
	if not _due:
		return
	_due = false
	if mess() <= TOLERATED:
		for i in left_on.size():
			left_on[i] = 0.0
			_show(i)
		_c.anger = maxf(0.0, _c.anger - 0.25)
		_later = "She runs a finger along the wall.\nIt is clean enough for her."
		_game._add_item("sugar", _house().position + Vector3(1.3, 0.85, 1.2))
	else:
		_c.anger = minf(1.0, _c.anger + 0.15 + 0.3 * mess())
		_later = "It is still sticky in here.\nShe has noticed."
	_later_in = 4.5
