class_name InHand
extends RefCounted
## Being held between her thumb and two fingertips, and everything she needs to pick you up,
## carry you and put you down again. Trip and Visit string these together.
##
## You hang from her fingers facing her. Your view only moves where her hand takes you: it
## turns with her when she turns, never with her steps, and speeds change slowly.

const APART := 7.5  # layout units between her and what she kneels down for
const LOW := 6.0  # she kneels for anything below this
const PACE := 5.0  # slower than her usual walk
const TURN := 1.0  # radians a second
const AHEAD := 5.6  # where she carries you, from the middle of her
const CHIN := 0.95  # how far your eyes are below hers
const UP := 5.0  # seconds from the floor to her face
const DRAG := 6.0  # layout units a second, out from under something
const TURN_YOU := 0.8  # seconds to turn you round to face her
const OFF_LIPS := 1.15  # layout units from between her eyes to yours, when you are right in front of her mouth

var time := 0.0
var _c: Captivity
var _p: Player
var _f: Friend
var _game: Node3D
var _spot := Vector3.ZERO  # where she stands to pick you up, or to put you in
var _from := Vector3.ZERO
var _open := Vector3.ZERO  # where nothing is above you any more
var _crouch_from := 0.0
var _off_lips := 0.0  # metres her hand has moved you out of the way of her lips
var _bend_from := Vector2.ZERO
var _hand := Vector3.ZERO  # where her fingers meet
var _speed := 0.0
var _far := 0.0
var _in := 0.0  # how far she has shuffled in under something on her knees
var _eyes := 0.0  # how high her eyes are when she stands, without the bobbing
var _rest := Vector3.ZERO  # where your real head was when she took hold of you
var _her_yaw := 0.0
var _off := 0.0  # radians you still have to turn
var _off_all := 0.0
var _off_time := 0.0
var _chest := Vector3(0, -0.45, 0)  # from your eyes to where her fingers are
var aside := 0.0  # radians she turns you away from her, to face something else of hers
var _aside_was := 0.0
var apart := 0.0  # layout units her hand is away from you, while something else of hers has you


func _init(c: Captivity, game: Node3D) -> void:
	_c = c
	_game = game
	_p = game.player
	_f = game.friend


# --- Holding you ----------------------------------------------------------

## Her fingers are on you. From here you go where her hand goes.
func take_hold() -> void:
	if _p.held:
		return
	_p.active = false
	_p.velocity = Vector3.ZERO
	for h in _p.hands:
		h.let_go()
		h.drop(Vector3.ZERO)
	_p.limp = false
	_p.is_pinned = true
	_p.held = true
	_p.prone = false
	_p.glued = false
	_p._apply_shape()
	_rest = _p.camera.position
	_her_yaw = _f.body.yaw
	var to := (_f.body.ground - _p.head()) * Vector3(1, 0, 1)
	_off_all = _p.facing().signed_angle_to(to.normalized(), Vector3.UP) if to.length() > 0.1 else 0.0
	_off = _off_all
	_off_time = 0.0


## In front of her face from one moment to the next.
func at_once() -> void:
	_chest = _chest_now()
	_f.body.settle()
	_eyes = _f.body.eye().y
	take_hold()
	_p.origin.rotate_y(_off_all)
	_off = 0.0
	put_head(_carried())
	_c.place = "hand"


## Wherever you both were: she stands there, turned that way, with you in her hand.
func seize(at: Vector3, yaw: float) -> void:
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, yaw)
	_f.stage(at * Vector3(1, 0, 1), at * Vector3(1, 0, 1) + ahead, 0.0)
	_p.put(_f.body.ground + ahead * AHEAD * Kitchen.K, yaw + PI)
	at_once()
	hold(1.0)
	_f.body.settle()


