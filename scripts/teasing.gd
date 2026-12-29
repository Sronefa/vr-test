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
const ANGRY := ["Useless. Then YOU are the sponge.", "Fine. I'll do it myself. With your face.", "You call that clean? Hold still. Actually, don't."]
const STROKE := 1.0  # seconds from one place on her sole to the next, when she is angry
const SKIN := 0.1  # metres between your eyes and her skin, at the least
const FAR := 1.5  # layout units you may go before her foot comes after you
const LOW := 0.13  # metres between your eyes and her sole, at the lowest: it brushes your hair
const FALLS := 12.0  # seconds until she lets it drop, almost
const HOVERS := 17.0
const NUDGES := 3
const PUSH := 0.9  # metres you slide each time
const ON_YOU := 7.0  # seconds under her toes
const STROKES := 17.0  # seconds along her sole
const SHOW := 4.6  # seconds that she holds you away from it, so that you see what you are wiping
const SHOW_FROM := 1.9  # layout units from her sole then
const SHOWS := [6, 17, 24, 33]  # before these strokes, when she is angry. Never out of a gap.
const LOOK := ["Look at it. That's what you're for.", "See that? You missed a spot. All of it.", "Take a good look. That's your whole world now.",
	"See how big they are? You're a stain on them.", "Breathe in. Now look. Now back to work.", "Still filthy. We can do this all day."]

const TURNED := 0.95  # radians her sole is turned aside then
const ACROSS := Vector3(1.9, 6.0, 7.6)  # her ankle in layout units from where she sits: past her middle, up and ahead
const BENT := 0.45
const SWAP := 5.2  # seconds from one foot to the other
const SINKS := 7.0  # and until you are gone, at the end

var rag := 1  # the foot she wipes
var _other := -1.0  # seconds since she was done with the first one
var _lap := 0.0  # when she began with this one
var harsh := false  # you are the rag because you did a bad job
var _route: Array[Vector3] = []  # where she rubs you then: across, along, and 1 for a push between two toes
var _wiped := 0.0  # seconds of wiping, without the times she shows you her foot
var _shows := 0
var _showing := 0.0  # seconds left of this time
var _looks: Array = []
var _deep := 0.0  # layout units your eyes are under her sole
var _home := Vector3.ZERO  # where you were when it began
var _foot_home := Vector3.ZERO
var _ground := Vector3.ZERO
var _caught := -1.0
var _was := Vector3.ZERO
var _waits := Vector3.ZERO  # where she holds you while she takes her other foot
var _down := 0.0
var press: SolePress  # keeps her skin out of your eyes while it is right on them
var _pad_at := Vector3.ZERO
var near := INF  # metres between you and her toes when she last pushed you, for tests


func acts() -> Array:
	return WAYS


func lines(what: String) -> Array:
	return ANGRY if harsh and what == "rag" else SAID[what]


func possible(what: String) -> bool:
	return what != "rag" or _f.dirt > 0.15


func start(what: String) -> void:
	if what == "rag":
		_wiped = 0.0
		_shows = 0
		_showing = 0.0
		_looks = LOOK.duplicate()
		_looks.shuffle()
		rag = 1
		_other = -1.0
		_lap = 0.0
		var way := _c.asked_for()
		harsh = harsh and way == "" or way == "harsh"
		if harsh:
			_plan_rubbing()
	else:
		harsh = false
	if press == null:
		press = SolePress.new(_p, _f)
	near = INF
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
	harsh = false
	if press != null:
		press.clear()
	_f.in_your_face = false
	_c.tasting.throw_head(Basis.IDENTITY)
	_f.body.toe_grip = [0.0, 0.0]
	_p.fx.set_layer("shadow", 0.0)
	_game.sfx.muffle(0.0)


func run(what: String, dt: float) -> void:
	match what:
		"hover", "nudge":
			press.fresh()
			if what == "hover":
				_run_hover(dt)
			else:
				_run_nudge(dt)
			if _c.act == what:
				press.send()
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
	if t > 3.0 and off < 1.5:
		press.spare_eyes(Vector3.UP)
	var near_ := smoothstep(6.0, 0.5, _f.body.feet[1].y - least) * smoothstep(3.0, 0.5, off)
	_p.fx.set_layer("shadow", 0.42 * near_)
	_game.sfx.muffle(0.4 * near_)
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
	_c._foot_down(lerpf(2.4, 0.0, press))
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

