class_name Rest
extends RefCounted
## Taking a break in one of your poses. The other ones are in pose.gd and the files next to
## it; the first is here: sitting with your soles together, knees out, legs in a
## circle in front of you. Your real hands do the rest. Pull on a shin to stretch that leg,
## pull off a shoe, rub a sore foot. All of it gives back some of your mind.
## Everything is measured from where you sit, so a carried house carries your seat along.

enum Kind { CIRCLE, BACK, HUG, EDGE, CALM, TIDY, WALL, DOODLE, ROUTINE }
enum Hold { NONE, LEG, SHOE, LOOSE, FOOT }

const EYE := 0.74  # metres above the floor, without a model to measure
const SEAT := 0.1  # your hip joints above the floor, for someone 1.6 m tall
const EYES := Vector2(0.38, 0.95)  # how low and high your own head can take them from there
const REACH := {Hold.LEG: 0.17, Hold.SHOE: 0.16, Hold.LOOSE: 0.2, Hold.FOOT: 0.15}
const PULL := 0.13  # metres until a shoe comes off
const STRAIGHT := Vector2(0.72, 0.9)  # of a leg's length: no stretch yet, and a full one
const STRETCH_TIME := 4.0
const STRETCHED := 5.0  # points of mind for each leg
const RUB := Vector2(0.12, 1.6)  # metres a second: slower is only holding, faster is no massage
const RUB_TIME := 14.0
const RUBBED := 14.0  # points of mind for a foot as sore as it gets
const SORE_AFTER := 400.0  # metres on foot until stiff legs and sore feet are at their worst
const UP := 0.6  # stick
const SCARED := 0.4  # fear never takes more than the rest of this from your meditation
const EASE := 30.0  # points of mind that all the other poses give before you need a walk
const GAP := 0.42  # from your hips to your feet, for someone 1.6 m tall
const ROOM := Vector3(0.7, 0.3, 0.6)

var on := false
var soon := -1  # what you sit down to as soon as you stand on something
var now: Pose  # null while you sit in the circle
var ease := 0.6  # 0 as calm as a break can make you, 1 longing for one
var way := Vector3.FORWARD
var sore: Array[float] = [0.6, 0.6]  # 0 rested, 1 aching
var stiff: Array[float] = [0.6, 0.6]
var bare: Array[bool] = [false, false]
var held: Array[int] = [Hold.NONE, Hold.NONE]  # by hand
var _foot: Array[int] = [0, 0]  # which foot each hand holds
var _from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]  # where the hand took hold, from the seat
var _leg_from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var ankles: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]  # from the seat
var shoes: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]  # loose ones, from the seat
var _p: Player
var _push := 0.0
var _falling := 0.0
var _rising := 0.0  # seconds until you are up
var _beat := 0.0
var _told := {}


func _init(player: Player) -> void:
	_p = player


## False, with a word why, if you can't sit here now.
func sit() -> bool:
	return begin(Kind.CIRCLE)


func kind() -> int:
	return -1 if not on else (now.kind if now != null else Kind.CIRCLE)


static func pose_of(which: int) -> Pose:
	match which:
		Kind.BACK: return Pose.Back.new()
		Kind.HUG: return Pose.Hug.new()
		Kind.EDGE: return Pose.Edge.new()
		Kind.CALM: return Pose.Calm.new()
		Kind.TIDY: return Pose.Tidy.new()
		Kind.WALL: return Pose.Wall.new()
		Kind.DOODLE: return Doodle.new()
		Kind.ROUTINE: return Routine.new()
	return null


