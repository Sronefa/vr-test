class_name VanTrick
extends CarTrick
## The van is a home on wheels, with curtains and a bed. She looks into one that wasn't there
## before: it tilts, the curtain slides aside, and there is her eye. What comes then is up to
## her: a finger through the back door, her open mouth behind it, or the way to the toilet.
## At night she does it too, see `night`. Everything about cars in general is in CarTrick.

const FOUND := {  # after the look through the window
	"fingers": ["away", "put", "poke", "hook", "keep"],
	"mouth": ["away", "lips", "pour"],
	"toilet": ["carry", "bowl", "tip"],
	"set": ["away", "set"],
}
const LOOKS := ["reach", "tilt", "lift", "peek"]
const LIKELY := {"fingers": 3.0, "mouth": 3.0, "toilet": 2.0}
const DOOMS := {"swallowed": 4.0, "finished": 3.0, "spat": 3.0}
const FINDS := Vector2(0.10, 0.45)  # chance that she finds you at night, under something and out in the open
const TIDIES := 0.12  # and that she only puts it away, of those times
const AWAY := [Vector3(16.2, 0, 46), Vector3(60, 0, 79), Vector3(16, 0, 63), Vector3(64, 0, 60), Vector3(-44.4, 0, 51.8)]  # where to, in layout units
const PORTHOLE := Vector3(0.85, 1.72, 1.64)  # the window next to the bed
const REAR := Vector3(0, 1.30, 2.45)  # the middle of the open back
const LEANS := 0.78  # radians
const SNUG := 0.012  # metres between her fingertip and your eyes
const FINGER := 0.46  # metres from the middle of it to its skin
const WALKS := 8.0

const PEEKING := ["Hmm? Who lives in here?", "Curtains. You put up CURTAINS.", "Good morning, sleepyhead~", "A little bed... and a little somebody in it."]
const POKES := ["Come out, come out~", "Hold still. I just want to feel.", "Is it cosy in there?"]
const HOOKS := ["Got you by the scruff.", "Out of bed!"]
const LIPS := ["It's like a box of sweets.", "Breakfast in bed. MY breakfast.", "Say aaah~"]
const CARRIES := ["Something in here smells. I know where that goes.", "We're going for a little drive~", "You made a home. In MY house. Like a cockroach."]
const BOWLS := ["Last stop. Everybody out.", "Bye-bye, little mess."]

var doom := ""  # asked for by the action list
var _end := ""
var _maw: Maw
var _eyes := Vector3.ZERO
var _pane := ""
var _tip := Vector3.ZERO
var _press := 0.0  # metres that her finger is lower than it had to be to miss you
var _slid := 0.0
var _was := Vector3.ZERO
var _drag := Vector3.ZERO


func choose() -> Array:
	if car.kind != "van":
		return super()
	if FOUND.has(asked):
		_end = asked
		asked = ""
		return LOOKS.duplicate()
	if asked != "" or car.tipped() or car.speed() > 1.0:
		return super()
	if car.driven():
		if car.place == "front":
			return super()
	elif _her.rng.randf() < 0.4:
		return super()
	_end = ""
	return LOOKS.duplicate()


func stop(f: Friend) -> void:
	_let_you_see()
	var b := _her.body
	b.probe = null
	b.probe_one = false
	b.probe_hook = 0.0
	b.probe_way = Vector3.LEFT
	b.gape = 0.0
	if _maw != null:
		_maw.close()
		_maw.queue_free()
		_maw = null
	super(f)


func _let_you_see() -> void:
	if car != null and car.kind == "van":
		car.cockpit.parted.clear()
		car.cockpit.show_things()
		for door: String in ["back_l", "back_r"]:
			car.model.swing(door, 0.0)


