class_name FootSenses
extends UnderSole
## What her feet leave behind in you: an ear that has been pressed against her sole while she
## walked, eyes that her big toe has closed, a day with her sock over your nose, a cheek that
## stuck to her, and the spin between her soles. Or all five in one evening. What stays of it
## is in senses.gd.

const THESE := ["ear", "blind", "mask", "stuck", "spun", "five"]
const SPEAKS := {
	"ear": ["Put your ear right there. I want you to hear me walk.", "You never hear me coming. Let's change that."],
	"blind": ["Look up. Look at my toe. No, keep looking.", "You see far too much."],
	"mask": ["I wore this one all week. Now you wear it.", "Here, something against the cold."],
	"stuck": ["My feet are all sweaty. Come and feel.", "Give me your cheek. This one."],
	"spun": ["Have you ever been a spinning top?", "Stand between my feet. Arms in."],
	"five": ["You have five senses. That's far too many for something your size.", "Count with me tonight. One to five."],
}
const EVENING := ["ear", "stuck", "spun", "blind", "mask"]  # smell last, since that one stays on you
const ROLLED := 1.15  # radians that she rolls your head over, so that your ear is against her

# Her walk, for the ear and for the cheek.
const TAKES := 4.0  # seconds until her foot is on you
const SHIFTS := 9.0  # that she stands there and shifts her weight, before it is over
const STANDS := 2.6  # seconds that she stops in between
const PULLS := 3  # before your cheek comes off
const LIFTS := 1.3  # metres
const PACE := 0.41  # she takes her time, so that you get all of it
const BACK := 3.6  # layout units that she steps away from you afterwards

# Her toe on your eyes.
const SINKS_IN := 15.0  # seconds from seeing it until it touches them
const PRESSES := 17.0
const LETS_GO := 3.0

# The mask.
const TIES := 9.0

# The spin.
const STROKES := 11
const FIRST := Vector2(4.2, 1.15)  # seconds for a stroke, at first and at last
const TURNS := 0.6  # radians your view goes along, at most
const SKIDS := 1.25  # layout units each sole slides

var side := 0
var steps := 0
var _under: Underfoot
var _phase := ""
var _since := 0.0
var _tread := -1.0
var _far := 0.0  # metres to where she goes, and INF once she has stopped halfway
var _still := 0.0
var _up := 0.0
var _sock: MeshInstance3D
var _stroke := 0
var _into := 0.0
var _turned := 0.0


func acts() -> Array:
	return THESE


## In her big evening she names each of them before she takes it.
func lines(what: String) -> Array:
	if _c.evening and what in EVENING:
		return [Talk.pick("five " + what)]
	return SPEAKS[what]


func possible(what: String) -> bool:
	var s := _p.senses
	if _f.body.rig == null:
		return false
	match what:
		"ear": return s.steps < 0
		"blind": return s.print_ <= 0.0
		"mask": return s.mask <= 0.0 and s.nose <= 0.0
		"stuck": return s.raw <= 0.0
		"spun": return s.dizzy <= 0.0
		"five": return s.steps < 0 and maxf(s.mask, maxf(s.raw, s.print_)) <= 0.0
	return true


func prepare(what: String) -> void:
	var s := _p.senses
	for one: String in EVENING if what == "five" else [what]:
		match one:
			"ear": s.steps = -1
			"blind": s.print_ = 0.0
			"mask": s.mask = 0.0
			"stuck": s.raw = 0.0
			"spun": s.dizzy = 0.0


func set_stage(_what: String) -> void:
	pass


func start(_what: String) -> void:
	_t = 0.0
	_over = -1.0
	_dying = false
	_since = 0.0
	_phase = "on"
	_still = 0.0
	_up = 0.0
	steps = 0
	side = randi() % 2
	var way_ := _c.asked_for()
	if way_ in ["left", "right"]:
		side = int(way_ == "right")
	for i in 2:
		_from[i] = _now(i)
	_ground = _f.body.ground
	_stroke = 0
	_into = 0.0
	_turned = 0.0


