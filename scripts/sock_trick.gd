class_name SockTrick
extends Trick
## A sock of hers that moves. She stops what she is doing and comes to see. She may look in
## through the opening, stamp on it, tie it shut, shake you out, or simply put it on.
##
## What she does is a list of steps, see STEPS. Each step has a function that is called every
## tick and says when it is done. While she has the sock, you go where it goes: your view
## only moves with it and never turns, except once, to face the opening.

## What she can decide on, and how likely it is: when she knows you, when she takes you for
## an insect, and when she has no idea and means no harm.
const PLANS := {
	"look": {steps = ["go", "watch", "reach", "lift", "look"], chance = [3.0, 3.0, 2.0]},
	"trample": {steps = ["go", "watch", "trample"], chance = [2.0, 3.0, 0.0]},
	"knot": {steps = ["go", "watch", "reach", "knot", "tied"], chance = [1.5, 0.0, 0.0]},
	"wear": {steps = ["go", "watch", "reach", "lift", "wear", "walk", "off", "drop"], chance = [1.5, 0.0, 2.0]},
}
## And once she has looked at you, with the sock still in her hand.
const NEXT := {
	"knot": {steps = ["knot", "lower", "tied"], chance = 3.0},
	"wear": {steps = ["wear", "walk", "off", "drop"], chance = 2.5},
	"shake": {steps = ["shake", "drop"], chance = 1.5},
	"trample": {steps = ["lower", "trample"], chance = 1.0},
}
const SURE := 1.0  # this much doubt and she comes
const AGAIN := 15.0  # seconds before another movement counts
const GIVE_UP := [0.25, 0.5, 0.5]  # chance that she leaves if it lies still while she watches, as in PLANS
const STILL := 0.06  # Player.motion() below this is lying still
const TOE_ROOM := 1.5  # metres between her toes and the end of the sock, for you
const SHORT := 0.45  # how far its leg is gathered up in her hands
const MISS := 1.5  # layout units by which she can be wrong about someone who lies still
const FORCE := 130.0  # of her foot, through the cloth
const WORN_FOR := 14.0  # seconds, and then the way back
const FELT := 9.0  # metres of flailing until she feels you between her toes
const TOES := 1  # the foot she puts it on

const CURIOUS := [["Hm? Did that sock just move?", "Oh? My sock is wriggling~"], ["Ew. Is something IN my sock?", "Did that just move?!"],
	["Huh. Did my sock move?", "Is that a draught?"]]
const NOTHING := [["Hm. I'm watching you, sock.", "Maybe not. Maybe."], ["Must have been the draught.", "I'm seeing things."], ["Silly me."]]
const EMPTY := ["Huh. Nothing in here.", "Empty. Just the smell."]
const PEEKS := [["Peekaboo~", "There you are. Cosy in there?", "Of all the places to hide... you like it, don't you?"],
	["...wait.", "...that's not a bug."], ["EEK! There's a BUG in my sock!"]]
const STAMPS := [["Whoops~ Clumsy me.", "I should flatten this first.", "Hold still in there~"], ["Die, bug!", "Squish it. Squish it!"]]
const TIES := ["And a little knot. There~", "Now you're not going anywhere.", "All wrapped up. A present for me."]
const PULLS_ON := [["Move over, little one. My foot's cold.", "You wanted to be in there. So be in there."], [], ["There's my other sock~", "Brr. Cold floor. Socks."]]
const WALKS := [["I can feel you between my toes~", "Every step. Can you count them?", "Warm, isn't it?"], [], ["La la la~", "Hm, this one's lumpy."]]
const TICKLES := [["Hihi! That tickles! Do it again.", "Kick all you want~"], [], ["Ow. Is there a pebble in my sock?"]]
const SHAKES := [["Out you come~", "Let's see you run."], ["Out! OUT!"], ["Out! Out, out, out!"]]

var sock: Sock
var steps: Array = []
var time := 0.0  # in this step
var doubt := 0.0
var _game: Node3D
var _her: Friend
var _p: Player
var _hands: InHand
var _wait := 0.0
var _called := false  # she saw it move, just now
var _begun := false
var _spot := Vector3.ZERO  # where she stands for this step
var _from := Transform3D.IDENTITY
var _hand := Vector3.ZERO
var _yaw := 0.0
var _seat := Vector3.ZERO  # your eyes, in the space of the sock
var _seat_from := Vector3.ZERO
var _moved := 0.0  # how much it wriggled while she watched
var _stamps := 0
var _lump := Vector3.ZERO  # where she last saw something move
var _aim := Vector3.ZERO
var _foot := 1
var _foot_from := Vector3.ZERO
var _felt := 0.0
var _worn_for := 0.0
var _homeward := false  # to where she took it from
var _was_up := false
var _line_in := 0.0
var _said := false


