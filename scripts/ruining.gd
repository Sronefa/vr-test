class_name Ruining
extends Owning
## What she does to one of your senses at a time, as a punishment: a needle in front of your
## eye, a cotton bud, glue on your lips, tape on your eyelids, the worst boot she has, and the
## dark in which you must not turn around. What stays of it is in senses.gd.

const LIST := ["needle", "bud", "glue", "tape", "burnt", "alone"]
const SAYS := {
	"needle": ["Hold very, very still.", "You look at me all wrong. Let me fix that."],
	"bud": ["You never listen. Maybe they're just dirty.", "Let me clean out those little ears."],
	"glue": ["You are so LOUD.", "All that gagging. I have something for that."],
	"tape": ["You always look away. Not today.", "I want you to see something. All of it."],
	"burnt": ["You still have a nose. That's the problem.", "Do you know how long I've worn these? A week."],
	"alone": ["I'm going to turn the lights off now.", "Let's see if you can do one simple thing."],
}
const CAUSE := {"needle": "her needle", "bud": "her cotton bud", "glue": "her glue", "tape": "her tape"}

# The needle.
const COMES := 4.5  # seconds until it is in front of you
const A_MINUTE := 60.0
const STARTS := 0.95  # metres from your eye to the tip then
const ENDS := 0.03
const TOUCHES := 0.014
const NERVES := 1.3  # seconds of moving until it goes wrong

# The cotton bud, in metres.
const FLUFF := 0.1
const IN_EAR := 0.135  # from the middle of your head to the middle of it, and as far as it ought to go
const TOO_FAR := 0.105
const PUSHES := 19.0  # seconds until then

# The tape.
const TAPED := 7.0  # seconds until both are on
const WATCHES := 55.0
const HANGS := Vector2(1.5, 0.42)  # metres from your eyes to her sole, at first and at last
const DRIES := 26.0  # seconds
const WETS := 4.5

# The boot.
const BREATHS := 24
const BREATH := Vector2(2.9, 2.1)  # seconds for one
const WAITS := 4.0  # and how often she says so if you hold it

# The dark.
const TURN_ROUND := 13.0  # seconds you get for it
const TWO_MINUTES := 120.0
const LOOKS_BACK := 1.45  # radians from the window to where you look, at the least
const SHIFTS := 0.75  # metres you may sway
const WHISPERS := [7.0, 22.0, 41.0, 58.0, 79.0, 97.0, 112.0]
const PAYS := ["needle", "bud", "tape", "crush", "nail"]

var way := ""
var side := 0  # 0 left, 1 right
var turned := false  # you did, and she was there
var breaths := 0
var near := INF  # metres from that eye to the tip, for the tests
var _tip: Node3D
var _fluff: StandardMaterial3D
var _bands: Array[Node3D] = []
var _nerves := 0.0
var _flinched := 0
var _jumps := 0.0  # metres it has come nearer by itself
var _on := -1.0  # seconds since it touched you
var _was := Basis.IDENTITY
var _way := Vector3.ZERO
var _breath := 0.0
var _over := -1.0
var _counts := -1.0  # seconds of standing still in the dark
var _stood := Vector3.ZERO
var press: SolePress
var _home := Transform3D.IDENTITY
var _gaze := Vector3.ZERO


func acts() -> Array:
	return LIST


func lines(what: String) -> Array:
	return SAYS[what]


func possible(what: String) -> bool:
	var s := _p.senses
	match what:
		"needle": return s.eye < 0
		"bud": return s.ear < 0
		"glue": return s.lips <= 0.0
		"tape": return _f.body.rig != null and _f.dirt > 0.15
		"burnt": return s.nose <= 0.0 and s.mask <= 0.0 and _c.place != "boot"
		"alone": return _c.place == "dollhouse"
	return true


func prepare(what: String) -> void:
	match what:
		"needle": _p.senses.eye = -1
		"bud": _p.senses.ear = -1
		"glue": _p.senses.lips = 0.0
		"burnt": _p.senses.nose = 0.0
		"tape": _f.dirt = maxf(_f.dirt, 0.7)


func start(what: String) -> void:
	way = _c.asked_for()
	side = randi() % 2
	turned = false
	breaths = 0
	near = INF
	_nerves = 0.0
	_flinched = 0
	_jumps = 0.0
	_on = -1.0
	_over = -1.0
	_breath = 0.0
	_counts = -1.0
	_was = _p.camera.basis
	_way = Vector3.ZERO
	_gaze = Vector3.ZERO
	if what == "tape":
		if press == null:
			press = SolePress.new(_p, _f)
		_home = press.now(1)


func mock(_dt: float) -> void:
	pass


