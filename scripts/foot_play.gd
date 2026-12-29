class_name FootPlay
extends UnderSole
## What she does to you with her feet while she keeps you, and she knows it: a cramp closes
## her toes around your head and she can't open them, you are the mat for her workout, or she
## shows you on a grape and a walnut what her foot can do, and then on you.

const PLAY := ["cramp", "workout", "demo"]
const SAYS := {
	"cramp": ["My toes are bored. Go and entertain them.", "I want to hold you with my toes for a bit."],
	"workout": ["Time for my workout! You can be the mat.", "Fifty jumping jacks. You count too. Quietly."],
	"demo": ["Science lesson! I need a grape, a walnut, and you.", "I want to show you something. Three things, in fact."],
}

# The cramp.
const CRAMPS_AT := 12.5  # seconds until it comes
const LASTS_FOR := 36.0  # by itself
const RUBBED := 9.0  # and this many seconds of rubbing end it
const SPASM := 2.1
const CRAMPED := "her cramped toes"

# The workout, in layout units.
const MAT := Vector2(5.6, 4.6)  # half as long and as wide as it is
const JUMPS := 50
const GETS_ON := 2.6  # seconds until she is on the mat
const BEAT := Vector2(1.3, 0.74)  # seconds for one jump, at first and at last
const HOP := 1.5
const APART_ := 3.1  # of each foot from the middle
const CLOSE := 1.15
const AFTER_YOU := Vector2(0.9, 1.8)  # as far as she comes your way each time they go together
const ROAMS := Vector2(4.5, 6.0)
const JUMPED := "under both feet, during her jumping jacks"

# The demonstration.
const GRAPE_AT := 5.6  # layout units to your side
const NUT_AT := 2.9
const HOLDS := 1.9  # her sole, over whatever comes next
const ASKS := 14.6
const TELLS := 19.4
const WEAK := 38.0  # with less left in your chest than this it is the end
const DEMO := {"grape": "squashed like the grape", "walnut": "cracked like the walnut"}

var _rub := 0.0
var _relaxed := -1.0
var _mat: Node3D
var _grape: Node3D
var _skin: Node3D  # what is left of it
var _nut: Array[Node3D] = []
var _beat := 0
var _part := 0.0
var _mid := Vector3.ZERO  # between her feet
var _mid_was := Vector3.ZERO
var _land: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _hit := -1
var _hits := 0
var _shove := Vector3.ZERO
var _shoved := false
var _yaw := 0.0
var _heave := 0.0
var _done := false


func acts() -> Array:
	return PLAY


func lines(what: String) -> Array:
	return SAYS[what]


func set_stage(what: String) -> void:
	if what == "workout" and _mat == null:
		_build_mat()
	elif what == "demo" and _grape == null:
		_build_fruit()


func start(what: String) -> void:
	_t = 0.0
	_over = -1.0
	_rub = 0.0
	_relaxed = -1.0
	_heave = 0.0
	_done = false
	_hit = -1
	_hits = 0
	_beat = 0
	_part = 0.0
	_shoved = false
	for i in 2:
		_from[i] = _now(i)
	_ground = _f.body.ground
	_yaw = _f.body.yaw
	set_stage(what)
	if what == "demo":
		way = _c.asked_for()


func clear() -> void:
	super()
	for n: Node3D in [_mat, _grape, _skin] + _nut:
		if n != null:
			n.queue_free()
	_mat = null
	_grape = null
	_skin = null
	_nut.clear()
	_f.body.perch = 0.0
	_f.body.ground.y = 0.0


func run(what: String, dt: float) -> void:
	_t = _c.time
	press.fresh()
	match what:
		"cramp": _run_cramp(dt)
		"workout": _run_workout(dt)
		"demo": _run_demo(dt)
	if _c.act == what:
		press.send()


func _at(when: float, dt: float) -> bool:
	return _t >= when and _t - dt < when


# --- The cramp ------------------------------------------------------------

