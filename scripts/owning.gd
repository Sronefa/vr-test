class_name Owning
extends RefCounted
## The part of being kept where she marks you as hers: she soils you, ties a bell or a
## collar on you, dresses you up over your clothes, takes you for a walk on a thread,
## plays nurse, or feeds you what she wouldn't eat herself. The visits themselves are run by Captivity.

const ACTS := ["snot", "wipe", "bell", "collar", "dress", "leash", "nurse", "slop"]
const WARNING := {
	"smear": ["Hold still. You have something on you. Me, in a second.", "You look dry. I can fix that."],
	"snot": ["Ah... my nose. And no tissue. Oh, wait.", "You look soft. Like a tissue."],
	"wipe": ["My feet are filthy. And you're about the size of a doormat.", "I need somewhere to wipe these."],
	"bell": ["I keep losing you. That ends now.", "I made you something. It jingles~"],
	"collar": ["Things that belong to me get a collar.", "Chin up. This one is for good."],
	"dress": ["I found your new dress. Arms up!", "Dolls wear frills. You're a doll."],
	"leash": ["Walkies~", "Time for your walk. Keep up, or don't."],
	"nurse": ["You're broken. Let me play nurse.", "Hold still. I've seen this done. Once."],
	"slop": ["Feeding time. You won't like it.", "Hungry? I saved you something special."],
}
## In a bad mood she feeds you what was stuck to her.
const SLOP := {
	"leftover": "It was stuck between my teeth since lunch. Enjoy.",
	"solecrumb": "I stepped on this one. It stuck for hours. Eat.",
}
const PATIENCE := 22.0  # seconds you get to eat and drink it
## What she laughs about, by what is on you.
const MOCKERY := {
	"saliva": ["You're so slimy. You were bite-sized before, now you're chewed.", "Aww, dripping. Can't even dry yourself?"],
	"snot": ["Look at you. A used tissue with legs.", "Eww, don't touch me. You're disgusting now."],
	"dirt": ["You smell like the bottom of my foot.", "My doormat can talk! No? Good doormat."],
	"costume": ["So frilly! Nobody will ever take you seriously again.", "Spin for me, dolly."],
	"collar": ["Such a tiny neck. One finger, and...", "Whose are you? Read your collar."],
	"": ["So tiny. So helpless. So mine.", "Try running. I like it when you try."],
}
const AGAIN := 7.0  # seconds between jokes
const BUSY := ["snot", "bell", "collar", "dress", "slop", "nurse"]  # she talks you through these
const ROPE := {"ankle": 3.2, "toe": 1.9}

var tied_to := "ankle"
var dragged := 0.0
var _c: Captivity
var _p: Player
var _f: Friend
var _game: Node3D
var _wait := 5.0
var _sneeze: Sneeze  # what she sneezed, until it has dried
var _rope: MeshInstance3D
var _tool: Node3D
var _bruising := 0.0
var _step := 0
var _meal := ""
var _swallowed: Array[String] = []


func _init(c: Captivity, game: Node3D) -> void:
	_c = c
	_game = game
	_p = game.player
	_f = game.friend


func acts() -> Array:
	return ACTS


func lines(what: String) -> Array:
	return WARNING[what]


func possible(what: String) -> bool:
	var m := _p.marks
	match what:
		"wipe": return _f.dirt > 0.15
		"bell": return not m.bell
		"collar": return not m.collar
		"dress": return not m.costume
		"leash": return m.collar
		"nurse": return randf() < 0.35 and _worst() >= 0  # she rarely bothers
	return true


## Makes true what this needs, when it is chosen from the ActionList.
func prepare(what: String) -> void:
	match what:
		"leash": _p.marks.collar = true
		"nurse": _p.health.break_bone(BodyHealth.Part.L_LEG)


func start(what: String) -> void:
	_step = 0
	_meal = _c.asked_for() if what == "slop" else ""
	if _meal == "":
		_meal = SLOP.keys().pick_random()
	_swallowed.clear()
	_wait = 5.0
	dragged = 0.0
	_bruising = 0.0
	if what == "leash":
		_begin_walk()


func run(what: String, dt: float) -> void:
	match what:
		"snot": _run_snot(dt)
		"wipe": _run_wipe(dt)
		"leash": _run_leash(dt)
		"nurse": _run_nurse(dt)
		"slop": _run_slop(dt)
		_: _run_gift(what, dt)


