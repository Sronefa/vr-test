class_name Tasting
extends Owning
## Everything she does with her mouth. You are food to her, or candy, and you are there for
## all of it, awake. Either your head goes in and you look down her throat, or your legs do
## and you watch. A plain lick starts at your feet and ends in your face.
##
## Whatever happens, your eyes stay your own: nothing cuts to black, and spit stays on your
## face until you wipe it off.

const EACH := ["taste", "smear"]
const LICKS := 3
const UNDER := Vector3(0, 0.03, -0.24)  # your eyes with your head in there, between her front teeth
const WATCH := Vector3(0, 0.22, 0.3)  # and with your legs in there
const IN := 6.2  # seconds until you are in
const CHEWS := 6.5  # seconds in there

var maw: Maw
var doom := ""  # set this and it ends that way: "spat", "swallowed" or "finished"
var legs := false  # which end of you goes in
var _bites := 0
var _slap := 0.0
var _floor := Vector3.ZERO
var _fell := 0.0
var _turned := false


func acts() -> Array:
	return EACH


func lines(what: String) -> Array:
	return Captivity.WARNING.taste if what == "taste" else Owning.WARNING.smear


func possible(_what: String) -> bool:
	return true


func start(_what: String) -> void:
	_step = 0
	_bites = 0
	_slap = 0.0
	_fell = 0.0
	_turned = false
	legs = randf() < 0.45
	if maw != null:
		maw.queue_free()
	maw = Maw.new(_f, _p.camera)
	_c.add_child(maw)
	maw.tick(0.0)


func run(what: String, dt: float) -> void:
	if maw == null:
		return
	maw.tick(dt)
	_p.goo.shade(Color(0.85, 0.55, 0.56) if maw.inside else Color.WHITE)
	_slap -= dt
	# Her lips level with you, not her eyes.
	var level: Vector3 = _p.head() + (_f.body.eye() - maw.global_position).project(Vector3.UP)
	var ahead := _f.body.eye() + _f._forward() * 20.0 * Kitchen.K
	_f.body.look_at_point = level.lerp(ahead, smoothstep(1.0, 2.4, _c.time)) if _fell == 0.0 else _p.head()
	if what == "smear":
		_run_licks(dt)
	else:
		_run_bite(dt)


func mock(dt: float) -> void:
	if _c.time < 3.0:
		super(dt)


func clear() -> void:
	if maw != null:
		maw.close()
		maw.queue_free()
		maw = null
	_p.goo.shade(Color.WHITE)
	_p.dive = 0.0
	_p.legs_up = 0.0
	_f.body.chewing = false
	_game.sfx.muffle(0.0)
	_p.fx.set_layer("mouth", 0.0)


## Your eyes there, in mouth space.
func _eyes_to(spot: Vector3, dt: float, haste := 4.0) -> void:
	_c.fingers().bring(maw.at(spot), dt, haste)


func _sound(name: String, loud: float, pitch := 1.0) -> void:
	_game.sfx.play(name, maw.at(Vector3(0, 0, 0.1)), loud, pitch * randf_range(0.92, 1.08))


func _buzz(strength: float, seconds: float) -> void:
	for h in _p.hands:
		h.buzz(strength, seconds)


# --- Licking --------------------------------------------------------------

## Along the front of you: 0 is your feet, 1 your face.
func _along_you(t: float) -> Vector3:
	var feet := _p.head() + Vector3(0, -1.45, 0)
	return feet.lerp(_p.head() + Vector3(0, 0.12, 0), t)


## One stroke of her tongue from your feet to your face, `t` from 0 to 1.
func _stroke_up(t: float) -> void:
	var out := maw.global_basis.z.normalized()
	var on := _along_you(smoothstep(0.12, 0.8, t))
	# Coming, pressed on you, and gone over the top of your head.
	var gap := 0.55 * (1.0 - smoothstep(0.0, 0.14, t)) + 0.6 * smoothstep(0.86, 1.0, t) + 0.14
	var up := (Vector3.UP + out * lerpf(0.5, 0.05, smoothstep(0.1, 0.5, t))).normalized()
	maw.lick_at(on - out * gap, up, out, 7.0)
	maw.ripple = 1.0 if t > 0.1 and t < 0.85 else 0.0