func clear() -> void:
	super()
	_f.whispers = Vector3.INF
	_f.body.stare = 0.0
	_f.body.lid = null
	_f.body.lid_close = 0.0
	_p.fx.gloom = 0.0
	if press != null:
		press.clear()
	_f.body.toe_grip = [0.0, 0.0]
	for b in _bands:
		b.queue_free()
	_bands.clear()
	_tip = null
	for layer: String in ["dark", "grip", "shadow", "boot"]:
		_p.fx.set_layer(layer, 0.0)
	_game.sfx.muffle(0.0)


func run(what: String, dt: float) -> void:
	match what:
		"needle": _run_needle(dt)
		"bud": _run_bud(dt)
		"glue": _run_glue(dt)
		"tape": _run_tape(dt)
		"burnt": _run_burnt(dt)
		"alone": _run_alone(dt)
	_was = _p.camera.basis


# --- In front of your face ------------------------------------------------

func _buzz(hard: float, seconds: float) -> void:
	for h in _p.hands:
		h.buzz(hard, seconds)


## Hurts, but this is not what kills you.
func _hurt(part: int, much: float, source: String) -> void:
	_p.health.damage(part, minf(much, _p.health.hp[part] - 6.0), source)


## Where you look, level and smooth.
func _view() -> Basis:
	return _p.camera.global_basis.orthonormalized()


func _eye() -> Vector3:
	var eyes := _p.eyes()
	return eyes[mini(side, eyes.size() - 1)]


## How much you move your head and your hands, from 0 to 1.
func _fidget(dt: float) -> float:
	var by := (_was.inverse() * _p.camera.basis).get_rotation_quaternion().get_angle() / maxf(dt, 0.001)
	return clampf(maxf((by - 0.35) / 1.2, (_p.hand_speed() - 1.0) / 1.5), 0.0, 1.0)


## A tool with its end here, that reaches away from you along `to`.
func _place(at: Vector3, to: Vector3) -> void:
	var up := to.normalized()
	var x := up.cross(Vector3.FORWARD if absf(up.y) > 0.9 else Vector3.UP).normalized()
	_tip.global_transform = Transform3D(Basis(x, up, x.cross(up)), at)


## The fingers of her left hand around it, that far from its end.
func _grip(far: float, close: float) -> void:
	_f.body.lid = _tip.global_position + _way * far
	_f.body.lid_along = (_way * Vector3(1, 0, 1)).normalized().cross(Vector3.UP)
	_f.body.lid_close = close


