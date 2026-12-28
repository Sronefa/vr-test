class_name UnderSole
extends Owning
## Scenes with her bare sole right in your face, and she knows it. Her foot is the lid of a
## shoebox that sinks with every sound you make; you are the bookmark between her two soles;
## your head is stuck between two of her toes; or a part of you is under the nail of her big
## toe. How her skin bends around you is in sole_press.gd.

const LIST := ["ceiling", "book", "toes", "nail"]
const SAID := {
	"ceiling": ["I found you a box. It only needs a lid.", "In you go. Now, where did I put the lid? Oh. I'm standing on it."],
	"book": ["I want to read a little. You can be my bookmark.", "Come sit with me. Between my feet, where it's warm."],
	"toes": ["There's a gap between my toes. Guess what fits.", "Hold your head still. No, stiller than that."],
	"nail": ["Look at my toenail. Pretty, isn't it? Look closer.", "I should cut that nail. First let's see what it can do."],
}
const NAILS := ["hand", "leg", "neck"]
const NECK := 0.25  # how often she picks your neck by herself
const DARK := Color(0.12, 0.0, 0.02)

# The shoebox, in layout units: half its length and width inside, and how high it is.
const BOX := Vector2(3.0, 1.42)
const BOX_HIGH := 1.55
const COMES := 1.6  # seconds until her foot leaves the floor
const OVER := 4.8  # and until it is the lid
const LID := 1.5  # metres from your eyes to her sole then
const LASTS := 62.0
const LOUD := 1.1  # metres it sinks for the loudest sound there is
const FLAILS := 1.0  # m/s; moving faster than this makes a noise
const RUSTLE := 0.09  # metres a second it sinks for that
const TIRES := 0.004  # and by itself
const TOO_LOW := -0.32  # with her sole that far past your eyes there is no room left for you
const GONE := 3.6  # seconds that takes

# The book.
const PAGES := 7
const PAGE := Vector2(8.5, 5.0)  # seconds between two of them, at first and at last
const SHUT := Vector2(0.28, 0.03)  # metres from your eyes to each sole when she turns a page
const OPEN := 0.75
const SPREAD := 0.2  # radians to either side

# Between her toes.
const DEEP := 0.3  # layout units from the tips of her toes to your eyes
const SQUEEZES := 6
const EACH := 6.5
const SLIDES := Vector2(1.2, 5.0)
const WIDE := 0.24  # metres she spreads them for your head

# The nail.
const PITCH := 1.4  # radians her heel is up: her toe stands on its tip, with the nail to your face
const ROLL := 0.16
const LANDS := 4.2
const THICK := {"hand": Vector2(0.1, 0.02), "leg": Vector2(0.2, 0.05), "neck": Vector2(0.24, 0.1)}  # metres from the floor to her nail, before and after
const BITES := 11.0  # seconds of pressing
const STILL := 0.3  # struggling less than this may save your neck

var press: SolePress
var way := ""
var lid := LID  # metres from your eyes to her sole
var _goal := LID
var _box: Node3D
var _book: Node3D
var _leaf: Node3D
var _t := 0.0
var _on := Vector2.ZERO  # the spot of her sole that comes to your eyes
var _from: Array[Transform3D] = [Transform3D(), Transform3D()]
var _ground := Vector3.ZERO
var _over := -1.0  # when she had enough, or you were done for
var _dying := false
var _count := 0
var _due := 0.0
var _middle := Vector3.ZERO
var _tip := Vector3.ZERO  # what of her toe touches you, in the foot's own metres
var _front := 0.0  # metres her toe reaches past that
var _side := 1  # of you
var _fought := 0.0
var _heard := 0.0  # seconds until she remarks on a sound again


func _init(c: Captivity, game: Node3D) -> void:
	super(c, game)
	press = SolePress.new(_p, _f)
	_p.noise.connect(_on_noise)


func acts() -> Array:
	return LIST


func lines(what: String) -> Array:
	return SAID[what]


func possible(_what: String) -> bool:
	return _f.body.rig != null  # the simple body has boxes for feet


func mock(_dt: float) -> void:
	pass


## What has to stand there before she comes with you.
func set_stage(what: String) -> void:
	if what == "ceiling":
		_build_box()


