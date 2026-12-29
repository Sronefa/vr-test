class_name Trample
extends Owning
## Her foot on you, with her weight in it. Her heel stands on the floor, or on your leg, and
## the rest of her sole leans on whatever of you is under it. It never hangs in the air.
##
## There are three ways: just her foot; first her spit in your face; and, rarely, her heel on
## one of your legs, which doesn't survive that.

const RAISE := 1.6
const HANG := 2.2
const LOWER := 2.2
const OFF := 2.0
const OVER_EYES := 0.16  # metres between your eyes and her skin
const FLAT := 0.27  # your eyes with the back of your head on the floor
const UP := 0.45  # metres further up your body than it takes to keep off your face
const HIGH := 5.5  # layout units
const TILT := 0.3  # radians her toes are up while you have to look at her sole
const SOFT := Vector2(0.1, 0.2)  # metres of you that sink into her sole, at rest and at its worst
const PULSE := 1.6  # seconds from one press to the next
const SPIT := 7.5  # seconds it takes her to spit on you
const LANDS := 4.4
const HEEL_TILT := 0.65
const TWISTS := 3
const TWIST := 2.4
const TURNS := 0.34  # radians to either side
const LIFTS := 2.0  # seconds until her whole foot hangs over you, at the very end
const TOUCHES := 4.6  # and until it is on you
const GIVES := 3.4  # seconds later you give way
const NOSE := 0.1  # metres around your eyes where her skin counts for that
const NEAR := 0.012  # and between your eyes and her skin then
const RARE := 0.1  # her heel
const OFTEN := 0.45  # her spit
const SPITS := ["Eyes open. Look at me.", "You look thirsty down there.", "Hold still. I want to hit your face."]
const HIT := ["Bullseye~", "Right in the face! Hahaha!", "Aww. Did you swallow some?"]
const ALL_OF_IT := ["That was only my toes. Now you get the rest of me.", "Hold still. I want to feel all of you at once.", "Shhh. Flat now."]
const HIDDEN := ["Hiding behind your hands? It still drips through."]
const HEELS := ["You keep running away from me. I know how to fix that.", "Which leg do you like better? Never mind. This one."]
const SNAPPED := ["Oh. Was that your leg?", "Crunchy.", "There. Now you'll stay where I put you."]

static var only := ""  # flat, spit or heel, for tests

var way := "flat"
var last := ""  # what you die of when she doesn't mean to let you go again
var leg := 0  # the one under her heel
var _leaves := -1.0  # when she has had enough
var _from := Vector3.ZERO
var _ground := Vector3.ZERO
var _yaw := 0.0
var _spot := Vector3.ZERO  # where the middle of her foot goes
var _touch: Array[Vector2] = []  # what holds her sole up: how high, and how far from her heel
var _said := 0
var _soft: SolePress = null
var _drop: MeshInstance3D
var _string: MeshInstance3D


func acts() -> Array:
	return ["crush"]


func lines(_what: String) -> Array:
	return ["You need to remember where you belong.", "Down. Under. That's your place."]


func mock(_dt: float) -> void:
	pass


## How she does it this time.
func choose_way() -> void:
	var luck := randf()
	var wanted := only if only != "" else _c.asked_for()
	way = wanted if wanted != "" else "heel" if luck < RARE else "spit" if luck < RARE + OFTEN else "flat"
	var whole := [0, 1].filter(func(k: int) -> bool: return not _p.health.is_crushed(BodyHealth.Part.L_LEG + k))
	if whole.is_empty():
		if way == "heel":
			way = "flat"
	else:
		leg = whole.pick_random()


func start(_what: String) -> void:
	choose_way()
	if Captivity.hurry and only == "":
		way = "flat"


