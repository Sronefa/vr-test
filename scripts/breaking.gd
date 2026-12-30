class_name Breaking
extends UnderSole
## You have got away from her too often, and now it costs you an arm or a leg. She counts it
## out for you, she chooses, and she takes her time. Under her big toe it is ruined, and only
## her nursing can bring it back. Between her teeth it is gone for the rest of the run.
##
## How she does it depends on her mood: calm and explaining, angry with no count and no stop,
## bored with one stop after another, or obsessed and whispering. See Moods.due.

const COUNTS := 2.6  # seconds for each time that you got away
const MOST := 5  # of them, out loud
const CHOOSES := 3.6
const LAYS := 3.0  # seconds until her toe is on it
const BREAKS := 0.78  # how far down it gives
const LEAN := 1.15  # radians her heel is up
const HER := "her big toe, slowly"
const EATS := "her teeth"
const LIFTS := ["Up you come. By that one.", "Does it still hold? Let's see.", "Look how it dangles."]
const START := {
	"break": ["We need to talk about your running away.", "Come here. This is going to take a while."],
	"eat limb": ["You owe me something. I've been counting.", "I've thought about what it should cost you."],
}
const CHOICE := {
	"leg": ["It was this leg that ran, every time. So it's this one.", "Legs are for running. You have one too many."],
	"arm": ["This is the arm you climb with. I've watched it.", "You pull yourself up everywhere with this one. Not any more."],
}
const HOLDS := [["Lie flat. You can turn your head. Watch.", "This is what happens. I put my weight on it, and then it breaks."], ["Hold still. I want this to last.", "Finally something to do."],
	["You did this. YOU did this!", "No counting. You know what you did."], ["Shhh. I've got you. I've got you.", "You won't leave. You can't. Not after this."]]
const STOPS := ["Or shall I stop?", "Hm. No. Wait.", "Did you think that was it?", "You can breathe for a moment."]
const GOES_ON := ["No.", "Just kidding.", "And down again.", "I only wanted to see your face."]
const CRACKS := ["There it goes.", "Did you hear that?", "And that was one."]
const GRINDS := ["Not done. There are still big pieces.", "Now it can't grow back together.", "It gets so soft."]
const OPENS := ["Look. Only this one. The rest of you I'm keeping.", "I haven't had lunch yet, you know.", "I want to have a part of you with me. Always."]
const SWALLOWS := ["Mmh. That one's mine now.", "Gone. You can't get that one back.", "You taste like running away."]
const PINCHES := ["Shh. I'm holding it shut. You're not allowed to leak.", "My finger's on it. See? It stops."]

var limb := BodyHealth.Part.L_LEG
var maw: Maw
var _chosen := false
var _mood := 0
var _tales: Array = []
var _phases: Array = []  # [name, seconds, from, to], one after the other
var _now_in := ""
var _n := -1
var _since := 0.0  # in that phase
var _broken := false
var _chews := 0


func acts() -> Array:
	return ["break", "eat limb"]


func lines(what: String) -> Array:
	return START[what]


func possible(what: String) -> bool:
	return _p.health.limbs() > 0 and (what == "eat limb" or _f.body.rig != null)


## Which limb, and whether she is hungry enough for it. One that she has ruined already is no
## use to anyone, so that one she eats.
func decide() -> String:
	pick(_f.moods.to_blame())
	_chosen = true
	var likely := 0.12
	if _f.hungry:
		likely += 0.25
	if _f.moods.is_now(Moods.OBSESSED):
		likely += 0.45
	if _p.health.is_crushed(limb) or randf() < likely or not possible("break"):
		return "eat limb"
	return "break"


## Never up to you.
func pick(kind: String) -> void:
	var h := _p.health
	var arms := [BodyHealth.Part.L_ARM, BodyHealth.Part.R_ARM]
	var legs := [BodyHealth.Part.L_LEG, BodyHealth.Part.R_LEG]
	var left: Array = (arms if kind == "arm" else legs).filter(func(i: int) -> bool: return not h.gone[i])
	if left.is_empty():
		left = (arms + legs).filter(func(i: int) -> bool: return not h.gone[i])
	var whole := left.filter(func(i: int) -> bool: return not h.is_crushed(i))
	limb = (left if whole.is_empty() else whole).pick_random()


func _is_arm() -> bool:
	return limb < BodyHealth.Part.L_LEG