func _init(game: Node3D) -> void:
	id = "sock"
	_game = game
	_her = game.friend
	_p = game.player


## 0 when she knows you, 1 when she takes you for an insect, 2 when she means no harm.
func _view() -> int:
	return 2 if not _her.hostile else 0 if _her.knows else 1


# --- Noticing -------------------------------------------------------------

func watch(her: Friend, dt: float) -> void:
	_wait -= dt
	var smells := her.kitchen.smells
	var moves := _p.motion()
	if _wait > 0.0 or not _p.active or _p.is_pinned or not smells.sock_open or moves < STILL:
		doubt = maxf(0.0, doubt - dt * 0.08)
		return
	doubt += sees(smells.sock) * (0.15 + 1.6 * moves) * float(her.traits.sight) * dt
	if doubt < SURE:
		return
	sock = smells.sock
	_called = her.perform(self)
	doubt = 0.0 if _called else SURE * 0.8


## How well she can see the lump you make in it, from 0 to 1.
func sees(one: Sock) -> float:
	if _her.away or _her.in_bed():
		return 0.0
	var eye := _her.body.eye()
	var lump := _p.global_position + Vector3(0, 0.9 * Kitchen.K / 2.85, 0)
	var to := lump - eye
	if to.length() > Friend.VIEW_RANGE or _her.body.gaze().angle_to(to) > Friend.VIEW_ANGLE:
		return 0.0
	var ray := PhysicsRayQueryParameters3D.create(eye, lump, Layers.WORLD)
	var skip: Array[RID] = []
	for w in one.walls:
		skip.append((w.get_parent() as StaticBody3D).get_rid())
	ray.exclude = skip
	if not _game.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		return 0.0
	return 1.0 - to.length() / (Friend.VIEW_RANGE * 1.2)


## Where she has caught you before she looks again, without having seen anything.
func appeal(her: Friend) -> float:
	if not _p.active:
		return 0.0
	var best := 0.0
	for one: Sock in her.kitchen.smells.socks:
		var sure := her.wits.how_sure(one.home.origin)
		if sure > best:
			best = sure
			sock = one
	return minf(1.2, best * 0.5) if best > 0.3 else 0.0


func deaf() -> bool:
	return true


## She sees you all right, but this trick decides what comes of it.
func blind() -> bool:
	return true


# --- Deciding -------------------------------------------------------------

func begin(_f: Friend) -> void:
	_hands = InHand.new(null, _game)
	steps = choose() if _called else PLANS.look.steps.duplicate()
	if not _called:
		steps.erase("watch")
	else:
		_say(CURIOUS)
	_called = false
	_moved = 0.0
	_begun = false


## The steps she takes. This is all there is to her choice.
func choose() -> Array:
	var chances := {}
	for plan: String in PLANS:
		chances[plan] = PLANS[plan].chance[_view()]
	return PLANS[_draw(chances)].steps.duplicate()


## What to do with you now that she has seen you in there.
func choose_next() -> Array:
	if not _her.hostile:
		return NEXT.shake.steps.duplicate()
	var chances := {}
	for plan: String in NEXT:
		chances[plan] = NEXT[plan].chance
	return NEXT[_draw(chances)].steps.duplicate()


func _draw(chances: Dictionary) -> String:
	var all := 0.0
	for plan: String in chances:
		all += chances[plan]
	var at := _her.rng.randf() * all
	for plan: String in chances:
		at -= chances[plan]
		if at < 0.0:
			return plan
	return chances.keys()[0]


func tick(_f: Friend, dt: float) -> bool:
	_her._grace = maxf(_her._grace, 0.5)  # her steps on the way there don't count
	if _p.health.dead and steps.size() > 0 and steps[0] != "drop":
		_follow([] if not sock.carried else ["drop"])
	if steps.is_empty():
		return true
	if not _begun:
		_begun = true
		time = 0.0
		_from = sock.global_transform
		_seat_from = _seat
		_said = false
		_start(steps[0])
	time += dt
	var now: String = steps[0]
	if sock.carried:
		_her.body.look_at_point = sock.mouth()
	if now in ["go", "watch", "reach", "trample"] and _got_out():
		return true
	if call("_" + now + "_step", dt) and not steps.is_empty() and steps[0] == now:
		steps.pop_front()
		_begun = false
	if sock.carried:
		_ride(dt)
	return steps.is_empty()


