class_name ShoeTrick
extends Trick
## She picks a pair of shoes. Before she goes out, or because she has seen something small
## slip into one. You hear her coming, and there are a few seconds while she makes up her
## mind. After that she has it in her hand, feels a lump, turns it over and shakes.
##
## Like SockTrick this is a list of steps, each with a function that is called every tick
## and says when it is done. While she has the shoe your view goes where it goes and never turns.

const STEPS := ["go", "choose", "reach", "lift", "feel"]
const FOUND := ["go", "reach", "lift", "look", "turn", "back"]
const CLOSE := 32.0  # layout units from which she comes to get you out
const YOURS := 0.6  # chance that she reaches for the one you are in
const ASIDE := 3.4  # layout units: she kneels beside it, so that it comes past her head
const HEAD := 3.6  # layout units from her eyes to the middle of the shoe, at least
const FALL_FROM := 2.2  # layout units above the floor

const COMING := ["Where are my shoes...", "Shoes, shoes, shoes~", "Which ones today?"]
const CHOOSING := ["Hmm. These? Or those?", "The comfy ones, I think.", "Ugh, they really smell by now."]
const LUMP := [["Huh? There's something in there.", "...why is this one heavy?"], ["Ow. Is there a pebble in my shoe?", "Eh? What's that lump?"]]
const PEEK := [["In my SHOE? Really?", "Cosy? That's where my toes go.", "Found you~ And you smell like my foot now."], ["Eek! Something's in my shoe!"]]
const EMPTY := ["Nah. The other ones.", "These will do.", "Fine. These."]
const SHAKE := [["Out you come~", "Out. OUT. I need those."], ["Out! Shoo!"]]

var shoe: Shoe
var steps: Array = []
var time := 0.0
var done_for := false  # she has been at the shoes and can go out now
var _game: Node3D
var _her: Friend
var _p: Player
var _hands: InHand
var _found := false
var _begun := false
var _from := Transform3D.IDENTITY
var _hand := Vector3.ZERO
var _seat := Vector3.ZERO  # your eyes, in the space of the shoe
var _seat_from := Vector3.ZERO
var _grip := Vector3.ZERO  # where she holds it
var _wait := 0.0
var _front := Vector3.ZERO  # what she faces when she kneels
var _heel := 1.0  # 1 with the heel on her right, -1 on her left: whichever is less of a turn
var _yaw := 0.0
var _turned := false  # back to where it belongs


func _init(game: Node3D) -> void:
	id = "shoes"
	_game = game
	_her = game.friend
	_p = game.player


func appeal(her: Friend) -> float:
	return 0.35 if not her.kitchen.shoes.is_empty() else 0.0


func deaf() -> bool:
	return true


func blind() -> bool:
	return true


## She hunts you, and you are in one of them: then she knows how to get you out.
func watch(her: Friend, dt: float) -> void:
	_wait -= dt
	if _wait > 0.0 or not her.hostile or not _p.active or _p.is_pinned or her.suspicion.level != Suspicion.Level.HUNTING:
		return
	var in_ := her.kitchen.shoe_at(_p.global_position + Vector3(0, 0.3, 0))
	if in_ == null or her._flat(in_.global_position).length() > CLOSE * Kitchen.K:
		return
	shoe = in_
	_found = true
	if not her.perform(self):
		_found = false


func begin(her: Friend) -> void:
	_hands = InHand.new(null, _game)
	_begun = false
	_turned = false
	steps = FOUND.duplicate() if _found else STEPS.duplicate()
	if not _found:
		var yours := her.kitchen.shoe_at(_p.global_position + Vector3(0, 0.3, 0))
		shoe = yours if yours != null and her.rng.randf() < YOURS else her.kitchen.shoes[her.rng.randi() % her.kitchen.shoes.size()]
		her.say(COMING[her.rng.randi() % COMING.size()], 3.5)
	_found = false


func tick(_f: Friend, dt: float) -> bool:
	_her._grace = maxf(_her._grace, 0.5)
	if steps.is_empty():
		return true
	if _p.health.dead and not steps[0] in ["back"]:
		steps = ["back"] if shoe.carried else []
		_begun = false
		if steps.is_empty():
			return true
	if not _begun:
		_begun = true
		time = 0.0
		_from = shoe.global_transform
		_seat_from = _seat
	time += dt
	var now: String = steps[0]
	_her.body.look_at_point = shoe.to_global(shoe.mouth(0.0))
	if not shoe.carried and _ran():
		return true
	if call("_" + now + "_step", dt) and not steps.is_empty() and steps[0] == now:
		steps.pop_front()
		_begun = false
	if shoe.carried:
		_ride(dt)
	if steps.is_empty():
		done_for = _her.errand
	return steps.is_empty()


