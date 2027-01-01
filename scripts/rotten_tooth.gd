class_name RottenTooth
extends RefCounted
## She bites, and you slip into the hole in her bad molar. There you stay for the rest of the
## day, up to your shoulders in old food, with one arm free. Her tongue knows that something is
## stuck there. She has lunch, and she drinks. In the evening she takes a toothpick.

const SEAT := Vector3(0.43, 0.005, -0.66)  # your eyes, in mouth space
const LOOKS := 2.56  # radians you are turned round by, out to the light
const IN := 3.4  # seconds until you are stuck
const LUNCH := 19.0
const MEAL := 15.0
const DRINKS := 38.0
const FLOODS := 9.0
const NIGHT := 60.0
const PICK := 78.0
const DIGS := 91.0
const OUT := 94.0
const OVER := 100.5
const FEELS := [[8.0, 14.5], [48.0, 57.0], [70.0, 75.0]]  # her tongue, from and until
const HIGH := 0.2  # how high it stands in there when she drinks
const ROOM := 0.055  # between your eyes and the molar above you
const HOURS := 0.45  # of a day that go by
const PINE := Color("d9b47a")
const CAUSE := "the rotten tooth"

var time := 0.0
var poked := 0  # how often you have pushed her tongue away
var flooded := 0.0
var _t: Tasting
var _c: Captivity
var _p: Player
var _f: Friend
var _game: Node3D
var _maw: Maw
var _from := Vector3.ZERO
var _pushed := 0.0
var _touches := 0.0
var _heart := 0.0
var _bits: Array[MeshInstance3D] = []
var _pick: Node3D
var _tip := Vector3(0.0, 0.1, 1.5)
var _bite_was := 0.0


func _init(tasting: Tasting) -> void:
	_t = tasting
	_c = tasting._c
	_p = tasting._p
	_f = tasting._f
	_game = tasting._game
	_maw = tasting.maw
	_maw.rotten = true
	_maw.steady = true
	_maw.threads = false
	_from = _maw.to_local(_c.fingers().head_now())
	_old_food()


func clear() -> void:
	_p.hands[0].trapped = null
	_game.sfx.muffle(0.0)
	_p.fx.set_layer("drink", 0.0)


func _passed(when: float, dt: float) -> bool:
	return time >= when and time - dt < when


## What has been stuck in there for longer than you, and what she has for lunch.
func _old_food() -> void:
	const KINDS := [Color(0.5, 0.4, 0.16), Color(0.36, 0.3, 0.1), Color(0.6, 0.5, 0.32), Color(0.42, 0.18, 0.1)]
	var spots := [Vector3(0.1, 0.075, 0.03), Vector3(0.05, 0.055, -0.1), Vector3(-0.1, 0.06, -0.06), Vector3(-0.035, 0.05, 0.115), Vector3(0.11, 0.05, -0.05)]
	for i in spots.size() + 4:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = KINDS[i % KINDS.size()]
		m.albedo_texture = Maw.speckle()
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 2.2
		var bit := Toon.ball([0.036, 0.03, 0.042, 0.027, 0.033, 0.09, 0.07, 0.08, 0.06][i], m)
		bit.scale = Vector3(1.2, 0.7, 0.9)
		bit.rotation = Vector3(i * 1.3, i * 0.7, i * 2.1)
		_maw._cave.add_child(bit)
		_bits.append(bit)
		if i < spots.size():
			bit.position = Maw.MOLAR + spots[i]
		else:
			bit.visible = false


func run(dt: float) -> void:
	time += dt
	_c.pinching = 0.0
	_maw.ripple = 1.0
	_p.legs_up = 0.0
	if time > IN and time < OVER and _game.clock < Needs.DAY * 0.85:
		_game.clock += Needs.DAY * HOURS / (OVER - IN) * dt
	_p.fx.set_layer("mouth", 0.14, Eating.RED)
	_game.sfx.muffle(0.5)
	_maw.gape = _open()
	_maw.bite = move_toward(_maw.bite, _chews(), dt * 5.0)
	_feel(dt)
	_drink(dt)
	_eat(dt)
	if time < IN:
		_slip_in(dt)
		return
	if time < OUT:
		_stuck(dt)
	_say(dt)
	if time >= PICK - 1.0:
		_dig(dt)