## How far the front of her toes is from the middle of her foot, right where you stand, in
## metres. `at` is where you are.
func _toes_reach(at: Vector3) -> float:
	const HALF := 0.16  # metres of you to either side
	var skin := _f.body.sole_skin(1)
	var out := -INF
	if skin != null:
		var foot := press.now(1)
		var here := foot.affine_inverse() * at / Kitchen.K
		for high: float in [0.12, 0.3, 0.55, 0.85]:
			for side: float in [-HALF, 0.0, HALF]:
				var far := skin.meets(Vector3(here.x + side / Kitchen.K, high / Kitchen.K, -3.5), Vector3.BACK, 0.0, 3.5)
				if far < 3.4:
					out = maxf(out, 3.5 - far)
	return out * Kitchen.K if out > 0.0 else Footprint.HALF.y


## Her toes come up against you and go on, and you go along. Three pushes, and you are under them.
func _run_nudge(dt: float) -> void:
	const FIRST := 5.0
	const EACH := 1.9
	const OVER := FIRST + EACH * NUDGES
	const THICK := 0.17  # metres from the middle of you to your stomach
	const CLOSE := 0.03
	var t := _c.time
	if t < 2.5:
		return
	_f.body.look_at_point = _p.head()
	var yaw: float = _f.body.foot_yaw[1]
	var ahead := Footprint.heel_way(yaw) * -1.0
	var side := ahead.cross(Vector3.UP)
	# Her weight comes with her foot.
	_f.body.ground = _ground + ahead * 1.5 * smoothstep(2.5, 3.8, t) * (1.0 - smoothstep(5.0 + ON_YOU, 7.6 + ON_YOU, t - OVER))
	if t < OVER:
		var you := _p.global_position * Vector3(1, 0, 1)
		# Her big toe is the one that does it.
		var toe := SoleRoll.under_toes(_f.body).x * Kitchen.K
		if t < FIRST:
			_foot_to(you - side * toe - ahead * (_toes_reach(you) + 0.9), dt)
			_was = _f.body.feet[1]
			return
		var n := int((t - FIRST) / EACH)
		var part := fmod(t - FIRST, EACH) / EACH
		if _step <= n:
			_step = n + 1
			_down = 0.0
			if n == 1:
				_f.say("Move. Or don't.", 2.5)
		var at := _f.body.feet[1] * Vector3(1, 0, 1)
		_pitch(0.05 * sin(minf(1.0, part / 0.75) * PI), at)
		var gap := (you - at).dot(ahead) - _toes_reach(you) - THICK
		if part < 0.35:
			# Right up to you, wherever you have got to.
			var to := you - side * toe
			var off := side * (to - at).dot(side)
			var step := off.limit_length(3.0 * dt) + ahead * clampf(gap - CLOSE, -2.0 * dt, 7.0 * dt)
			at += step
		elif part < 0.8:
			var by := PUSH / (0.45 * EACH) * sin((part - 0.35) / 0.45 * PI) * PI * 0.5 * dt
			at += ahead * by
			gap -= by
			if gap < CLOSE:
				_p.move_and_collide(ahead * minf(CLOSE - gap, 0.12))
			near = maxf(0.0, gap)
			if _down == 0.0 and gap < 0.1:
				_down = 1.0
				_game.sfx.play("thud", _p.global_position, -4.0, 1.5)
				_p.health.damage(BodyHealth.Part.L_LEG + randi() % 2, 1.5, "her toes, in your stomach")
				for h in _p.hands:
					h.buzz(0.8, 0.25)
		_f.body.feet[1] = Vector3(at.x, _f.body.feet[1].y, at.z)
		if _p.head().y < 1.2:
			press.spare_eyes(-ahead, 0.4, 0.05)
		_was = _f.body.feet[1] * Vector3(1, 0, 1)
		return
	if t - dt < OVER:
		_c._hold()
		_p.lie_back(-ahead)
		_p.active = true
		_f.in_your_face = true
		_was = _f.body.feet[1] * Vector3(1, 0, 1)
		_f.say("There. Under my toes. Where you belong.", 4.0)
	var since := t - OVER
	if since >= 2.8 and since - dt < 2.8:
		_game.sfx.play("sole_press", _p.head(), -2.0)
	# Up on her heel, forward over you, and down.
	var up := smoothstep(0.0, 1.2, since) * (1.0 - smoothstep(2.4, 4.0, since))
	var on := smoothstep(3.0, 4.0, since)
	var off := smoothstep(4.0 + ON_YOU, 5.2 + ON_YOU, since)
	var back := smoothstep(5.0 + ON_YOU, 7.6 + ON_YOU, since)
	var wriggle := 0.5 + 0.5 * sin(since * 2.6)
	var lift := maxf(up, off * (1.0 - smoothstep(0.75, 1.0, back)))
	# The pad of her big toe on your face. It strokes over it, up and down.
	var pad := SoleRoll.under_toes(_f.body)
	pad.y += 0.1 * sin(since * 1.7) * on
	var lay := Basis(Vector3.UP, yaw)
	if since < 1.0 or _pad_at == Vector3.ZERO:
		_pad_at = SolePress.over(1, lay, pad, _p.head() * Vector3(1, 0, 1), 0.0) * Vector3(1, 0, 1)
	elif off <= 0.0:
		_pad_at = SolePress.over(1, lay, pad, _p.head() * Vector3(1, 0, 1), 0.0) * Vector3(1, 0, 1)
	_pitch(lerpf(lerpf(0.0, 0.05 * wriggle * (1.0 - _c._struggle * 0.5), on), 0.24, lift) * (1.0 - smoothstep(0.75, 1.0, back)), _was.lerp(_pad_at, smoothstep(0.8, 2.6, since)).lerp(_foot_home, back))
	if since > 0.8 and back < 0.5:
		press.spare_you(Vector3.UP, 0.9)
	_p.squashed = lerpf(Player.PRONE_RANGE.y, 0.27, on * (1.0 - off))
	_f.body.toe_grip[1] = on * (1.0 - off) * wriggle
	_p.fx.set_layer("shadow", 0.2 * on * (1.0 - off))
	_game.sfx.muffle(0.5 * on * (1.0 - off))
	if on >= 1.0 and off <= 0.0 and int(since / 1.2) != int((since - dt) / 1.2):
		_p.health.damage(BodyHealth.Part.THORAX, lerpf(1.5, 4.0, _c._struggle), "her toes")
		_p.marks.smear("dirt", minf(1.0, _p.marks.dirt + 0.12 * _f.dirt))
		_p.mind.hurt(3.0)
		_game.sfx.play("toes", _p.head(), -2.0, Sfx.vary(0.85, 1.0))
		_game.sfx.play("squelch", _p.head(), -8.0, 0.7)
		for h in _p.hands:
			h.buzz(0.7, 0.4)
	if since < 5.4 + ON_YOU:
		return
	if _step < 9:
		_step = 9
		_p.squashed = INF
		_f.say("You wriggle like a worm." if _c._struggle > 0.4 else "Flat as a crumb.", 3.5)
	if back >= 1.0:
		_f.body.foot_lay[1] = null
		_p.squashed = INF
		_pad_at = Vector3.ZERO
		_c._finish(-0.35, -0.2)