func start(what: String) -> void:
	_t = 0.0
	_over = -1.0
	_dying = false
	_count = 0
	_fought = 0.0
	_heard = 0.0
	way = _c.asked_for() if what == "nail" else ""
	if what == "nail" and way == "":
		way = "neck" if randf() < NECK else ["hand", "leg"].pick_random()
	for i in 2:
		_from[i] = _now(i)
	_ground = _f.body.ground
	_side = randi() % 2
	if what == "ceiling" and _box == null:
		_build_box()
	if what == "book":
		_build_book()


func clear() -> void:
	if _box != null:
		_box.queue_free()
		_box = null
	if _book != null:
		_book.queue_free()
		_book = null
	press.clear()
	_f.body.knees_out = 0.0
	_f.body.reach_point = null
	_f.body.toe_grip = [0.0, 0.0]
	_p.squashed = INF
	_p.flattened = 0.0
	for h in _p.hands:
		h.trapped = null
	for layer: String in ["sole", "sides", "shadow"]:
		_p.fx.set_layer(layer, 0.0)
	_game.sfx.muffle(0.0)


func run(what: String, dt: float) -> void:
	_t = _c.time
	_heard -= dt
	press.fresh()
	match what:
		"ceiling": _run_ceiling(dt)
		"book": _run_book(dt)
		"toes": _run_toes(dt)
		"nail": _run_nail(dt)
	if _c.act == what:
		press.send()


# --- Moving her feet ------------------------------------------------------

func _now(i: int) -> Transform3D:
	var lay: Basis = _f.body.foot_lay[i] if _f.body.foot_lay[i] != null else Basis(Vector3.UP, _f.body.foot_yaw[i])
	return Transform3D(lay, _f.body.feet[i])


func _put_foot(i: int, at: Transform3D) -> void:
	_f.body.foot_lay[i] = at.basis
	_f.body.feet[i] = at.origin


## Part of the way from where it stood, over an arch `high` metres up.
func _swing(i: int, to: Transform3D, t: float, high := 0.0) -> void:
	var turn := _from[i].basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), smoothstep(0.0, 1.0, t))
	var at := _from[i].origin.lerp(to.origin, smoothstep(0.0, 1.0, t))
	at.y += high * sin(PI * smoothstep(0.0, 1.0, t))
	at.y = maxf(at.y, _f.body.lying_height(i, Basis(turn)) if t > 0.0 and t < 1.0 and high > 0.0 else -INF)
	_put_foot(i, Transform3D(Basis(turn), at))


## Her weight goes along with her right foot, and off it again.
func _lean_on(t: float) -> void:
	var ahead := -Footprint.heel_way(_f.body.yaw)
	_f.body.ground = _ground + (ahead * 0.7 + Vector3.UP.cross(ahead) * 1.3) * Kitchen.K * smoothstep(0.0, 1.0, t)


## Back to where it stood, and her visit is over. True then.
func _step_back(since: float, i := 1) -> bool:
	const TAKES := 1.8
	var t := clampf(since / TAKES, 0.0, 1.0)
	_swing(i, Transform3D(Basis(Vector3.UP, _f.body.yaw), _home), t, 1.4 * Kitchen.K)
	_lean_on(1.0 - t)
	return since > TAKES + 0.2


var _home := Vector3.ZERO  # where her right foot stood before


## You on your back where you are, and still able to breathe, gag and cover your mouth.
func _lie(feet: Vector3) -> void:
	_c._hold()
	_p.lie_back(feet)
	_p.active = true


func _buzz(hard: float, seconds: float) -> void:
	for h in _p.hands:
		h.buzz(hard, seconds)


## Something of you gives a little.
func _creak(hard: float) -> void:
	_game.sfx.play("skull", _p.head(), lerpf(-10.0, 0.0, hard), randf_range(0.85, 1.1))
	_buzz(0.3 + 0.7 * hard, 0.3)


## Hurts, but this is not what kills you.
func _hurt(part: int, amount: float, source: String) -> void:
	_p.health.damage(part, minf(amount, _p.health.hp[part] - 6.0), source)


# --- The ceiling ----------------------------------------------------------