func _run_cramp(dt: float) -> void:
	var lay := Basis(Vector3.UP, _f.body.yaw)
	if _t - dt <= 0.0:
		_home = _f.body.feet[1]
		_on = gap(1, DEEP)
		_lie(-Footprint.heel_way(_f.body.yaw))
		_middle = _p.head()
		_wide = Vector2(WIDE, WIDE)
	if _relaxed < 0.0:
		_middle = _middle.lerp(_p.head(), minf(1.0, dt * 4.0))
	var there := _middle * Vector3(1, 0, 1) - lay * Vector3(_on.x, 0, _on.y) * Kitchen.K
	var out := _t - _relaxed if _relaxed >= 0.0 else -1.0
	var t := smoothstep(SLIDES.x, SLIDES.y, _t) if out < 0.0 else 1.0 - smoothstep(1.4, 3.4, out)
	var cramp := smoothstep(CRAMPS_AT, CRAMPS_AT + 0.35, _t) * (1.0 if out < 0.0 else 1.0 - smoothstep(0.0, 0.8, out))
	var into := fposmod(_t - CRAMPS_AT, SPASM) / SPASM
	var spasm := cramp * (1.0 - smoothstep(0.0, 0.7, into))
	var at := _home.lerp(there, t)
	at.y = 0.25 * Kitchen.K * sin(PI * t)
	_put_foot(1, Transform3D(lay, at))
	_lean_on(t)
	_f.body.bend = lerpf(0.42, 0.62, cramp) * t
	_f.body.look_at_point = _p.head()
	if cramp > 0.3:
		# She has her foot in her hand and can't do anything about it.
		_f.body.reach_point = at + lay * Vector3(0.6, 2.4, 1.3) * Kitchen.K + Vector3(0.05 * sin(_t * 23.0), 0, 0) * spasm
	elif out > 0.0:
		_f.body.reach_point = null
	# First she only plays with you. Then they close by themselves.
	var play := 0.45 * maxf(0.0, sin((_t - SLIDES.y) * 1.5)) if _t > SLIDES.y and _t < CRAMPS_AT else 0.0
	var bite := maxf(play, cramp * lerpf(0.86, 1.0, spasm))
	var room := lerpf(WIDE, SEES, smoothstep(SLIDES.y - 0.6, SLIDES.y + 0.6, _t))
	if out >= 0.0:
		room = lerpf(SEES, WIDE, smoothstep(0.2, 1.2, out))
	room = lerpf(room, SolePress.EYES + 0.004, bite)
	if t > 0.02:
		_spread_toes(room, dt)
		_p.skin_near(SolePress.EYES)
		_p.close_up = 1.5
		press.spare_hands()
	_p.fx.set_layer("sides", 0.3 * cramp + 0.12 * spasm, DARK)
	_game.sfx.muffle(t * lerpf(0.5, 0.92, bite))
	if out >= 0.0:
		if out > 3.6:
			_put_foot(1, Transform3D(lay, _home))
			_f.body.bend = 0.0
			_c._finish(-0.4, -0.3)
		return
	if _at(SLIDES.y, dt):
		_f.say(Talk.pick("cramp in"), 4.0)
		_game.sfx.play("press", _p.head(), -4.0, 0.8)
		_p.marks.smear("dirt", minf(1.0, _p.marks.dirt + 0.2 * _f.dirt))
	if _at(CRAMPS_AT, dt):
		_f.cut_in(Talk.pick("cramp comes"), 3.5)
		_f.body.jolt(1, 0.6)
		_game.hint("Her foot has a cramp and she can't let go.\nRub her toes with your hands.", 6.0)
	if _t < CRAMPS_AT:
		return
	var rubs := clampf((maxf(_p.hand_speed(), _p.struggle_speed() * 0.6) - 0.5) / 1.3, 0.0, 1.0)
	_rub += dt * (rubs / RUBBED + 1.0 / LASTS_FOR)
	if rubs > 0.3 and int(_t / 0.6) != int((_t - dt) / 0.6):
		_game.sfx.play("soles_rub", _p.head(), -9.0, Sfx.vary(1.1, 1.3))
	if into * SPASM < dt:
		_game.sfx.play("skull_press", _p.head(), 1.0, Sfx.vary(0.85, 1.0))
		_creak(1.0)
		_hurt(BodyHealth.Part.HEAD, 2.4, CRAMPED)
		_p.mind.hurt(2.0)
	if int((_t - CRAMPS_AT) / 7.0) != int((_t - dt - CRAMPS_AT) / 7.0) and _f.quiet(0.5):
		_f.say(Talk.pick("cramp rub" if rubs > 0.3 else "cramp on"), 3.5)
	if _rub >= 1.0:
		_relaxed = _t
		_f.cut_in(Talk.pick("cramp out"), 4.0)


# --- The workout ----------------------------------------------------------

