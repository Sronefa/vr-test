class_name CarTrick
extends Trick
## A toy car drives through her house. She blocks a fast one with her feet, and after enough
## misses she gets down and uses both hands. A slow one she treads on or picks up. Whoever
## sits in it is shaken out into her palm, or rolled about first: she plays rough.
##
## What she does is a list of steps. Each has a function that is called every tick and says
## when it is done, as in sock_trick.gd. While she has the car, you go where it goes.

const PLANS := {  # what she can decide on once she stands over it
	"pick": ["reach", "lift", "look", "away", "shake", "palm", "take"],
	"wait": ["wait", "reach", "lift", "look", "away", "shake", "palm", "take"],  # it lies on its side
	"play": ["reach", "roll", "over", "smash", "go"],
	"set": ["reach", "roll", "over", "set"],  # she means no harm
	"trample": ["trample"],
	"kick": ["kick"],
	"leave": ["leave"],
}
const SURE := 1.0  # this much doubt and she comes
const AGAIN := 14.0  # seconds before the next car counts
const FAST := 11.0  # metres a second: too quick for the sole of a foot
const PATIENCE := 3  # misses until she gets down on the floor
const HUNTS := 11.0  # layout units a second
const NEAR := Vector2(6.4, 8.2)  # layout units from her to a car on the floor
const HOLD := 0.48  # how far her fingers close on something as wide as a car
const FORCE := 150.0
const STUCK_FOR := 5  # steps with it under her sole
const TOYS := 30.0  # metres a second when she lets go of it

const SEEN := [["Ooh, a little car! And guess who's driving~", "You found my old car? CUTE.", "Where do you think you're going?"],
	["Did that car just move by itself?!", "What is THAT?"], ["Hm? I must have wound that up.", "Oh! My old toy car!"]]
const MISSED := ["Hey! Hold still!", "Fast little thing, aren't you?", "Tch. Missed.", "You drive like a maniac~"]
const DOWN := ["Fine. Then I'll use my hands.", "Come here. Come to me."]
const STOPPED := ["BONK~", "End of the road.", "Watch where you're going~"]
const WAITING := ["Knock knock~ Come out, or I'll shake you out.", "All upside down. Are you stuck in there?"]
const PEEKS := [["There you are. All buckled up? No? Silly.", "Hello, driver~", "Look at your face. So small behind that glass.", "It has a tiny driver! Out you come."],
	["...wait. That's not a doll."], ["Aww, there's even a little driver in it."]]
const VROOM := [["Vrrrrm~ Again!", "Faster, faster!", "Don't be sick in there~"], ["Vrrrm. Vrrrm."], ["Vrrrm~ Beep beep!", "Hihi, like when I was little."]]
const CLIMBS := ["Up the mountain~", "All the way up to my elbow.", "Can you see my face from there?"]
const SMASHES := ["And now... CRASH!", "Let's see how safe it is.", "Ready? Hold on tight~"]
const SHAKES := ["Everybody out~", "Out you come!", "Last stop."]
const PALMS := ["There. Much better than a car, isn't it?", "Got you. No more driving for you.", "Did you really think you could outrun ME?"]
const STAMPS := [["Whoops~ Traffic accident.", "Crunch~", "Let me fold that for you."], ["Die, whatever you are!"]]
const KICKS := ["Out of the way.", "Who left that here?", "Shoo."]
const EMPTY := ["Empty? Then who... oh, you're CLEVER.", "Nobody in there. So where are you?"]
const STICKS := ["Ow. What did I step in?", "There's something under my foot."]
const LEAVES := [["Hm. That wasn't here before."], ["Just a toy."], ["I should tidy up some day.", "I had one like that~"]]

var car: Car
var steps: Array = []
var time := 0.0  # in this step
var doubt := 0.0
var dodges := 0
var low := false  # she is down on the floor for you
var sure := false  # she knows that you are in it
var asked := ""  # the plan from the action list
var _game: Node3D
var _her: Friend
var _p: Player
var _cars: Cars
var _hands: InHand
var _wait := 0.0
var _begun := false
var _done := false  # she has you: nothing to clean up
var _from := Transform3D.IDENTITY
var _hand := Vector3.ZERO
var _said := false
var _foot := -1  # the one she uses on you now, or -1
var _foot_time := 0.0
var _foot_from := Vector3.ZERO
var _foot_to := Vector3.ZERO
var _foot_way := 0.0
var _foot_kind := ""  # "block" or "tread"
var _blocked := false
var _cool := 0.0
var _still := 0.0
var _unseen := 0.0
var _repath := 0.0
var _fall_from := Vector3.ZERO
var _middle := Vector3.ZERO
var _wide := 0.0
var _way := Vector3.ZERO
var _count := 0
var _on_sole := Transform3D.IDENTITY
var _turn := 0.0
var _near := 0.0  # metres from her eye to your window
var _fastest := 0.0
var _crashes := 0
var _new := 0.0
var _decoys := 0
var _eye_at := Vector3.ZERO
var _wall: StaticBody3D


func _init(game: Node3D) -> void:
	id = "car"
	_game = game
	_her = game.friend
	_p = game.player
	_cars = game.cars
	for c in _cars.all:
		c.crashed.connect(_heard_crash.bind(c))
	_wall = StaticBody3D.new()
	_wall.collision_layer = 0
	_wall.collision_mask = 0
	var s := CollisionShape3D.new()
	s.shape = BoxShape3D.new()
	(s.shape as BoxShape3D).size = Vector3(1.3, 1.0, 5.6) * Kitchen.K
	s.position.y = 0.5 * Kitchen.K
	_wall.add_child(s)
	_cars.add_child(_wall)


## 0 when she knows you, 1 when she takes you for an insect, 2 when she means no harm.
func _view() -> int:
	return 2 if not _her.hostile else 0 if _her.knows else 1


func deaf() -> bool:
	return true


func blind() -> bool:
	return true


# --- Noticing -------------------------------------------------------------

func watch(her: Friend, dt: float) -> void:
	_wait -= dt
	if _wait > 0.0 or _p.floored > 0.0 or _p.is_pinned or her.body.sit > 0.1:
		return
	var most := 0.0
	for c in _cars.all:
		if not _out_there(c):
			continue
		var shown := sees(c)
		if shown <= 0.0:
			continue
		var chased := c.driven() and her._since_hunt < 5.0
		if c.speed() < 0.8 and not (c.lights and c.charge > 0.0) and not chased:
			_notice_parked(c, shown, dt)
			continue
		var by := shown * (0.35 + 0.16 * c.speed() + 0.5 * float(c.lights) + 2.0 * float(chased)) * float(her.traits.sight)
		if by > most:
			most = by
			car = c
	if most == 0.0:
		doubt = maxf(0.0, doubt - dt * 0.1)
		return
	doubt += most * dt
	if doubt >= SURE:
		doubt = 0.0
		sure = car.driven()
		come(car, ["chase"])


## Something that wasn't there the last time.
func _notice_parked(c: Car, shown: float, dt: float) -> void:
	if c.parked_at.distance_to(c.global_position) < 4.0 or _her.state != Friend.State.ROUTINE:
		return
	_new += shown * dt * 0.7
	if _new < 1.0:
		return
	_new = 0.0
	sure = false
	come(c, ["go"])


