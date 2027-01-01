class_name Heavy
extends Owning
## The scenes that go too far, and that is why they are rare: one of them in a whole run at
## most, and none in your first days. Your body is asleep and you aren't, your blood glues you
## to her sole, she sews you back together, she cooks for you, or she is nice for a whole day.
## That last one always ends with one of the Executions.
##
## They borrow her table and her tools from Enthralled.

const LIST := ["awake", "dried on", "sewn back", "dinner", "good day"]
const FIRST_DAY := 5
const DUE := 0.12  # how likely one is at a visit, from that day on
const DIP := 0.7
const LAST := "good day"
const START := {
	"awake": ["You look tired. Drink this. All of it.", "Sleep well~"],
	"dried on": ["You're dripping on my foot. Look at this mess.", "You're bleeding on me. Then you can stay there until it's dry."],
	"sewn back": ["You're no fun in pieces.", "I've kept something of yours. Hold still."],
	"dinner": ["You must be hungry, after all that. I've cooked for you.", "You've lost so much. Eat something."],
	"last visit": ["I'm tired of you.", "This is the last time I come for you."],
	"good day": ["No games today. I promise.", "You know what? Today is going to be a good day."],
}
const AWAKE := {
	"scissors": ["Shh. You're asleep. You won't feel a thing.", "I've always wondered what's in there.", "So neat. So quiet. I should do this more often."],
	"fingers": ["How do these come off? Ah. Like that.", "Oops. Well. You have more of them.", "You sleep so deeply. It's sweet."],
	"feet": ["You're lying in my way. Sleepyhead.", "Still asleep? Let me see.", "Nothing wakes you up, does it?"],
}
const MISS := "Now you have something to miss."

var kit: Enthralled
var _t := 0.0  # since you got there
var _n := 0
var _way := ""
var _limbs: Array = []
var _bits: Array[Node3D] = []
var _mark: Node3D
var _from := Vector3.ZERO
var _light := 0.0


func acts() -> Array:
	return LIST + ["last visit"]


func lines(what: String) -> Array:
	return START[what]


func mock(_dt: float) -> void:
	pass


## Whether it is time for one of them at all.
func due() -> bool:
	return _game.day >= FIRST_DAY and _f.past.times("heavy") == 0 and randf() < DUE


func possible(what: String) -> bool:
	var h := _p.health
	match what:
		"dinner": return h.gone.slice(BodyHealth.Part.L_LEG).has(true)
		"sewn back": return h.gone.has(true) or h.ruined.has(true)
		"awake", "good day": return _f.body.rig != null and h.limbs() > 1
	return _f.body.rig != null


func pick() -> String:
	var left := LIST.filter(func(a: String) -> bool: return possible(a))
	return left.pick_random() if not left.is_empty() else ""


func prepare(what: String) -> void:
	if what in ["dinner", "sewn back"] and not possible(what):
		_p.health.lose(BodyHealth.Part.L_LEG, "her teeth")
		_p.health.bandage(BodyHealth.Part.L_LEG)
	if what == "good day":
		_p.health.damage(BodyHealth.Part.R_LEG, 30.0, "a long story")
		_p.marks.smear("dirt", 0.7)


func start(what: String) -> void:
	if what != "last visit":
		_f.past.note("heavy")
	_way = _c.asked_for()
	if what == "awake" and _way == "":
		_way = AWAKE.keys().pick_random()
	_t = 0.0
	_n = 0
	_from = Vector3.ZERO
	_mark = null


func clear() -> void:
	if kit != null:
		kit.stop()
		kit = null
	for b in _bits + [_mark]:
		if is_instance_valid(b):
			b.queue_free()
	_bits.clear()
	_mark = null
	for layer: String in ["asleep", "pain", "polish", "evening", "water"]:
		_p.fx.set_layer(layer, 0.0)
	_p.in_water = false
	_game.sfx.muffle(0.0)


func run(what: String, dt: float) -> void:
	if what == "dried on":
		_t += dt
		_run_dried(dt)
		return
	if what == "last visit":
		if _c.time > 3.5:
			_c.finish_off(Executions.HARD.pick_random(), true)
		return
	if kit == null:
		# Out of her hand, and onto her table.
		_p.fx.blackout = clampf(_c.time / DIP, 0.0, 1.0)
		if _c.time < DIP + (2.2 if what == "awake" else 0.0):
			return
		if _c.fingers() != null:
			_c.fingers().let_go()
		kit = Enthralled.kit(_game)
		if what == "awake" and _way == "feet":
			kit.on_floor()
		else:
			kit._on_table(false)
		_p.fx.blackout = 1.0
	_t += dt
	kit.tick(dt)
	_p.fx.blackout = 1.0 - clampf(_t / (DIP if what != "awake" else 2.5), 0.0, 1.0)
	match what:
		"awake": _run_awake(dt)
		"sewn back": _run_sewn(dt)
		"dinner": _run_dinner(dt)
		"good day": _run_good_day(dt)