func run(_what: String, dt: float) -> void:
	const FIRST := 2.5
	var t := _c.time - FIRST
	if t < 0.0:
		return
	if t - dt < 0.0:
		_c._hold()
		if Captivity.hurry:
			_c._stand_over()
		_p.lie_back(Footprint.heel_way(_f.body.foot_yaw[1]))
	if step_on(t, dt):
		var meek := _c._struggle < 0.4
		if way != "heel":
			_f.say("There. Now you know your place." if meek else "Still kicking? Next time I won't stop.", 4.0)
		_c._finish(-0.2 if way == "flat" else -0.35, -0.6 if meek or way == "heel" else -0.25)


func clear() -> void:
	super()
	_close_over(false)
	_soft = null
	for n: Node3D in [_drop, _string]:
		if n != null:
			n.queue_free()
	_drop = null
	_string = null
	_f.body.gape = 0.0
	_f.body.bend = 0.0
	_f.body.toe_grip[1] = 0.0
	_f.body.foot_lay[1] = null
	last = ""
	_p.squashed = INF
	_p.flattened = 0.0
	_p.fx.set_layer("grip", 0.0)
	_p.fx.set_layer("shadow", 0.0)
	_game.sfx.muffle(0.0)


## All of it, from the moment you lie on your back in front of her. `t` counts from there.
## True when her foot is back where it stood.
func step_on(t: float, dt: float) -> bool:
	if t - dt <= 0.0:
		_from = _f.body.feet[1]
		_ground = _f.body.ground
		_yaw = _f.body.foot_yaw[1]
		_said = 0
		_leaves = -1.0
	_f.body.look_at_point = _p.head()
	if way == "spit":
		if t < SPIT:
			_spit(t, dt)
			return false
		t -= SPIT
	if t < RAISE + HANG:
		_aim()
	if t - dt <= 0.0:
		_game.sfx.play("foot_peel", _from, 2.0, Sfx.vary(0.75, 0.85))
	var lands := RAISE + HANG + LOWER * 0.7
	if t >= lands and t - dt < lands:
		_game.sfx.tread(_p.middle(), 0.0, 0.75)
		_game._on_step(_f.body.feet[1], 0.8)
	var stays := TWISTS * TWIST + 0.6 if way == "heel" else lerpf(5.5, 11.0, _c._struggle)
	var down := RAISE + HANG + LOWER
	if last != "" and t > down + PULSE * 3.0:
		crush_whole(t - down - PULSE * 3.0, dt, last)
		return false
	if _leaves < 0.0 and t > down + stays:
		_leaves = t
		_game.sfx.play("foot_peel", _p.head(), 2.0, Sfx.vary(0.75, 0.9))
	var up := smoothstep(0.0, OFF, t - _leaves) if _leaves >= 0.0 else 0.0
	var on := smoothstep(RAISE + HANG, down, t) * (1.0 - smoothstep(0.0, 0.35, up))
	# Her weight comes with her foot.
	var ahead := -Footprint.heel_way(_yaw)
	# And off the other leg, or she would have to cross them.
	_f.body.ground = _ground + (ahead * 0.7 * smoothstep(0.0, down, t) + Vector3.UP.cross(ahead) * 1.3 * smoothstep(0.0, RAISE, t)) * Kitchen.K * (1.0 - up)
	var there := smoothstep(0.0, RAISE, t) * (1.0 - smoothstep(0.3, 1.0, up))
	var height := HIGH * Kitchen.K * (1.0 - on) * sin(there * PI / 2.0)
	if way == "heel":
		_heel(t - down, there, height, on, dt)
	else:
		_sole(t - down, there, height, on, dt)
	_p.fx.set_layer("shadow", on * 0.4)
	_game.sfx.muffle(on * 0.7)
	if up < 1.0:
		return false
	_f.body.feet[1] = _from
	_f.body.foot_yaw[1] = _yaw
	_f.body.ground = _ground
	_game.sfx.step(_from, false, false)
	clear()
	return true


# --- Where her foot goes --------------------------------------------------