func _start(step: String) -> void:
	super(step)
	match step:
		"tilt":
			_take_car()
			_from = car.global_transform
		"peek":
			_pane = "g_rear_r" if _your_side() > 0.0 else "g_rear_l"
			_say(["What have we here~"])
		"put":
			_say(POKES)
		"poke":
			_her.body.brush_hair = false
			_tip = car.to_global(Vector3(0.15, 1.35, 5.2))
			_press = 0.0
		"hook":
			_say(HOOKS)
			_slid = 0.0
			_game.sfx.play("cloth", _p.head(), 2.0, 0.8)
		"lips":
			_say(LIPS)
			_her.body.brush_hair = false
			_maw = Maw.new(_her, _p.camera)
			_game.add_child(_maw)
			_maw.tick(0.0)
		"pour", "tip":
			_slid = 0.0
			_eyes = car.eye()
		"carry":
			_her.body.brush_hair = false
			_say(CARRIES)
			_her._path = _hands._route(_her.body.ground, Finish.AT_TOILET * Kitchen.K)
			_was = _her.body.ground
		"bowl":
			_say(BOWLS)
		"keep":
			_grab_you()


## Where the glass is that she looks through.
func _at_her_eye(gap := 1.5) -> Transform3D:
	if car.kind != "van" or car.place == "front":
		return super(gap)
	# You look up at that window, so she leans it over until you look straight at her.
	var side := _your_side()
	var turn := Basis(Vector3.UP, _her.body.yaw - side * PI / 2.0) * Basis(Vector3.BACK, -side * LEANS)
	var glass := PORTHOLE * Vector3(side, 1, 1)
	var way := (glass - car.eye()).normalized() if car.driven() else Vector3(side, 0, 0)
	return Transform3D(turn, _eye_at - turn * (glass + way * (gap + 0.6)))


# --- Tilted ---------------------------------------------------------------

## She only leans it to one side first, and to the other. Everything in it slides.
func _tilt_step(dt: float) -> bool:
	const LONG := 4.6
	_her._walk(dt, 0.0)
	_her._crouch_goal = 1.0
	_her.body.look_at_point = car.global_position + Vector3(0, 1, 0)
	var lean := 0.30 * smoothstep(0.0, 1.2, time) - 0.52 * smoothstep(2.0, 3.1, time) + 0.22 * smoothstep(3.8, LONG, time)
	var edge := Vector3(-signf(lean), 0, 0)
	var turn := Basis(Vector3.BACK, lean)
	_carry(_from * Transform3D(turn, edge - turn * edge))
	_hold_car()
	if int(time / 0.45) != int((time - dt) / 0.45):
		_game.sfx.play("joint", car.global_position, -3.0, randf_range(0.5, 0.75))
		_shake_you(0.35)
	return time > LONG


# --- Her eye --------------------------------------------------------------

func _peek_step(dt: float) -> bool:
	const LONG := 6.4
	var b := _her.body
	_her._walk(dt, 0.0)
	_eye_at = _eye_at.lerp(_her_eye(), minf(1.0, dt * 2.5))
	_carry(_at_her_eye(lerpf(4.2, 1.5, smoothstep(0.2, 2.4, time))))
	_hold_car()
	b.brush_hair = true
	b.look_at_point = b.eye() + _her._forward() * 30.0
	b.watching = _p.head() if car.driven() else null
	# The curtain slides away by itself, she holds it that much askew.
	car.cockpit.parted[_pane] = smoothstep(1.6, 3.2, time)
	car.cockpit.show_things()
	if time - dt < 1.6 and time >= 1.6:
		_game.sfx.play("cloth", _p.head(), -4.0, 1.2)
	_p.fx.set_layer("carried", 0.1)
	if not car.driven():
		if time > 3.8:
			_say(EMPTY if sure else LEAVES)
			_follow(["away", "set"])
		return false
	_p.mind.hurt((1.5 if time > 2.2 else 0.5) * dt)
	if not _said and time > 3.0:
		_said = true
		_say(PEEKING if _her.hostile else PEEKS)
		_shake_you(0.6)
	if time < LONG:
		return false
	if not _her.hostile:
		_follow(["away", "set"])
		return false
	_her.knows = true
	if _end == "":
		_end = _draw(LIKELY)
	_follow(FOUND[_end].duplicate())
	return false


# --- A finger through the back door ---------------------------------------

