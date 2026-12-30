class_name Finish
extends InHand
## You fell, you can't get up, and she stands over you. What is broken she doesn't keep, so
## there are only three ways this goes: under her foot, into her mouth, or squeezed and
## dropped in the toilet. Her mood picks one, and none of them is quick.

const ENDS := ["crush", "eat", "toilet"]
const STAND := 4.6  # layout units from her to you when she puts her foot on you
const TWISTS := 5
const TWIST := 2.5  # seconds
const EASE := 1.1  # and between two of them she lets you breathe
const TURN_FOOT := 0.3  # radians to either side
const HIGH := 5.5
const SQUISH := 9.0
const PACE_THERE := 8.0
const AT_TOILET := Vector3(63.5, 0, -0.4)

const FOUND := ["Oh. Oh no. Look at you.", "Did that hurt? It LOOKED like it hurt.", "You're all broken. What am I supposed to do with that?"]
const LINES := {
	"crush": ["I could help you. Or... no.", "You're not getting up, are you? Good.", "Hold still. Oh, right. You have to."],
	"eat": ["You know, I haven't had a snack yet.", "Waste not, want not~", "Well, I can't just leave food on the floor."],
	"toilet": ["Eww, you're leaking. Come here.", "Broken things go in the trash. You're not even worth a bag.", "Let's see how much is left in there."],
}
const TWISTING := ["Do you feel that? That's just my toes.", "Shhh. Slowly.", "Like putting out a cigarette~", "Still in there?", "You crunch. How cute."]
const SQUEEZING := ["Pop, or crunch? Let's find out.", "You're so SOFT.", "Ew. Ew! It's on my fingers!"]
const THERE := ["You can't lie around on my floor like that.", "Almost there. Any last words? No? Didn't think so.", "I'd bury you, but that's so much work."]
const FLOATING := ["Look, it floats!", "Aww. Don't look at me like that."]

static var last := ""  # never twice in a row

var how := ""
var doom := "swallowed"  # what her mouth does with you
var steps: Array[String] = []
var _base := Vector3.ZERO  # where her foot rests on you
var _pivot := Vector3.ZERO
var _yaw := 0.0
var _from_foot := Vector3.ZERO
var _said := 0
var _count := 0
var _fall_from := Vector3.ZERO


## What she feels like doing with you.
static func pick(game: Node3D) -> String:
	var f: Friend = game.friend
	var p: Player = game.player
	var likely := {crush = 1.0, eat = 1.0, toilet = 1.0}
	if f.captured_count > 0 or f._since_hunt < 90.0:
		likely.crush += 1.5  # you have been trouble
	if f.hungry or f.life.meals().any(func(m: float) -> bool: return absf(game.clock / Needs.DAY - m) < 0.07):
		likely.eat += 1.5
	if p.marks.messy():
		likely.toilet += 1.0
		likely.eat = 0.4
	if p.global_position.y > 1.5 or game.kitchen.is_covered(p.global_position):
		likely.crush = 0.0  # no room for her foot
	if likely.has(last):
		likely[last] *= 0.3
	var luck: float = randf() * (likely.crush + likely.eat + likely.toilet)
	for end: String in ENDS:
		luck -= likely[end]
		if luck <= 0.0:
			return end
	return "eat"


## `held`: she has picked you up already.
func begin(end: String, held := false) -> void:
	how = end
	last = end
	_quieten()
	steps.assign(["look"])
	match how:
		"crush": steps.append_array(["over you", "foot"])
		"eat": steps.append_array(["beside", "reach", "close", "lift", "taste"])
		"toilet": steps.append_array(["beside", "reach", "close", "lift", "squish", "there", "over bowl", "drop", "float", "flush"])
	if held:
		steps = steps.slice(steps.find("lift") + 1)
		seize(_f.body.ground, _f.body.yaw)
		say(LINES[how])
	else:
		say(FOUND)
	_next()


## From the middle of it: something else has brought you there already.
func go_on(step: String, fate: String) -> void:
	how = "toilet" if step == "drop" else "eat"
	last = how
	var head := _p.head()
	_quieten()
	_p.held = false
	_eyes = _f.body.eye().y
	take_hold()
	put_head(head)
	doom = fate
	steps.assign(["drop", "float", "flush"] if step == "drop" else ["taste"])
	_next()


func _quieten() -> void:
	_p.free_from_pin()
	_p.active = false
	_p.is_pinned = true
	_p.fx.clear()
	_game.sfx.muffle(0.0)
	_game.sfx.set_loop(_game.sfx.heart, true, -4.0, 1.2)
	_f.enabled = false
	_f.pin = null
	_f._path.clear()
	_f._set_state(Friend.State.IDLE)