## How far her mouth is open now.
func _open() -> float:
	if time < IN:
		return lerpf(0.9, 0.6, smoothstep(0.0, IN, time))
	if time > PICK - 1.5:
		return lerpf(0.06, 1.0, smoothstep(PICK - 1.5, PICK - 0.2, time)) * (1.0 - 0.8 * smoothstep(OVER - 3.0, OVER - 1.0, time))
	if time > NIGHT:
		return 0.03 if not _f.talking() else 0.25
	if time > LUNCH and time < LUNCH + 2.5:
		return lerpf(0.12, 0.95, sin((time - LUNCH) / 2.5 * PI))
	if time > DRINKS and time < DRINKS + FLOODS:
		return 0.2
	if _f.talking():
		return 0.4 + 0.22 * sin(time * 9.0) * sin(time * 4.3)
	return 0.14


## And how far the molar above you comes down. Never onto your eyes, however high you hold them.
func _chews() -> float:
	var want := 0.0
	if time < IN:
		want = smoothstep(0.9, IN - 0.7, time) * (1.0 - smoothstep(IN - 0.3, IN, time))
	elif time > LUNCH + 2.5 and time < LUNCH + MEAL:
		want = 0.5 + 0.5 * sin((time - LUNCH) * 6.2)
	elif time < PICK - 2.0:
		want = 0.25
	var eye := _maw.to_local(_p.head())
	if time > IN - 0.9:
		want = minf(want, (0.24 - ROOM - eye.y) / 0.23)
	return clampf(want, 0.0, 1.0)


func _slip_in(dt: float) -> void:
	# Beside it first, and then her teeth press you down into the only place that gives.
	var beside := Vector3(0.2, 0.02, -0.5)
	var at := _from.lerp(beside, smoothstep(0.0, 1.2, time)).lerp(SEAT + Vector3(0, 0.07, 0), smoothstep(1.3, 2.3, time)).lerp(SEAT, smoothstep(2.4, IN - 0.2, time))
	_p.dive = 1.0 - smoothstep(0.6, 1.8, time)
	_look(lerpf(0.0, LOOKS, smoothstep(0.4, IN - 0.4, time)))
	_p.goo.rinse(dt * 0.7)  # the edge of the hole scrapes it off you
	_t._eyes_to(at, dt, 12.0)
	_c.fingers().apart = 1.6 * smoothstep(0.0, 0.7, time)
	if _passed(0.3, dt):
		_t._sound("squelch", 0.0, 0.9)
	if _passed(2.45, dt):
		_game.sfx.play("bite_hard", _p.head(), 0.0, 0.8)
		_game.sfx.play("squelch", _p.head(), 2.0, 0.6)
		_t._buzz(1.0, 0.8)
		_hurt(BodyHealth.Part.L_LEG, 14.0)
		_hurt(BodyHealth.Part.THORAX, 10.0)


func _look(turn: float) -> void:
	var face := Basis(Vector3.UP, _f.body.yaw + PI)
	_t.throw_head(face * Basis(Vector3.UP, turn) * face.inverse())


func _hurt(part: int, much: float) -> void:
	_p.health.damage(part, minf(much, _p.health.hp[part] - 8.0), CAUSE)