func _build_box() -> void:
	if _box != null:
		_box.queue_free()
	var k := Kitchen.K
	_box = Node3D.new()
	_box.position = Captivity.LAY * k + Vector3(-0.35 * k, 0, 0)
	_c.add_child(_box)
	var card := Toon.room(Toon.Kind.PAPER, Color("d8a878"), Color("c08d5d"), 0.6)
	var pale := Toon.room(Toon.Kind.PAPER, Color("f0e4d4"))
	var low := Toon.bevel(Vector3(BOX.x * 2.0 + 0.24, 0.05, BOX.y * 2.0 + 0.24) * k, pale, 0.02 * k)
	low.position.y = 0.025 * k
	_box.add_child(low)
	for s: float in [-1.0, 1.0]:
		var long := Toon.bevel(Vector3(BOX.x * 2.0 + 0.24, BOX_HIGH, 0.12) * k, card, 0.03 * k)
		long.position = Vector3(0, BOX_HIGH / 2.0, s * (BOX.y + 0.06)) * k
		_box.add_child(long)
		var short := Toon.bevel(Vector3(0.12, BOX_HIGH, BOX.y * 2.0) * k, card, 0.03 * k)
		short.position = Vector3(s * (BOX.x + 0.06), BOX_HIGH / 2.0, 0) * k
		_box.add_child(short)
	# Crumpled tissue paper in the corners, as it came from the shop.
	var tissue := Toon.room(Toon.Kind.CLOTH, Color("f7f3ff"))
	for i in 7:
		var x := (-1.0 if i % 2 == 0 else 1.0) * randf_range(BOX.x - 0.5, BOX.x - 0.2)
		var ball := Toon.ball(randf_range(0.1, 0.2) * k, tissue)
		ball.scale = Vector3(1.3, 0.5, 1.0)
		ball.position = Vector3(x, 0.07, randf_range(-1.0, 1.0) * (BOX.y - 0.25)) * k
		_box.add_child(ball)


## Whatever you let out up there she hears, and answers with her foot.
func _on_noise(_pos: Vector3, loudness: float) -> void:
	if _c.act == "ceiling" and _t > OVER and _over < 0.0:
		_sink(loudness * LOUD)


func _sink(by: float) -> void:
	_goal = maxf(TOO_LOW - 0.1, _goal - by)
	if by > 0.03 and _heard <= 0.0 and _f.quiet(1.0):
		_heard = randf_range(6.0, 10.0)
		_f.say(Talk.pick("ceiling heard"), 3.0)


func _run_ceiling(dt: float) -> void:
	var yaw := _f.body.yaw
	var lay := Basis(Vector3.UP, yaw)
	if _t - dt <= 0.0:
		_home = _f.body.feet[1]
		_goal = LID
		lid = LID + 0.9
		_on = SolePress.spot(1, 0.6)
		_lie(Footprint.heel_way(yaw))
	_f.body.look_at_point = _p.head()
	if _dying:
		_give_way(dt)
		return
	if _over >= 0.0:
		_p.squashed = INF
		if _t - dt <= _over:
			_from[1] = _now(1)
		press.spare_you(Vector3.UP)
		if _step_back(_t - _over):
			_c._finish(-0.35, -0.35)
		return
	# Up out of the way first, then over the edge of the box, then down to be the lid.
	var over := smoothstep(COMES, OVER - 1.0, _t)
	lid = lerpf(lid, _goal, minf(1.0, dt * 1.4)) if _t > OVER else LID + 0.9 * (1.0 - smoothstep(OVER - 1.4, OVER, _t))
	var skin := _eyes_at() + Vector3.UP * lid
	var there := Transform3D(lay, SolePress.over(1, lay, _on, skin, 0.0))
	if _t < OVER:
		var high := BOX_HIGH * Kitchen.K + 0.6
		var up := smoothstep(COMES - 1.0, COMES + 0.4, _t)
		var at := _from[1].origin.lerp(there.origin, over)
		at.y = lerpf(lerpf(_from[1].origin.y, high, up), there.origin.y, smoothstep(OVER - 1.8, OVER, _t))
		_put_foot(1, Transform3D(lay, at))
	else:
		_put_foot(1, there)
	_lean_on(over)
	_f.body.toe_grip[1] = 0.25 + 0.25 * sin(_t * 1.1)
	if lid < 1.0:
		press.spare_you(Vector3.UP)
	var close := 1.0 - smoothstep(0.1, 1.2, lid)
	_p.squashed = lerpf(Player.PRONE_RANGE.y, 0.27, 1.0 - smoothstep(-0.05, 0.3, lid))
	_p.fx.set_layer("shadow", 0.3 * over + 0.2 * close)
	_game.sfx.muffle(0.35 * over + 0.4 * close)
	if _t < OVER:
		return
	if _t - dt < OVER:
		_f.say(Talk.pick("ceiling lid"), 4.5)
		_game.hint("Every sound brings it lower.\nA hand over your mouth muffles you.", 6.0)
	var fast := _p.hand_speed()
	_goal -= dt * (TIRES + RUSTLE * smoothstep(FLAILS, FLAILS * 2.5, fast))
	if int(_t / 0.4) != int((_t - dt) / 0.4) and fast > FLAILS * 1.4:
		_sink(0.0)
		_game.sfx.play("rustle", _p.head(), -8.0, 1.1)
	if lid < 0.12:
		# Her weight is on you now.
		_due -= dt * (1.0 + 2.0 * (1.0 - smoothstep(TOO_LOW, 0.1, lid)))
		if _due <= 0.0:
			_due = 2.2
			var hard := 1.0 - smoothstep(TOO_LOW, 0.12, lid)
			_creak(hard)
			_hurt(BodyHealth.Part.THORAX, 2.0 + 6.0 * hard, "her sole, as a lid")
			_hurt(BodyHealth.Part.HEAD, 1.0 + 3.0 * hard, "her sole, as a lid")
			_p.marks.smear("dirt", minf(1.0, _p.marks.dirt + 0.12 * _f.dirt))
	if lid < TOO_LOW:
		_dying = true
		_over = _t
		_f.say(Talk.pick("ceiling end"), 4.0)
		_game.sfx.play("crush_slow", _p.head(), 4.0)
	elif _t > LASTS:
		_over = _t
		_f.past.note("quiet_in_box")
		_f.say(Talk.pick("ceiling quiet"), 4.5)