## Finds out what of you will be under her sole. `spot` is where the middle of her foot goes.
func measure(spot: Vector3, yaw: float) -> void:
	_touch.clear()
	var parts := _p.body_points()
	for part in parts.size():
		if part in [BodyHealth.Part.HEAD, BodyHealth.Part.L_ARM, BodyHealth.Part.R_ARM]:
			continue  # your hands may be anywhere, and they don't hold her up
		var points: PackedVector3Array = parts[part]
		# Not your neck: your head is up.
		for i in range(1 if part == BodyHealth.Part.THORAX else 0, points.size() - 1):
			for n in 4:
				var at := points[i].lerp(points[i + 1], n / 3.0)
				var low := Footprint.under(at * Vector3(1, 0, 1), spot * Vector3(1, 0, 1), yaw)
				if low < 1.0:
					var ahead := -Footprint.to_local(at, spot, yaw).y + _heel_at(0.06).z
					if ahead > 0.5:
						_touch.append(Vector2(at.y + Footprint.THICK[part] - low, ahead))


## How far her toes are up when her heel is on the floor and `sink` metres of you are pressed
## into her sole.
func leans(sink: float) -> float:
	var out := 0.0
	for t in _touch:
		out = maxf(out, (t.x - sink) / t.y)
	return out


## The skin over your eyes: how high it leaves them while her foot is flat, and how far that is
## from her heel.
func _over_face() -> Vector2:
	var most := INF
	for i in 9:
		# A ball around your eyes that her skin stays out of.
		var out := 0.0 if i == 8 else OVER_EYES * 0.7
		var at := (_p.head() + Vector3(out, 0, 0).rotated(Vector3.UP, i * TAU / 8.0)) * Vector3(1, 0, 1)
		most = minf(most, Footprint.under(at, _spot * Vector3(1, 0, 1), _yaw) - sqrt(OVER_EYES * OVER_EYES - out * out))
	return Vector2(most, maxf(0.5, -Footprint.to_local(_p.head(), _spot, _yaw).y + _heel_at(0.06).z))


## Your face is in the crease under her toes. She pushes your head down until her weight is on
## your chest. If it is still too high, her toes have to stay up.
func _press_face(tilt: float, on: float) -> float:
	var face := _over_face()
	if face.x == INF:
		return tilt
	_p.squashed = lerpf(Player.PRONE_RANGE.y, maxf(FLAT, face.x + leans(SOFT.y) * face.y), on) if on > 0.0 else INF
	return maxf(tilt, (_p.head().y - face.x) / face.y)


## For other scenes: how far her toes have to be up there to stay out of your eyes.
func spare_face(spot: Vector3, yaw: float, tilt: float, on: float) -> float:
	_spot = spot
	_yaw = yaw
	_p.squashed = INF
	return _press_face(tilt, on)


## The lowest point of her foot with the toes that far up, from its middle, in metres.
func _heel_at(tilt: float) -> Vector3:
	var sole: Footprint.Sole = Footprint.soles[1]
	return sole.lowest(tilt) * Kitchen.K if sole != null else Vector3(0, -Footprint.HALF.y * sin(tilt), Footprint.HALF.y * cos(tilt))


## Her foot there, turned, tilted, and with its lowest point that high above the floor.
func lay(spot: Vector3, yaw: float, tilt: float, height := 0.0) -> void:
	_f.body.foot_yaw[1] = yaw
	_f.body.foot_lay[1] = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt)
	_f.body.feet[1] = spot * Vector3(1, 0, 1) + Vector3(0, height - _heel_at(tilt).y, 0)


## For other scenes: her foot over you, or on you with `height` 0. `tilted` is 0 while it still
## stands somewhere else.
func press_on(spot: Vector3, yaw: float, height: float, sink := 0.12, tilted := 1.0) -> void:
	if _p.trampled and Footprint.soles[1] != null:
		# Not only on your chest: the pad of her big toe comes down on your face.
		var toe := SolePress.over(1, Basis(Vector3.UP, yaw), SoleRoll.under_toes(_f.body), _p.head(), 0.0)
		spot += (toe - on_chest(yaw)) * Vector3(1, 0, 1)
	measure(spot, yaw)
	var flat := (1.0 - smoothstep(0.0, 1.0, height)) * float(_p.trampled)
	lay(spot, yaw, (leans(sink) * (1.0 - flat) + TILT * smoothstep(1.0, 4.0, height / Kitchen.K)) * tilted, height)
	if _p.trampled:
		_close_over(height < 1.2)


