class_name Teasing
extends Owning
## More ways for her to show you what is under her: a foot that hangs over you and may come
## down, toes that push you over and stay on you, and you in her hand as the cloth for her
## soles. The other way, two soles you must not look at, is in Captivity.

const WAYS := ["hover", "nudge", "rag"]
const SAID := {
	"hover": ["Stay right there. Don't move. Don't look up.", "Let's see how brave you are down there."],
	"nudge": ["You're in my way, speck.", "Oh? What's this, in front of my toes?"],
	"rag": ["My feet are filthy. And I have a rag right here.", "Come here, you. I need something small and soft."],
}
const FAR := 1.5  # layout units you may go before her foot comes after you
const LOW := 0.4  # metres between your head and her sole, at the lowest
const FALLS := 12.0  # seconds until she lets it drop, almost
const HOVERS := 17.0
const NUDGES := 3
const PUSH := 0.9  # metres you slide each time
const OVER_YOU := 0.75  # metres further up you than a foot that crushes
const ON_YOU := 7.0  # seconds under her toes
const STROKES := 8.0  # seconds along her sole

var _home := Vector3.ZERO  # where you were when it began
var _foot_home := Vector3.ZERO
var _ground := Vector3.ZERO
var _caught := -1.0
var _was := Vector3.ZERO
var _down := 0.0


func acts() -> Array:
	return WAYS


func lines(what: String) -> Array:
	return SAID[what]


func possible(what: String) -> bool:
	return what != "rag" or _f.dirt > 0.15


func start(what: String) -> void:
	_step = 0
	_caught = -1.0
	_down = 0.0
	_home = _p.global_position
	_foot_home = _f.body.feet[1]
	if what != "rag" and Captivity.hurry:
		_f.stage(_home * Vector3(1, 0, 1) - Vector3(InHand.APART, 0, 0) * Kitchen.K, _home, 0.0)
		_f.body.yaw = Visit.FACING
		for i in 2:
			_f.body.foot_yaw[i] = Visit.FACING
			_f.body.feet[i] = _f._foot_home(i)
		_foot_home = _f.body.feet[1]
	_ground = _f.body.ground
	if what != "rag":
		_f.body.foot_yaw[1] = _f.body.yaw


func mock(_dt: float) -> void:
	pass


func clear() -> void:
	super()
	_f.body.toe_grip = [0.0, 0.0]
	_p.fx.set_layer("shadow", 0.0)
	_game.sfx.muffle(0.0)


func run(what: String, dt: float) -> void:
	match what:
		"hover": _run_hover(dt)
		"nudge": _run_nudge(dt)
		"rag": _run_rag(dt)


## Straight up at her sole, or near enough.
func watched() -> bool:
	if _c.act != "hover" or _caught >= 0.0 or _c.time < 3.5 or _c.eyes_covered():
		return false
	return (-_p.camera.global_basis.z).angle_to(_p.head().direction_to(_f.body.feet[1])) < 0.75


## Out over you with her foot, and it follows you. It never touches the floor on the way.
func _foot_to(at: Vector3, dt: float, pace := 7.0) -> float:
	var foot := _f.body.feet[1]
	var gap := (at - foot) * Vector3(1, 0, 1)
	# First up, then across.
	if gap.length() > 1.5 * Kitchen.K:
		at.y = maxf(at.y, 1.6 * Kitchen.K)
	_f.body.feet[1] = foot.move_toward(at, minf(pace * Kitchen.K, 0.8 + foot.distance_to(at) * 4.0) * dt)
	return gap.length()


func _put_back(dt: float) -> bool:
	_f.body.foot_lay[1] = null
	_f.body.toe_grip[1] = 0.0
	_foot_to(_foot_home, dt)
	return _f.body.feet[1].distance_to(_foot_home) < 0.15


# --- Over you -------------------------------------------------------------