## The visit is over, or cut short.
func clear() -> void:
	for n: Node3D in [_rope, _tool]:
		if n != null:
			n.queue_free()
	_rope = null
	_tool = null
	if _sneeze != null:
		_sneeze.leave()
		_sneeze = null
	_f.body.gape = 0.0
	if _c.act == "wipe":
		_f.body.foot_lay[1] = null
	_f.body.neck_speed = 5.0
	for foot in _f._foot_bodies:
		_p.remove_collision_exception_with(foot)
	_game.sfx.set_loop(_game.sfx.hum, false)
	_p.fx.set_layer("goo", 0.0)


## Laughing at you is worse than the mess itself.
func mock(dt: float) -> void:
	_wait -= dt
	# Only in a silence, never between two lines about what she is doing.
	if _wait > 0.0 or _c.act in BUSY or not _f.quiet(2.5):
		return
	_wait = AGAIN * randf_range(0.8, 1.4)
	var about := [""]
	for what: String in ["saliva", "snot", "dirt"]:
		if _p.marks.get(what) > 0.05:
			about.append(what)
	for what: String in ["costume", "collar"]:
		if _p.marks.get(what):
			about.append(what)
	if about.size() == 1 or not Talk.fixed and randf() < 0.3:
		# Nothing on you to laugh about, or nothing new. What goes through her head, then.
		_wait *= 2.0
		_f.say(Talk.pick("musing"), 4.0)
		return
	about.pop_front()
	var what: String = about[randi() % about.size()]
	var jokes: Array = MOCKERY[what] + (MOCKERY[""] if randf() < 0.3 else [])
	_f.say(jokes[randi() % jokes.size()], 3.5)
	_f.body.smug = 1.0
	_p.mind.hurt(Marks.MOCKERY)


# --- In her hand ----------------------------------------------------------

## In her fingers, `ahead` layout units from her eyes and a little below them.
func _held(dt: float, ahead := 3.2) -> void:
	_c.fingers().bring(_c._before_her(ahead, -InHand.CHIN), dt)
	_f.body.look_at_point = _p.head()


func _at(t: float, dt: float) -> bool:
	return _c.time >= t and _c.time - dt < t


## It hangs from her nose, goes back up, and then: all over you.
func _run_snot(dt: float) -> void:
	const BLAST := 8.05
	var t := _c.time
	_held(dt, lerpf(3.2, 2.6, smoothstep(3.5, 6.0, t)))
	if _sneeze == null:
		_sneeze = Sneeze.new(_game)
		_sneeze.face = false
		_game.add_child(_sneeze)
	# Head back for it, and down again with all of her weight behind it.
	var back := smoothstep(5.4, 7.6, t) * (1.0 - smoothstep(BLAST - 0.15, BLAST - 0.05, t))
	_f.body.look_at_point = _p.head() + Vector3(0, 3.4 * back * Kitchen.K, 0)
	_f.body.neck_speed = 16.0 if absf(t - BLAST) < 0.4 else 5.0
	_f.body.gape = 0.55 * back + 0.35 * smoothstep(BLAST - 0.1, BLAST, t) * (1.0 - smoothstep(BLAST + 0.3, BLAST + 0.9, t))
	# Three times it comes further down, and twice she sniffs it back up.
	var hang := 0.0
	for pull: Vector3 in [Vector3(3.0, 4.6, 0.7), Vector3(4.9, 6.1, 1.2), Vector3(6.4, BLAST, 1.8)]:
		if t > pull.x and t < pull.y:
			hang = pull.z * smoothstep(pull.x, pull.y - 0.25, t) * (1.0 - smoothstep(pull.y - 0.2, pull.y, t))
	if t < BLAST:
		_sneeze.hang(hang)
	if _at(4.4, dt) or _at(5.9, dt):
		_game.sfx.play("squelch", _p.head(), -10.0, 1.5)
	if _at(4.5, dt):
		_f.cut_in("Ah...", 1.2)
	if _at(6.2, dt):
		_f.cut_in("Aah... aaah...", 1.4)
	if _at(BLAST - 0.65, dt):
		_game.sfx.play("sneeze", _f.body.eye(), 3.0, 0.8)
	if _at(BLAST, dt):
		_f.cut_in("CHOO!", 1.5)
		_f.body.jolt(1, 0.8)
		_sneeze.burst(_p.head())
	if _at(BLAST + 0.12, dt):
		_game.sfx.play("splat", _p.head(), 3.0, 0.8)
		_p.marks.smear("snot")
		_p.goo.splat("snot", 0.75)
		for h in _p.hands:
			h.buzz(1.0, 0.9)
	if _at(BLAST + 0.55, dt):
		_game.sfx.play("splat", _p.head(), -2.0, 1.15)
		_p.goo.splat("snot", 0.2)
	if _at(9.8, dt):
		_game.hint("You can hardly see.\nWipe your face with your hand.", 5.0)
	if t > 12.5:
		_f.say("Bless me. Thanks for catching that~", 3.5)
		_game.hint("Snot. Wiping helps you see.\nOnly water takes it all off.", 5.0)
		_c._finish(-0.35, -0.1)