## Where the middle of her foot goes so that her toes are on your chest and you see her above.
func on_chest(yaw: float) -> Vector3:
	return _p.under_foot(yaw) - Footprint.heel_way(yaw) * UP


func _aim() -> void:
	if way != "heel":
		# The ball of her foot is on your chest, her big toe on your face.
		# The simple body has a plain box for a foot, with no toes.
		if Footprint.soles[1] == null:
			_spot = on_chest(_yaw)
		else:
			_spot = SolePress.over(1, Basis(Vector3.UP, _yaw), SoleRoll.under_toes(_f.body), _p.head() * Vector3(1, 0, 1), 0.0) * Vector3(1, 0, 1)
		measure(_spot, _yaw)
		return
	# Low on your shin: nearer to you, her sole would be in your eyes.
	var shin := _shin()
	var heel := _heel_at(HEEL_TILT).rotated(Vector3.UP, _yaw)
	_spot = (shin - heel) * Vector3(1, 0, 1)


func _shin() -> Vector3:
	var points: PackedVector3Array = _p.body_points()[BodyHealth.Part.L_LEG + leg]
	return points[1].lerp(points[2], 0.8)


# --- Her sole -------------------------------------------------------------

func _sole(t: float, there: float, height: float, on: float, dt: float) -> void:
	var beat := 0.5 - 0.5 * cos(maxf(0.0, t) / PULSE * TAU)
	var sink := lerpf(SOFT.x, SOFT.y, beat)
	# Once it is on you, it is you who gives way under it.
	_p.squashed = lerpf(Player.PRONE_RANGE.y, FLAT, on) if on > 0.0 else INF
	var tilt := (lerpf(leans(sink), 0.05 * (1.0 - beat), on) + TILT * smoothstep(1.0, 4.0, height / Kitchen.K)) * smoothstep(0.0, 0.3, there)
	lay(_from.lerp(_spot, there), _yaw, tilt, height)
	_close_over(on > 0.0, 0.4 * on * beat)
	_f.body.toe_grip[1] = on * beat
	if t < 0.0 or on < 1.0:
		return
	_p.fx.set_layer("grip", 0.3 + 0.3 * beat, Color(0.25, 0.0, 0.03))
	if int(t / PULSE + 0.5) == int((t - dt) / PULSE + 0.5):
		return
	# At its worst.
	var hard: float = _c._struggle
	for limb: int in [BodyHealth.Part.L_ARM, BodyHealth.Part.R_ARM, BodyHealth.Part.L_LEG, BodyHealth.Part.R_LEG]:
		_p.health.damage(limb, lerpf(2.0, 6.0, hard), "her bare foot, slowly")
	var ribs := lerpf(2.5, 8.0, hard)
	if last != "":
		ribs = minf(ribs, _p.health.hp[BodyHealth.Part.THORAX] - 3.0)  # not yet
	_p.health.damage(BodyHealth.Part.THORAX, maxf(0.0, ribs), "her bare foot, slowly")
	_p.marks.smear("dirt", minf(1.0, _p.marks.dirt + 0.1 * _f.dirt))
	_f.bloody(1, _p.under_middle(), 0.12)
	_game.sfx.play("crush", _p.head(), -6.0, 0.9)
	_game.sfx.play("weight", _p.middle(), lerpf(-3.0, 2.0, hard), Sfx.vary(0.75, 0.9))
	_game.sfx.play("sole_press", _p.head(), lerpf(-4.0, 1.0, hard), Sfx.vary(0.8, 0.95))
	_buzz(1.0, 0.5)