## It hangs over you and comes lower every time. Stay under it, and keep your eyes down.
func _run_hover(dt: float) -> void:
	var t := _c.time
	if t < 2.5:
		return
	_f.body.look_at_point = _p.head()
	if _caught >= 0.0:
		_pay(dt)
		return
	if t > HOVERS:
		if _step == 4:
			_step = 5
			_f.say("Good little speck. You shook so nicely." if _p.mind.share() > 0.3 else "Aww. Are you still in there?", 3.5)
		_p.fx.set_layer("shadow", 0.0)
		if _put_back(dt) or t > HOVERS + 5.0:
			_c._finish(-0.35, -0.15)
		return
	var yaw: float = _f.body.foot_yaw[1]
	var floor_at := _p.global_position * Vector3(1, 0, 1)
	var least := _p.head().y + LOW
	# Down, up, further down, up, and then all at once.
	var high := lerpf(5.0, 1.4, smoothstep(3.0, 6.0, t)) + 1.6 * smoothstep(6.5, 8.0, t) - 2.4 * smoothstep(8.3, 10.5, t) + 4.0 * smoothstep(11.0, FALLS - 0.1, t)
	if t > FALLS:
		high = lerpf(4.6, 0.0, minf(1.0, pow((t - FALLS) / 0.35, 2.0))) + 1.2 * smoothstep(FALLS + 1.6, HOVERS, t)
	var over := Footprint.landing(floor_at, yaw) + Vector3(0, least + maxf(0.0, high), 0)
	var off := _foot_to(over, dt, 9.0)
	if t > FALLS and off < 1.0:
		_f.body.feet[1].y = over.y
	_f.body.toe_grip[1] = 0.5 + 0.5 * sin(t * 2.2)
	var near := smoothstep(6.0, 0.5, _f.body.feet[1].y - least) * smoothstep(3.0, 0.5, off)
	_p.fx.set_layer("shadow", 0.42 * near)
	_game.sfx.muffle(0.4 * near)
	_c._be_drawn_in(dt)
	if _step == 0 and t > 3.0:
		_step = 1
		_game.hint("Stay where you are, and keep your eyes down.", 4.0)
	elif _step == 1 and t > 6.6:
		_step = 2
		_f.say("Can you feel how warm it is?", 3.0)
	elif _step == 2 and t >= FALLS + 0.3:
		_step = 3
		_game.sfx.play("slap", _p.head(), 2.0, 0.55)
		_game.sfx.play("heart", _p.head(), 0.0, 1.5)
		_p.mind.hurt(6.0)
		for h in _p.hands:
			h.buzz(1.0, 0.7)
	elif _step == 3 and t > FALLS + 1.2:
		_step = 4
		_f.say("Hahaha! Your face!", 3.0)
	if (_p.global_position - _home).length() > FAR * Kitchen.K and t > 3.0:
		_caught = 0.0
		_f.say("I said don't move.", 3.0)


## You ran. It is faster than you.
func _pay(dt: float) -> void:
	var yaw: float = _f.body.foot_yaw[1]
	if _caught == 0.0:
		var over := Footprint.landing(_p.global_position * Vector3(1, 0, 1), yaw) + Vector3(0, _p.head().y + 0.8, 0)
		if _foot_to(over, dt, 11.0) > 0.7:
			return
		_c._hold()
		_c._on_you = true
	_caught += dt
	var press := smoothstep(0.4, 1.6, _caught) * (1.0 - smoothstep(5.2, 6.0, _caught))
	_c._foot_down(lerpf(2.4, 0.42, press))
	_p.fx.set_layer("shadow", 0.4 * press)
	_game.sfx.muffle(0.7 * press)
	if _caught > 1.6 and _caught < 5.2 and int(_caught) != int(_caught - dt):
		_p.health.damage(BodyHealth.Part.L_ARM + randi() % 4, 4.0, "her foot, for running")
		_p.marks.smear("dirt", minf(1.0, _p.marks.dirt + 0.12 * _f.dirt))
		_game.sfx.play("crack", _p.head(), -12.0, 0.9)
		for h in _p.hands:
			h.buzz(1.0, 0.5)
	if _caught > 6.0 and _put_back(dt) or _caught > 11.0:
		_c._finish(-0.2, 0.05)


# --- Under her toes -------------------------------------------------------