## Keeps your body under her fingers, and you turned to her. Call it every tick.
func hold(dt: float, close := 1.0) -> void:
	if _p.held:
		var head := _p.global_position + _above()
		var turn := angle_difference(_her_yaw, _f.body.yaw)
		_her_yaw = _f.body.yaw
		turn += aside - _aside_was
		_aside_was = aside
		_f.body.grasp_yaw = aside
		if _off != 0.0:
			_off_time += dt
			var left := _off_all * (1.0 - smoothstep(0.0, 1.0, _off_time / TURN_YOU))
			turn += _off - left
			_off = left if _off_time < TURN_YOU else 0.0
		if turn != 0.0:
			_p.origin.rotate_y(turn)
			_p.prone_dir = _p.prone_dir.rotated(Vector3.UP, turn)
			put_head(head)
		_chest = _chest.lerp(_chest_now(), minf(1.0, dt * 6.0))
		# Without her thumb, her fingertips have to come right up to your back.
		_hand = _p.head() + _chest - _forward().rotated(Vector3.UP, aside) * 0.6 * (1.0 - pow(_f.body.grasp_thumb, 12.0))
		_hand += (_forward() - Vector3.UP * 0.5) * apart * Kitchen.K
	_f.body.grasp = _hand
	_f.body.grasp_close = move_toward(_f.body.grasp_close, close, dt * 3.0)
	_f.body.reach_point = null


## Nearer to `at`, where your eyes should be.
func bring(at: Vector3, dt: float, haste := 2.5) -> void:
	put_head(head_now().lerp(at, minf(1.0, dt * haste)))


func let_go() -> void:
	_f.body.grasp = null
	_f.body.grasp_close = 0.0
	_f.body.grasp_thumb = 1.0
	_f.body.grasp_above = false
	_f.body.grasp_turn = Vector3.ZERO
	_f.body.grasp_yaw = 0.0
	_f.body.grasp_low = false
	aside = 0.0
	_aside_was = 0.0
	_f.body.probe = null
	_f.body.probe_one = false
	_f.body.probe_pads = false
	_p.held = false
	apart = 0.0
	_p.legs_up = 0.0
	_p.dive = 0.0


## Your eyes as they were when she took hold, from where your body stands. What your real
## head does since then stays yours.
func _above() -> Vector3:
	return _p.origin.position + _p.origin.basis * _rest


func put_head(at: Vector3) -> void:
	_p.global_position = at - _above()


func head_now() -> Vector3:
	return _p.global_position + _above()


func _chest_now() -> Vector3:
	return _p.middle() - _p.head()


## How far her fingertips are from your body, in metres. For the tests.
func gap() -> float:
	return _p.gap_to(_f.body.fingertips())


func buzz(strength: float, seconds: float) -> void:
	for h in _p.hands:
		h.buzz(strength, seconds)


func say(lines: Array, seconds := 4.0) -> void:
	_f.say(lines[randi() % lines.size()], seconds)


## The bars of the dollhouse: 0 is open, 1 is shut.
func set_bars(shut: float) -> void:
	_game.kitchen.bars.visible = shut > 0.0
	_game.kitchen.bars.position.y = 1.7 * (1.0 - shut)
	if _c._weak != null:
		_c._weak.visible = shut >= 1.0


# --- Where things are -----------------------------------------------------

func _forward() -> Vector3:
	return _f._forward()


func _right() -> Vector3:
	return _forward().cross(Vector3.UP)


func _p_ahead(at: Vector3) -> float:
	return (at - _f.body.ground).dot(_forward())


## In front of her face. Follows her smoothly, not step by step.
func _carried() -> Vector3:
	var chest := _f.body.ground * Vector3(1, 0, 1) + Vector3(0, _eyes - CHIN * Kitchen.K, 0)
	# In a corner she holds you closer, or your head would be in the wall.
	var ray := PhysicsRayQueryParameters3D.create(chest, chest + _forward() * (AHEAD + 1.2) * Kitchen.K, Layers.WORLD)
	var hit: Dictionary = _game.get_world_3d().direct_space_state.intersect_ray(ray)
	var ahead := AHEAD if hit.is_empty() else clampf(chest.distance_to(hit.position) / Kitchen.K - 1.2, 3.9, AHEAD)
	return chest + _forward() * ahead * Kitchen.K