## Where your eyes are, or would be if you didn't lift your head.
func _eyes_at() -> Vector3:
	return _p.camera.global_position


## The rest of her weight, without any hurry.
func _give_way(dt: float) -> void:
	var t := clampf((_t - _over) / GONE, 0.0, 1.0)
	var sinks := t * t * (3.0 - 2.0 * t)
	var lay := Basis(Vector3.UP, _f.body.yaw)
	var head := _eyes_at()
	_f.body.smug = 1.0
	_p.flattened = sinks
	_p.squashed = lerpf(0.27, 0.2, sinks)
	var at := SolePress.over(1, lay, _on, head + Vector3.UP * lerpf(lid, -0.42, sinks), 0.0)
	at.y = maxf(at.y, 0.03)
	_put_foot(1, Transform3D(lay, at))
	press.spare_you(Vector3.UP, 0.9, lerpf(SolePress.EYES, 0.1, sinks), false)
	_p.fx.set_layer("sole", 0.7 * sinks, Color(0.35, 0.0, 0.03))
	_buzz(0.4 + 0.6 * sinks, 0.05)
	var parts := Trample.ONE_BY_ONE
	var n := int(t * parts.size())
	if n < parts.size() and n != int(clampf((_t - dt - _over) / GONE, 0.0, 1.0) * parts.size()):
		_p.health.damage(parts[n], 999.0 if n < 4 else 8.0, "her sole, as a lid")
		_game.sfx.play("bone", _p.head(), 0.0, randf_range(0.8, 1.0))
	if t >= 1.0 and not _p.health.dead:
		_f.bloody(1, _p.under_middle(), 0.6)
		_p.health.damage(BodyHealth.Part.THORAX, 999.0, "her sole, as a lid")


# --- The book -------------------------------------------------------------

## A foot on its outer edge with the sole to the other one, like the covers of a book. `far` is
## how many metres it is from the middle, `open` how far the toes have fallen apart.
func page(i: int, far: float, open: float, middle: Vector3) -> Transform3D:
	var out := 1.0 if i == 1 else -1.0
	var lay := Basis(Vector3.UP, -out * open) * (Basis(Vector3.DOWN, Vector3.BACK, Vector3.LEFT) if i == 1 else Basis(Vector3.UP, Vector3.FORWARD, Vector3.LEFT))
	var on := SolePress.spot(i, 0.7)
	# No deeper than where her skin would meet a flat floor, so that the soles never cross.
	var at := middle + lay.y * far - lay * Vector3(on.x, 0, on.y) * Kitchen.K
	at.y = _f.body.lying_height(i, lay) + 0.02
	return Transform3D(lay, at)