func _stuck(dt: float) -> void:
	# The hole has you. It gives a little when you struggle, and takes it back.
	var give := 0.006 * sin(time * 7.0) * clampf(_p.hand_speed() / 2.0, 0.0, 1.0)
	_t._eyes_to(SEAT + Vector3(give, 0.004 * sin(time * 1.1), 0), dt, 12.0)
	_p.hands[0].trapped = _maw.at(SEAT + Vector3(0.05, -0.27, -0.03))
	_p.goo.rinse(dt * (0.05 if time < PICK - 3.0 else 0.35))
	_heart += dt
	if time > NIGHT and time < PICK and _heart > 1.05:
		_heart = 0.0
		_game.sfx.play("heart", _p.head() + Vector3(0.3, -0.6, 0), 0.0, 0.62)
	if int(time / 6.0) != int((time - dt) / 6.0):
		_p.marks.smear("saliva")
		_p.mind.hurt(3.0)
	if int(time / 0.9) != int((time - dt) / 0.9) and _p.hand_speed() > 1.5:
		_game.sfx.play("press", _p.head(), -6.0, 1.2)


## The tip of it comes round, again and again, to what doesn't belong there.
func _feel(dt: float) -> void:
	_pushed = maxf(0.0, _pushed - dt)
	_touches -= dt
	var busy := false
	for f: Array in FEELS:
		if time > f[0] and time < f[1]:
			busy = true
	if time > LUNCH + 2.5 and time < LUNCH + MEAL:
		_maw.lick(Vector3(0.1 + 0.16 * sin(time * 2.6), -0.16, -0.42), Vector3(0.7, 0.3, 0.3), 6.0)
		return
	if not busy or _pushed > 0.0:
		_maw.lick(Vector3(-0.08 + 0.06 * sin(time), -0.22, -0.3), Vector3(0, 0.1, 1.0), 4.0)
		return
	# Over your face and back, a finger's width off it in between.
	var near := 0.5 + 0.5 * sin(time * 1.9)
	var eye := _maw.to_local(_p.head())
	var spot := eye + Vector3(-lerpf(0.25, 0.125, near), -0.05 + 0.05 * sin(time * 3.1), lerpf(0.16, 0.085, near))
	_maw.lick(spot, Vector3(0.75, 0.25 + 0.2 * sin(time * 3.1), -0.35), 6.0)
	var tip := _maw.at(_maw.tip)
	if near > 0.9 and _touches <= 0.0:
		_touches = 2.0
		_t._sound("lick", 0.0, 0.9)
		_game.sfx.play("squelch", _p.head(), -2.0, 0.8)
		_p.goo.splat("saliva", 0.14)
		_t._buzz(0.7, 0.4)
	var free := _p.hands[1]
	if free.global_position.distance_to(tip) < 0.42 and free.velocity.length() > 0.5:
		poked += 1
		_pushed = 2.2
		_game.sfx.play("slap", tip, -4.0, 0.7)
		free.buzz(0.8, 0.2)
		if poked == 1:
			_f.say(Talk.pick("something in her tooth"), 3.5)


## Her lunch. It is as big as you are, and most of it goes past you.
func _eat(dt: float) -> void:
	var t := time - LUNCH
	for i in range(5, _bits.size()):
		var b := _bits[i]
		b.visible = t > 0.4 and t < MEAL - 1.0
		if not b.visible:
			continue
		var n := i - 5
		var into := smoothstep(0.4 + n * 0.15, 2.0 + n * 0.15, t)
		var round := Vector3(0.24 + 0.1 * sin(t * 2.6 + n * 1.7), -0.12 + 0.05 * sin(t * 6.2 + n), -0.42 - 0.07 * cos(t * 1.9 + n * 2.0))
		b.position = Vector3(0.1 * (n - 1.5), 0.02, 0.5).lerp(round, into).lerp(Vector3(0, -0.3, -1.9), smoothstep(MEAL - 2.5, MEAL - 1.2, t))
		b.scale = Vector3.ONE * lerpf(1.0, 0.45, smoothstep(3.0, MEAL - 3.0, t))
	if t < 0.0 or t > MEAL:
		return
	if t > 2.5 and _maw.bite > 0.45 and _bite_was <= 0.45:
		_t._sound(["chew_open", "chew", "munch", "chew_shut"].pick_random(), 2.0, Sfx.vary(0.85, 1.0))
		_t._buzz(0.9, 0.2)
		_hurt(BodyHealth.Part.HEAD, 0.6)
	_bite_was = _maw.bite
	if int(t / 2.0) != int((t - dt) / 2.0) and t > 3.0:
		_p.goo.splat("saliva", 0.08)
	if _passed(LUNCH + MEAL - 1.3, dt):
		_game.sfx.play("gulp", _maw.at(Vector3(0, -0.5, -2.0)), 0.0, 1.0)
		_p.needs.level.food = minf(100.0, _p.needs.level.food + 12.0)