func _steel(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = 0.15
	m.roughness = 0.2
	m.emission_enabled = true
	m.emission = color * 0.55
	return m


## Thin, and polished. Twice as long as you are tall.
func _make_needle() -> void:
	_tip = Node3D.new()
	_tool = _tip
	_c.add_child(_tip)
	var steel := _steel(Color("dfe6f2"))
	var point := Toon.cylinder(0.0012, 0.5, steel, 0.022)
	point.position.y = 0.25
	_tip.add_child(point)
	var shaft := Toon.cylinder(0.022, 2.4, steel)
	shaft.position.y = 1.7
	_tip.add_child(shaft)
	for s: float in [-1.0, 1.0]:
		var ring := Toon.cylinder(0.007, 0.16, steel)
		ring.position = Vector3(0.018 * s, 2.97, 0)
		_tip.add_child(ring)
	var thread := Toon.cylinder(0.006, 0.5, _steel(Color("d22a4a")))
	thread.position = Vector3(0, 3.1, 0.12)
	thread.rotation.x = 0.5
	_tip.add_child(thread)


func _run_needle(dt: float) -> void:
	var t := _c.time
	_held(dt, 3.9)
	_f.body.stare = smoothstep(COMES, COMES + 3.0, t)
	if _tip == null:
		_make_needle()
	# It is always your eye that it points at, wherever you look.
	var view := _view()
	var aside := 1.0 if side == 1 else -1.0
	var want := (view * Vector3(0.95, 0.2, -0.62)).normalized()
	_way = want if _way == Vector3.ZERO else _way.slerp(want, minf(1.0, dt * 5.0)).normalized()
	var moving := _fidget(dt)
	var along := clampf((t - COMES) / A_MINUTE, 0.0, 1.0)
	var off := lerpf(STARTS, ENDS, pow(along, 0.55))
	var shakes := (0.004 + 0.01 * off) * Vector3(sin(t * 5.3), sin(t * 4.1 + 1.0), sin(t * 6.7 + 2.0))
	if t < COMES:
		off = lerpf(2.4, STARTS, smoothstep(1.0, COMES, t))
	elif _on < 0.0 and _over < 0.0:
		_nerves += moving * dt
		if moving > 0.6 and _jumps <= 0.0 and t > COMES + 4.0:
			_flinched += 1
			_jumps = 1.0
			_game.sfx.play("heart", _p.head(), 0.0, 1.5)
			_f.say(Talk.pick("needle flinch"), 3.0)
		_jumps = maxf(0.0, _jumps - dt * 0.5)
		off *= 1.0 - 0.35 * sin(_jumps * PI)
		if int(t / 1.1) != int((t - dt) / 1.1):
			_game.sfx.play("heart", _p.head(), lerpf(-9.0, 1.0, along), lerpf(1.0, 1.5, along))
			_buzz(0.15 + 0.35 * along, 0.08)
			_p.mind.hurt(0.4 + 0.6 * along)
		for at: float in [0.12, 0.34, 0.56, 0.78]:
			if _at(COMES + A_MINUTE * at, dt):
				_f.say(Talk.pick("needle nears"), 4.0)
		if along >= 1.0:
			var misses := way == "miss" or way == "" and _nerves < NERVES
			if misses:
				_over = 0.0
				_f.say(Talk.pick("needle misses"), 4.5)
			else:
				_on = 0.0
	if _on >= 0.0:
		_prick(dt)
		off = lerpf(ENDS, TOUCHES, smoothstep(0.0, 0.1, _on)) + smoothstep(2.6, 5.5, _on) * 1.6
		shakes *= 0.15
	if _over >= 0.0:
		_over += dt
		off = lerpf(ENDS, 2.2, smoothstep(0.4, 2.6, _over))
	near = off
	# It comes straight at you, from a little above.
	_place(_eye() + view * (Vector3(0.05 * aside, 0.06, -1.0).normalized() * off) + shakes, _way)
	_p.skin_near(off)
	if off < 0.3:
		_p.close_up = 1.5
	_grip(2.35, 0.95)
	if _on > 9.5 or _over > 4.5:
		_c._finish(-0.45, -0.35)


func _prick(dt: float) -> void:
	if _on == 0.0:
		_game.sfx.play("squelch", _p.head(), 5.0, 0.62)
		_game.sfx.play("nail_dig", _p.head(), 1.0, 1.5)
		_p.voice.cry("hurt")
		_buzz(1.0, 0.9)
		_p.harm.side = side
		_p.harm.flood = 1.0
		_p.harm.fresh = 1.0
		_p.senses.eye = side
		_hurt(BodyHealth.Part.HEAD, 12.0, CAUSE.needle)
		_p.mind.hurt(14.0)
		_f.past.note("needled")
	_on += dt
	if _on < 2.6 and int(_on / 0.8) != int((_on - dt) / 0.8):
		# She has to get it out again.
		_game.sfx.play("squelch", _p.head(), 0.0, Sfx.vary(0.75, 0.95))
		_p.harm.flood = 1.0
		_buzz(0.8, 0.3)
	if _on >= 1.0 and _on - dt < 1.0:
		_f.cut_in(Talk.pick("needle in"), 4.0)
	if _on >= 5.5 and _on - dt < 5.5:
		_f.say(Talk.pick("needle done"), 4.0)
		_game.hint("That eye will stay like this.\nYou will misjudge how far things are.", 6.0)


# --- Your ear -------------------------------------------------------------

func _make_bud() -> void:
	_tip = Node3D.new()
	_tool = _tip
	_c.add_child(_tip)
	_fluff = StandardMaterial3D.new()
	_fluff.albedo_color = Color("f6f1e6")
	_fluff.albedo_texture = Maw.speckle()
	_fluff.uv1_triplanar = true
	_fluff.uv1_scale = Vector3.ONE * 3.0
	_fluff.roughness = 1.0
	_fluff.emission_enabled = true
	_fluff.emission = Color(0.3, 0.29, 0.27)
	var head := Toon.ball(FLUFF, _fluff)
	head.scale = Vector3(1.0, 1.9, 1.0)
	head.position.y = FLUFF * 0.9
	_tip.add_child(head)
	# Loose fibres.
	for i in 14:
		var hair := Toon.cylinder(0.0025, 0.06, _fluff, 0.001)
		var out := Vector3(1, 0, 0).rotated(Vector3.UP, i * 2.4)
		hair.position = out * FLUFF * 0.97 + Vector3(0, 0.03 + 0.012 * i, 0)
		hair.rotation = Vector3(0.4 * sin(i * 1.7), -i * 2.4, -1.1)
		_tip.add_child(hair)
	var shaft := Toon.cylinder(0.05, 3.6, Toon.room(Toon.Kind.PAPER, Color("e9eefb")))
	shaft.position.y = 2.05
	_tip.add_child(shaft)


func _run_bud(dt: float) -> void:
	var t := _c.time
	_held(dt, 3.6)
	if _tip == null:
		_make_bud()
	var aside := 1.0 if side == 1 else -1.0
	var view := _view()
	# Past the corner of your eye first, so that you know what it is.
	var in_view := smoothstep(4.0, 6.0, t) * (1.0 - smoothstep(6.6, 8.2, t))
	var want := (view * Vector3(aside, 0.12, -0.28)).normalized()
	_way = want if _way == Vector3.ZERO else _way.slerp(want, minf(1.0, dt * 8.0)).normalized()
	var ear := _p.head() + view * Vector3(aside * IN_EAR, -0.02, 0.03)
	var into := smoothstep(7.6, 9.2, t)
	var rubs := 0.5 + 0.5 * sin((t - 9.0) * 2.7) if t > 9.0 and _on < 0.0 else 0.0
	var at := ear + _way * lerpf(1.6, 0.012 + 0.02 * rubs, into)
	at = at.lerp(_p.head() + view * Vector3(0.16 * aside, -0.05, -0.85), in_view)
	if t > PUSHES - 3.2 and _on < 0.0:
		# Further.
		at -= _way * (IN_EAR - TOO_FAR) * smoothstep(PUSHES - 3.2, PUSHES, t) * 0.7
	if _on >= 0.0:
		_on += dt
		at = ear - _way * (IN_EAR - TOO_FAR) * (1.0 - smoothstep(1.6, 2.4, _on)) + _way * 1.5 * smoothstep(2.0, 4.4, _on)
		# She holds it up to your face, to look at it.
		at = at.lerp(_p.head() + view * Vector3(0.1 * aside, -0.05, -0.8), smoothstep(2.6, 4.2, _on) * (1.0 - smoothstep(6.4, 7.4, _on)))
	_place(at, _way)
	var close := absf((_p.head() - at).length() - FLUFF * 0.5)
	_p.skin_near(maxf(0.02, minf(close, 0.3)))
	_grip(2.7, 0.9)
	_f.body.look_at_point = _p.head()
	if t > 9.0 and _on < 0.0:
		_p.fx.set_layer("grip", 0.1 + 0.12 * rubs)
		if int(t / 0.58) != int((t - dt) / 0.58):
			# Inside your own head it is very loud.
			_game.sfx.play("rustle", ear, lerpf(-2.0, 5.0, smoothstep(9.0, PUSHES, t)), Sfx.vary(0.55, 0.75))
			_p.hands[side].buzz(0.3 + 0.5 * smoothstep(9.0, PUSHES, t), 0.15)
		if t > 12.0 and int(t / 1.5) != int((t - dt) / 1.5):
			_game.sfx.play("squelch", ear, -3.0, Sfx.vary(0.6, 0.8))
			_hurt(BodyHealth.Part.HEAD, 1.2, CAUSE.bud)
	if _at(11.0, dt):
		_f.say(Talk.pick("bud in"), 4.0)
	if _at(PUSHES - 3.0, dt):
		_f.say(Talk.pick("bud further"), 3.0)
		_p.voice.cry("ouch")
	if _at(PUSHES, dt):
		_on = 0.0
		_game.sfx.play("pop", ear, 6.0, 0.5)
		_game.sfx.play("squelch", ear, 4.0, 0.5)
		_p.voice.cry("hurt")
		_hurt(BodyHealth.Part.HEAD, 14.0, CAUSE.bud)
		_p.mind.hurt(10.0)
		_buzz(1.0, 0.8)
		_p.senses.ear = side
		_fluff.albedo_color = Color("a3242f")
		_fluff.emission = Color(0.12, 0.0, 0.01)
		_p.fx.set_layer("grip", 0.45, Color(0.35, 0.0, 0.02))
		_f.past.note("deafened")
	if _on > 0.0:
		_p.fx.set_layer("grip", 0.45 * (1.0 - smoothstep(0.3, 3.0, _on)), Color(0.35, 0.0, 0.02))
		if _on >= 3.4 and _on - dt < 3.4:
			_f.say(Talk.pick("bud out"), 4.5)
		if _on >= 6.0 and _on - dt < 6.0:
			_game.hint("That ear will stay dull.\nYou hardly hear her on that side.", 6.0)
		if _on > 9.0:
			_c._finish(-0.4, -0.3)


# --- Your mouth -----------------------------------------------------------

func _make_tube() -> void:
	_tip = Node3D.new()
	_tool = _tip
	_c.add_child(_tip)
	var nozzle := Toon.cylinder(0.022, 0.5, Toon.room(Toon.Kind.PAINT, Color("f4f6ff")), 0.085)
	nozzle.position.y = 0.25
	_tip.add_child(nozzle)
	var collar := Toon.cylinder(0.24, 0.16, Toon.room(Toon.Kind.PAINT, Color("e0405a")))
	collar.position.y = 0.57
	_tip.add_child(collar)
	var tube := Toon.cylinder(0.38, 2.6, Toon.room(Toon.Kind.METAL, Color("ffd24a"), Color("d99b1c")))
	tube.position.y = 1.95
	_tip.add_child(tube)
	_fluff = StandardMaterial3D.new()
	_fluff.albedo_color = Color(0.95, 0.96, 0.9, 0.75)
	_fluff.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_fluff.roughness = 0.1
	var drop := Toon.ball(0.03, _fluff)
	drop.name = "Drop"
	_tip.add_child(drop)


func _run_glue(dt: float) -> void:
	const ON := 7.0
	const ALL := 12.5
	const HOLDS := 20.0
	var t := _c.time
	_held(dt, 3.4)
	if _tip == null:
		_make_tube()
	var view := _view()
	var mouth := _p.head() + view * Vector3(0, -0.085, -0.11)
	var to := (view * Vector3(0.95, -0.12, -0.75)).normalized()
	_way = to if _way == Vector3.ZERO else _way.slerp(to, minf(1.0, dt * 8.0)).normalized()
	var across := view * Vector3(0.05 * lerpf(-1.0, 1.0, smoothstep(ON, ALL, t)) + 0.006 * sin(t * 9.0), 0, 0)
	var off := lerpf(2.2, 0.02, smoothstep(2.0, ON - 0.6, t)) + 2.4 * smoothstep(ALL, ALL + 2.0, t)
	_place(mouth + across + _way * off, _way)
	_p.skin_near(maxf(0.03, minf(off, 0.3)))
	_grip(2.3, 0.6)
	if t > ALL + 2.0:
		_f.body.lid = null
	var drop: Node3D = _tip.get_node("Drop")
	drop.scale = Vector3.ONE * (0.6 + 0.5 * absf(sin(t * 2.0)))
	_tip.visible = t < ALL + 2.2
	if t > ON and t < ALL and int(t / 0.9) != int((t - dt) / 0.9):
		_game.sfx.play("squelch", mouth, -1.0, Sfx.vary(1.1, 1.4))
		_buzz(0.3, 0.15)
	if _at(ON, dt):
		_f.say(Talk.pick("glue on"), 3.5)
	# And then she holds them shut until it is dry.
	var shut := smoothstep(ALL + 0.6, ALL + 1.4, t) * (1.0 - smoothstep(HOLDS, HOLDS + 0.8, t))
	_p.fx.set_layer("grip", 0.34 * shut)
	_p.close_up = maxf(_p.close_up, 0.0)
	if _at(ALL + 1.2, dt):
		_p.senses.lips = 1.0
		_game.sfx.play("press", mouth, 0.0, 0.8)
		_buzz(0.9, 0.5)
		_f.say(Talk.pick("glue holds"), 4.5)
		_f.past.note("glued")
	if shut > 0.5 and int(t / 1.0) != int((t - dt) / 1.0):
		_game.sfx.play("strain", mouth, -6.0, 1.2)
		_p.air = maxf(Player.AIR * 0.3, _p.air - Player.AIR * 0.06)
		_hurt(BodyHealth.Part.HEAD, 0.8, CAUSE.glue)
	if _at(HOLDS + 1.2, dt):
		_p.voice.cry("gag_shut")
		_f.say(Talk.pick("glue done"), 4.5)
	if t > HOLDS + 4.5:
		_game.hint("Your lips are glued shut. You can't eat, drink or scream.\nGrab them with your hand and pull, or cut them with something sharp.", 8.0)
		_c._finish(-0.35, -0.4)


# --- Your eyelids ---------------------------------------------------------

## A strip that pulls a lid up, or down. You only see its edge.
func _band(high: float) -> MeshInstance3D:
	const AROUND := 16
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in 3:
		for i in AROUND + 1:
			var a := lerpf(-1.25, 1.25, float(i) / AROUND)
			var out := 0.1 + 0.01 * r
			var edge := high * (1.0 + 0.1 * cos(a * 2.4)) + signf(high) * (0.03 * r + 0.0015 * sin(a * 31.0) * float(r == 0))
			st.set_uv(Vector2(a, r * 0.5))
			st.add_vertex(Vector3(sin(a) * out, edge, -cos(a) * out))
	for r in 2:
		for i in AROUND:
			var a := r * (AROUND + 1) + i
			for n: int in [a, a + AROUND + 1, a + 1, a + 1, a + AROUND + 1, a + AROUND + 2]:
				st.add_index(n)
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.62, 0.55, 0.42, 0.85)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.render_priority = 50
	var out_ := MeshInstance3D.new()
	out_.mesh = st.commit()
	out_.material_override = m
	out_.layers = FaceGoo.HIDDEN
	out_.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return out_