## How she holds them when she sits down with you: open wide.
func shown(i: int) -> Transform3D:
	return page(i, 1.6, 0.5, Visit.by_foot() + Vector3(0, Player.EYES, 0))


func _build_book() -> void:
	if _book != null:
		_book.queue_free()
	var k := Kitchen.K
	_book = Node3D.new()
	_c.add_child(_book)
	var cover := Toon.room(Toon.Kind.PAPER, Color("e0567f"))
	var paper := Toon.room(Toon.Kind.PAPER, Color("fff8ec"), Color("d8cfe0"), 0.35)
	for s: float in [-1.0, 1.0]:
		var half := Node3D.new()
		half.rotation.y = -s * 0.32
		_book.add_child(half)
		for sheet: Array in [[cover, 0.0, 0.05], [paper, -0.05, 0.07]]:
			var m := Toon.bevel(Vector3(2.5, 3.5, sheet[2]) * k, sheet[0], 0.02 * k)
			m.position = Vector3(s * 1.27, 0, -sheet[1]) * k
			half.add_child(m)
	_leaf = Node3D.new()
	_book.add_child(_leaf)
	var leaf := Toon.bevel(Vector3(2.35, 3.35, 0.02) * k, paper, 0.005 * k)
	leaf.position = Vector3(1.2, 0, 0.13) * k
	_leaf.add_child(leaf)


## In front of her chest, tilted up to her face, with her thumb at the edge of a page.
func _hold_book(turned: float) -> void:
	var body := _f.body
	var ahead := _f._forward()
	var right := ahead.cross(Vector3.UP)
	var eye := body.eye()
	var at := eye * Vector3(1, 0, 1) + ahead * 4.6 * Kitchen.K + Vector3(0, eye.y - 3.4 * Kitchen.K, 0)
	var to_her := (eye - at).normalized()
	_book.global_transform = Transform3D(Basis(right, to_her.cross(right).normalized(), to_her), at)
	_leaf.rotation.y = -lerpf(-0.3, PI + 0.3, turned)
	_leaf.visible = turned > 0.0 and turned < 1.0
	body.look_at_point = at + right * lerpf(1.0, -1.0, fmod(_t, 4.0) / 4.0) * Kitchen.K
	var edge := at + right * (2.6 - 4.6 * sin(PI * minf(turned, 0.5))) * Kitchen.K - Vector3(0, 1.0, 0) * Kitchen.K
	body.reach_point = edge


func _run_book(dt: float) -> void:
	const BEGINS := 2.0
	if _t - dt <= 0.0:
		_p.active = false
		_p.velocity = Vector3.ZERO
		_p.wrapped_in = "hand"
		_middle = _p.head()
		_due = BEGINS + 4.0
		_count = 0
		_c._clear_walls()
	_f.body.knees_out = smoothstep(0.0, 1.5, _t)
	if _over >= 0.0:
		var t := smoothstep(0.0, 1.6, _t - _over)
		for i in 2:
			var from := page(i, OPEN, SPREAD, _middle)
			_put_foot(i, Transform3D(from.basis, from.origin.lerp(shown(i).origin, t)))
			_put_foot(i, shown(i) if t >= 1.0 else _now(i))
		_f.body.knees_out = 1.0 - t
		_f.body.look_at_point = _p.head()
		_f.body.reach_point = null
		_book.visible = t < 0.2
		_guard_page(OPEN)
		if t >= 1.0:
			_p.wrapped_in = ""
			_p.active = true
			_c._finish(-0.35, -0.1)
		return
	# Turning a page takes both hands and both feet.
	var since := _t - _due
	var hard := clampf(float(_count) / (PAGES - 1), 0.0, 1.0)
	var holds := lerpf(1.1, 2.2, hard)
	var shut := smoothstep(0.0, 0.8, since) * (1.0 - smoothstep(0.8 + holds, 1.7 + holds, since))
	var breath := 0.05 * sin(_t * 1.3)
	var rest := lerpf(OPEN, 0.5, hard) + breath
	var comes := smoothstep(0.0, BEGINS, _t)
	var far := lerpf(lerpf(1.6, rest, comes), lerpf(SHUT.x, SHUT.y, hard), shut)
	for i in 2:
		_put_foot(i, page(i, far, lerpf(0.5, SPREAD, comes) * (1.0 - 0.9 * shut), _middle))
	_f.body.toe_grip = [0.4 * shut, 0.4 * shut]
	_guard_page(far)
	_hold_book(clampf((since - 0.4) / (holds + 0.6), 0.0, 1.0) if since > 0.0 else 0.0)
	_p.fx.set_layer("sides", 0.3 * shut * hard + 0.15 * shut, DARK)
	_game.sfx.muffle(0.7 * shut)
	if _t - dt < BEGINS + 0.5 and _t >= BEGINS + 0.5:
		_f.say(Talk.pick("book opens"), 4.0)
	if since < 0.0:
		return
	if since - dt < 0.0:
		_game.sfx.play("rustle", _book.global_position, 3.0, 0.8)
	if since >= 0.75 and since - dt < 0.75:
		_game.sfx.play("squelch", _p.head(), -8.0, 0.7)
		_p.marks.smear("dirt", minf(1.0, _p.marks.dirt + 0.12 * _f.dirt))
	if int(since / 0.7) != int((since - dt) / 0.7) and shut > 0.9:
		_creak(0.25 + 0.75 * hard)
		_hurt(BodyHealth.Part.THORAX, lerpf(2.0, 7.0, hard), "between her soles")
		_hurt(BodyHealth.Part.L_ARM + randi() % 2, lerpf(1.0, 6.0, hard), "between her soles")
	if since > holds + 1.7:
		_count += 1
		_due = _t + lerpf(PAGE.x, PAGE.y, hard)
		if _count >= PAGES:
			_over = _t
			_f.say(Talk.pick("book ends"), 4.5)
		elif _f.quiet(1.0) and _count % 2 == 0:
			_f.say(Talk.pick("book reads"), 4.0)