## Up over your head, and for as long as she likes to hold it in there.
func _drink(dt: float) -> void:
	var t := time - DRINKS
	if t < 0.0 or t > FLOODS:
		_maw.flood = -1.0
		if flooded > 0.0:
			_p.fx.set_layer("drink", 0.0)
		return
	_maw.flood = lerpf(-0.45, HIGH, smoothstep(0.4, 2.0, t)) - (HIGH + 0.45) * smoothstep(FLOODS - 1.4, FLOODS - 0.2, t)
	if _passed(DRINKS + 0.3, dt):
		_t._sound("sip", 2.0, 0.9)
	if _passed(DRINKS + 1.2, dt):
		_game.sfx.play("splash", _p.head(), 2.0, 0.7)
		_game.hint("She is drinking. Hold your breath.", 3.0)
	var under := _maw.to_local(_p.head()).y < _maw.flood
	_p.fx.set_layer("drink", 0.62 if under else 0.0, Color(0.24, 0.11, 0.03))
	if under:
		flooded += dt
		_game.sfx.muffle(0.9)
		_p.air = maxf(0.0, _p.air - dt * 1.3)
		if int(t / 0.8) != int((t - dt) / 0.8):
			_t._buzz(0.4, 0.3)
			if t > 3.5:
				_hurt(BodyHealth.Part.THORAX, 3.0)
	if _passed(DRINKS + FLOODS - 1.3, dt):
		_game.sfx.play("gulps", _maw.at(Vector3(0, -0.5, -2.0)), 1.0, 1.0)
		_p.goo.rinse(0.6)
		_p.needs.level.water = minf(100.0, _p.needs.level.water + 25.0)
	if _passed(DRINKS + FLOODS - 0.3, dt):
		_p.voice.cry("gasp")


func _say(dt: float) -> void:
	if _passed(IN + 0.4, dt):
		_f.cut_in(Talk.pick("where did it go"), 4.0)
	if _passed(IN + 3.0, dt):
		_game.hint("You are stuck in a rotten tooth.\nOnly your head and one arm are free.", 6.0)
	if _passed(12.0, dt) and poked == 0:
		_f.say(Talk.pick("something in her tooth"), 3.5)
	if _passed(LUNCH + 5.0, dt):
		_f.say(Talk.pick("lunch with you in it"), 4.0)
	if _passed(50.0, dt):
		_f.say(Talk.pick("something in her tooth"), 3.5)
	if _passed(NIGHT + 2.0, dt):
		_game.hint("Hours go by.", 5.0)
	if _passed(PICK - 1.4, dt):
		_f.cut_in(Talk.pick("toothpick"), 4.0)


## Light from one side and the fibres along it. Nothing in her mouth has real shadows.
func _grain() -> Texture2D:
	var img := Image.create(64, 8, true, Image.FORMAT_RGB8)
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	for x in 64:
		var lit := 0.72 + 0.28 * cos(x * TAU / 64.0) - dice.randf_range(0.0, 0.14)
		for y in 8:
			img.set_pixel(x, y, Color(lit, lit * 0.97, lit * 0.9))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Wood, as thick as your leg, feeling for you.