## Down on the floor again, with its back to her.
func _put_step(dt: float) -> bool:
	const LONG := 4.2
	const AWAY := 1.5
	var b := _her.body
	_her._walk(dt, 0.0)
	if time <= dt:
		_middle = _beside(b.ground * Vector3(1, 0, 1) + _her._forward() * 8.0 * Kitchen.K, Basis(Vector3.UP, b.yaw))
	var to := _middle + Vector3(0, 0.05, 0)
	_her._crouch_goal = smoothstep(0.0, 1.0, time / LONG)
	_glide(Transform3D(Basis(Vector3.UP, b.yaw), to), time / LONG)
	_hold_car(HOLD * (1.0 - smoothstep(LONG, LONG + 0.4, time)))
	b.look_at_point = car.global_position
	if time > LONG + 0.3:
		# Up from the roof first, then over it to the doors.
		var up := smoothstep(0.0, 0.55, (time - LONG - 0.3) / AWAY)
		var back := smoothstep(0.4, 1.0, (time - LONG - 0.3) / AWAY)
		b.grasp = car.to_global(_hold_at().lerp(REAR + Vector3(0, 0, 3.0), back) + Vector3(0, 5.5 * up, 0))
	if time < LONG + 0.3 + AWAY:
		return false
	b.grasp = null
	b.grasp_yaw = 0.0
	b.plant[0] = to - _her._forward().cross(Vector3.UP) * 2.6 * Kitchen.K - _her._forward() * 1.5 * Kitchen.K
	b.plant[0].y = 0.0
	return true


func _doors(open: float) -> void:
	for door: String in ["back_l", "back_r"]:
		car.model.swing(door, open)
		car.cockpit.parted["g_" + door] = open  # the curtains go with them
	car.cockpit.show_things()


## Her fingertip there, but never into your eyes.
func _finger_to(local: Vector3, dt: float, speed: float) -> void:
	var b := _her.body
	_tip = _tip.move_toward(car.to_global(local), speed * dt)
	var room := b.eye_room(_p.eyes())
	if steps[0] == "poke" and time > 3.4 and room > SNUG * 2.0 and _tip.y > car.to_global(Vector3(0, car.eye().y + 0.14, 0)).y:
		_press = minf(0.35, _press + minf(room, 0.4) * dt)  # down on you
	elif room < SNUG:
		_press = maxf(0.0, _press - (SNUG - room) * minf(1.0, dt * 30.0))
	if room < SNUG:
		_tip.y += (SNUG - room) * minf(1.0, dt * 40.0)
		_tip -= _her._forward() * (SNUG - room) * minf(1.0, dt * 20.0)
	b.probe = _tip
	b.probe_one = true
	b.probe_way = _her._forward()
	b.probe_palm = Vector3.DOWN
	_p.skin_near(maxf(0.01, room))


## It comes in over the bumper, as thick as you are, and feels along the bed.
func _poke_step(dt: float) -> bool:
	const OPENS := 1.6
	const LONG := 8.0
	var b := _her.body
	_her._walk(dt, 0.0)
	_her._crouch_goal = 1.0
	b.look_at_point = _p.head()
	b.watching = _p.head()
	_doors(smoothstep(0.4, OPENS, time))
	if time - dt < 0.4 and time >= 0.4:
		_game.sfx.play("car_door", car.global_position, 2.0, 0.6)
	var eye := car.eye()
	var over := eye.y + FINGER + 0.03 - _press
	var to := Vector3(0.15, 1.35, 4.0)
	if time > OPENS:
		to = Vector3(eye.x * 0.8, over, 2.4)
	if time > 3.4:
		# Right over your face, to and fro.
		to = Vector3(eye.x * 0.7 + 0.12 * sin(time * 2.1), over, 1.55 + 0.25 * sin(time * 1.3))
	_finger_to(to, dt, 1.6)
	b.probe_hook = 0.05 + 0.05 * sin(time * 2.4)
	_p.mind.hurt(1.0 * dt)
	if time > 3.4 and int(time * 2.0) != int((time - dt) * 2.0):
		_shake_you(0.5)
		_game.sfx.play("cloth", _p.head(), -8.0, randf_range(0.7, 1.0))
	return time > LONG