func _run_tape(dt: float) -> void:
	const OVER := TAPED + WATCHES
	var t := _c.time
	var yaw := _f.body.yaw
	press.fresh()
	if t - dt <= 0.0:
		_c._hold()
		_p.lie_back(Footprint.heel_way(yaw))
		_p.active = true
	_f.body.look_at_point = _p.head()
	for i in 2:
		if _at(2.6 + 2.2 * i, dt):
			var band := _band([0.07, -0.076][i])
			_p.camera.add_child(band)
			_bands.append(band)
			_game.sfx.play("tape", _p.head(), 3.0, [1.0, 0.85][i])
			_buzz(0.7, 0.3)
			_hurt(BodyHealth.Part.HEAD, 1.5, CAUSE.tape)
	if _at(TAPED - 0.4, dt):
		_f.say(Talk.pick("tape on"), 4.0)
		_game.hint("You can't close your eyes, and you can't look away.\nOnly your hands can cover them.", 6.0)
	# Her sole goes wherever you look, from upright in front of you to flat over your face.
	var ahead := Footprint.heel_way(yaw)
	var look := -_view().z
	var turn := clampf(ahead.signed_angle_to((look * Vector3(1, 0, 1)).normalized(), Vector3.UP), -0.8, 0.8)
	var high := clampf(asin(clampf(look.y, -1.0, 1.0)), 0.06, 1.4)
	var level := ahead.rotated(Vector3.UP, turn)
	look = level * cos(high) + Vector3.UP * sin(high)
	_gaze = look if _gaze == Vector3.ZERO else _gaze.slerp(look, 1.0 - exp(-dt * 3.0)).normalized()
	var flat := (_gaze * Vector3(1, 0, 1)).normalized()
	var toes := flat.cross(Vector3.UP).cross(_gaze).normalized()
	var part := clampf((t - TAPED) / WATCHES, 0.0, 1.0)
	var off := lerpf(HANGS.x, HANGS.y, smoothstep(0.0, 0.85, part)) + 0.1 * sin(t * 0.9)
	var lay := Basis(_gaze.cross(-toes), _gaze, -toes)
	var on := SolePress.spot(1, lerpf(0.2, 0.62, _gaze.y) + 0.12 * sin(t * 0.37), 0.35 * sin(t * 0.53))
	var there := Transform3D(lay, SolePress.over(1, lay, on, _p.head() + _gaze * off, 0.0))
	there.origin.y = maxf(there.origin.y, _f.body.lying_height(1, lay) + 0.02)
	var comes := smoothstep(0.0, 1.0, clampf((t - 2.0) / 4.4, 0.0, 1.0))
	if _over < 0.0:
		press.swing(1, _home, there, comes, 1.0 * Kitchen.K)
	else:
		_over += dt
		press.swing(1, there, Transform3D(Basis(Vector3.UP, yaw), _home.origin), clampf(_over / 2.2, 0.0, 1.0), 1.2 * Kitchen.K)
	_f.body.toe_grip[1] = 0.5 + 0.5 * sin(t * 1.7)
	press.spare_eyes(_gaze, 0.9, 0.12)
	_p.fx.set_layer("shadow", 0.1 + 0.12 * part)
	if _over < 0.0 and t > TAPED:
		var shut := _c.eyes_covered()
		_p.harm.dry = clampf(_p.harm.dry + dt * (-1.0 / WETS if shut else 1.0 / DRIES), 0.0, 1.0)
		if not shut:
			_p.mind.hurt(lerpf(1.2, 3.2, _p.harm.dry) * dt)
		if _p.harm.dry > 0.55 and int(t / 1.6) != int((t - dt) / 1.6):
			_hurt(BodyHealth.Part.HEAD, 2.5 * _p.harm.dry, CAUSE.tape)
			_p.voice.cry("ouch", -3.0, 5.0)
			_buzz(0.5 * _p.harm.dry, 0.2)
		if int(t / 0.9) != int((t - dt) / 0.9):
			_game.sfx.play("toes", press.now(1).origin, -4.0, Sfx.vary(0.85, 1.0))
		if t > TAPED + 6.0 and int(t / 10.0) != int((t - dt) / 10.0) and _f.quiet(1.0):
			_f.say(Talk.pick("tape covered" if shut else "tape watch"), 4.0)
	elif _over < 0.0:
		_p.harm.dry = maxf(_p.harm.dry, 0.02)
	if _over < 0.0 and t >= OVER:
		_over = 0.0
		_f.past.note("taped")
		_f.say(Talk.pick("tape off"), 4.5)
		for b in _bands:
			b.queue_free()
		_bands.clear()
		_game.sfx.play("tape", _p.head(), 2.0, 0.8)
	if _over > 3.0:
		_f.body.foot_lay[1] = null
		_c._finish(-0.4, -0.2)
		return
	press.send()