func clear() -> void:
	super()
	if _under != null:
		_under.stop()
		_under = null
	_p.spin = Basis.IDENTITY
	if _sock != null:
		_sock.queue_free()
		_sock = null
	_f.body.lid = null
	_f.body.lid_close = 0.0
	_f.in_your_face = false
	_p.harm.press = 0.0
	_p.fx.set_layer("ear", 0.0)
	_p.fx.set_layer("cloth", 0.0)


func run(what: String, dt: float) -> void:
	_t = _c.time
	_since += dt
	press.fresh()
	match what:
		"ear", "stuck": _run_walk(what, dt)
		"blind": _run_blind(dt)
		"mask": _run_mask(dt)
		"spun": _run_spun(dt)
		"five": _run_five(dt)
	if _c.act == what and what in ["blind", "spun"]:
		press.send()


func _at(when: float, dt: float) -> bool:
	return _t >= when and _t - dt < when


func _go(to: String) -> void:
	_phase = to
	_since = 0.0


# --- All five -------------------------------------------------------------

func _run_five(dt: float) -> void:
	_held(dt)
	if _at(0.1, dt):
		_c.evening = true
	if _at(4.5, dt):
		_f.say(Talk.pick("five begins"), 5.0)
		_game.hint("All five of them, tonight.", 5.0)
	if _t > 10.0:
		_f.past.note("all_five")
		_c.queue = EVENING.filter(func(a: String) -> bool: return possible(a))
		_c._finish(0.0, 0.0)


# --- On her sole while she walks ------------------------------------------

func _run_walk(what: String, dt: float) -> void:
	var body := _f.body
	var aside := 1.0 if side == 1 else -1.0
	if _under != null:
		_under.give_back()
	match _phase:
		"on":
			_foot_comes(what, dt)
			if _t < TAKES:
				press.send()
				return
			# From here that foot has you.
			body.foot_lay[1] = null
			body.feet[1] = body.feet[1] * Vector3(1, 0, 1)
			body.foot_yaw[1] = body.yaw
			_under = Underfoot.new(_p, _f)
			_under.begin(1, true)
			_c._clear_walls()
			_go("walks")
			_tread = -1.0
			_far = 0.0
			_still = 1.4
			_f.say(Talk.pick(what + " walks"), 4.0)
			if what == "ear":
				_game.hint("You hear everything that happens in there.", 4.0)
		"walks":
			_stroll(what, dt)
			if _far == INF and _f._path.is_empty() and body.step[1] < 0.0:
				_f._path.clear()
				_go("stops")
		"stops":
			_f._walk(dt * PACE, 0.0)
			_weighs(dt)
			if _since > SHIFTS + 0.6 and body.step[1] < 0.0 and body.step[0] < 0.0:
				_go("pulls" if what == "stuck" else "off")
				_from[1] = Transform3D(Basis(Vector3.UP, body.foot_yaw[1]), body.feet[1])
				_f.say(Talk.pick("ear done" if what == "ear" else "stuck pulls"), 4.0)
		"pulls":
			_pulls(dt)
		"off":
			_foot_goes(what, dt)
			return
	if _under != null:
		_under.tick(dt, true)
	body.look_at_point = _p.head() if _phase == "pulls" else body.ground + (_f._forward() * 30.0 + Vector3(0, 10, 0)) * Kitchen.K
	# She has rolled your head over on its side, with your ear on her skin.
	var roll := ROLLED if what == "ear" else 0.5
	_p.spin = Basis(_p.facing(), aside * roll * smoothstep(0.0, 2.4, _since if _phase == "walks" else 9.0))
	_listen(what, dt)