func _at(t: float, dt: float) -> bool:
	return _t >= t and _t - dt < t


func _pain(much: float, dt: float) -> void:
	_p.fx.set_layer("pain", maxf(much, _p.fx.narrow_of("pain") - dt * 0.3), Color(0.45, 0.0, 0.03))


## Back into her hand. True once it is over.
func _over(ends: float, bored: float, angry: float) -> bool:
	if _t > ends:
		_p.fx.blackout = clampf((_t - ends) / DIP, 0.0, 1.0)
	if _t < ends + DIP:
		return false
	kit.stop()
	kit = null
	if _c.visit != null:
		_c.visit.seize(_game.window_pose().at, 0.0)
	_p.fx.blackout = 0.0
	_p._blink = maxf(_p._blink, 1.0)
	_c._finish(bored, angry)
	return true


# --- Awake ------------------------------------------------------------------

## The controllers do nothing. You can look, and that is all.
func _run_awake(dt: float) -> void:
	kit.asleep = true
	_p.fx.set_layer("asleep", 0.16 + 0.03 * sin(_t * 0.8), Color(0.05, 0.03, 0.1))
	if _at(1.2, dt):
		_game.hint("You are awake. Your body isn't.\nYou can only turn your head.", 6.0)
		_p.fx.set_layer("pain", 0.0)
	for n in 3:
		if _at([3.5, 17.0, 31.0][n], dt):
			_f.say(AWAKE[_way][n], 3.5)
	match _way:
		"scissors": _scissors(dt)
		"fingers": _pull_apart(dt)
		_: _tread(dt)
	_pain(0.0, dt)
	_over(46.0, -0.4, -0.2)


func _lies(dt: float) -> void:
	kit.ride()
	kit.arms(dt)
	_p.skin_near(0.04)
	if _way != "feet":
		kit.look_on()


func _scissors(dt: float) -> void:
	const EACH := 8.0
	const P := BodyHealth.Part
	_lies(dt)
	var n := int((_t - 5.0) / EACH)
	if _t < 5.0 or n > 4:
		kit.s.scissors.visible = false
		return
	var u := _t - 5.0 - n * EACH
	var where: Array = [[P.R_ARM, 0.3, 0.75], [P.L_LEG, 0.15, 0.5], [P.STOMACH, 0.0, 1.0], [P.R_LEG, 0.2, 0.55], [P.L_ARM, 0.25, 0.7]][n]
	if _p.health.gone[where[0]]:
		return
	var tools := kit._rip
	if u - dt <= 0.0 and tools._blot != null:
		tools._bits.append(tools._blot)
		tools._blot = null
	tools._t = u
	var lift := Vector3(0, 0.085, 0.06) if n == 2 else Vector3(0, 0.05, 0)
	tools._cut(kit.on_body(where[0], where[1]) + lift, kit.on_body(where[0], where[2]) + lift, Vector3(0.3, 1.0, 0.75).normalized(), EACH - 0.6, dt)
	if u >= 3.0 and u - dt < 3.0:
		_p.health.damage(where[0], 16.0, "her scissors")
		_p.health.wounded[where[0]] = true
		_p.mind.hurt(8.0)


## One of them, and then another one. She is curious how they come off.
func _pull_apart(dt: float) -> void:
	const EACH := 17.0
	const GIVES := 10.0
	_lies(dt)
	if _limbs.is_empty():
		_limbs = range(BodyHealth.Part.L_ARM, BodyHealth.Part.R_LEG + 1).filter(func(i: int) -> bool: return not _p.health.gone[i])
		_limbs.shuffle()
		_limbs = _limbs.slice(0, clampi(_limbs.size() - 1, 1, 2))
	var n := int((_t - 5.0) / EACH)
	if _t < 5.0 or n >= _limbs.size():
		_f.body.grasp = null
		return
	var u := _t - 5.0 - n * EACH
	var part: int = _limbs[n]
	var on := kit.on_body(part, 0.75) if not _p.health.gone[part] else _from
	if not _p.health.gone[part]:
		_from = on
	var pull := smoothstep(4.0, GIVES, u)
	var away := Vector3(0, 1.0, 0.5).normalized()
	var at := on + away * (1.5 * (1.0 - smoothstep(0.0, 2.6, u)) + 0.05 * pull * (1.0 + 0.3 * sin(u * 9.0)) + 2.2 * smoothstep(GIVES + 0.2, GIVES + 3.0, u))
	kit._rip._pinch(at, smoothstep(2.4, 3.2, u) if u < EACH - 2.0 else 1.0 - smoothstep(EACH - 2.0, EACH - 1.0, u))
	if u >= 3.0 and u - dt < 3.0:
		kit.sound("squelch", -2.0)
		kit.cry("groan")
	if u > 4.0 and u < GIVES and int(u / 0.8) != int((u - dt) / 0.8):
		kit.sound("strain" if int(u / 0.8) % 2 == 0 else "stitch_tear", lerpf(-6.0, 1.0, pull), 0.8, 1.0, on)
		_pain(0.2 + 0.3 * pull, dt)
	if u >= GIVES and u - dt < GIVES:
		kit.sound("rib_out", 3.0, 0.8, 0.9, on)
		kit.sound("skin_off", -2.0, 1.2, 1.3, on)
		_p.health.lose(part, "her fingers")
		_p.health.bandage(part)
		_pain(0.65, dt)
		kit.cry("broken")
		_p.mind.hurt(25.0)
		_bits.append(_piece(part))
	if u >= GIVES and not _bits.is_empty():
		_bits[-1].global_position = at - Vector3(0, 0.1, 0)
		_bits[-1].visible = u < EACH - 1.5


