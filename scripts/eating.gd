class_name Eating
extends RefCounted
## She eats you, and she isn't in a hurry. First you are a sweet: from cheek to cheek, with her
## mouth full and a word now and then. Then one bite, and a pause, and another one. You go down
## alive. Tasting has put you in there and runs this from then on.

const SUCKS := 21.0  # seconds as a sweet
const BITES := 5
const COMES := 1.5  # seconds until you lie next to her teeth
const SHUTS := 1.7  # until they meet, if nobody holds them
const ARMS := 3.6  # that two arms can hold them
const HOLDS := 0.5  # metres from your hand to the tooth
const CHEWS := 2.7
const PAUSE := 2.3
const PART := [BodyHealth.Part.L_LEG, BodyHealth.Part.R_LEG, BodyHealth.Part.L_ARM, BodyHealth.Part.STOMACH]  # the last time it is your head, and she only tries
const MID := Vector3(0, 0.0, -0.5)
const CHEEK := Vector3(0.63, -0.02, -0.42)
const BESIDE := Vector3(0.21, 0.0, -0.42)
const UNDER_IT := Vector3(0.4, -0.005, -0.56)
const SLIDES := 3.2
const DOWN := 19.0  # seconds in her throat
const BEAT := 0.95  # of her heart
const DARK := 17.0  # seconds at the bottom
const RED := Color(0.32, 0.05, 0.07)

var bites := 0
var slow := 1.0  # how much longer than usual the way down takes
var held := 0.0  # seconds that you have held this tooth
var part := ""  # "sucks", "comes", "shuts", "chews", "rests", "slides", "down", "dark"
var _t: Tasting
var _c: Captivity
var _p: Player
var _f: Friend
var _game: Node3D
var _maw: Maw
var _in := 0.0  # seconds in this part
var _turn := 0.0  # radians you are turned by, all of it in one direction
var _from := Vector3.ZERO
var _from_turn := 0.0
var _side := 1.0
var _beat := 0.0
var _heart := 0.0
var _far := 0.0
var _wave := 0.0
var _strained := 0.0


func _init(tasting: Tasting) -> void:
	_t = tasting
	_c = tasting._c
	_p = tasting._p
	_f = tasting._f
	_game = tasting._game
	_maw = tasting.maw
	_go("sucks")


func _go(to: String) -> void:
	part = to
	_in = 0.0
	_from = _maw.to_local(_c.fingers().head_now())
	_from_turn = _turn


func _passed(when: float, dt: float) -> bool:
	return _in >= when and _in - dt < when


func run(dt: float) -> void:
	_in += dt
	_maw.threads = false
	_maw.ripple = 1.0
	_c.pinching = 0.0
	_c.fingers().apart = 1.6 * smoothstep(0.0, 0.7, _c.time - Tasting.IN)
	_p.fx.set_layer("mouth", 0.16, RED)
	_game.sfx.muffle(0.6)
	match part:
		"sucks": _suck(dt)
		"comes": _come(dt)
		"shuts": _shut(dt)
		"chews": _chew(dt)
		"rests": _rest(dt)
		"slides": _slide(dt)
		"down": _go_down(dt)
		"dark": _lie_there(dt)


## Your eyes there, and your view turned that far round from looking down her throat.
func _be(at: Vector3, turn: float, dt: float, haste := 10.0, roll := 0.0, nod := 0.0) -> void:
	_turn = turn
	var face := Basis(Vector3.UP, _f.body.yaw + PI)
	_t.throw_head(face * Basis(Vector3.UP, turn) * Basis(Vector3.BACK, roll) * Basis(Vector3.RIGHT, nod) * face.inverse())
	_t._eyes_to(at, dt, haste)


## Her lips move, and light comes in with every word.
func _speaks(least := 0.14) -> float:
	var open := least
	if _f.talking():
		open += 0.3 + 0.24 * sin(_c.time * 9.0) * sin(_c.time * 4.3)
	return open