func _run_licks(dt: float) -> void:
	const EVERY := 2.5
	var t := _c.time
	_eyes_to(Vector3(0, 0.12, lerpf(1.35, 0.92, smoothstep(1.5, 3.5, t))), dt)
	maw.gape = 0.85 * smoothstep(2.6, 3.4, t) * (1.0 - smoothstep(3.5 + LICKS * EVERY, 4.2 + LICKS * EVERY, t))
	var since := t - 3.5
	var n := int(since / EVERY)
	if since < 0.0 or n >= LICKS:
		maw.rest(5.0)
		maw.ripple = 0.0
	else:
		var part := fmod(since, EVERY) / EVERY
		_stroke_up(part)
		if n >= _step and part > 0.14:
			_step = n + 1
			_sound("lick", 0.0, [0.95, 1.0, 0.85][n])
			_p.marks.smear("saliva", _p.marks.saliva + 0.4)
			_buzz(0.6, 0.9)
		if n >= _bites and part > 0.74:
			# Over your face, with all of it.
			_bites = n + 1
			_p.goo.splat("saliva", 0.35 + 0.2 * n)
			_sound("squelch", -4.0)
			_buzz(0.9, 0.3)
	if t > 4.4 + LICKS * EVERY:
		_f.say("There. Now everyone can see whose you are.", 3.5)
		_game.hint("Slimy. Wipe your face with your hand.\nThe rest dries in half a day, or wash it off.", 6.0)
		_c._finish(-0.35, -0.1)


# --- In her mouth ---------------------------------------------------------

func _run_bite(dt: float) -> void:
	var t := _c.time
	if t - dt < 0.5 and t >= 0.5 and _c._fate == "" and doom != "":
		_c._fate = doom
	elif t - dt < 0.5 and t >= 0.5 and _c._fate == "":
		var luck := randf()
		var deadly := 0.12 + 0.3 * _c.anger
		_c._fate = "swallowed" if luck < deadly * 0.5 else ("finished" if luck < deadly and _c.trip == null else "spat")
	if _c._fate == "swallowed":
		legs = false
	if t < IN + CHEWS:
		_put_in(t, dt)
	elif _c._fate == "swallowed":
		_swallow(t - IN - CHEWS, dt)
	else:
		_spit_out(t - IN - CHEWS, dt)


func _put_in(t: float, dt: float) -> void:
	var near := Vector3(0, 0.12, lerpf(1.35, 0.95, smoothstep(1.0, 2.6, t)))
	var there := WATCH if legs else UNDER
	var going := smoothstep(4.6, IN, t)
	if legs:
		_p.legs_up = 1.0 if t > 3.6 else 0.0
	else:
		_p.dive = smoothstep(4.0, 5.2, t)
	maw.gape = smoothstep(2.0, 2.8, t)
	var inside := clampf((t - IN) / 0.8, 0.0, 1.0)
	if t < 2.6:
		# She runs it along her lips first.
		maw.lick(Vector3(0.16 * sin(t * 4.0), 0.05 + 0.05 * cos(t * 4.0), 0.06) if t > 1.0 else Vector3(0, -0.2, -0.25), Vector3(sin(t * 4.0), 0.4, 0.5), Vector3.UP, 6.0)
	elif t < 4.6:
		_stroke_up((t - 2.6) / 2.0)
		if t - dt < 2.9 and t >= 2.9:
			_sound("lick", 0.0)
			_buzz(0.6, 0.9)
		if t - dt < 4.1 and t >= 4.1:
			_p.goo.splat("saliva", 0.3)
			_p.marks.smear("saliva", 0.4)
	elif legs:
		_wrap_legs(t)
	else:
		_play_inside(t)
	# In and out a little, like a sweet.
	var suck := sin((t - IN) * 1.9) * inside
	there.z += (0.07 if legs else 0.09) * suck
	_eyes_to(near.lerp(there, going), dt, lerpf(4.0, 9.0, going))
	if t < IN:
		if t - dt < IN - 0.6 and t >= IN - 0.6:
			_sound("squelch", 0.0, 0.85)
		return
	if not legs:
		_game.sfx.muffle(0.55 * inside)
		_p.fx.set_layer("mouth", 0.25 * inside, Color(0.32, 0.05, 0.07))
	maw.gape = lerpf(1.0, 0.62 if legs else 0.7, inside * (0.5 + 0.5 * absf(suck)))
	if int((t - dt) / 1.6) != int(t / 1.6):
		_bites += 1
		_sound(["squelch", "lick"][_bites % 2], -1.0, randf_range(0.8, 1.05))
		var part: int = [BodyHealth.Part.L_LEG, BodyHealth.Part.R_LEG][_bites % 2] if legs else BodyHealth.Part.L_ARM + randi() % 2
		_p.health.damage(part, 5.0, "her teeth")
		_p.marks.smear("saliva", _p.marks.saliva + 0.25)
		_buzz(0.7, 0.4)