## Her foot on its heel with the toes this far up, in radians, with its middle over `at`.
func _pitch(up: float, at: Vector3) -> void:
	var lay := Basis(Vector3.UP, _f.body.foot_yaw[1]) * Basis(Vector3.RIGHT, up)
	_f.body.foot_lay[1] = lay
	_f.body.feet[1] = at * Vector3(1, 0, 1) + Vector3(0, _f.body.lying_height(1, lay), 0)


# --- A rag ----------------------------------------------------------------

## Moves the wiping on. At each of the times in `due` she takes her hand away for a moment and
## holds you up in front of her sole. Returns how far away you are, from 0 to 1.
func _show_off(due: Array, dt: float) -> float:
	if _showing <= 0.0:
		_wiped += dt
		if _shows < due.size() and _wiped >= due[_shows]:
			_showing = SHOW
			_f.say(_looks[_shows % _looks.size()], 3.4)
			_shows += 1
		return 0.0
	_showing = maxf(0.0, _showing - dt)
	return smoothstep(0.0, 1.1, SHOW - _showing) * smoothstep(0.0, 1.0, _showing)


## Where your eyes are then: in front of the middle of her sole, with all of it in view.
func _show_spot() -> Vector3:
	return _on_sole(0.0, -SHOW_FROM, -0.1)