func stop(_f: Friend) -> void:
	_wait = AGAIN
	steps = []
	_p.wrapped_in = ""
	var had_you := _p.held and sock.rider
	if sock.carried:
		sock.rest()
	_her.body.grasp = null
	_her.body.grasp_close = 0.0
	_her._crouch_goal = 0.0
	sock.pressed = false
	if had_you:
		_put_you_in()
	_p.fx.set_layer("carried", 0.0)
	_p.fx.set_layer("grip", 0.0)


func _follow(next: Array) -> void:
	steps = next
	_begun = false


func _say(lines: Array) -> void:
	var mine: Array = lines[_view()]
	if not mine.is_empty():
		_her.cut_in(mine[_her.rng.randi() % mine.size()], 3.0)


func _inside() -> bool:
	return _her.kitchen.smells.sock_open and _her.kitchen.smells.sock == sock


## You are out of it and she sees you. Then she has better things to do than look at a sock.
func _got_out() -> bool:
	if _inside() or not _her.hostile or not _p.active or _her.visibility() < 0.1:
		return false
	_her.suspicion.last_known = _p.global_position
	_her.suspicion.unseen = 0.0
	_her.suspicion.value = Suspicion.HUNT_AT
	return true


# --- You, in the sock -----------------------------------------------------

## She has the sock in her hand, and so you too if you are still in it.
func _take() -> void:
	var with_you := _inside() and _p.active and not _p.health.dead
	if with_you:
		_hands.take_hold()
		_p.wrapped_in = "sock"
		_p.legs_up = 1.0
		_seat = sock.to_local(_p.head())
		_her.wits.note(sock.home.origin, 1.0)
	_her.wits.checked(sock.home.origin, with_you)
	sock.pick_up(with_you)
	sock.props = Sock.opened(0.8)


func _ride(dt: float) -> void:
	if not sock.rider or not _p.held:
		return
	var grasp: Variant = _her.body.grasp
	var close := _her.body.grasp_close
	_hands.hold(dt)  # turns you to her, and wants to hold you: she holds the sock
	_her.body.grasp = grasp
	_her.body.grasp_close = close
	_hands.put_head(sock.global_transform * _seat)


## In front of where her toes end up, looking up along the sock.
static func toe_seat() -> Vector3:
	return Vector3(Sock.toes_at() - 0.6 * TOE_ROOM, 1.0 * Kitchen.K / 2.85, 0)


## It lies on the floor again with you in it, and you can move.
func _put_you_in() -> void:
	_p.wrapped_in = ""
	if not _p.held:
		return
	_p.free_from_pin()
	if _p.health.dead:
		return
	var at := sock.home * Vector3(Sock.toes_at() - 1.2 * Kitchen.K, 0.05, 0)
	_p.global_position = at
	_p.velocity = Vector3.ZERO
	_p._set_prone(true, -sock.way())
	_p.active = true


# --- Where she stands -----------------------------------------------------

## The nearest place to stand between `near` and `far` layout units from `at`.
func _stand_by(at: Vector3, near: float, far: float) -> Vector3:
	var best := Vector3.INF
	var kitchen := _her.kitchen
	for ring in 4:
		var r := lerpf(near, far, ring / 3.0) * Kitchen.K
		for i in 24:
			var p := at * Vector3(1, 0, 1) + Vector3(0, 0, r).rotated(Vector3.UP, i * TAU / 24.0)
			if kitchen.can_stand(p) and Kitchen._between_walls(p) == Kitchen._between_walls(at) \
					and p.distance_squared_to(_her.body.ground) < best.distance_squared_to(_her.body.ground):
				best = p
	return best if best != Vector3.INF else kitchen.lookout(at)


func _walk_to(at: Vector3, near: float, far: float) -> void:
	var gap := _her._flat(at).length() / Kitchen.K
	_spot = _her.body.ground if gap > near - 0.5 and gap < far + 0.5 else _stand_by(at, near, far)
	_her._path = _hands._route(_her.body.ground, _spot) if _spot != _her.body.ground else PackedVector3Array()


