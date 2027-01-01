class_name RipOuts
extends RefCounted
## The days she takes you out of her boot, see enthralled.gd: she peels you off the insole,
## does one of these things with you, and sews you back in. Whatever she takes stays gone.

const STEPS := ["peel", "lay back", "sew again", "press in"]
const DIP := 0.7  # seconds to another place, with her hand over you
const LINES := {
	"rag": ["Use the raw side. It's wetter.", "My feet are filthy. You have a whole side I haven't used yet."],
	"chew": ["I need something to chew on. There's a film on.", "Open wide. No, me."],
	"stuffing": ["You're getting thin. I like a soft sole."],
	"wash": ["These boots stink. Everything that's in them, too."],
	"clippers": ["The new ones are a size smaller. Hold still."],
	"polish": ["Keep them apart for me. And don't breathe on it."],
	"tongue": ["That sound you make. Every morning. It gets on my nerves."],
	"ribs": ["Something in here pokes me. Where is it?"],
}
const TAKES := {"chew": 46.0, "stuffing": 33.0, "wash": 42.0, "clippers": 30.0, "tongue": 21.0, "ribs": 17.0}
const SUDS := Color(0.75, 0.85, 0.9)
const FIRE := Color(0.7, 0.25, 0.05)

var burning := 0.0  # seconds that the remover still burns
var _e: Enthralled
var _game: Node3D
var _p: Player
var _f: Friend
var _t := 0.0
var _n := 0
var _act := false  # one of her ordinary scenes is running
var _leg := 1
var _drum: Node3D
var _shoes: Array[MeshInstance3D] = []
var _bits: Array[Node3D] = []
var _maw: Maw
var _blot: MeshInstance3D
var _strip: MeshInstance3D


func _init(e: Enthralled, game: Node3D) -> void:
	_e = e
	_game = game
	_p = game.player
	_f = game.friend


func begin(what: String) -> void:
	_t = 0.0
	_n = 0
	_act = false
	match what:
		"peel":
			_e._on_table(true)
			if _e.s.seams.get_child_count() == 0 and _e._loose_for <= 0:
				_e._sew_all()
			_e.s.boot.visible = true
			_e.s.boot.top_level = true
			_e.s.boot.global_transform = _e._in_boot_there() * _e._boot_home
		"sew again":
			_e.s.unpick()
			_e._plan_holes(9)
		"press in":
			_e.s.unpick()
		"chew", "wash", "rag", "polish":
			pass
		_:
			if LINES.has(what):
				_say(what)


func clear() -> void:
	_end_act()
	if _drum != null:
		_drum.queue_free()
		_drum = null
	if _maw != null:
		_maw.close()
		_maw.queue_free()
		_maw = null
	for n: Node3D in _bits + [_blot, _strip]:
		if n != null:
			n.queue_free()
	_bits.clear()
	_blot = null
	_strip = null
	_f.body.chewing = false


func run(what: String, dt: float) -> bool:
	_t += dt
	match what:
		"peel": return _peel(dt)
		"lay back": return _lay_back(dt)
		"sew again": return _e._sew(dt, true)
		"press in": return _press_in(dt)
		"rag": return _borrow("rag", "harsh", dt)
		"polish": return _borrow("toes", "", dt)
		"chew": return _chew(dt)
		"stuffing": return _stuff(dt)
		"wash": return _wash(dt)
		"clippers": return _clip(dt)
		"tongue": return _tongue(dt)
		"ribs": return _ribs(dt)
	return true


func _say(what: String) -> void:
	_e.say((LINES[what] as Array).pick_random(), 3.5)


func _at(t: float, dt: float) -> bool:
	return _t >= t and _t - dt < t


func _pain(much: float, dt: float) -> void:
	_p.fx.set_layer("pain", maxf(much, _p.fx.narrow_of("pain") - dt * 0.3), Color(0.45, 0.0, 0.03))


func _hurt(kind: String, hard := 1.0) -> void:
	_e.cry(kind)
	_e.buzz(hard, 0.4)


## One fingertip on you there, coming from `way` off.
func _finger(at: Vector3, off: Vector3, pads := false) -> void:
	_f.body.probe_one = true
	_f.body.probe_pads = pads
	_f.body.probe_way = -off.normalized()
	_f.body.probe_palm = Vector3(0, 0, 1) if absf(off.normalized().z) < 0.8 else Vector3(0, 1, 0)
	_f.body.probe = at


func _no_finger() -> void:
	_f.body.probe = null
	_f.body.probe_one = false
	_f.body.probe_pads = false


func _pinch(at: Vector3, close := 1.0) -> void:
	_f.body.grasp = at
	_f.body.grasp_close = close
	_f.body.grasp_thumb = 1.0
	_f.body.grasp_above = true


func _no_pinch() -> void:
	_f.body.grasp = null
	_f.body.grasp_above = false


func _lies(dt: float) -> void:
	_e.ride()
	_e.arms(dt)
	_e.look_on()
	_p.skin_near(0.04)


# --- Off the insole, and back ---------------------------------------------