## Bent behind your shoulders, and then you go where it goes.
func _hook_step(dt: float) -> bool:
	const CATCH := 0.9
	const LONG := 3.0
	var b := _her.body
	_her._walk(dt, 0.0)
	b.look_at_point = _p.head()
	b.probe_hook = 0.1 + 0.3 * smoothstep(0.0, CATCH, time)
	_p.fx.set_layer("grip", 0.4 * smoothstep(0.0, CATCH, time))
	_slid = smoothstep(CATCH, LONG, time)
	var eye := car.eye().lerp(Vector3(0.1, 0.95, 4.6), _slid)
	car.shifted = eye
	_finger_to(eye + Vector3(-0.05, FINGER + 0.03, -0.35), dt, 5.0)
	if int(time * 4.0) != int((time - dt) * 4.0) and time > CATCH:
		_game.sfx.play("scrape", _p.head(), -6.0, 0.8)
		_shake_you(0.7)
	if time < LONG:
		return false
	_p.health.damage(BodyHealth.Part.L_ARM, 4.0, "her finger")
	return true


## Out of the seat and between her fingers, with your eyes where they are.
func _grab_you() -> void:
	var head := _p.head()
	car.vacate()
	_p.get_out(head - Vector3(0, 1.5, 0), _p_yaw())
	_p._blink = 3.6  # her fist closes around you, and it is dark in there
	_hands.take_hold()
	_hands.put_head(head)
	_drag = head


func _p_yaw() -> float:
	var f := _p.facing()
	return atan2(-f.x, -f.z)


## Up in front of her, and she has you.
func _keep_step(dt: float) -> bool:
	const LONG := 3.0
	var b := _her.body
	_her._walk(dt, 0.0)
	b.probe = null
	b.plant[0] = null
	b.look_at_point = _p.head()
	b.watching = _p.head()
	b.grasp_thumb = 0.0
	var t := smoothstep(0.7, LONG, time)
	var to := b.ground + _her._forward() * InHand.APART * Kitchen.K + Vector3(0, 2.6 * Kitchen.K, 0)
	var at := _drag.lerp(to, t)
	at.y = lerpf(_drag.y, to.y, smoothstep(0.0, 0.8, t))
	_hands.put_head(at)
	_hands.hold(dt)
	_p.fx.set_layer("grip", 0.4 * (1.0 - t))
	if time < LONG:
		return false
	_give_up_car()
	_done = true
	_her._caught()
	return true


## It stays behind wherever it was.
func _give_up_car() -> void:
	_let_you_see()
	if car.held:
		_let_go()


# --- Into her mouth -------------------------------------------------------

## Upright on its nose, more or less: the back is over `mouth` and points down to it.
func _tail_to(mouth: Vector3, down: float) -> Transform3D:
	var z := (-_her._forward() * cos(down) - Vector3.UP * sin(down)).normalized()
	var y := (Vector3.UP - z * Vector3.UP.dot(z)).normalized()
	var turn := Basis(y.cross(z), y, z)
	return Transform3D(turn, mouth - turn * REAR)


## Away from her eye, round, and its back doors open on what is there.
func _lips_step(dt: float) -> bool:
	const LONG := 4.0
	var b := _her.body
	_her._walk(dt, 0.0)
	b.look_at_point = b.eye() + _her._forward() * 30.0 + Vector3(0, 6.0 * smoothstep(1.0, 3.0, time) * Kitchen.K, 0)
	_maw.gape = smoothstep(1.6, 3.2, time)
	_maw.tick(dt)
	if time > 2.4:
		_maw.lick(Vector3(0.10 * sin(time * 2.0), -0.10, 0.12), Vector3(0, 0.1, 1.0), 4.0)
	var out := lerpf(2.6, 0.62, smoothstep(0.35, 1.0, time / LONG))
	_glide(_tail_to(_maw.at(Vector3(0, 0.12, out)), 0.55), time / LONG * 1.25)
	_hold_car()
	b.grasp_yaw = 0.0
	_doors(smoothstep(1.4, 2.6, time))
	if time - dt < 1.4 and time >= 1.4:
		_game.sfx.play("car_door", car.global_position, 2.0, 0.6)
	_p.mind.hurt(1.5 * dt)
	return time > LONG + 1.2