## Around your legs, and up between them and you.
func _wrap_legs(t: float) -> void:
	maw.ripple = 1.0
	var a := t * 2.3
	maw.lick(Vector3(0.2 * sin(a), 0.03 + 0.17 * sin(a * 0.5) * sin(a * 0.5), 0.3 + 0.06 * cos(a)),
		Vector3(0.8 * cos(a), 0.7, 0.5), Vector3(0.3 * sin(a), 0.6, -0.7), 5.0)


## Under your chin, up both sides, and now and then flat over your face.
func _play_inside(t: float) -> void:
	maw.ripple = 1.0
	if _slap <= -2.4:
		_slap = 0.75
		_p.goo.soak(0.3)
		_p.goo.splat("saliva", 0.35)
		_sound("squelch", 0.0, 0.9)
		_buzz(1.0, 0.4)
	if _slap > 0.0:
		var up := sin((0.75 - _slap) / 0.75 * PI)
		maw.lick(Vector3(0.05 * sin(t), lerpf(-0.2, 0.12, up), -0.36), Vector3(0, 0.9, 0.5), Vector3(0, 0.4, 0.9), 11.0)
		return
	var a := t * 1.7
	maw.lick(Vector3(0.2 * sin(a), -0.16 + 0.07 * sin(a * 2.0), -0.42 + 0.05 * cos(a)), Vector3(-0.5 * sin(a), 0.45, 1.0), Vector3(0.6 * sin(a), 0.9, 0.3), 5.0)


## Out again, wet from head to toe on that end.
func _spit_out(t: float, dt: float) -> void:
	if _fell > 0.0:
		_fall(dt)
		return
	var out := smoothstep(0.0, 1.5, t)
	_eyes_to((WATCH if legs else UNDER).lerp(Vector3(0, 0.15, 1.1), out), dt, 8.0)
	maw.gape = 1.0 - smoothstep(1.4, 2.4, t)
	maw.ripple = 0.0
	if t < 1.6:
		maw.lick(Vector3(0, -0.06, lerpf(-0.2, 0.55, out)), Vector3(0, 0.1, 1.0), Vector3.UP, 7.0)
	else:
		maw.rest(4.0)
	if t > 0.7:
		_p.dive = 0.0
		_p.legs_up = 0.0
		_game.sfx.muffle(0.0)
		_p.fx.set_layer("mouth", 0.0)
	if t - dt <= 0.0:
		_sound("squelch", 2.0, 0.8)
		_p.marks.smear("saliva")
		if not legs:
			_p.goo.soak(0.85)
			_p.goo.splat("saliva", 1.0)
	if t < 2.6:
		return
	if _c._fate == "finished":
		if _turn_away(dt):
			_f.say("Ugh, disgusting. I don't want it any more.", 4.0)
			_drop()
		return
	_f.say("Pfeh! Salty.", 3.0)
	if _p.goo.covered() > 0.2:
		_game.hint("You can hardly see.\nWipe her spit off your face with your hand.", 6.0)
	_c._finish(-0.5, 0.0)