## True once she stands there and faces `at`.
func _arrive(at: Vector3, speed: float, dt: float) -> bool:
	_her._walk(dt, speed * Kitchen.K)
	if not _her._path.is_empty():
		return time > 40.0
	_her._face(at, dt)
	return _her._facing(at) and _her._swing_foot < 0


# --- Steps: called every tick, true when done -------------------------------

func _start(step: String) -> void:
	match step:
		"go":
			_her._crouch_goal = 0.0
			_walk_to(sock.mouth(), 6.0, 8.4)
		"watch":
			_moved = 0.0
		"trample":
			_stamps = 2 + _her.rng.randi() % 2
			_aim = _p.global_position
			_lump = _aim
			_walk_to(_aim, 3.5, 8.2)
			_foot_from = Vector3.INF
			_say(STAMPS)
		"reach":
			_her._path.clear()
			_hand = _her.body.grip_point()
		"wear":
			_say(PULLS_ON)
			_foot_from = _her.body.feet[TOES]
		"walk":
			_worn_for = 0.0
			_homeward = false
			_felt = 0.0
			_line_in = 5.0
			_her._path.clear()
			_was_up = false
		"knot":
			_her.cut_in(TIES[_her.rng.randi() % TIES.size()], 3.5)
			_game.sfx.play("cloth", sock.mouth(), 2.0, 0.7)
		"shake":
			_say(SHAKES)


func _go_step(dt: float) -> bool:
	_her.body.look_at_point = sock.home.origin
	return _arrive(sock.mouth(), 8.0, dt)


## She stands over it and waits. If nothing stirs, she may believe it was nothing.
func _watch_step(dt: float) -> bool:
	_her._walk(dt, 0.0)
	_her.body.look_at_point = _p.global_position if _inside() else sock.home.origin
	if _inside() and _p.motion() > STILL:
		_moved += _p.motion() * dt
	if _moved > 0.06:
		return true
	if time < 3.5:
		return false
	if _her.rng.randf() < GIVE_UP[_view()]:
		_say(NOTHING)
		_follow([])
	return true


## Down on her knees, and her fingers take the edge of the opening. Your last chance to get out.
func _reach_step(dt: float) -> bool:
	_her._walk(dt, 0.0)
	_her._face(sock.mouth(), dt)
	_her.body.look_at_point = sock.mouth()
	_her._crouch_goal = 1.0
	if _her.body.crouch < 0.75 and time < 4.0:
		_hand = _her.body.grip_point()
		return false
	var to := _rim()
	_hand = _hand.move_toward(to, dt * (3.0 * Kitchen.K + _hand.distance_to(to) * 1.5))
	_her.body.grasp = _hand
	_her.body.grasp_close = smoothstep(2.0 * Kitchen.K, 0.0, _hand.distance_to(to))
	if _hand.distance_to(to) > 0.05 * Kitchen.K and time < 8.0:
		return false
	_game.sfx.play("cloth", to, 2.0, 0.8)
	return true


## The part of the edge she holds it by.
func _rim() -> Vector3:
	var k := Kitchen.K / 2.85
	return sock.global_transform * (Sock.mouth_at() + (Vector3(0.4, 0.2, 1.7) if sock.carried else Vector3(0.3, 0.6, 0.0)) * k)


func _hold_rim() -> void:
	_her.body.grasp = _rim()
	_her.body.grasp_close = 1.0


## Hanging from her fingers in front of her face, with the opening toward one of her eyes: her fringe hangs between them.
func _before_her() -> Transform3D:
	var ahead := _her._forward()
	var toes := (ahead * 0.72 + Vector3.DOWN * 0.7).normalized()
	return Sock.held(_her.body.eye() + (ahead.cross(Vector3.UP) + Vector3.UP * 1.2) * Kitchen.K + toes * 3.0 * Kitchen.K, toes, ahead * 0.7 + Vector3.UP * 0.72, SHORT)


