class_name Executions
extends Finish
## The hard ways. They come after a good day, when your mind gave out, and when a visit was
## the last one. She takes her time for every one of them, and none of them ends with a cut:
## what you see last is what kills you.
##
## Her table, her mouth and her foot are borrowed from Enthralled, see `Enthralled.kit`.

const HARD := ["grinder", "wrung", "bites", "toes", "heel", "throat", "tongue", "spat", "bucket"]
const DIP := 0.7
const P := BodyHealth.Part
const RIM := 1.15  # metres from the bottom of the funnel to its edge
const FUNNEL := 2.3  # and from the counter to its bottom
const SAYS := {
	"grinder": ["I found this at the back of the cupboard. It's for mince.", "Feet first. Then you can watch."],
	"wrung": ["You're all wet. Let me get that out of you.", "I do this with every cloth."],
	"bites": ["I'm not going to swallow you. Not at once.", "One bite today. And then one more. And then one more."],
	"toes": ["I could step on you. But that's over so quickly.", "Do you know how many toes I have? You will."],
	"heel": ["I'll only use my heel. Just the heel.", "All of my weight goes through here. Did you know that?"],
	"throat": ["I won't chew. I promise.", "I want to feel you all the way down."],
	"tongue": ["I only want to play with you a little.", "Keep still. My tongue wants to get to know you."],
	"spat": ["I had a caramel like you once.", "Let's see if you get soft."],
	"bucket": ["I don't feel so well. I think I ate something bad.", "Oh, my stomach. Stay there. Stay right there."],
}

var kit: Enthralled
var _maw: Maw
var _things: Array[Node3D] = []
var _limbs: Array = []
var _from_kit := Vector3.ZERO
var _sink := 0.0
var _turned := 0.0
var _n := 0
var _down := 0.0


func begin(end: String, held := false) -> void:
	how = end
	_quieten()
	steps.assign(["look", "beside", "reach", "close", "lift"])
	match how:
		"throat": steps.append_array(["taste", "gullet"])
		"bites", "tongue": steps.append_array(["dip", how, "taste"])
		"spat": steps.append_array(["dip", "spat", "spit", "foot"])
		_: steps.append_array(["dip", how])
	if held:
		steps = steps.slice(steps.find("lift") + 1)
		if _c.visit != null:
			_c.visit.let_go()
		seize(_f.body.ground, _f.body.yaw)
	_next()


func clear() -> void:
	_put_away()
	for t in _things:
		if is_instance_valid(t):
			t.queue_free()
	_things.clear()
	for layer: String in ["pain", "asleep"]:
		_p.fx.set_layer(layer, 0.0)
	_p.fx.blackout = 0.0
	_game.kitchen.push_aside(false)
	_game.kitchen.spare_jar.away(false)
	_f.visible = true
	super()


func _put_away() -> void:
	if kit == null:
		return
	kit.stop()
	kit = null
	_maw = null


func _next() -> void:
	super()
	_n = 0
	match steps[0]:
		"beside": say(SAYS[how])
		"dip": say(SAYS[how])
		"taste":
			if how == "throat":
				say(SAYS[how])
		"foot":
			say(["Ugh. You've gone all stringy.", "No. I don't like the taste any more."])


func _do(step: String, dt: float) -> bool:
	if kit != null:
		kit.tick(dt)
	if step not in ["dip", "look", "taste", "foot"]:
		_p.fx.blackout = maxf(0.0, 1.0 - time / DIP) if step in HARD or step == "spit" else 0.0
	match step:
		"dip":
			hold(dt)
			_f.body.look_at_point = _p.head()
			_p.fx.set_layer("carried", 0.3)
			_p.fx.blackout = smoothstep(2.6, 2.6 + DIP, time)
			if time < 2.6 + DIP:
				return false
			_p.fx.set_layer("carried", 0.0)
			_set_the_table()
			return true
		"grinder": return _grinder(dt)
		"wrung": return _wrung(dt)
		"bites", "tongue": return _bite_off(dt)
		"toes": return _toes(dt)
		"heel": return _heel(dt)
		"spat": return _chewed(dt)
		"spit": return _spit(dt)
		"bucket": return _bucket(dt)
		"gullet": return _gullet(dt)
		"taste":
			if how in ["bites", "tongue"] and time - dt <= 0.0:
				# Only the end is left, with what is left of you.
				_c.tasting.go_on("swallowed")
				_c.tasting.maw.threads = false
			if how == "throat":
				super(step, dt)
				var t := _c.time - Tasting.IN - Tasting.BITES * Tasting.BITE
				return _c.tasting.maw != null and _c.tasting.maw.swallow >= 1.0 and _p.fx.narrow_of("mouth") > 0.9 or t > 60.0
	return super(step, dt)


## Once it is dark: wherever this one happens.
func _set_the_table() -> void:
	match how:
		"wrung":
			seize(_game.window_pose().at, 0.0)
			_game.kitchen.push_aside(true)
		"grinder", "bucket":
			seize(_game.window_pose().at, 0.0)
			_game.kitchen.push_aside(true)
			_game.kitchen.spare_jar.away(true)
			if how == "grinder":
				_build_grinder()
			else:
				_build_bucket()
		"bites", "tongue", "spat":
			let_go()
			kit = Enthralled.kit(_game)
			kit.take_you(_game.window_pose().at - Vector3(0, 0, -2.0 * Kitchen.K))
			_maw = kit._maw
			_limbs = [P.R_LEG, P.L_LEG, P.L_ARM, P.R_ARM].filter(func(i: int) -> bool: return not _p.health.gone[i])
		"toes", "heel":
			let_go()
			kit = Enthralled.kit(_game)
			kit.on_floor()
			if how == "heel":
				# She stands at your head, and looks down your body.
				var at := _p.middle() * Vector3(1, 0, 1)
				_f.stage(at - Vector3(-1.9, 0, 0) * Kitchen.K, at + Vector3(0, 20, 30) * Kitchen.K, 0.0)
				_f.body.feet[0] = _f.body.ground + Vector3(2.4, 0, 0) * Kitchen.K
				_f.body.settle()


