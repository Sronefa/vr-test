extends SceneTree
## Every scene with her bare sole right on you: her skin never gets into your eyes, you die in
## those that can kill and in no others, and there is a way out where there should be one.
## godot --headless --path . --fixed-fps 72 -s tests/sole_tests.gd -- MODEL [IDS, or ID:WAY]

const CLEAR := 0.005  # metres from either eye to her skin
const ON_YOU := 0.03  # and this is how close it gets where she is right on your face
const CORNER := 2.1  # from the eye to the corner of the near plane, for each metre to its middle
const CRUSHED := 0.005
const JUMP := 0.45  # metres your view may move in a tick, as you are thrown on your back
## [action, way, what you do, seconds at most, whether it kills you]
const SCENES := [
	["ceiling", "lid", "", 85.0, false], ["ceiling", "roll", "", 95.0, false], ["ceiling", "lid", "shake", 60.0, true], ["book", "", "", 130.0, false], ["toes", "", "", 75.0, false],
	["nail", "hand", "", 30.0, false], ["nail", "leg", "", 30.0, false], ["nail", "neck", "", 30.0, false], ["nail", "neck", "shake", 30.0, true],
	["free phone", "plain", "", 115.0, true], ["free phone", "roll", "", 125.0, true], ["free scale", "", "", 80.0, true], ["free scale", "", "crawl", 80.0, false],
	["free arch", "plain", "", 80.0, true], ["free arch", "roll", "", 90.0, true], ["free arch", "plain", "shake", 60.0, false],
	["free arch", "roll", "shake", 75.0, false], ["free arch", "plain", "dodge", 30.0, false],
	["free asleep", "", "", 130.0, false], ["free asleep", "", "slow", 90.0, false],
	["crush", "flat", "", 60.0, false], ["end crush", "", "", 90.0, true],
	["free ticklish", "plain", "", 90.0, false], ["free ticklish", "roll", "", 100.0, false], ["free ticklish", "roll", "shake", 100.0, false],
	["free wetfloor", "", "", 90.0, true], ["free wetfloor", "", "shake", 60.0, false],
	["free flipflop", "", "", 110.0, false], ["free flipflop", "", "shake", 60.0, false],
	["free pebble", "", "", 160.0, true], ["free pebble", "", "shake", 90.0, false],
	["free file", "", "", 130.0, true], ["free file", "", "shake", 80.0, false],
	["free splinter", "", "", 110.0, false], ["free plaster", "", "", 160.0, false],
	["free cream", "", "", 120.0, false],
	["cramp", "", "", 75.0, false], ["cramp", "", "shake", 50.0, false],
	["workout", "", "", 90.0, true], ["workout", "", "leave", 90.0, false],
	["break", "leg", "", 60.0, false], ["break", "arm", "", 60.0, false], ["break", "leg", "shake", 60.0, false], ["break", "arm", "shake", 60.0, false],
	["ear", "", "", 110.0, false], ["stuck", "", "", 110.0, false], ["blind", "", "", 60.0, false], ["blind", "", "shake", 60.0, false], ["spun", "", "", 60.0, false],
	["free kick", "", "combo", 6.0, false], ["free toes", "", "combo", 9.0, false],
	["demo", "grape", "", 60.0, false], ["demo", "walnut", "", 50.0, false],
	["free dance", "", "", 70.0, true], ["free dance", "", "leave", 90.0, false],
	["free roller", "", "", 120.0, true], ["free roller", "", "shake", 110.0, false],
	["free drain", "", "", 70.0, true], ["free drain", "", "shake", 60.0, false],
	["free footbath", "", "", 150.0, false], ["free footbath", "", "shake", 110.0, false],
	["free radiator", "", "", 100.0, false], ["free radiator", "", "shake", 80.0, false],
	["free bedend", "", "", 120.0, false], ["free bedend", "", "slow", 110.0, false],
]
## Here her foot takes you along with it, as fast as it goes.
const CARRIED := ["free wetfloor", "free flipflop", "free pebble", "free file", "free splinter", "free plaster", "free cream", "free footbath", "ear", "stuck"]
const SWUNG := 0.95
const TURNS := 2.6  # radians a second your view may turn while she rolls you: slow enough to see