## Bones can't come closer than this, but her skin can: it bulges onto your face.
## `bulge` is how far it does, in metres, where the crease under her toes arches over you.
func _close_over(near: bool, bulge := 0.0) -> void:
	if not near:
		if _soft != null:
			_soft.clear()
		return
	if _soft == null:
		_soft = SolePress.new(_p, _f)
	_soft.fresh()
	var up := (_f.body.foot_lay[1] as Basis).y.normalized()
	if bulge > 0.0:
		_soft.sag(_p.head() + up * 0.4, bulge, up, 1.4)
	_soft.spare_you(up, 0.6)
	_soft.send()


# --- All of it ------------------------------------------------------------

## The end. She takes her foot off you, just far enough for you to see her whole sole over
## you, and lays it down flat, heel and all. Then her weight comes, without any hurry.
func crush_whole(t: float, dt: float, cause: String) -> void:
	if t - dt <= 0.0:
		_from = _f.body.feet[1]
		_yaw = _f.body.foot_yaw[1]
		_tilted = (_f.body.foot_lay[1] as Basis).get_euler().x if _f.body.foot_lay[1] != null else 0.0
		_from.y = maxf(0.0, _from.y + _heel_at(_tilted).y)
		_ground = _f.body.ground
		# The broadest part of her sole over the middle of you.
		_spot = Footprint.landing(_p.under_middle(), _yaw)
		_said = 0
		_f.say(ALL_OF_IT.pick_random(), 3.6)
		_game.sfx.play("foot_peel", _p.head(), 2.0, 0.8)
	var over := smoothstep(0.0, LIFTS, t)
	var since := t - TOUCHES
	var sinks := _sinks(since)
	var height := lerpf(_from.y, _comes_down(t), over)
	var ahead := -Footprint.heel_way(_yaw)
	_f.body.ground = _ground + ahead * 0.5 * Kitchen.K * smoothstep(LIFTS, TOUCHES + GIVES, t)
	_f.body.look_at_point = _p.head()
	_f.body.smug = 1.0
	_f.body.toe_grip[1] = 0.0
	lay(_from.lerp(_spot, over), _yaw, _tilted * (1.0 - over), height)
	var skin := INF
	for i in 9:
		var out := 0.0 if i == 8 else NOSE
		skin = minf(skin, Footprint.under((_p.head() + Vector3(out, 0, 0).rotated(Vector3.UP, i * TAU / 8.0)) * Vector3(1, 0, 1), _f.body.feet[1] * Vector3(1, 0, 1), _yaw))
	_close_over(over >= 1.0)
	# Your head gives way before she gets there.
	_p.squashed = _comes_down(t + 0.15) + skin - NEAR - _p.global_position.y if over >= 1.0 else INF
	_p.flattened = sinks
	_p.fx.set_layer("shadow", 0.5 * smoothstep(LIFTS, TOUCHES, t))
	_p.fx.set_layer("grip", 0.6 * sinks, Color(0.3, 0.0, 0.03))
	_game.sfx.muffle(0.8 * smoothstep(LIFTS + 0.8, TOUCHES, t))
	if t >= TOUCHES - 1.2 and t - dt < TOUCHES - 1.2:
		_game.sfx.play("sole_press", _p.head(), 0.0, 0.85)
	if since < 0.0:
		return
	if since - dt < 0.0:
		_game.sfx.play("crush_slow", _p.head(), 4.0)
		_game.sfx.tread(_p.middle(), 3.0, 0.65)
		_p.marks.smear("dirt", minf(1.0, _p.marks.dirt + 0.3 * _f.dirt))
	_buzz(0.3 + 0.7 * sinks, 0.05)
	# Limb by limb.
	var n := int(since / (GIVES / ONE_BY_ONE.size()))
	if n < ONE_BY_ONE.size() and n != int((since - dt) / (GIVES / ONE_BY_ONE.size())):
		_p.health.damage(ONE_BY_ONE[n], 999.0 if n < 4 else 8.0, cause)
		_f.bloody(1, _p.under_middle(), 0.15)
	if since >= GIVES and not _p.health.dead:
		_f.bloody(1, _p.under_middle(), 0.6)
		_p.health.damage(BodyHealth.Part.THORAX, 999.0, cause)