## She doesn't cut the thread. It doesn't give, so you do.
func _peel(dt: float) -> bool:
	const HOOKS := 2.6
	const TORN := 10.5
	const AWAY := 11.0
	const LIFTED := 15.0
	_e.sewn = _t < HOOKS
	_lies(dt)
	var s := _e.s
	var seams := s.seams.get_children()
	var off := smoothstep(HOOKS, TORN, _t)
	if _t < AWAY:
		_e._lift = Vector3(0, 0.32 * off, 0)
		var side := 0.44 - 0.1 * smoothstep(0.0, HOOKS, _t)
		var from := Vector3(-0.9, 0.5, 0.35)
		_finger(_e.beside(side, 0.0, 0.38) + from.normalized() * (1.6 * (1.0 - smoothstep(0.3, HOOKS, _t)) + 2.6 * smoothstep(TORN + 0.05, AWAY, _t)), from)
	else:
		_no_finger()
		var t := smoothstep(AWAY + 1.3, LIFTED, _t)
		# Away from your face first, and then from above.
		var wide := 1.0 - smoothstep(AWAY + 0.3, AWAY + 0.9, _t)
		var down := 1.0 - smoothstep(AWAY + 0.5, AWAY + 1.1, _t)
		_e._lift = Vector3(0, 0.32 + 0.75 * sin(PI * clampf(t * 0.94 + 0.12, 0.0, 1.0)), 0) * (1.0 - t) + Enthralled.ASIDE * t + Vector3(0, 0.4 * sin(PI * t), 0)
		_pinch(_e.beside(0.0, 0.2, 0.42) + Vector3(-2.2 * wide, 2.4 * down, 0.9 * down), smoothstep(AWAY + 0.8, AWAY + 1.3, _t) * (1.0 - smoothstep(LIFTED, LIFTED + 0.5, _t)))
	if _at(0.6, dt):
		_e.say("Come off. Come OFF.", 2.5)
	if _at(HOOKS - 0.4, dt):
		_e.play("leather", -2.0)
	if _at(HOOKS, dt) or _at(HOOKS + 3.4, dt):
		_e.play("skin_off", 0.0, 0.94, 1.04)
	var gone := int(off * maxi(1, seams.size()))
	if gone > _n:
		_n = gone
		_e.play("stitch_tear", 1.0)
		_pain(0.4, dt)
		_e.buzz(1.0, 0.18)
		# The thread stays in the leather. What was around it went along with you.
		for bit in seams[mini(gone, seams.size()) - 1].get_children().slice(1):
			bit.queue_free()
		if gone % 4 == 1:
			_hurt("hurt" if gone < 9 else "broken")
		if gone > seams.size() / 2:
			s.leave_back(_e._eyes)
	_pain(0.0, dt)
	if _at(TORN, dt):
		s.leave_back(_e._eyes)
		_e.play("suck_off", 1.0)
		_hurt("broken")
		for part in [BodyHealth.Part.THORAX, BodyHealth.Part.STOMACH]:
			_p.health.stained[part] = 1.0
	if _at(LIFTED, dt):
		_e.play("slap", -4.0, 0.8, 0.9)
		_e.think("That is your back, over there.")
	if _t > LIFTED + 0.6:
		_no_pinch()
	return _t > LIFTED + 2.6


func _lay_back(dt: float) -> bool:
	const TAKES := 3.6
	const AWAY := 0.7  # her hand goes up before it goes home
	if _t - dt <= 0.0 and _e._lift == Vector3.ZERO:
		_to_table()
	if _e.hand != null:
		return false
	_p.fx.blackout = maxf(0.0, _p.fx.blackout - dt / DIP)
	_lies(dt)
	var t := smoothstep(0.7, TAKES - 0.3, _t)
	_e._lift = Enthralled.ASIDE * (1.0 - t) + Vector3(0, 0.9 * sin(PI * t), 0)
	_pinch(_e.beside(0.0, 0.2, 0.42) + Vector3(0, 1.4 * (1.0 - smoothstep(0.0, 0.7, _t)), 0) + Vector3(0, 2.0, 1.6) * smoothstep(TAKES, TAKES + AWAY, _t),
		smoothstep(0.3, 0.7, _t) * (1.0 - 0.6 * smoothstep(TAKES, TAKES + 0.3, _t)))
	if _at(TAKES - 0.4, dt):
		_e.play("foam", 0.0)
		_e.play("squelch", 0.0)
	if _t < TAKES + AWAY:
		return false
	_e._lift = Vector3.ZERO
	_no_pinch()
	return true


