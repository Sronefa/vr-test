class_name Sofa
extends Node
## Her time in front of the television. She walks in, drops onto the sofa, eats popcorn and
## puts her bare heels up on the table, next to what is left there. The film drowns out much
## of what you do, but she still has eyes. Positions are in layout units.

enum Phase { OUT, GOING, SITTING, WATCHING, RISING }

const SEAT := Vector3(70, 0, 84)
const FEET := Vector3(70, 0, 75.4)
const STAND := Vector3(70, 0, 74)
const HEELS := Vector3(70, 9.4, 66.7)  # the middle of her soles when her heels rest on the table
const TILT := 1.25
const HEEL := 1.35  # radius of what a heel comes down on
const LASTS := 85.0
const UP_AT := 7.0
const DOWN_AT := 50.0
const LIFT := 1.5
const SITS := 1.8
const FORCE := 260.0
const LINES := ["Haha!", "No, don't go in there!", "It's right behind you, dummy.", "Ooh, I love this part.", "Why is it always the tiny ones?"]

var phase := Phase.OUT
var feet_up := 0.0  # 1 while they rest on the table
var _t := 0.0
var _bite := 0.0
var _line := 0.0
var _from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _moving := false
var _friend: Friend


func go(f: Friend) -> void:
	_friend = f
	phase = Phase.GOING
	_t = 0.0
	feet_up = 0.0
	f._path = f.kitchen.path(f.body.ground, STAND * Kitchen.K)


func sitting() -> bool:
	return phase in [Phase.SITTING, Phase.WATCHING]


## She is needed somewhere else at once.
func leave() -> void:
	if phase == Phase.OUT:
		return
	phase = Phase.OUT
	feet_up = 0.0
	_friend.body.foot_lay = [null, null]
	_friend.kitchen.living.lounge.switch_tv(false)


func _next(p: Phase) -> void:
	phase = p
	_t = 0.0


func tick(dt: float) -> void:
	_t += dt
	var f := _friend
	var body := f.body
	var k := Kitchen.K
	match phase:
		Phase.GOING:
			body.look_at_point = body.ground + (f._forward() * 30.0 + Vector3(0, 12, 0)) * k
			f._walk(dt, 8.0 * k)
			if f._path.is_empty():
				var north := body.ground + Vector3(0, 0, -20) * k
				f._face(north, dt)
				if f._facing(north) and f._speed < 1.0 and f._swing_foot < 0:
					_from = [body.feet[0], body.feet[1], body.ground]
					f.say("Shh, it's starting~", 3.0)
					_next(Phase.SITTING)
		Phase.SITTING:
			var t := smoothstep(0.0, 1.0, minf(1.0, _t / SITS))
			body.sit = t
			body.yaw = rotate_toward(body.yaw, 0.0, dt * 2.6)
			body.ground = _from[2].lerp(SEAT * k, t)
			body.look_at_point = Vector3(75, 16, 36) * k
			for i in 2:
				body.feet[i] = _from[i].lerp(_floor_foot(i), t)
				body.foot_yaw[i] = lerp_angle(body.foot_yaw[i], 0.0, t)
			if _t >= SITS:
				f.sfx.play("thud", SEAT * k, 4.0, 0.7)
				_flatten()
				var lounge := f.kitchen.living.lounge
				lounge.switch_tv(true)
				lounge.music = 0.0
				if f.kitchen.evening:
					lounge.light_candle()
				_bite = 4.0
				_line = 14.0
				_next(Phase.WATCHING)
		Phase.WATCHING:
			_watch(dt)
		Phase.RISING:
			var t := smoothstep(0.0, 1.0, minf(1.0, _t / 1.4))
			body.sit = 1.0 - t
			body.ground = (SEAT * k).lerp(STAND * k, t)
			if _t >= 1.4:
				body.sit = 0.0
				_done()


func _watch(dt: float) -> void:
	var f := _friend
	var body := f.body
	var k := Kitchen.K
	body.sit = 1.0
	body.yaw = 0.0
	body.ground = SEAT * k
	body.look_at_point = Vector3(75 + 3.0 * sin(_t * 0.4), 16, 36) * k
	# Popcorn, from her lap to her mouth.
	var lap := Vector3(71, 12.5, 78.5) * k
	var mouth := body.eye() + Vector3(0, -1.6, -3.4) * k
	body.reach_point = lap.lerp(mouth, 0.5 - 0.5 * cos(_t * 1.3))
	_bite -= dt
	if _bite <= 0.0:
		_bite = f.rng.randf_range(6.0, 12.0)
		f.sfx.play("munch", body.eye(), -4.0, 0.9)
		f.dropped_crumb.emit(Vector3(f.rng.randf_range(64.0, 78.0), 10.0, f.rng.randf_range(70.5, 77.5)) * k)
	_line -= dt
	if _line <= 0.0 and f.quiet():
		_line = f.rng.randf_range(14.0, 24.0)
		f.say(LINES[f.rng.randi() % LINES.size()], 3.0)
	var found := f.hostile and f.suspicion.level >= Suspicion.Level.SEARCHING
	var up := _t > UP_AT and _t < DOWN_AT and not found
	_move_feet(dt * (1.8 if found else 1.0), up)
	if f.state != Friend.State.SOFA:
		return  # a foot came down on you
	if (found or _t > LASTS) and feet_up <= 0.0:
		body.reach_point = null
		f.say(("I SAW that." if f.knows else "Eek! What was that?!") if found else "That was a good one~", 3.0)
		_next(Phase.RISING)