# --- Your nose ------------------------------------------------------------

## What your face is in: where her toes have been all week, with a dent for each of them.
func _make_insole() -> void:
	const HIGH := 96
	const LONG := 96
	var img := Image.create(HIGH, LONG, true, Image.FORMAT_RGB8)
	var cloud: Image = Maw.speckle().get_image()
	if cloud.is_compressed():
		cloud.decompress()
	var toes := [Vector3(0.24, 0.34, 0.15), Vector3(0.47, 0.27, 0.1), Vector3(0.63, 0.31, 0.09), Vector3(0.76, 0.38, 0.085), Vector3(0.87, 0.47, 0.075), Vector3(0.5, 0.85, 0.36)]
	for y in LONG:
		for x in HIGH:
			var at := Vector2(float(x) / HIGH, float(y) / LONG)
			var n := cloud.get_pixel(x * cloud.get_width() / HIGH, y * cloud.get_height() / LONG).r
			var fine := cloud.get_pixel(x * 5 % cloud.get_width(), y * 5 % cloud.get_height()).r
			var c := Color(0.3, 0.23, 0.17).lerp(Color(0.2, 0.16, 0.09), n) * (0.75 + 0.5 * fine)
			for toe: Vector3 in toes:
				var d := at.distance_to(Vector2(toe.x, toe.y)) / toe.z
				# Black and greasy in the middle, with a pale rim of old salt.
				c = c.lerp(Color(0.055, 0.045, 0.035), (1.0 - smoothstep(0.55, 1.0, d + 0.25 * (n - 0.5))) * 0.9)
				c = c.lerp(Color(0.5, 0.46, 0.34), (1.0 - smoothstep(0.0, 0.12, absf(d - 1.08 + 0.3 * (n - 0.5)))) * 0.55)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var plane := PlaneMesh.new()
	plane.size = Vector2(4.2, 4.6)
	plane.subdivide_width = 14
	plane.subdivide_depth = 14
	# It bends up where the toe of the boot begins.
	var at := plane.get_mesh_arrays()
	var points: PackedVector3Array = at[Mesh.ARRAY_VERTEX]
	for i in points.size():
		var p := points[i]
		points[i].y = 2.6 * pow(maxf(0.0, -p.z - 0.3) / 2.0, 2.0) + 0.25 * pow(absf(p.x) / 2.1, 3.0)
	at[Mesh.ARRAY_VERTEX] = points
	var bent := ArrayMesh.new()
	bent.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, at)
	_tip = Toon.mesh(null, m)
	(_tip as MeshInstance3D).mesh = bent
	_tool = _tip
	_c.add_child(_tip)
	_tip.global_position = _p.head() * Vector3(1, 0, 1) + Vector3(0, _p.global_position.y + 0.06, 0) + _p.facing() * 1.0
	_tip.rotation.y = atan2(-_p.facing().x, -_p.facing().z)