func _pain(much: float, dt: float) -> void:
	_p.fx.set_layer("pain", maxf(much, _p.fx.narrow_of("pain") - dt * 0.3), Color(0.45, 0.0, 0.03))


func _at(t: float, dt: float) -> bool:
	return time >= t and time - dt < t


func _every(seconds: float, dt: float) -> bool:
	return int(time / seconds) != int((time - dt) / seconds)


func _sound(what: String, loud := 0.0, low := 0.92, high := 1.08, at := Vector3.INF) -> void:
	_game.sfx.play(what, _p.head() if at == Vector3.INF else at, loud, Sfx.vary(low, high))


func _kill(source: String) -> void:
	_p.health.endless = false
	super(source)


## A limb less, and she doesn't let you bleed out over it.
func _take(part: int, source: String) -> void:
	_p.health.lose(part, source)
	_p.health.bandage(part)
	_p.mind.hurt(10.0)
	_p.voice.cry("broken")
	buzz(1.0, 0.8)


func _lathe(points: Array, mat: Material, at: Vector3) -> MeshInstance3D:
	var m := Toon.lathe(PackedVector2Array(points), mat, 32)
	_game.add_child(m)
	m.global_position = at
	_things.append(m)
	return m


# --- Feet first ------------------------------------------------------------------

func _build_grinder() -> void:
	var iron := Toon.room(Toon.Kind.METAL, Color("aab2c4"))
	var at := Kitchen.DOLLHOUSE
	# The funnel, and below it the barrel.
	_lathe([Vector2(0.27, FUNNEL - 0.05), Vector2(0.85, FUNNEL + RIM - 0.05), Vector2(0.92, FUNNEL + RIM), Vector2(0.87, FUNNEL + RIM + 0.02), Vector2(0.24, FUNNEL)], iron, at)
	_lathe([Vector2(0.9, 0.0), Vector2(0.85, 0.12), Vector2(0.35, 0.3), Vector2(0.3, 1.2), Vector2(0.55, 1.45), Vector2(0.55, 2.0), Vector2(0.28, FUNNEL)], iron, at)
	var barrel := Toon.cylinder(0.5, 1.5, iron)
	barrel.rotation.x = PI / 2.0
	_game.add_child(barrel)
	barrel.global_position = at + Vector3(0, 1.75, 0.55)
	_things.append(barrel)
	# The screw that you can see down there, turning.
	var screw := Node3D.new()
	_game.add_child(screw)
	screw.global_position = at + Vector3(0, FUNNEL - 0.08, 0)
	for i in 3:
		var blade := Toon.box(Vector3(0.44, 0.03, 0.09), iron)
		blade.rotation = Vector3(0.5, i * TAU / 3.0, 0)
		screw.add_child(blade)
	_things.append(screw)
	var crank := Node3D.new()
	_game.add_child(crank)
	crank.global_position = at + Vector3(0.95, 1.75, 0)
	var rod := Toon.box(Vector3(0.1, 1.4, 0.14), iron)
	rod.position.y = 0.7
	crank.add_child(rod)
	var axle := Toon.cylinder(0.09, 0.6, iron)
	axle.rotation.z = PI / 2.0
	axle.position.x = -0.25
	crank.add_child(axle)
	var grip := Toon.cylinder(0.16, 0.9, Toon.mat(Color("7a4a30"), 0.002))
	grip.rotation.z = PI / 2.0
	grip.position = Vector3(0.45, 1.4, 0)
	crank.add_child(grip)
	_things.append(crank)