## The nearest place to stand from which she can reach down to `at`.
func _beside(at: Vector3) -> Vector3:
	var best := Vector3.INF
	for far: float in [APART, 6.4, 8.6]:
		for i in 24:
			var p := at * Vector3(1, 0, 1) + Vector3(0, 0, far * Kitchen.K).rotated(Vector3.UP, i * TAU / 24.0)
			if _game.kitchen.can_stand(p) and Kitchen._between_walls(p) == Kitchen._between_walls(at) \
					and p.distance_to(_f.body.ground) < best.distance_to(_f.body.ground):
				best = p
		if best != Vector3.INF:
			break
	if best == Vector3.INF:
		var free: Vector2i = _game.kitchen._nearest_free(at)
		best = Vector3(free.x, 0, free.y) * Kitchen.CELL
	return best


func _route(a: Vector3, b: Vector3) -> PackedVector3Array:
	var out: PackedVector3Array = _game.kitchen.path(a, b)
	out.append(b * Vector3(1, 0, 1))
	return out


func doors(dt: float) -> void:
	swing_doors(_game, dt)


static func swing_doors(game: Node3D, dt: float) -> void:
	for door: SwingDoor in [game.kitchen.door, game.kitchen.bedroom.door, game.kitchen.hall.door, game.kitchen.living.door]:
		door.watch(game.friend)
		door.swing(dt, game.player, game.sfx)


# --- Steps ----------------------------------------------------------------
# Each is called every tick and returns true once it is done.

func _fresh() -> void:
	time = 0.0
	_off_lips = 0.0
	_speed = 0.0
	_from = _p.global_position
	_crouch_from = _f.body.crouch
	_bend_from = Vector2(_f.body.bend, _f.body.squat)


## To where she can kneel in front of you.
func step_beside(dt: float) -> bool:
	_f._walk(dt, 0.0)
	_f._face(_p.global_position, dt)
	_f.body.look_at_point = _p.head()
	var left := _f.body.ground.distance_to(_spot)
	_speed = move_toward(_speed, minf(5.0 * Kitchen.K, left * 2.5 + 0.2 * Kitchen.K), dt * 8.0 * Kitchen.K)
	_f.body.ground = _f.body.ground.move_toward(_spot, _speed * dt)
	if (left < 0.05 and _f._facing(_p.global_position) and _f._swing_foot < 0) or time > 6.0:
		_speed = 0.0
		return true
	return false


## Down on her knees if she has to, and her open fingers come for you.
func reach_for_you(dt: float) -> bool:
	_f.body.look_at_point = _p.head()
	_f._crouch_goal = 1.0 if _p.global_position.y < LOW * Kitchen.K else _f._crouch_goal
	if absf(_f.body.crouch - _f._crouch_goal) > 0.25:
		_hand = _f.body.grip_point()
		return false
	if _f.body.grasp == null:
		_hand = _f.body.grip_point()
	var to := _p.head() + _chest_now()
	_hand = _hand.move_toward(to, dt * (3.0 * Kitchen.K + _hand.distance_to(to) * 1.5))
	_hand.y = maxf(_hand.y, 0.1)
	_f.body.grasp = _hand
	_f.body.grasp_close = 0.0
	return _hand.distance_to(to) < 0.05 * Kitchen.K and _f.body.crouch == _f._crouch_goal or time > 4.0


## Her fingers close on you, and turn you round to her.
func close_fingers(dt: float) -> bool:
	var before := time - dt
	if before < 0.3 and time >= 0.3:
		_game.sfx.play("slap", _p.head(), -6.0, 0.6)
		buzz(0.8, 0.5)
		_chest = _chest_now()
		take_hold()
	hold(dt, smoothstep(0.0, 0.35, time))
	return time > 0.9


## On her knees she shuffles in under a table for what lies too far back to reach.
func _shuffle(want: float) -> void:
	var by := _forward() * (want - _in)
	_f.body.ground += by
	for i in 2:
		_f.body.feet[i] += by
	_in = want