func _foot_comes(what: String, dt: float) -> void:
	var yaw := _f.body.yaw
	var lay := Basis(Vector3.UP, yaw)
	if _t - dt <= 0.0:
		_home = _f.body.feet[1]
		_lie(Footprint.heel_way(yaw))
		_f.in_your_face = true
	_f.body.look_at_point = _p.head()
	var on := SoleRoll.under_toes(_f.body)
	var t := smoothstep(0.6, TAKES, _t)
	var there := SolePress.over(1, lay, on, _p.head() * Vector3(1, 0, 1), 0.0) * Vector3(1, 0, 1)
	var at := _home.lerp(there, smoothstep(0.0, 0.75, t))
	at.y = 0.85 * Kitchen.K * sin(PI * smoothstep(0.0, 1.0, t))
	if t >= 1.0:
		at.y = 0.0
	_put_foot(1, Transform3D(lay, at))
	_f.body.ground = _ground.lerp(_ground + (there - _home) * 0.6, t)
	press.spare_you(Vector3.UP, 0.9)
	_p.squashed = lerpf(Player.PRONE_RANGE.y, Walkies.LIES, t)
	_p.fx.set_layer("shadow", 0.2 * t)
	if _at(TAKES - 0.2, dt):
		_game.sfx.play("sole_press", _p.head(), 0.0, 0.85)
		_game.sfx.play("squelch" if what == "stuck" else "press", _p.head(), -2.0, 0.7)
		_buzz(0.8, 0.5)
		_p.marks.smear("dirt", minf(1.0, _p.marks.dirt + 0.3 * _f.dirt))


## Straight across the room, with a stop halfway to do nothing in particular. Never round a
## corner: there that foot would have to go through her other leg, with you under it.
func _stroll(what: String, dt: float) -> void:
	var body := _f.body
	if _still > 0.0:
		_still -= dt
		if _far > 0.0:
			_weighs(dt)
		_f._walk(dt * PACE, 0.0)
		return
	if _far <= 0.0:
		_f._path = [_furthest()]
		_far = body.ground.distance_to(_f._path[0])
	elif _far < INF and body.ground.distance_to(_f._path[0]) < _far * 0.5 and body.step[1] < 0.0:
		_far = INF
		_still = STANDS
		_f.say(Talk.pick(what + " on"), 4.0)
	_f._walk(dt * PACE, Walkies.SPEED * Kitchen.K)


## The longest way she can go from here without turning much.
func _furthest() -> Vector3:
	var here := _f.body.ground
	var best := here + _f._forward() * 12.0 * Kitchen.K
	var most := -INF
	for s: Dictionary in Kitchen.SPOTS:
		var path: Array = _game.kitchen.path(here, s.pos * Kitchen.K)
		if path.is_empty():
			continue
		var way := (path[0] - here) * Vector3(1, 0, 1) as Vector3
		var far := way.length() / Kitchen.K
		var good := minf(far, 32.0) - 9.0 * absf(_f._forward().signed_angle_to(way.normalized(), Vector3.UP))
		if far > 8.0 and good > most:
			most = good
			best = here + way.limit_length(32.0 * Kitchen.K)
	return best


## Standing there, from one leg to the other. You hear every bit of it.
func _weighs(dt: float) -> void:
	var heavy := 0.5 + 0.5 * sin(_since * 1.5)
	_p.squashed = Walkies.LIES * lerpf(1.0, 0.85, heavy)
	_p.fx.set_layer("sides", 0.3 * heavy, DARK)
	if int(_since / 1.4) != int((_since - dt) / 1.4) and _since < SHIFTS:
		_creak(heavy)
		_game.sfx.play("skull_press", _p.head(), lerpf(-9.0, -1.0, heavy), Sfx.vary(0.8, 0.95))
		_hurt(BodyHealth.Part.HEAD, 1.0 + heavy, "her sole, step by step")
		_p.mind.hurt(1.5)