func _grinder(dt: float) -> bool:
	const LOWERED := 8.0
	const TURNS := 11.0
	const ALL := 34.0
	if time < LOWERED:
		over_the_top(dt, true, 4.0, LOWERED - 4.0, FUNNEL - 0.02, Vector3.ZERO)
		if _at(5.0, dt):
			_f.say("In you go.", 2.5)
		if _at(LOWERED - 0.6, dt):
			_sound("tooth_click", 0.0, 0.6, 0.7)
		return false
	if _at(LOWERED, dt):
		let_go()
		_p.is_pinned = true
		_p.active = false
		_from_kit = _p.global_position
		_f.body.look_at_point = _p.head()
	var crank := _things[4]
	var screw := _things[3]
	var going := smoothstep(TURNS, TURNS + 1.5, time)
	_turned += dt * 2.3 * going
	crank.rotation.x = _turned
	screw.rotation.y = -_turned
	_f.body.look_at_point = _p.head()
	_f.body.smug = 1.0
	_f.body.grasp = _hand.lerp(crank.to_global(Vector3(0.45, 1.4, 0)), smoothstep(LOWERED, TURNS - 0.4, time))
	_f.body.grasp_above = true
	_f.body.grasp_close = lerpf(0.0, 1.0, smoothstep(TURNS - 0.8, TURNS - 0.3, time))
	var t := clampf((time - TURNS) / (ALL - TURNS), 0.0, 1.0)
	# It takes you in by jerks, whenever the blade comes round.
	_sink = move_toward(_sink, 1.02 * t, dt * (0.16 if sin(_turned * 2.0) > 0.0 else 0.02))
	_p.global_position = _from_kit - Vector3(0, _sink, 0) + Vector3(0.012 * sin(_turned * 3.0), 0, 0) * going
	if going > 0.5 and _every(0.55, dt):
		_count += 1
		_sound(["grind", "bone_grate", "squelch", "bone"][_count % 4], lerpf(-4.0, 3.0, t), 0.75, 0.95, screw.global_position)
		buzz(0.5 + 0.5 * t, 0.4)
		_pain(0.25 + 0.3 * t, dt)
		if _count % 3 == 0:
			_p.voice.cry("hurt" if t < 0.3 else "broken")
		for leg: int in [P.L_LEG, P.R_LEG]:
			if not _p.health.gone[leg]:
				_hurt(leg, 7.0, "her meat grinder")
				_p.health.stained[leg] = 1.0
		_mince(t)
	_pain(0.0, dt)
	for l: Array in [[TURNS + 1.0, "It always sticks at the knees."], [TURNS + 8.0, "You're doing so well. Almost half."], [TURNS + 15.0, "Look at me. No, not down. At me."]]:
		if _at(l[0], dt):
			_f.say(l[1], 3.5)
	for l: Array in [[0.3, P.L_LEG], [0.42, P.R_LEG]]:
		if t >= l[0] and not _p.health.gone[l[1]]:
			_take(l[1], "her meat grinder")
	if t > 0.75:
		_p.fx.set_layer("grip", 0.5 * smoothstep(0.75, 1.0, t), Color(0.3, 0.0, 0.03))
	if t >= 1.0:
		_kill("turned through her meat grinder")
	return false


## What comes out in front.
func _mince(t: float) -> void:
	if _things.size() > 46:
		return
	var m := Toon.ball(0.05, Toon.mat(Insole.MEAT.lerp(Color("e79a90"), randf() * 0.5), 0.0))
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_game.add_child(m)
	var spread := Vector2(randf_range(-0.34, 0.34), randf_range(-0.34, 0.34))
	m.scale = Vector3(1, 1, 3.5)
	m.global_position = Kitchen.DOLLHOUSE + Vector3(spread.x, 1.75 + spread.y, 1.38)
	var drop := m.create_tween()
	drop.tween_property(m, "global_position", m.global_position + Vector3(0, 0, 0.25), 0.9)
	drop.tween_property(m, "global_position", Kitchen.DOLLHOUSE + Vector3(spread.x, 0.06 + 0.35 * t, 1.75 + spread.y), 0.45).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_things.append(m)


# --- Wrung out ----------------------------------------------------------------------

func _wrung(dt: float) -> bool:
	const STARTS := 4.0
	const EACH := 6.5
	const TIMES := 4
	_f._walk(dt, 0.0)
	_f.body.look_at_point = _p.head()
	put_head(head_now().lerp(_carried() + Vector3(0, 0.05 * sin(time), 0), minf(1.0, dt * 2.0)))
	var n := clampi(int((time - STARTS) / EACH), 0, TIMES)
	var u := clampf((time - STARTS - n * EACH) / EACH, 0.0, 1.0) if time > STARTS else 0.0
	var hard := minf(1.0, (n + 1.0) / TIMES)
	var twist := smoothstep(0.1, 0.6, u) * (1.0 - smoothstep(0.78, 1.0, u)) if n < TIMES else 1.0
	hold(dt, 1.0 + 0.16 * hard * twist)
	# Her fingers turn one way, and what has you by the legs the other.
	_f.body.grasp_yaw = 0.75 * twist * hard * (1.0 if n % 2 == 0 else -1.0)
	_p.fx.set_layer("grip", 0.5 * hard * twist, Color(0.32, 0.01, 0.04))
	_pain(0.0, dt)
	if n < TIMES and u > 0.15 and u < 0.75 and _every(0.5, dt):
		_count += 1
		_sound("strain" if _count % 2 == 0 else "fist", lerpf(-5.0, 2.0, hard), 0.75, 0.95)
		_sound("drip", -4.0)
		_f.bloody(1, _f.body.feet[1], 0.05)
		for part in [P.STOMACH, P.L_ARM + _count % 4]:
			_hurt(part, 5.0 * hard, "wrung out like a cloth")
			_p.health.stained[part] = 1.0
		buzz(0.5 + 0.5 * hard, 0.4)
	if n < TIMES and u >= 0.6 and u - dt / EACH < 0.6 and time > STARTS:
		_sound("bone", 4.0, 0.7, 0.9)
		_sound("squelch", 2.0, 0.7, 0.9)
		_pain(0.35 + 0.25 * hard, dt)
		_p.voice.cry("broken")
		buzz(1.0, 0.8)
		_p.mind.hurt(10.0)
		for part: int in [[P.L_LEG], [P.R_LEG], [P.L_ARM, P.R_ARM], [P.STOMACH]][n]:
			if part == P.STOMACH:
				_hurt(part, 30.0, "wrung out like a cloth")
			else:
				_p.health.ruin(part, "wrung out like a cloth")
		_drops()
		_f.say(["Look how much was in there.", "And the other way round.", "Still dripping. One more.", "Now everything you have."][n], 3.0)
	if n < TIMES:
		return false
	var end := time - STARTS - TIMES * EACH
	_p.fx.set_layer("grip", 0.5 + 0.4 * smoothstep(0.0, 2.0, end), Color(0.32, 0.01, 0.04))
	if _every(0.3, dt):
		_sound("bone" if _every(0.6, dt) else "crush", 2.0, 0.7, 0.9)
		buzz(1.0, 0.3)
	if end > 2.2:
		_kill("wrung out like a cloth")
	return false