func run(dt: float) -> void:
	time += dt
	_f._grace = 1.0
	_f.body.smug = 1.0
	doors(dt)
	if _do(steps[0], dt) and steps.size() > 1:
		steps.pop_front()
		_next()


func clear() -> void:
	let_go()
	_p.in_water = false
	_f.body.reach_point = null
	_f.body.chewing = false
	_f.body.toe_grip[1] = 0.0
	_f._path.clear()
	for layer: String in ["carried", "grip", "shadow", "water"]:
		_p.fx.set_layer(layer, 0.0)
	_game.sfx.muffle(0.0)
	_game.sfx.set_loop(_game.sfx.heart, false)
	if is_instance_valid(_game.kitchen.toilet_water):
		_game.kitchen.toilet_water.scale = Vector3.ONE * Kitchen.K
		_tint_water(0.0)
		_game.kitchen.toilet_water.position = Bathroom.BOWL * Kitchen.K


func _next() -> void:
	_open = _game.kitchen.way_out(_p.global_position)
	_said = 0
	_count = 0
	_fresh()
	match steps[0]:
		"over you":
			_spot = _in_front(STAND)
			say(LINES.crush)
		"beside":
			_spot = _in_front(APART)
			say(LINES[how])
		"foot":
			_yaw = _f.body.yaw
			_from_foot = _f.body.feet[1]
			_p.lie_back(_f.body.ground - _p.global_position)
			_base = _c.trample.on_chest(_yaw)
			_pivot = _p.head() * Vector3(1, 0, 1) - _p.prone_dir * 1.5
		"taste":
			_c.tasting.doom = doom
			_c.begin_act("taste")
		"there":
			_f._path = _route(_f.body.ground, AT_TOILET * Kitchen.K)
			say(THERE)
		"drop":
			let_go()
			_p.is_pinned = true
			_fall_from = _p.global_position
			_p.in_water = true


func _do(step: String, dt: float) -> bool:
	if step not in ["there", "taste"]:
		_f.body.look_at_point = _p.head()
	_p.fx.set_layer("carried", move_toward(_p.fx.narrow_of("carried"), 0.35 if _p.held and step != "taste" else 0.0, dt * 0.6))
	match step:
		"look":
			_f._walk(dt, 0.0)
			_f._face(_p.global_position, dt)
			return time > 3.2
		"over you", "beside": return step_beside(dt) and time > 2.5
		"reach": return reach_for_you(dt)
		"close": return close_fingers(dt)
		"lift": return lift(dt)
		"foot": _under_her_foot(dt)
		"taste":
			_c.perform("taste", dt)
			hold(dt, _c.pinching)
		"squish": return _squish(dt)
		"there": return _go_there(dt)
		"over bowl": return _over_the_bowl(dt)
		"drop": return _fall_in()
		"float": return _float(dt)
		"flush": _flush(dt)
	return false


## Where she fits at that distance from you, as near to where she stands now as there is.
func _in_front(far: float) -> Vector3:
	var at: Vector3 = _game.kitchen.way_out(_p.global_position) * Vector3(1, 0, 1)
	if at.distance_to(_f.body.ground) > 5.5 * Kitchen.K and at.distance_to(_f.body.ground) < 9.0 * Kitchen.K and far == APART \
			or _p.global_position.y > LOW * Kitchen.K:
		return _f.body.ground
	var best := Vector3.INF
	for i in 24:
		var p := at + Vector3(0, 0, far * Kitchen.K).rotated(Vector3.UP, i * TAU / 24.0)
		if _game.kitchen.can_stand(p) and Kitchen._between_walls(p) == Kitchen._between_walls(at) \
				and p.distance_to(_f.body.ground) < best.distance_to(_f.body.ground):
			best = p
	return best if best != Vector3.INF else _beside(at)


## It has to hurt, but it isn't over before she says so.
func _hurt(part: int, amount: float, source: String) -> void:
	if part in [BodyHealth.Part.HEAD, BodyHealth.Part.THORAX]:
		amount = minf(amount, _p.health.hp[part] - 3.0)
	_p.health.damage(part, amount, source)


func _kill(source: String) -> void:
	if not _p.health.dead:
		_p.health.damage(BodyHealth.Part.THORAX, 999.0, source)


# --- Under her foot -------------------------------------------------------