## She shakes it like the last sweet in the box, and you slide.
func _pour_step(dt: float) -> bool:
	const SHAKES_FOR := 4.2
	const FALLS := 1.1
	var b := _her.body
	_her._walk(dt, 0.0)
	b.look_at_point = b.eye() + _her._forward() * 30.0 + Vector3(0, 6.0 * Kitchen.K, 0)
	_maw.gape = 1.0
	_maw.tick(dt)
	_maw.lick(Vector3(0.05 * sin(time * 5.0), -0.12, 0.10), Vector3(0, 0.2, 1.0), 6.0)
	var knock := absf(sin(time * 7.0))
	if time < SHAKES_FOR:
		var to := _tail_to(_maw.at(Vector3(0, 0.12, 0.62)), 0.55 + 0.30 * smoothstep(0.0, SHAKES_FOR, time))
		to.origin += to.basis.z * 0.45 * knock
		_carry(to)
		_hold_car()
		b.grasp_yaw = 0.0
		if int(time * 7.0 / PI) != int((time - dt) * 7.0 / PI):
			_game.sfx.play("car_bump", car.global_position, -2.0, randf_range(0.8, 1.2))
			_shake_you(1.0)
			_slid = minf(1.0, _slid + 0.13)
			_p.health.damage(BodyHealth.Part.L_ARM + _her.rng.randi() % 4, 2.0, "being shaken out of a van")
		_eyes = _eyes.lerp(car.eye().lerp(REAR - Vector3(0, 0.1, 0.35), _slid), minf(1.0, dt * 9.0))
		car.shifted = _eyes
		return false
	if car.driven():
		_grab_you()
		_game.sfx.play("squelch", _p.head(), 2.0, 0.8)
	var t := (time - SHAKES_FOR) / FALLS
	_p.dive = smoothstep(0.0, 0.8, t)
	_hands.put_head(_drag.lerp(_maw.at(Tasting.UNDER), smoothstep(0.0, 1.0, t)))
	_hold_car()
	b.grasp_yaw = 0.0
	if t < 1.0:
		return false
	if doom == "":
		doom = _draw(DOOMS)
	var what := doom
	doom = ""
	_put_aside()
	_done = true
	_game.poured_out(what)
	return true


## The van is on the floor next to her. You have other things to look at.
func _put_aside() -> void:
	var b := _her.body
	_let_you_see()
	b.grasp = null
	b.grasp_close = 0.0
	var right := _her._forward().cross(Vector3.UP)
	for side: float in [1.0, -1.0]:
		var at := b.ground + (right * 5.5 * side + _her._forward() * 2.0) * Kitchen.K
		if _her.kitchen.can_stand(at) or side < 0.0:
			car.global_transform = Transform3D(Basis(Vector3.UP, b.yaw + 0.7), Vector3(at.x, 0.4, at.z))
			break
	_let_go()


# --- And away with it -----------------------------------------------------

## Past the rooms you know, with her face in the window.
func _carry_step(dt: float) -> bool:
	var b := _her.body
	var facing := b.yaw
	_her._walk(dt, WALKS * Kitchen.K * smoothstep(1.0, 2.5, time))
	b.yaw = rotate_toward(facing, b.yaw, InHand.TURN * dt)
	InHand.swing_doors(_game, dt)
	_eye_at += (b.ground - _was) * Vector3(1, 0, 1)
	_was = b.ground
	_eye_at = _eye_at.lerp(_her_eye(), minf(1.0, dt * 2.0))
	_carry(_at_her_eye(lerpf(1.5, 5.4, smoothstep(0.0, 1.6, time))))
	_hold_car()
	b.look_at_point = _p.head() if fmod(time, 7.0) < 3.5 else b.ground + _her._forward() * 30.0 * Kitchen.K + Vector3(0, b.eye().y, 0)
	b.watching = null
	if int(time / 6.0) != int((time - dt) / 6.0) and _her.quiet(0.4):
		_say(Finish.THERE)
	if not _her._path.is_empty() and time < 50.0:
		return false
	b.yaw = rotate_toward(b.yaw, 0.0, InHand.TURN * 1.3 * dt)
	return absf(angle_difference(b.yaw, 0.0)) < 0.02 and _her._speed < 0.5