func _too_far(to: Vector3) -> float:
	return maxf(0.0, _p_ahead(to) + _in - APART * Kitchen.K)


## Up along the front of her, first clear of her knees and then in to her face.
func lift(dt: float) -> bool:
	if time <= dt:
		_far = _in
	var drag := minf(3.0, maxf(_from.distance_to(_open) / (DRAG * Kitchen.K), _far / (2.5 * Kitchen.K)))
	if _in > 0.0:
		_shuffle(_far * (1.0 - smoothstep(0.0, drag, time)))
	_f.body.look_at_point = _p.head()
	if time < drag:
		_p.global_position = _from.lerp(_open, smoothstep(0.0, 1.0, time / drag))
		hold(dt)
		return false
	var since := time - drag
	var t := smoothstep(0.0, 1.0, since / UP)
	_f.body.crouch = _crouch_from * (1.0 - t)
	_f._crouch_goal = _f.body.crouch
	# Up from a table she straightens a little sooner than she lifts you.
	_f.body.lean_on = null
	_f.lean(_bend_from * (1.0 - smoothstep(0.0, 0.8, since / UP)), 0.0, true)
	if t < 1.0:
		_eyes = _f.body.eye().y
	var to := _carried() - _above()
	var at := _f.body.ground + _forward() * lerpf(_p_ahead(_open), _p_ahead(to), smoothstep(0.45, 1.0, t))
	at += _right() * (_open - _f.body.ground).dot(_right()) * (1.0 - t)
	at.y = lerpf(_open.y, to.y, t)
	_p.global_position = at + _f.body.out_of_reach(at + _chest_now() + _p.head() - _p.global_position) * smoothstep(0.0, 1.1, since)
	hold(dt)
	return since > UP and _p.global_position.distance_to(to) < 0.5 * Kitchen.K or since > UP + 1.0


## Along her path with you in front of her face. True when she stands still at the end of it.
func carry(dt: float, pace: float) -> bool:
	var was := _f.body.ground
	var facing := _f.body.yaw
	_f._walk(dt, pace)
	# You swing round with her, so she turns slowly.
	_f.body.yaw = rotate_toward(facing, _f.body.yaw, TURN * dt)
	_p.global_position += (_f.body.ground - was) * Vector3(1, 0, 1)
	put_head(head_now().lerp(_carried(), minf(1.0, dt * 3.0 * smoothstep(0.0, 1.5, time))))
	hold(dt)
	return _f._speed <= 0.5 and _f._swing_foot < 0 and (pace == 0.0 or _f._path.is_empty())


## True once she faces that way.
func turn_to(yaw: float, dt: float) -> bool:
	_f.body.yaw = rotate_toward(_f.body.yaw, yaw, TURN * 1.3 * dt)
	return absf(angle_difference(_f.body.yaw, yaw)) < 0.02


## She kneels and sets you down on the floor in front of her.
func set_down(dt: float, to: Vector3, seconds := 4.6) -> bool:
	_f._walk(dt, 0.0)
	_f.body.look_at_point = _p.head()
	var t := smoothstep(0.5, seconds - 0.7, time)
	_f.body.crouch = t
	_f._crouch_goal = t
	_f.body.by_knees = t > 0.0
	if time <= dt:
		_far = _too_far(to)
	if _far > 0.0:
		_shuffle(_far * smoothstep(0.45, 1.0, t))
	var out := lerpf(_p_ahead(_from), _p_ahead(to) if _far == 0.0 else APART * Kitchen.K, smoothstep(0.0, 0.55, t))
	var aside := lerpf((_from - _f.body.ground).dot(_right()), (to - _f.body.ground).dot(_right()), t)
	var at := _f.body.ground + _forward() * out + _right() * aside
	# Her hand goes first, or her face would come down onto you.
	at.y = lerpf(_from.y, to.y, smoothstep(0.5, seconds - 1.2, time))
	_p.global_position = at + _f.body.out_of_reach(at + _chest_now() + _p.head() - _p.global_position) * 0.7 * sin(t * PI)
	hold(dt, 1.0 - smoothstep(seconds - 0.6, seconds - 0.2, time))
	if time < seconds:
		return false
	let_go()
	_f.rise()
	return true