func stop(_f: Friend) -> void:
	_wait = 12.0
	steps = []
	var had_you := _p.held and shoe != null and shoe.rider
	if shoe != null and shoe.carried:
		shoe.rest()
	_her.body.grasp = null
	_her.body.grasp_close = 0.0
	_her._crouch_goal = 0.0
	_p.wrapped_in = ""
	if had_you:
		_p.free_from_pin()
		if not _p.health.dead:
			_p.global_position = shoe.to_global(shoe.seat(0.3, 0.05))
			_p.velocity = Vector3.ZERO
			_p.active = true
	_p.fx.set_layer("carried", 0.0)


## You are out in the open and she sees you. Then shoes can wait.
func _ran() -> bool:
	if not _her.hostile or not _p.active or shoe.inside(_p.global_position + Vector3(0, 0.3, 0)) >= 0.0 or _her.visibility() < 0.1:
		return false
	_her.suspicion.last_known = _p.global_position
	_her.suspicion.unseen = 0.0
	_her.suspicion.value = Suspicion.HUNT_AT
	return true


func _say(lines: Array) -> void:
	var mine: Array = lines[0 if _her.hostile and _her.knows else 1]
	_her.cut_in(mine[_her.rng.randi() % mine.size()], 3.0)


# --- You, in the shoe -----------------------------------------------------

func _ride(dt: float) -> void:
	if not shoe.rider or not _p.held:
		return
	var grasp: Variant = _her.body.grasp
	var close := _her.body.grasp_close
	_hands.hold(dt)
	_her.body.grasp = grasp
	_her.body.grasp_close = close
	# So that you look her in the eye when she looks in.
	if steps.size() > 0 and steps[0] in ["feel", "look"]:
		var to := ((_her.body.ground - _p.head()) * Vector3(1, 0, 1)).normalized()
		_p.origin.rotate_y(clampf(_p.facing().signed_angle_to(to, Vector3.UP), -0.6 * dt, 0.6 * dt))
	_hands.put_head(shoe.global_transform * _seat)


func _take() -> void:
	var along := shoe.inside(_p.global_position + Vector3(0, 0.3, 0))
	var with_you := along >= 0.0 and _p.active and not _p.health.dead
	if with_you:
		_seat = shoe.to_local(_p.head())
		_hands.take_hold()
		_p.wrapped_in = "shoe"
		_p.legs_up = 1.0
		_her.wits.note(shoe.global_position, 1.0)
	shoe.pick_up(with_you, _game._items)


func _let_you_fall() -> void:
	_p.wrapped_in = ""
	shoe.rider = false
	_p.free_from_pin()
	_p.fx.set_layer("carried", 0.0)
	if _p.health.dead:
		return
	_p.active = true
	_p.velocity = Vector3.ZERO
	_game.sfx.play("thud", _p.head(), -4.0, 1.6)
	if _her.hostile:
		_her.knows = true
		_game.hint("RUN.", 2.0)
		_her.suspicion.last_known = _p.global_position


# --- Where she holds it ---------------------------------------------------

func _hold() -> void:
	_her.body.grasp = shoe.global_transform * _grip
	_her.body.grasp_close = 1.0


## In front of her chest, on its way to her nose, with the ankle toward her eyes.
## `near` is how far she has brought it up to her face, from 0 to 1.
func _before_her(near := 0.0) -> Transform3D:
	var ahead := _her._forward()
	var right := ahead.cross(Vector3.UP) * _heel
	var up := (Vector3.UP * lerpf(0.8, 0.55, near) - ahead * lerpf(0.6, 0.85, near)).normalized()
	var turn := Basis(up.cross(right), up, right)
	# The heel, where you see out, goes before her nose.
	var mouth := _her.body.eye() + (ahead * lerpf(7.0, 3.4, near) - Vector3.UP * lerpf(6.0, 2.0, near)) * Kitchen.K
	return Transform3D(turn, mouth - turn * shoe.mouth(0.0))


## Upside down, with the heel lowest.
func _over_floor() -> Transform3D:
	var ahead := _her._forward()
	var right := ahead.cross(Vector3.UP) * _heel
	var heel := (right * 0.7 + Vector3.DOWN * 0.5).normalized()
	var up := (Vector3.DOWN - heel * Vector3.DOWN.dot(heel)).normalized()
	var turn := Basis(up.cross(heel), up, heel)
	var at := _her.body.ground * Vector3(1, 0, 1) + ahead * 8.0 * Kitchen.K
	var to := Transform3D(turn, at)
	to.origin.y = FALL_FROM * Kitchen.K - (turn * shoe.mouth()).y
	return to