## By now your skin and the leather only have to touch.
func _press_in(dt: float) -> bool:
	const TAKES := 9.0
	const COMES := 1.5  # seconds until her hand is there, and it stays high until then
	_lies(dt)
	_e.sewn = true
	if _at(0.5, dt):
		_e._her("grown")
	var t := _t - COMES
	var n := maxi(0, int(t / 2.0))
	var down := maxf(0.0, sin(PI * fmod(maxf(0.0, t), 2.0) / 2.0))
	var spots := [[0.4, 0.66], [-0.4, 0.66], [0.05, 0.95], [0.1, 1.1], [-0.1, 1.15]]
	var spot: Array = spots[mini(n, 4)]
	_finger(_e.beside(spot[0], 0.24 - 0.12 * down + 0.7 * (1.0 - smoothstep(0.0, 0.3, down)), spot[1]) + Vector3(-0.8, 1.8, 1.8) * (1.0 - smoothstep(-0.4, 0.5, t)), Vector3(0, 0.75, 0.6), true)
	if t > 0.0 and int((t + 1.0) / 2.0) != int((t + 1.0 - dt) / 2.0):
		_e.play("foam", 0.0)
		_e.play("skin_drag", -3.0)
		_e.buzz(0.7, 0.4)
	if t < TAKES:
		return false
	_no_finger()
	_e.s.grow(clampf((_e.day - 2) / 24.0, 0.0, 1.0), _e._eyes)
	return true


## On the counter beside the insole, as if she had just put you there.
func _to_table() -> void:
	_e._on_table(true)
	_e.s.leave_back(_e._eyes)
	_e.sewn = false
	_e._lift = Enthralled.ASIDE
	_e.ride()
	_p.fx.blackout = 1.0


## Her hand is over you, and then you are somewhere else. True once it is time for that.
func _dipped(dt: float) -> bool:
	_p.fx.blackout = clampf(_t / DIP, 0.0, 1.0)
	if _t < DIP:
		_lies(dt)
		_pinch(_e.beside(0.0, lerpf(1.8, 0.35, _t / DIP), 0.5), _t / DIP)
		return false
	_no_pinch()
	return true


# --- One of her ordinary scenes, with what is left of you -------------------

func _borrow(what: String, way: String, dt: float) -> bool:
	var c := _e.c
	if not _act:
		if _n == 1:
			return true
		if _t - dt <= 0.0:
			_say("rag" if what == "rag" else "polish")
		if not _dipped(dt):
			return false
		_act = true
		_n = 0
		_t = 0.0
		_e.s.visible = false
		_e.s.put_away()
		_f.lean(Vector2.ZERO, 0.0, true)
		_e.press.clear()
		_p.is_pinned = false
		c._asked = way
		c.place = "hand"
		c._rehearse_visit(what)
		# She has said what she wants already.
		return false
	_p.fx.blackout = 1.0 - clampf(_t / DIP, 0.0, 1.0)
	c.tick(dt)
	_e.arms(dt)
	if c.act == what:
		_n = 2
		if what == "toes":
			_polish(c.time, dt)
		elif int(c.time / 1.7) != int((c.time - dt) / 1.7):
			_e.play("bone_grate" if int(c.time) % 2 == 0 else "stitch_tear", -5.0)
			_p.fx.set_layer("pain", 0.25, Color(0.45, 0.0, 0.03))
		_pain(0.0, dt)
	if _n == 2 and c.act != what or _t > 110.0:
		_end_act()
		_n = 1
		_to_table()
		return true
	return false


func _end_act() -> void:
	var c := _e.c
	if not _act or c == null or not is_instance_valid(c):
		return
	_act = false
	for part: Owning in [c.teasing, c.trample, c.under_sole, c.foot_play]:
		part.clear()
	if c.visit != null:
		c.visit.clear()
		c.visit = null
	c.act = ""
	_p.fx.set_layer("polish", 0.0)
	_p.fx.set_layer("burns", 0.0)
	_p.free_from_pin()
	_f.body.toe_grip = [0.0, 0.0]


## A drop goes wrong, and then she takes the remover.
func _polish(t: float, dt: float) -> void:
	for n: float in [1.0, 2.6, 4.2]:
		if t >= n and t - dt < n:
			_e.play("wipe", -9.0, 0.7, 0.8)
	if t >= 5.4 and t - dt < 5.4:
		_e.say("Oops. That one went wrong. Where's the remover?", 3.0)
		_e.play("drip", -2.0)
	_p.fx.set_layer("polish", 0.3 * smoothstep(5.4, 6.0, t) * (1.0 - smoothstep(8.4, 9.4, t)), Color("b3123e"))
	if t >= 8.4 and t - dt < 8.4:
		_e.play("spray", -4.0, 0.6, 0.7)
		_e.play("suck_off", -5.0, 1.3, 1.4)
		_hurt("broken")
		burning = 60.0
	if burning > 0.0:
		burning -= dt
		_p.fx.set_layer("burns", (0.26 + 0.1 * sin(t * 5.0)) * minf(1.0, burning), FIRE)
		if int(t / 3.1) != int((t - dt) / 3.1):
			_hurt("hurt", 0.6)
	if t >= 11.0 and t - dt < 11.0:
		_e.think("It runs down her toe and into your open back. It doesn't stop burning.")


# --- Chewing ---------------------------------------------------------------