func _build_mat() -> void:
	var k := Kitchen.K
	_mat = Node3D.new()
	_c.add_child(_mat)
	_mat.position = Captivity.LAY * k
	_mat.rotation.y = Visit.FACING
	var foam := Toon.bevel(Vector3(MAT.y * 2.0, 0.018, MAT.x * 2.0) * k, Toon.room(Toon.Kind.CLOTH, Color("8a6fd1"), Color("a48be6"), 0.5), 0.008 * k)
	foam.position.y = 0.009 * k
	_mat.add_child(foam)
	for s: float in [-1.0, 1.0]:
		var line := Toon.box(Vector3(0.14, 0.004, MAT.x * 1.9) * k, Toon.room(Toon.Kind.CLOTH, Color("ffd7f0")))
		line.position = Vector3(s * (MAT.y - 0.45), 0.02, 0) * k
		_mat.add_child(line)


const MAT_TOP := 0.055  # metres


func _run_workout(dt: float) -> void:
	var body := _f.body
	var lay := Basis(Vector3.UP, _yaw)
	if _t - dt <= 0.0:
		_c._let_go()
		_mid = Captivity.LAY * Kitchen.K
		_game.hint("Fifty jumping jacks, and you are on her mat.\nHer feet go apart, together, apart. Stay out from under them.", 7.0)
	body.look_at_point = _p.head() if _hit >= 0 or fmod(_t, 7.0) < 2.0 else body.ground + (lay * Vector3(0, 19, -18)) * Kitchen.K
	if _done:
		_cools_down(dt)
		return
	if _t < GETS_ON:
		_steps_on(lay)
		return
	if _at(GETS_ON, dt):
		_f.say(Talk.pick("workout begins"), 3.0)
		_beat = 0
		_part = -1.2
		for i in 2:
			_from[i] = _now(i)
			_land[i] = _from[i].origin
	var beat := lerpf(BEAT.x, BEAT.y, float(_beat) / JUMPS)
	_part += dt
	if _part >= beat or _beat == 0 and _part >= 0.0:
		if _beat > 0:
			_lands()
			if _p.health.dead:
				_done = true
				_over = _t
				_f.cut_in(Talk.pick("workout crunch"), 4.0)
				return
			if _beat >= JUMPS:
				_done = true
				_over = _t
				_f.say(Talk.pick("workout ends"), 4.0)
				return
		_part = maxf(0.0, _part - beat)
		_takes_off(lay)
		beat = lerpf(BEAT.x, BEAT.y, float(_beat) / JUMPS)
	if _beat == 0:
		_stand(0.0)
		return
	# A dip in the knees, up, and down again.
	var t := clampf(_part / beat, 0.0, 1.0)
	var air := clampf((t - 0.22) / 0.78, 0.0, 1.0)
	var up := 4.0 * air * (1.0 - air)
	for i in 2:
		var to := _from[i].origin.lerp(_land[i], smoothstep(0.0, 1.0, air))
		to.y = MAT_TOP + HOP * Kitchen.K * up
		_put_foot(i, Transform3D(lay, to))
		body.toe_grip[i] = 0.5 * up
	body.ground = _mid_was.lerp(_mid, smoothstep(0.0, 1.0, air)) + Vector3.UP * HOP * Kitchen.K * up
	body.perch = body.ground.y / Kitchen.K
	body.bend = 0.12 * (1.0 - smoothstep(0.0, 0.3, t)) + 0.12 * smoothstep(0.9, 1.0, t)
	var wide := smoothstep(0.0, 1.0, air) if _beat % 2 == 1 else 1.0 - smoothstep(0.0, 1.0, air)
	body.reach_point = body.ground + lay * Vector3(lerpf(3.6, 5.0, sin(PI * wide)), lerpf(10.0, 26.0, wide), -0.6) * Kitchen.K
	_dodge(air, dt, beat, lay)


func _steps_on(lay: Basis) -> void:
	# One foot on each side of you.
	for i in 2:
		var s := 1.0 if i == 1 else -1.0
		var to := _mid + lay * Vector3(s * APART_, 0, 0) * Kitchen.K + Vector3.UP * MAT_TOP
		press.swing(i, _from[i], Transform3D(lay, to), clampf((_t - (0.1 if i == 1 else 1.3)) / 1.2, 0.0, 1.0), 2.4 * Kitchen.K)
	_f.body.ground = _ground.lerp(_mid, smoothstep(0.3, 2.4, _t)) * Vector3(1, 0, 1)