## Things she puts on you: a bell, a collar, a dress.
func _run_gift(what: String, dt: float) -> void:
	_held(dt)
	if _at(5.0, dt) or _at(6.5, dt):
		_p.health.damage(BodyHealth.Part.R_LEG if what == "bell" else BodyHealth.Part.THORAX, 1.5, "her fingers")
		for h in _p.hands:
			h.buzz(0.6, 0.4)
	if _at(8.0, dt):
		_p.marks.set("costume" if what == "dress" else what, true)
		_p.marks.undone = 0.0
		_p.marks.bell_cut = 0.0
		_p.marks.collar_cut = 0.0
		_game.sfx.play("bell" if what == "bell" else "pop", _p.head(), 0.0, 1.0 if what == "bell" else 0.6)
		_f.body.smug = 1.0
		_f.say({"bell": "Run, and I'll hear you. Everywhere.", "collar": "There. Mine. It's official.",
			"dress": "Look at the frills! You'll never hide in that."}[what], 4.0)
	if _c.time > 11.5:
		_game.hint({"bell": "A bell on your ankle. It rings when you run.\nSaw the thread through with something sharp.",
			"collar": "A collar. Saw it off with something sharp, slowly.",
			"dress": "She can see you from anywhere in this.\nGrab it with both hands and pull until it comes off."}[what], 7.0)
		_c._finish(0.0, -0.15)


## Something from between her teeth or from under her foot, and a drop of her spit to
## wash it down. The food you can refuse. The drink you can't.
func _run_slop(dt: float) -> void:
	var t := _c.time
	if t < 3.5:
		if _meal == "leftover" and t > 1.0:
			_f.body.reach_point = _c._before_her(1.0, -1.4)  # she picks her teeth
		return
	if _at(3.5, dt):
		_f.body.reach_point = null
		_serve(_meal, -0.4)
		_f.say(SLOP[_meal], 4.0)
	if _at(7.5, dt):
		_serve("saliva", 0.4)
		_game.sfx.play("slap", Kitchen.DOLLHOUSE + Vector3(0.4, 0.8, 1.2), -6.0, 0.5)
		_f.say("And something to drink. Ptoo. All of it.", 4.0)
		_game.hint("Eat and drink, or make her angry.", 5.0)
	var ate := _meal in _swallowed
	var drank := "saliva" in _swallowed
	if _step == 0 and t > 8.0 and ate and drank:
		_f.body.smug = 1.0
		_f.say("You actually swallowed that! Ew. I'd rather starve.", 4.0)
		_p.mind.hurt(Marks.MOCKERY)
		_c._finish(-0.3, -0.3)
		return
	if _step == 0 and t > 7.5 + PATIENCE:
		if drank:
			_refused()
			return
		_step = 1
		_f.say("Not thirsty? I didn't ask.", 3.0)
	if _step == 1:
		var since := t - 7.5 - PATIENCE
		_p.fx.set_layer("goo", 0.65 * clampf((since - 2.0) * 4.0, 0.0, 1.0) * clampf(5.0 - since, 0.0, 1.0), Color(0.55, 0.62, 0.66))
		if since >= 2.0 and since - dt < 2.0:
			_pour()
		if since > 5.0:
			_refused()


func _serve(kind: String, aside: float) -> void:
	_game._add_item(kind, Kitchen.DOLLHOUSE + Vector3(aside, 0.8, 1.2))


## The drop you left goes over your face, and down.
func _pour() -> void:
	for h in _p.hands:
		if h.item != null and h.item.kind == "saliva":
			h.drop(Vector3.ZERO).queue_free()
		h.buzz(0.8, 0.5)
	for i in _game._items:
		if is_instance_valid(i) and i.kind == "saliva" and i.holder == null:
			i.queue_free()
	_game.sfx.play("slap", _p.head(), -2.0, 0.4)
	_game._on_consumed("saliva")