var game: Node3D
var pl: Player
var fr: Friend
var failed := 0


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	_run()


func check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["ok  " if ok else "FAIL", what])
	failed += int(not ok)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	Character.chosen = args[0] if not args.is_empty() else "evelyn"
	load("res://scripts/game.gd").SETTINGS = "user://test_sole_settings_%s.cfg" % "".join(args).replace(" ", "").replace("/", "_")
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.SAVE = "user://test_sole_run_%s.cfg" % "".join(args).replace(" ", "").replace("/", "_")
	for i in 20:
		await physics_frame
	pl = game.player
	fr = game.friend
	_check_skin()
	var scenes := SCENES.duplicate()
	if args.size() > 1 and "/" in args[1]:
		# "2/4" is the second quarter of them.
		var part := int(args[1].get_slice("/", 0)) - 1
		var parts := int(args[1].get_slice("/", 1))
		scenes = range(scenes.size()).filter(func(n: int) -> bool: return n % parts == part).map(func(n: int) -> Array: return SCENES[n])
		args = args.slice(0, 1)
	for scene: Array in scenes:
		if args.size() < 2 or scene[0] in args or "%s:%s" % [scene[0], scene[1]] in args:
			seed(5)
			await _play(scene[0], scene[1], scene[2], scene[3], scene[4])
	print("%d failed" % failed)
	quit(mini(failed, 1))


## The sums in the script put her skin where they should.
func _check_skin() -> void:
	var press := SolePress.new(pl, fr)
	press.fresh()
	press.sag(Vector3.ZERO, 9.0, Vector3.UP, 1.0)
	check(press.bent(Vector3.ZERO).length() <= SolePress.MOST_SAG + 0.001, "her sole is firm: it never gives more than %.1f cm" % (SolePress.MOST_SAG * 100.0))
	press.fresh()
	# Kafka's soles are flat as modelled (under 2 cm). There the skin that gives makes the hollow.
	var least := 0.05 if Character.chosen == "evelyn" else 0.0
	for i in 2:
		var hollow := SolePress.hollow(i)
		var high := (Footprint.soles[i] as Footprint.Sole).under(hollow.x, hollow.y) * Kitchen.K
		check(high < 1.0 and high > least, "foot %d has a hollow (%.2f m)" % [i, high])


func _press() -> SolePress:
	if game.captivity != null:
		if game.captivity.act in FootSenses.THESE:
			return game.captivity.foot_senses.press
		if game.captivity.act in FootPlay.PLAY:
			return game.captivity.foot_play.press
		if game.captivity.act == "break":
			return game.captivity.breaking.press
		return game.captivity.under_sole.press if game.captivity.trample._soft == null else game.captivity.trample._soft
	return fr.trick.press if fr.trick is SoleTricks.OnYou else null


func _on() -> bool:
	return fr.trick is SoleTricks.OnYou if game.captivity == null else game.captivity.act in UnderSole.LIST + FootPlay.PLAY + FootSenses.THESE + ["break"] or game.captivity.act == "crush" or game.captivity.finish != null and game.captivity.finish.how == "crush"


func _part() -> String:
	return "in %s" % (fr.trick as SoleTricks.OnYou).phase if fr.trick is SoleTricks.OnYou else "at %.1f s" % (game.captivity.time if game.captivity != null else 0.0)