func _stand(up: float) -> void:
	for i in 2:
		_put_foot(i, Transform3D(Basis(Vector3.UP, _yaw), _land[i]))
	_f.body.ground = _mid * Vector3(1, 0, 1) + Vector3.UP * up


func _takes_off(lay: Basis) -> void:
	_beat += 1
	_shoved = false
	_f.cut_in(str(_beat) + "!", 0.6)
	_mid_was = _mid
	var far := (_p.global_position - _mid) * Vector3(1, 0, 1)
	var reach := lerpf(AFTER_YOU.x, AFTER_YOU.y, float(_beat) / JUMPS) * Kitchen.K
	# When they go together, one of them on the side where you are goes for you.
	var spread := APART_ if _beat % 2 == 1 else CLOSE
	var aside := (1.0 if (lay.inverse() * far).x >= 0.0 else -1.0) * spread * Kitchen.K
	var mid := _mid + ((far - lay.x * aside).limit_length(reach) if _beat % 2 == 0 else Vector3.ZERO)
	var c := Captivity.LAY * Kitchen.K
	_mid = Vector3(clampf(mid.x, c.x - ROAMS.x * Kitchen.K, c.x + ROAMS.x * Kitchen.K), 0, clampf(mid.z, c.z - ROAMS.y * Kitchen.K, c.z + ROAMS.y * Kitchen.K))
	for i in 2:
		_from[i] = _now(i)
		_land[i] = _mid + lay.x * (spread if i == 1 else -spread) * Kitchen.K + Vector3.UP * MAT_TOP


## If one of them is about to come down on you, or right next to you.
func _dodge(air: float, dt: float, beat: float, lay: Basis) -> void:
	if _hit >= 0:
		press.spare_you(Vector3.UP, 1.6, SolePress.EYES, [_hit])
		if air > 0.18 and air < 0.5:
			_hit = -1
			_c._let_go()
			_p.trampled = false
			_p.squashed = INF
			_p.flattened = 0.0
		return
	if _p.held or _p.is_pinned or _p.global_position.y > 0.5:
		return
	if air < 0.55:
		for i in 2:
			if _now(i).origin.y < 1.7:
				Footprint.keep_out(_p, _now(i), i, dt)
		return
	for i in 2:
		if not Footprint.contains(_p.head() * Vector3(1, 0, 1), _land[i] * Vector3(1, 0, 1), _yaw, i):
			continue
		if _now(i).origin.y - (_p.head().y - _p.global_position.y) < 2.2:
			_hit = i
			_lie(Footprint.heel_way(_yaw))
			_p.squashed = 0.3
			press.spare_you(Vector3.UP, 1.6, SolePress.EYES, [i])
		return
	if not _shoved:
		for i in 2:
			for n in 8:
				if _shoved or not Footprint.contains((_p.head() + Vector3(0.8, 0, 0).rotated(Vector3.UP, n * TAU / 8.0)) * Vector3(1, 0, 1), _land[i] * Vector3(1, 0, 1), _yaw, i):
					continue
				var out := Footprint.way_out(_p.global_position, _land[i] * Vector3(1, 0, 1), _yaw, i)
				_shove = out.normalized() * (minf(out.length(), 3.2) + 0.8)
				_shoved = true
				_p.knock_down()
				_buzz(0.8, 0.3)
	if _shoved and air < 0.95:
		_p.move_and_collide(_shove * dt / (beat * 0.78 * 0.38))


func _lands() -> void:
	for i in 2:
		_put_foot(i, Transform3D(Basis(Vector3.UP, _yaw), _land[i]))
		_f.body.jolt(i, 0.6)
		_f.stepped.emit(_land[i], 0.9)
	_f.body.ground = _mid
	_f.body.perch = 0.0
	if _hit < 0:
		_game.sfx.play("stomp", _mid, -1.0, Sfx.vary(0.85, 1.0))
		return
	press.spare_you(Vector3.UP, 1.6, SolePress.EYES, [_hit])
	_hits += 1
	_game.sfx.tread(_p.head(), 4.0, 0.85)
	_buzz(1.0, 0.7)
	_p.mind.hurt(8.0)
	_p.marks.smear("dirt", minf(1.0, _p.marks.dirt + 0.2))
	if _hits > 2 or _p.health.hp[BodyHealth.Part.THORAX] < WEAK:
		_game.sfx.play("crush", _p.head(), 4.0, 0.9)
		_f.bloody(_hit, _p.under_middle(), 0.6)
		_p.health.damage(BodyHealth.Part.THORAX, 999.0, JUMPED)
		return
	for limb: int in [BodyHealth.Part.L_ARM + randi() % 2, BodyHealth.Part.L_LEG + randi() % 2]:
		_p.health.break_bone(limb)
		_hurt(limb, 15.0, JUMPED)
	_hurt(BodyHealth.Part.THORAX, 30.0, JUMPED)
	_f.cut_in(Talk.pick("workout hit"), 2.5)