## She bends to the dollhouse: in through the window, or out of it.
func window(dt: float, inward: bool, bend := 4.0, through := 2.2) -> bool:
	var pose: Dictionary = _game.window_pose()
	var all := bend + through
	var t := time if inward else all - time
	var b := smoothstep(0.0, 1.0, t / bend)
	_f._walk(dt, 0.0)
	_f.body.ground = _f.body.ground.lerp(pose.at, minf(1.0, dt * 2.0))
	_f.body.yaw = lerp_angle(_f.body.yaw, 0.0, minf(1.0, dt * 4.0))
	_f.body.crouch = pose.crouch * b
	_f._crouch_goal = _f.body.crouch
	_f.body.look_at_point = _p.head()
	if not inward and t > 0.0:
		_eyes = _f.body.eye().y
	# Your eyes pass just under the top of the window, however tall you are.
	var sill := 2.15 - _above().y
	var outside := Kitchen.DOLLHOUSE + Vector3(0, sill, 4.2)
	var inside := Kitchen.DOLLHOUSE + Vector3(0, sill, 0.9) if inward else _from
	var far := _from if inward else _carried() - _above()
	var in_t := smoothstep(0.0, 1.0, (t - bend) / through)
	# Your way there is the shorter one, so that her face stays behind you.
	var ahead := smoothstep(0.0, 1.0, t / bend / 0.75) if inward else b
	_p.global_position = far.lerp(outside, ahead) if t < bend else outside.lerp(inside, in_t)
	if inward:
		# If she had you at her lips, they don't catch up with you.
		var off := head_now() - _f.body.eye()
		_off_lips = lerpf(_off_lips, maxf(0.0, OFF_LIPS * Kitchen.K - off.length()), 1.0 - exp(-dt * 16.0))
		_p.global_position += _forward() * _off_lips
	hold(dt)
	# Her hand is bigger than the window, so the last bit is only her fingertips.
	_hand.z = maxf(_hand.z, Kitchen.DOLLHOUSE.z + 1.5)
	_f.body.grasp = _hand
	if _hand.z > _p.head().z + _chest.z + 0.3:
		_f.body.grasp_close = 0.4
	return time >= all


## Into something with an open top standing where the dollhouse was, or out of it.
func over_the_top(dt: float, inward: bool, over := 3.0, drop := 2.2, higher := 0.0, at := Vector3(0, 0, 0.2)) -> bool:
	var pose: Dictionary = _game.window_pose()
	var all := over + drop
	var t := time if inward else all - time
	var b := smoothstep(0.0, 1.0, t / over)
	_f._walk(dt, 0.0)
	_f.body.ground = _f.body.ground.lerp(pose.at, minf(1.0, dt * 2.0))
	_f.body.yaw = lerp_angle(_f.body.yaw, 0.0, minf(1.0, dt * 4.0))
	_f.body.crouch = pose.crouch * 0.6 * b
	_f._crouch_goal = _f.body.crouch
	_f.body.look_at_point = _p.head()
	if not inward:
		_eyes = _f.body.eye().y
	var above := Kitchen.DOLLHOUSE + Vector3(0, 5.4 + higher, 0) + at
	var low := Kitchen.DOLLHOUSE + Vector3(0, 0.05 + higher, 0) + at if inward else _from
	var far := _from if inward else _carried() - _above()
	_p.global_position = far.lerp(above, b) if t < over else above.lerp(low, smoothstep(0.0, 1.0, (t - over) / drop))
	hold(dt)
	# Her fingers don't go all the way down with you.
	_hand.y = maxf(_hand.y, Kitchen.DOLLHOUSE.y + 1.2 + higher)
	_f.body.grasp = _hand
	return time >= all