## The way she has to turn to have room in front of her for what she holds.
static func open_way(her: Friend) -> float:
	const ENOUGH := 14.0
	const SIDE := 5.0  # as far out as the sock on her foot
	var space := her.get_world_3d().direct_space_state
	var best := her.body.yaw
	var most := -INF
	for i in 16:
		var yaw := her.body.yaw + TAU * i / 16.0
		var room := ENOUGH
		var ahead := Vector3.FORWARD.rotated(Vector3.UP, yaw)
		for high: float in [1.0, 20.0]:
			var middle := her.body.ground * Vector3(1, 0, 1) + Vector3(0, high * Kitchen.K, 0)
			for side: float in [-SIDE, 0.0, SIDE]:
				var from := middle + ahead.cross(Vector3.UP) * side * Kitchen.K
				if side != 0.0 and not space.intersect_ray(PhysicsRayQueryParameters3D.create(middle, from, Layers.WORLD)).is_empty():
					room = minf(room, 2.0)
					continue
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + ahead * ENOUGH * Kitchen.K, Layers.WORLD))
				if not hit.is_empty():
					room = minf(room, from.distance_to(hit.position) / Kitchen.K)
		var good := room - 1.2 * absf(angle_difference(yaw, her.body.yaw))
		if good > most:
			most = good
			best = yaw
	return best


## Slowly, because you turn with her. True once she faces that way.
func _turn_to(yaw: float, dt: float) -> bool:
	_her.body.yaw = rotate_toward(_her.body.yaw, yaw, InHand.TURN * dt)
	return absf(angle_difference(_her.body.yaw, yaw)) < 0.05


func _toward(at: Vector3) -> float:
	var d := _her._flat(at)
	return atan2(-d.x, -d.z)


func _glide(to: Transform3D, t: float) -> void:
	sock.global_transform = _from.interpolate_with(to, smoothstep(0.0, 1.0, t))


func _lift_step(dt: float) -> bool:
	const UP := 3.6
	if not sock.carried:
		_take()
		_from = sock.global_transform
		_seat_from = _seat
		_yaw = open_way(_her)
	_her._walk(dt, 0.0)
	var t := minf(1.0, time / UP)
	var turned := time > UP and _turn_to(_yaw, dt)
	# As fast as the sock comes up, or her hand would lose it.
	_her._crouch_goal = 1.0 - smoothstep(0.0, 1.0, t)
	_glide(_before_her(), t)
	_seat = _seat_from.lerp(toe_seat(), smoothstep(0.1, 0.7, t))
	sock.props = Sock.opened(lerpf(0.8, 1.7, t))
	_hold_rim()
	_p.fx.set_layer("carried", 0.4)
	return turned


## Her face over the opening. That is all the light there is.
func _look_step(dt: float) -> bool:
	const LONG := 4.6
	_her._walk(dt, 0.0)
	_glide(_before_her(), time / 0.3)
	sock.props = Sock.opened(lerpf(1.7, 2.2, smoothstep(0.0, 0.8, time)))
	_hold_rim()
	_p.fx.set_layer("carried", 0.15)
	_her.body.look_at_point = sock.global_transform * toe_seat()
	if not sock.rider:
		if not _said:
			_said = true
			_her.say(EMPTY[_her.rng.randi() % EMPTY.size()], 3.0)
		if time > 2.4:
			_follow(["drop"])
		return false
	_p.mind.hurt(1.2 * dt)
	if not _said and time > 0.9:
		_said = true
		_say(PEEKS)
		for h in _p.hands:
			h.buzz(0.6, 0.3)
	if time < LONG:
		return false
	if _her.hostile and not _her.knows:
		_her.knows = true
		_her.say("You're so... SMALL.", 3.0)
	_follow(choose_next())
	return false


## A thread around the opening. It works in her hand and on the floor.
func _knot_step(dt: float) -> bool:
	const LONG := 2.2
	_her._walk(dt, 0.0)
	var t := smoothstep(0.2, 1.0, time / LONG)
	sock.knot = t
	if sock.carried:
		_glide(_before_her(), 1.0)
		sock.props = Sock.opened(2.2 * (1.0 - t))
	elif not _inside():
		sock.knot = 0.0
		_follow([])  # you slipped out between her fingers
		return false
	_hold_rim()
	if time < LONG:
		return false
	_game.sfx.play("pop", sock.mouth(), -2.0, 0.6)
	return true


## Back to where it lay.
func _lower_step(dt: float) -> bool:
	const DOWN := 3.8
	_her._walk(dt, 0.0)
	if not _said:
		# First she turns back to where it lay.
		_glide(_before_her(), 1.0)
		_hold_rim()
		_said = _turn_to(_toward(sock.home * Sock.mouth_at()), dt)
		_from = sock.global_transform
		time = 0.0
		return false
	_her._crouch_goal = smoothstep(0.0, 1.0, time / DOWN)
	_glide(sock.home, time / DOWN)
	_hold_rim()
	if time < DOWN:
		return false
	var had_you := sock.rider
	sock.rest()
	_her.body.grasp = null
	if had_you:
		_put_you_in()
	return true