## What goes through you when that foot comes down, and what you hear in there.
func _listen(what: String, dt: float) -> void:
	var step: float = _f.body.step[1]
	var down := step < 0.0
	var ear := _p.head() + _p.camera.global_basis.orthonormalized() * Vector3(0.1 * (1.0 if side == 1 else -1.0), 0, 0)
	_game.sfx.muffle(0.75 if down else 0.45)
	_p.fx.set_layer("shadow", 0.28 if down else 0.1)
	_p.fx.set_layer("ear", 0.22 * float(down), DARK)
	if _tread >= 0.0 and down and _phase == "walks":
		steps += 1
		var heavy := 0.5 + 0.5 * minf(1.0, float(steps) / 6.0)
		_game.sfx.tread(_p.head(), 2.0, 0.85)
		_game.sfx.play("grind", ear, lerpf(-4.0, 3.0, heavy), Sfx.vary(0.6, 0.8))
		_game.sfx.play("sole_press", ear, 2.0, Sfx.vary(0.75, 0.9))
		_creak(heavy)
		_hurt(BodyHealth.Part.HEAD, 1.6 * heavy, "her sole, step by step")
		_hurt(BodyHealth.Part.THORAX, 2.2 * heavy, "her sole, step by step")
		_p.mind.hurt(2.5)
		_p.marks.smear("dirt", minf(1.0, _p.marks.dirt + 0.05 * _f.dirt))
	elif _tread < 0.0 and not down and _phase == "walks" and steps > 0:
		# Her skin comes off the floor, with you in it.
		_game.sfx.play("foot_peel", ear, 2.0, 0.8)
		_game.sfx.play("squelch", ear, -3.0, Sfx.vary(0.7, 0.9))
	_tread = step
	if down and int(_t / 0.7) != int((_t - dt) / 0.7):
		_game.sfx.play(["strain", "toes", "grind"].pick_random(), ear, -5.0, Sfx.vary(0.55, 0.75))
		_p.hands[side].buzz(0.35, 0.15)


## She lifts that foot, and your cheek goes with it. Three times.
func _pulls(dt: float) -> void:
	const EACH := 2.3
	var n := int(_since / EACH)
	var part := fmod(_since, EACH) / EACH
	var goal := 0.0
	if n < PULLS:
		goal = (0.3 + 0.18 * n) * LIFTS * smoothstep(0.1, 0.55, part) * (1.0 - smoothstep(0.75, 1.0, part))
	else:
		goal = LIFTS * smoothstep(0.0, 0.5, part)
	_up = goal
	_f._walk(dt * PACE, 0.0)
	_f.body.feet[1].y = _up
	if int(_since / 0.3) != int((_since - dt) / 0.3) and part > 0.1 and part < 0.7:
		_game.sfx.play("tape", _p.head(), lerpf(-8.0, 0.0, float(n) / PULLS), Sfx.vary(0.6, 0.8))
		_buzz(0.4 + 0.2 * n, 0.2)
		_hurt(BodyHealth.Part.HEAD, 0.8, "her skin, and yours on it")
	if n < PULLS and part - dt / EACH < 0.3 and part >= 0.3:
		_p.voice.cry("ouch", 0.0, 1.0)
	if n >= PULLS and part >= 0.5:
		# And then it comes off, and a little of you stays there.
		_game.sfx.play("tape", _p.head(), 5.0, 0.75)
		_game.sfx.play("squelch", _p.head(), 2.0, 1.2)
		_p.voice.cry("hurt")
		_hurt(BodyHealth.Part.HEAD, 12.0, "her skin, and yours on it")
		_buzz(1.0, 0.8)
		_p.mind.hurt(8.0)
		_p.senses.cheek = 1 if side == 1 else -1
		_p.senses.raw = Senses.RAW
		_f.past.note("raw_cheek")
		_f.bloody(1, _p.head(), 0.12)
		_f.cut_in(Talk.pick("stuck off"), 4.0)
		_game.hint("That cheek is raw. Don't touch it.", 5.0)
		_go("off")


## Off you, and back beside the other one.
func _foot_goes(what: String, dt: float) -> void:
	var body := _f.body
	if _under != null:
		_under.stop()
		_under = null
		_middle = _p.head()
		_from[1] = Transform3D(Basis(Vector3.UP, body.foot_yaw[1]), body.feet[1])
		_floor = _p.global_position.y
		_ground = body.ground
		_home = (_f._foot_home(1) - _f._forward() * BACK * Kitchen.K) * Vector3(1, 0, 1)
		if what == "ear":
			_p.senses.steps = side
			_f.past.note("hears_steps")
			_p.mind.hurt(6.0)
	press.fresh()
	var t := clampf(_since / 2.0, 0.0, 1.0)
	_p.global_position.y = lerpf(_floor, 0.0, 1.0 - pow(1.0 - smoothstep(0.0, 0.35, _since), 2.0)) if _floor > 0.02 else _p.global_position.y
	_p.spin = Basis(_p.facing(), _p.spin.get_rotation_quaternion().get_angle() * (1.0 if side == 1 else -1.0) * exp(-dt * 2.5))
	var to := Transform3D(Basis(Vector3.UP, body.yaw), _home)
	body.ground = _ground - _f._forward() * BACK * 0.6 * Kitchen.K * smoothstep(0.0, 1.0, t)
	_swing(1, to, t, 1.3 * Kitchen.K)
	if t < 0.7:
		press.spare_you(Vector3.UP, 0.9)
	_p.skin_near(0.01)
	_p.squashed = lerpf(Walkies.LIES, Player.PRONE_RANGE.y, t)
	body.look_at_point = _p.head()
	_game.sfx.muffle(0.45 * (1.0 - t))
	_p.fx.set_layer("shadow", 0.0)
	_p.fx.set_layer("ear", 0.0)
	_p.fx.set_layer("sides", 0.0)
	press.send()
	if what == "ear" and _since >= 2.4 and _since - dt < 2.4:
		_game.hint("She has stopped. You still hear her walk.", 5.0)
	if _since > 5.0:
		_p.spin = Basis.IDENTITY
		_p.squashed = INF
		body.foot_lay[1] = null
		_f.in_your_face = false
		_c._finish(-0.35, -0.2)