func _refused() -> void:
	if _meal in _swallowed:
		_f.say("See? You finish your plate in the end.", 4.0)
		_c._finish(-0.2, 0.0)
	else:
		_f.say("Leave it, then. It's all you get.", 4.0)
		_c._finish(-0.1, 0.25)


func swallowed(kind: String) -> void:
	_swallowed.append(kind)


# --- On the floor ---------------------------------------------------------

## You are the doormat.
func _run_wipe(dt: float) -> void:
	if _c.time < 3.0:
		return
	if _c.time - dt < 3.0:
		_c._hold()
		if Captivity.hurry:
			_c._stand_over()
	var down := smoothstep(4.0, 6.0, _c.time)
	var stroke := (_c.time - 6.0) * 2.4
	_c._foot_down(lerpf(6.0, 0.0, down))
	if _c.time > 6.0:
		var along := Footprint.heel_way(_f.body.foot_yaw[1]) * (0.5 - 0.5 * cos(stroke)) * 1.4 * Kitchen.K
		_f.body.feet[1] += along + Vector3(0, 0.03 * (1.0 + cos(stroke * 2.0)), 0)
	_p.fx.set_layer("goo", 0.5 * down * (0.7 + 0.3 * sin(stroke)), Color(0.12, 0.09, 0.07))
	if _c.time > 6.0 and int(stroke / PI) != _step:
		_step = int(stroke / PI)
		_game.sfx.play("slap", _p.head(), -6.0, 0.5)
		_p.marks.smear("dirt", minf(0.35 + 0.65 * _f.dirt, 0.15 * _step))
		_p.health.damage(BodyHealth.Part.L_ARM + randi() % 4, 1.0, "her feet, wiped on you")
		for h in _p.hands:
			h.buzz(0.7, 0.3)
	if _c.time > 15.0:
		# It goes home to the floor, and lies flat on that.
		_f.body.foot_lay[1] = null
		_f.dirt *= 0.75
		_f.say("Much cleaner. Me, I mean.", 3.5)
		_game.hint("The dirt of her feet is all over you.\nIt smells worse every hour. Only water helps.", 6.0)
		_c._finish(-0.2, -0.4)


func _begin_walk() -> void:
	tied_to = _c.asked_for()
	if tied_to == "":
		tied_to = "toe" if randf() < 0.25 + 0.5 * _c.anger else "ankle"
	var k := Kitchen.K
	if Captivity.hurry:
		var from := (Captivity.LAY - Vector3(15, 0, 0)) * k
		_c._clear_walls()
		_f.stage(from, from + Vector3(10, 0, 0) * k, 0.0)
		_p.put(anchor() * Vector3(1, 0, 1) + Vector3(1.0, 0.05, 1.2), -PI / 2.0)
	_f._path = PackedVector3Array([(Captivity.LAY + Vector3(12, 0, 0)) * k, (Captivity.LAY + Vector3(-12, 0, 1)) * k, (Captivity.LAY + Vector3(12, 0, 0)) * k])
	for foot in _f._foot_bodies:
		# The thread pulls you around her foot. Against it, you would be pressed into the floor.
		_p.add_collision_exception_with(foot)
	_rope = Toon.mesh(null, Toon.mat(Color("e0405a"), 0.002))
	_c.add_child(_rope)
	_game.hint("Tied to her %s. Run along, or be dragged." % tied_to, 5.0)


## Where the thread is tied to her right foot.
func anchor() -> Vector3:
	var foot := _f.body.feet[1]
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, _f.body.foot_yaw[1])
	return foot + (ahead * 2.0 + Vector3(0, 0.35, 0) if tied_to == "toe" else -ahead * 1.3 + Vector3(0, 1.3, 0)) * Kitchen.K