func start(what: String) -> void:
	super("ceiling " + what)  # nothing of theirs but the counters
	var asked := _c.asked_for()
	if not _chosen:
		pick(asked if asked != "" else _f.moods.to_blame())
	_chosen = false
	_side = (limb - BodyHealth.Part.L_ARM) % 2
	way = "hand" if _is_arm() else "leg"
	_mood = _f.moods.now()
	_tales = _f.moods.tales.slice(-MOST)
	_broken = false
	_chews = 0
	_n = -1
	_now_in = ""
	_since = 0.0
	_phases = _plan_it(what)


## The whole of it, by her mood.
func _plan_it(what: String) -> Array:
	var out := [["warns", 3.4, 0.0, 0.0]]
	if _mood != Moods.ANGRY and not _tales.is_empty():
		out.append(["counts", COUNTS * _tales.size() + 0.6, 0.0, 0.0])
	out.append(["chooses", CHOOSES, 0.0, 0.0])
	out.append(["lays", LAYS, 0.0, 0.0])
	var stops: int = [1, 3, 0, 1][_mood]
	var slow: float = [1.0, 0.85, 0.8, 1.35][_mood]
	for i in stops:
		out.append(["weighs", (8.0 if i == 0 else 5.0) * slow, 0.0, BREAKS - 0.16])
		out.append(["stops", 3.2, BREAKS - 0.16, 0.0])
	out.append(["weighs", 9.0 * slow, 0.0, 1.0])
	if what == "break":
		out.append(["grinds", 5.5, 1.0, 1.0])
		out.append(["leaves", 2.2, 1.0, 1.0])
	else:
		out.append(["chews", 7.5, 1.0, 1.0])
		out.append(["swallows", 3.0, 1.0, 1.0])
		out.append(["pinches", 5.0, 1.0, 1.0])
	return out


func clear() -> void:
	super()
	if maw != null:
		maw.close()
		maw.queue_free()
		maw = null
	_p.one_leg = -1
	_p.legs_up = 0.0
	_f.body.chewing = false
	_p.fx.set_layer("grip", 0.0)
	_game.sfx.muffle(0.0)


func run(what: String, dt: float) -> void:
	_t = _c.time
	press.fresh()
	_since += dt
	if _n < 0 or _since >= _phases[_n][1]:
		_n += 1
		_since = 0.0
		if _n >= _phases.size():
			_n = _phases.size() - 1
			_finish(what)
			return
		_now_in = _phases[_n][0]
		_begin_phase(what)
	var part := clampf(_since / float(_phases[_n][1]), 0.0, 1.0)
	if _now_in == "counts":
		_count_out(dt)
	var down: float = lerpf(_phases[_n][2], _phases[_n][3], smoothstep(0.0, 1.0, part) if _now_in != "stops" else smoothstep(0.0, 0.35, part))
	_f.body.look_at_point = _p.head()
	_f.body.smug = 1.0
	if what == "break":
		_run_toe(down, part, dt)
		press.send()
	else:
		_run_teeth(down, part, dt)


func _begin_phase(what: String) -> void:
	match _now_in:
		"chooses":
			_f.say(CHOICE["arm" if _is_arm() else "leg"].pick_random(), 3.4)
		"lays":
			_f.say(HOLDS[_mood].pick_random() if what == "break" else OPENS.pick_random(), 3.6)
			_game.hint("You can only turn your head.", 4.0)
		"stops":
			_f.say(STOPS.pick_random(), 2.6)
			_f.voice.utter("breath_out")
		"weighs":
			if _phases[_n - 1][0] == "stops":
				_f.say(GOES_ON.pick_random(), 2.2)
		"grinds":
			_f.say(GRINDS.pick_random(), 3.5)
		"swallows":
			_game.sfx.play("gulp", _f.body.eye(), 3.0, 0.9)
			_f.say(SWALLOWS.pick_random(), 3.0)
		"pinches":
			_f.say(PINCHES.pick_random(), 3.5)
		"leaves":
			_from[1] = _now(1)


## Each time that you got away, one by one, and her toe taps the floor for it.
func _count_out(dt: float) -> void:
	var n := int(_since / COUNTS)
	if n >= _tales.size():
		return
	if n != int((_since - dt) / COUNTS) or _since - dt <= 0.0:
		var t: Array = _tales[n]
		var room: String = Tricks.ROOMS.get(int(t[1]), "the hallway")
		_f.cut_in("%s. Day %d, %s. You %s." % [["One", "Two", "Three", "Four", "Five"][n], t[2], room, t[0]], 2.3)
		_game.sfx.play("pat", _f.body.feet[1], 2.0, 0.6)
		_buzz(0.4, 0.1)
	_f.body.toe_grip[1] = 0.6 * maxf(0.0, 1.0 - fmod(_since, COUNTS) * 2.0)