# --- Her toe on your eyes -------------------------------------------------

func _run_blind(dt: float) -> void:
	const OFF := 2.2 + SINKS_IN + PRESSES
	var yaw := _f.body.yaw
	if _t - dt <= 0.0:
		_home = _f.body.feet[1]
		_lie(Footprint.heel_way(yaw))
		_f.in_your_face = true
	_f.body.look_at_point = _p.head()
	# The pad of her big toe, over your face from now on.
	var on := SoleRoll.under_toes(_f.body)
	var comes := clampf((_t - 2.2) / SINKS_IN, 0.0, 1.0)
	var pressed := clampf((_t - 2.2 - SINKS_IN) / PRESSES, 0.0, 1.0)
	var off := clampf((_t - OFF) / LETS_GO, 0.0, 1.0)
	var high := lerpf(1.9, 0.0, 1.0 - pow(1.0 - comes, 2.2)) + 0.05 * sin(_t * 1.4) * (1.0 - comes)
	high += 1.6 * smoothstep(0.0, 1.0, off)
	on += Vector2(0.03 * sin(_t * 0.9), 0.04 * sin(_t * 1.3)) * pressed
	var lay := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, 0.1 * (1.0 - comes) + 0.02 * sin(_t * 1.1))
	var there := Transform3D(lay, SolePress.over(1, lay, on, _p.head() + Vector3.UP * high, 0.0))
	there.origin.y = maxf(there.origin.y, _f.body.lying_height(1, lay))
	if off >= 1.0:
		if _over < 0.0:
			_over = _t
			_from[1] = _now(1)
			_p.squashed = INF
		if _step_back(_t - _over):
			_f.in_your_face = false
			_c._finish(-0.4, -0.2)
		return
	_swing(1, there, clampf(_t / 2.2, 0.0, 1.0), 0.5 * Kitchen.K)
	_lean_on(smoothstep(0.0, 2.2, _t))
	press.spare_you(Vector3.UP, 0.9, SolePress.EYES + 0.006)
	_p.squashed = lerpf(Player.PRONE_RANGE.y, 0.25, smoothstep(0.6, 1.0, comes) * (1.0 - off))
	_f.body.toe_grip[1] = 0.2 * sin(_t * 1.6) * (1.0 - pressed)
	_p.fx.set_layer("shadow", 0.25 * comes * (1.0 - off))
	_game.sfx.muffle(0.6 * smoothstep(0.7, 1.0, comes) * (1.0 - off))
	_p.skin_near(0.01)
	_p.harm.press = smoothstep(0.0, 0.7, pressed) * (1.0 - smoothstep(0.1, 0.9, off))
	if _at(4.5, dt) or _at(11.0, dt):
		_f.say(Talk.pick("blind comes"), 4.0)
	if comes > 0.0 and comes < 1.0 and int(_t / 1.0) != int((_t - dt) / 1.0):
		_game.sfx.play("heart", _p.head(), lerpf(-8.0, 0.0, comes), lerpf(1.0, 1.4, comes))
	if pressed > 0.0 and off <= 0.0:
		if pressed * PRESSES < dt * 1.5:
			_game.sfx.play("sole_press", _p.head(), 0.0, 0.8)
			_f.say(Talk.pick("blind on"), 4.0)
			_game.hint("She pushes your eyes in.", 3.0)
		if int(_t / 0.9) != int((_t - dt) / 0.9):
			_creak(pressed)
			_game.sfx.play("skull_press", _p.head(), lerpf(-8.0, 1.0, pressed), Sfx.vary(0.85, 1.0))
			_hurt(BodyHealth.Part.HEAD, lerpf(0.6, 2.4, pressed), "her big toe, on your eyes")
			_p.mind.hurt(2.0)
			_p.marks.smear("dirt", minf(1.0, _p.marks.dirt + 0.04 * _f.dirt))
	if _at(OFF, dt):
		_p.senses.print_ = Senses.PRINT
		_f.past.note("toe_print")
		_game.sfx.play("foot_peel", _p.head(), 1.0, 0.9)
		_f.say(Talk.pick("blind off"), 4.5)
	if _at(OFF + 2.0, dt):
		_game.hint("The print of her toe stays in your eyes.", 5.0)