func begin(which: int) -> bool:
	if on and kind() == which:
		return true
	leave()
	var next := pose_of(which)
	if next != null:
		next.kind = which
		next.r = self
		next.p = _p
	var why := _refusal(next)
	if why != "":
		_p.hinted.emit(why)
		return false
	for h in _p.hands:
		h.let_go()
	way = _p.facing()
	_push = 0.0
	_falling = 0.0
	_rising = 0.0
	_told.clear()
	held = [Hold.NONE, Hold.NONE]
	if next != null:
		why = next.begin()
		if why != "":
			_p.hinted.emit(why)
			return false
	now = next
	on = true
	_p.prone = false
	_p.crouched = false
	for k in 2:
		ankles[k] = home(k)
	_p.sat_down()
	_p.hinted.emit(now.tip if now != null else "Squeeze a shin and pull: stretch\nSqueeze a shoe and pull: take it off\nRub a bare foot: calm down\nMove or jump: get up")
	return true


## Why you can't take a break now, or nothing.
func _refusal(next: Pose) -> String:
	if _p.held:
		return "Not while she holds you"
	if _p.is_pinned:
		return "Not while you are pinned down"
	if _p.glued:
		return "You are stuck fast"
	if _p.limp or _p.floored > 0.0:
		return "You can't move"
	if not _p.active or _p.riding:
		return "You can't do that now"
	if not _p.is_on_floor():
		return "You need solid ground for that"
	# Sitting still to breathe is the one thing you can do on ruined legs.
	if _p.health.locomotion() == BodyHealth.Move.CRAWL and not next is Pose.Calm:
		return "Your legs are too hurt for that"
	if _p.stuck > 0.0:
		return "Your foot is stuck"
	if _p.prone and (next != null and not next.low) and not _p._room_to_stand():
		return "There is no room to stand here"
	if next == null and not room(way_now() * (ROOM.z / 2.0 + 0.1), ROOM):
		return "There is no room for your legs here"
	return ""


func way_now() -> Vector3:
	return _p.facing()


## Shoes go back on by themselves: nobody wants to look for them with her around.
func leave() -> void:
	if not on:
		return
	on = false
	if now != null:
		now.end()
	now = null
	bare = [false, false]
	held = [Hold.NONE, Hold.NONE]
	for h in _p.hands:
		h.around = 0.0
	_p.stood_up()


func fresh() -> void:
	leave()
	ease = 0.6
	_p.health.stamina_modifiers.erase("limber")
	sore = [0.6, 0.6]
	stiff = [0.6, 0.6]


## Feet get sore and legs get stiff from walking.
func walked(metres: float) -> void:
	for k in 2:
		sore[k] = minf(1.0, sore[k] + metres / SORE_AFTER)
		stiff[k] = minf(1.0, stiff[k] + metres / SORE_AFTER)
	ease = minf(1.0, ease + metres / SORE_AFTER)