## Like a sweet: [second, place, how far you are turned].
func _suck(dt: float) -> void:
	var left := CHEEK * Vector3(-1, 1, 1)
	var plan := [[0.0, _from, 0.0], [1.6, left, -1.25], [6.0, left, -1.25], [7.8, MID, -PI], [12.0, MID, -PI], [13.8, CHEEK, -TAU + 1.25], [18.6, CHEEK, -TAU + 1.25], [SUCKS - 0.5, MID, -TAU], [99.0, MID, -TAU]]
	var n := 0
	while _in >= plan[n + 1][0]:
		n += 1
	var a: Array = plan[n]
	var b: Array = plan[n + 1]
	var go := smoothstep(a[0], b[0], _in)
	var at: Vector3 = (a[1] as Vector3).lerp(b[1], go)
	var aside := clampf(absf(at.x) / CHEEK.x, 0.0, 1.0)
	# In and out a little. Her cheek closes around you each time.
	var suck := sin(_in * 2.1)
	at += Vector3(0.02 * suck * signf(at.x) * aside, 0.02 * sin(_in * 1.3), 0.05 * suck * (1.0 - aside))
	_maw.push = Vector4(at.x, at.y, at.z, (0.3 + 0.03 * suck) * smoothstep(0.55, 1.0, aside))
	_maw.bite = 0.0
	# Wide enough for you to get past her teeth.
	var between := sin(go * PI) if (a[1] as Vector3).distance_to(b[1]) > 0.2 else 0.0
	_maw.gape = maxf(_speaks(), 0.75 * between)
	var behind := Vector3(-signf(at.x) * 0.1, -0.2, 0.0)
	if aside > 0.6:
		_maw.lick(Vector3(at.x * 0.55, -0.1 + 0.06 * sin(_in * 2.1), -0.45), Vector3(signf(at.x), 0.25, 0.1), 5.0)
	else:
		_maw.lick(at + behind * Vector3(1, 0.95, 1) + Vector3(0.1 * sin(_in * 1.9), 0, 0.12), Vector3(0.4 * sin(_in * 1.9), 0.3, 1.0), 5.0)
	_be(at, lerpf(a[2], b[2], go), dt, 9.0, 0.12 * sin(_in * 1.1) * (1.0 - aside))
	_p.goo.rinse(dt * 0.35)
	if int(_in / 1.5) != int((_in - dt) / 1.5):
		_t._sound(["candy", "slurp", "squelch", "lick"][int(_in / 1.5) % 4], 0.0, Sfx.vary(0.8, 1.0))
		_p.marks.smear("saliva")
		_t._buzz(0.5, 0.35)
	for w: float in [0.1, 6.1, 12.1, 18.7]:
		if _passed(w, dt):
			_t._sound("squelch", 2.0, 0.85)
	if _passed(2.6, dt):
		_f.say(Talk.pick("sucks on you"), 3.5)
	if _passed(8.0, dt):
		_f.cut_in(Talk.pick("you in her mouth"), 4.0)
	if _passed(14.6, dt):
		_f.say(Talk.pick("sucks on you"), 3.5)
	if _in >= SUCKS:
		_maw.push = Vector4.ZERO
		_turn = 0.0  # all the way round
		_go("comes")


## Her tongue puts you between them, and holds you there.
func _come(dt: float) -> void:
	_side = 1.0 if bites % 2 == 0 else -1.0
	var head := bites == BITES - 1
	var t := smoothstep(0.0, COMES, _in)
	var to := (UNDER_IT if head else BESIDE) * Vector3(_side, 1, 1)
	_maw.gape = lerpf(0.5, 0.9, smoothstep(0.0, 0.6, _in))
	_maw.bite = move_toward(_maw.bite, 0.0, dt * 2.0)
	_under_you(to)
	_be(_from.lerp(to, t), lerpf(_from_turn, -0.85 * _side * (0.5 if head else 1.0), t), dt, 12.0)
	if _passed(0.2, dt):
		_t._sound("squelch", 0.0, 0.9)
	_p.goo.rinse(dt * 0.6)  # her tongue takes it off your face, so you see what is coming
	if _passed(0.6, dt) and bites == 0:
		_game.hint("Her teeth. Push the big one up with your hands.", 5.0)
	if _in >= COMES:
		held = 0.0
		_strained = 0.0
		_go("shuts")