## Flat in front of you, and it doesn't stop there. Three pushes, and you are under it.
func _run_nudge(dt: float) -> void:
	const FIRST := 5.0
	const EACH := 1.9
	const OVER := FIRST + EACH * NUDGES
	var t := _c.time
	if t < 2.5:
		return
	_f.body.look_at_point = _p.head()
	var yaw: float = _f.body.foot_yaw[1]
	var ahead := Footprint.heel_way(yaw) * -1.0
	var toes := Footprint.HALF.y + 0.25
	# Her weight comes with her foot.
	_f.body.ground = _ground + ahead * 1.5 * smoothstep(2.5, 3.8, t) * (1.0 - smoothstep(5.0 + ON_YOU, 7.6 + ON_YOU, t - OVER))
	if t < OVER:
		if t < FIRST:
			var before := _p.global_position * Vector3(1, 0, 1) - ahead * (toes + 0.9)
			_foot_to(before, dt)
			_was = _f.body.feet[1]
			return
		var n := int((t - FIRST) / EACH)
		var part := fmod(t - FIRST, EACH) / EACH
		if _step <= n:
			_step = n + 1
			_was = _f.body.feet[1] * Vector3(1, 0, 1)
			_down = 0.0
			if n == 1:
				_f.say("Move. Or don't.", 2.5)
		# Toes up a little, against you, and on.
		var go := (0.9 if n == 0 else 0.45) + PUSH
		var to := _was + ahead * go * smoothstep(0.1, 0.7, part)
		var step := (to - _f.body.feet[1]) * Vector3(1, 0, 1)
		step = step.limit_length(8.0 * Kitchen.K * dt)
		var at := _f.body.feet[1] * Vector3(1, 0, 1) + step
		_pitch(0.05 * sin(minf(1.0, part / 0.7) * PI), at)
		var gap := (_p.global_position - at).dot(ahead) - toes
		if gap < 0.3 and part < 0.8:
			var by := ahead * minf(0.3 - gap, 0.12)
			_p.move_and_collide(by)
			if _down == 0.0:
				_down = 1.0
				_game.sfx.play("thud", _p.global_position, -4.0, 1.5)
				_p.health.damage(BodyHealth.Part.L_LEG + randi() % 2, 1.5, "her toes, in your stomach")
				for h in _p.hands:
					h.buzz(0.8, 0.25)
		return
	if t - dt < OVER:
		_c._hold()
		_p.lie_back(-ahead)
		_was = _f.body.feet[1] * Vector3(1, 0, 1)
		_f.say("There. Under my toes. Where you belong.", 4.0)
	var since := t - OVER
	# Up on her heel, forward over you, and down.
	var up := smoothstep(0.0, 1.2, since) * (1.0 - smoothstep(2.4, 4.0, since))
	var on := smoothstep(3.0, 4.0, since)
	var off := smoothstep(4.0 + ON_YOU, 5.2 + ON_YOU, since)
	var back := smoothstep(5.0 + ON_YOU, 7.6 + ON_YOU, since)
	var wriggle := 0.5 + 0.5 * sin(since * 2.6)
	var lift := maxf(up, off * (1.0 - smoothstep(0.75, 1.0, back)))
	var spot := _p.under_foot(yaw) * Vector3(1, 0, 1) + ahead * OVER_YOU
	_pitch(lerpf(lerpf(0.0, 0.012 + 0.014 * wriggle * (1.0 - _c._struggle * 0.5), on), 0.24, lift) * (1.0 - smoothstep(0.75, 1.0, back)), _was.lerp(spot, smoothstep(0.8, 2.6, since)).lerp(_foot_home, back))
	_f.body.toe_grip[1] = on * (1.0 - off) * wriggle
	_p.fx.set_layer("shadow", 0.35 * on * (1.0 - off))
	_game.sfx.muffle(0.5 * on * (1.0 - off))
	if on >= 1.0 and off <= 0.0 and int(since / 1.2) != int((since - dt) / 1.2):
		_p.health.damage(BodyHealth.Part.THORAX, lerpf(1.5, 4.0, _c._struggle), "her toes")
		_p.marks.smear("dirt", minf(1.0, _p.marks.dirt + 0.12 * _f.dirt))
		_p.mind.hurt(3.0)
		_game.sfx.play("squelch", _p.head(), -8.0, 0.7)
		for h in _p.hands:
			h.buzz(0.7, 0.4)
	if since < 5.4 + ON_YOU:
		return
	if _step < 9:
		_step = 9
		_f.say("You wriggle like a worm." if _c._struggle > 0.4 else "Flat as a crumb.", 3.5)
	if back >= 1.0:
		_f.body.foot_lay[1] = null
		_c._finish(-0.35, -0.2)