func _play(id: String, way: String, how: String, most: float, kills: bool) -> void:
	if how == "combo":
		await _combo(id, most)
		return
	var name_ := "%s%s" % [ActionList.title(id, way), "" if how == "" else ", " + how]
	game.rehearse(id, way)
	var wait := 0.0
	while wait < 60.0 and not _on():
		await physics_frame
		wait += 1.0 / 72
	var t := 0.0
	var near := INF
	var last := INF
	var held := false
	var jump := 0.0
	var was := pl.head()
	var rolls := way == "roll" or id == "book"
	var looked := pl.camera.global_basis.orthonormalized()
	var lay := false
	var turns := 0.0
	var high := 0.0
	var heels := 0.0
	var n := 0
	var cut := 0
	var within := 0
	var off := 0.0
	var when := []  # in which part of the scene something was wrong
	while t < most and _on() and not pl.health.dead:
		await physics_frame
		t += 1.0 / 72
		n += 1
		_do(how, t)
		held = held or pl.is_pinned or game.captivity != null
		if pl.head().distance_to(was) > (SWUNG if id in CARRIED else JUMP):
			when.append("jump " + _part())
		jump = maxf(jump, pl.head().distance_to(was))
		was = pl.head()
		if rolls and n % 18 == 0:
			var looks := pl.camera.global_basis.orthonormalized()
			var down := pl.trampled or id == "book"
			if down and lay:
				turns = maxf(turns, looked.get_rotation_quaternion().angle_to(looks.get_rotation_quaternion()) * 4.0)
			looked = looks
			lay = down
			high = maxf(high, pl.head().y)
			if id == "book" and game.captivity != null:
				heels = game.captivity.under_sole._height("heel")
		if n % 18 != 0 or _press() == null or not _on():
			continue
		var gap := INF
		for i in 2:
			if SolePress.foot_of(fr.body, i).origin.distance_to(pl.head()) < 9.0:
				for eye in pl.eyes():
					gap = minf(gap, _press().nearest(i, eye))
				if n % 72 == 0:
					var apart := _press().drawn_off(i, pl.head())
					if apart >= 0.015:
						when.append("drawn %.1f mm away %s" % [apart * 1000.0, _part()])
					off = maxf(off, apart)
					var there := _press().inside(i, pl.head())
					within += int(there)
					if there:
						when.append("inside %s, %.2f m from her skin" % [_part(), _press().nearest(i, pl.head())])
		last = gap
		cut += int(gap < pl.camera.near * CORNER)
		if gap < pl.camera.near * CORNER or gap < CLEAR and not kills:
			when.append("near %.3f " % gap + _part())
		# The last few seconds of a scene that kills are not for the eyes any more.
		near = minf(near, gap if gap > CLEAR or not kills else gap + CLEAR - CRUSHED)
	if not when.is_empty():
		print("  (%s)" % ", ".join(when.filter(func(w: String) -> bool: return not w.begins_with("jump")).slice(0, 8) + when.slice(0, 2) + when.slice(-2)))
	check(t > 3.0, "%s begins" % name_)
	check(pl.health.dead == kills, "%s %s (%.0f s, %s)" % [name_, "kills you" if kills else "leaves you alive", t, pl.health.cause if pl.health.dead else "alive"])
	check(kills or not _on(), "%s comes to an end" % name_)
	check(near > CLEAR, "%s: never in your eyes (%.3f m, %.3f at the end)" % [name_, near, last])
	if (id in ["book", "toes", "crush", "end crush", "free phone", "free arch", "free asleep", "free ticklish"] or id == "ceiling" and kills or way == "neck") and how in ["", "shake"]:
		# The nail and her toes leave you room to see them, and her face.
		var room: float = {"nail": 0.6, "toes": 0.12}.get(id, ON_YOU)
		check(near < room, "%s: but right in front of them" % name_)
	check(within == 0, "%s: you are never inside of her foot (%d times)" % [name_, within])
	check(off < 0.015, "%s: and her foot is drawn where it is (%.1f mm)" % [name_, off * 1000.0])
	check(cut == 0, "%s: and the camera never cuts into it (%d times)" % [name_, cut])
	check(jump < (SWUNG if id in CARRIED else JUMP), "%s: your view doesn't jump (%.2f m)" % [name_, jump])
	if rolls:
		check(turns < TURNS and (turns > 0.5 or how != ""), "%s: slow enough to see where you are (%.1f rad/s)" % [name_, turns])
	if id == "book":
		check(high > heels - 0.2, "%s: and between her heels you are in the middle of them (%.1f of %.1f m up)" % [name_, high, heels])
	if how in ["crawl", "dodge"]:
		check(pl.health.hp[BodyHealth.Part.THORAX] > 80.0, "%s: you get away unharmed" % name_)
	elif how != "leave" and (not kills or how == ""):
		check(held, "%s: it has you" % name_)
	if game.captivity == null and not kills:
		for i in 72 * 3:
			await physics_frame
		check(not pl.is_pinned and not pl.trampled and fr.body.sit < 0.05 and fr.body.bed == 0.0 and fr.body.perch == 0.0, "%s: afterwards all is as before" % name_)
	game.leave()
	pl.flat = true