## Your leg, like gum, for the length of a film.
func _chew(dt: float) -> bool:
	const TURNS := 11.0  # seconds until she takes it out to look at it
	if _maw == null:
		if _t - dt <= 0.0:
			_say("chew")
		if not _dipped(dt):
			return false
		_t = 0.0
		_e.s.visible = false
		_e.s.put_away()
		_leg = randi() % 2
		_e.take_you(_game.window_pose().at - Vector3(0, 0, -2.0 * Kitchen.K))
		_maw = _e._maw
		_e._sound_around("tv_talk", -14.0)
		_p.fx.blackout = 1.0
	_p.fx.blackout = 1.0 - clampf(_t / DIP, 0.0, 1.0)
	var all: float = TAKES.chew
	var hand := _e.hand
	hand.hold(dt)
	_maw.tick(dt)
	_e.arms(dt)
	_p.one_leg = _leg
	_p.legs_up = 1.0
	var turn := fmod(_t, TURNS)
	var in_ := smoothstep(0.8, 3.0, turn) * (1.0 - smoothstep(TURNS - 1.6, TURNS - 0.2, turn))
	var deep := 0.1 + 0.06 * int(_t / TURNS)
	# She watches the film, and only looks at you when she has you out.
	var level: Vector3 = _p.head() + (_f.body.eye() - _maw.global_position).project(Vector3.UP)
	_f.body.look_at_point = level
	_f.body.grasp_thumb = 1.0 - in_
	hand.bring(_maw.at(Vector3(0, 0.14, 1.35).lerp(Vector3(0, 0.22, 0.28 - deep * 0.4), in_)), dt, 3.0 + 4.0 * in_)
	var chews := 0.5 + 0.5 * sin(_t * 4.4)
	if in_ > 0.9:
		_maw.gape = lerpf(0.5, 0.16, chews)
		_maw.bite = 0.85 * chews
		_maw.ripple = 1.0
		_maw.lick(Vector3(0.2 * sin(_t * 1.9), 0.06, 0.1), Vector3(0.8 * cos(_t * 1.9), 0.6, 0.5), 5.0)
		if int(_t * 4.4 / TAU) != int((_t - dt) * 4.4 / TAU):
			_n += 1
			_e.play("chew", 1.0, 0.85, 1.05)
			if _n % 3 == 0:
				_e.play("grind" if _n < 12 else "squelch", -1.0, 0.75, 0.95)
			_e.buzz(0.7, 0.3)
			_pain(0.3, dt)
			if _n % 6 == 2:
				_hurt("hurt" if _n < 12 else "groan", 0.8)
			if _n == 3:
				_p.health.ruined[BodyHealth.Part.L_LEG + _leg] = true
				_p.health.fractured[BodyHealth.Part.L_LEG + _leg] = true
				_p.health.hp[BodyHealth.Part.L_LEG + _leg] = 0.0
				_p.health.wounded[BodyHealth.Part.L_LEG + _leg] = true
			_p.marks.smear("saliva", minf(1.0, _p.marks.saliva + 0.08))
	else:
		_maw.gape = 0.62 * smoothstep(0.0, 1.0, turn) * (1.0 - smoothstep(TURNS - 0.6, TURNS, turn))
		_maw.bite = 0.0
		_maw.rest()
	_p.fx.set_layer("grip", 0.24 * in_ * chews, Color(0.3, 0.0, 0.03))
	_pain(0.0, dt)
	for m: Array in [[TURNS - 0.8, "Still a hard bit in there."], [TURNS * 2.0 - 0.8, "Shh. This is the good part."], [TURNS * 3.0 - 0.8, "There. All soft."]]:
		if _at(m[0], dt):
			_e.say(m[1], 2.6)
			_e.play("suck_off", -4.0)
	if _t > all - DIP:
		_p.fx.blackout = clampf((_t - all + DIP) / DIP, 0.0, 1.0)
	if _t < all:
		return false
	_e._sound_around("")
	_maw = null
	_e._let_go_of_you()
	_p.fx.set_layer("grip", 0.0)
	_e.taken["chewed"] = int(_e.taken.get("chewed", 0)) + 1
	_to_table()
	return true


# --- On the counter ----------------------------------------------------------