func _drops() -> void:
	for i in 7:
		var m := Toon.ball(0.035, Toon.mat(Color("8c1420"), 0.0))
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_game.add_child(m)
		var from := _p.middle() + Vector3(randf_range(-0.12, 0.12), -0.45, randf_range(-0.12, 0.12))
		m.global_position = from
		m.scale = Vector3(0.8, 1.6, 0.8)
		var fall := m.create_tween()
		fall.tween_interval(i * 0.09)
		fall.tween_property(m, "global_position", from + Vector3(0, -6, 0), 1.1).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		fall.tween_callback(m.queue_free)


# --- Bite by bite ------------------------------------------------------------------------

## Leg, leg, arm, arm. Her tongue plays with what comes next before her teeth get to it.
func _bite_off(dt: float) -> bool:
	var plays := 7.0 if how == "tongue" else 1.5
	var each := plays + 11.0
	var n := int(time / each)
	if n >= _limbs.size():
		_game.sfx.muffle(0.0)
		_p.fx.set_layer("grip", 0.0)
		_f.body.chewing = false
		var eyes := _p.head()
		_put_away()
		_game.captivity.finish = self
		_eyes = _f.body.eye().y
		take_hold()
		put_head(eyes)
		_off = 0.0
		_off_all = 0.0
		return true
	var t := fmod(time, each)
	var u := t - plays
	var part: int = _limbs[n]
	var arm := part < P.L_LEG
	var k := (part - P.L_ARM) % 2
	var side := 1.0 if k == 1 else -1.0
	var hand := kit.hand
	hand.hold(dt)
	_maw.tick(dt)
	_f.body.smug = 1.0
	var in_ := smoothstep(0.0, 2.2, u) * (1.0 - smoothstep(6.0, 7.2, u))
	var gone: bool = _p.health.gone[part]
	_p.one_leg = -1 if arm or gone and in_ < 0.1 else k
	_p.legs_up = 0.0 if arm else (1.0 if not gone else 0.0)
	var there := Vector3(-side * 0.05, 0.2, 0.22) if arm else Vector3(0, 0.22, 0.3)
	var level: Vector3 = _p.head() + (_f.body.eye() - _maw.global_position).project(Vector3.UP)
	_f.body.look_at_point = level - (_maw.at(Vector3(there.x * in_, 0, 0)) - _maw.at(Vector3.ZERO))
	_f.body.grasp_thumb = 1.0 - in_
	var near := Vector3(0, 0.14, 0.95 if u < 0.0 and how == "tongue" else 1.25)
	hand.bring(_maw.at(near.lerp(there, in_)), dt, 3.0 + 4.0 * in_)
	_p.hands[k].trapped = _maw.at(Vector3(there.x, 0.0, lerpf(0.55, -0.16, in_))) if arm and not gone and u > -1.0 else null
	_pain(0.0, dt)
	if u < 0.0:
		_maw.bite = 0.0
		_maw.gape = move_toward(_maw.gape, 0.45 if how == "tongue" else 0.2, dt)
		if how == "tongue":
			# Round it, along it, and once over your face.
			var a := time * 2.1
			_maw.ripple = 1.0
			if t > plays - 2.2:
				_maw.lick_at(_p.head() + Vector3(0, lerpf(-0.5, 0.16, (t - plays + 2.2) / 2.0), 0) - _maw.global_basis.z.normalized() * 0.2, _maw.global_basis.z, 7.0)
			else:
				_maw.lick(Vector3(0.24 * sin(a), 0.1 + 0.12 * cos(a * 1.7), 0.42 + 0.08 * cos(a)), Vector3(0.7 * cos(a), 0.3, 0.8), 6.0)
			if _every(1.5, dt):
				_sound("lick", -1.0)
				buzz(0.5, 0.5)
				_p.marks.smear("saliva", minf(1.0, _p.marks.saliva + 0.15))
			if t >= plays - 0.6 and t - dt < plays - 0.6:
				_p.goo.splat("saliva", 0.15)
		return false
	_maw.ripple = 1.0
	if u < 2.2:
		_maw.gape = smoothstep(0.0, 1.5, u)
		_maw.lick(Vector3(0.12 * sin(time * 3.0), 0.0, 0.08), Vector3(sin(time * 3.0), 0.4, 0.6), 5.0)
		if u - dt < 0.1 and u >= 0.1:
			_f.voice.utter("breath_out")
		return false
	if u < 6.0:
		var down := 0.55 * smoothstep(2.4, 3.0, u) + 0.45 * smoothstep(4.0, 5.2, u)
		_maw.gape = lerpf(0.6, 0.16, down)
		_maw.bite = 0.85 * down
		_p.fx.set_layer("grip", 0.4 * down, Color(0.3, 0.0, 0.03))
		_game.sfx.muffle(0.25 * down)
		if u >= 2.8 and u - dt < 2.8:
			_sound("squelch", 1.0, 0.8, 0.95)
			_p.voice.cry("hurt")
			buzz(0.8, 0.5)
			_p.health.stained[part] = 1.0
		if u > 3.4 and u < 5.1 and _every(0.4, dt):
			_sound("strain", lerpf(-4.0, 4.0, (u - 3.4) / 1.7), 0.75, 0.95)
			buzz(0.6, 0.3)
			_pain(0.3, dt)
		if u >= 5.2 and u - dt < 5.2:
			_sound("bone", 5.0, 0.72, 0.85)
			_sound("rib_out", 2.0, 0.7, 0.8)
			_pain(0.65, dt)
			_take(part, "her teeth")
		return false
	# Out again, and you can watch her chew it.
	_p.fx.set_layer("grip", 0.0)
	_game.sfx.muffle(0.0)
	_maw.bite = 0.0
	_maw.gape = 0.45 * (1.0 - smoothstep(6.0, 6.8, u))
	_maw.rest(5.0)
	_f.body.chewing = u > 6.9 and u < 9.6
	if u > 6.9 and u < 9.6 and _every(0.65, dt):
		_sound("munch" if _every(1.3, dt) else "bone_grate", 0.0, 0.85, 1.0, _f.body.eye())
	if u >= 9.8 and u - dt < 9.8:
		_sound("gulp", 2.0, 0.85, 0.95, _f.body.eye())
		_f.say(["One.", "Two. Don't cry, you have more.", "Three. That one was stringy.", "And four. There isn't much left of you, is there?"][n], 2.6)
	return false