func _out_there(c: Car) -> bool:
	return not c.gone and not c.held and not _cars.garage.holds(c.global_position) and not Kitchen.in_hole(c.global_position)


## How well she can see that car, from 0 to 1.
func sees(c: Car) -> float:
	if _her.away or _her.in_bed():
		return 0.0
	var eye := _her.body.eye()
	var at := c.global_position + Vector3(0, 0.9, 0)
	var to := at - eye
	if to.length() > Friend.VIEW_RANGE or _her.body.gaze().angle_to(to) > Friend.VIEW_ANGLE:
		return 0.0
	var ray := PhysicsRayQueryParameters3D.create(eye, at, Layers.WORLD, [c.get_rid()])
	if not _game.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		return 0.0
	return 1.0 - to.length() / (Friend.VIEW_RANGE * 1.2)


## Whether she would see you behind the glass from where she is.
func shows_you() -> bool:
	if car == null or not car.driven():
		return false
	return car.place == "front" or car.cockpit.curtains < 0.5


## She drops what she is doing for it.
func come(c: Car, plan: Array) -> bool:
	car = c
	steps = plan
	return _her.perform(self)


func _heard_crash(at: Vector3, hard: float, c: Car) -> void:
	if steps.has("chase") and c == car and _foot_kind == "block" and at.distance_to(_her.body.feet[_foot]) < 4.0 * Kitchen.K:
		_blocked = true
	if hard < Car.HURTS or _wait > 0.0 or _her.trick != null or not _out_there(c) or _p.floored > 0.0 or _p.is_pinned:
		return
	if _her._flat(at).length() > 90.0 * Kitchen.K * float(_her.traits.hearing) or not _her.enabled:
		return
	sure = false
	come(c, ["go"])


# --- Deciding -------------------------------------------------------------

func begin(_f: Friend) -> void:
	_hands = InHand.new(null, _game)
	_begun = false
	_done = false
	dodges = 0
	_crashes = 0
	low = false
	_foot = -1
	_foot_kind = ""
	if asked == "" and steps == ["chase"]:
		_say(SEEN)


## What to do with it, now that she stands there. This is all there is to her choice.
func choose() -> Array:
	var chances := {}
	var you := car.driven() and (sure or shows_you())
	if asked != "":
		var plan := asked
		asked = ""
		return PLANS[plan].duplicate()
	if not _her.hostile:
		chances = {"set": 2.0, "leave": 1.5, "kick": 0.0 if you else 1.0}
	elif you and car.tipped():
		return PLANS.wait.duplicate()
	elif you:
		chances = {"pick": 3.0 + 3.0 * _crashes, "play": 2.0 if _crashes == 0 else 0.0, "trample": 1.5} if _her.knows else {"pick": 1.0, "play": 1.0, "trample": 3.0}
	else:
		chances = {"kick": 3.0, "leave": 1.0, "trample": 0.5}
	return PLANS[_draw(chances)].duplicate()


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
	_her._grace = maxf(_her._grace, 0.5)  # she wants the car, and you whole
	if car == null or car.gone or _p.health.dead and not car.held:
		return true
	if _p.health.dead:
		_follow(["set"] if steps[0] != "set" else steps)
	if steps.is_empty():
		return true
	if not _begun:
		_begun = true
		time = 0.0
		_from = car.global_transform
		_said = false
		_start(steps[0])
	time += dt
	_her.body.spares = _p.camera
	var now: String = steps[0]
	if now in ["go", "wait", "trample", "reach", "chase", "kick"] and _got_out():
		return true
	if call("_" + now + "_step", dt) and not steps.is_empty() and steps[0] == now:
		steps.pop_front()
		_begun = false
	return steps.is_empty()


func stop(_f: Friend) -> void:
	_wait = AGAIN
	steps = []
	_wall.collision_layer = 0
	var b := _her.body
	b.plant[0] = null
	b.grasp_above = false
	b.brush_hair = false
	if car != null:
		car.shifted = null
		if car.held:
			_let_go()
		car.parked_at = car.global_position
	if _done:
		return
	b.spares = null
	b.grasp = null
	b.grasp_close = 0.0
	b.grasp_yaw = 0.0
	b.fist_at[0] = null
	_her._crouch_goal = 0.0
	if _p.held:
		_p.free_from_pin()
		_p.active = not _p.health.dead
	_p.fx.set_layer("carried", 0.0)
	_p.fx.set_layer("grip", 0.0)


func _follow(next: Array) -> void:
	steps = next
	_begun = false


func _say(lines: Array) -> void:
	var mine: Array = lines
	if lines[0] is Array:
		mine = lines[mini(_view(), lines.size() - 1)]
	if not mine.is_empty():
		_her.cut_in(mine[_her.rng.randi() % mine.size()], 3.0)


## You have left it, and she sees you. That is better than any car.
func _got_out() -> bool:
	if car.driven() or not _her.hostile or not _p.active or _p.held or _her.visibility() < 0.05:
		return false
	if not sure and not car.on:
		return false
	_her.suspicion.last_known = _p.global_position
	_her.suspicion.unseen = 0.0
	_her.suspicion.value = Suspicion.HUNT_AT
	return true


# --- The car in her hand --------------------------------------------------

func _take_car() -> void:
	car.held = true
	car.freeze = true
	car.on = false
	car.throttle = 0.0
	car.drop_jam()
	car.linear_velocity = Vector3.ZERO
	car.collision_layer = 0
	if car.propped:
		car.propped = false
		_cars._show_prop(car)
	if not _cars.link.is_empty() and (_cars.link.car == car or _cars.link.to is Car and _cars.link.to == car):
		_cars.drop_link()


## It falls from where it is, `at` that speed.
func _let_go(at := Vector3.ZERO) -> void:
	car.held = false
	car.collision_layer = Layers.WORLD
	car.freeze = false
	car.sleeping = false
	car.linear_velocity = at
	car.angular_velocity = Vector3.ZERO
	car._still = 0.0


## There from one tick to the next, and you with it.
func _carry(to: Transform3D) -> void:
	car.global_transform = to
	if car.driven():
		if car.shifted != null:
			_p.sit_at(to * (car.shifted as Vector3))
			return
		_p.sit_at(to * car.eye() if car.upright() > Car.TIPPED else to * Vector3(0, car.model.size().size.y * 0.5, car.eye().z))


func _glide(to: Transform3D, t: float) -> void:
	var s := smoothstep(0.0, 1.0, t)
	_carry(Transform3D(Basis(_from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), s)), _from.origin.lerp(to.origin, s)))


## Where she takes it: at the end where you don't sit, so that you see her and not her thumb.
func _hold_at() -> Vector3:
	var box := car.model.size()
	var z := minf(car.eye().z + 2.9, box.end.z - 0.25) if car.eye().z < 0.7 else -1.3
	return Vector3(0, box.size.y * 0.4 * (1.0 - 0.7 * car.model.crush), z)


## Her fingers on both sides of it.
func _hold_car(close := HOLD) -> void:
	var b := _her.body
	b.grasp = car.to_global(_hold_at())
	b.grasp_close = close
	b.grasp_yaw = _across()