func _tied_step(_dt: float) -> bool:
	_her.body.grasp = null
	if not _p.health.dead:
		_game.tied_in_sock()
	return true


## Upside down, close to the floor, until you fall out.
func _shake_step(dt: float) -> bool:
	const TURNED := 1.8
	const OUT := 3.2
	_her._walk(dt, 0.0)
	_her._crouch_goal = 0.55
	var ahead := _her._forward()
	var low := _her.body.ground * Vector3(1, 0, 1) + ahead * 6.4 * Kitchen.K + Vector3(0, 0.9 * Kitchen.K, 0)
	if time > TURNED:
		low.y += 0.12 * Kitchen.K * sin(time * 16.0)
	_glide(Sock.held(low, Vector3.UP + ahead * 0.2, ahead, SHORT), time / TURNED)
	sock.props = Sock.opened(1.8)
	_hold_rim()
	_seat = _seat_from.lerp(Sock.mouth_at(), smoothstep(TURNED - 0.4, OUT, time))
	if time < OUT:
		return false
	if sock.rider:
		_let_you_fall()
	return time > OUT + 0.6


func _let_you_fall() -> void:
	_p.wrapped_in = ""
	sock.rider = false
	sock.open = false
	_p.free_from_pin()
	_p.fx.set_layer("carried", 0.0)
	if _p.health.dead:
		return
	_p.active = true
	_p.velocity = Vector3.ZERO
	_game.sfx.play("thud", _p.head(), -4.0, 1.6)
	if _her.hostile:
		_game.hint("RUN.", 2.0)
		_her.suspicion.last_known = _p.global_position


## Thrown back to where it lay. If you are in it, so are you.
func _drop_step(dt: float) -> bool:
	const FALL := 1.3
	_her._walk(dt, 0.0)
	sock.on_floor(false)
	_her._crouch_goal = 0.0
	_her.body.grasp = null
	var t := minf(1.0, time / FALL)
	_glide(sock.home, t)
	sock.global_position.y += sin(t * PI) * 1.5 * Kitchen.K
	sock.ankle = 0.0
	sock.props = Sock.opened(1.2 * (1.0 - t))
	_seat = _seat_from.lerp(toe_seat(), t)
	if t < 1.0:
		return false
	var had_you := sock.rider
	sock.rest()
	_game.sfx.play("cloth", sock.home.origin, 2.0, 0.6)
	if had_you:
		_put_you_in()
	return true


# --- Her foot on it -------------------------------------------------------

## She aims at the lump. Whoever lies still is harder to hit.
func _trample_step(dt: float) -> bool:
	const RAISE := 1.0
	const LOCK := 0.55
	const SLAM := 0.22
	const PRESS := 1.0
	if _foot_from == Vector3.INF:
		if not _arrive(_aim, 7.0, dt):
			return false
		_foot = 1 if _her._flat(_aim).dot(_her._forward().cross(Vector3.UP)) > 0.0 else 0
		_foot_from = _her.body.feet[_foot]
		time = 0.0
	_her._speed = 0.0
	_her.body.look_at_point = _aim
	var body := _her.body
	var before := time - dt
	var foot := _aim
	if time < LOCK and _inside() and _p.motion() > STILL:
		_lump = _p.global_position
		_aim = _lump
	elif before <= 0.0:
		_aim = _lump + Vector3(_her.rng.randf_range(-1.0, 1.0), 0, _her.rng.randf_range(-1.0, 1.0)) * MISS * Kitchen.K
	var goal := Footprint.landing(_her.body.ground + _her._flat(_aim).limit_length(8.5 * Kitchen.K), _her.body.yaw, _foot)
	var high := 5.0 * Kitchen.K
	if time < RAISE:
		var t := smoothstep(0.0, 1.0, time / RAISE)
		foot = _foot_from.lerp(goal, t)
		foot.y = lerpf(_foot_from.y, high, sin(t * PI / 2.0))
	elif time < RAISE + SLAM:
		foot = goal
		foot.y = high * (1.0 - pow((time - RAISE) / SLAM, 2.0))
	else:
		foot = goal * Vector3(1, 0, 1)
		if before < RAISE + SLAM:
			_foot_lands(foot)
	body.feet[_foot] = foot
	body.foot_yaw[_foot] = lerp_angle(body.foot_yaw[_foot], body.yaw, minf(1.0, dt * 8.0))
	sock.press(foot, body.foot_yaw[_foot], _p.head() if _inside() else Vector3.INF)
	if time < RAISE + SLAM + PRESS:
		return false
	_foot_from = foot
	time = 0.0
	_stamps -= 1
	if _p.is_pinned and not _p.health.dead:
		_p.free_from_pin()
	if _stamps > 0 and not _p.health.dead:
		return false
	sock.pressed = false
	_her._swing_foot = -1
	if _p.health.dead or not _inside():
		return true
	if _her.rng.randf() < 0.5:
		_her.say("Still moving? Let me see." if _her.knows else "Is it dead? ...Let me look.", 3.0)
		_follow(["go", "reach", "lift", "look"])
		return false
	_her.say("There. Nice and flat~" if _her.knows else "That should do it.", 3.0)
	return true