# --- One toe at a time --------------------------------------------------------------------

func _toes(dt: float) -> bool:
	const COMES := 3.0
	const EACH := 7.0
	var aims := [[P.L_LEG, 0.75], [P.R_LEG, 0.75], [P.R_ARM, 0.6], [P.L_ARM, 0.6], [P.STOMACH, 0.5]]
	kit.ride()
	kit.arms(dt)
	_p.skin_near(0.02)
	var n := clampi(int((time - COMES) / EACH), 0, aims.size())
	var u := clampf((time - COMES - n * EACH) / EACH, 0.0, 1.0) if time > COMES else 0.0
	if n < aims.size() and (time < COMES or u < 0.02):
		_from_kit = _toe_to(aims[n]) if time < COMES or n == 0 else _from_kit
	var high := 1.6 * (1.0 - smoothstep(0.22, 0.36, u) + smoothstep(0.86, 1.0, u)) if time > COMES else 1.6 + 6.0 * (1.0 - smoothstep(0.0, COMES, time))
	var goal := Vector3.ZERO
	if n < aims.size():
		goal = _toe_to(aims[n])
	_from_kit = _from_kit.lerp(goal, minf(1.0, dt * 4.0)) if high > 0.8 else _from_kit
	var curl := 0.0
	if n < aims.size():
		curl = float(u > 0.36 and u < 0.84) * (0.5 + 0.5 * sin(time * 3.2))
		kit.foot_at(_from_kit + Vector3(0, high, 0), 0.06 * sin(time * 2.4) * float(u > 0.4 and u < 0.8))
	else:
		# And then all five of them, on your chest and on your face.
		var end := time - COMES - aims.size() * EACH
		curl = smoothstep(2.0, 5.0, end)
		kit.foot_at(_from_kit + Vector3(0, 1.6 * (1.0 - smoothstep(0.8, 2.4, end)) - 0.1 * smoothstep(3.0, 6.0, end), 0))
		_p.fx.set_layer("grip", 0.75 * smoothstep(2.4, 6.0, end), Color(0.3, 0.0, 0.03))
		_game.sfx.muffle(0.7 * smoothstep(1.5, 3.0, end))
		if _at(COMES + aims.size() * EACH + 0.5, dt):
			_f.say("And now all of them together.", 3.5)
		if end > 2.4 and _every(0.5, dt):
			_sound("grind" if _every(1.0, dt) else "bone", lerpf(-2.0, 4.0, (end - 2.4) / 4.0), 0.75, 0.9)
			buzz(1.0, 0.4)
			_hurt(P.THORAX, 8.0, "one of her toes after the other")
			_f.bloody(1, _p.under_middle(), 0.2)
		if end > 6.4:
			_kill("one of her toes after the other")
		_f.body.toe_grip[1] = curl
		return false
	_f.body.toe_grip[1] = curl
	_p.fx.set_layer("shadow", 0.1 * smoothstep(0.1, 0.36, u))
	_pain(0.0, dt)
	if time < COMES:
		return false
	var part: int = aims[n][0]
	var du := dt / EACH
	if u >= 0.06 and u - du < 0.06:
		_f.say(["This one is my little one.", "This one goes here.", "This one never gets to do anything.", "This one is bigger. You'll notice.", "And this is the big one."][n], 3.0)
	if u >= 0.36 and u - du < 0.36:
		_sound("press", 1.0, 0.85, 1.0)
		buzz(0.7, 0.5)
		_p.voice.cry("groan")
	if u > 0.4 and u < 0.64 and _every(0.45, dt):
		_sound("strain", lerpf(-5.0, 3.0, (u - 0.4) * 4.0), 0.75, 0.95)
		buzz(0.6, 0.3)
	if u >= 0.66 and u - du < 0.66:
		_sound("bone", 4.0, 0.75, 0.9)
		_sound("crush", 0.0)
		_pain(0.6, dt)
		_p.voice.cry("broken")
		buzz(1.0, 0.8)
		_f.bloody(1, _p.under_middle(), 0.3)
		if part == P.STOMACH:
			_hurt(part, 60.0, "one of her toes after the other")
		else:
			_p.health.ruin(part, "one of her toes after the other")
	return false


## From where her foot lies with its toes on your face to one toe on that part of you.
func _toe_to(aim: Array) -> Vector3:
	var on := kit.on_body(aim[0], aim[1]) - _p.head()
	return Vector3(on.x, 0, on.z)


# --- Only the heel ----------------------------------------------------------------------------