## How far her hand has to turn to have it between her thumb and her fingers.
func _across() -> float:
	return wrapf(car.yaw() - _her.body.yaw - PI / 2.0, -PI / 2.0, PI / 2.0)


## The side of the car where you sit: -1 left, 1 right.
func _your_side() -> float:
	return signf(car.eye().x) if absf(car.eye().x) > 0.1 else -1.0


## Close in front of one of her eyes, with your window toward it.
func _at_her_eye(gap := 1.5) -> Transform3D:
	var ahead := _her._forward()
	var turn := Basis(Vector3.UP, _her.body.yaw - _your_side() * PI / 2.0)
	var seat := car.eye()
	return Transform3D(turn, _eye_at + ahead * gap - turn * Vector3(_your_side() * 0.95, seat.y + 0.05, seat.z))


func _her_eye() -> Vector3:
	var b := _her.body
	return b.rig.eye(1) * Kitchen.K if b.rig != null and b.rig.has_eyes() else b.eye()


# --- Where she stands -----------------------------------------------------

func _stand_by(at: Vector3) -> Vector3:
	var best := Vector3.INF
	var kitchen := _her.kitchen
	for ring in 4:
		var r := lerpf(NEAR.x, NEAR.y, ring / 3.0) * Kitchen.K
		for i in 24:
			var p := at * Vector3(1, 0, 1) + Vector3(0, 0, r).rotated(Vector3.UP, i * TAU / 24.0)
			if kitchen.can_stand(p) and Kitchen._between_walls(p) == Kitchen._between_walls(at) \
					and p.distance_squared_to(_her.body.ground) < best.distance_squared_to(_her.body.ground):
				best = p
	return best if best != Vector3.INF else kitchen.lookout(at)


func _walk_to(at: Vector3) -> void:
	var gap := _her._flat(at).length() / Kitchen.K
	var spot := _her.body.ground if gap > NEAR.x - 0.6 and gap < NEAR.y + 0.4 else _stand_by(at)
	_her._path = _hands._route(_her.body.ground, spot) if spot != _her.body.ground else PackedVector3Array()


## True once she stands there and faces it.
func _arrive(at: Vector3, speed: float, dt: float) -> bool:
	_her._walk(dt, speed * Kitchen.K)
	if not _her._path.is_empty():
		return time > 45.0
	_her._face(at, dt)
	return _her._facing(at) and _her._swing_foot < 0


# --- Steps: called every tick, true when done -------------------------------

func _start(step: String) -> void:
	match step:
		"go":
			_her._crouch_goal = 0.0
			_repath = 0.0
		"chase":
			_still = 0.0
			_unseen = 0.0
			_blocked = false
			_cool = 0.0
			_repath = 0.0
		"reach":
			_her._path.clear()
			_hand = _her.body.grip_point()
		"wait":
			_say(WAITING)
		"lift":
			_take_car()
			_from = car.global_transform
			_eye_at = Vector3.INF
			_turn = SockTrick.open_way(_her)
		"shake":
			_her.body.brush_hair = false
			_say(SHAKES)
		"palm":
			_say(PALMS)
		"trample":
			_foot = -1
			_say(STAMPS)
			_walk_to(car.global_position)
		"kick":
			_foot = -1
			_say(KICKS)
			_walk_to(car.global_position)
		"leave":
			_say(LEAVES)
		"stuck":
			_count = 0
			_her._path = _somewhere()
			_say(STICKS)
		"roll":
			_take_car()
			_plan_strokes()
			_count = 0
			_say(VROOM)
		"over":
			_say(CLIMBS)
		"smash":
			_say(SMASHES)


func _go_step(dt: float) -> bool:
	_her.body.look_at_point = car.global_position
	if car.speed() > 4.0 and _her.body.crouch < 0.1 and asked == "":
		_follow(["chase"])
		return false
	_repath -= dt
	if _repath <= 0.0 and _her.body.crouch < 0.1:
		_repath = 1.0
		_walk_to(car.global_position)
	if _her.body.crouch > 0.1 or not _arrive(car.global_position, 8.0, dt) or time < 0.5:
		return false
	if not _out_there(car):
		_follow([])
		return false
	if car.jammed != null or not car.driven() and sure and _her.hostile:
		_decoyed()
	_follow(choose())
	return false


## Nobody is in it. The second time she knows what that means.
func _decoyed() -> void:
	_decoys += 1
	sure = false
	_say(EMPTY)
	if _decoys > 1:
		_her.suspicion.last_known = _p.global_position + Vector3(_her.rng.randf_range(-20, 20), 0, _her.rng.randf_range(-20, 20))
		_her.suspicion.persistent = true
		_her.suspicion.value = Suspicion.SEARCH_AT + 15.0


func _leave_step(dt: float) -> bool:
	_her._walk(dt, 0.0)
	_her.body.look_at_point = car.global_position
	return time > 2.6


# --- The chase ------------------------------------------------------------

func _chase_step(dt: float) -> bool:
	var at := car.global_position
	var v := car.linear_velocity * Vector3(1, 0, 1)
	var fast := v.length() > FAST
	_her.body.look_at_point = at
	_cool -= dt
	if car.driven():
		sure = true
	if not _out_there(car):
		_say(["Hey! Come back here!", "In there? Really?"])
		if car.driven():
			_game.nest.add("seen", 0.7)
		_follow([])
		return false
	_unseen = 0.0 if sees(car) > 0.0 else _unseen + dt
	_still = 0.0 if v.length() > 1.0 else _still + dt
	if _unseen > 5.0:
		_her.suspicion.last_known = at
		_her.suspicion.persistent = true
		_her.suspicion.value = Suspicion.SEARCH_AT + 15.0
		_follow([])
		return false
	if _foot >= 0:
		_use_foot(dt)
		return false
	if _still > 1.0 and not low:
		_follow(["go"])
		return false
	if low:
		_on_the_floor(dt, at, v)
		return false
	if dodges >= PATIENCE and _her._flat(at).length() < 45.0 * Kitchen.K and _her._swing_foot < 0:
		low = true
		_unseen = 0.0
		_her._path.clear()
		_her._crouch_goal = 1.0
		_hand = Vector3.INF
		_say(DOWN)
		return false
	_repath -= dt
	if _repath <= 0.0:
		_repath = 0.3
		# Where you will be, not where you are.
		_her._path = _her.kitchen.path(_her.body.ground, _her.kitchen.lookout(at + v * clampf(_her._flat(at).length() / (HUNTS * Kitchen.K), 0.0, 1.2)))
	var gap := _her._flat(at).length() / Kitchen.K
	if _cool <= 0.0 and _her._swing_foot < 0 and not _her.kitchen.is_covered(at):
		if fast:
			var to := at + v * 0.62 + v.normalized() * 2.0
			var off := _her._flat(to).length() / Kitchen.K
			if off < 8.4 and off > 1.0 and gap > 2.0:
				_start_foot("block", to)
				return false
		elif gap < 8.6:
			_start_foot("tread", at)
			return false
	_her._walk(dt, 0.0 if gap < 3.0 else HUNTS * Kitchen.K)
	return false