## An arm or a leg without anyone on it.
func _piece(part: int) -> Node3D:
	var out := Node3D.new()
	var arm := part < BodyHealth.Part.L_LEG
	var skin := Toon.mat(Color("f0cdbd"), 0.002)
	var long := 0.55 if arm else 0.75
	var wide := 0.035 if arm else 0.055
	var points := PackedVector3Array()
	for n in 7:
		var t := n / 6.0
		points.append(Vector3(0.05 * sin(t * PI), -long * t, 0.06 * sin(t * PI)))
	out.add_child(Toon.cord(points, wide, skin, 8))
	var end := Toon.ball(wide * 1.5, skin)
	end.position = points[6]
	end.scale = Vector3(0.8, 1.0, 1.6)
	out.add_child(end)
	var raw := Toon.ball(wide * 1.25, Toon.mat(Insole.MEAT, 0.0))
	out.add_child(raw)
	var bone := Toon.cylinder(wide * 0.3, 0.1, Toon.mat(Color("efe2cb"), 0.001))
	bone.position.y = 0.05
	out.add_child(bone)
	out.rotation.z = 0.5
	_game.add_child(out)
	return out


## To and fro over you, because you lie there.
func _tread(dt: float) -> void:
	const EACH := 5.2
	_lies(dt)
	var since := _t - 5.0
	if since < 0.0:
		kit.foot_at(Vector3(0, 3.6 * Kitchen.K, 1.0 * Kitchen.K))
		return
	var n := int(since / EACH)
	var u := fmod(since, EACH) / EACH
	var aims := [Vector3(0, 0, 1.0), Vector3(0.7, 0, 0.4), Vector3(-0.6, 0, 0.5), Vector3(0, 0, 0.1), Vector3(0.3, 0, 0.8), Vector3(0, 0, 0.0), Vector3(0, 0, 0.2), Vector3(0, 0, 0.0)]
	var to: Vector3 = aims[mini(n, 7)]
	var last: Vector3 = aims[mini(maxi(0, n - 1), 7)]
	var high := 3.0 * Kitchen.K * (1.0 - smoothstep(0.24, 0.4, u) + smoothstep(0.78, 1.0, u))
	if n > 7:
		high = 3.0 * Kitchen.K
	var at := last.lerp(to, smoothstep(0.0, 0.22, u)) if n > 0 else to
	kit.foot_at(Vector3(at.x, high, at.z), 0.05 * sin(since * 2.0) * float(u > 0.4 and u < 0.78))
	_f.body.toe_grip[1] = (0.5 + 0.5 * sin(since * 4.0)) * float(u > 0.42 and u < 0.76)
	_p.fx.set_layer("shadow", 0.1 * smoothstep(0.2, 0.4, u))
	_game.sfx.muffle(0.5 * float(u > 0.4 and u < 0.78))
	if u >= 0.4 and u - dt / EACH < 0.4:
		_game.sfx.tread(kit.head(), 2.0, 0.7)
		kit.sound("crush" if n % 2 == 1 else "press", 0.0, 0.85, 1.0)
		kit.buzz(1.0, 0.5)
		_pain(0.5, dt)
		kit.cry("hurt" if n % 2 == 0 else "broken")
		for part: int in [BodyHealth.Part.STOMACH, BodyHealth.Part.L_ARM + randi() % 4]:
			_p.health.damage(part, 11.0, "her bare foot, in your sleep")
		_p.mind.hurt(8.0)
		_f.bloody(1, _p.under_middle(), 0.2)
	if u > 0.45 and u < 0.75 and int(since / 0.5) != int((since - dt) / 0.5):
		kit.sound("grind", -6.0)


