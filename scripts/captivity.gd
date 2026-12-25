class_name Captivity
extends Node3D
## Being kept. She leaves you alone, comes back, and does something with you. What she
## does depends on two things she never tells you: how bored she is and how angry.
## Always obeying bores her. Resisting makes her angry. A loose spot in every place she
## keeps you in is the way out, if you work on it while she is gone.

enum Mood { FINE, BORED, ANGRY }
const ACTS := {
	Mood.FINE: ["order", "gift", "scrub", "order", "bell", "dress", "nurse", "music", "redlight", "simon", "fists", "tease"],
	Mood.BORED: ["squeeze", "taste", "tease", "tease", "slop", "smear", "snot", "dress", "leash", "music", "redlight", "simon", "stare", "fists"],
	Mood.ANGRY: ["tease", "slop", "crush", "jar", "lick", "shoe", "wipe", "snot", "collar", "leash", "ice", "shaker", "flypaper"],
}
const TEASE_EVERY := 4  # visits at most between two times she shows you her feet
const FEED_EVERY := 3  # visits at most without food, once you need it
const STEP_BACK := 9.0  # layout units
## When it starts, in her words. Each act has its own warning.
const WARNING := {
	"order": ["Let's see what you've learned.", "Show me a trick~"],
	"gift": ["Look what I brought you.", "You were good. Open up~"],
	"scrub": ["I've been barefoot for days. Guess who cleans them?", "Time to earn your crumbs."],
	"lick": ["No sponge this time. Use your tongue.", "You were slow. So now you lick it off."],
	"squeeze": ["I'm bored. Come here.", "How much can you take, I wonder?"],
	"taste": ["You know what? You look a little like candy.", "I wonder what you taste like..."],
	"tease": ["Look at them. I know you want to.", "You always stare at my feet."],
	"crush": ["You need to remember where you belong.", "Down. Under. That's your place."],
	"jar": ["Into the jar. With my dirtiest sock.", "You'll miss the dollhouse in there."],
	"shoe": ["You like small spaces, don't you?", "You sleep in my boot from now on."],
}
const ALONE := Vector2(35.0, 70.0)  # seconds between visits
const EVENING := 0.8  # share of the day after which you sleep in her sock
const PRY := 14.0  # metres of pulling to break the loose spot
const SPOTS := 8  # patches of dirt within reach on her sole
const LAY := Vector3(-10, 0, -12)  # her foot, in layout units, on the clear floor along the counter

var owning: Owning
var games: Games
var punishments: Punishments
var trip: Trip  # while she carries you here, before any of the rest
var next := ""  # what a lost game has earned you
var boredom := 0.2
var anger := 0.0
var learned := false  # she has seen what the smell does to you
var place := "dollhouse"
var act := ""  # empty while she is away
var last_act := ""
var time := 0.0  # in this act, or alone
var alone_for := 50.0
var loose := 0.0  # 0 to 1, how far the way out has come
var free := false  # out of there: the round goes on
var washed: Array[Vector4] = []  # clean patches on her sole: world position and size
var spots: Array[Dictionary] = []

var _game: Node3D
var _p: Player
var _f: Friend
var _walls: Array[StaticBody3D] = []
var _jar: Node3D
var _weak: MeshInstance3D
var _order := ""
var _done := 0.0  # seconds of obeying
var _struggle := 0.0
var _hand := Vector3.ZERO
var _fate := ""
var _marks: Array[Node3D] = []
var _coming := false  # her steps are coming back
var _gone := false
var _stepped := 0.0  # how far she has backed away from the counter with you
var _stare := 0.0  # how long her feet have held your eyes
var _since := {tease = 2, food = 0}  # visits since the last one
var _reek := 0.6  # how bad it is in there this time


func _init(game: Node3D) -> void:
	_game = game
	_p = game.player
	_f = game.friend
	owning = Owning.new(self, game)
	games = Games.new(self, game)
	punishments = Punishments.new(self, game)


## She has you. `woke`: you passed out, and come to in her hand.
func begin(woke := false) -> void:
	_f.knows = true
	place = "hand"
	act = "trip"
	_game.kitchen.dollhouse.visible = true
	trip = Trip.new(self, _game)
	trip.begin(woke)