func _foot_lands(at: Vector3) -> void:
	_her.body.jolt(_foot, 1.0)
	_game.sfx.step(at, true, false)
	_her.stepped.emit(at, 1.0)
	if _inside() and _p.take_foot(at, _her.body.foot_yaw[_foot], FORCE, "her foot, inside her sock", _foot):
		_her.wits.note(sock.home.origin, 0.5)


# --- On her foot ----------------------------------------------------------

## The sock for the foot in it. When her heel comes up her toes stay flat, and so do you.
func _worn() -> Transform3D:
	var foot := _her.body.feet[TOES]
	var turn := Basis(Vector3.UP, _her.body.foot_yaw[TOES] + PI / 2.0)
	return Transform3D(turn, foot - turn.x * _foot_middle() + Vector3(0, 0.05, 0))


## Of her foot, along the sock.
static func _foot_middle() -> float:
	return Sock.toes_at() - TOE_ROOM - Footprint.HALF.y


## What her foot and her leg push at from inside.
func _foot_balls() -> PackedVector4Array:
	var out := PackedVector4Array()
	var k := Kitchen.K / 2.85
	var frame := _her.body.foot_frame(TOES)
	var into := sock.global_transform.affine_inverse() * Transform3D(frame.basis.orthonormalized(), frame.origin * Kitchen.K)
	for row: Vector3 in [Vector3(0.9, 0.75, 0.75), Vector3(0.62, 0.95, 0.75), Vector3(0.3, 1.2, 0.6), Vector3(0.0, 1.45, 0.45), Vector3(-0.35, 1.7, 0.3)]:
		for s: float in [-1.0, 1.0]:
			_add_ball(out, into * Vector3(s * row.z * (Footprint.HALF.x - 0.4 * k), row.y * 0.8 * k, -row.x * Footprint.HALF.y), row.y * k + 0.2)
	if sock.ankle > 0.0:
		for i in 5:
			out.append(Vector4(lerpf(Sock.mouth_at().x + 0.5, 0.0, i / 4.0), 2.0 * k, 0, 2.1 * k))
	return out


static func _add_ball(out: PackedVector4Array, at: Vector3, r: float) -> void:
	if at.x > Sock.mouth_at().x:
		out.append(Vector4(at.x, at.y, at.z, r))


## Laid out in front of her foot, and then her toes come in, until there is nowhere left to go.
func _wear_step(dt: float) -> bool:
	sock.on_floor(time > 1.8)
	const LAID := 2.2
	const ON := 5.4
	const UP := 6.8
	_her._path.clear()
	_her._speed = 0.0
	_her._crouch_goal = 0.75 if time < ON else 0.0
	_her.body.feet[TOES] = _foot_from
	var worn := _worn()
	var before := worn
	before.origin += worn.basis.x * (_foot_middle() - Sock.mouth_at().x + Footprint.HALF.y + 0.8 * Kitchen.K)
	_p.fx.set_layer("carried", 0.3)
	if time < LAID:
		_glide(before, time / LAID)
		_seat = _seat_from.lerp(toe_seat(), minf(1.0, time / LAID))
		sock.props = Sock.opened(1.8)
	else:
		var t := smoothstep(0.0, 1.0, (time - LAID) / (ON - LAID))
		sock.global_transform = before.interpolate_with(worn, t)
		sock.ankle = smoothstep(0.75, 1.0, t)
		sock.props = _foot_balls()
		if sock.rider:
			_p.fx.set_layer("grip", 0.35 * smoothstep(0.6, 1.0, t), Color(0.3, 0.06, 0.28))
	if time < ON:
		_hold_rim()
		return false
	_her.body.grasp = null
	return time > UP