func _start_foot(kind: String, to: Vector3) -> void:
	_foot_kind = kind
	_foot = 1 if _her._flat(to).dot(_her._forward().cross(Vector3.UP)) > 0.0 else 0
	_foot_time = 0.0
	_foot_from = _her.body.feet[_foot]
	_foot_to = to * Vector3(1, 0, 1)
	_foot_way = _her.body.foot_yaw[_foot]
	_blocked = false
	_fastest = 0.0
	_her._path.clear()
	_her._speed = 0.0
	if kind == "block":
		# Across your way, like a gate.
		var v := car.linear_velocity
		var across := atan2(-v.z, v.x)
		var turn := wrapf(across - _her.body.yaw, -PI / 2.0, PI / 2.0)
		_foot_way = _her.body.yaw + clampf(turn, -0.9, 0.9)
	else:
		_say(STAMPS)


## A foot in front of the car, or on it.
func _use_foot(dt: float) -> void:
	var tread := _foot_kind == "tread"
	var up := 0.75 if tread else 0.40
	var down := 0.20 if tread else 0.10
	var rest := 0.7 if tread else 1.1
	var high := (6.0 if tread else 2.6) * Kitchen.K
	var before := _foot_time
	_foot_time += dt
	_her._speed = 0.0
	var b := _her.body
	if tread and _foot_time < 0.45:
		_her._face(car.global_position, dt)
		var soon := car.global_position + car.linear_velocity * (up + down - _foot_time)
		_foot_to = (b.ground + _her._flat(soon).limit_length(9.0 * Kitchen.K)) * Vector3(1, 0, 1)
		_foot_way = b.yaw
	var foot := _foot_to
	if _foot_time < up:
		var t := smoothstep(0.0, 1.0, _foot_time / up)
		foot = _foot_from.lerp(_foot_to, t)
		foot.y = high * sin(t * PI / 2.0)
	elif _foot_time < up + down:
		foot.y = high * (1.0 - pow((_foot_time - up) / down, 2.0))
	b.feet[_foot] = foot
	b.foot_yaw[_foot] = lerp_angle(b.foot_yaw[_foot], _foot_way, minf(1.0, dt * 10.0))
	if before < up + down and _foot_time >= up + down:
		b.jolt(_foot, 1.0 if tread else 0.5)
		_game.sfx.step(foot, tread, false)
		_her.stepped.emit(foot, 1.0 if tread else 0.6)
		if _under(foot, _foot_way):
			_foot = -1
			_foot_from = foot
			_crush(foot)
			return
	if not tread and _foot_time > up:
		_stopped_at(foot)
	if _foot_time < up + down + rest:
		return
	_foot = -1
	_cool = 0.8
	if _blocked or not tread and car.speed() < 4.0:
		_say(STOPPED)
		_follow(["go"])
		return
	dodges += 1
	var luck := _her.rng.randf()
	if car.driven() and car.place == "front" and luck < 0.4:
		_wet(luck < 0.07)
	elif _her.quiet(0.2):
		_say(MISSED)


## All over your windscreen. What comes out of her nose sticks far longer than spit.
func _wet(sneeze: bool) -> void:
	var from := _her.body.mouth().origin
	var target := car
	_her.cut_in("AH... CHOO! ...Oops." if sneeze else ["Ptoo! Try driving like THAT.", "Ptoo~"][_her.rng.randi() % 2], 2.0)
	_game.sfx.play("sneeze" if sneeze else "spit", from, 5.0, 0.9 if sneeze else 1.0)
	var blob := MeshInstance3D.new()
	blob.mesh = SphereMesh.new()
	blob.scale = Vector3(1.0, 1.0, 1.6) * (1.5 if sneeze else 0.9)
	var wet := StandardMaterial3D.new()
	wet.albedo_color = Color(0.75, 0.88, 0.55, 0.85) if sneeze else Color(0.92, 0.95, 1.0, 0.7)
	wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wet.roughness = 0.1
	blob.material_override = wet
	_cars.add_child(blob)
	blob.global_position = from
	var fly := blob.create_tween()
	fly.tween_method(func(t: float) -> void:
		var to := target.to_global(Vector3(0, 1.1, -0.9))
		blob.global_position = from.lerp(to, t) + Vector3(0, 4.0 * sin(PI * t), 0), 0.0, 1.0, 0.7)
	fly.tween_callback(func() -> void:
		target.soil(0.9 if sneeze else 0.55, 1.0 if sneeze else 0.0)
		_game.sfx.play("splat", target.global_position, 3.0, 0.8)
		if target.driven():
			_p.mind.hurt(6.0 if sneeze else 3.0)
		blob.queue_free())


## Your car against her foot or her arm. It doesn't give way.
func _stopped_at(place: Vector3) -> void:
	_fastest = maxf(_fastest, car.speed())
	var lost := _fastest - car.speed()
	if _blocked or lost < 9.0 or car.global_position.distance_to(place) > 5.0 * Kitchen.K:
		return
	_blocked = true
	car.last_hit = 1.0
	car._struck({at = Vector3(0, 0.6, -2.1), way = Vector3(0, 0, 1), hard = clampf(lost * 0.8, 9.5, 22.0), foot = true})


## Down on her hands and knees: her left hand is a wall, the right one grabs.
func _on_the_floor(dt: float, at: Vector3, v: Vector3) -> void:
	var b := _her.body
	_her._walk(dt, 0.0)
	var gap := _her._flat(at).length() / Kitchen.K
	_cool = _cool if gap > 24.0 else 3.0
	if b.crouch < 0.92:
		return
	if gap < 20.0:
		_her._face(at, dt * 0.6)
	if gap > 24.0 and _cool < 0.0:
		_rise()
		dodges = 1
		return
	var right := _her._forward().cross(Vector3.UP)
	# Her left hand: into the way you are going, as far as she gets with it.
	var coming: float = b._lay_t[0] if b.plant[0] != null else 0.0
	var to := at + v * (0.2 + 1.2 * (1.0 - coming))  # it takes a moment to get there
	var off := _her._flat(to)
	var ahead := off.dot(_her._forward()) / Kitchen.K
	var aside := off.dot(right) / Kitchen.K
	var within := ahead > 3.0 and ahead < 14.0 and aside > -10.0 and aside < 4.0 and v.length() > 5.0
	var spot := b.ground + (_her._forward() * clampf(ahead, 5.0, 11.0) + right * clampf(aside, -7.5, 1.0)) * Kitchen.K
	if _count <= 0 and within:
		b.plant[0] = spot
		_count = 100
		_blocked = false
		_fastest = 0.0
	elif within and coming > 0.0 and coming < 0.65:
		# She sees you steer.
		b.plant[0] = (b.plant[0] as Vector3).move_toward(spot, dt * 12.0 * Kitchen.K)
		b._lay_to[0] = (b.plant[0] as Vector3) / Kitchen.K + Vector3(0, 0.82, 0)
	_count -= 1
	var lies: bool = b.plant[0] != null and coming > 0.85
	_wall.collision_layer = Layers.FOOT if lies else 0
	if lies:
		# From her fingertips to the middle of her forearm.
		var wrist := b.rig.joint("leftHand") * Kitchen.K
		var arm := (wrist - b.rig.joint("leftLowerArm") * Kitchen.K) * Vector3(1, 0, 1)
		_wall.global_transform = Transform3D(Basis.looking_at(arm.normalized()), wrist * Vector3(1, 0, 1))
		_stopped_at(wrist)
	# And the right one, for a car that has become slow.
	if v.length() < 9.0 and b.right_shoulder().distance_to(at) < b.arm_length() + 1.0 * Kitchen.K:
		if _hand == Vector3.INF:
			_hand = b.grip_point()
		_hand = _hand.move_toward(at + Vector3(0, 0.6, 0), dt * 9.0 * Kitchen.K)
		b.grasp = _hand
		b.grasp_above = true
		b.grasp_close = 0.0
		b.grasp_yaw = 0.0
		b.grasp_turn = Vector3(0, _across(), 0)
		if _hand.distance_to(at) < 0.4 * Kitchen.K:
			_wall.collision_layer = 0
			b.plant[0] = null
			low = false
			_game.sfx.play("car_bump", at, 3.0, 0.8)
			_shake_you(0.9)
			_say(["GOTCHA!", "Mine~"])
			_follow(["roll", "smash", "go"] if _her.rng.randf() < 0.3 and _her.knows else ["lift", "look", "away", "shake", "palm", "take"])
	elif _hand != Vector3.INF:
		_hand = Vector3.INF
		b.grasp = null
		b.grasp_turn = Vector3.ZERO