## Open, full of whatever lay in her boots, and shut again.
func _stuff(dt: float) -> bool:
	const CUT := 6.5
	const WADS := 5
	const EACH := 3.8
	_lies(dt)
	var tools := _e.s
	var belly := _belly(0.55)
	var up := Vector3(0.3, 1.0, 0.75).normalized()
	if _t < CUT:
		_cut(_belly(0.25), _belly(1.0), up, CUT, dt)
		return false
	var since := _t - CUT
	var n := int(since / EACH)
	var u := fmod(since, EACH) / EACH
	if n < WADS:
		if _bits.size() <= n:
			var w := tools.wad(0.1, n + 3)
			_game.add_child(w)
			_bits.append(w)
		# What lay in her boots for years, held by the tweezers and pushed in with them.
		var wad := _bits[n]
		var down := smoothstep(0.08, 0.45, u)
		var in_ := smoothstep(0.5, 0.82, u)
		wad.global_position = belly + up * (1.5 * (1.0 - down) + 0.07 - 0.15 * in_) + Vector3(0.025 * sin(n * 2.0), 0, 0.04 * sin(n * 1.7))
		wad.scale = Vector3.ONE * lerpf(1.0, 0.4, in_)
		wad.visible = u < 0.86
		var tip := wad.global_position + up * (0.02 if u < 0.84 else 0.02 + 1.4 * smoothstep(0.84, 1.0, u))
		tools.squeeze(0.07 if u < 0.84 else 0.14)
		_e.hold_tool(tools.tweezers, tip, up, 3.4)
		if _passes(u, 0.54, dt / EACH) or _passes(u, 0.7, dt / EACH):
			_e.play("fluff", 1.0)
			_e.play("squelch", -2.0, 0.8, 1.0)
			_e.buzz(0.7, 0.4)
			_pain(0.34, dt)
			if n % 2 == 0:
				_hurt("gag" if n > 2 else "hurt", 0.7)
		_blot.scale.x = 0.04 + 0.008 * n
		_pain(0.0, dt)
		return false
	tools.tweezers.visible = false
	# Four stitches, quick ones.
	var k := since - WADS * EACH
	var m := clampi(int(k / 1.9), 0, 3)
	var v := fmod(k, 1.9) / 1.9
	if k >= 7.6:
		_e.s.put_away()
		_e.s.lamp.visible = true
		_no_pinch()
		_e.taken["stuffed"] = true
		_e.say("There. Nice and round.", 2.5)
		_drop_bits()
		return true
	var hole := _belly(0.3 + 0.22 * m) + Vector3(0.04 - 0.08 * smoothstep(0.3, 0.6, v), 0, 0)
	_e.hold_tool(_e.s.needle, hole + Vector3(0.1, 1.0, 0.4).normalized() * (0.4 * (1.0 - smoothstep(0.0, 0.25, v)) - 0.1 * sin(PI * clampf((v - 0.25) / 0.4, 0.0, 1.0)) + 0.6 * smoothstep(0.65, 1.0, v)), Vector3(0.1, 1.0, 0.4), 1.35)
	if _passes(v, 0.28, dt / 1.9):
		_e.play("needle_pop", 0.0)
		_pain(0.3, dt)
	if _passes(v, 0.6, dt / 1.9):
		_e.play("thread_drag", -2.0, 1.1, 1.25)
		_blot.scale.x *= 0.72
	_pain(0.0, dt)
	return false


func _passes(u: float, at: float, du: float) -> bool:
	return u >= at and u - du < at


## On the front of your belly, from your ribs at 0 to your hips at 1.
func _belly(along: float) -> Vector3:
	return _e.on_body(BodyHealth.Part.THORAX, 0.8).lerp(_e.on_body(BodyHealth.Part.STOMACH, 1.0), along) + Vector3(0, 0.085, 0.065)


## Her scissors, from there to there.
func _cut(from: Vector3, to: Vector3, up: Vector3, ends: float, dt: float) -> void:
	var s := _e.s
	var starts := ends * 0.4
	var t := smoothstep(starts, ends - 0.5, _t)
	s.snip(0.1 + 0.08 * sin(_t * 9.0) if _t > starts else 0.14)
	_e.hold_tool(s.scissors, from.lerp(to, t) - up * 0.03 * smoothstep(starts - 0.3, starts, _t) + up * (1.6 * (1.0 - smoothstep(0.1, starts - 0.2, _t)) + 1.2 * smoothstep(ends - 0.4, ends, _t)), up, 2.9)
	if _at(starts, dt):
		_e.play("needle_pop", 2.0, 0.7, 0.8)
		_hurt("broken")
		_pain(0.45, dt)
		if _blot == null:
			_blot = _wound(from, Vector3(0.03, 0.014, 0.02))
	if _t > starts and int(_t / 0.45) != int((_t - dt) / 0.45):
		_e.play("stitch_tear", -1.0, 0.8, 1.0)
		_e.buzz(0.7, 0.2)
	if _blot != null:
		_blot.global_position = from.lerp(to, t * 0.5)
		_blot.look_at(to + (to - from), Vector3.UP)
		_blot.scale = Vector3(0.03, 0.014, 0.015 + from.distance_to(to) * 0.5 * t)
	_pain(0.0, dt)
	if _t > ends - dt * 1.5:
		s.scissors.visible = false


## Something open on you.
func _wound(at: Vector3, size: Vector3) -> MeshInstance3D:
	var m := Toon.ball(1.0, Toon.mat(Insole.MEAT, 0.0))
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_game.add_child(m)
	m.global_position = at
	m.scale = size
	return m


func _drop_bits() -> void:
	for n in _bits:
		n.queue_free()
	_bits.clear()
	if _blot != null:
		_blot.queue_free()
		_blot = null