# --- Dried on -----------------------------------------------------------------

## She has that foot in her lap with the sole up, and you lie on it, on your back.
func _run_dried(dt: float) -> void:
	const LIES := 4.0
	const PRESSED := 9.5
	const DRY := 17.0
	const OFF := 37.0
	const ENDS := 41.0
	var hand := _c.visit
	if hand == null:
		if _t > 1.0:
			_c._finish(-0.3, -0.2)
		return
	_c.teasing.rag = 1
	_c.teasing._sit_over(dt, true, smoothstep(0.0, LIES, _t))
	var lay: Basis = _f.body.foot_lay[1]
	var sole: Footprint.Sole = Footprint.soles[1]
	var mid := Vector3(0.1, 0, -0.2)
	mid.y = sole.under(mid.x, mid.z) if sole != null else 0.0
	if mid.y == INF:
		mid.y = 0.0
	var on := _f.body.feet[1] + lay * mid * Kitchen.K
	var feet := -_f._forward().rotated(Vector3.UP, 0.0) * -1.0
	feet = (_f.body.ground - on) * Vector3(1, 0, 1)
	feet = feet.normalized()
	var head := on - feet * 0.35 + Vector3(0, 0.42, 0)
	if _t - dt <= 0.0:
		_from = hand.head_now()
	if _t < LIES:
		hand.put_head(_from.lerp(head + Vector3(0, 0.25, 0), smoothstep(0.0, 1.0, _t / LIES)))
		_f.body.grasp_thumb = 1.0 - smoothstep(0.55, 0.95, _t / LIES)
		if _t > 1.0:
			_p.health.bleed[BodyHealth.Part.THORAX] = maxi(_p.health.bleed[BodyHealth.Part.THORAX], BodyHealth.Bleed.LIGHT)
		return
	if _at(LIES, dt):
		hand.let_go()
		_p.is_pinned = true
		_p.lie_back(feet)
		_p._turning = false
		_p._blink = 0.0
		_p.fx.blackout = 0.0
		_f.bloody(1, on, 0.6)
		_game.sfx.play("squelch", on, 1.0, 0.8)
		kit_buzz(0.7, 0.4)
	# Your eyes stay over the same spot of her sole, whatever your real head does.
	var up := 0.0
	var pulls := smoothstep(DRY, OFF, _t)
	up = 0.16 * pulls + 0.05 * sin(_t * 2.2) * float(_t > DRY and _t < OFF) * (1.0 - pulls) * smoothstep(DRY, DRY + 1.0, _t)
	up += 1.1 * smoothstep(OFF, ENDS, _t)
	_p.global_position += head + Vector3(0, up, 0) - _lain_head()
	_p.is_pinned = true
	_f.body.look_at_point = _p.head()
	if _t < PRESSED:
		# Her thumb, so that you stick properly.
		_f.body.probe_one = true
		_f.body.probe_pads = true
		_f.body.probe_way = (-feet * -0.3 + Vector3.DOWN).normalized()
		_f.body.probe_palm = feet
		_f.body.probe = _p.middle() + Vector3(0, 0.16 + 1.2 * (1.0 - smoothstep(LIES + 0.3, LIES + 1.6, _t)) + 1.4 * smoothstep(PRESSED - 1.2, PRESSED, _t), 0) + feet * 0.12
		if _at(LIES + 1.7, dt):
			_game.sfx.play("press", on, 0.0)
			kit_buzz(0.9, 1.0)
			_p.health.damage(BodyHealth.Part.STOMACH, 6.0, "her thumb")
			_p.voice.cry("groan")
		return
	_f.body.probe = null
	_f.body.probe_one = false
	_f.body.probe_pads = false
	if _t < DRY:
		_p.fx.set_layer("asleep", 0.3 * sin(PI * (_t - PRESSED) / (DRY - PRESSED)), Color(0.1, 0.02, 0.03))
		if _at(PRESSED + 0.5, dt):
			_game.hint("Your blood gets sticky, and then it gets hard.\nAn hour goes by.", 5.0)
		if _at(DRY - 1.0, dt):
			_f.say("Dry? Let's see.", 3.0)
		return
	_f.body.grasp = _p.middle() + Vector3(0, 0.12 + 0.9 * (1.0 - smoothstep(DRY, DRY + 1.2, _t)), 0) + feet * 0.1
	_f.body.grasp_above = true
	_f.body.grasp_thumb = 1.0
	_f.body.grasp_close = smoothstep(DRY + 0.8, DRY + 1.4, _t)
	if _t < OFF and int(_t / 1.3) != int((_t - dt) / 1.3) and _t > DRY + 1.4:
		_n += 1
		_game.sfx.play("stitch_tear", on, 0.0, Sfx.vary(0.75, 1.0))
		if _n % 4 == 1:
			_game.sfx.play("skin_off", on, 0.0, Sfx.vary(0.9, 1.0))
		_pain(0.34, dt)
		kit_buzz(0.8, 0.3)
		_p.voice.cry("hurt" if _n % 3 == 0 else "groan")
		_p.health.damage(BodyHealth.Part.L_ARM + _n % 4, 2.5, "her sole, where you were dried on")
		_f.bloody(1, on, 0.12)
	_pain(0.0, dt)
	if _at(DRY + 8.0, dt):
		_f.say("Slowly. Like a plaster.", 3.0)
	if _at(OFF, dt):
		_game.sfx.play("suck_off", on, 2.0)
		_p.voice.cry("broken")
		_pain(0.6, dt)
		_p.health.damage(BodyHealth.Part.THORAX, minf(20.0, _p.health.hp[BodyHealth.Part.THORAX] - 8.0), "her sole, where you were dried on")
		_p.health.wounded[BodyHealth.Part.THORAX] = true
		_mark = _skin_left(on, feet, lay)
		_f.say("Hm. Not all of you came along.", 3.5)
	if _t < ENDS:
		return
	_f.body.grasp_above = false
	var eyes := _p.head()
	_p._set_prone(false, _p.prone_dir)
	_p.trampled = false
	hand._eyes = _f.body.eye().y
	hand.take_hold()
	hand.put_head(eyes)
	hand._off = 0.0
	hand._off_all = 0.0
	_c._finish(-0.3, -0.3)