func _heel(dt: float) -> bool:
	const COMES := 4.5
	const TOUCHES := 8.0
	const ALL := 34.0
	kit.ride()
	kit.arms(dt)
	_p.skin_near(0.02)
	_f.body.look_at_point = _p.head()
	var down := smoothstep(COMES, TOUCHES, time)
	var t := clampf((time - TOUCHES) / (ALL - TOUCHES), 0.0, 1.0)
	# Right, left, right, and every time a little more of her stands on it.
	var wave := sin((time - TOUCHES) * 1.3) if time > TOUCHES else 0.0
	var press := kit.press
	press.fresh()
	var sole: Footprint.Sole = Footprint.soles[1]
	var back := Vector3(0, 0, 1.75)
	if sole != null:
		back = Vector3(0, 0, sole.origin.y + sole.length * Footprint.Sole.CELL - 0.55)
	var lay := Basis(Vector3.UP, PI + 0.28 * wave) * Basis(Vector3.RIGHT, 0.3 * (1.0 - down) + 0.16)
	var chest := _p.head() + Vector3(0, 0, 0.3)
	chest.y = _p.global_position.y
	var at := chest - lay * (back * Kitchen.K)
	at.y = lerpf(3.2 * Kitchen.K, 0.02 - 0.06 * t, down) - (lay * (back * Kitchen.K)).y * down
	press.put(1, Transform3D(lay, at))
	_f.body.foot_yaw[1] = PI
	press.spare_you(Vector3.UP, SolePress.DEEP, SolePress.EYES, [1])
	press.glow = Vector4(_p.head().x, _p.head().y - 0.1, _p.head().z + 0.25, 1.6)
	press.send()
	_p.close_up = 1.5
	_p.fx.set_layer("shadow", 0.1 * down)
	_p.fx.set_layer("grip", 0.3 * t * (0.7 + 0.3 * absf(wave)) + 0.45 * smoothstep(0.85, 1.0, t), Color(0.3, 0.0, 0.03))
	_game.sfx.muffle(0.35 * t)
	_pain(0.0, dt)
	if _at(TOUCHES, dt):
		_sound("press", 2.0, 0.7, 0.8)
		_p.voice.cry("groan")
		buzz(1.0, 0.6)
	for l: Array in [[1.0, "Can you still breathe? Good."], [11.0, "That's only half of me."], [14.0, "That was a rib. I felt it."], [20.0, "Nearly all of it now."], [30.0, "And now I lift the other foot."]]:
		if _at(l[0] if l[0] < 2.0 else l[0], dt):
			_f.say(l[1], 3.5)
	if time > TOUCHES + 1.0 and _every(1.1, dt):
		_count += 1
		_sound("strain" if _count % 3 else "bone", lerpf(-3.0, 4.0, t), 0.7, 0.9)
		_hurt(P.THORAX, 3.0 + 6.0 * t, "her heel, slowly")
		_hurt(P.STOMACH, 4.0, "her heel, slowly")
		buzz(0.5 + 0.5 * t, 0.6)
		_pain(0.2 + 0.4 * t, dt)
		if _count % 3 == 0:
			_p.voice.cry("hurt" if t < 0.5 else "broken")
			_f.bloody(1, _p.under_middle(), 0.15)
	if t >= 1.0:
		_sound("crush", 4.0, 0.7, 0.8)
		_kill("her heel, slowly")
	return false


# --- Chewed, and spat out -----------------------------------------------------------------------

func _chewed(dt: float) -> bool:
	const ALL := 19.0
	var hand := kit.hand
	hand.hold(dt)
	_maw.tick(dt)
	_p.legs_up = 1.0
	var in_ := smoothstep(0.8, 3.2, time)
	var level: Vector3 = _p.head() + (_f.body.eye() - _maw.global_position).project(Vector3.UP)
	_f.body.look_at_point = level
	_f.body.grasp_thumb = 1.0 - in_
	var deep := 0.12 * smoothstep(3.0, ALL, time)
	hand.bring(_maw.at(Vector3(0, 0.14, 1.35).lerp(Vector3(0, 0.22, 0.28 - deep), in_)), dt, 3.0 + 4.0 * in_)
	var chews := 0.5 + 0.5 * sin(time * 4.4)
	if in_ > 0.9:
		_maw.gape = lerpf(0.5, 0.16, chews)
		_maw.bite = 0.85 * chews
		_maw.ripple = 1.0
		_maw.lick(Vector3(0.2 * sin(time * 1.9), 0.06, 0.1), Vector3(0.8 * cos(time * 1.9), 0.6, 0.5), 5.0)
		if int(time * 4.4 / TAU) != int((time - dt) * 4.4 / TAU):
			_n += 1
			_sound("chew", 1.0, 0.85, 1.05)
			if _n % 3 == 0:
				_sound("bone" if _n < 7 else "squelch", 1.0, 0.75, 0.95)
			buzz(0.8, 0.35)
			_pain(0.4, dt)
			_p.voice.cry("hurt" if _n % 2 == 0 else "groan")
			if _n in [3, 6]:
				_p.health.ruin(P.L_LEG + _n / 3 - 1, "her teeth")
			_hurt(P.STOMACH, 5.0, "her teeth")
			_p.marks.smear("saliva", minf(1.0, _p.marks.saliva + 0.1))
	else:
		_maw.gape = 0.62 * smoothstep(0.0, 1.0, time)
		_maw.rest()
	_p.fx.set_layer("grip", 0.24 * in_ * chews, Color(0.3, 0.0, 0.03))
	_pain(0.0, dt)
	if _at(8.0, dt):
		_f.say("Mhm. Chewy.", 2.5)
	if _at(ALL - 2.0, dt):
		_f.say("Bleh. No. All the taste is gone.", 3.0)
	return time > ALL