## Both heels go up on the table, and later both feet come down flat on the floor.
func _move_feet(dt: float, up: bool) -> void:
	var body := _friend.body
	var k := Kitchen.K
	var goal := 1.0 if up else 0.0
	var before := feet_up
	feet_up = move_toward(feet_up, goal, dt / LIFT)
	if feet_up == before and feet_up == 0.0:
		body.foot_lay = [null, null]
		for i in 2:
			body.feet[i] = _floor_foot(i)
		return
	for i in 2:
		# One after the other.
		var t := smoothstep(0.0, 1.0, clampf(feet_up * 1.5 - 0.5 * i, 0.0, 1.0))
		var at := _floor_foot(i).lerp((HEELS + Vector3(_side(i), 0, 0)) * k, t)
		at.y += 3.2 * k * sin(t * PI)
		body.feet[i] = at
		body.foot_yaw[i] = 0.0
		var sway := 0.05 * sin(_t * 1.9 + i)  # her toes keep time
		body.foot_lay[i] = Basis(Vector3.RIGHT, (TILT + sway * feet_up) * t) if t > 0.0 else null
	if feet_up == before:
		return
	if feet_up == 1.0:
		_heels_down()
	elif feet_up == 0.0:
		body.foot_lay = [null, null]
		for i in 2:
			body.feet[i] = _floor_foot(i)
			_friend._land_foot(i, Friend.WALK_FORCE, "footstep")
			if _friend.state != Friend.State.SOFA:
				return


static func _side(i: int) -> float:
	return 1.9 if i == 1 else -1.9


static func _floor_foot(i: int) -> Vector3:
	return (FEET + Vector3(_side(i), 0, 0)) * Kitchen.K


## Where a heel rests on the table.
static func heel(i: int) -> Vector3:
	return Vector3(HEELS.x + _side(i), Living.TABLE, HEELS.z + 0.8)


func _heels_down() -> void:
	var f := _friend
	var p := f.player.global_position / Kitchen.K
	f.sfx.play("thud", heel(0) * Kitchen.K, 0.0, 1.3)
	f.sfx.play("slap", heel(1) * Kitchen.K, -4.0, 0.6)
	for i in 2:
		var d := p - heel(i)
		if absf(d.y) < 1.0 and Vector2(d.x, d.z).length() < HEEL:
			_hurt(1.0, "her heels, on the table")
			return


## Anyone on the seat, and anyone who stood under it when the springs came down.
func _flatten() -> void:
	var player := _friend.player
	var p := player.global_position / Kitchen.K
	if absf(p.x - SEAT.x) > 4.2 or p.z < 79.0 or p.z > 89.0:
		return
	if p.y > Living.CUSHION - 0.6 and p.y < Living.CUSHION + 5.0:
		_hurt(1.0, "her, sitting down")
	elif p.y < 1.0 and not player.prone:
		for h in player.hands:
			h.buzz(1.0, 0.5)
		player.sfx.play("crack", player.head(), 2.0)
		player.health.damage(BodyHealth.Part.HEAD, 16.0, "the springs of the sofa")
		player.health.damage(BodyHealth.Part.THORAX, 34.0, "the springs of the sofa")
		if not player.health.dead:
			player.knock_down()
			player.hinted.emit("The springs! Stay flat while she sits here.")


func _hurt(cover: float, source: String) -> void:
	var player := _friend.player
	if not player.active or player.health.dead:
		return
	for h in player.hands:
		h.let_go()
		h.buzz(1.0, 0.6)
	player.sfx.play("crush", player.head(), 3.0, 0.9)
	var all: Array[float] = []
	all.resize(7)
	all.fill(cover)
	player.health.crush(all, FORCE, source)


func _done() -> void:
	var f := _friend
	f.body.reach_point = null
	var hunting := f.hostile and f.suspicion.level >= Suspicion.Level.SEARCHING
	f._set_state(Friend.State.INVESTIGATE if hunting else Friend.State.ROUTINE)  # which calls leave()