## How far your ribs have given way. They hold for a moment, and then for another one.
func _sinks(since: float) -> float:
	return smoothstep(0.0, GIVES, since) * 0.8 + 0.2 * smoothstep(GIVES * 0.55, GIVES * 0.7, since)


## How high her flat sole is over the floor, once it hangs over you.
func _comes_down(t: float) -> float:
	return lerpf(lerpf(1.35 * Kitchen.K, THICKEST, smoothstep(LIFTS + 0.8, TOUCHES, t)), PRESSED, _sinks(t - TOUCHES))


const THICKEST := 0.44  # metres from the floor to her sole when it touches you
const PRESSED := 0.32
const ONE_BY_ONE := [BodyHealth.Part.L_LEG, BodyHealth.Part.R_ARM, BodyHealth.Part.R_LEG, BodyHealth.Part.L_ARM, BodyHealth.Part.STOMACH]
var _tilted := 0.0  # how far her toes were up before


# --- Her heel -------------------------------------------------------------

## The heel stands on one leg, the rest of her sole is all you see. Then she turns on it.
func _heel(t: float, there: float, height: float, on: float, dt: float) -> void:
	var n := clampi(int(t / TWIST), 0, TWISTS - 1)
	var part := clampf(t / TWIST - n, 0.0, 1.0)
	var hard := float(n + 1) / TWISTS
	var busy := on >= 1.0 and t > 0.0
	var gone := _p.health.is_crushed(BodyHealth.Part.L_LEG + leg)
	var bite := sin(part * PI) * hard if busy else 0.0
	var turn := TURNS * hard * sin(part * TAU) if busy else 0.0
	var thick: float = Footprint.THICK[BodyHealth.Part.L_LEG]
	var rests := lerpf(_shin().y + thick - 0.12, -0.02, 1.0 if gone else bite * 0.7)
	var tilt := HEEL_TILT * smoothstep(0.0, 0.5, there)
	var spot := _from.lerp(_spot, there)
	# It turns on the point of her heel, not on the middle of her foot.
	var heel := _heel_at(tilt).rotated(Vector3.UP, _yaw) * Vector3(1, 0, 1)
	spot += heel - heel.rotated(Vector3.UP, turn)
	lay(spot, _yaw + turn, tilt, height + rests * smoothstep(0.5, 1.0, there))
	_f.body.toe_grip[1] = on * (0.5 + 0.5 * sin(t * 3.0))
	if height > 0.0 and _said == 0:
		_said = 1
		_f.say(HEELS.pick_random(), 3.5)
	if not busy or _leaves >= 0.0:
		_p.fx.set_layer("grip", 0.0)
		return
	_p.fx.set_layer("grip", 0.2 + 0.45 * bite, Color(0.3, 0.0, 0.03))
	if int(t / 0.6) == int((t - dt) / 0.6):
		return
	var limb := BodyHealth.Part.L_LEG + leg
	_buzz(1.0, 0.4)
	_game.sfx.play("squelch", _shin(), -6.0, 0.6 - 0.1 * hard)
	_game.sfx.play("heel_turn", _shin(), lerpf(-2.0, 3.0, hard), Sfx.vary(0.7, 0.85))
	if n == TWISTS - 1 and part > 0.4 and not gone:
		# That was it.
		_p.health.damage(limb, 999.0, "her heel")
		_p.health.fractured[limb] = true
		_p.health.splinted[limb] = false
		_f.bloody(1, _shin() * Vector3(1, 0, 1), 0.3)
		_game.sfx.play("crush", _p.head(), 2.0, 0.9)
		_p.mind.hurt(10.0)
		_buzz(1.0, 1.0)
		_f.say(SNAPPED.pick_random(), 4.0)
	elif not gone:
		_p.health.damage(limb, minf(5.0 * hard, _p.health.hp[limb] - 2.0), "her heel")
		_game.sfx.play("grind", _shin(), -4.0, 1.0 - 0.2 * hard)