## Only the hand on that side feels it.
func _shake(hard: float, seconds: float) -> void:
	for h in _p.hands:
		h.buzz(hard * (1.0 if h.index == _side else 0.25), seconds)


func _gives(what: String, there: Vector3) -> void:
	_broken = true
	_f.moods.settled()
	_f.past.note("took_limb")
	_game.sfx.play("bone", there, 4.0, 0.8)
	_game.sfx.play("crush", there, 1.0, 0.95)
	_shake(1.0, 1.2)
	_p.mind.hurt(12.0)
	if what == "break":
		_p.health.ruin(limb, HER)
		_f.bloody(1, there * Vector3(1, 0, 1), 0.3)
		_f.cut_in(CRACKS.pick_random(), 2.5)
	else:
		_p.health.lose(limb, EATS)


func _pressing(down: float, there: Vector3, sound: String, dt: float) -> void:
	_p.fx.set_layer("grip", 0.45 * maxf(0.0, down) * (0.85 + 0.15 * sin(_t * 7.0)), Color(0.3, 0.0, 0.03))
	if down <= 0.05 or int(_t / 0.8) == int((_t - dt) / 0.8):
		return
	_shake(0.25 + 0.75 * down, 0.35)
	if _broken:
		_game.sfx.play("grind", there, lerpf(-6.0, 1.0, down), Sfx.vary(0.7, 0.9))
		return
	_game.sfx.play("strain", there, lerpf(-8.0, 3.0, down), Sfx.vary(0.85, 1.05) - 0.2 * down)
	_game.sfx.play(sound, there, lerpf(-10.0, -1.0, down), 1.1 - 0.3 * down)
	if _p.health.hp[limb] > 6.0:
		_hurt(limb, 3.0 * down, HER if sound == "nail_dig" else EATS)


func _finish(what: String) -> void:
	_c._finish(-0.4, -0.5)
	if what == "break":
		_game.hint("Ruined. No splint will help that.\nOnly she could mend it, and she rarely bothers.", 8.0)
	else:
		_game.hint("It is gone.", 6.0)


# --- Under her big toe ----------------------------------------------------

func _run_toe(down: float, part: float, dt: float) -> void:
	var yaw := _f.body.yaw
	var lay := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, ROLL) * Basis(Vector3.RIGHT, -LEAN)
	var ahead := -Footprint.heel_way(yaw)
	if _t - dt <= 0.0:
		_home = _f.body.feet[1]
		_c._hold()
		if _is_arm():
			_p.prone_dir = -ahead
			_p._set_prone(true, -ahead)
			_middle = _p.head() * Vector3(1, 0, 1) - ahead * 0.62 + Vector3.UP.cross(-ahead) * (0.16 if _side == 0 else -0.16)
			_middle.y = _p.global_position.y + 0.05
		else:
			_p.lie_back(-ahead)
		_p.active = true
		_tip = _toe_tip(lay)
	if _is_arm():
		_p.hands[_side].trapped = _middle
	if _now_in in ["warns", "counts", "chooses"]:
		return
	var grinds := _now_in == "grinds"
	var twist := 0.2 * sin(_since * 2.6) * smoothstep(0.0, 0.6, _since) if grinds else 0.05 * sin(_t * 2.1) * down
	var thick: Vector2 = THICK[way]
	var there := _under_nail()
	there.y = _p.global_position.y + lerpf(thick.x + 0.02, thick.y, down)
	var turned := Basis(Vector3.UP, twist) * lay
	var goal := Transform3D(turned, there - turned * _tip)
	press.spare_hands()
	press.spare_eyes(-ahead, 0.9)
	if _now_in == "leaves":
		_step_back(_since)
		_p.fx.set_layer("grip", 0.0)
		return
	if _now_in == "lays":
		_swing(1, goal, part, 1.2 * Kitchen.K)
		_lean_on(part)
		return
	_put_foot(1, goal)
	_lean_on(1.0)
	_pressing(down, there, "nail_dig", dt)
	if down >= BREAKS and not _broken:
		_gives("break", there)