func _under_you(you: Vector3) -> void:
	_maw.lick(Vector3(you.x - 0.12 * _side, -0.25, you.z + 0.02), Vector3(0.7 * _side, 0.3, 0.6), 7.0)


## How many of your hands are up against it.
func arms() -> int:
	var tooth := _maw.at(_maw.grinder(_side))
	var n := 0
	for h in _p.hands:
		if h.global_position.distance_to(tooth) < HOLDS and not _p.health.gone[BodyHealth.Part.L_ARM + h.index]:
			n += 1
	return n


## Down they come. With your hands against them it takes longer, and no more than that.
func _shut(dt: float) -> void:
	var head := bites == BITES - 1
	var hands := arms()
	var can := ARMS * hands / 2.0
	if hands > 0 and _maw.bite > 0.42 and held < can:
		held += dt
		_maw.bite = move_toward(_maw.bite, 0.46 + 0.14 * held / ARMS + 0.015 * sin(_in * 47.0), dt)
		for h in _p.hands:
			h.buzz(0.35 + 0.6 * held / ARMS, 0.05)
		_strained -= dt
		if _strained <= 0.0:
			_strained = 0.55
			_game.sfx.play("strain", _maw.at(_maw.grinder(_side)), -4.0 + 4.0 * held / ARMS, Sfx.vary(0.8, 1.0))
		if held - dt < 1.2 and held >= 1.2:
			_f.cut_in(Talk.pick("holds her tooth"), 3.0)
	else:
		var fast := 1.0 / SHUTS if held <= 0.0 else 3.0
		_maw.bite = move_toward(_maw.bite, 0.9 if head else 1.0, dt * fast * lerpf(0.55, 1.6, _maw.bite))
	_maw.gape = lerpf(0.9, 0.55, _maw.bite)
	var at := (UNDER_IT if head else BESIDE) * Vector3(_side, 1, 1)
	if head:
		# Right between them. They stop a finger's width from your face.
		at.y = (_maw.grinder(_side).y + _maw.jaw(Vector3(0.45 * _side, -0.21, -0.62)).y) * 0.5
	_under_you(at)
	_be(at, -0.85 * _side * (0.5 if head else 1.0), dt, 14.0)
	_p.fx.set_layer("grip", 0.3 * _maw.bite, Color(0.4, 0.0, 0.03))
	if _maw.bite >= (0.895 if head else 0.995):
		_bitten(head)


func _bitten(head: bool) -> void:
	var tooth := _maw.at(_maw.grinder(_side))
	_t._buzz(1.0, 0.7)
	_p.marks.smear("saliva")
	if head:
		_game.sfx.play("skull_press", _p.head(), 2.0, 0.8)
		_game.sfx.play("strain", _p.head(), 2.0, 0.7)
		_p.health.damage(BodyHealth.Part.HEAD, minf(12.0, _p.health.hp[BodyHealth.Part.HEAD] - 8.0), "her teeth")
		_f.cut_in(Talk.pick("not your head"), 4.0)
	else:
		_game.sfx.play("bite_hard", tooth, 3.0, 0.85)
		_game.sfx.play("crush", _p.head(), 3.0, Sfx.vary(0.85, 1.0))
		var limb: int = PART[bites]
		if limb >= BodyHealth.Part.L_ARM:
			_p.health.lose(limb, "her teeth")
			_p.health.bandage(limb)  # her spit keeps you alive. She wants you to last
		else:
			_p.health.damage(limb, _p.health.hp[limb] - 6.0, "her teeth")
			_p.health.bandage(limb)
	_p.mind.hurt(12.0)
	bites += 1
	_go("chews")