func kit_buzz(hard: float, seconds: float) -> void:
	for h in _p.hands:
		h.buzz(hard, seconds)


## Where your eyes would be without what your real head does.
func _lain_head() -> Vector3:
	return _p.head()


## What stays behind, in your own shape.
func _skin_left(on: Vector3, feet: Vector3, lay: Basis) -> Node3D:
	var out := Node3D.new()
	var up := (lay * Vector3.DOWN).normalized()
	_game.add_child(out)
	var z := (feet - up * feet.dot(up)).normalized()
	out.global_transform = Transform3D(Basis(up.cross(z), up, z), on + up * 0.01)
	var raw := Toon.mat(Color("d98f7d"), 0.0)
	for s: Array in [[Vector2(0, -0.1), Vector2(0.17, 0.22)], [Vector2(0.2, -0.02), Vector2(0.05, 0.2)], [Vector2(-0.2, 0.0), Vector2(0.05, 0.22)], [Vector2(0.09, 0.4), Vector2(0.06, 0.27)], [Vector2(-0.1, 0.35), Vector2(0.06, 0.2)]]:
		var m := Toon.ball(1.0, raw)
		m.scale = Vector3(s[1].x, 0.012, s[1].y)
		m.position = Vector3(s[0].x, 0, s[0].y)
		out.add_child(m)
	return out


# --- Sewn back together ---------------------------------------------------------

## She has kept it. It goes on again, only not quite the way it was.
func _run_sewn(dt: float) -> void:
	const HOLDS := 5.0
	var h := _p.health
	if _limbs.is_empty():
		var lost := range(BodyHealth.Part.L_ARM, BodyHealth.Part.R_LEG + 1).filter(func(i: int) -> bool: return h.gone[i] or h.ruined[i])
		lost.reverse()  # legs first
		_limbs = [lost[0] if not lost.is_empty() else BodyHealth.Part.L_LEG]
		_bits.append(_piece(_limbs[0]))
	var part: int = _limbs[0]
	kit.look_on()
	if _t < HOLDS:
		_lies(dt)
		var t := smoothstep(0.4, HOLDS - 1.0, _t)
		var hip := kit.beside(-0.1 if part % 2 == 1 else 0.1, 0.16, 0.3)
		_bits[0].global_position = hip + Vector3(0.1, 1.3, 0.4) * (1.0 - t)
		_bits[0].rotation = Vector3(-PI / 2.0 * t, 0, 0.5 * (1.0 - t))
		kit._rip._pinch(_bits[0].global_position + Vector3(0, 0.05, 0.25))
		if _at(1.0, dt):
			_f.say("Here. I think it goes like this.", 3.5)
		if _at(HOLDS - 0.9, dt):
			kit.sound("squelch", 1.0)
			_pain(0.4, dt)
			kit.cry("hurt")
		return
	if _at(HOLDS, dt):
		_bits[0].visible = false
		kit._rip._no_pinch()
		h.gone[part] = false
		h.ruined[part] = false
		h.fractured[part] = false
		h.hp[part] = BodyHealth.MAX_HP[part] * 0.35
		h.stained[part] = 1.0
		h.wounded[part] = true
		if part >= BodyHealth.Part.L_LEG:
			h.crooked[part] = true
		kit._holes = []
		for n in 7:
			kit._holes.append([part, 0.08 + 0.035 * n, 0.03 * (-1.0) ** n, 0.07])
		kit._t = 0.0
		kit._n = -1
	if _mark == null:
		var done: bool = kit._sew(dt, true)
		_pain(0.0, dt)
		if not done:
			return
		_mark = Node3D.new()
		_game.add_child(_mark)
		kit.sewn = false
		_t = 100.0
		_f.say("Hm. That one points the other way. You'll manage.", 4.0)
		_game.hint("You have it back. It isn't how it was before." if part >= BodyHealth.Part.L_LEG else "You have it back.", 6.0)
		return
	_lies(dt)
	_over(104.0, -0.3, -0.3)