# --- Her sock over your nose ----------------------------------------------

## A strip cut out of a sock, held out between you and her, and then it is on your face.
func _run_mask(dt: float) -> void:
	_held(dt, 3.5)
	var view := _p.camera.global_basis.orthonormalized()
	if _sock == null:
		_sock = EyeHarm._tie_sock()
		_sock.layers = 1
		_c.add_child(_sock)
	var t := clampf((_t - 2.0) / (TIES - 2.0), 0.0, 1.0)
	# From in front of you, as big as your chest, down onto your nose.
	var far := lerpf(1.6, 0.0, smoothstep(0.0, 1.0, t))
	var wide := lerpf(4.0, 1.0, smoothstep(0.3, 1.0, t))
	var at := _p.head() + view * (Vector3(0.05, 0.02, -1.0).normalized() * far + Vector3(0, 0.12 * wide - 0.12, 0))
	_sock.global_transform = Transform3D(view.scaled(Vector3.ONE * wide), at)
	_sock.visible = _t < TIES and _t > 0.8
	_p.skin_near(maxf(0.03, minf(0.3, far * 0.7)))
	if _t < TIES - 0.8:
		_f.body.lid = at + view * Vector3(0.14 * wide, -0.08 * wide, -0.1 * wide)
		_f.body.lid_along = view.z
		_f.body.lid_close = 0.95
	else:
		_f.body.lid = null
	_p.fx.set_layer("cloth", 0.3 * smoothstep(0.55, 1.0, t) * (1.0 - smoothstep(TIES, TIES + 2.0, _t)), Color(0.1, 0.1, 0.03))
	if _at(3.0, dt):
		_f.say(Talk.pick("mask near"), 4.0)
	if _at(TIES, dt):
		_p.senses.mask = Senses.WEARS
		_game.sfx.play("yarn", _p.head(), 3.0, 0.8)
		_game.sfx.play("cloth", _p.head(), 2.0, 0.8)
		_buzz(0.9, 0.5)
		_p.voice.cry("gag_shut")
		_p.mind.hurt(8.0)
		_f.past.note("sock_mask")
	if _at(TIES + 0.9, dt):
		# A knot behind your head, and one more.
		_game.sfx.play("yarn", _p.head(), 2.0, 0.65)
		_buzz(0.6, 0.3)
	if _at(TIES + 1.4, dt):
		_f.say(Talk.pick("mask on"), 4.5)
	if int(_t / 2.1) != int((_t - dt) / 2.1) and _t > TIES:
		_game.sfx.play("sniff", _p.head(), -3.0, Sfx.vary(1.2, 1.35))
		_p.mind.hurt(1.5)
	if _t > TIES + 7.0:
		_game.hint("You can't get it off. It stays on for a day.", 6.0)
		_c._finish(-0.3, -0.3)


# --- Between her soles ----------------------------------------------------