# --- Between her teeth ----------------------------------------------------

## Only that limb goes in. You hang in front of her face and see all of it.
func _run_teeth(down: float, part: float, dt: float) -> void:
	if maw == null:
		maw = Maw.new(_f, _p.camera)
		_c.add_child(maw)
		Layers.in_blur(maw, 0.5)
	maw.threads = false
	maw.tick(dt)
	var level: Vector3 = _p.head() + (_f.body.eye() - maw.global_position).project(Vector3.UP)
	var side := -1.0 if _side == 0 else 1.0  # yours, seen from her: x points to her left
	var near := Vector3(0, 0.14, 2.3 if _now_in in ["swallows", "pinches", "warns", "counts"] else 1.15)
	var there := Vector3(-side * 0.05, 0.2, 0.22) if _is_arm() else Vector3(0, 0.22, 0.3)
	var in_ := 0.0
	match _now_in:
		"lays": in_ = smoothstep(0.35, 1.0, part)
		"weighs", "stops": in_ = 1.0
		"chews": in_ = 1.0 - smoothstep(0.0, 0.2, part)
	# You hang a bit to one side, and she must not turn after that, or she would never stop.
	_f.body.look_at_point = level - (maw.at(Vector3(there.x * in_, 0, 0)) - maw.at(Vector3.ZERO))
	if _now_in in ["chooses", "lays"]:
		_p.one_leg = -1 if _is_arm() else _side
		_p.legs_up = 0.0 if _is_arm() else 1.0
	if _is_arm():
		# Your arm goes where she wants it.
		var hand := _p.hands[_side]
		var at := maw.at(Vector3(there.x, 0.0, lerpf(0.55, -0.14, in_)))
		hand.trapped = at if _now_in in ["chooses", "lays", "weighs", "stops"] else null
	_c.fingers().bring(maw.at(near.lerp(there, in_)), dt, 3.0 + 4.0 * in_)
	match _now_in:
		"lays":
			maw.gape = smoothstep(0.0, 0.35, part)
			maw.lick(Vector3(0.12 * sin(_t * 3.0), 0.0, 0.1), Vector3(sin(_t * 3.0), 0.4, 0.6), 5.0)
			if _since - dt <= 0.0:
				_f.voice.utter("breath_out")
				_shake(0.3, 0.6)
			return
		"weighs", "stops":
			# Her tongue holds it in place, and her teeth close.
			_wrap(_t)
			maw.gape = lerpf(0.62, 0.2, clampf(down, 0.0, 1.0))
			maw.bite = 0.85 * clampf(down, 0.0, 1.0)
			var on := maw.at(Vector3(there.x, 0, -0.1))
			_pressing(down, on, "squelch", dt)
			if _now_in == "weighs" and _since - dt <= 0.0:
				_p.marks.smear("saliva", _p.marks.saliva + 0.3)
			if down >= BREAKS and not _broken:
				_gives("eat limb", on)
				_p.one_leg = -1
				_p.legs_up = 0.0
				_since = _phases[_n][1]
			return
		"chews":
			maw.gape = 0.0
			maw.bite = 0.0
			maw.rest()
			_f.body.chewing = true
			_p.fx.set_layer("grip", 0.2, Color(0.4, 0.0, 0.03))
			if int(_since / 0.95) != _chews:
				_chews = int(_since / 0.95)
				_game.sfx.play("chew", maw.at(Vector3(0, 0, 0.1)), 1.0, Sfx.vary(0.85, 1.05))
		"swallows":
			_f.body.chewing = false
			_f.hungry = false
		"pinches":
			# Her fingers move over to what is left of it, and close.
			_p.held_by = limb
			_p.fx.set_layer("grip", 0.0)
			if _since >= 1.2 and _since - dt < 1.2:
				_p.health.bandage(limb)
				_game.sfx.play("squelch", _p.middle(), -3.0, 0.8)
				_shake(0.9, 0.8)
			if part > 0.85:
				_p.held_by = -1


## Around it, and over it.
func _wrap(t: float) -> void:
	maw.ripple = 1.0
	var a := t * 2.0
	maw.lick(Vector3(0.17 * sin(a), 0.02 + 0.12 * sin(a * 0.5) * sin(a * 0.5), 0.16 + 0.05 * cos(a)), Vector3(0.8 * cos(a), 0.6, 0.5), 5.0)