# --- Dinner -------------------------------------------------------------------------

func _run_dinner(dt: float) -> void:
	const EACH := 6.0
	const BITES := 5
	const FIRST := 4.0
	_lies(dt)
	kit.look_on()
	var n := int((_t - FIRST) / EACH)
	var s := kit.s
	if _bits.is_empty():
		for i in BITES:
			var b := Toon.ball(0.035, Toon.mat(Color("8a4a34"), 0.0015, Color("c98a6a"), 0.02))
			b.scale = Vector3(1.3, 0.8, 1.0)
			_game.add_child(b)
			b.global_position = kit.beside(0.5 + 0.09 * (i % 3), 0.04, 0.2 + 0.1 * (i / 3))
			_bits.append(b)
		var plate := Toon.cylinder(0.3, 0.03, Toon.mat(Color("f4f0ff"), 0.003))
		_game.add_child(plate)
		plate.global_position = kit.beside(0.58, 0.0, 0.25)
		_bits.append(plate)
	if _t > FIRST and n < BITES:
		var u := fmod(_t - FIRST, EACH) / EACH
		var mouth := kit._mouth()
		var piece := _bits[n]
		var lies := kit.beside(0.5 + 0.09 * (n % 3), 0.05, 0.2 + 0.1 * (n / 3))
		var go := smoothstep(0.22, 0.5, u)
		var tip := lies.lerp(mouth + Vector3(0, 0.0, 0.03), go) + Vector3(0, 0.18 * sin(PI * go) + 0.9 * (1.0 - smoothstep(0.0, 0.18, u)) + 1.0 * smoothstep(0.58, 0.75, u), 0)
		s.squeeze(0.06 if u > 0.18 and u < 0.56 else 0.1)
		kit.hold_tool(s.tweezers, tip, Vector3(0.8, 0.85, 0.7), 3.4)
		if u > 0.2:
			piece.global_position = tip
		piece.visible = u < 0.54
		if u >= 0.54 and u - dt / EACH < 0.54:
			_p.needs.level.food = minf(100.0, _p.needs.level.food + 14.0)
			kit.sound("munch", 1.0, 0.95, 1.05)
		if u >= 0.72 and u - dt / EACH < 0.72:
			kit.sound("munch", 0.0, 0.9, 1.0)
			if n == BITES - 1:
				kit.sound("tooth_click", 2.0)
				kit.sound("tooth_scrape", 0.0)
		if n in [0, 2] and u >= 0.8 and u - dt / EACH < 0.8:
			_f.say(["Good, isn't it? So tender.", "You eat so nicely. One more."][n / 2], 3.0)
		if n == 1 and u >= 0.85 and u - dt / EACH < 0.85:
			_game.hint("It is warm, and it is tender.\nYou can't remember when you last ate like this.", 4.0)
		return
	if _t < FIRST:
		return
	s.put_away()
	s.lamp.visible = true
	_f.body.grasp = null
	var found := FIRST + BITES * EACH
	if _mark == null:
		_mark = _buckle()
	var t := _t - found
	_mark.global_position = kit._mouth() + Vector3(0, 0, 0.05).lerp(Vector3(0, 0.15, 0.24), smoothstep(0.6, 2.2, t))
	_mark.rotation = Vector3(0.3 + 0.5 * sin(t * 0.7), t * 0.4, 0.2)
	if _at(found + 1.0, dt):
		_game.hint("There is something hard between your teeth.", 3.0)
	if _at(found + 4.0, dt):
		_game.hint("A buckle. From a very small shoe.", 4.0)
		kit.sound("gag", 0.0)
		kit.cry("gag")
		_p.mind.hurt(60.0)
		kit.buzz(1.0, 0.6)
	if _at(found + 7.0, dt):
		_f.say("You looked hungry.", 4.0)
	if _at(found + 9.0, dt):
		kit.cry("cry")
	_over(found + 12.0, -0.4, -0.3)