## The stomp that misses, and what the same foot does next. All of it is fast, so every tick counts.
func _combo(id: String, most: float) -> void:
	var name_ := ActionList.title(id, "")
	game.rehearse(id, "")
	pl.health.hp.fill(1000.0)
	var press := SolePress.new(pl, fr)
	var state: int = {"free kick": Friend.State.KICK, "free toes": Friend.State.PINNING}[id]
	var had := false
	var near := INF
	var within := 0
	var jump := 0.0
	var was := pl.head()
	var when := []
	for n in int(most * 72):
		await physics_frame
		had = had or fr.state == state and (id == "free toes" or fr._hit_you)
		if fr.state == Friend.State.GRAB or pl.held:
			break
		jump = maxf(jump, pl.head().distance_to(was))
		was = pl.head()
		for i in 2:
			if SolePress.foot_of(fr.body, i).origin.distance_to(pl.head()) > 12.0:
				continue
			var gap := INF
			for eye in pl.eyes():
				gap = minf(gap, press.nearest(i, eye))
			var there := press.inside(i, pl.head())
			within += int(there)
			near = minf(near, gap)
			if there or gap < pl.camera.near * CORNER:
				when.append("%.2f s %.2f m%s, foot %d, %s" % [n / 72.0, gap, " inside" if there else "", i, Friend.State.keys()[fr.state]])
	if not when.is_empty():
		print("  (%s)" % ", ".join(when.slice(0, 6) + when.slice(-3)))
	check(had, "%s: it has you" % name_)
	check(when.is_empty(), "%s: her foot never gets into your eyes (%.2f m)" % [name_, near])
	check(jump < JUMP, "%s: your view doesn't jump (%.2f m)" % [name_, jump])
	game.leave()


func _do(how: String, t: float) -> void:
	var trick := fr.trick as SoleTricks.OnYou
	match how:
		"shake", "slow":
			pl.flat = false
			var much := Vector2(9.0, 0.03) if how == "shake" else Vector2(4.0, 0.006)
			for h in pl.hands:
				h.position += Vector3(sin(t * much.x), 0, cos(t * much.x)) * much.y
		"crawl":
			if trick != null and trick.phase not in ["", "comes"] and not pl.is_pinned:
				pl.global_position.x += 0.9 / 72
		"leave":
			if game.captivity != null and game.captivity.act == "workout" and not pl.is_pinned:
				pl.global_position += ((Captivity.LAY + Vector3(9, 0, 0)) * Kitchen.K - pl.global_position).limit_length(4.0 / 72) * Vector3(1, 0, 1)
			if trick != null and trick.phase == "dances" and not pl.is_pinned:
				pl.global_position += (Vector3(47.5, 0, 76) * Kitchen.K - pl.global_position).limit_length(6.0 / 72) * Vector3(1, 0, 1)
		"dodge":
			if trick != null and trick.phase == "treads" and not pl.is_pinned:
				pl.global_position += Vector3(3, 0, 3) / 72