## Along her tongue and down. You see all of it.
func _swallow(t: float, dt: float) -> void:
	const SLIDE := 3.4
	if t - dt <= 0.0:
		_f.body.grasp_close = 0.0
		_c.pinching = 0.0
		_sound("squelch", 2.0, 0.7)
	_c.pinching = 1.0 - smoothstep(0.0, 0.6, t)
	maw.swallow = smoothstep(0.5, 1.5, t)
	maw.gape = 1.0 - 0.95 * smoothstep(0.3, 1.6, t)
	var going := smoothstep(0.6, SLIDE, t)
	var deep := UNDER.lerp(Vector3(0, -0.16, -Maw.DEEP + 0.25), going)
	deep.y += 0.09 * sin(going * PI)
	_eyes_to(deep, dt, 9.0)
	maw.lick(Vector3(0, -0.12 + 0.2 * smoothstep(0.2, 1.4, t), -0.25), Vector3(0, 0.9, 0.3), Vector3(0, 0.3, 0.9), 5.0)
	_game.sfx.muffle(0.55 + 0.4 * going)
	_p.fx.set_layer("mouth", minf(0.97, 0.25 + 0.75 * smoothstep(1.2, SLIDE + 0.8, t)), Color(0.2, 0.02, 0.04))
	if t - dt < SLIDE - 0.7 and t >= SLIDE - 0.7:
		_game.sfx.play("gulp", _p.head(), 3.0, 0.9)
		_buzz(1.0, 0.9)
	if t > SLIDE + 1.2:
		_p.health.damage(BodyHealth.Part.THORAX, 999.0, "swallowed alive")


# --- Not to her taste -----------------------------------------------------

## Away from the counter, so that there is floor below you.
func _turn_away(dt: float) -> bool:
	if not _turned:
		_floor = _f.body.ground
		_turned = true
	var hand := _c.fingers()
	var spot := _f.body.ground + _f._forward() * 5.0 * Kitchen.K
	if _game.kitchen.can_stand(spot) and not _game.kitchen.is_covered(spot):
		_floor = spot
		return true
	_f._walk(dt, 0.0)
	_f.body.yaw += InHand.TURN * dt
	hand.bring(hand._carried(), dt)
	return _c.time > IN + CHEWS + 9.0


func _drop() -> void:
	_c.fingers().let_go()
	maw.close()
	_sound("splat", 0.0)
	_step = 0
	_fell = 0.001
	_c._hand = _p.global_position
	_c._clear_walls()
	_c._hold()
	_p.is_pinned = true


## Down to the floor in front of her, on your back or not, and then her foot.
func _fall(dt: float) -> void:
	const FALL := 1.3
	_fell += dt
	var t := minf(1.0, _fell / FALL)
	var to := _floor * Vector3(1, 0, 1) + Vector3(0, 0.05, 0)
	var at := _c._hand.lerp(to, t)
	at.y = lerpf(_c._hand.y, to.y, t * t)
	if _step == 0:
		_p.global_position = at
	_f._walk(dt, 0.0)
	_f.body.look_at_point = _p.head()
	if t < 1.0:
		return
	if _step == 0:
		_step = 1
		_c._on_you = false
		_game.sfx.play("slap", _p.head(), 2.0, 0.7)
		_p.health.damage(BodyHealth.Part.L_LEG + randi() % 2, 20.0, "spat out on the floor")
		_buzz(1.0, 0.6)
	var since := _fell - FALL
	_c._foot_down(lerpf(6.0, 0.35, smoothstep(2.2, 5.4, since)))
	_p.fx.set_layer("shadow", 0.4 * smoothstep(2.0, 5.0, since))
	if since > 5.4:
		_p.health.damage(BodyHealth.Part.THORAX, 999.0, "spat out and stepped on")