## Across her sole, away from it (below 0) and along it, in layout units from its middle.
func _on_sole(x: float, y: float, z: float) -> Vector3:
	return _f.body.feet[rag] + (_f.body.foot_lay[rag] as Basis) * Vector3(x, y, z) * Kitchen.K


## How she sits to get at her soles: one leg out in front of her, the ankle of the other one
## across its thigh, that knee fallen to the side and the sole turned up to her hand.
## `up` is 0 for the leg on the floor and 1 for the one across.
func leg(i: int, up: float) -> Transform3D:
	var fwd := _f._forward()
	var out := fwd.cross(Vector3.UP) * (1.0 if i == 1 else -1.0)
	var on_floor := Basis(Vector3.BACK, -0.16) * Basis(Vector3.RIGHT, 0.3 if i == 1 else -0.3) * Basis(Vector3.BACK, Vector3.LEFT, Vector3.DOWN)
	var down := _f.body.ground * Vector3(1, 0, 1) + (fwd * _straight() + out * 2.4) * Kitchen.K
	down.y = _f.body.lying_height(i, on_floor) + 0.02
	var turn := turn_for(i)
	var toes := (out.rotated(Vector3.UP, turn) + Vector3.UP * 0.12).normalized()
	var into := -fwd.rotated(Vector3.UP, turn)
	var over := Basis(into.cross(-toes), into, -toes)
	var ankle := _f.body.ground * Vector3(1, 0, 1) + (fwd * ACROSS.z - out * ACROSS.x + Vector3.UP * ACROSS.y) * Kitchen.K
	var at := ankle - over * Vector3(0, FriendBody.ANKLE, 1.1) * Kitchen.K
	var lay := Basis(on_floor.get_rotation_quaternion().slerp(over.get_rotation_quaternion(), smoothstep(0.0, 0.9, up)))
	return Transform3D(lay, down.lerp(at, up) + (Vector3.UP * 2.2 + out * 1.0) * sin(up * PI) * Kitchen.K)


## Where the sole of a leg is that lies stretched out before her, its knee hardly bent.
func _straight() -> float:
	return (_f.body.rig.leg[0] + _f.body.rig.leg[1]) * 0.995 if _f.body.rig != null else 13.0


## How far that sole is turned from straight ahead of her, in radians.
func turn_for(i: int) -> float:
	return TURNED if i == 1 else -TURNED


func _put_leg(i: int, up: float) -> void:
	var at := leg(i, up)
	_f.body.feet[i] = at.origin
	_f.body.foot_lay[i] = at.basis
	_f.body.crossed[i] = smoothstep(0.0, 0.7, up)


## Her back is bent over the foot in her lap, her eyes are on what she does, and her other
## hand keeps that foot where it is. `under` is how far you are on your way down there: her
## face only comes down after you, never onto you.
func _sit_over(dt: float, hold := true, under := 1.0) -> void:
	_f.body.bow = move_toward(_f.body.bow, maxf(_f.body.bow, BENT * smoothstep(0.4, 1.0, under)), dt * 0.5)
	_f.body.look_at_point = _f.body.feet[rag].lerp(_p.head(), 0.4)
	_f.body.lean_on = _on_sole(0.0, 2.3, 1.0) + Vector3.UP * 0.9 * Kitchen.K if hold and (under > 0.6 or _f.body.lean_on != null) else null