## Pushed in through the window, awake and free to move. She has a few things to say first.
func settle_in(at: Vector3) -> void:
	var view := _p.origin.rotation.y
	go_to("dollhouse")
	_p.global_position = Kitchen.DOLLHOUSE + at
	_p.origin.rotation.y = view
	_p._recentre()
	act = "trip"
	_let_go()
	_at_the_window()


func trip_over() -> void:
	trip = null
	act = ""
	_leave()
	_game.hint("She leaves you alone for now.\nOne of the bars is loose.", 6.0)


## Which of the three runs this act, or null if it is one of the old ones.
func _part(what: String) -> Owning:
	for p: Owning in [owning, games, punishments]:
		if what in p.acts():
			return p
	return null


func _exit_tree() -> void:
	_p.fx.set_layer("tease", 0.0)
	if trip != null:
		trip.clear()
	for p: Owning in [owning, games, punishments]:
		p.clear()
	_f.body.foot_lay[1] = null
	if _f.body.rig != null:
		_f.body.rig.wash([])


# --- Places ---------------------------------------------------------------

func go_to(where: String) -> void:
	place = where
	loose = 0.0
	_reek = randf_range(0.35, 0.75)
	_clear_walls()
	var smells: Smells = _game.kitchen.smells
	_game.kitchen.dollhouse.visible = where == "dollhouse"
	if _jar != null:
		_jar.queue_free()
		_jar = null
	if where != "dollhouse":
		_game.hint({"jar": "A thread holds the lid down.", "sock": "She tied the sock shut with a thread.",
			"boot": "The boot is laced shut."}[where] + "\nGrab it and pull while she is gone.", 6.0)
	match where:
		"dollhouse":
			_p.put(Kitchen.DOLLHOUSE + Vector3(0, 0.05, -0.8), PI)
			_room(Kitchen.DOLLHOUSE, Vector2(3.2, 2.15), 3.2)
			_weak_spot(Kitchen.DOLLHOUSE + Vector3(0.84, 1.35, 2.15), Vector3(0.09, 0.5, 0.09), Color("8a93a6"))
		"jar":
			_p.put(Kitchen.DOLLHOUSE + Vector3(0, 0.05, 0), PI)
			_room(Kitchen.DOLLHOUSE, Vector2(1.35, 1.35), 4.0)
			_build_jar()
			_weak_spot(Kitchen.DOLLHOUSE + Vector3(0.0, 1.6, 1.3), Vector3(0.12, 0.35, 0.05), Color("e58aa6"))
		_:
			# The sock and the boot lie where they are, with the opening tied shut.
			var line := smells.line(where)
			var way := ((line[1] - line[0]) * Vector3(1, 0, 1)).normalized()
			_p.put(line[line.size() - 4] * Vector3(1, 0, 1) + Vector3(0, 0.1, 0), atan2(way.x, way.z))
			_p._set_prone(true, -way)
			_wall(line[0] + Vector3(0, 1.0, 0) + way * 0.6, Vector3(0.3, 8.0 * Kitchen.K, 4.0 * Kitchen.K))
			_weak_spot(line[0] * Vector3(1, 0, 1) + Vector3(0, 0.7, 0) + way * 0.9, Vector3(0.1, 0.4, 0.12), Color("e0405a"))


func _room(centre: Vector3, half: Vector2, height: float) -> void:
	for s: float in [-1.0, 1.0]:
		_wall(centre + Vector3(s * (half.x + 0.15), height / 2.0, 0), Vector3(0.3, height, half.y * 2.0 + 0.6))
		_wall(centre + Vector3(0, height / 2.0, s * (half.y + 0.15)), Vector3(half.x * 2.0 + 0.6, height, 0.3))


