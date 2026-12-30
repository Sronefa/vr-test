class_name Toy
extends Owning
## No arms and no legs left. She doesn't let you die, and you can't leave: you are her toy now,
## for as long as you look at it. Her day decides what you are used for: in her shoe and on her
## ankle, squeezed in her fist and kneaded under her feet, stuffed with what she doesn't want,
## dragged over the floor as a rag, and tied into her sock for the night. Your mind stays clear.
## You cry, until she has had enough of that as well.

const TONGUE_AFTER := 2  # days, and two warnings
const LEAST := 45.0  # percent of food and water at which she feeds you
const HP := 0.75  # what you always have left of your chest before she begins
## What she does with you, by the time of her day: until when, and what.
const DAY := [[0.22, ["shoe", "leash", "leash"]], [0.5, ["squeeze", "book", "cramp", "leash", "squeeze"]], [0.68, ["rag", "squeeze", "book"]], [1.0, ["cramp", "rag", "squeeze", "stare"]]]
const HUSH := [["Stop that crying. I can't hear my show.", "You're loud. I don't like loud things."],
	["That was the last time. One more sound, and it comes out.", "I've told you before. I won't tell you again."]]
const QUIET_NOW := ["So quiet. I like you much better like this.", "What was that? Nothing? I thought so."]
const TEASES := ["Do you want to go home? Just say so.", "Say stop, and I'll stop. No?", "What was your name again? Go on. Tell me.", "Are you hungry? You only have to ask."]
const SAYS := {
	"stuffed": ["Open up. I won't have you starve.", "Leftovers. That's what you're for."],
	"tongue": ["I warned you. Twice.", "Open wide. This is the last thing you'll have to say."],
}

var on := false
var days := 0
var warned := 0
var _tease_in := 20.0
var _lump: MeshInstance3D


func acts() -> Array:
	return ["stuffed", "tongue"]


func lines(what: String) -> Array:
	return SAYS[what]


func possible(_what: String) -> bool:
	return true


func prepare(_what: String) -> void:
	pass


func begin() -> void:
	if on:
		return
	on = true
	_p.health.endless = true
	_c.next = ""
	_c.forfeit = ""
	_game.hint("Nothing of you can hold on or walk any more.\nThere is no way out of this one.", 9.0)


## A night has gone by.
func slept() -> void:
	if on:
		days += 1
		_f.quiet_with_you = minf(0.85, 0.14 * days)


## Always: you stay alive and awake.
func live(dt: float) -> void:
	if not on:
		return
	var h := _p.health
	h.endless = true
	for part: int in [BodyHealth.Part.THORAX, BodyHealth.Part.STOMACH, BodyHealth.Part.HEAD]:
		h.hp[part] = maxf(h.hp[part], BodyHealth.MAX_HP[part] * (0.35 if _c.act != "" else HP))
	h.blood = maxf(h.blood, 3.2)
	for what: String in ["food", "water"]:
		_p.needs.level[what] = maxf(_p.needs.level[what], 12.0)
	_p.mind.level = maxf(_p.mind.level, _p.mind.most * 0.5)
	_p.mind.broken = false
	if _c.act != "":
		return
	_tease_in -= dt
	if _tease_in < 0.0:
		_tease_in = randf_range(35.0, 80.0)
		_p.voice.cry("cry")


func choose() -> String:
	_c.why = "YOU ARE HER TOY"
	var level: Dictionary = _p.needs.level
	if days >= TONGUE_AFTER and warned >= 2 and not _p.voice.mute:
		return "tongue"
	if minf(level.food, level.water) < LEAST and _c.last_act != "stuffed":
		return "stuffed"
	var now: float = _game.clock / Needs.DAY
	for part: Array in DAY:
		if now < part[0]:
			_p.marks.collar = true  # the thread needs something to hold on to
			var pool: Array = part[1].filter(func(a: String) -> bool: return a != _c.last_act and _c._possible(a))
			if not pool.is_empty():
				return pool.pick_random()
	return "squeeze"


## What she says before it, if she says anything. Once a day she hears you cry.
func remark() -> String:
	if _p.voice.mute:
		return (QUIET_NOW if randf() < 0.4 else TEASES).pick_random()
	if warned < 2 and days >= warned + 1:
		warned += 1
		return HUSH[warned - 1].pick_random()
	return ""


func start(_what: String) -> void:
	_step = 0


func run(what: String, dt: float) -> void:
	match what:
		"stuffed": _run_stuffed(dt)
		"tongue": _run_tongue(dt)


func mock(_dt: float) -> void:
	pass


func clear() -> void:
	super()
	if _lump != null:
		_lump.queue_free()
		_lump = null


## In front of your mouth, below what you see.
func _mouth() -> Vector3:
	return _p.head() - _p.camera.global_basis.z * 0.1 - Vector3(0, 0.13, 0)