## In her hand, and face first along the sole: heel, arch, ball, and between her toes.
func _run_rag(dt: float) -> void:
	const THERE := 3.4
	const TOES := THERE + STROKES
	const BACK := TOES + 5.5
	const PACE := 0.95
	var hand := _c.visit
	if hand == null:
		return
	if harsh:
		_run_harsh(hand, dt)
		return
	var t := _c.time
	if t - dt <= 0.0:
		_was = hand.head_now()
		rag = 1
	_sit_over(dt, true, smoothstep(0.0, THERE, t))
	hand.aside = turn_for(rag) * smoothstep(0.0, THERE * 0.8, t)
	var before := THERE + _wiped
	var away := _show_off([5.6, 11.6, STROKES - 0.1], dt) if t > THERE else 0.0
	if t > THERE:
		t = THERE + _wiped
	var since := t - THERE
	var rub := smoothstep(0.0, 0.8, since) * (1.0 - smoothstep(STROKES - 0.6, STROKES, since))
	var along := -1.45 * cos(since * PACE) * rub + 0.2 * (1.0 - rub)
	var across := 0.2 * sin(since * 0.62)
	var off := 0.06 + 0.3 * (1.0 - rub)
	if t > TOES:
		# She keeps the best for last.
		var into := smoothstep(0.0, 0.8, t - TOES)
		var sole: Footprint.Sole = Footprint.soles[rag]
		var gap := sole.gaps(SKIN / Kitchen.K)[1] if sole != null else Vector2(0.0, -1.7)
		along = lerpf(0.2, -gap.y, into)
		across = lerpf(across, gap.x, into) + 0.05 * sin(t * 9.0) * into
		off = lerpf(off, 0.05, into)
		_f.body.toe_grip[rag] = into * (0.6 + 0.4 * sin(t * 4.0))
	var spot := _on_sole(across, _under(across, -along) - off / Kitchen.K, -along)
	var going := smoothstep(0.0, 1.0, t / THERE)
	# Her thumb would be between you and her sole.
	_f.body.grasp_thumb = 1.0 - smoothstep(0.55, 0.95, going)
	if t < THERE:
		hand.put_head(_was.lerp(spot, going) + Vector3(0, sin(going * PI) * 0.8 * Kitchen.K, 0))
		return
	if away > 0.0:
		_f.body.toe_grip[rag] = away * (0.5 + 0.5 * sin(_c.time * 2.4))
	hand.bring(spot.lerp(_show_spot(), away), dt, 9.0)
	_p.fx.set_layer("goo", 0.45 * maxf(rub, float(t > TOES)) * (0.75 + 0.25 * sin(since * 3.1)) * (1.0 - away), Color(0.12, 0.09, 0.07))
	_p.fx.set_layer("shadow", 0.3 * (1.0 - away))
	if _showing > 0.0:
		return
	if rub > 0.5 and int(since * PACE / PI + 0.5) != _step:
		_step = int(since * PACE / PI + 0.5)
		_game.sfx.play("foot_rag", _p.head(), 1.0, 0.85)
		_p.health.damage(BodyHealth.Part.L_ARM + randi() % 4, 1.0, "being a rag")
		_p.mind.hurt(3.0)
		for h in _p.hands:
			h.buzz(0.7, 0.4)
	if int(since / 0.35) != int((before - THERE) / 0.35):
		# It comes off her, and onto you.
		_p.marks.smear("dirt", minf(1.0, _p.marks.dirt + 0.05 * (0.4 + _f.dirt)))
		var at := _p.head()
		_c.washed.append(Vector4(at.x, at.y - 0.25, at.z, 1.1))
		if _c.washed.size() > 12:
			_c.washed.pop_front()
		if _f.body.rig != null:
			_f.body.rig.wash(_c.washed)
	if before < TOES and t >= TOES:
		_f.say("And between the toes. Don't be shy.", 4.0)
	if t > BACK:
		_f.body.toe_grip[1] = 0.0
		_f.dirt *= 0.7
		_f.say("Look at that. Good as new. Me, not you.", 4.0)
		_game.hint("The dirt of her feet is all over you.\nIt smells worse every hour. Only water helps.", 6.0)
		_c._finish(-0.35, -0.3)


## Heel, ball, along the crease and into every gap between her toes, twice, and then all of it.
func _plan_rubbing() -> void:
	_route.clear()
	var sole: Footprint.Sole = Footprint.soles[rag]
	var gaps: Array[Vector2] = [Vector2(-0.45, -1.7), Vector2(-0.1, -1.75), Vector2(0.2, -1.7), Vector2(0.45, -1.6)]
	var crease := -1.35
	var heel := 1.6
	if sole != null:
		crease = sole.crease.y
		heel = sole.origin.y + sole.length * Footprint.Sole.CELL - 0.55
		gaps = sole.gaps(SKIN / Kitchen.K)
	# How far across, from -1 at one edge to 1 at the other, and how far along.
	var spot := func(share: float, z: float) -> Vector3:
		var row := sole.across(z) if sole != null else Vector2(-0.9, 0.9)
		return Vector3(lerpf(row.x, row.y, 0.5 + 0.5 * share), z, 0)
	for round in 2:
		for at: Vector2 in [Vector2(-0.2, heel), Vector2(0.3, heel - 0.4), Vector2(0.1, heel), Vector2(0.1, -0.7), Vector2(-0.4, -0.9), Vector2(0.4, -0.8)]:
			_route.append(spot.call(at.x, at.y))
		for share: float in [-0.5, 0.5]:
			_route.append(spot.call(share, crease))
		var order := gaps.duplicate()
		order.shuffle()
		for g: Vector2 in order:
			_route.append(Vector3(g.x, g.y + 0.35, 0))
			_route.append(Vector3(g.x, g.y, 1))
	for at: Vector2 in [Vector2(-0.2, heel), Vector2(0.1, -1.0), Vector2(0.0, heel), Vector2(0.0, crease)]:
		_route.append(spot.call(at.x, at.y))