func _glide(to: Transform3D, t: float) -> void:
	var now := _from.interpolate_with(to, smoothstep(0.0, 1.0, t))
	# Around her head, not through it.
	var gap := now * (Vector3(0, 1.0, 0) * Kitchen.K) - _her.body.eye()
	shoe.move_to(now.translated(gap.normalized() * maxf(0.0, HEAD * Kitchen.K - gap.length())))


# --- Steps: called every tick, true when done -------------------------------

func _go_step(dt: float) -> bool:
	if time <= dt * 1.5:
		_her._crouch_goal = 0.0
		var spot := _hands._beside(shoe.global_position)
		var way := ((shoe.global_position - spot) * Vector3(1, 0, 1)).normalized()
		var left := Vector3.UP.cross(way) * ASIDE * Kitchen.K
		_front = shoe.global_position
		if _her.kitchen.can_stand(spot + left):
			spot += left
			_front += left
		_her._path = _hands._route(_her.body.ground, spot)
	_her._walk(dt, 8.0 * Kitchen.K)
	if not _her._path.is_empty():
		return time > 40.0
	_her._face(_front, dt)
	return _her._facing(_front) and _her._swing_foot < 0


## Your last quiet seconds.
func _choose_step(dt: float) -> bool:
	_her._walk(dt, 0.0)
	if time - dt <= 0.0:
		_her.say(CHOOSING[_her.rng.randi() % CHOOSING.size()], 3.0)
		_game.sfx.play("cloth", shoe.global_position, -2.0, 0.7)
	_her.body.look_at_point = shoe.global_position + _her._forward().cross(Vector3.UP) * sin(time * 1.8) * 4.0 * Kitchen.K
	return time > 3.5


func _reach_step(dt: float) -> bool:
	_her._walk(dt, 0.0)
	_her._face(_front, dt)
	_her._crouch_goal = 1.0
	if time - dt <= 0.0:
		_hand = _her.body.grip_point()
	if _her.body.crouch < 0.75 and time < 4.0:
		_hand = _her.body.grip_point()
		return false
	# By the side that is nearer to her hand.
	if time < 4.0 or _grip == Vector3.ZERO:
		var best := INF
		for side: float in [-1.0, 1.0]:
			var at := Vector3(side * (1.65 if shoe.kind == "boot" else 1.35), 1.2, 0.8) * Kitchen.K
			var far := shoe.to_global(at).distance_to(_hand)
			if far < best - 0.3:
				best = far
				_grip = at
	var to := shoe.global_transform * _grip
	_hand = _hand.move_toward(to, dt * (3.0 * Kitchen.K + _hand.distance_to(to) * 1.5))
	_her.body.grasp = _hand
	_her.body.grasp_close = smoothstep(2.0 * Kitchen.K, 0.0, _hand.distance_to(to))
	if _hand.distance_to(to) > 0.05 * Kitchen.K and time < 9.0:
		return false
	_game.sfx.play("cloth", to, 2.0, 0.6)
	return true


## Off the shelf toward her first, then up.
func _lift_step(dt: float) -> bool:
	const OUT := 1.4
	const UP := 5.4
	_her._walk(dt, 0.0)
	if not shoe.carried:
		_take()
		_seat_from = _seat
		_yaw = SockTrick.open_way(_her)
		_heel = 1.0 if shoe.global_basis.z.dot(_her._forward().cross(Vector3.UP)) > -0.1 else -1.0
	if time < OUT:
		var away := (_her.body.ground - shoe._world_home().origin) * Vector3(1, 0, 1)
		var to := _from
		to.origin += away.limit_length(2.2 * Kitchen.K) + Vector3(0, 0.25 * Kitchen.K, 0)
		_glide(to, time / OUT)
		_turned = false
	else:
		if time - dt < OUT:
			_from = shoe.global_transform
		_her._crouch_goal = 1.0 - smoothstep(OUT, UP - 1.0, time)
		var was := _her.body.yaw
		_turned = _turn_to(_yaw, dt)
		# It starts from beside her, also while she turns. Otherwise it could swing the other way halfway.
		var swing := Transform3D(Basis(Vector3.UP, angle_difference(was, _her.body.yaw)), Vector3.ZERO)
		var middle := Transform3D(Basis.IDENTITY, _her.body.ground)
		_from = middle * swing * middle.affine_inverse() * _from
		_glide(_before_her(), (time - OUT) / (UP - OUT))
	_seat = _seat_from.lerp(shoe.seat(0.72), smoothstep(0.2, 1.4, time))
	_hold()
	_p.fx.set_layer("carried", 0.4 if shoe.rider else 0.0)
	if time < UP or not _turned:
		return false
	_turned = false
	return true