## Each sole gives way to its own side.
func _guard_page(far: float) -> void:
	if far > 0.6:
		return
	var parts := _p.body_points()
	var there := [[_p.camera.global_position, SolePress.EYES], [(parts[BodyHealth.Part.THORAX] as PackedVector3Array)[1], SolePress.BODY],
		[(parts[BodyHealth.Part.STOMACH] as PackedVector3Array)[-1], SolePress.BODY]]
	for spot: Array in there:
		for to: Vector3 in [Vector3.BACK, Vector3.FORWARD]:
			press.spare(spot[0], spot[1], to, ((spot[0] as Vector3) - _middle).dot(to))
	for h in _p.hands:
		var off := (h.global_position - _middle).dot(Vector3.BACK)
		var to := Vector3.BACK * (1.0 if off >= 0.0 else -1.0)
		press.spare(h.global_position, SolePress.HAND, to, absf(off))


# --- Between her toes -----------------------------------------------------

## Between her big toe and the next one, `deep` layout units from their tips.
static func gap(i: int, deep: float) -> Vector2:
	var sole: Footprint.Sole = Footprint.soles[i]
	if sole == null:
		return Vector2.ZERO
	var big := -1.0 if i == 1 else 1.0
	# The cleft is where her skin is highest, not too near the edge.
	var z := sole.origin.y + deep
	var row := sole.across(z)
	var best := 0.0
	var most := -INF
	for n in 17:
		var x := lerpf(row.x, row.y, 0.5 + big * lerpf(0.02, 0.3, n / 16.0))
		var high := 0.0
		for back in 3:
			var low := sole.under(x, z + 0.08 * back)
			high += 0.6 if low == INF else minf(low, 0.6)
		if high > most:
			most = high
			best = x
	return Vector2(best, z)