func _cools_down(_dt: float) -> void:
	var since := _t - _over
	_f.body.bend = 0.3 * smoothstep(0.0, 0.8, since) * (1.0 - smoothstep(2.4, 3.2, since))
	if since < 0.1:
		_f.body.reach_point = null
		for i in 2:
			_from[i] = _now(i)
	_stand(0.0)
	if _hit >= 0:
		press.spare_you(Vector3.UP, 1.6, SolePress.EYES, [_hit])
	if _p.health.dead:
		return
	if since > 1.0:
		# Off the mat, and off you.
		var lay := Basis(Vector3.UP, _yaw)
		var i := _hit if _hit >= 0 else 1
		var back := _mid + lay * Vector3(0, 0, 9.0) * Kitchen.K
		for n in 2:
			var foot := i if n == 0 else 1 - i
			var to := back + lay.x * (1.9 if foot == 1 else -1.9) * Kitchen.K
			press.swing(foot, _from[foot], Transform3D(lay, to * Vector3(1, 0, 1)), clampf((since - 1.0 - n * 1.1) / 1.1, 0.0, 1.0), 1.6 * Kitchen.K)
		_f.body.ground = _mid.lerp(back, smoothstep(1.2, 3.2, since))
		if since > 1.5 and _hit >= 0:
			_hit = -1
			_p.squashed = INF
			_p.flattened = 0.0
	if since > 3.4:
		_c._finish(-0.5, -0.3)


# --- The demonstration ----------------------------------------------------

func _spot_of(aside: float) -> Vector3:
	return Captivity.LAY * Kitchen.K + Basis(Vector3.UP, Visit.FACING) * Vector3(-aside, 0, 0) * Kitchen.K


func _build_fruit() -> void:
	var k := Kitchen.K
	_grape = Node3D.new()
	_c.add_child(_grape)
	_grape.position = _spot_of(GRAPE_AT)
	var green := Toon.room(Toon.Kind.PAINT, Color("a9d85a"))
	var fruit := Toon.ball(0.22 * k, green)
	fruit.scale = Vector3(1, 1, 1.2)
	fruit.position.y = 0.22 * k
	_grape.add_child(fruit)
	var stem := Toon.cylinder(0.02 * k, 0.12 * k, Toon.room(Toon.Kind.WOOD, Color("6b8a3a")))
	stem.position = Vector3(0, 0.22, -0.3) * k
	stem.rotation.x = PI / 2.0
	_grape.add_child(stem)
	_skin = Node3D.new()
	_c.add_child(_skin)
	_skin.position = _grape.position
	_skin.visible = false
	var juice := StandardMaterial3D.new()
	juice.albedo_color = Color(0.72, 0.88, 0.42, 0.7)
	juice.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	juice.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 9:
		var drop := Toon.cylinder((0.34 if i == 0 else randf_range(0.05, 0.14)) * k, 0.006 * k, juice)
		drop.position = Vector3(0, 0.004 + 0.001 * i, 0) * k + (Vector3.ZERO if i == 0 else Vector3(randf_range(0.3, 0.75), 0, 0).rotated(Vector3.UP, i * 0.8) * k)
		_skin.add_child(drop)
	var peel := Toon.ball(0.24 * k, green)
	peel.scale = Vector3(1.1, 0.07, 0.9)
	peel.position.y = 0.02 * k
	_skin.add_child(peel)
	# Two halves that still hold together.
	var shell := Toon.room(Toon.Kind.WOOD, Color("b98452"), Color("8f5f35"), 2.0)
	for s: float in [-1.0, 1.0]:
		var half := Node3D.new()
		_c.add_child(half)
		half.position = _spot_of(NUT_AT) + Vector3(0, 0.33 * k, 0)
		var dome := SphereMesh.new()
		dome.radius = 0.33 * k
		dome.height = 0.33 * k
		dome.is_hemisphere = true
		var cup := Toon.mesh(null, shell)
		cup.mesh = dome
		cup.rotation.x = s * PI / 2.0
		cup.scale = Vector3(1, 1.05, 1)
		half.add_child(cup)
		var seam := Toon.cylinder(0.35 * k, 0.03 * k, shell)
		seam.rotation.x = PI / 2.0
		seam.position.z = s * 0.015 * k
		half.add_child(seam)
		var kernel := Toon.ball(0.22 * k, Toon.room(Toon.Kind.PAINT, Color("e8cfa0")))
		kernel.scale = Vector3(1, 0.9, 0.5)
		half.add_child(kernel)
		_nut.append(half)