## Where your eyes can be under that place, in layout units from her sole. Below 0 is away from it.
func _under(x: float, z: float) -> float:
	var sole: Footprint.Sole = Footprint.soles[rag]
	return sole.room(x, z, SKIN / Kitchen.K) if sole != null else -SKIN / Kitchen.K


## You did a bad job, so now you are the sponge. She doesn't care which way your head goes.
func _run_harsh(hand: InHand, dt: float) -> void:
	const THERE := 1.5
	if _other >= 0.0 and _other < SWAP:
		_swap_feet(hand, dt)
		return
	var t := _c.time - _lap
	if t - dt <= 0.0:
		_was = hand.head_now()
		_deep = -0.6
	_sit_over(dt, true, smoothstep(0.0, THERE, t))
	if rag == 1:
		hand.aside = turn_for(rag) * smoothstep(0.0, THERE * 0.9, t)
	var ends := THERE + _route.size() * STROKE
	var away := 0.0
	if t > THERE:
		away = _show_off(SHOWS.map(func(n_: int) -> float: return n_ * STROKE), dt)
		t = THERE + _wiped
	var since := clampf(t - THERE, 0.0, _route.size() * STROKE - 0.001)
	var n := int(since / STROKE)
	var part := fmod(since, STROKE) / STROKE
	var from := _route[maxi(0, n - 1)]
	var to := _route[n]
	var go := smoothstep(0.0, 0.8, part)
	var x := lerpf(from.x, to.x, go)
	var z := lerpf(from.y, to.y, go)
	var on := smoothstep(THERE - 0.4, THERE, t) * (1.0 - smoothstep(ends, ends + 0.4, t) * float(rag == 1))
	if t > ends and rag == 0:
		x += 0.12 * sin((t - ends) * 3.0) * exp((ends - t) * 0.3)
	# Between two toes she grinds you in.
	var push := to.z * smoothstep(0.7, 0.85, part) + from.z * (1.0 - smoothstep(0.0, 0.2, part))
	x += 0.03 * sin(t * 31.0) * push * on
	var want := _under(x, z)
	if to.z < 1.0 and from.z < 1.0:
		want = minf(want, -0.02)
	want -= 0.5 * (1.0 - on)
	_deep = minf(want, lerpf(_deep, want, minf(1.0, dt * 25.0)))
	var lay: Basis = _f.body.foot_lay[rag]
	var spot := _on_sole(x, _deep, z)
	var going := smoothstep(0.0, THERE, t)
	_f.body.grasp_thumb = (1.0 - smoothstep(0.55, 0.95, going)) * float(rag == 1)
	# Your head goes after the rest of you, whichever way that is.
	var speed := Vector2(to.x - from.x, to.y - from.y) * sin(minf(1.0, part / 0.8) * PI)
	var face := Basis(Vector3.UP, _f.body.yaw + PI + hand.aside)
	var toes := signf(lay.z.dot(face.x))
	var turn := Basis(Vector3.UP, clampf(-toes * speed.y * 0.22, -0.6, 0.6)) \
		* Basis(Vector3.BACK, clampf(toes * speed.y * 0.16 + speed.x * 0.25, -0.5, 0.5) + 0.35 * push * sin(t * 13.0)) \
		* Basis(Vector3.RIGHT, clampf(-0.2 - speed.x * 0.2, -0.6, 0.4) + 0.12 * push * sin(t * 19.0))
	on *= 1.0 - away
	spot = spot.lerp(_show_spot(), away)
	_f.body.toe_grip[rag] = away * (0.5 + 0.5 * sin(_c.time * 2.4))
	_c.tasting.throw_head(face * Basis.IDENTITY.slerp(turn, on) * face.inverse())
	hand.put_head(_was.lerp(spot, going) + Vector3(0, sin(going * PI) * 0.8 * Kitchen.K, 0))
	_p.fx.set_layer("goo", 0.4 * on * (0.7 + 0.3 * sin(t * 5.0)), Color(0.12, 0.09, 0.07))
	_p.fx.set_layer("shadow", 0.3 * on)
	_game.sfx.muffle(0.45 * push * on)
	if t > THERE and t < ends and n + 1 != _step:
		_step = n + 1
		_game.sfx.play("foot_rag", _p.head(), 1.0, randf_range(0.8, 1.0))
		if to.z > 0.0:
			_game.sfx.play("squelch", _p.head(), -4.0, 0.8)
		_p.health.damage(BodyHealth.Part.L_ARM + randi() % 4, 1.0, "being a rag")
		_p.mind.hurt(3.0)
		_p.marks.smear("dirt", minf(1.0, _p.marks.dirt + 0.06 * (0.4 + _f.dirt)))
		for h in _p.hands:
			h.buzz(1.0, 0.35)
		if n in [9, 28]:
			_f.say("Get in there. All the way." if n == 9 else "See? THAT is how you clean." if rag == 1 else Talk.pick("rag fading"), 3.0)
	if t > THERE and t < ends and _showing <= 0.0 and int(t / 0.3) != int((t - dt) / 0.3):
		_c.washed.append(Vector4(spot.x, spot.y, spot.z, 1.1))
		if _c.washed.size() > 12:
			_c.washed.pop_front()
		if _f.body.rig != null:
			_f.body.rig.wash(_c.washed)
	if t > ends + 0.4 and rag == 1:
		_other = 0.0
		_was = hand.head_now()
		_f.dirt *= 0.75
		_f.say(Talk.pick("rag other"), 4.0)
	elif t > ends and rag == 0:
		_go_under(t - ends)