func _buckle() -> Node3D:
	var out := Node3D.new()
	var gold := Toon.room(Toon.Kind.METAL, Color("e6bd62"))
	var ring := PackedVector3Array([Vector3(-0.02, -0.015, 0), Vector3(0.02, -0.015, 0), Vector3(0.02, 0.015, 0), Vector3(-0.02, 0.015, 0), Vector3(-0.02, -0.016, 0)])
	out.add_child(Toon.cord(ring, 0.0035, gold))
	out.add_child(Toon.cord(PackedVector3Array([Vector3(-0.02, 0, 0), Vector3(0, 0.002, 0.004), Vector3(0.021, 0, 0.002)]), 0.0025, gold))
	var strap := Toon.box(Vector3(0.03, 0.018, 0.004), Toon.mat(Color("2a2740"), 0.0))
	strap.position = Vector3(-0.034, 0, 0)
	out.add_child(strap)
	out.scale = Vector3.ONE * 1.7
	_game.add_child(out)
	return out


# --- The good day --------------------------------------------------------------------

const MEAL_ENDS := 24.0
const BATH_ENDS := 52.0
const HEALS_TILL := 76.0
const EVENING_TILL := 96.0

func _run_good_day(dt: float) -> void:
	_lies(dt)
	kit.look_on()
	_f.body.sullen = false
	var h := _p.health
	if _t < MEAL_ENDS:
		_real_food(dt)
	elif _t < BATH_ENDS:
		_bath(dt)
	elif _t < HEALS_TILL:
		var t := _t - BATH_ENDS
		if t - dt <= 0.0:
			_drop_bits()
			kit._rip._no_finger()
			kit._lift = Vector3.ZERO
			_p.in_water = false
			_f.say("And now let me see where it hurts.", 3.5)
		# The soft part of one finger, and something cool on it, wherever there was pain.
		var n := mini(int(t / 4.0), 5)
		var u := fmod(t, 4.0) / 4.0
		var part: int = [BodyHealth.Part.R_LEG, BodyHealth.Part.L_LEG, BodyHealth.Part.L_ARM, BodyHealth.Part.R_ARM, BodyHealth.Part.STOMACH, BodyHealth.Part.THORAX][n]
		if _bits.is_empty():
			var swab := Toon.ball(0.05, Toon.mat(Color("fbf6ee"), 0.002))
			_game.add_child(swab)
			_bits.append(swab)
		var at := kit.on_body(part, 0.3 + 0.4 * u) + Vector3(0, 0.09 + 0.02 * sin(u * 40.0) + 1.0 * (1.0 - smoothstep(0.0, 0.25, u)) + 1.0 * smoothstep(0.8, 1.0, u), 0.04)
		_bits[0].global_position = at
		kit.s.squeeze(0.07)
		kit.hold_tool(kit.s.tweezers, at, Vector3(0.8, 0.85, 0.7), 3.4)
		if u >= 0.3 and u - dt / 4.0 < 0.3:
			kit.sound("wipe", -8.0, 0.8, 0.9)
			if not h.gone[part]:
				h.restore(part)
				h.hp[part] = BodyHealth.MAX_HP[part]
				h.bandage(part)
				h.infection[part] = 0.0
				h.fractured[part] = false
				h.stained[part] = 0.0
		if t >= 12.0 and t - dt < 12.0:
			_f.say("All better. I'm sorry about that. I really am.", 4.0)
	elif _t < EVENING_TILL:
		var t := _t - HEALS_TILL
		if t - dt <= 0.0:
			_drop_bits()
			kit.s.tweezers.visible = false
			_f.body.grasp = null
		_light = smoothstep(0.0, 6.0, t)
		_p.fx.set_layer("evening", 0.22 * _light, Color(0.16, 0.07, 0.12))
		if t - dt <= 0.0:
			_game.hint("It gets dark. Nothing hurts.", 5.0)
		if t >= 4.0 and t - dt < 4.0:
			_f.say("Wasn't this a nice day?", 4.0)
		if t >= 11.0 and t - dt < 11.0:
			_f.say(MISS, 5.0)
			_f.body.smug = 1.0
			_game.sfx.set_loop(_game.sfx.heart, true, -6.0, 1.0)
	else:
		# She has thought of something for the end of it.
		var how: String = _way if _way in Executions.HARD else Executions.HARD.pick_random()
		_p.fx.blackout = clampf((_t - EVENING_TILL) / DIP, 0.0, 1.0)
		if _t < EVENING_TILL + DIP:
			return
		clear()
		_f.stage(_game.window_pose().at, _game.kitchen.dollhouse.position, 0.0)
		_p.fx.blackout = 0.0
		_c.finish_off(how, true)