## Click. Click. Click.
func _clip(dt: float) -> bool:
	const COMES := 4.0
	const EACH := 3.6
	const CUTS := 6
	_lies(dt)
	var s := _e.s
	var n := clampi(int((_t - COMES) / EACH), 0, CUTS - 1)
	var u := clampf((_t - COMES - n * EACH) / EACH, 0.0, 1.0)
	var before: float = _e.taken.get("cut", 0.0)
	var want := minf(1.0, before + 0.5)
	# The toes first, then the feet, slice by slice.
	var long := lerpf(1.13, 1.0, lerpf(before, want, (n + 0.5) / CUTS))
	var tip := _e.beside(0.0, 0.1, long) + Vector3(0, 0.0, 1.6) * (1.0 - smoothstep(0.5, COMES, _t))
	tip.z += 0.35 * (smoothstep(0.62, 0.9, u) if _t > COMES and n < CUTS - 1 else 0.0) * (1.0 - smoothstep(0.9, 1.0, u))
	if _t > COMES + CUTS * EACH:
		tip.z += 1.8 * smoothstep(0.0, 1.8, _t - COMES - CUTS * EACH)
	s.clippers.visible = true
	s.clippers.global_transform = Transform3D(Basis.IDENTITY, tip)
	var open := 0.34 * (1.0 - smoothstep(0.1, 0.42, u) + smoothstep(0.5, 0.62, u)) if _t > COMES else 0.34
	s.clip(open)
	_pinch(tip + Vector3(0, 0.35, 3.4))
	if _t < COMES:
		return false
	if _t < COMES + CUTS * EACH:
		if _passes(u, 0.14, dt / EACH):
			_e.play("strain", -3.0)
			_e.buzz(0.6, 0.6)
		if _passes(u, 0.42, dt / EACH):
			_e.play("clipper", 3.0)
			_e.play("bone", 0.0, 1.0, 1.2)
			_e.buzz(1.0, 0.4)
			_pain(0.55, dt)
			_hurt(["hurt", "broken"][n % 2])
			_p.own.cut = lerpf(before, want, (n + 1.0) / CUTS)
			for k in 2:
				_p.health.stained[BodyHealth.Part.L_LEG + k] = 1.0
				_p.health.wounded[BodyHealth.Part.L_LEG + k] = true
				var slice := _wound(_e.beside((0.1 if k == 1 else -0.1) + 0.02 * n, 0.03, long + 0.1 + 0.05 * n), Vector3(0.045, 0.025, 0.02))
				slice.rotation.y = n * 1.3 + k
				_bits.append(slice)
		if n == 2 and _passes(u, 0.7, dt / EACH):
			_e.say("Still too long.", 2.2)
		if n == CUTS - 1 and _passes(u, 0.7, dt / EACH):
			_e.say("Let me see. Yes. That fits.", 2.5)
	_pain(0.0, dt)
	if _t < TAKES.clippers:
		return false
	_e.taken["cut"] = want
	s.put_away()
	s.lamp.visible = true
	_no_pinch()
	_drop_bits()
	return true


## Longer, and thinner, and then there is nothing in there to say thank you with.
func _tongue(dt: float) -> bool:
	const GRIPS := 6.0
	const GIVES := 14.0
	_lies(dt)
	var s := _e.s
	var mouth := _e._mouth() + Vector3(0, 0.02, 0)
	var up := (s.global_basis.z * 0.8 + Vector3(0.85, 0.75, 0)).normalized()
	var pull := 0.05 + 0.62 * pow(clampf((_t - GRIPS) / (GIVES - GRIPS), 0.0, 1.0), 1.4)
	var tip := mouth + up * lerpf(1.3, 0.0, smoothstep(1.0, 4.2, _t))
	if _t > GRIPS:
		tip = mouth + up * pull
	if _t > GIVES:
		tip += up * 0.9 * smoothstep(0.0, 1.6, _t - GIVES)
	s.squeeze(lerpf(0.09, 0.022, smoothstep(4.6, 5.4, _t)))
	_e.hold_tool(s.tweezers, tip, up, 3.4)
	if _at(1.2, dt):
		_e.play("thanks_wet", -2.0)
	if _at(4.3, dt):
		_e.play("tooth_scrape", -4.0)
		_e.cry("gag")
	if _at(5.2, dt):
		_e.play("squelch", 0.0)
		_hurt("hurt")
	if _t > 5.2:
		if _strip == null:
			_strip = Toon.ball(1.0, Toon.mat(Color("d4566a"), 0.0))
			_strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_game.add_child(_strip)
		# As thick as it gets to be, for how long it is.
		var from := mouth - up * 0.04 if _t < GIVES else tip - up * 0.2
		var long := maxf(0.05, from.distance_to(tip))
		var wide := clampf(0.0052 / long, 0.007, 0.03)
		var x := up.cross(Vector3.UP).normalized()
		_strip.global_transform = Transform3D(Basis(x * wide * 2.3, up * long * 0.52, up.cross(x) * wide * 0.3), from.lerp(tip, 0.5))
	if _at(GIVES - 2.75, dt):
		_e.play("tongue_stretch", 2.0, 0.99, 1.01)
		_e.cry("broken")
	if _t > GRIPS and _t < GIVES:
		_p.fx.set_layer("pain", 0.5 * (pull - 0.05) / 0.62, Color(0.45, 0.0, 0.03))
		if int(_t / 0.5) != int((_t - dt) / 0.5):
			_e.buzz(0.3 + 0.7 * pull, 0.4)
	else:
		_pain(0.0, dt)
	if _at(GIVES, dt):
		_e.buzz(1.0, 0.9)
		_e.taken["tongue"] = true
		_p.voice.mute = true
	if _at(GIVES + 0.8, dt):
		_e.play("gargle", -1.0)
		_p.health.stained[BodyHealth.Part.HEAD] = 1.0
	if _at(GIVES + 2.2, dt):
		_e.say("Much better. Listen to that.", 3.0)
	if _t < TAKES.tongue:
		return false
	s.put_away()
	s.lamp.visible = true
	_f.body.grasp = null
	_strip.queue_free()
	_strip = null
	return true