func _rise() -> void:
	low = false
	_her._crouch_goal = 0.0
	_wall.collision_layer = 0
	_her.body.plant[0] = null
	_her.body.grasp = null
	_her.body.grasp_above = false
	_her.body.grasp_turn = Vector3.ZERO


func _shake_you(strength: float) -> void:
	if car.driven():
		for h in _p.hands:
			h.buzz(strength, 0.3)


# --- Under her foot -------------------------------------------------------

func _under(foot: Vector3, way: float) -> bool:
	var at := (car.global_position - foot).rotated(Vector3.UP, -way)
	return absf(at.x) < Footprint.HALF.x + 0.6 and absf(at.z) < Footprint.HALF.y + 1.2 and car.global_position.y < 1.5


func _trample_step(dt: float) -> bool:
	var b := _her.body
	b.look_at_point = car.global_position
	if _foot < 0:
		if car.speed() > 5.0:
			_follow(["chase"])
			return false
		if not _arrive(car.global_position, 7.0, dt):
			return false
		_start_foot("tread", car.global_position)
	_use_foot(dt)
	if _foot < 0 and not steps.is_empty() and steps[0] == "trample":
		_follow(["go"])
	return false


## Metal and glass, and you in the middle of it.
func _crush(foot: Vector3) -> void:
	var where := car.to_local(foot)
	var you := car.driven()
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	var yaw := car.yaw()
	car.global_transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(car.global_position.x, 0.02, car.global_position.z))
	var last := car.tread(Vector2(clampf(where.z, -1.5, 1.5), 0.0))
	_her.cut_in("CRUNCH~" if _her.knows else "Got it!", 2.5)
	if you:
		_p._blink = 0.6
		_shake_you(1.0)
		if last:
			_p.health.damage(BodyHealth.Part.THORAX, 999.0, "flattened inside a toy car")
		else:
			var hard := 1.0 if car.crushed == 1 else 1.5
			for hit: Array in [[BodyHealth.Part.L_LEG, 26.0], [BodyHealth.Part.R_LEG, 22.0], [BodyHealth.Part.STOMACH, 20.0], [BodyHealth.Part.THORAX, 24.0], [BodyHealth.Part.L_ARM, 14.0], [BodyHealth.Part.HEAD, 5.0]]:
				_p.health.damage(hit[0], hit[1] * hard, "her bare foot, through the roof of a car")
			if not _p.health.dead:
				car.pin_you()
	if last:
		_cars.scrap(car)
		_follow([])
		return
	if not you or _p.health.dead:
		_follow(["leave"] if _her.rng.randf() < 0.7 else ["stuck", "scrape"])
	elif _her.rng.randf() < (0.25 if _her.knows else 0.45):
		_follow(["stuck", "scrape", "go"] if _her.knows else ["stuck", "scrape"])
	elif _her.knows:
		_her.say("Still in there? Let me see.", 3.0)
		_follow(["back", "reach", "lift", "look", "away", "shake", "palm", "take"])
	else:
		_her.say("That should do it.", 3.0)
		_follow(["back"])


## Her foot lifts off it again.
func _back_step(dt: float) -> bool:
	_her.body.look_at_point = car.global_position
	if time < 0.9:
		return false
	_her._walk(dt, 0.0)
	if time > 1.0 and _her._swing_foot < 0 and time < 4.0 and _her._flat(car.global_position).length() < NEAR.x * 0.8 * Kitchen.K and _her._path.is_empty():
		_walk_to(car.global_position)
	return time > 2.2 and _arrive(car.global_position, 5.0, dt)


## What is left of it sticks to her sole, and she walks on it.
func _stuck_step(dt: float) -> bool:
	var b := _her.body
	var thick := maxf(0.25, car.model.size().size.y * (1.0 - 0.74 * car.model.crush))
	if time - dt <= 0.0:
		_foot = 0 if b.feet[0].distance_to(car.global_position) < b.feet[1].distance_to(car.global_position) else 1
		_take_car()
		var off := (car.global_position - b.feet[_foot]).rotated(Vector3.UP, -b.foot_yaw[_foot])
		off = Vector3(clampf(off.x, -0.8, 0.8), 0, clampf(off.z, -Footprint.HALF.y * 0.7, Footprint.HALF.y * 0.7))
		_on_sole = Transform3D(Basis(Vector3.UP, car.yaw() - b.foot_yaw[_foot]), off + Vector3(0, -thick, 0))
	if time < 0.8:
		_her._speed = 0.0
	else:
		_her._walk(dt, 5.5 * Kitchen.K)
	b.look_at_point = b.ground + (_her._forward() * 30.0 + Vector3(0, 12, 0)) * Kitchen.K if _count < STUCK_FOR else car.global_position
	_ride_sole(thick)
	var up := b.step[_foot] >= 0.0
	if up:
		_said = true
	elif _said:
		_said = false
		_count += 1
		_game.sfx.play("car_bump", car.global_position, 2.0, randf_range(0.6, 0.8))
		if car.driven():
			_shake_you(1.0)
			_p.health.damage([BodyHealth.Part.L_LEG, BodyHealth.Part.R_LEG, BodyHealth.Part.STOMACH, BodyHealth.Part.R_ARM][_count % 4], 5.0, "her weight, step after step")
	return _count >= STUCK_FOR and not up or time > 14.0 or _her._path.is_empty() and time > 2.0 and not up


## The sole can't come lower than what sticks to it.
func _ride_sole(thick: float) -> void:
	var b := _her.body
	b.feet[_foot].y = maxf(b.feet[_foot].y, thick)
	var frame := b.foot_frame(_foot)
	_carry(Transform3D(frame.basis.orthonormalized(), frame.origin * Kitchen.K) * _on_sole)