## Through the air, and then her floor.
func _spit(dt: float) -> bool:
	if time - dt <= 0.0:
		_f.voice.utter("spits")
		_sound("suck_off", 2.0)
		_p.fx.set_layer("grip", 0.0)
		kit._let_go_of_you()
		kit.on_floor()
		_p.fx.blackout = 1.0
		_n = 0
	kit.ride()
	kit.arms(dt)
	# You come down on your back, and she is a long way up.
	var fall := maxf(0.0, 1.0 - time / 0.95)
	_p.global_position.y += 7.0 * (1.0 - (1.0 - fall) * (1.0 - fall))
	_p.fx.blackout = 1.0 - smoothstep(0.0, 0.25, time)
	_f.body.look_at_point = _p.head()
	if _at(0.95, dt):
		_sound("splash", 1.0, 0.7, 0.8)
		_sound("bone", 1.0)
		_game.sfx.tread(_p.middle(), -4.0, 1.4)
		_p.voice.cry("broken")
		buzz(1.0, 0.7)
		_pain(0.6, dt)
		_p.goo.splat("saliva", 0.2)
		_game.hint("You stick to the floor in her spit.\nNothing in your legs answers you.", 5.0)
	_pain(0.0, dt)
	if time < 4.5:
		return false
	var at := _p.global_position
	_put_away()
	_p.held = false
	_p.is_pinned = true
	_p.active = false
	_p.global_position = at
	_f.stage(_in_front(STAND), _p.head(), 0.0)
	return true


# --- The bucket ------------------------------------------------------------------------------------

const BUCKET := 4.2  # metres high
const SICK := Color("a8a05a")

func _build_bucket() -> void:
	var tin := Toon.room(Toon.Kind.METAL, Color("9fb4d8"))
	_lathe([Vector2(0.01, 0.0), Vector2(1.6, 0.0), Vector2(2.2, BUCKET), Vector2(2.32, BUCKET + 0.06), Vector2(2.3, BUCKET - 0.02), Vector2(2.14, BUCKET - 0.08), Vector2(1.55, 0.06), Vector2(0.01, 0.06)], tin, Kitchen.DOLLHOUSE)
	var level := Toon.cylinder(1.0, 0.03, Insole._shine(SICK))
	_game.add_child(level)
	level.visible = false
	_things.append(level)
	for i in 10:
		var lump := Toon.ball(randf_range(0.06, 0.16), Toon.mat([Color("c8a070"), Color("d8c890"), Color("7f8a48"), Color("b4583c")][i % 4], 0.0))
		lump.visible = false
		_game.add_child(lump)
		_things.append(lump)
	for i in 14:
		var gush := Toon.ball(1.0, Insole._shine(SICK.lightened(0.1)))
		gush.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gush.visible = false
		_game.add_child(gush)
		_things.append(gush)


func _bucket(dt: float) -> bool:
	const IN := 8.0
	const TIMES := [12.0, 18.0, 24.0, 30.0]
	const LONG := 3.4
	if time < IN:
		over_the_top(dt, true, 4.0, IN - 4.0, 0.08, Vector3(0, 0, -0.3))
		return false
	if _at(IN, dt):
		let_go()
		_p.is_pinned = true
		_p.active = false
		_from_kit = _p.global_position
		_f.body.look_at_point = _p.head()
		_game.hint("The walls are smooth, and four times as high as you.", 4.0)
	_f.body.look_at_point = _p.head()
	var heaving := 0.0
	var want := 0.0
	for i in TIMES.size():
		var t: float = time - TIMES[i]
		want += smoothstep(0.4, LONG, t) * [0.55, 0.5, 0.45, 0.6][i]
		if t > -2.5 and t < 0.0 and _every(0.8, dt):
			_sound("gag", 1.0, 0.7, 0.8, _f.body.eye())
		if t >= 0.0 and t < LONG:
			heaving = 1.0
			if t - dt < 0.0 or _every(0.9, dt):
				_sound("gargle", 3.0, 0.6, 0.75, _p.head() + Vector3(0, 2, 0))
				_sound("splash", 1.0, 0.7, 0.9)
				buzz(0.8, 0.5)
	for l: Array in [[IN + 1.0, "I'm so sorry. It has to go somewhere."], [22.0, "There's more. Don't look up."], [28.5, "Close your mouth~"]]:
		if _at(l[0], dt):
			_f.say(l[1], 3.0)
	_f.body.gape = move_toward(_f.body.gape, 0.8 * heaving, dt * 3.0)
	_down = want
	var bottom := Kitchen.DOLLHOUSE + Vector3(0, 0.06, 0)
	var top := bottom.y + want + 0.02 * sin(time * 3.0)
	var level := _things[1]
	var eyes := _p.head()
	var over := top - eyes.y
	level.visible = want > 0.02 and absf(over) > 0.05
	level.global_position = Vector3(bottom.x, top, bottom.z)
	level.scale = Vector3.ONE * lerpf(1.56, 2.1, want / BUCKET)
	level.scale.y = 1.0
	for i in 10:
		var lump := _things[2 + i]
		var a := i * 2.4 + 0.15 * time
		var far := 0.55 + 0.09 * i
		lump.visible = want > 0.1 and absf(over) > 0.2
		lump.global_position = Vector3(bottom.x + far * sin(a), top + 0.02, bottom.z + far * cos(a))
	# It comes down in front of you, never through you.
	var mouth := _f.body.mouth()
	var to := Vector3(eyes.x, top, eyes.z) + ((mouth.origin - eyes) * Vector3(1, 0, 1)).normalized() * 0.62
	for i in 14:
		var gush := _things[12 + i]
		var q := fmod(i / 14.0 + time * 1.5, 1.0)
		gush.visible = heaving > 0.0
		var spot := mouth.origin.lerp(to, q)
		spot.y = lerpf(mouth.origin.y, top, q * q)
		gush.global_position = spot
		gush.scale = Vector3(0.22, 0.5 + 0.5 * q, 0.22) * (1.0 + 0.2 * sin(i * 2.0 + time * 9.0))
	_p.health.stained[P.L_LEG] = maxf(_p.health.stained[P.L_LEG], 0.0)
	_p.marks.smear("saliva", clampf(want, 0.0, 1.0))
	if heaving > 0.0 and _at(TIMES[0] + 0.5, dt):
		_p.goo.splat("saliva", 0.25)
		_p.voice.cry("gag")
	# Once it is up to your chin you swim, and there is nothing to hold on to.
	var floats := clampf(top - (_from_kit.y + 1.25), 0.0, 0.5)
	if time < TIMES[3] + 1.0:
		_p.global_position = _from_kit + Vector3(0.05 * sin(time * 0.9), maxf(0.0, floats), 0.04 * sin(time * 0.7)) * smoothstep(TIMES[1], TIMES[2], time)
		return false
	var end := time - TIMES[3] - 1.0
	_p.global_position.y = maxf(_from_kit.y, _p.global_position.y - dt * 0.09)
	_p.in_water = over > 0.0
	var under := smoothstep(-0.06, 0.06, over)
	_p.fx.set_layer("water", under * lerpf(0.5, 0.95, smoothstep(2.0, 8.0, end)), Color(0.3, 0.27, 0.1).lerp(Color.BLACK, smoothstep(4.0, 9.0, end)))
	_game.sfx.muffle(0.8 * under)
	if _every(1.4, dt) and under > 0.5:
		_sound("gargle", 0.0, 0.9, 1.1)
		buzz(0.6, 0.6)
		_hurt(P.STOMACH, 10.0, "drowned in her sick bucket")
	if end > 9.5:
		_kill("drowned in her sick bucket")
	return false