## Tail down over the open bowl, and the doors swing open under you.
func _bowl_step(dt: float) -> bool:
	const LONG := 3.6
	var b := _her.body
	_her._walk(dt, 0.0)
	_her._crouch_goal = 0.25 * smoothstep(0.0, LONG, time)
	b.look_at_point = car.global_position
	_glide(_over_bowl(0.0), time / LONG)
	_hold_car()
	b.grasp_yaw = 0.0
	_doors(smoothstep(LONG - 0.8, LONG + 0.4, time))
	if time - dt < LONG - 0.8 and time >= LONG - 0.8:
		_game.sfx.play("car_door", car.global_position, 2.0, 0.6)
	return time > LONG + 1.0


func _over_bowl(knock: float) -> Transform3D:
	return _tail_to((Bathroom.BOWL + Vector3(0, 4.6, 0)) * Kitchen.K + Vector3(0, knock, 0), 1.15)


func _tip_step(dt: float) -> bool:
	const LONG := 3.4
	var b := _her.body
	_her._walk(dt, 0.0)
	b.look_at_point = car.global_position
	_carry(_over_bowl(0.5 * absf(sin(time * 7.0))))
	_hold_car()
	b.grasp_yaw = 0.0
	if int(time * 7.0 / PI) != int((time - dt) * 7.0 / PI):
		_game.sfx.play("car_bump", car.global_position, -2.0, randf_range(0.8, 1.2))
		_shake_you(1.0)
		_slid = minf(1.0, _slid + 0.16)
	_eyes = _eyes.lerp(car.eye().lerp(REAR + Vector3(0, 0, 0.3), _slid), minf(1.0, dt * 9.0))
	car.shifted = _eyes
	if time < LONG:
		return false
	_grab_you()
	_put_aside()
	_done = true
	_game.poured_out("toilet")
	return true


# --- At night -------------------------------------------------------------

## What happens while you sleep in it: "" for nothing, "found", or "away" when she only
## tidied it up with you in it.
func night(c: Car) -> String:
	if _cars.garage.holds(c.global_position) or Kitchen.in_hole(c.global_position):
		return ""
	var chance := FINDS.x if _her.kitchen.is_covered(c.global_position) else FINDS.y
	chance *= (1.5 if c.lights else 1.0) * (1.3 if c.cockpit.curtains < 0.5 else 1.0)
	if _her.rng.randf() > chance:
		return ""
	return "away" if not _her.hostile or _her.rng.randf() < TIDIES else "found"


## Morning, and it moves.
func wake(c: Car) -> void:
	car = c
	var at := _stand_by(c.global_position)
	_her.stage(at, c.global_position, 1.0)
	_her.enabled = true
	_her._set_state(Friend.State.ROUTINE)
	sure = false
	_end = ""
	come(c, LOOKS.duplicate())


## Somewhere else altogether, where toys belong.
func tidy(c: Car) -> void:
	var from: Vector3 = c.global_position
	var spots := AWAY.filter(func(s: Vector3) -> bool: return (s * Kitchen.K).distance_to(from) > 20.0 * Kitchen.K)
	spots.shuffle()
	var space := _game.get_world_3d().direct_space_state
	for s: Vector3 in spots:
		var top := s * Kitchen.K + Vector3(0, 14.0 * Kitchen.K, 0)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(top, s * Kitchen.K - Vector3(0, 1, 0), Layers.WORLD))
		if hit.is_empty() or (hit.normal as Vector3).y < 0.95:
			continue
		c.global_transform = Transform3D(Basis(Vector3.UP, _her.rng.randf() * TAU), hit.position + Vector3(0, 0.05, 0))
		c.linear_velocity = Vector3.ZERO
		c.angular_velocity = Vector3.ZERO
		c.parked_at = c.global_position
		return