func _wall(pos: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = pos
	add_child(body)
	_walls.append(body)
	return body


func _clear_walls() -> void:
	for w in _walls:
		w.free()
	_walls.clear()
	if _weak != null:
		_weak.queue_free()
		_weak = null


func _weak_spot(pos: Vector3, size: Vector3, color: Color) -> void:
	_weak = Toon.box(size, Toon.mat(color, 0.012))
	_weak.position = pos
	add_child(_weak)


## Clear glass, holes in the lid, and a balled-up sock to share it with.
func _build_jar() -> void:
	_jar = Node3D.new()
	_jar.position = Kitchen.DOLLHOUSE
	add_child(_jar)
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.albedo_color = Color(0.75, 0.92, 0.95, 0.16)
	var side := Toon.cylinder(1.9, 4.2, glass)
	(side.mesh as CylinderMesh).cap_top = false
	(side.mesh as CylinderMesh).cap_bottom = false
	side.position.y = 2.1
	_jar.add_child(side)
	var lid := Toon.cylinder(2.0, 0.3, Toon.mat(Color("c9a35c"), 0.02))
	lid.position.y = 4.3
	_jar.add_child(lid)
	var sock := Toon.mat(Color("d8c8bb"), 0.02, Color("c98aa0"), 0.4)
	for part: Array in [[Vector3(-0.75, 0.35, -0.7), 0.7], [Vector3(-0.1, 0.25, -1.0), 0.55], [Vector3(-1.05, 0.3, 0.0), 0.55]]:
		var lump := Toon.ball(part[1], sock)
		lump.scale = Vector3(1.1, 0.6, 1.0)
		lump.position = part[0]
		_jar.add_child(lump)


## How strongly it smells where she keeps you. The rest of the room is far away.
func smell(pos: Vector3) -> Dictionary:
	if act == "tease" and not _p.mind.broken:
		# It is your eyes she is after: while you look away, the smell alone doesn't wear you down.
		return {strength = minf(_f.foot_smell(pos), Mind.SAFE), from = _f.nearest_foot(pos)}
	if act in ["scrub", "lick", "tease", "wipe"] or act == "leash" and owning.tied_to == "toe":
		return {strength = _f.foot_smell(pos), from = _f.nearest_foot(pos)}
	if place == "jar":
		return {strength = _reek, from = Kitchen.DOLLHOUSE}
	if trip != null and trip.at_her_feet():
		return {strength = _f.foot_smell(pos), from = _f.nearest_foot(pos)}
	if place in ["dollhouse", "hand"]:
		return {strength = 0.0, from = Vector3.INF}
	var here: Dictionary = _game.kitchen.smells.at(pos)
	here.strength *= _reek
	return here


# --- Time -----------------------------------------------------------------

func tick(dt: float) -> void:
	time += dt
	if act == "":
		_alone(dt)
		return
	var struggle := clampf(_p.hand_speed() / 2.5, 0.0, 1.0)
	_struggle = lerpf(_struggle, struggle, minf(1.0, dt * 2.0))
	(_part(act) if _part(act) != null else owning).mock(dt)
	if trip != null:
		trip.run(dt)
	else:
		perform(act, dt)


func perform(what: String, dt: float) -> void:
	match what:
		"order": _run_order(dt)
		"gift": _run_gift()
		"scrub", "lick": _run_cleaning(dt)
		"squeeze": _run_squeeze(dt)
		"taste": _run_taste(dt)
		"tease": _run_tease(dt)
		"crush": _run_crush(dt)
		"jar", "shoe": _run_move()
		_: _part(what).run(what, dt)


## Work on the loose spot: hold on to it and pull. She hears it if you are wild.
func _alone(dt: float) -> void:
	if not _gone:
		if time > 4.0:
			_vanish()
		return
	_pry(dt)
	if free:
		return
	if time >= alone_for - 4.0 and not _coming:
		_coming = true
	if _coming and int((time - dt) / 0.9) != int(time / 0.9):
		# Her steps come back.
		_game.sfx.play("thud", _p.head() + Vector3(0, 0, 3) * Kitchen.K, -10.0 + 3.0 * (time - alone_for + 4.0), 0.9)
	if time >= alone_for:
		start(choose())


func _pry(dt: float) -> void:
	if _weak == null:
		return
	for h in _p.hands:
		if not h.gripping or h.item != null or h.global_position.distance_to(_weak.global_position) > 0.45:
			continue
		var pull := h.velocity.length()
		if pull < 0.15:
			continue
		loose = minf(1.0, loose + minf(pull, 2.0) * dt / PRY)
		_p.health.use_stamina(3.0 * dt)
		_weak.rotation = Vector3(randf() - 0.5, 0, randf() - 0.5) * 0.1 * loose
		h.buzz(0.3, 0.03)
		if pull > 1.6:
			alone_for -= dt * 2.0  # that rattles
	if loose >= 1.0:
		_break_out()


func _break_out() -> void:
	free = true
	_game.sfx.play("crack", _weak.global_position, -4.0, 1.4)


func choose() -> String:
	if next != "":
		var due := next
		next = ""
		return due
	if games.insists():
		return Games.GAMES[randi() % Games.GAMES.size()]
	if _since.tease >= TEASE_EVERY:
		return "tease"
	var level: Dictionary = _p.needs.level
	if _since.food >= FEED_EVERY and minf(level.food, level.water) < 35.0:
		return "gift" if maxf(anger, boredom) <= 0.55 else "slop"
	var mood := Mood.FINE
	if anger > 0.55:
		mood = Mood.ANGRY
	elif boredom > 0.55:
		mood = Mood.BORED
	var pool: Array = ACTS[mood].filter(func(a: String) -> bool: return a != last_act and _possible(a))
	return pool[randi() % pool.size()]


func _possible(what: String) -> bool:
	match what:
		"scrub", "lick": return _f.dirt > 0.15
		"jar", "shoe": return place != ("jar" if what == "jar" else "boot")
	var part := _part(what)
	return part == null or part.possible(what)


func start(what: String) -> void:
	act = what
	last_act = what
	_since.tease = 0 if what == "tease" else _since.tease + 1
	_since.food = 0 if what in ["gift", "slop"] else _since.food + 1
	_stare = 0.0
	time = 0.0
	_done = 0.0
	_struggle = 0.0
	_stepped = 0.0
	_coming = false
	_fate = ""
	if place in ["sock", "boot"] or place == "jar" and what not in ["squeeze", "taste", "smear", "snot"]:
		# She shakes you out first.
		go_to("dollhouse")
	if trip != null:
		pass  # she has you in her hand already
	elif what in ["scrub", "lick", "tease", "crush", "wipe"]:
		_to_the_floor()
	else:
		_at_the_window()
	var part := _part(what)
	var lines: Array = WARNING[what] if part == null else part.lines(what)
	_f.say(lines[randi() % lines.size()], 4.0)
	if part != null:
		part.start(what)
	match what:
		"order":
			_order = ["come", "down", "still", "dance"][randi() % 4]
		"scrub", "lick":
			_dirty_spots()


## Her visit is over.
func _finish(more_bored: float, more_angry: float) -> void:
	boredom = clampf(boredom + more_bored, 0.0, 1.0)
	anger = clampf(anger + more_angry, 0.0, 1.0)
	var was := act
	act = ""
	if not learned and _p.mind.level < 60.0:
		learned = true
		_f.say("Oh? Your eyes went all funny. Is it the smell?", 5.0)
	if _part(was) != null:
		_part(was).clear()
	_p.fx.set_layer("tease", 0.0)
	_f.body.foot_lay[1] = null
	_f.body.reach_point = null
	if _f.body.rig != null:
		_f.body.rig.wash([])
	for m in _marks:
		m.queue_free()
	_marks.clear()
	washed.clear()
	if trip != null:
		act = "trip"
		trip.act_over()
		return
	if was == "jar":
		go_to("jar")
	elif was == "shoe":
		go_to("boot")
	elif _game.clock > EVENING * Needs.DAY:
		go_to("sock")  # you sleep where she wants you to
	elif was in ["scrub", "lick", "tease", "crush", "squeeze", "taste"] or _part(was) != null or place != "dollhouse":
		go_to("dollhouse")
	_let_go()
	if place in ["dollhouse", "jar"]:
		_at_the_window()
	else:
		_f.bubble_at = _p.head() + _p.facing() * 1.6
	_leave()


## She says what she has to say, and goes.
func _leave() -> void:
	time = 0.0
	_coming = false
	alone_for = randf_range(ALONE.x, ALONE.y)
	_gone = false


func _vanish() -> void:
	_gone = true
	_f.stage(Friend.DOOR, Friend.DOOR + Vector3(0, 10, 30) * Kitchen.K, 0.0)
	_f.away = true
	for i in 2:
		_f.body.feet[i] = Vector3(0, 0, 200.0 * Kitchen.K)
	_f.visible = false


## The morning after, still hers.
func wake() -> void:
	if act != "":
		act = ""
	if place == "sock":
		go_to("dollhouse")
	_let_go()
	_leave()


## Out of the way while she has you in her hand.
func hide_place() -> void:
	if trip == null:
		_game.kitchen.dollhouse.visible = false
		_weak.visible = false


func _hold() -> void:
	_p.active = false
	_p.collapse()
	_p.is_pinned = true


## Her face is level with the dollhouse, down behind the edge of the counter. She
## stands up and backs away with you, or the counter would be in between.
func _stand_up_with_you(dt: float) -> void:
	_f.rise()
	if trip != null:
		return
	var step := minf(dt * 7.0, STEP_BACK - _stepped)
	_stepped += step
	var back := Vector3.BACK.rotated(Vector3.UP, _f.body.yaw) * step * Kitchen.K
	_f.body.ground += back
	for i in 2:
		_f.body.feet[i] += back


func _let_go() -> void:
	_p.free_from_pin()
	_p.limp = false
	_p.active = true


func _at_the_window() -> void:
	_game.stage_at_window()


# --- What she does --------------------------------------------------------

func _run_order(dt: float) -> void:
	const TEXT := {"come": "Come to the window. Now.", "down": "Down on your belly.", "still": "Don't move. Don't you dare.",
		"dance": "Wave at me. Bigger!"}
	if time - dt < 3.0 and time >= 3.0:
		_f.say(TEXT[_order], 4.0)
	if time < 4.5:
		return
	var obeyed := false
	match _order:
		"come": obeyed = _p.global_position.z > Kitchen.DOLLHOUSE.z + 0.9
		"down": obeyed = _p.prone
		"still": obeyed = _p.motion() < 0.12
		"dance": obeyed = _p.hand_speed() > 0.8
	if obeyed:
		_done += dt
	if _done > 3.0:
		_f.say(["Good little thing.", "You learn fast. Pity.", "See? Easy."][randi() % 3], 3.0)
		_finish(0.22, -0.2)
	elif time > 13.0:
		_f.say(["No? We'll see about that.", "Cute. You think you have a choice."][randi() % 2], 3.0)
		_finish(-0.15, 0.3)


func _run_gift() -> void:
	if time < 3.0:
		return
	for kind: String in ["crumb", "water"]:
		_game._add_item(kind, Kitchen.DOLLHOUSE + Vector3(-0.4 if kind == "crumb" else 0.4, 0.8, 1.2))
	_finish(0.12, -0.1)


## She closes her fingers. It hurts, and it clears your head.
func _run_squeeze(dt: float) -> void:
	if time < 2.5:
		return
	if time - dt < 2.5:
		_hold()
		hide_place()
	_stand_up_with_you(dt)
	# Out through the window, up to her face.
	var held := _before_her(3.6, -1.0)  # her arm would hide her face any higher
	_p.global_position = _p.global_position.lerp(held, minf(1.0, dt * 3.0))
	_f.body.look_at_point = _p.head()
	# Her wrist, so that you lie against her palm with her fingers around you.
	_hand = _p.global_position + _before_her(-1.5, -0.35) - _f.body.eye() - _f.body.gaze().cross(Vector3.UP).normalized() * 0.75 * Kitchen.K
	_f.body.reach_point = _hand
	if time < 4.5:
		return
	_f.body.smug = 1.0
	_p.fx.set_layer("grip", 0.55 + 0.1 * sin(time * 5.0), Color(0.3, 0.02, 0.05))
	if int(time - dt) != int(time):
		# Going limp bores her. Fighting is what she wants to feel.
		var limb: int = BodyHealth.Part.L_ARM + randi() % 4
		_p.health.damage(limb, lerpf(3.0, 8.0, _struggle), "her fingers")
		_game.sfx.play("crack", _p.head(), -10.0, 1.3)
		for h in _p.hands:
			h.buzz(0.9, 0.3)
	if time > lerpf(8.5, 12.5, _struggle):
		_p.fx.set_layer("grip", 0.0)
		_f.say("Hmm. You squeak." if _struggle > 0.4 else "Boring. Not even a wriggle.", 3.0)
		_finish(-0.45 if _struggle > 0.4 else -0.1, 0.0)


## No cut to black: you stay awake for all of it, and nothing you do matters.
func _run_taste(dt: float) -> void:
	if time < 3.0:
		return
	if time - dt < 3.0:
		_hold()
		var luck := randf()
		var deadly := 0.12 + 0.3 * anger
		_fate = "swallowed" if luck < deadly * 0.5 else ("finished" if luck < deadly and trip == null else "spat")
	if _fate != "finished" or time < 12.0:
		_stand_up_with_you(dt)
	var fx := _p.fx
	var face := _before_her(1.0, -0.8)
	_f.body.talk = 0.5
	if time < 6.0:
		_p.global_position = _p.global_position.lerp(face, minf(1.0, dt * 1.2))
		return
	# Inside: dark, wet and hot.
	fx.set_layer("mouth", clampf((time - 6.0) / 1.0, 0.0, 1.0) * 0.86, Color(0.32, 0.05, 0.07))
	_game.sfx.muffle(0.8)
	_f.body.chewing = true
	if int((time - dt) / 1.2) != int(time / 1.2):
		_game.sfx.play("slap", _p.head(), -4.0, 0.45)
		_p.health.damage(BodyHealth.Part.L_ARM + randi() % 4, 5.0, "her teeth")
		for h in _p.hands:
			h.buzz(0.7, 0.4)
	if time < 12.0:
		return
	if _fate == "swallowed":
		fx.set_layer("mouth", minf(1.0, 0.86 + (time - 12.0) * 0.04), Color(0.2, 0.02, 0.04))
		if time > 15.0:
			_p.health.damage(BodyHealth.Part.THORAX, 999.0, "swallowed alive")
		return
	fx.set_layer("mouth", 0.0)
	_game.sfx.muffle(0.0)
	_f.body.chewing = false
	if _fate == "finished":
		if time - dt < 12.0:
			_to_the_floor()
			_hold()
			_f.say("Ugh, disgusting. I don't want it any more.", 4.0)
			_stand_over()
		_foot_down(lerpf(6.0, 0.35, smoothstep(13.0, 17.0, time)))
		if time > 17.0:
			_p.health.damage(BodyHealth.Part.THORAX, 999.0, "spat out and stepped on")
		return
	_f.say("Pfeh! Salty.", 3.0)
	_p.marks.smear("saliva")
	_finish(-0.5, 0.0)


## Looking is what does it. Look away, or put your hands over your eyes.
func _run_tease(dt: float) -> void:
	if time < 3.0:
		return
	_f.body.toe_grip[1] = 0.5 + 0.5 * sin(time * 2.0)
	if time - dt < 3.0 and _order != "walk":
		_game.hint("Her feet pull at your eyes.\nLook away, or cover your eyes.", 5.0)
	_be_drawn_in(dt)
	if _p.mind.broken:
		# You walk, whether you want to or not. Slowly, and only forward.
		if _order != "walk":
			_order = "walk"
			_f.say("That's it. Between my toes. Go on.", 5.0)
			time = 3.0
		var goal := _sole_centre() + _toes_way() * 2.1 * Kitchen.K + Vector3(0.6, 0, 0)
		var way := (goal - _p.global_position) * Vector3(1, 0, 1)
		_p.push = way.normalized() * 0.8 if way.length() > 0.3 else Vector3.ZERO
		if time > 20.0:
			_p.push = Vector3.ZERO
			_f.say("Good. You don't even fight it.", 4.0)
			_finish(-0.3, -0.3)
	elif time > 15.0:
		_f.say("Hmph. Stubborn." if _p.mind.level > 30.0 else "You looked. I saw you looking.", 3.0)
		_finish(-0.1 if _p.mind.level > 30.0 else -0.4, 0.1)


## Every moment you look costs you more of your mind. It stops when you look away.
func _be_drawn_in(dt: float) -> void:
	var before := _stare
	if looking_at_sole():
		_stare += dt
		_p.mind.hurt(lerpf(5.0, 12.0, minf(1.0, _stare / 4.0)) * dt)
		if int(_stare / 0.6) != int(before / 0.6):
			_game.sfx.play("heart", _p.head(), -2.0, 1.0 + 0.1 * minf(_stare, 4.0))
			for h in _p.hands:
				h.buzz(0.5, 0.1)
		if before < 1.5 and _stare >= 1.5 and not _p.mind.broken:
			_f.say("Caught you looking.", 2.5)
	else:
		_stare = maxf(0.0, _stare - dt * 4.0)
	_p.fx.set_layer("tease", 0.8 * minf(1.0, _stare / 4.0), Color(0.3, 0.06, 0.28))


## Where your head points: at the sole in front of you, or past it.
func looking_at_sole() -> bool:
	if eyes_covered():
		return false
	var from := _p.head()
	var way := -_p.camera.global_basis.z
	var centre := _sole_centre()
	if way.x > -0.05:
		return false
	var at := from + way * maxf(0.0, (centre.x - from.x) / way.x) - centre
	return absf(at.y) < 1.1 * Kitchen.K and absf(at.z) < 2.6 * Kitchen.K


## A spot in front of her face, in layout units from her eyes.
func _before_her(ahead: float, up: float) -> Vector3:
	return _f.body.eye() + ((_f.body.gaze() * Vector3(1, 0, 1)).normalized() * ahead + Vector3(0, up, 0)) * Kitchen.K


func eyes_covered() -> bool:
	if _p.flat:
		return Input.is_key_pressed(KEY_Q)
	var eyes := _p.head() - _p.camera.global_basis.z * 0.1
	return _p.hands.all(func(h: Hand) -> bool: return h.global_position.distance_to(eyes) < 0.2)


## Under her foot, slowly. Lying still ends it sooner. Usually.
func _run_crush(dt: float) -> void:
	if time < 2.5:
		return
	if time - dt < 2.5:
		_hold()
		_stand_over()
	var press := smoothstep(4.5, 9.0, time)
	_foot_down(lerpf(6.0, 0.42, press))
	_p.fx.set_layer("shadow", press * 0.4)
	_game.sfx.muffle(press * 0.7)
	if time < 9.0:
		return
	_p.fx.set_layer("grip", 0.5 + 0.1 * sin(time * 3.0), Color(0.25, 0.0, 0.03))
	if int(time - dt) != int(time):
		for limb: int in [BodyHealth.Part.L_ARM, BodyHealth.Part.R_ARM, BodyHealth.Part.L_LEG, BodyHealth.Part.R_LEG]:
			_p.health.damage(limb, lerpf(1.5, 5.0, _struggle), "her bare foot, slowly")
		_p.health.damage(BodyHealth.Part.THORAX, lerpf(2.0, 7.0, _struggle), "her bare foot, slowly")
		_game.sfx.play("crack", _p.head(), -12.0, 0.9)
		for h in _p.hands:
			h.buzz(1.0, 0.5)
	if time > lerpf(14.0, 20.0, _struggle):
		_p.fx.set_layer("grip", 0.0)
		_p.fx.set_layer("shadow", 0.0)
		_game.sfx.muffle(0.0)
		_f.say("There. Now you know your place." if _struggle < 0.4 else "Still kicking? Next time I won't stop.", 4.0)
		_finish(-0.2, -0.6 if _struggle < 0.4 else -0.25)


func _run_move() -> void:
	if time > 5.0:
		_finish(0.0, -0.45)


# --- Her foot on the floor ------------------------------------------------

## She sits down with her legs out, one foot on its side, its sole a wall in front of you.
func _to_the_floor() -> void:
	_clear_walls()
	_game.kitchen.dollhouse.visible = false
	var at := LAY * Kitchen.K
	_f.stage(at - Vector3(14.6, 0, 0) * Kitchen.K, at + Vector3(4, 2, 0) * Kitchen.K, 0.0)
	_f.body.lounge = 1.0
	_f.body.sit = 0.0
	# Sole toward +X, toes toward +Z, resting on its outer edge.
	_f.body.foot_lay[1] = Basis(Vector3.DOWN, Vector3.LEFT, Vector3.FORWARD)
	_f.body.feet[1] = at + Vector3(0, 1.0, 0) * Kitchen.K
	_f.body.feet[0] = at + Vector3(0, 0, -3.2) * Kitchen.K
	_wall(at + Vector3(-0.35, 1.0, 0) * Kitchen.K, Vector3(0.7, 2.0, 5.0) * Kitchen.K)
	_p.put(at + Vector3(1.6 + 1.2 * Kitchen.K, 0.05, 0), PI / 2.0)
	_f.bubble_at = at + Vector3(0.4 * Kitchen.K, 2.4 * Kitchen.K, 0)


func _sole_centre() -> Vector3:
	return _f.body.feet[1]


func _toes_way() -> Vector3:
	return -(_f.body.foot_lay[1] as Basis).z


## The dirt you can reach, from her heel to between her toes.
func _dirty_spots() -> void:
	spots.clear()
	for i in SPOTS:
		# Heel, ball and toes. The arch hardly touches the floor, and may be covered.
		var along: float = [-1.55, -1.3, -1.05, 0.5, 0.85, 1.2, 1.55, 1.85][i]
		var high := randf_range(1.45, 1.85) if along < 0.0 else randf_range(0.8, 1.7)
		var pos := _sole_centre() * Vector3(1, 0, 1) + _toes_way() * along * Kitchen.K + Vector3(0.02, high, 0)
		spots.append({pos = pos, left = 1.0, toes = i >= SPOTS - 2})
		var mark := Node3D.new()
		for n in 7:
			var bit := Toon.ball(randf_range(0.05, 0.12), Toon.mat(FriendBody.DIRT.darkened(randf() * 0.3)))
			bit.position = Vector3(0, randf_range(-0.22, 0.22), randf_range(-0.22, 0.22))
			bit.scale = Vector3(0.35, 1.0, 1.0)
			mark.add_child(bit)
		mark.position = pos
		add_child(mark)
		_marks.append(mark)


## Rub with your hands, or bring your face to it when she wants your tongue.
func _run_cleaning(dt: float) -> void:
	var tongue := act == "lick"
	if time - dt < 4.0 and time >= 4.0:
		_f.say("Every spot. Between the toes too.", 4.0)
	var left := 0
	for i in spots.size():
		var s := spots[i]
		if s.left <= 0.0:
			continue
		var work := 0.0
		if tongue:
			if _p.head().distance_to(s.pos) < 0.55:
				work = 0.45 * dt
				_p.mind.hurt(3.0 * dt)
		else:
			for h in _p.hands:
				if h.global_position.distance_to(s.pos) < 0.42:
					work += minf(h.velocity.length(), 2.5) * 0.3 * dt
		if work > 0.0:
			s.left -= work
			_marks[i].scale = Vector3.ONE * maxf(0.05, s.left)
			for h in _p.hands:
				h.buzz(0.15, 0.03)
			if s.left <= 0.0:
				_marks[i].visible = false
				washed.append(Vector4(s.pos.x, s.pos.y, s.pos.z, 0.95))
				if _f.body.rig != null:
					_f.body.rig.wash(washed)
				_game.sfx.play("pop", s.pos, -6.0, 0.8)
				if tongue and randf() < 0.08:
					_p.needs.sick = 75.0
					_game.hint("Your stomach turns.", 3.0)
				if s.toes and randf() < 0.35:
					# She closes them on you, because she can.
					_f.body.toe_grip[1] = 1.0
					_p.health.damage(BodyHealth.Part.L_ARM + randi() % 2, 7.0, "her toes")
					_f.say("Oops~", 2.0)
		if s.left > 0.0:
			left += 1
	_f.body.toe_grip[1] = move_toward(_f.body.toe_grip[1], 0.0, dt * 0.5)
	if (_p.global_position - _sole_centre()).length() > 6.0 * Kitchen.K:
		_f.say("And where do you think you're going?", 4.0)
		_finish(-0.3, 0.45)
		return
	var limit := 75.0 if tongue else 60.0
	if left > 0 and time < limit:
		return
	var share := 1.0 - left / float(SPOTS)
	_f.dirt *= 1.0 - 0.6 * share
	if left == 0:
		_f.say("Spotless. How dull." if boredom > 0.4 else "Mmh. Much better.", 4.0)
		_finish(0.3, -0.4)
	else:
		_f.say("You missed %d. I counted." % left, 4.0)
		_finish(0.0, 0.1 + 0.4 * (1.0 - share))


func _stand_over() -> void:
	var at := _p.global_position * Vector3(1, 0, 1)
	_f.body.foot_lay[1] = null
	_f.stage(at + Vector3(0, 0, 1.7) * Kitchen.K, at, 0.0)
	_f.body.yaw = -PI / 2.0
	for i in 2:
		_f.body.foot_yaw[i] = -PI / 2.0
	_f.body.ground = at + Vector3(-1.0, 0, -1.7) * Kitchen.K
	_f.body.feet[0] = at + Vector3(0, 0, -3.4) * Kitchen.K
	_foot_down(6.0)


func _foot_down(height: float) -> void:
	_f.body.feet[1] = Footprint.landing(_p.global_position * Vector3(1, 0, 1), _f.body.foot_yaw[1]) + Vector3(0, height, 0)