## To and fro over the floor until it comes off.
func _scrape_step(dt: float) -> bool:
	const RUBS := 3
	const EACH := 0.9
	var b := _her.body
	var thick := maxf(0.25, car.model.size().size.y * (1.0 - 0.74 * car.model.crush))
	_her._path.clear()
	_her._speed = 0.0
	b.look_at_point = car.global_position
	if time - dt <= 0.0:
		_foot_from = b.feet[_foot]
		_say(["Ugh. Get OFF.", "Come off already!"])
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, b.foot_yaw[_foot])
	b.feet[_foot] = _foot_from + ahead * sin(time / EACH * TAU) * 1.4 * Kitchen.K
	b.feet[_foot].y = thick
	_ride_sole(thick)
	if int(time / (EACH * 0.5)) != int((time - dt) / (EACH * 0.5)):
		_game.sfx.play("skid", car.global_position, -2.0, randf_range(0.5, 0.7))
		_shake_you(0.8)
		if car.driven():
			_p.health.damage(BodyHealth.Part.R_ARM, 3.0, "her sole, scraped over the floor")
	if time < RUBS * EACH:
		return false
	_let_go(ahead * 3.0)
	_foot = -1
	return true


# --- Kicked out of the way ------------------------------------------------

func _kick_step(dt: float) -> bool:
	const BACK := 0.55
	const HIT := 0.75
	var b := _her.body
	b.look_at_point = car.global_position
	if _said:
		_her._walk(dt, 0.0)
		return time > HIT + 1.6
	if _foot < 0:
		if not _arrive(car.global_position, 7.0, dt):
			return false
		_foot = 1
		time = dt
		_foot_from = b.feet[1]
		_way = _her._flat(car.global_position).normalized()
	_her._speed = 0.0
	var spot := car.global_position if time < HIT else _foot_to
	var foot := _foot_from
	if time < BACK:
		foot = _foot_from - _way * 2.6 * Kitchen.K * smoothstep(0.0, BACK, time)
		foot.y = 1.2 * Kitchen.K * smoothstep(0.0, BACK, time)
	elif time < HIT + 0.18:
		var t := (time - BACK) / (HIT + 0.18 - BACK)
		foot = (_foot_from - _way * 2.6 * Kitchen.K).lerp(spot + _way * 1.5 * Kitchen.K, t)
		foot.y = lerpf(1.2, 0.35, minf(1.0, t * 1.4)) * Kitchen.K
	else:
		foot = b.feet[1]
	if time - dt < HIT and time >= HIT:
		_foot_to = car.global_position
		car.freeze = false
		car.wake()
		car.cockpit.brake = 0.0
		car.linear_velocity = (_way * 24.0 + Vector3(0, 3.0, 0)) * _her.rng.randf_range(0.7, 1.1)
		car.angular_velocity = Vector3(0, _her.rng.randf_range(-3.0, 3.0), 0)
		car.last_hit = 1.0
		car.hurt_car(car.to_local(car.global_position - _way * 1.5 + Vector3(0, 0.6, 0)), car.global_basis.inverse() * _way, 6.0)
		_game.sfx.play("car_crash", car.global_position, 2.0, 0.8)
		if car.driven():
			_shake_you(1.0)
			_p.health.damage(BodyHealth.Part.HEAD, 6.0, "a kick")
			_p.health.damage(BodyHealth.Part.THORAX, 14.0, "a kick")
	b.feet[1] = foot
	if time < HIT + 0.3:
		return false
	_foot = -1
	_said = true
	return false


# --- Picked up ------------------------------------------------------------

## It lies there with its wheels in the air. She has time.
func _wait_step(dt: float) -> bool:
	_her._walk(dt, 0.0)
	_her._face(car.global_position, dt)
	_her._crouch_goal = 1.0
	_her.body.look_at_point = _p.head() if car.driven() else car.global_position
	if car.driven():
		return time > 7.0
	# You crawl out, right in front of her.
	_her.suspicion.last_known = _p.global_position
	_her.suspicion.unseen = 0.0
	_her.suspicion.value = Suspicion.HUNT_AT
	if _her.body.crouch > 0.9 and _her._can_reach():
		_her._start_reach()
	_follow([])
	return false


func _reach_step(dt: float) -> bool:
	var b := _her.body
	_her._walk(dt, 0.0)
	_her._face(car.global_position, dt)
	b.look_at_point = car.global_position
	_her._crouch_goal = 1.0
	if car.speed() > 4.0:
		b.grasp = null
		_her._crouch_goal = 0.0
		_follow(["go"])
		return false
	if b.crouch < 0.75 and time < 5.0:
		_hand = b.grip_point()
		return false
	var to := car.to_global(_hold_at())
	_hand = _hand.move_toward(to, dt * (3.0 * Kitchen.K + _hand.distance_to(to) * 1.8))
	b.grasp = _hand
	b.grasp_yaw = _across()
	b.grasp_close = HOLD * smoothstep(1.5 * Kitchen.K, 0.0, _hand.distance_to(to))
	if _hand.distance_to(to) > 0.05 * Kitchen.K and time < 9.0:
		return false
	_game.sfx.play("car_bump", to, 0.0, 0.8)
	_shake_you(0.7)
	return true


func _lift_step(dt: float) -> bool:
	const UP := 3.8
	var b := _her.body
	_her._walk(dt, 0.0)
	b.grasp_above = false
	b.grasp_turn = Vector3.ZERO
	var t := minf(1.0, time / UP)
	_her._crouch_goal = 1.0 - smoothstep(0.0, 1.0, t)
	b.look_at_point = car.global_position if t < 0.7 else b.eye() + _her._forward() * 30.0
	var eye := _her_eye()
	_eye_at = eye if _eye_at == Vector3.INF or t < 1.0 else _eye_at.lerp(eye, minf(1.0, dt * 3.0))
	# Out in front of her first, and only then in to her face.
	var to := _at_her_eye(lerpf(9.0, 4.2, smoothstep(0.6, 1.0, t)))
	_glide(to, t)
	_hold_car()
	_p.fx.set_layer("carried", 0.35)
	if t < 1.0:
		return false
	b.yaw = rotate_toward(b.yaw, _turn, InHand.TURN * dt)
	return absf(angle_difference(b.yaw, _turn)) < 0.05 or time > UP + 5.0


## Your window, and behind it nothing but her eye.
func _look_step(dt: float) -> bool:
	const LONG := 5.2
	var b := _her.body
	_her._walk(dt, 0.0)
	_eye_at = _eye_at.lerp(_her_eye(), minf(1.0, dt * 2.5))
	_carry(_at_her_eye(lerpf(4.2, 1.5, smoothstep(0.2, 2.0, time)) + 1.2 * smoothstep(LONG - 1.0, LONG, time)))
	_hold_car()
	b.look_at_point = b.eye() + _her._forward() * 30.0
	b.watching = _p.head() if car.driven() else null
	b.brush_hair = true
	_p.fx.set_layer("carried", 0.1)
	if not car.driven():
		if time > 2.0:
			_say(EMPTY)
			_follow(["away", "set"])
		return false
	_p.mind.hurt(1.2 * dt)
	if car.model.crush > 0.3 and time > 1.6:
		return true  # there is no window left to look through
	if not _said and time > 1.6:
		_said = true
		_say(PEEKS)
		_shake_you(0.5)
	if time < LONG:
		return false
	if not _her.hostile:
		_follow(["away", "set"])
		return false
	_her.knows = true
	return true