## Her sole `high` metres above that place, with this part of it over the middle.
func _over_it(ahead: float, there: Vector3, high: float) -> Transform3D:
	var lay := Basis(Vector3.UP, _yaw)
	return Transform3D(lay, SolePress.over(1, lay, SolePress.spot(1, ahead), there + Vector3.UP * high, 0.0))


func _run_demo(dt: float) -> void:
	var k := Kitchen.K
	if _t - dt <= 0.0:
		_home = _f.body.feet[1]
		_lie(Footprint.heel_way(_yaw))
		_f.say(Talk.pick("demo begins"), 3.0)
		_game.hint("Look to your side.", 4.0)
		_goal = 0.0
	var grape := _spot_of(GRAPE_AT)
	var nut := _spot_of(NUT_AT)
	_f.body.look_at_point = grape if _t < 6.4 else nut if _t < 11.0 else _p.head()
	if _relaxed >= 0.0:
		_steps_off()
		return
	if _t < 6.4:
		# Slowly.
		var high := lerpf(HOLDS * k, 0.03 * k, smoothstep(3.2, 5.6, _t))
		_reaches(_over_it(0.72, grape, high), (_t - 1.2) / 1.6, dt)
		var left := clampf(high / (0.44 * k), 0.07, 1.0)
		_grape.scale = Vector3(1.0 + 0.7 * (1.0 - left), left, 1.0 + 0.7 * (1.0 - left))
		if left < 0.4 and _grape.visible:
			_grape.visible = false
			_skin.visible = true
			_game.sfx.play("crush", grape, 2.0, 1.5)
			_f.say(Talk.pick("demo grape"), 3.5)
		elif left < 1.0 and _grape.visible and int(_t / 0.3) != int((_t - dt) / 0.3):
			_game.sfx.play("strain", grape, -6.0, 1.3)
	elif _t < 11.0:
		# And all at once.
		var high := HOLDS * k * (1.0 + 0.5 * smoothstep(8.4, 9.0, _t)) * (1.0 - smoothstep(9.0, 9.16, _t))
		_reaches(_over_it(0.14, nut, maxf(high, 0.2 * k)), (_t - 6.4) / 1.6, dt)
		if _at(9.14, dt):
			_game.sfx.play("crack", nut, 6.0, 0.8)
			_game.sfx.play("stomp", nut, 2.0, 0.9)
			_f.stepped.emit(nut, 1.0)
			_f.say(Talk.pick("demo walnut"), 3.5)
			_buzz(0.6, 0.3)
			for n in 2:
				var s := -1.0 if n == 0 else 1.0
				_nut[n].position = nut + Vector3(0.16 * s, 0.1, 0.38 * s) * k
				_nut[n].rotation = Vector3(-s * PI / 2.0, 0.5 * s, 0)
				_nut[n].scale = Vector3(1, 1, 0.5)
	else:
		_your_turn(dt)


## Along to that place, without a jump.
func _reaches(to: Transform3D, t: float, dt: float) -> void:
	if t <= 0.0:
		return
	var now := _now(1)
	var at := to.origin if t >= 1.0 else now.origin.lerp(to.origin, smoothstep(0.0, 1.0, t))
	if t < 1.0:
		at.y = maxf(at.y, minf(to.origin.y, now.origin.y + 6.0 * dt * Kitchen.K))
	_put_foot(1, Transform3D(Basis(now.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), clampf(t, 0.0, 1.0))), at))
	_lean_on(clampf(_t / 2.0, 0.0, 1.0))