## She has your face in the worst part of it, and all the time in the world.
func _run_burnt(dt: float) -> void:
	var t := _c.time
	_p.squashed = 0.24
	_f.body.look_at_point = _p.global_position
	var part := float(breaths) / BREATHS
	_game.sfx.muffle(0.2)
	if _tip == null:
		_make_insole()
	_p.fx.set_layer("boot", 0.15 + 0.4 * part, Color(0.16, 0.15, 0.03))
	_p.mind.smell = maxf(_p.mind.smell, 0.9)
	if _at(1.5, dt):
		_f.say(Talk.pick("boot rules"), 5.0)
		_game.hint("She counts your breaths. She stops at %d." % BREATHS, 5.0)
	if t < 5.5:
		return
	# Holding it only makes it last longer.
	if _p.mouth_covered:
		if int(t / WAITS) != int((t - dt) / WAITS) and _f.quiet(0.5):
			_f.say(Talk.pick("boot waits"), 3.0)
		return
	_breath += dt
	var long := lerpf(BREATH.x, BREATH.y, part)
	if _breath < long:
		return
	_breath = 0.0
	breaths += 1
	_game.sfx.play("sniff", _p.head(), lerpf(-5.0, 1.0, part), Sfx.vary(1.2, 1.35))
	_p.mind.hurt(lerpf(1.5, 4.5, part))
	_buzz(0.3 + 0.5 * part, 0.2)
	_f.cut_in(str(breaths) + "." + (" " + Talk.pick("boot counts") if breaths % 6 == 0 and breaths < BREATHS else ""), 1.8)
	if breaths % 5 == 3:
		_p.voice.cry("gag")
		_hurt(BodyHealth.Part.STOMACH, 1.5, "her boot")
	if breaths == BREATHS - 4:
		# Something in there gives up.
		_game.sfx.play("crackle", _p.head(), 2.0, 0.7)
		_hurt(BodyHealth.Part.HEAD, 8.0, "her boot")
		_p.senses.nose = Senses.NOSE
		_f.past.note("nose_burnt")
	if breaths >= BREATHS:
		_p.senses.nose = Senses.NOSE
		_p.squashed = INF
		_f.say(Talk.pick("boot done"), 4.0)
		_game.faint("")