## Straight away from her face, before she turns it any way at all.
func _away_step(dt: float) -> bool:
	const LONG := 1.1
	_her._walk(dt, 0.0)
	_eye_at = _eye_at.lerp(_her_eye(), minf(1.0, dt * 2.5))
	if time - dt <= 0.0:
		_near = maxf(1.5, (car.global_position - _eye_at).dot(_her._forward()) - (_at_her_eye(0.0).origin - _eye_at).dot(_her._forward()))
	_carry(_at_her_eye(lerpf(_near, 3.4 * Kitchen.K, smoothstep(0.0, 1.0, time / LONG))))
	_hold_car()
	return time > LONG


## On its side over her open hand, with the door hanging down, until you fall out.
func _shake_step(dt: float) -> bool:
	const TURNED := 1.6
	const OUT := 3.4
	var b := _her.body
	_her._walk(dt, 0.0)
	var ahead := _her._forward()
	var side := _your_side()
	var mid := b.eye() + ahead * 6.4 * Kitchen.K - Vector3(0, 2.6 * Kitchen.K, 0)
	var turn := Basis(Vector3.UP, b.yaw - side * PI / 2.0) * Basis(Vector3.BACK, -side * 1.75)
	if time > TURNED:
		mid.y += 0.22 * Kitchen.K * sin((time - TURNED) * 17.0) * (1.0 - smoothstep(OUT, OUT + 0.3, time))
	car.model.swing(_door(), smoothstep(0.7, 1.3, time))
	_glide(Transform3D(turn, mid), time / TURNED)
	_hold_car(0.55)
	b.grasp_yaw = 0.0
	b.look_at_point = car.global_position
	b.fist_at[0] = _palm_at()
	b.fist_open[0] = 1.0
	if time >= 0.7 and time - dt < 0.7:
		_game.sfx.play("roof_off", car.global_position, 2.0, 0.9)
	if int(time * 5.0) != int((time - dt) * 5.0) and time > TURNED and time < OUT:
		_shake_you(1.0)
		_game.sfx.play("car_bump", car.global_position, -4.0, randf_range(0.8, 1.2))
		if car.driven():
			_p.health.damage(BodyHealth.Part.L_ARM + _her.rng.randi() % 4, 2.0, "being shaken about in a car")
	if time < OUT:
		return false
	# Below the door, all of you: your head must not start inside the car.
	_fall_from = car.global_position - Vector3(0, 3.4, 0)
	car.vacate()
	_p._blink = 0.12
	_p.get_out(_fall_from, b.yaw + PI)
	_hands.take_hold()
	return true


func _door() -> String:
	if car.place in ["bed", "bench"]:
		return "slide_l" if _your_side() < 0.0 else "slide_r"
	return "door_l" if _your_side() < 0.0 else "door_r"


func _palm_at() -> Vector3:
	return _her.body.eye() + _her._forward() * 6.6 * Kitchen.K - Vector3(0, 6.0 * Kitchen.K, 0)


## In the hollow of her hand. The car isn't interesting any more.
func _palm_step(dt: float) -> bool:
	const FALL := 0.55
	const LONG := 3.4
	var b := _her.body
	_her._walk(dt, 0.0)
	b.fist_at[0] = _palm_at()
	b.fist_open[0] = 1.0
	var to := b.open_palm(0)
	var t := minf(1.0, time / FALL)
	_p.global_position = Vector3(lerpf(_fall_from.x, to.x, t), maxf(to.y, lerpf(_fall_from.y, to.y, t * t)), lerpf(_fall_from.z, to.z, t))
	b.look_at_point = _p.head()
	if time - dt < FALL and time >= FALL:
		_game.sfx.play("slap", _p.head(), 0.0, 0.7)
		_p.health.damage(BodyHealth.LEGS[_her.rng.randi() % 2], 6.0, "a fall into her hand")
		for h in _p.hands:
			h.buzz(0.9, 0.3)
	if time < 1.4:
		# Aside with it, and gone.
		_carry(_from.translated(_her._forward().cross(Vector3.UP) * smoothstep(0.2, 1.4, time) * 5.0 * Kitchen.K))
		_hold_car(0.55)
		b.grasp_yaw = 0.0
	elif car.held:
		car.model.swing(_door(), 0.0)
		_let_go()
		b.grasp = null
		b.grasp_yaw = 0.0
	return time > LONG


## And her other hand closes on you.
func _take_step(dt: float) -> bool:
	var b := _her.body
	_her._walk(dt, 0.0)
	b.fist_at[0] = _palm_at()
	b.fist_open[0] = 1.0
	_p.global_position = b.open_palm(0)
	b.look_at_point = _p.head()
	_hands.hold(dt, smoothstep(0.7, 1.3, time))
	if time < 1.7:
		return false
	_done = true
	b.fist_at[0] = null
	_her._caught()
	return true


## Down again where there is room, without a scratch.
func _set_step(dt: float) -> bool:
	const LONG := 4.0
	var b := _her.body
	_her._walk(dt, 0.0)
	var on_floor := _from.origin.y < 2.0
	if time <= dt:
		_middle = _beside(b.ground * Vector3(1, 0, 1) + _her._forward() * 7.2 * Kitchen.K, Basis(Vector3.UP, b.yaw + PI / 2.0))
	var to := _middle + Vector3(0, 0.05, 0)
	if not on_floor:
		_her._crouch_goal = smoothstep(0.0, 1.0, time / LONG)
	_glide(Transform3D(Basis(Vector3.UP, b.yaw + PI / 2.0), to), time / LONG)
	_hold_car()
	b.look_at_point = car.global_position
	if time < (1.5 if on_floor else LONG):
		return false
	if on_floor:
		_carry(Transform3D(Basis(Vector3.UP, car.yaw()), car.global_position * Vector3(1, 0, 1) + Vector3(0, 0.05, 0)))
	_let_go()
	b.grasp = null
	b.grasp_above = false
	_her._crouch_goal = 0.0
	return true


# --- Playing --------------------------------------------------------------

## Whether there is room for the car there, `wide` to both sides of it.
func _room_at(at: Vector3, turn: Basis, wide := 0.0) -> bool:
	var box := BoxShape3D.new()
	var size := car.model.size().size
	box.size = Vector3(size.x, 1.6, size.z + wide * 2.0) + Vector3(0.4, 0, 0.6)
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = box
	ask.transform = Transform3D(turn, at + Vector3(0, 1.1, 0))
	ask.collision_mask = Layers.WORLD
	ask.exclude = [car.get_rid()]
	return _game.get_world_3d().direct_space_state.intersect_shape(ask, 1).is_empty()


## The nearest place where nothing lies in the way. The car is a toy, but you sit in it.
func _beside(at: Vector3, turn: Basis) -> Vector3:
	var right := _her._forward().cross(Vector3.UP)
	for away: float in [0.0, 1.0, 2.0, 3.0]:
		for by: Vector3 in [right, -right * 0.6, -_her._forward() * 0.6]:
			var spot := at + by * away * Kitchen.K
			if _room_at(spot, turn):
				return spot
	return at