## She feels for it with the tweezers. It isn't the only one.
func _ribs(dt: float) -> bool:
	const CUT := 3.6
	const FOUND := 9.0
	_lies(dt)
	var s := _e.s
	var at := _e.on_body(BodyHealth.Part.THORAX, 0.75, 0.1) + Vector3(0, 0.07, 0.05)
	var up := Vector3(-0.35, 1.0, 0.75).normalized()
	if _t < CUT:
		_cut(at, _e.on_body(BodyHealth.Part.STOMACH, 0.4, 0.11) + Vector3(0, 0.07, 0.05), up, CUT, dt)
		return false
	var in_ := smoothstep(CUT + 0.3, CUT + 1.3, _t)
	var searching := in_ * (1.0 - smoothstep(FOUND - 1.0, FOUND - 0.5, _t))
	var tip := at + Vector3(0, -0.04, 0.05) + up * lerpf(1.0, -0.05, in_)
	tip += Vector3(0.03 * sin(_t * 3.7), 0, 0.05 * sin(_t * 2.3)) * searching
	var out := smoothstep(FOUND, FOUND + 0.25, _t)
	tip += up * 0.1 * out + (head_up() - at) * smoothstep(FOUND + 0.6, FOUND + 2.2, _t)
	s.squeeze(0.03 + 0.03 * searching * (0.5 + 0.5 * sin(_t * 6.0)))
	_e.hold_tool(s.tweezers, tip, up, 3.4, 0.25 * sin(_t * 1.9) * searching)
	if searching > 0.5 and int(_t / 0.9) != int((_t - dt) / 0.9):
		_e.play(["tooth_rock", "squelch", "bone_grate"][int(_t / 0.9) % 3], -2.0)
		_e.buzz(0.6, 0.4)
		_pain(0.34, dt)
		if int(_t / 0.9) % 2 == 0:
			_hurt("groan", 0.6)
	if _at(FOUND, dt):
		_e.play("rib_out", 2.0)
		_pain(0.6, dt)
		_hurt("broken")
		var r := s.rib()
		_game.add_child(r)
		_bits.append(r)
		_e.taken["ribs"] = int(_e.taken.get("ribs", 0)) + 1
	if not _bits.is_empty():
		_bits[0].global_transform = Transform3D(Basis(Vector3.BACK, 0.6), tip - Vector3(0.1, 0.02, 0))
	_pain(0.0, dt)
	if _at(FOUND + 2.4, dt):
		_e.say("This little thing?" if _e.taken["ribs"] % 2 == 1 else "And you. Is that all of you now?", 3.0)
	if _t < TAKES.ribs:
		return false
	s.put_away()
	s.lamp.visible = true
	_f.body.grasp = null
	_drop_bits()
	return true


func head_up() -> Vector3:
	return _e.beside(0.18, 0.6, 0.5)


# --- The wash -----------------------------------------------------------------