func _dig(dt: float) -> void:
	if _pick == null:
		_pick = Node3D.new()
		_maw.add_child(_pick)
		var wood := StandardMaterial3D.new()
		wood.albedo_color = PINE
		wood.albedo_texture = _grain()
		wood.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var point := Toon.cylinder(0.045, 0.24, wood, 0.007)
		point.position.y = -0.12
		_pick.add_child(point)
		var rest := Toon.cylinder(0.045, 2.4, wood)
		rest.position.y = -1.44
		_pick.add_child(rest)
	var eye := _maw.to_local(_p.head())
	# Three times it goes past your face, each time nearer, and then down beside you.
	var misses := [Vector3(-0.16, -0.06, 0.1), Vector3(0.12, 0.03, 0.13), Vector3(-0.085, 0.015, 0.1)]
	var to := Vector3(0.1, 0.0, 0.25)
	var t := time - PICK
	if time < DIGS:
		var n := int(t / 4.2)
		var part := fmod(maxf(t, 0.0), 4.2) / 4.2
		if t > 0.0 and n < misses.size():
			var stab := smoothstep(0.1, 0.5, part) * (1.0 - smoothstep(0.75, 1.0, part))
			to = Vector3(0.12, 0.02, 0.05).lerp(eye + misses[n], stab)
			to.x += 0.012 * sin(time * 17.0) * stab
			if part >= 0.5 and part - dt / 4.2 < 0.5:
				_game.sfx.play("scrape", _p.head(), -2.0, 1.3)
				_game.sfx.play("grind", _p.head(), -6.0, 1.5)
				_t._buzz(1.0, 0.4)
				_hurt(BodyHealth.Part.R_ARM, 4.0)
				_p.mind.hurt(4.0)
	elif time < OUT:
		to = eye + Vector3(-0.1, lerpf(-0.06, -0.2, smoothstep(0.0, 1.2, time - DIGS)), 0.05)
		to.x += 0.015 * sin(time * 9.0)
		if _passed(DIGS + 1.0, dt):
			_game.sfx.play("crunch" if _game.sfx.sounds.has("crunch") else "crack", _p.head(), 2.0, 0.8)
			_game.sfx.play("squelch", _p.head(), 3.0, 0.7)
			_hurt(BodyHealth.Part.THORAX, 16.0)
			_t._buzz(1.0, 0.8)
			_p.voice.cry("hurt")
	else:
		to = eye + Vector3(-0.05, -0.2, 0.05)
	_tip = _tip.lerp(to, 1.0 if time >= OUT else minf(1.0, dt * 9.0))
	# It comes in between her lips, from wherever her hand is.
	var way := (_tip - Vector3(-0.1, 0.0, maxf(1.6, _tip.z + 1.2))).normalized()
	var side := way.cross(Vector3.UP).normalized()
	_pick.transform = Transform3D(Basis(side, way, side.cross(way)), _tip)
	if time < OUT:
		return
	# Out with you, on the end of it.
	_p.hands[0].trapped = null
	var out := time - OUT
	var at := SEAT.lerp(SEAT + Vector3(-0.05, 0.09, 0.02), smoothstep(0.0, 0.8, out)).lerp(Vector3(0.05, 0.03, -0.3), smoothstep(0.6, 1.8, out)).lerp(Vector3(0, 0.1, Tasting.AWAY), smoothstep(1.5, 4.2, out))
	_look(lerpf(LOOKS, 0.0, smoothstep(1.2, 4.0, out)))
	_t._eyes_to(at, dt, 12.0)
	if _passed(OUT + 0.3, dt):
		_t._sound("pop", 2.0, 0.5)
		_maw.bite = 0.0
	if out > 2.6:
		_game.sfx.muffle(0.0)
		_p.fx.set_layer("mouth", 0.0)
	_c.pinching = smoothstep(4.4, 5.0, out)
	_c.fingers().apart = 1.6 * (1.0 - smoothstep(3.8, 4.8, out))
	_pick.visible = out < 4.9
	if _passed(OUT + 3.6, dt):
		_f.say(Talk.pick("there you are, tooth"), 4.5)
	if time >= OVER:
		_f.past.note("in_her_tooth")
		_c._finish(-0.5, -0.2)