## How far it can roll to her left and to her right.
func _plan_strokes() -> void:
	var b := _her.body
	var right := _her._forward().cross(Vector3.UP)
	var turn := Basis(Vector3.UP, b.yaw + PI / 2.0)
	_middle = _beside(b.ground * Vector3(1, 0, 1) + _her._forward() * 7.4 * Kitchen.K, turn)
	_wide = 1.0
	# As far as it gets, wherever between her hands that is.
	for long: float in [3.4, 2.8, 2.2, 1.6, 1.0]:
		var found := false
		for ahead: float in [7.6, 6.9, 8.2]:
			for aside: float in [0.6, 1.4, 0.0, 2.2]:
				var at := b.ground * Vector3(1, 0, 1) + (_her._forward() * ahead + right * aside) * Kitchen.K
				if ahead < 7.5 and aside - long < -2.0 or not _room_at(at, turn, long * Kitchen.K):
					continue
				_middle = at
				_wide = long * Kitchen.K
				found = true
				break
			if found:
				break
		if found:
			break
	_middle.y = 0.03
	var space := _game.get_world_3d().direct_space_state
	var free := [0.0, 0.0]
	for i in 2:
		var way := right * (1.0 if i == 1 else -1.0)
		var from := _middle + Vector3(0, 1.0, 0)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * 70.0 * Kitchen.K, Layers.WORLD, [car.get_rid()]))
		free[i] = 70.0 * Kitchen.K if hit.is_empty() else from.distance_to(hit.position) - 3.4
	# Where it goes in the end: against something, and not too soon.
	_way = -right if free[0] > free[1] else right


func _on_stroke(at: float) -> Transform3D:
	var right := _her._forward().cross(Vector3.UP)
	return Transform3D(Basis(Vector3.UP, _her.body.yaw + PI / 2.0), _middle + right * at)


## Her hand on its roof, whatever it drives over.
func _push_car() -> void:
	var b := _her.body
	_hold_car(HOLD)
	b.grasp_above = true
	b.grasp_yaw = 0.0
	b.grasp_turn = Vector3(0, _across(), 0)


func _spin_wheels(by: float) -> void:
	for i in 4:
		car.model.spins[i].rotation.x -= by / car.model.radius(i)


## To and fro over the floor, as fast as her arm goes.
func _roll_step(dt: float) -> bool:
	const LONG := 8.4
	const EACH := 1.7
	_her._walk(dt, 0.0)
	_her._crouch_goal = 1.0
	var was := car.global_position
	var s := _wide * sin(time / EACH * TAU) * smoothstep(0.0, 1.2, time)
	_glide(_on_stroke(s), time / 0.7)
	_push_car()
	_her.body.look_at_point = car.global_position
	_spin_wheels((car.global_position - was).dot(-car.global_basis.z))
	if int(time / EACH * 2.0) != int((time - dt) / EACH * 2.0):
		_count += 1
		_game.sfx.play("car_bump", car.global_position, -3.0, randf_range(0.9, 1.2))
		_shake_you(0.8)
		if car.driven() and _her.hostile:
			_p.health.damage([BodyHealth.Part.L_ARM, BodyHealth.Part.R_ARM, BodyHealth.Part.HEAD][_count % 3], 2.5, "being shaken about in a car")
		if _count % 4 == 0:
			_say(VROOM)
	return time > LONG


## Her left arm as a road: over the back of her hand and up to her elbow.
func _road(t: float) -> Transform3D:
	var b := _her.body
	var points: Array[Vector3] = []
	var hand := b.rig.joint("leftHand") * Kitchen.K if b.rig != null else b.ground
	var elbow := b.rig.joint("leftLowerArm") * Kitchen.K if b.rig != null else b.ground
	var out := (hand - elbow).normalized() * Vector3(1, 0, 1)
	# From the side of her other hand: it has to get there too.
	var over := _her._forward().cross(Vector3.UP)
	points.append(hand + (out * 3.2 + over * 3.4) * Kitchen.K)
	points[0].y = 0.05
	points.append(hand + (out * 2.6 + over * 0.3) * Kitchen.K)
	points[1].y = 0.05
	points.append(hand + Vector3(0, ROAD.x * Kitchen.K, 0))
	points.append(hand.lerp(elbow, 0.85) + Vector3(0, ROAD.y * Kitchen.K, 0))
	var at := t * (points.size() - 1.001)
	var i := int(at)
	var line := func(k: int) -> Vector3: return points[clampi(k, 0, points.size() - 1)]
	var pos: Vector3 = (line.call(i) as Vector3).cubic_interpolate(line.call(i + 1), line.call(i - 1), line.call(i + 2), at - i)
	var next: Vector3 = (line.call(i) as Vector3).cubic_interpolate(line.call(i + 1), line.call(i - 1), line.call(i + 2), minf(1.0, at - i + 0.05))
	var way := (next - pos).normalized() if next.distance_to(pos) > 0.01 else (points[i + 1] - points[i]).normalized()
	return Transform3D(Basis.looking_at(way), pos)


const ROAD := Vector2(0.75, 0.75)  # layout units from the bones of her arm to the skin on top of them


func _over_step(dt: float) -> bool:
	const TO := 1.6
	const UP := 5.2
	const DOWN_AGAIN := 9.0
	_her._walk(dt, 0.0)
	_her._crouch_goal = 1.0
	if _her.body.rig == null:
		return true
	var was := car.global_position
	if time < TO:
		_glide(_road(0.0), time / TO)
	else:
		var t := smoothstep(TO, UP, time) - smoothstep(UP + 0.8, DOWN_AGAIN, time)
		_carry(_road(t))
	_push_car()
	_her.body.look_at_point = car.global_position
	_spin_wheels((car.global_position - was).dot(-car.global_basis.z))
	return time > DOWN_AGAIN


## One last push, and she lets go.
func _smash_step(dt: float) -> bool:
	const BACK := 1.4
	const PUSH := 0.55
	var b := _her.body
	_her._walk(dt, 0.0)
	b.look_at_point = car.global_position
	if car.held:
		var right := _her._forward().cross(Vector3.UP)
		var sign_ := signf(_way.dot(right))
		var turn := Basis(Vector3.UP, b.yaw - sign_ * PI / 2.0)
		if time < BACK:
			_glide(Transform3D(turn, _middle - _way * _wide), time / BACK)
			_push_car()
			return false
		var t := (time - BACK) / PUSH
		_carry(Transform3D(turn, _middle + _way * _wide * lerpf(-1.0, 1.0, t * t)))
		_push_car()
		if t < 1.0:
			return false
		_let_go(_way * TOYS)
		car.cockpit.brake = 0.0
		car.last_hit = 1.0
		_crashes += 1
		b.grasp = null
		b.grasp_above = false
		b.grasp_turn = Vector3.ZERO
	if time > BACK + PUSH + 1.6:
		_her._crouch_goal = 0.0
	return time > BACK + PUSH + 2.6


func _somewhere() -> PackedVector3Array:
	var here := _her.body.ground
	var near := Kitchen.SPOTS.filter(func(s: Dictionary) -> bool:
		var at: Vector3 = s.pos * Kitchen.K
		return Kitchen._between_walls(at) == Kitchen._between_walls(here) and at.distance_to(here) > 14.0 * Kitchen.K)
	if near.is_empty():
		return PackedVector3Array()
	return _her.kitchen.path(here, near[_her.rng.randi() % near.size()].pos * Kitchen.K)