## In the dark with two boots as big as houses, boiling water and washing powder.
func _wash(dt: float) -> bool:
	const FILLS := 7.0
	const SPINS := 27.0
	const STOPS := 38.0
	if _drum == null:
		if _t - dt <= 0.0:
			_say("wash")
		if not _dipped(dt):
			return false
		_t = 0.0
		_build_drum()
		_e._sound_around("drum", -40.0)
	_p.fx.blackout = 1.0 - clampf(_t / DIP, 0.0, 1.0)
	var fast := smoothstep(2.0, FILLS, _t) * 2.2 + smoothstep(SPINS, SPINS + 5.0, _t) * 9.0
	fast *= 1.0 - smoothstep(STOPS, STOPS + 3.0, _t)
	_n = 0
	var turned: float = _drum.get_meta("turned") + fast * dt
	_drum.set_meta("turned", turned)
	(_drum.get_node("Wall") as Node3D).rotation.z = turned
	_e.ride()
	_e.arms(dt)
	_p.skin_near(0.05)
	var r: float = _drum.get_meta("r")
	var spin := smoothstep(SPINS, SPINS + 5.0, _t)
	for k in 2:
		# Carried up on one side, and down again on the other, past your face and never into it.
		var was: float = _shoes[k].get_meta("a")
		var a := was + fast * 0.55 * dt
		_shoes[k].set_meta("a", a)
		var round_ := a + PI * k
		var falls := sin(round_)
		var far := 2.55 + 0.35 * sin(a * 0.37 + k) - 0.9 * maxf(0.0, falls) * (1.0 - spin)
		_shoes[k].position = Vector3(cos(round_) * 0.5 * r, sin(round_) * 0.42 * r + 0.1 * r, (far * (1.0 if k == 0 else 0.92) * 1.9 - 2.6) * 1.0)
		_shoes[k].rotation = Vector3(a * 0.9 + k, a * 0.6, round_)
		if int(round_ / PI) != int((was + PI * k) / PI):
			_e.play("thud", -1.0 - 4.0 * spin, 0.6, 0.75, _shoes[k].global_position)
			_e.buzz(0.7, 0.3)
			if k == 0 and spin < 0.5:
				_e.play("crush" if randf() < 0.3 else "bone", -4.0, 0.8, 0.95)
				_pain(0.4, dt)
				_hurt("hurt", 1.0)
	_pain(0.0, dt)
	var wet := smoothstep(1.0, FILLS, _t) * (1.0 - smoothstep(SPINS, SPINS + 3.0, _t))
	_p.fx.set_layer("suds", 0.34 * wet * (0.8 + 0.2 * sin(_t * 2.1)), SUDS)
	_p.fx.set_layer("burns", 0.22 * smoothstep(6.0, 10.0, _t) * (1.0 - smoothstep(STOPS, STOPS + 3.0, _t)), FIRE)
	_game.sfx.muffle(0.55 * wet)
	if _e._loop != null:
		_e._loop.volume_db = lerpf(-30.0, -9.0, clampf(fast / 2.2, 0.0, 1.0))
		_e._loop.pitch_scale = 0.8 + 0.12 * fast
	if _at(0.9, dt):
		_e.play("splash", -2.0)
	if _at(3.0, dt):
		_e.play("splash", 0.0, 0.7, 0.8)
		_e.think("It is so hot. She wants you clean. She thought of you.")
	if int(_t / 5.3) != int((_t - dt) / 5.3) and _t < SPINS:
		_e.cry("gag")
		_e.play("gargle", -2.0)
	if _at(SPINS + 1.0, dt):
		_e.think("It gets faster.")
	if _at(SPINS + 4.5, dt):
		_e.play("strain", 2.0, 0.7, 0.8)
		_hurt("broken")
	if _t > TAKES.wash - DIP:
		_p.fx.blackout = clampf((_t - TAKES.wash + DIP) / DIP, 0.0, 1.0)
	if _t < TAKES.wash:
		return false
	_drum.queue_free()
	_drum = null
	_shoes.clear()
	_e._sound_around("")
	_p.fx.set_layer("suds", 0.0)
	_p.fx.set_layer("burns", 0.0)
	_game.sfx.muffle(0.0)
	_p.marks.smear("saliva", 0.0)
	_to_table()
	_e.say("Mmm. Fresh.", 2.5)
	return true


## Around you, far away from the house: a steel drum, lit through its door.
func _build_drum() -> void:
	const AWAY := Vector3(0, -60, 0)
	var r := 3.4 * Kitchen.K
	_drum = Node3D.new()
	_drum.position = Captivity.EXIT * Kitchen.K + AWAY
	_drum.set_meta("turned", 0.0)
	_drum.set_meta("r", r)
	_game.add_child(_drum)
	var wall := Node3D.new()
	wall.name = "Wall"
	_drum.add_child(wall)
	var steel := Toon.mat(Color("59616e"), 0.0)
	var dark := Toon.mat(Color("23272f"), 0.0)
	var inner := Insole._shine(Color("2c323c"))
	inner.cull_mode = BaseMaterial3D.CULL_FRONT
	var tube := Toon.cylinder(r, 6.0 * Kitchen.K, inner)
	tube.rotation.x = PI / 2.0
	tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wall.add_child(tube)
	for n in 3:
		var fin := Toon.bevel(Vector3(0.5, 0.9, 5.6) * Kitchen.K, steel, 0.2)
		fin.position = Vector3(0, r - 0.4 * Kitchen.K, 0).rotated(Vector3.BACK, n * TAU / 3.0)
		fin.rotation.z = n * TAU / 3.0
		wall.add_child(fin)
	for n in 36:
		var hole := Toon.ball(0.16, dark)
		hole.position = Vector3(0, r - 0.05, (n % 6 - 2.5) * 0.85 * Kitchen.K).rotated(Vector3.BACK, (n / 6 + 0.5 * (n % 2)) * TAU / 6.0)
		wall.add_child(hole)
	var door := Toon.cylinder(r * 0.62, 0.1, Insole._shine(Color("8fa9b8")))
	door.rotation.x = PI / 2.0
	door.position.z = 2.95 * Kitchen.K
	_drum.add_child(door)
	for k in 2:
		var b := Toon.thing("boot")
		b.scale *= Kitchen.K * 0.62
		b.set_meta("a", 0.6)
		_drum.add_child(b)
		_shoes.append(b)
	_e.s.put_away()
	_e.s.visible = false
	_e._lift = Vector3.ZERO
	_f.visible = false
	_e.s.global_transform = Transform3D(Basis.IDENTITY, _drum.position - Vector3(_e._eyes.x, 1.2, _e._eyes.z + 2.6 * Kitchen.K))
	_e.ride()