func _run_toes(dt: float) -> void:
	var yaw := _f.body.yaw
	var lay := Basis(Vector3.UP, yaw)
	if _t - dt <= 0.0:
		_home = _f.body.feet[1]
		_on = gap(1, DEEP)
		_lie(-Footprint.heel_way(yaw))  # your head to her
		_middle = _p.head()
	_f.body.look_at_point = _p.head()
	var across := lay.x
	var ends := SLIDES.y + SQUEEZES * EACH
	if _over < 0.0:
		_middle = _middle.lerp(_p.head(), minf(1.0, dt * 4.0))
	var there := _middle * Vector3(1, 0, 1) - lay * Vector3(_on.x, 0, _on.y) * Kitchen.K
	var t := smoothstep(SLIDES.x, SLIDES.y, _t)
	if _over >= 0.0:
		t = 1.0 - smoothstep(0.6, 2.6, _t - _over)
	# Along the floor, toes first, and around your head.
	var at := _home.lerp(there, t)
	at.y = 0.25 * Kitchen.K * sin(PI * t)
	_put_foot(1, Transform3D(lay, at))
	_lean_on(t)
	var n := clampi(int((_t - SLIDES.y) / EACH), 0, SQUEEZES - 1)
	var part := clampf((_t - SLIDES.y) / EACH - n, 0.0, 1.0)
	var hard := float(n + 1) / SQUEEZES
	var bite := smoothstep(0.1, 0.4, part) * (1.0 - smoothstep(0.75, 1.0, part)) if _t > SLIDES.y and _over < 0.0 else 0.0
	var much := lerpf(-WIDE, 0.05, smoothstep(SLIDES.y - 0.6, SLIDES.y + 0.6, _t)) + 0.4 * bite * hard
	if _over >= 0.0:
		much = lerpf(0.05, -WIDE, smoothstep(0.0, 0.6, _t - _over))
	if t > 0.4:
		var eyes := _p.camera.global_position
		press.pinch(eyes, much, across, 1.5)
		for to: float in [1.0, -1.0]:
			press.spare(eyes, lerpf(0.17, 0.12, bite * hard), across * to, 0.0)
			press.spare(eyes + Vector3(0, -0.12, 0) - Footprint.heel_way(yaw) * 0.3, SolePress.BODY, across * to, 0.0)
	var closed := smoothstep(SLIDES.y - 0.8, SLIDES.y + 0.4, _t) * t
	_p.fx.set_layer("sides", closed * lerpf(0.12, 0.45, bite * hard), DARK)
	_p.fx.set_layer("shadow", 0.3 * closed)
	_game.sfx.muffle(closed * lerpf(0.6, 0.92, bite * hard))
	if _over >= 0.0:
		if _t - _over > 3.0:
			_put_foot(1, Transform3D(lay, _home))
			_c._finish(-0.35, -0.2)
		return
	if _t >= SLIDES.y and _t - dt < SLIDES.y:
		_f.say(Talk.pick("toes in"), 4.0)
		_game.sfx.play("squelch", _p.head(), -4.0, 0.8)
		_p.marks.smear("dirt", minf(1.0, _p.marks.dirt + 0.2 * _f.dirt))
	if bite > 0.6 and int(_t / 0.8) != int((_t - dt) / 0.8):
		_creak(hard)
		_hurt(BodyHealth.Part.HEAD, lerpf(0.4, 1.4, hard), "between her toes")
	if n > 0 and part * EACH < dt and _f.quiet(0.5):
		_f.say(Talk.pick("toes wriggle" if _c._struggle > 0.35 else "toes squeeze"), 3.5)
	if _t > ends:
		_over = _t
		_p.mind.hurt(8.0)
		_f.say(Talk.pick("toes out"), 4.0)


# --- Under the nail -------------------------------------------------------

## The part of her big toe that comes down first, with the foot turned like that, in metres.
func _toe_tip(lay: Basis) -> Vector3:
	var flat := Basis(Vector3.UP, _f.body.yaw).inverse() * lay
	var cleft := gap(1, DEEP).x
	var best := Vector3.ZERO
	var low := INF
	for p in _f.body.foot_skin[1]:
		if p.x < cleft and p.z < 0.0:
			var y := (flat * p).y
			if y < low:
				low = y
				best = p
	# And how far the toe reaches past that at the height of your face.
	_front = 0.0
	for p in _f.body.foot_skin[1]:
		if p.x < cleft and p.z < 0.0:
			var from := (flat * (p - best)) * Kitchen.K
			if from.y < 1.0 and absf(from.x) < 0.6:
				_front = maxf(_front, -from.z)
	return best * Kitchen.K


func _limb() -> int:
	return {"hand": BodyHealth.Part.L_ARM + _side, "leg": BodyHealth.Part.L_LEG + _side, "neck": BodyHealth.Part.HEAD}[way]


## Where the nail goes.
func _under_nail() -> Vector3:
	var parts := _p.body_points()
	match way:
		"hand": return _middle
		"leg":
			var leg: PackedVector3Array = parts[_limb()]
			return leg[1].lerp(leg[2], 0.7)
	return _p.head() - _p.prone_dir * maxf(0.27, _front - 0.05)