## How she holds them when she sits down with you, like the covers of a book.
func _run_spun(dt: float) -> void:
	const BEGINS := 2.4
	if _t - dt <= 0.0:
		_p.active = false
		_p.velocity = Vector3.ZERO
		_p.wrapped_in = "hand"
		_middle = _p.head()
		_c._clear_walls()
		_slid = [0.0, 0.0]
	_f.body.look_at_point = _p.head()
	_f.body.knees_out = smoothstep(0.0, 1.5, _t) if _over < 0.0 else 1.0 - smoothstep(0.0, 1.6, _t - _over)
	if _over >= 0.0:
		var t := smoothstep(0.0, 1.6, _t - _over)
		for i in 2:
			var from := page(i, OPEN, SPREAD, _middle)
			_put_foot(i, Transform3D(from.basis, from.origin.lerp(shown(i).origin, t)) if t < 1.0 else shown(i))
		_guard_page(OPEN)
		_spins(dt, 0.0, exp(-(_t - _over) * 1.2))
		if _t - _over > 4.0:
			_p.wrapped_in = ""
			_p.active = true
			_c._finish(-0.45, -0.15)
		return
	var comes := smoothstep(0.0, BEGINS, _t)
	var hard := clampf(float(_stroke) / (STROKES - 1), 0.0, 1.0)
	var shut := smoothstep(BEGINS, BEGINS + 0.9, _t)
	if shut >= 1.0:
		_into += dt / lerpf(FIRST.x, FIRST.y, hard)
		if _into >= 1.0:
			_into -= 1.0
			_stroke += 1
			if _stroke in [3, 6, 9]:
				_f.say(Talk.pick("spun faster"), 2.5)
			if _stroke >= STROKES:
				_over = _t
				_slid = [0.0, 0.0]
				_p.senses.dizzy = Senses.DIZZY
				_f.past.note("spun")
				_p.mind.hurt(10.0)
				_f.say(Talk.pick("spun done"), 4.5)
				_game.hint("The floor won't hold still under your feet.", 5.0)
				if not _p.voice.cry("gag"):
					_game.sfx.play("gag", _p.head(), -2.0, 0.9)
				return
	# One goes forward and the other back, and then the other way round.
	var way_ := 1.0 if _stroke % 2 == 0 else -1.0
	var swing := sin(_into * PI) * way_ * shut
	var far := lerpf(lerpf(1.6, OPEN, comes), ROLLS_AT, shut)
	_slid = [-SKIDS * 0.5 * swing, SKIDS * 0.5 * swing]
	for i in 2:
		var at := page(i, far, lerpf(0.5, SPREAD, comes) * (1.0 - 0.9 * shut), _middle)
		at.origin -= at.basis.z * _slid[i] * Kitchen.K
		_put_foot(i, at)
	_guard_page(far)
	_spins(dt, swing * TURNS * lerpf(1.0, 0.7, hard), 1.0)
	_p.fx.set_layer("sides", (0.12 + 0.3 * hard) * shut, DARK)
	_game.sfx.muffle(0.6 * shut)
	if _at(BEGINS, dt):
		_f.say(Talk.pick("spun begins"), 3.5)
	if _at(BEGINS + 0.8, dt):
		_game.sfx.play("press", _p.head(), -4.0, 0.8)
		_p.marks.smear("dirt", minf(1.0, _p.marks.dirt + 0.15 * _f.dirt))
	if shut < 1.0:
		return
	var quick := lerpf(0.7, 0.28, hard)
	if int(_t / quick) != int((_t - dt) / quick):
		_game.sfx.play(["soles_rub", "crawl", "slap"].pick_random(), _p.head(), lerpf(-5.0, 2.0, hard), lerpf(0.7, 1.25, hard))
		_buzz(0.3 + 0.6 * hard, 0.12)
	if int(_t / 1.3) != int((_t - dt) / 1.3):
		_hurt(BodyHealth.Part.THORAX, lerpf(0.8, 2.6, hard), "between her soles")
		_hurt(BodyHealth.Part.L_ARM + randi() % 2, lerpf(0.6, 2.4, hard), "between her soles")
		_p.mind.hurt(1.2)


## Your view goes a little with every stroke. The rest of you turns much further.
func _spins(_dt: float, goal: float, share: float) -> void:
	var to := goal * share if _over < 0.0 else _turned * share
	_turn_you(to - _turned)
	_turned = to