# --- In the dark ----------------------------------------------------------

## The window, from where you stand.
func _behind() -> Vector3:
	return ((Kitchen.DOLLHOUSE + Vector3(0, 0, 2.6) - _p.head()) * Vector3(1, 0, 1)).normalized()


func _looks_away() -> float:
	return _behind().angle_to((_p.facing() * Vector3(1, 0, 1)).normalized())


## Right behind your left ear, wherever you hold your head.
func _at_your_ear() -> Vector3:
	return _p.head() + _view() * Vector3(-0.16, 0.0, 0.14)


func _run_alone(dt: float) -> void:
	var t := _c.time
	_f.body.look_at_point = _p.head()
	if _over >= 0.0:
		_over += dt
		_ends_it(dt)
		return
	_p.fx.gloom = 0.86 * smoothstep(1.5, 4.0, t)
	if _at(2.5, dt):
		_f.say(Talk.pick("alone turn"), 4.0)
		_game.hint("Turn your back to the window.\nDon't turn around, and don't walk away.", 6.0)
	if _counts < 0.0:
		if t > 5.0 and _looks_away() > LOOKS_BACK + 0.35:
			_counts = 0.0
			_stood = _p.head()
			_f.whispers = _at_your_ear()
			_f.say(Talk.pick("alone stays"), 4.5)
		elif t > TURN_ROUND + 5.0:
			_caught()
		return
	_counts += dt
	_f.whispers = _at_your_ear()
	# She walks away. You can hear it very well.
	for i in 7:
		if _counts >= 2.0 + 0.8 * i and _counts - dt < 2.0 + 0.8 * i:
			_game.sfx.play("step_tile", _p.head() + _behind() * (4.0 + 3.0 * i), -4.0 - 4.0 * i, 0.9)
	var last := _counts / TWO_MINUTES
	for at: float in WHISPERS:
		if _counts >= at + 4.0 and _counts - dt < at + 4.0:
			_f.cut_in(Talk.pick("alone whispers"), 4.0)
			_buzz(0.15, 0.1)
			_p.mind.hurt(2.0)
	if int(_counts / 9.0) != int((_counts - dt) / 9.0):
		var what: String = ["creak", "lips", "sniff", "cloth"].pick_random()
		_game.sfx.play(what, _at_your_ear() + _behind() * 0.5, lerpf(-14.0, -5.0, last), Sfx.vary(0.8, 1.0))
	_p.fx.set_layer("dark", 0.2 + 0.15 * sin(_counts * 1.3))
	if _looks_away() < LOOKS_BACK or ((_p.head() - _stood) * Vector3(1, 0, 1)).length() > SHIFTS:
		_caught()
	elif _counts >= TWO_MINUTES:
		_over = 0.0
		_f.say(Talk.pick("alone good"), 5.0)


## And there she is. She has not been anywhere else.
func _caught() -> void:
	turned = true
	_over = 0.0
	_f.whispers = Vector3.INF
	_f.body.stare = 1.0
	_p.fx.gloom = 0.0
	_p.fx.set_layer("dark", 0.0)
	_game.sfx.play("slap", _p.head() + _behind(), 3.0, 0.5)
	_game.sfx.play("heart", _p.head(), 2.0, 1.7)
	_buzz(1.0, 0.8)
	_p.mind.hurt(12.0)
	_f.cut_in(Talk.pick("alone caught"), 3.5)


func _ends_it(_dt: float) -> void:
	if not turned:
		_p.fx.gloom = 0.86 * (1.0 - smoothstep(3.0, 5.0, _over))
		_p.fx.set_layer("dark", 0.0)
		if _over > 5.5:
			_c._finish(0.05, -0.3)
		return
	if _over < 4.0:
		return
	_c._finish(-0.3, 0.2)
	if _c.act == "" and _c.place == "dollhouse":
		var due := PAYS.filter(func(a: String) -> bool: return _c._possible(a))
		_c.start(due.pick_random())