## Her foot on its heel with the toes this far up, in radians, with its middle over `at`.
func _pitch(up: float, at: Vector3) -> void:
	var lay := Basis(Vector3.UP, _f.body.foot_yaw[1]) * Basis(Vector3.RIGHT, up)
	_f.body.foot_lay[1] = lay
	_f.body.feet[1] = at * Vector3(1, 0, 1) + Vector3(0, _f.body.lying_height(1, lay), 0)


# --- A rag ----------------------------------------------------------------

## In her hand, and face first along the sole: heel, arch, ball, and between her toes.
func _run_rag(dt: float) -> void:
	const THERE := 3.4
	const TOES := THERE + STROKES
	const BACK := TOES + 3.6
	var hand := _c.visit
	if hand == null:
		return
	var t := _c.time
	if t - dt <= 0.0:
		_was = hand.head_now()
	var sole := _c._sole_centre()
	var way := _c._toes_way()
	var since := t - THERE
	var rub := smoothstep(0.0, 0.8, since) * (1.0 - smoothstep(STROKES - 0.6, STROKES, since))
	var along := -1.45 * cos(since * 1.55) * rub + 0.2 * (1.0 - rub)
	var high := 0.95 + 0.2 * sin(since * 0.62)
	var off := 0.42 + 0.12 * (1.0 - rub)
	if t > TOES:
		# She keeps the best for last.
		var into := smoothstep(0.0, 0.8, t - TOES)
		along = lerpf(0.2, 1.75, into)
		high = lerpf(high, 1.0, into) + 0.05 * sin(t * 9.0) * into
		off = lerpf(off, 0.36, into)
		_f.body.toe_grip[1] = into * (0.6 + 0.4 * sin(t * 4.0))
	var spot := sole + way * along * Kitchen.K + Vector3(off, high * Kitchen.K - sole.y, 0)
	var going := smoothstep(0.0, 1.0, t / THERE)
	_f.body.bow = going
	# Her thumb would be between you and her sole.
	_f.body.grasp_thumb = 1.0 - smoothstep(0.55, 0.95, going)
	if t < THERE:
		hand.put_head(_was.lerp(spot, going) + Vector3(0, sin(going * PI) * 0.8 * Kitchen.K, 0))
		return
	hand.bring(spot, dt, 9.0)
	_p.fx.set_layer("goo", 0.45 * maxf(rub, float(t > TOES)) * (0.75 + 0.25 * sin(since * 3.1)), Color(0.12, 0.09, 0.07))
	_p.fx.set_layer("shadow", 0.3)
	if rub > 0.5 and int(since * 1.55 / PI + 0.5) != _step:
		_step = int(since * 1.55 / PI + 0.5)
		_game.sfx.play("wipe", _p.head(), 0.0, 0.7)
		_p.health.damage(BodyHealth.Part.L_ARM + randi() % 4, 1.0, "being a rag")
		_p.mind.hurt(3.0)
		for h in _p.hands:
			h.buzz(0.7, 0.4)
	if int(since / 0.35) != int((since - dt) / 0.35):
		# It comes off her, and onto you.
		_p.marks.smear("dirt", minf(1.0, _p.marks.dirt + 0.05 * (0.4 + _f.dirt)))
		var at := _p.head()
		_c.washed.append(Vector4(sole.x + 0.02, at.y - 0.25, at.z, 1.1))
		if _c.washed.size() > 12:
			_c.washed.pop_front()
		if _f.body.rig != null:
			_f.body.rig.wash(_c.washed)
	if t - dt < TOES and t >= TOES:
		_f.say("And between the toes. Don't be shy.", 4.0)
	if t > BACK:
		_f.body.toe_grip[1] = 0.0
		_f.dirt *= 0.7
		_f.say("Look at that. Good as new. Me, not you.", 4.0)
		_game.hint("The dirt of her feet is all over you.\nIt smells worse every hour. Only water helps.", 6.0)
		_c._finish(-0.35, -0.3)