func _your_turn(dt: float) -> void:
	var eyes := _eyes_at()
	if _at(ASKS - 1.0, dt):
		_f.say(Talk.pick("demo which"), 4.5)
		_game.hint("Hold still, or fight?", 4.0)
	if _t > ASKS and _t < TELLS:
		_heave += dt * clampf((maxf(_p.hand_speed(), _p.struggle_speed() * 0.6) - 0.5) / 1.3, 0.0, 1.0)
	if _at(TELLS, dt):
		if way == "":
			way = "walnut" if _heave > 1.2 else "grape"
		_f.say(Talk.pick("demo you " + way), 4.0)
		_done = _p.health.hp[BodyHealth.Part.THORAX] < WEAK
		_p.fx.set_layer("sole", 0.0)
	var high := HOLDS * Kitchen.K * 0.8
	var since := _t - TELLS - 2.0
	if since > 0.0:
		if way == "grape":
			high = lerpf(high, 0.0, smoothstep(0.0, 3.0, since))
			_squashes(since - 3.0, dt)
		else:
			high *= (1.0 + 0.5 * smoothstep(0.0, 0.6, since)) * (1.0 - smoothstep(0.6, 0.78, since))
			_cracks(since - 0.76, dt)
	_reaches(_over_it(0.6 if way != "walnut" else 0.5, eyes, high), (_t - 11.0) / 2.0, dt)
	if since > 0.0:
		press.spare_you(Vector3.UP, 0.9)
		_p.squashed = 0.3 if high < 1.0 else INF
	var near := 1.0 - smoothstep(0.0, 1.6, high)
	_p.fx.set_layer("sole", 0.3 * near, DARK)
	_game.sfx.muffle(0.8 * near)


func _squashes(since: float, dt: float) -> void:
	const TAKES := 11.0
	if since < 0.0:
		return
	var hard := clampf(since / TAKES, 0.0, 1.0)
	_p.squashed = lerpf(0.3, 0.17, hard)
	_p.flattened = 0.8 * hard
	if since - dt < 0.0:
		_game.sfx.play("sole_press", _p.head(), 1.0, 0.8)
		_p.marks.smear("dirt", minf(1.0, _p.marks.dirt + 0.3 * _f.dirt))
	if int(since / 0.9) != int((since - dt) / 0.9):
		_creak(hard)
		_hurt(BodyHealth.Part.THORAX, lerpf(2.0, 6.0, hard), DEMO.grape)
		_hurt(BodyHealth.Part.STOMACH, lerpf(1.0, 4.0, hard), DEMO.grape)
		_p.mind.hurt(1.5)
	if since < TAKES:
		return
	if _done:
		_game.sfx.play("crush_slow", _p.head(), 3.0)
		_ends_you(DEMO.grape)
		return
	_p.health.break_bone(BodyHealth.Part.THORAX)
	_leaves_you()


func _cracks(since: float, dt: float) -> void:
	if since < 0.0:
		return
	if since - dt < 0.0:
		_game.sfx.tread(_p.head(), 5.0, 0.8)
		_f.stepped.emit(_p.global_position, 1.0)
		_buzz(1.0, 0.8)
		_p.mind.hurt(10.0)
		if _done:
			_game.sfx.play("crush", _p.head(), 4.0, 0.9)
			_ends_you(DEMO.walnut)
			return
		for limb: int in [BodyHealth.Part.L_ARM, BodyHealth.Part.R_ARM, BodyHealth.Part.L_LEG + randi() % 2]:
			_p.health.break_bone(limb)
			_hurt(limb, 14.0, DEMO.walnut)
		_hurt(BodyHealth.Part.THORAX, 34.0, DEMO.walnut)
	if since > 2.2:
		_leaves_you()


func _ends_you(cause: String) -> void:
	_f.bloody(1, _p.under_middle(), 0.6)
	_p.health.damage(BodyHealth.Part.THORAX, 999.0, cause)


func _leaves_you() -> void:
	_relaxed = _t
	_from[1] = _now(1)
	_f.say(Talk.pick("demo ends"), 4.0)


func _steps_off() -> void:
	_p.squashed = INF
	_p.flattened = 0.0
	_p.fx.set_layer("sole", 0.0)
	_game.sfx.muffle(0.0)
	press.spare_you(Vector3.UP, 0.9)
	if _step_back(_t - _relaxed):
		_c._finish(-0.5, -0.2)