## Wet, slow, with her mouth open now and then. What she chews was you.
func _chew(dt: float) -> void:
	var head := bites == BITES
	var t := clampf(_in / CHEWS, 0.0, 1.0)
	var grind := 0.5 + 0.5 * cos(_in * 7.4)
	_maw.bite = (0.9 - 0.9 * smoothstep(0.35, 1.0, t)) if head else lerpf(0.66, 1.0, grind) * (1.0 - smoothstep(0.88, 1.0, t))
	_maw.gape = 0.5 + 0.28 * (1.0 - grind)
	var jolt := exp(-5.0 * _in) * sin(_in * 42.0)
	var at := (UNDER_IT if head else BESIDE) * Vector3(_side, 1, 1)
	if head:
		at.y = (_maw.grinder(_side).y + _maw.jaw(Vector3(0.45 * _side, -0.21, -0.62)).y) * 0.5
	else:
		at += Vector3(0.03 * sin(_in * 7.4), 0.03 * jolt + 0.02 * grind, 0.03 * cos(_in * 3.7))
	_under_you(at)
	_be(at, (-0.85 * (0.5 if head else 1.0) + 0.08 * sin(_in * 3.7)) * _side, dt, 14.0, (0.1 * jolt + 0.06 * sin(_in * 7.4)) * float(not head))
	_p.fx.set_layer("grip", 0.4 * (1.0 - t), Color(0.4, 0.0, 0.03))
	if not head and int(_in / 0.85) != int((_in - dt) / 0.85):
		_t._sound(["chew_open", "chew", "chew_shut"][int(_in / 0.85) % 3], 2.0, Sfx.vary(0.85, 1.0))
		_t._buzz(0.6, 0.2)
	if _in >= CHEWS:
		_go("rests")


## And then nothing for a moment. That is the worst of it.
func _rest(dt: float) -> void:
	_maw.bite = move_toward(_maw.bite, 0.0, dt * 2.0)
	_maw.gape = move_toward(_maw.gape, _speaks(0.1), dt * 2.5)
	_maw.swallow = sin(clampf((_in - 0.3) / 0.9, 0.0, 1.0) * PI)
	var at := _from.lerp(MID + Vector3(0, 0.02 * sin(_in * 2.0), 0), smoothstep(0.0, 1.4, _in))
	_maw.lick(Vector3(0.12 * sin(_in * 2.0), -0.22, -0.3), Vector3(0.3 * sin(_in * 2.0), 0.3, 1.0), 5.0)
	_be(at, lerpf(_from_turn, 0.0, smoothstep(0.0, 1.4, _in)), dt, 10.0)
	_p.fx.set_layer("grip", 0.0)
	if _passed(0.5, dt):
		_game.sfx.play("gulp", _maw.at(Vector3(0, -0.5, -Maw.DEEP)), -2.0, 1.1)
	if _passed(0.9, dt):
		_f.say(Talk.pick("chews you" if bites < BITES else "swallows you"), 3.5)
	if _in >= PAUSE + (1.2 if bites == BITES else 0.0):
		if bites < BITES:
			_go("comes")
		else:
			_go("slides")


## Her tongue rises behind you and you go over the edge.
func _slide(dt: float) -> void:
	var t := smoothstep(0.3, SLIDES, _in)
	_maw.gape = 1.0 - 0.97 * smoothstep(0.0, 1.4, _in)
	_maw.swallow = smoothstep(0.5, 1.5, _in)
	_maw.lick(Vector3(0, -0.12 + 0.22 * smoothstep(0.2, 1.4, _in), -0.25), Vector3(0, 0.9, 0.3), 5.0)
	_maw.along = 0.0 if _in > 0.8 else -1.0
	var at := _from.lerp(Vector3(0, -0.15, -1.55), smoothstep(0.0, 0.55, t)).lerp(Maw.down_there(0.0), smoothstep(0.5, 1.0, t))
	_be(at, 0.0, dt, 10.0)
	_game.sfx.muffle(lerpf(0.6, 0.86, t))
	_p.fx.set_layer("mouth", 0.16 + 0.1 * t, Color(0.2, 0.02, 0.04))
	if _passed(0.3, dt):
		_t._sound("slurp", 2.0, 0.8)
	if _passed(SLIDES - 0.8, dt):
		_game.sfx.play("gulp", _p.head(), 4.0, 0.85)
		_t._buzz(1.0, 0.9)
	if _in >= SLIDES:
		_far = 0.0
		_go("down")