# --- All the way down ------------------------------------------------------------------------------

func _gullet(dt: float) -> bool:
	const ALL := 30.0
	if time - dt <= 0.0:
		_c.tasting.clear()
		let_go()
		_p.is_pinned = true
		_p.active = false
		_f.visible = false
		_from_kit = _p.global_position
		var tube := CylinderMesh.new()
		tube.cap_top = false
		tube.cap_bottom = false
		tube.top_radius = 0.34
		tube.bottom_radius = 0.34
		tube.height = 6.0
		tube.rings = 110
		tube.radial_segments = 24
		var look := ShaderMaterial.new()
		look.shader = preload("res://shaders/gullet.gdshader")
		var m := MeshInstance3D.new()
		m.mesh = tube
		m.material_override = look
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_game.add_child(m)
		_things.append(m)
	var t := clampf(time / ALL, 0.0, 1.0)
	_p.fx.set_layer("mouth", 1.0 - smoothstep(0.0, 1.6, time) if t < 0.5 else 0.0, Color(0.2, 0.02, 0.04))
	var push := pow(maxf(0.0, sin(time * 1.5)), 2.0)
	_down += dt * (0.05 + 0.4 * push)
	_things[0].global_position = _p.head()
	var look: ShaderMaterial = _things[0].material_override
	look.set_shader_parameter("gone", _down)
	look.set_shader_parameter("squeeze", push * (0.4 + 0.6 * t))
	look.set_shader_parameter("dark", 0.55 * smoothstep(0.2, 1.0, t))
	_game.sfx.muffle(0.55)
	_p.in_water = true
	_p.fx.set_layer("grip", 0.3 * push * (0.5 + t), Color(0.3, 0.0, 0.03))
	_p.marks.smear("saliva", 1.0)
	if sin(time * 1.5) > 0.0 and sin((time - dt) * 1.5) <= 0.0:
		_count += 1
		_sound("squelch" if _count % 2 else "gulp", 0.0, 0.6, 0.75)
		buzz(0.9, 0.7)
		_hurt(P.STOMACH if _count % 2 else P.L_ARM + _count % 4, 4.0, "swallowed slowly")
		if _count in [5, 9]:
			_sound("bone", 1.0)
			_p.health.ruin(P.L_ARM if _count == 5 else P.R_ARM, "swallowed slowly")
			_pain(0.5, dt)
			_p.voice.cry("broken")
		elif _count % 2 == 0:
			_p.voice.cry("groan")
	_pain(0.0, dt)
	for l: Array in [[3.0, "Mmh. I can feel you."], [11.0, "You're stuck. Shall I drink something?"], [20.0, "There. Just behind my ribs now."]]:
		if _at(l[0], dt):
			_f.say(l[1], 3.5)
	if _at(6.0, dt):
		_game.hint("It pushes you down a little with every swallow.\nHer heart beats right next to your ear.", 5.0)
	if _at(23.0, dt):
		_game.hint("It gets warm around your feet, and then it burns.", 4.0)
		_p.voice.cry("hurt")
	_p.fx.set_layer("water", smoothstep(23.0, ALL, time), Color(0.25, 0.16, 0.02).lerp(Color.BLACK, smoothstep(26.0, ALL, time)))
	if time > 23.0 and _every(0.8, dt):
		_sound("foam", 0.0)
		for leg: int in [P.L_LEG, P.R_LEG]:
			_hurt(leg, 12.0, "swallowed slowly")
	if t >= 1.0:
		_kill("swallowed slowly, all the way down")
	return false