## Is there space for a box of this size on the floor, its middle at `off` from you?
func room(off: Vector3, box: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var shape := BoxShape3D.new()
	shape.size = box
	q.shape = shape
	q.transform = Transform3D(Basis.looking_at(_p.facing()), _p.global_position + off + Vector3(0, box.y / 2.0 + 0.08, 0))
	q.collision_mask = _p.ground_layer
	return _p.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## Down on the floor, with your eyes far below where they are when you stand.
func low() -> bool:
	return on and (now == null or now.low)


func trunk() -> Pose.Trunk:
	return now.trunk if now != null else Pose.Trunk.SIT


## Your hip joints above the floor, for someone 1.6 m tall.
func seat() -> float:
	return now.seat if now != null else SEAT


## How low and high your own head can take your eyes.
func eyes() -> Vector2:
	return now.eyes if now != null else EYES


## How easily she sees you, next to someone who stands.
func shows() -> float:
	return 1.0 if not on else (now.shows() if now != null else 0.7)


## How much of what wears your mind down still gets to you.
func shelter() -> float:
	return now.shelter() if on and now != null else 1.0


## How far you are from everything around you, 0 to 1. At 1 nothing warns you of her.
func away() -> float:
	return now.away() if on and now != null else 0.0


## Metres from your eyes to what the game tells you, so that it covers nothing you need.
func hint_height() -> float:
	return 0.62 if kind() == Kind.CALM else -0.15


## Her steps shake the floor, by 0 to 1.
func shaken(force: float) -> void:
	if on and now != null:
		now.shaken(force)


func side(k: int) -> Vector3:
	return way.cross(Vector3.UP) * (1.0 if k == 1 else -1.0)


func size() -> float:
	return _p.own.tall / 1.6 if _p.own != null else 1.0


## Where an ankle rests in the circle.
func home(k: int) -> Vector3:
	var sole := _p.own.rig.ankle_height if _p.own != null and not bare[k] else 0.07 * size()
	return way * GAP * size() + side(k) * (sole + 0.012) + Vector3(0, 0.06 * size(), 0)


## Your eyes when you sit up straight.
func eye() -> float:
	if now != null:
		return now.eye()
	return SEAT * size() + _p.own.sitting_height() if _p.own != null else EYE


func leg_length() -> float:
	return _p.own.rig.leg[0] + _p.own.rig.leg[1] if _p.own != null else 0.85


func hip(k: int) -> Vector3:
	return side(k) * 0.08 * size() + Vector3(0, SEAT * size(), 0)


## 0 with the leg bent, 1 with it stretched out.
func stretch(k: int) -> float:
	return smoothstep(STRAIGHT.x, STRAIGHT.y, ankles[k].distance_to(hip(k)) / leg_length())


## Down, or out in front of you, from the ankle to the toes.
func toes(k: int) -> Vector3:
	return way.lerp(Vector3.UP, stretch(k)).normalized()


## From the seat to a hand.
func _at(h: Hand) -> Vector3:
	return h.global_position - _p.global_position


func _foot_gap(k: int, at: Vector3) -> float:
	return at.distance_to(Geometry3D.get_closest_point_to_segment(at, ankles[k], ankles[k] + toes(k) * 0.17 * size()))


func _shin_gap(k: int, at: Vector3) -> float:
	var knee := ankles[k].lerp(hip(k), 0.5) + side(k) * 0.3 * (1.0 - stretch(k)) * size() + Vector3(0, 0.08, 0)
	if _p.own != null:
		knee = _p.own.rig.joint(OwnBody.SIDES[k] + "LowerLeg") - _p.global_position
	return at.distance_to(Geometry3D.get_closest_point_to_segment(at, ankles[k].lerp(knee, 0.3), knee))


## What a closing hand gets hold of here. False if it is nothing of yours.
func take(h: Hand) -> bool:
	if not on:
		return false
	if now != null:
		return now.take(h)
	var at := _at(h)
	var best := Hold.NONE
	var near := INF
	for k in 2:
		var gaps := {Hold.LEG: _shin_gap(k, at), Hold.FOOT if bare[k] else Hold.SHOE: _foot_gap(k, at)}
		if bare[k] and _has_shoes() and _holder(Hold.LOOSE, k) < 0:
			gaps[Hold.LOOSE] = at.distance_to(shoes[k].origin)
		for what: int in gaps:
			if gaps[what] < REACH[what] and gaps[what] < near:
				near = gaps[what]
				best = what
				_foot[h.index] = k
	if best == Hold.NONE or best == Hold.SHOE and not _has_shoes():
		return false
	held[h.index] = best
	h.around = 0.5
	_from[h.index] = at
	_leg_from[h.index] = ankles[_foot[h.index]]
	h.buzz(0.4, 0.05)
	return true


func let_go(h: Hand) -> void:
	if now != null:
		now.let_go(h)
		return
	var what := held[h.index]
	var k := _foot[h.index]
	held[h.index] = Hold.NONE
	h.around = 0.0
	if what != Hold.LOOSE:
		return
	if _foot_gap(k, _at(h)) < REACH[Hold.LOOSE]:
		bare[k] = false
		_p.sfx.play("pat", h.global_position, -10.0, 0.8)
		return
	# It stands on the floor below your hand, within reach.
	var spot := _at(h) * Vector3(1, 0, 1)
	spot = spot.limit_length(0.65)
	var apart := side(k) * 0.32 + way * 0.25
	if spot.distance_to(way * GAP * size()) < 0.25 or spot.length() < 0.25:
		spot = apart * 1.3
	shoes[k] = _dropped(k, spot)
	_p.sfx.play("pat", h.global_position, -8.0, 0.7)


## Fallen over on its outside, toes ahead.
func _dropped(k: int, spot: Vector3) -> Transform3D:
	var tipped := Basis(way, PI / 2.0 * (1.0 if k == 1 else -1.0)) * Basis.looking_at(way)
	return Transform3D(Basis(Vector3.UP, 0.3 if k == 0 else -0.3) * tipped, spot + Vector3(0, 0.06 * size(), 0))


func _has_shoes() -> bool:
	return _p.own != null and _p.own.has_shoes()


func _holder(what: int, k: int) -> int:
	for i in 2:
		if held[i] == what and _foot[i] == k:
			return i
	return -1


func tick(dt: float) -> void:
	_p.velocity = Vector3(_p.push.x, _p.velocity.y - Player.GRAVITY * dt, _p.push.z)
	_p.move_and_slide()
	_falling = 0.0 if _p.is_on_floor() else _falling + dt
	_push = _push + dt if _p.raw_stick().length() > UP and not _p.playing else 0.0
	if _falling > 0.25:
		leave()
		return
	if _push > 0.12:
		rise()
		if not on:
			return
	if _rising > 0.0:
		_rising -= dt
		if _rising <= 0.0:
			leave()
			return
	_p.health.rest(dt)
	_beat -= dt
	if now != null:
		now.tick(dt, _p.flat and Input.is_key_pressed(KEY_E))
		return
	for k in 2:
		_move_leg(k, dt)
	for h in _p.hands:
		_use(h, dt)
	if _p.flat and Input.is_key_pressed(KEY_E):
		_by_key(dt)


## Up again because you want to, which can take a moment.
func rise() -> void:
	if now == null or now.slow <= 0.0:
		leave()
	elif _rising <= 0.0:
		_rising = now.slow


## A leg follows the hand that pulls it, and folds back when you let go.
func _move_leg(k: int, dt: float) -> void:
	var i := _holder(Hold.LEG, k)
	var want := home(k)
	if i >= 0:
		want = _leg_from[i] + (_at(_p.hands[i]) - _from[i]) * 1.15
		var out := want - hip(k)
		want = hip(k) + out.normalized() * clampf(out.length(), leg_length() * 0.4, leg_length() * 0.96)
		want.y = clampf(want.y, 0.06 * size(), 0.6)
	else:
		i = _holder(Hold.SHOE, k)
		if i >= 0:
			want += (_at(_p.hands[i]) - _from[i]).limit_length(PULL) * 0.3
	ankles[k] = ankles[k].lerp(want, 1.0 - exp(-dt * (16.0 if i >= 0 else 4.0)))
	if _holder(Hold.LEG, k) >= 0 and stretch(k) > 0.7 and stiff[k] > 0.0:
		var before := stiff[k]
		stiff[k] = maxf(0.0, stiff[k] - dt / STRETCH_TIME)
		_soothe((before - stiff[k]) * STRETCHED)
		if _beat <= 0.0:
			_beat = 0.5
			_p.hands[_holder(Hold.LEG, k)].buzz(0.25, 0.06)
		if stiff[k] <= 0.0:
			tell("stretch%d" % k, "That leg feels looser.")


func _use(h: Hand, dt: float) -> void:
	var i := h.index
	var k := _foot[i]
	if held[i] == Hold.SHOE:
		var pulled := _at(h).distance_to(_from[i])
		h.buzz(clampf(pulled / PULL, 0.0, 1.0) * 0.3, 0.03)
		if pulled > PULL:
			_take_off(k)
			held[i] = Hold.LOOSE
			h.buzz(0.7, 0.1)
	if held[i] not in [Hold.NONE, Hold.FOOT] or h.item != null:
		return
	for f in 2:
		if bare[f] or not _has_shoes():
			if _foot_gap(f, _at(h)) < REACH[Hold.FOOT] and h.velocity.length() > RUB.x and h.velocity.length() < RUB.y:
				_rub(f, dt, h)
				return


func _take_off(k: int) -> void:
	bare[k] = true
	_p.sfx.play("pop", _p.global_position + ankles[k], -10.0, 0.7)
	tell("bare", "Your poor feet.\nRub them with your hands.")


func _rub(k: int, dt: float, h: Hand) -> void:
	if sore[k] <= 0.0:
		return
	var before := sore[k]
	sore[k] = maxf(0.0, sore[k] - dt / RUB_TIME)
	_soothe((before - sore[k]) * RUBBED)
	if _beat <= 0.0:
		_beat = 0.35
		h.buzz(0.15, 0.05)
		_p.sfx.play("crawl", _p.global_position + ankles[k], -26.0, 1.3)
	if sore[k] <= 0.0:
		tell("rub%d" % k, "That foot has stopped aching.")


## What the other poses share: they stop helping until you have been on your feet again.
func unwind(points: float) -> void:
	if ease <= 0.0:
		tell("ease", "That is as calm as you get.\nGo for a walk first.")
		return
	var before := ease
	ease = maxf(0.0, ease - points / EASE)
	_soothe((before - ease) * EASE)


## Meditating: the same, but it never stops helping.
func clear_up(points: float) -> void:
	var calm := _calm()
	if calm < SCARED:
		tell("dread", "You are scared. Keep breathing:\nit goes slower, but it works.")
	_p.mind.soothe(points * maxf(calm, SCARED) * (Headphones.CALM if Headphones.inside(_p.head()) else 1.0))


## How little she frightens you: 1 not at all.
func _calm() -> float:
	return 1.0 - clampf(_p.dread * 1.6, 0.0, 1.0)


## You can't unwind while she is close.
func _soothe(points: float) -> void:
	var calm := _calm()
	if calm < 0.3:
		tell("dread", "You are too scared to relax.")
	_p.mind.soothe(points * calm)


func tell(what: String, text: String) -> void:
	if not _told.has(what):
		_told[what] = true
		_p.hinted.emit(text)


## Without a headset: hold E. Shoes off, then both feet.
func _by_key(dt: float) -> void:
	for k in 2:
		if _has_shoes() and not bare[k]:
			_take_off(k)
			shoes[k] = _dropped(k, side(k) * 0.42 + way * 0.32)
			return
	_rub(0 if sore[0] > 0.0 else 1, dt, _p.hands[0])


## Turning with the stick turns you on the spot.
func turned(angle: float) -> void:
	if now != null and now.fixed:
		return
	var turn := Basis(Vector3.UP, angle)
	way = turn * way
	for k in 2:
		ankles[k] = turn * ankles[k]
		shoes[k] = Transform3D(turn, Vector3.ZERO) * shoes[k]


## Where a loose shoe is in the world: its sole's middle, or in the hand that holds it.
func shoe_at(k: int) -> Transform3D:
	var i := _holder(Hold.LOOSE, k)
	if i < 0:
		return Transform3D(shoes[k].basis, _p.global_position + shoes[k].origin)
	var h := _p.hands[i]
	var grip := h.fingers()
	# Held by the heel, toes away from you.
	return Transform3D(Basis.looking_at(grip.x, -grip.z.cross(grip.x) if absf(grip.x.y) > 0.9 else Vector3.UP), h.global_position + grip.x * 0.05 - Vector3(0, 0.08, 0))