## It hangs over you, it comes down on your legs and your belly, and then she turns it, to
## and fro, a little harder every time.
func _under_her_foot(dt: float) -> void:
	const RAISE := 1.8
	const HANG := 3.5
	const LOWER := 2.6
	var down := time - RAISE - HANG - LOWER
	var press := smoothstep(RAISE + HANG, RAISE + HANG + LOWER, time)
	var foot := _base
	var turn := 0.0
	_f._speed = 0.0
	if time < RAISE:
		var t := smoothstep(0.0, 1.0, time / RAISE)
		foot = _from_foot.lerp(_base, t)
		foot.y = HIGH * Kitchen.K * sin(t * PI / 2.0)
	elif down < 0.0:
		foot.y = lerpf(HIGH * Kitchen.K, 0.0, press)
	else:
		var cycle := TWIST + EASE
		var n := int(down / cycle)
		var t := fmod(down, cycle)
		var hard := minf(1.0, float(n + 1) / TWISTS)
		var bites := sin(clampf(t / TWIST, 0.0, 1.0) * PI)
		turn = TURN_FOOT * hard * sin(clampf(t / TWIST, 0.0, 1.0) * TAU)
		foot.y = -0.12 * bites * hard  # further into you
		_p.fx.set_layer("grip", (0.2 + 0.35 * hard) * bites, Color(0.28, 0.0, 0.03))
		if int(t / 0.6) != int((t - dt) / 0.6) and t < TWIST:
			_grind(hard)
		if n >= TWISTS:
			_p.fx.set_layer("grip", 0.0)
			_c.trample.crush_whole(down - cycle * TWISTS, dt, "ground into the floor under her bare foot")
			return
	if press > 0.0:
		_f.body.toe_grip[1] = press * (0.5 + 0.5 * sin(time * 3.0))
	_p.fx.set_layer("shadow", 0.25 * smoothstep(0.0, RAISE + HANG, time))
	_game.sfx.muffle(press * 0.45)
	var line := 0 if time < RAISE else int((time - RAISE) / 4.2) + 1
	if line > _said and _f.quiet(0.4):
		_said = line
		say(TWISTING, 3.6)
	var high := foot.y
	if down < 0.0:
		_c.trample.measure(_base, _yaw)
	foot = _pivot + (foot - _pivot).rotated(Vector3.UP, turn)
	var lean: float = _c.trample.leans(SOFT + maxf(0.0, -high)) + Trample.TILT * smoothstep(1.0, 4.0, high / Kitchen.K)
	lean = _c.trample.spare_face(foot, _yaw + turn, lean, press)
	_c.trample.lay(foot, _yaw + turn, lean * smoothstep(0.0, RAISE * 0.4, time), maxf(0.0, high))
	_c.trample._close_over(press > 0.0)


const SOFT := 0.1  # metres of you that sink into her sole when it only lies on you


func _grind(hard: float) -> void:
	_count += 1
	const WHERE := [BodyHealth.Part.L_LEG, BodyHealth.Part.R_LEG, BodyHealth.Part.STOMACH, BodyHealth.Part.L_ARM, BodyHealth.Part.R_ARM]
	_hurt(WHERE[_count % WHERE.size()], lerpf(6.0, 22.0, hard), "her bare foot, slowly")
	_hurt(BodyHealth.Part.THORAX, 4.0 * hard, "her bare foot, slowly")
	_game.sfx.play("crush" if _count % 4 == 0 else "grind", _p.head() - _p.prone_dir, -5.0 + 5.0 * hard, randf_range(0.8, 1.0))
	_f.bloody(1, _p.under_middle(), 0.25 * hard)
	buzz(0.5 + 0.5 * hard, 0.35)


# --- Between her fingers, and down ----------------------------------------

func _squish(dt: float) -> bool:
	_f._walk(dt, 0.0)
	put_head(head_now().lerp(_carried(), minf(1.0, dt * 2.0)))
	var t := clampf((time - 1.0) / SQUISH, 0.0, 1.0)
	var wave := 0.5 - 0.5 * cos(t * TAU * 4.0)
	hold(dt, 1.0 + (0.08 + 0.17 * t) * wave)
	_p.fx.set_layer("grip", (0.25 + 0.4 * t) * wave, Color(0.32, 0.01, 0.04))
	if _said < 3 and time > 1.0 + _said * 3.4:
		_f.say(SQUEEZING[_said], 3.0)
		_said += 1
	if time > 1.0 and t < 1.0 and int(t * 4.0) != int((time - dt - 1.0) / SQUISH * 4.0):
		_game.sfx.play("fist", _p.head(), 0.0, Sfx.vary(0.85, 0.95))
	if wave > 0.6 and int(time / 0.45) != int((time - dt) / 0.45):
		_count += 1
		_hurt(BodyHealth.Part.STOMACH + _count % 5, lerpf(5.0, 24.0, t), "her fingers")
		_hurt(BodyHealth.Part.THORAX, 4.0 * t, "her fingers")
		_game.sfx.play("bone" if _count % 2 == 0 else "squelch", _p.head(), -4.0, randf_range(0.8, 1.1))
		buzz(1.0, 0.3)
	if time < SQUISH + 1.6:
		return false
	_p.fx.set_layer("grip", 0.0)
	return true