func _buzz(hard: float, seconds: float) -> void:
	for h in _p.hands:
		h.buzz(hard, seconds)


# --- Her spit -------------------------------------------------------------

## She bends over you, lets it hang from her lips so that you see it coming, and lets go.
func _spit(t: float, dt: float) -> void:
	const GATHERS := 2.0
	const LETS_GO := LANDS - 0.9
	_f.body.bend = 0.78 * smoothstep(0.0, 1.8, t) * (1.0 - smoothstep(SPIT - 1.6, SPIT, t))
	if t - dt <= 0.0:
		_f.say(SPITS.pick_random(), 3.0)
	_f.body.gape = 0.3 * smoothstep(GATHERS - 0.4, GATHERS, t) * (1.0 - smoothstep(LETS_GO, LETS_GO + 0.5, t))
	if t < GATHERS:
		return
	var lips := _f.body.mouth()
	var from := lips.origin + lips.basis.z.normalized() * 0.1 * Kitchen.K
	var face := _p.head()
	if _drop == null and t < LANDS:
		_drop = _bead(1.0)
		_string = _bead(1.0)
	if t < LETS_GO:
		var long := 1.3 * Kitchen.K * pow(clampf((t - GATHERS) / (LETS_GO - GATHERS), 0.0, 1.0), 2.0)
		_show(from, from + Vector3(0.05 * sin(t * 5.0), -long, 0), 0.12 * Kitchen.K * smoothstep(GATHERS, LETS_GO, t))
	elif t < LANDS:
		if t - dt < LETS_GO:
			_f.cut_in("Ptoo.", 1.2)
			_game.sfx.play("spit", _f.body.eye(), 2.0)
		var part := (t - LETS_GO) / (LANDS - LETS_GO)
		var at := (from + Vector3.DOWN * 1.3 * Kitchen.K).lerp(face, part)
		at.y = lerpf(from.y - 1.3 * Kitchen.K, face.y, part * part)
		_show(at + Vector3.UP * 0.9 * Kitchen.K * part, at, 0.12 * Kitchen.K)
	elif t - dt < LANDS:
		_drop.visible = false
		_string.visible = false
		var hid: bool = _c.eyes_covered()
		_p.goo.splat("saliva", 0.3 if hid else 1.0)
		_p.marks.smear("saliva")
		_p.mind.hurt(Marks.MOCKERY if hid else 2.0 * Marks.MOCKERY)
		_game.sfx.play("slap", _p.head(), 2.0, 0.6)
		_game.sfx.play("squelch", _p.head(), 0.0, 0.8)
		_buzz(1.0, 0.4)
		_said = 0
	elif t > LANDS + 1.0 and _said == 0:
		_said = 1
		_f.say((HIDDEN if _p.goo.covered() < 0.3 else HIT).pick_random(), 2.6)


## Thick and clear, hanging from there to there with the lump at the end.
func _show(top: Vector3, end: Vector3, size: float) -> void:
	var long := maxf(0.01, top.distance_to(end))
	var down := top.direction_to(end) if long > 0.02 else Vector3.DOWN
	var turn := Basis(Quaternion(Vector3.DOWN, down))
	_drop.global_transform = Transform3D(turn * Basis.from_scale(Vector3(1.0, 1.35, 1.0) * maxf(size, 0.01)), end)
	_string.global_transform = Transform3D(turn * Basis.from_scale(Vector3(size * 0.28, long * 0.55, size * 0.28)), top.lerp(end, 0.5))


func _bead(radius: float) -> MeshInstance3D:
	var out := Toon.ball(radius, Toon.mat(Color("dfe8e6"), 0.02))
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_c.add_child(out)
	return out