func _run_nail(dt: float) -> void:
	const UP := 1.0
	var yaw := _f.body.yaw
	var lay := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, ROLL) * Basis(Vector3.RIGHT, -PITCH)
	var ahead := -Footprint.heel_way(yaw)
	if _t - dt <= 0.0:
		_home = _f.body.feet[1]
		_c._hold()
		if way == "hand":
			_p.prone_dir = -ahead  # on your belly, your hands in front of her
			_p._set_prone(true, -ahead)
			_middle = _p.head() * Vector3(1, 0, 1) - ahead * 0.62 + Vector3.UP.cross(-ahead) * (0.16 if _side == 0 else -0.16)
			_middle.y = _p.global_position.y + 0.05
		else:
			_p.lie_back(-ahead)
		_p.active = true
		_tip = _toe_tip(lay)
	_f.body.look_at_point = _p.head()
	if way == "hand":
		_p.hands[_side].trapped = _middle
	_fought = lerpf(_fought, clampf(_p.hand_speed() / 2.0, 0.0, 1.0), minf(1.0, dt * 0.8))
	var pressing := clampf((_t - LANDS) / BITES, 0.0, 1.0)
	var twist := 0.07 * sin(_t * 2.3) * smoothstep(0.15, 0.4, pressing)
	var turned := Basis(Vector3.UP, twist) * lay
	var thick: Vector2 = THICK[way]
	var there := _under_nail()
	there.y = _p.global_position.y + lerpf(thick.x, thick.y, smoothstep(0.0, 1.0, pressing))
	var goal := Transform3D(turned, there - turned * _tip)
	var away := -ahead  # not up, or her toe would be bent off you again
	if _t > UP + 1.0:
		press.spare(_p.camera.global_position, SolePress.EYES, away, 0.9)
		for h in _p.hands:
			if h.trapped == null:
				press.spare(h.global_position, SolePress.HAND, away, 0.4)
	if _over >= 0.0:
		if _t - dt <= _over:
			_from[1] = _now(1)
		if _step_back(_t - _over):
			_c._finish(-0.4, -0.35)
		return
	var t := clampf((_t - UP) / (LANDS - UP), 0.0, 1.0)
	if t < 1.0:
		_swing(1, goal, t, 1.1 * Kitchen.K)
	else:
		_put_foot(1, goal)
	_lean_on(t)
	if t < 1.0:
		return
	var limb := _limb()
	if _t - dt < LANDS:
		_f.say(Talk.pick("nail " + way), 4.0)
		_game.sfx.play("slap", there, -6.0, 0.6)
	_p.fx.set_layer("sole", (0.75 if way == "neck" else 0.35) * pressing * (0.85 + 0.15 * sin(_t * 7.0)), Color(0.3, 0.0, 0.03))
	if way == "neck":
		_game.sfx.muffle(0.8 * pressing)
		_p.air = minf(_p.air, Player.AIR * (1.0 - pressing))
	if int(_t / 0.9) != int((_t - dt) / 0.9):
		_game.sfx.play("grind", there, lerpf(-10.0, -2.0, pressing), 1.1 - 0.3 * pressing)
		_buzz(0.3 + 0.6 * pressing, 0.4)
		_hurt(BodyHealth.Part.THORAX if way == "neck" else limb, lerpf(1.0, 5.0, pressing), "her toenail")
	if pressing >= 0.62 and _count == 0:
		# Something in there snaps.
		_count = 1
		_game.sfx.play("bone", there, 2.0, 0.9)
		_buzz(1.0, 0.9)
		if way != "neck":
			_p.health.break_bone(limb)
			_hurt(limb, 14.0, "her toenail")
			_p.mind.hurt(8.0)
			_f.say(Talk.pick("nail snap"), 3.5)
	if pressing < 1.0:
		return
	if way == "neck" and _fought > STILL:
		_game.sfx.play("crush", _p.head(), 2.0, 0.85)
		_f.bloody(1, there * Vector3(1, 0, 1), 0.4)
		_p.health.damage(BodyHealth.Part.HEAD, 999.0, "her toenail, on your neck")
		return
	_over = _t
	_f.bloody(1, there * Vector3(1, 0, 1), 0.2)
	_f.say(Talk.pick("nail lets go"), 4.0)