## From between her fingers up to your mouth, one lump after another, and what is on her skin
## to wash it down.
func _run_stuffed(dt: float) -> void:
	const EVERY := 3.4
	const LUMPS := 3
	var t := _c.time - 2.5
	_held(dt)
	if t < 0.0:
		return
	var n := int(t / EVERY)
	var part := fmod(t, EVERY) / EVERY
	if n >= LUMPS:
		_p.needs.level.food = maxf(_p.needs.level.food, 80.0)
		_p.needs.level.water = maxf(_p.needs.level.water, 80.0)
		_f.say(["All gone. Good toy.", "See? You finish your plate."].pick_random(), 3.0)
		_c._finish(-0.1, -0.1)
		return
	if _lump == null:
		_lump = Toon.ball(0.07, Toon.mat(Color("6d5a37"), 0.004))
		_lump.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_c.add_child(_lump)
	var from := _p.head() + ((_f.body.eye() - _p.head()) * Vector3(1, 0, 1)).normalized() * 0.75 - Vector3(0, 0.22, 0)
	_lump.visible = part < 0.55
	_lump.global_position = from.lerp(_mouth(), smoothstep(0.05, 0.55, part))
	_lump.scale = Vector3(1.0, 0.8 + 0.1 * n, 1.15)
	if part >= 0.55 and part - dt / EVERY < 0.55:
		_game.sfx.play("squelch", _p.head(), -2.0, 1.1)
		_buzz_both(0.8, 0.4)
		if not _p.voice.cry("gag"):
			_game.sfx.play("gag", _p.head(), 0.0)
		if n == LUMPS - 1:
			_p.goo.splat("saliva", 0.25)
			_f.say("And that's sweat. You must be thirsty.", 3.0)
		_p.mind.hurt(4.0)


## Two steel points, longer than you are, in your mouth. Then it is quiet.
func _run_tongue(dt: float) -> void:
	const CUTS := 9.0
	var t := _c.time
	_held(dt, 2.9)
	if _tool == null:
		_tool = Node3D.new()
		var steel := Toon.room(Toon.Kind.METAL, Color("d5dceb"))
		for side: float in [-1.0, 1.0]:
			var blade := Toon.cylinder(0.012, 4.0, steel, 0.09)
			blade.position = Vector3(0, 2.0, 0)
			var arm := Node3D.new()
			arm.add_child(blade)
			_tool.add_child(arm)
		_c.add_child(_tool)
	var open := lerpf(0.14, 0.05, smoothstep(5.0, 8.0, t)) * (1.0 - smoothstep(CUTS - 0.1, CUTS, t))
	for i in 2:
		(_tool.get_child(i) as Node3D).rotation.z = (-open if i == 0 else open)
	# From below and in front, where you see them come.
	var ahead := (_f.body.eye() - _p.head()) * Vector3(1, 0, 1)
	var y := (ahead.normalized() * 0.95 + Vector3.DOWN * 0.3).normalized()
	var x := y.cross(Vector3.UP).normalized()
	var away := lerpf(1.6, 0.0, smoothstep(2.0, 7.5, t)) + 1.8 * smoothstep(CUTS + 1.0, CUTS + 2.6, t)
	_tool.global_transform = Transform3D(Basis(x, y, x.cross(y)), _mouth() + y * (away + 0.05))
	if _at(6.0, dt):
		_f.say("Tongue out. Hold still, or I'll take the lips as well.", 3.0)
	if t > 7.0 and t < CUTS and int(t / 0.3) != int((t - dt) / 0.3):
		_buzz_both(0.4, 0.15)
	if _at(CUTS, dt):
		_game.sfx.play("scissors" if _game.sfx.sounds.has("scissors") else "crack", _mouth(), 3.0, 1.0)
		_game.sfx.play("squelch", _p.head(), 2.0, 0.8)
		_p.health.damage(BodyHealth.Part.HEAD, 5.0, "her nail scissors")
		_p.voice.cry("broken")
		_p.voice.mute = true
		_p.fx.set_layer("goo", 0.4, Color(0.4, 0.0, 0.02))
		_p.mind.hurt(20.0)
		_buzz_both(1.0, 1.2)
		_f.past.note("tongue")
	if t > CUTS:
		_p.fx.set_layer("goo", 0.4 * (1.0 - smoothstep(CUTS + 1.0, CUTS + 5.0, t)), Color(0.4, 0.0, 0.02))
	if _at(CUTS + 3.0, dt):
		_f.say(QUIET_NOW[0], 4.0)
	if t > CUTS + 7.0:
		_c._finish(-0.2, -0.3)


func _buzz_both(hard: float, seconds: float) -> void:
	for h in _p.hands:
		h.buzz(hard, seconds)