## That foot goes down, and the other one comes up into her lap. You wait in her fingers, in
## front of her face, with all of it still on you.
func _swap_feet(hand: InHand, dt: float) -> void:
	_other += dt
	var to := 1 - rag if _other < SWAP * 0.5 else rag
	if _other >= SWAP * 0.5 and rag == 1:
		rag = 0
		to = 0
	_put_leg(1, 1.0 - smoothstep(0.08 * SWAP, 0.5 * SWAP, _other))
	_put_leg(0, smoothstep(0.42 * SWAP, 0.92 * SWAP, _other))
	_sit_over(dt, _other < 0.05 * SWAP or _other > 0.85 * SWAP)
	var part := _other / SWAP
	_f.body.look_at_point = _p.head().lerp(_f.body.feet[0], smoothstep(0.45, 0.7, part))
	_f.body.grasp_low = true
	_f.body.grasp_thumb = 0.0
	_c.tasting.throw_head(Basis.IDENTITY)
	hand.aside = turn_for(1) * (1.0 - smoothstep(0.02, 0.28, part)) + turn_for(0) * smoothstep(0.45, 1.0, part)
	var fwd := _f._forward()
	var up := _f.body.eye() + (fwd * 4.8 + Vector3.DOWN * 3.0) * Kitchen.K
	# Smoothly, however quickly she moves her head.
	_waits = up if _other <= dt * 1.5 else _waits.lerp(up, 1.0 - exp(-8.0 * dt))
	hand.put_head(_was.lerp(_waits, smoothstep(0.0, 0.4, part)))
	_p.fx.set_layer("goo", 0.25, Color(0.12, 0.09, 0.07))
	_p.fx.set_layer("shadow", 0.0)
	_game.sfx.muffle(0.0)
	if _other >= SWAP:
		_lap = _c.time
		_step = 0
		_shows = 0
		_wiped = 0.0
		_plan_rubbing()


## She goes on rubbing the same spot, slowly, and there is no air there. She doesn't notice
## when you stop moving.
func _go_under(t: float) -> void:
	var gone := smoothstep(0.0, SINKS, t)
	if t < 0.1 and _step != -1:
		_step = -1
		_f.dirt *= 0.75
		_f.say("Next time you do it right.", 4.5)
	_p.fx.set_layer("smell", gone * 0.6, Color(0.36, 0.38, 0.08))
	_game.sfx.muffle(gone * 0.8)
	_game.sfx.set_loop(_game.sfx.breath, true, lerpf(-2.0, -14.0, gone), lerpf(1.0, 0.55, gone))
	if t >= SINKS:
		_game.faint("")