func _drop_bits() -> void:
	for b in _bits:
		b.queue_free()
	_bits.clear()


func _real_food(dt: float) -> void:
	const EACH := 6.0
	if _bits.is_empty():
		for i in 3:
			var b := Node3D.new()
			_game.add_child(b)
			var red := Toon.ball(0.07, Toon.mat([Color("e2373f"), Color("f6e3b0"), Color("e2373f")][i], 0.002))
			b.add_child(red)
			b.global_position = kit.beside(0.5 + 0.17 * i, 0.07, 0.25)
			_bits.append(b)
	if _at(0.6, dt):
		_f.say("Strawberries. And cake. Real cake. Not from the floor.", 4.0)
	var n := int((_t - 4.0) / EACH)
	if _t < 4.0 or n > 2:
		_f.body.grasp = null
		return
	var u := fmod(_t - 4.0, EACH) / EACH
	var from := kit.beside(0.5 + 0.17 * n, 0.07, 0.25)
	var go := smoothstep(0.25, 0.55, u)
	var at := from.lerp(kit._mouth() + Vector3(0, 0.01, 0.1), go) + Vector3(0, 0.25 * sin(PI * go), 0)
	var b := _bits[n]
	if u > 0.22:
		b.global_position = at
	b.scale = Vector3.ONE * (1.0 - 0.9 * smoothstep(0.6, 0.85, u))
	b.visible = u < 0.86
	kit._rip._pinch(at + Vector3(0, 0.08 + 1.0 * (1.0 - smoothstep(0.0, 0.2, u)) + 1.2 * smoothstep(0.86, 1.0, u), 0.1))
	for p: float in [0.6, 0.72, 0.84]:
		if u >= p and u - dt / EACH < p:
			kit.sound("munch", -3.0, 1.0, 1.1)
			_p.needs.level.food = minf(100.0, _p.needs.level.food + 15.0)
			_p.needs.level.water = minf(100.0, _p.needs.level.water + 15.0)
	if n == 1 and u >= 0.9 and u - dt / EACH < 0.9:
		_game.hint("It is sweet. You had forgotten that.", 4.0)


## A bowl of warm water, and nothing else happens in it.
func _bath(dt: float) -> void:
	var t := _t - MEAL_ENDS
	if t - dt <= 0.0:
		_drop_bits()
		var bowl := Toon.lathe(PackedVector2Array([Vector2(0.02, 0.0), Vector2(1.1, 0.02), Vector2(1.5, 0.3), Vector2(1.62, 0.62), Vector2(1.7, 0.62), Vector2(1.56, 0.25), Vector2(1.1, -0.04)]), Toon.mat(Color("cfe3ff"), 0.0))
		_game.add_child(bowl)
		bowl.global_position = kit.beside(0.0, 0.0, 0.35)
		_bits.append(bowl)
		var water := Toon.cylinder(1.56, 0.01, Insole._shine(Color("a8dcf2")))
		var look := Insole._shine(Color(0.62, 0.86, 0.95, 0.5))
		look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		water.material_override = look
		_game.add_child(water)
		_bits.append(water)
		_f.say("And now a bath. It's warm. I tried it with my finger.", 4.0)
		kit.sound("splash", -4.0, 0.8, 0.9)
		_p.in_water = true
	var fill := smoothstep(0.0, 5.0, t)
	_bits[1].global_position = kit.beside(0.0, 0.03 + 0.19 * fill + 0.006 * sin(t * 1.9), 0.35)
	_bits[1].scale = Vector3(0.75 + 0.2 * fill, 1, 0.75 + 0.2 * fill)
	_p.marks.rinse(dt * 0.3)
	_p.marks.dirt = maxf(0.0, _p.marks.dirt - dt * 0.1)
	for part in BodyHealth.Part.size():
		_p.health.stained[part] = maxf(0.0, _p.health.stained[part] - dt * 0.1)
	if t > 7.0 and t < 24.0:
		var at := kit.beside(0.12 * sin(t * 1.3), 0.14, 0.85 + 0.12 * cos(t * 1.3))
		kit._rip._finger(at + Vector3(0, 1.4 * (1.0 - smoothstep(7.0, 8.6, t)) + 1.6 * smoothstep(22.5, 24.0, t), 0), Vector3(0, 0.45, 1.0))
		if int(t / 2.4) != int((t - dt) / 2.4):
			kit.sound("drip", -8.0)
			kit.sound("wipe", -12.0, 0.7, 0.8)
	else:
		kit._rip._no_finger()
	if t >= 12.0 and t - dt < 12.0:
		_game.hint("Your shoulders let go. You didn't know you held them up.", 5.0)
	if t >= 19.0 and t - dt < 19.0:
		_f.say("There you are. I can see your face again.", 4.0)