func _go_there(dt: float) -> bool:
	_f.body.look_at_point = _p.head() if fmod(time, 7.0) < 3.0 else _f.body.ground + _forward() * 30.0 * Kitchen.K + Vector3(0, _eyes, 0)
	if time > 6.0 * (_said + 1) and _f.quiet(0.4):
		_said += 1
		say(THERE)
	return carry(dt, PACE_THERE * Kitchen.K * smoothstep(0.0, 1.5, time)) and turn_to(0.0, dt)


## Out over the open bowl. There is time to look down.
func _over_the_bowl(dt: float) -> bool:
	const OUT := 3.0
	var t := smoothstep(0.0, 1.0, time / OUT)
	_f._walk(dt, 0.0)
	_f.body.crouch = 0.25 * t
	_f._crouch_goal = 0.25 * t
	var to := Bathroom.BOWL * Kitchen.K + Vector3(0, 7.0 * Kitchen.K, 0)
	_p.global_position = _from.lerp(to, t)
	hold(dt)
	if _said == 0 and time > 1.0:
		_said = 1
		_f.say("Bye-bye, little mess.", 3.5)
	return time > OUT + 1.6


func _surface() -> Vector3:
	return Bathroom.BOWL * Kitchen.K - Vector3(0, 0.12, 0)


func _fall_in() -> bool:
	var to := _surface()
	_p.global_position = Vector3(lerpf(_fall_from.x, to.x, minf(1.0, time)), maxf(to.y, _fall_from.y - 4.9 * time * time), lerpf(_fall_from.z, to.z, minf(1.0, time)))
	if _p.global_position.y > to.y:
		return false
	_p._blink = 1.6
	_p.marks.rinse(4.0)
	_game.sfx.play("splash", to, 4.0)
	_p.lie_back(Vector3.BACK)
	buzz(1.0, 0.4)
	return true


func _float(dt: float) -> bool:
	_f._walk(dt, 0.0)
	_p.global_position = _surface() + Vector3(0.25 * sin(time * 0.5), 0.05 * sin(time * 1.7), 0.2 * sin(time * 0.37))
	_p.fx.set_layer("water", 0.25, Color(0.05, 0.16, 0.22))
	_tint_water(0.45 * smoothstep(0.0, 6.0, time))
	if _said < FLOATING.size() and time > 0.6 + 3.4 * _said:
		_f.say(FLOATING[_said], 3.2)
		_said += 1
	# Her hand goes to the button.
	_f.body.reach_point = _f.body.hand_rest().lerp(Bathroom.BUTTON * Kitchen.K, smoothstep(5.5, 7.4, time))
	return time > 7.6


func _tint_water(red: float) -> void:
	if is_instance_valid(_game.kitchen.toilet_water):
		_game.kitchen.toilet_water.material_override.albedo_color = Bathroom.WATER.lerp(Color(0.5, 0.1, 0.12, 0.75), red)


## Round and round, faster and lower. Your view never turns with it.
func _flush(dt: float) -> void:
	const LONG := 7.0
	if time - dt <= 0.0:
		_game.sfx.play("flush", _surface(), 6.0)
		_f.say("Whee~", 2.5)
	var t := clampf(time / LONG, 0.0, 1.0)
	var wide := sin(minf(1.0, time / 1.5) * PI / 2.0) * lerpf(1.7, 0.1, t) * Kitchen.K
	var angle := 2.0 * TAU * t * t + TAU * 0.6 * t
	var sink := smoothstep(0.35, 1.0, t)
	_p.global_position = _surface() + Vector3(sin(angle) * wide, -1.1 * Kitchen.K * sink, cos(angle) * wide * 1.1)
	var water: Node3D = _game.kitchen.toilet_water
	water.scale = Vector3.ONE * Kitchen.K * lerpf(1.0, 0.5, sink)
	water.position.y = Bathroom.BOWL.y * Kitchen.K - 1.0 * Kitchen.K * sink
	_f.body.reach_point = null if time > 1.0 else _f.body.reach_point
	_p.fx.set_layer("water", lerpf(0.25, 0.92, sink), Color(0.05, 0.16, 0.22).lerp(Color.BLACK, sink))
	_game.sfx.muffle(sink)
	buzz(0.3 + 0.6 * t, 0.05)
	if t >= 1.0:
		_kill("flushed down her toilet")