## Slowly, because you turn with her. True once she faces that way.
func _turn_to(yaw: float, dt: float) -> bool:
	_her.body.yaw = rotate_toward(_her.body.yaw, yaw, InHand.TURN * dt)
	return absf(angle_difference(_her.body.yaw, yaw)) < 0.05


## Is there something in it?
func _feel_step(dt: float) -> bool:
	_her._walk(dt, 0.0)
	var to := _before_her()
	to.origin.y += 0.12 * Kitchen.K * sin(time * 9.0) * smoothstep(0.6, 1.0, time) * smoothstep(2.2, 1.8, time)
	_glide(to, minf(1.0, time / 0.3))
	_hold()
	if time - dt <= 0.7 and time > 0.7:
		_game.sfx.play("cloth", shoe.global_position, 1.0, 0.5)
		if shoe.rider:
			_say(LUMP)
			for h in _p.hands:
				h.buzz(0.7, 0.4)
		else:
			_her.say(EMPTY[_her.rng.randi() % EMPTY.size()], 3.0)
	if time < 2.8:
		return false
	steps = ["feel", "look", "turn", "back"] if shoe.rider else ["feel", "back"]
	return true


## Her eye over the ankle. There is no other way out.
func _look_step(dt: float) -> bool:
	_her._walk(dt, 0.0)
	_glide(_before_her(1.0), time / 1.4)
	# It tips toward her, and you slide back to the heel, right under her eyes.
	_seat = _seat_from.lerp(shoe.seat(0.24, 0.55), smoothstep(0.0, 1.4, time))
	_hold()
	_her.body.look_at_point = shoe.global_transform * _seat
	if not shoe.rider:
		return true
	_p.mind.hurt(1.0 * dt)
	if time - dt <= 1.5 and time > 1.5:
		_say(PEEK)
		for h in _p.hands:
			h.buzz(0.6, 0.3)
	return time > 4.0


## Upside down and shaken until you fall out.
func _turn_step(dt: float) -> bool:
	const TURNED := 2.2
	const OUT := 3.8
	_her._walk(dt, 0.0)
	_her._crouch_goal = 0.45 * smoothstep(0.8, TURNED, time)
	if time - dt <= 0.0:
		_say(SHAKE)
	var to := _over_floor()
	if time > TURNED:
		to.origin.y += 0.25 * Kitchen.K * sin(time * 17.0)
		if fmod(time, 0.37) < dt:
			_game.sfx.play("cloth", shoe.global_position, 1.0, 0.6)
			for h in _p.hands:
				h.buzz(0.8, 0.12)
	_glide(to, minf(1.0, time / TURNED))
	if time < TURNED:
		# Round her head, not through it.
		shoe.move_to(shoe.global_transform.translated(_her._forward() * sin(time / TURNED * PI) * 2.5 * Kitchen.K))
	_hold()
	# Along the insole to the heel, and out at the ankle.
	var slid := smoothstep(TURNED - 0.5, OUT - 0.5, time)
	_seat = _seat_from.lerp(shoe.seat(0.22), slid).lerp(shoe.mouth(0.5), smoothstep(OUT - 0.6, OUT, time))
	if time < OUT:
		return false
	if time - dt < OUT:
		shoe.spill()
		if shoe.rider:
			_let_you_fall()
	return time > OUT + 0.5


func _back_step(dt: float) -> bool:
	const LONG := 3.4
	_her._walk(dt, 0.0)
	if not _turned:
		var way := _her._flat(_front)
		_turned = _turn_to(atan2(-way.x, -way.z), dt)
		_glide(_before_her(), minf(1.0, time / 0.8))
		_hold()
		_her._crouch_goal = 0.0
		if _turned:
			time = 0.0
			_from = shoe.global_transform
		return false
	_her._crouch_goal = smoothstep(0.0, 1.0, time / LONG)
	var home := shoe._world_home()
	var before := home
	before.origin += ((_her.body.ground - home.origin) * Vector3(1, 0, 1)).limit_length(2.2 * Kitchen.K) + Vector3(0, 0.25 * Kitchen.K, 0)
	if time < LONG * 0.65:
		_glide(before, time / (LONG * 0.65))
	else:
		if time - dt < LONG * 0.65:
			_from = shoe.global_transform
		_glide(home, (time - LONG * 0.65) / (LONG * 0.35))
	_hold()
	if time < LONG:
		return false
	shoe.rest()
	_her.body.grasp = null
	_her._crouch_goal = 0.0
	return true