func _heartbeat(dt: float, every: float, loud: float) -> void:
	_heart += dt
	_maw.pulse = exp(-5.0 * _heart)
	if _heart >= every:
		_heart = 0.0
		_game.sfx.play("heart", _p.head() + Vector3(0, 0.3, 0), loud, 0.62)
		_t._buzz(0.5, 0.12)


## Squeezed down, one swallow after the other, with her heart beating right beside you.
func _go_down(dt: float) -> void:
	_heartbeat(dt, BEAT, 4.0)
	_maw.gape = 0.03
	_wave += dt
	var all := Maw.GULLET - 0.75
	# In pushes: nothing, and then a good bit.
	var n := 9.0
	var share := _in / (DOWN * slow) * n
	var step := (floorf(share) + smoothstep(0.15, 0.75, fmod(share, 1.0))) / n
	_far = all * minf(1.0, step)
	_maw.along = _far
	var at := Maw.down_there(_far)
	_be(at, 0.0, dt, 14.0, 0.05 * sin(_in * 1.7))
	_p.skin_near(Maw.TIGHT * 0.8 * Kitchen.K)
	_game.sfx.muffle(0.86)
	_p.fx.set_layer("mouth", 0.26 + 0.2 * _in / (DOWN * slow), Color(0.14, 0.01, 0.03))
	if int(share) != int((_in - dt) / (DOWN * slow) * n):
		_game.sfx.play("gulp" if int(share) % 2 == 0 else "squelch", _p.head(), 1.0, Sfx.vary(0.7, 0.85))
		_game.sfx.play("press", _p.head(), -4.0, 0.7)
		_t._buzz(0.9, 0.6)
		_p.mind.hurt(4.0)
		var hp := _p.health.hp[BodyHealth.Part.THORAX]
		_p.health.damage(BodyHealth.Part.THORAX, minf(3.0, hp - 20.0), "swallowed alive")
	if _passed(5.0, dt):
		_f.say(Talk.pick("down her throat"), 4.0)
	if _in >= (DOWN * slow):
		_go("dark")


## It is warm, and it is black, and far above you she hums.
func _lie_there(dt: float) -> void:
	_heartbeat(dt, BEAT + 0.3 * _in / DARK, lerpf(3.0, -6.0, _in / DARK))
	_maw.along = Maw.GULLET - 0.75 + 0.3 * smoothstep(0.0, 1.0, _in)
	var at := Maw.down_there(_maw.along) + Vector3(0, 0.03 * sin(_in * 0.9), 0)
	_be(at, 0.0, dt, 10.0)
	_p.fx.set_layer("mouth", minf(0.985, 0.46 + 0.55 * smoothstep(0.5, DARK * 0.72, _in)), Color(0.07, 0.01, 0.015))
	_game.sfx.muffle(0.8)
	if _passed(0.7, dt):
		_game.sfx.play("splash", _p.head(), 0.0, 0.6)
		_p.goo.soak(0.3)
	if fmod(_in, 2.9) < dt and _in > 1.5:
		_game.sfx.play(["squelch", "press", "drip"][int(_in / 2.9) % 3], _p.head() + Vector3(0.6, -0.5, 0.2), -6.0, Sfx.vary(0.5, 0.7))
		_p.health.damage(BodyHealth.Part.STOMACH, 2.0, "swallowed alive")
	var hum: AudioStreamPlayer3D = _game.sfx.hum
	_game.sfx.set_loop(hum, _in > 3.0, lerpf(-16.0, -5.0, smoothstep(3.0, 7.0, _in)) - 16.0 * smoothstep(DARK - 4.0, DARK, _in), 1.0)
	hum.global_position = _p.head() + Vector3(0, 3.0, 0)
	if _in >= DARK:
		_game.sfx.set_loop(hum, false)
		_p.health.damage(BodyHealth.Part.THORAX, 999.0, "swallowed alive")