## She goes about her day. You are between her toes and the end of the sock.
func _walk_step(dt: float) -> bool:
	_worn_for += dt
	if _her._path.is_empty() and not _homeward:
		_homeward = _worn_for > WORN_FOR
		_her._path = _somewhere() if not _homeward else _hands._route(_her.body.ground, _spot)
	_her._walk(dt, 6.0 * Kitchen.K)
	_her.body.look_at_point = _her.body.ground + (_her._forward() * 30.0 + Vector3(0, 14, 0)) * Kitchen.K
	sock.global_transform = _worn()
	sock.props = _foot_balls()
	var up := _her.body.step[TOES] >= 0.0
	if _was_up and not up:
		_squeeze()
	_was_up = up
	var back := _homeward and _her._path.is_empty() and _her._swing_foot < 0
	if not sock.rider:
		return back
	_p.fx.set_layer("grip", move_toward(_p.fx.narrow_of("grip"), 0.2, dt * 0.5), Color(0.3, 0.06, 0.28))
	_game.sfx.rub(0.0 if up else -6.0)
	_feels_you(dt)
	_line_in -= dt
	if _line_in <= 0.0 and _her.quiet():
		_line_in = 7.0
		_say(WALKS)
	return back


## Kicking works on someone who doesn't know that you are there. The other kind enjoys it.
func _feels_you(dt: float) -> void:
	if _felt >= FELT:
		return
	_felt += maxf(0.0, _p.hand_speed() - 0.5) * dt
	if _felt < FELT:
		return
	_say(TICKLES)
	if _her.hostile:
		_worn_for -= 6.0
	else:
		_worn_for = WORN_FOR
		_homeward = true
		_her._path = _hands._route(_her.body.ground, _spot)
		steps = ["walk", "off", "lift", "look"]


## Another place in the same room.
func _somewhere() -> PackedVector3Array:
	var here := _her.body.ground
	var near := Kitchen.SPOTS.filter(func(s: Dictionary) -> bool:
		var at: Vector3 = s.pos * Kitchen.K
		return Kitchen._between_walls(at) == Kitchen._between_walls(here) and at.distance_to(here) > 8.0 * Kitchen.K)
	if near.is_empty():
		return PackedVector3Array()
	return _her.kitchen.path(here, near[_her.rng.randi() % near.size()].pos * Kitchen.K)


## Her weight comes down on her toes. Curled up and still, you fit into the hollow under them.
func _squeeze() -> void:
	if not sock.rider or _p.health.dead:
		return
	var still := _p.hand_speed() < 0.8
	var hard := 2.5 if still else 5.5
	_p.health.damage(BodyHealth.Part.L_ARM + _her.rng.randi() % 4, hard, "her toes, inside her sock")
	_p.health.damage(BodyHealth.Part.THORAX, hard * 0.3, "her toes, inside her sock")
	_p.mind.hurt(2.0)
	_p.fx.set_layer("grip", 0.5, Color(0.3, 0.06, 0.28))
	_game.sfx.play("slap", _p.head(), -4.0, 0.5)
	for h in _p.hands:
		h.buzz(0.9, 0.25)


## Off again, forward over her toes.
func _off_step(dt: float) -> bool:
	const LONG := 3.0
	_her._walk(dt, 0.0)
	_her._crouch_goal = 0.75
	var t := smoothstep(0.0, 1.0, (time - 0.8) / (LONG - 0.8))
	var worn := _worn()
	sock.global_transform = worn
	sock.global_position += worn.basis.x * t * (_foot_middle() - Sock.mouth_at().x + Footprint.HALF.y + 0.8 * Kitchen.K)
	sock.ankle = 1.0 - smoothstep(0.0, 0.3, t)
	sock.props = _foot_balls() if t < 0.95 else Sock.opened(1.4)
	_hold_rim()
	_p.fx.set_layer("grip", 0.35 * (1.0 - t), Color(0.3, 0.06, 0.28))
	if time < LONG:
		return false
	if steps.size() > 1 and steps[1] == "drop" and _her.hostile and sock.rider and not _p.health.dead and _her.rng.randf() < 0.4:
		_her.say("You know what? You live in there now.", 3.5)
		_follow(["lift", "knot", "lower", "tied"])
		return false
	return true