## She strolls, stops, and strolls on. Your legs are very short.
func _run_leash(dt: float) -> void:
	_f._grace = 1.0  # she watches where she steps, this once
	var going := _c.time > 4.0 and fmod(_c.time - 4.0, 7.0) < 4.5 and _c.time < 27.0
	_f._walk(dt, 0.8 * Kitchen.K if going else 0.0)
	_f.body.look_at_point = _p.head()
	var to := (anchor() - _p.global_position) * Vector3(1, 0, 1)
	var over := to.length() - float(ROPE[tied_to])
	if over > 0.0:
		var before := _p.global_position
		var hit := _p.move_and_collide(to.normalized() * minf(over, 7.0 * dt))
		if hit != null:
			_p.move_and_collide(hit.get_remainder().slide(hit.get_normal()))
			if over > 4.0:
				# Caught on something: the thread yanks you past it.
				_p.global_position += to.normalized() * 12.0 * dt
		var moved := (_p.global_position - before).length()
		dragged += moved
		_bruising += moved
		if over > 0.5 and not _p.prone:
			_p.knock_down()
			_game.sfx.play("slap", _p.global_position, -4.0, 0.9)
		if _bruising > 1.5:
			_bruising = 0.0
			_p.health.damage(BodyHealth.Part.THORAX + randi() % 6, 2.5, "dragged along on her thread")
			for h in _p.hands:
				h.buzz(0.8, 0.2)
	_draw_rope(maxf(0.0, -over))
	if _c.time > 29.0:
		_f._path.clear()
		_f.say("Good pet. You heel nicely." if dragged < 4.0 else "You make a good mop.", 4.0)
		_c._finish(0.05 if dragged < 4.0 else -0.35, -0.2)


func _draw_rope(slack: float) -> void:
	var a := _p.head() - Vector3(0, 0.3, 0) + _p.front() * 0.08
	var b := anchor()
	var line := PackedVector3Array()
	for i in 13:
		var t := i / 12.0
		var at := a.lerp(b, t)
		at.y = maxf(0.02, at.y - sin(t * PI) * minf(slack, 1.4) * 0.8)
		line.append(at)
	_rope.mesh = Carry.tube(line, 0.007)


# --- The bad nurse --------------------------------------------------------

## The part that needs help most, or -1.
func _worst() -> int:
	var h := _p.health
	var out := -1
	var need := 0.0
	for i in h.hp.size():
		var bad := float(h.fractured[i]) * 2.0 + float(h.wounded[i] and not h.covered[i]) + h.bleed[i] + h.infection[i] * 2.0
		if bad > need:
			need = bad
			out = i
	return out


## Tweezers as long as you are. She hums. It helps, and it is worse than the wound.
func _run_nurse(dt: float) -> void:
	_held(dt)
	_game.sfx.set_loop(_game.sfx.hum, true, -4.0, 0.9)
	var part := _worst()
	if _tool == null:
		_tool = Node3D.new()
		var steel := Toon.room(Toon.Kind.METAL, Color("d5dceb"))
		for side: float in [-1.0, 1.0]:
			var arm := Toon.cylinder(0.03, 5.0, steel, 0.12)
			arm.position = Vector3(side * 0.22, 2.5, 0)
			arm.rotation.z = -side * 0.07
			_tool.add_child(arm)
		_c.add_child(_tool)
	var spots: Array = _p.body_points()
	var spot: Vector3 = spots[maxi(part, BodyHealth.Part.THORAX)][1]
	var poke := absf(sin(_c.time * 1.3))
	_tool.global_transform = Transform3D(Basis(Vector3.BACK.rotated(Vector3.UP, _f.body.yaw), 0.5), spot + Vector3(0, 0.05 + 0.35 * poke, 0))
	for i in 4:
		if not _at(4.5 + 2.0 * i, dt):
			continue
		if part < 0:
			break
		_p.health.damage(part, 3.0, "her idea of first aid")
		_game.sfx.play("crack" if _p.health.fractured[part] else "slap", _p.head(), -4.0, 1.1)
		for h in _p.hands:
			h.buzz(1.0, 0.5)
		_f.say(["Does this hurt? It looks like it hurts.", "Oops. Was that supposed to come off?", "Stop squirming, or I'll start over.",
			"I'm so good at this."][i], 1.8)
		mend(part, randf() < 0.3 + 0.4 * _c.anger)
	if _c.time > 13.0:
		_f.say("All better! You're welcome.", 4.0)
		_c._finish(-0.1, -0.15)


## She does set bones. Not always the way they were.
func mend(part: int, wrong: bool) -> void:
	var h := _p.health
	if h.fractured[part]:
		h.fractured[part] = false
		h.splinted[part] = true
		if wrong and part in [BodyHealth.Part.L_LEG, BodyHealth.Part.R_LEG]:
			h.crooked[part] = true
			_game.hint("That is not how it was before.\nYou will limp for good.", 6.0)
	h.bandage(part)
	h.infection[part] = maxf(0.0, h.infection[part] - 0.5)
	h.hp[part] = minf(BodyHealth.MAX_HP[part], h.hp[part] + BodyHealth.MAX_HP[part] * 0.3)
