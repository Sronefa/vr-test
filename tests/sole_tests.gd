extends SceneTree
## Every scene with her bare sole right on you: her skin never gets into your eyes, you die in
## those that can kill and in no others, and there is a way out where there should be one.
## godot --headless --path . --fixed-fps 72 -s tests/sole_tests.gd -- MODEL [IDS]

const CLEAR := 0.005  # metres from either eye to her skin
const ON_YOU := 0.03  # and this is how close it gets where she is right on your face
const CORNER := 2.1  # from the eye to the corner of the near plane, for each metre to its middle
const CRUSHED := 0.005
const JUMP := 0.45  # metres your view may move in a tick, as you are thrown on your back
## [action, way, what you do, seconds at most, whether it kills you]
const SCENES := [
	["ceiling", "", "", 85.0, false], ["ceiling", "", "shake", 60.0, true], ["book", "", "", 90.0, false], ["toes", "", "", 75.0, false],
	["nail", "hand", "", 30.0, false], ["nail", "leg", "", 30.0, false], ["nail", "neck", "", 30.0, false], ["nail", "neck", "shake", 30.0, true],
	["free phone", "", "", 115.0, true], ["free scale", "", "", 80.0, true], ["free scale", "", "crawl", 80.0, false],
	["free arch", "", "", 80.0, true], ["free arch", "", "shake", 60.0, false], ["free arch", "", "dodge", 30.0, false],
	["free asleep", "", "", 130.0, false], ["free asleep", "", "slow", 90.0, false],
	["crush", "flat", "", 60.0, false], ["end crush", "", "", 90.0, true],
	["free ticklish", "", "", 90.0, false], ["free ticklish", "", "shake", 90.0, false],
]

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
	load("res://scripts/game.gd").SETTINGS = "user://test_sole_settings_%s.cfg" % "".join(args).replace(" ", "")
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.SAVE = "user://test_sole_run_%s.cfg" % "".join(args).replace(" ", "")
	for i in 20:
		await physics_frame
	pl = game.player
	fr = game.friend
	_check_skin()
	for scene: Array in SCENES:
		if args.size() < 2 or scene[0] in args:
			seed(5)
			await _play(scene[0], scene[1], scene[2], scene[3], scene[4])
	print("%d failed" % failed)
	quit(mini(failed, 1))


## The sums in the script put her skin where they should.
func _check_skin() -> void:
	var press := SolePress.new(pl, fr)
	press.fresh()
	press.spare(Vector3.ZERO, 0.15, Vector3.UP)
	check(absf(press.bent(Vector3(0, -0.3, 0)).y - 0.15) < 0.03, "skin that is past you comes back to 15 cm")
	check(press.bent(Vector3(0, 2, 0)) == Vector3(0, 2, 0) and press.bent(Vector3(3, 0, 0)).is_equal_approx(Vector3(3, 0, 0)), "and stays where it is elsewhere")
	# Kafka's soles are flat as modelled (under 2 cm). There the skin that gives makes the hollow.
	var least := 0.05 if Character.chosen == "evelyn" else 0.0
	for i in 2:
		var hollow := SolePress.hollow(i)
		var high := (Footprint.soles[i] as Footprint.Sole).under(hollow.x, hollow.y) * Kitchen.K
		check(high < 1.0 and high > least, "foot %d has a hollow (%.2f m)" % [i, high])


func _press() -> SolePress:
	if game.captivity != null:
		return game.captivity.under_sole.press if game.captivity.trample._soft == null else game.captivity.trample._soft
	return fr.trick.press if fr.trick is SoleTricks.OnYou else null


func _on() -> bool:
	return fr.trick is SoleTricks.OnYou if game.captivity == null else game.captivity.act in UnderSole.LIST or game.captivity.act == "crush" or game.captivity.finish != null and game.captivity.finish.how == "crush"


func _play(id: String, way: String, how: String, most: float, kills: bool) -> void:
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
	var n := 0
	var cut := 0
	while t < most and _on() and not pl.health.dead:
		await physics_frame
		t += 1.0 / 72
		n += 1
		_do(how, t)
		held = held or pl.is_pinned or game.captivity != null
		jump = maxf(jump, pl.head().distance_to(was))
		was = pl.head()
		if n % 18 != 0 or _press() == null or not _on():
			continue
		var gap := INF
		for i in 2:
			if SolePress.foot_of(fr.body, i).origin.distance_to(pl.head()) < 9.0:
				for eye in pl.eyes():
					gap = minf(gap, _press().nearest(i, eye))
		last = gap
		cut += int(gap < pl.camera.near * CORNER)
		# The last few seconds of a scene that kills are not for the eyes any more.
		near = minf(near, gap if gap > CLEAR or not kills else gap + CLEAR - CRUSHED)
	check(t > 3.0, "%s begins" % name_)
	check(pl.health.dead == kills, "%s %s (%.0f s, %s)" % [name_, "kills you" if kills else "leaves you alive", t, pl.health.cause if pl.health.dead else "alive"])
	check(kills or not _on(), "%s comes to an end" % name_)
	check(near > CLEAR, "%s: never in your eyes (%.3f m, %.3f at the end)" % [name_, near, last])
	if (id in ["book", "toes", "crush", "end crush", "free phone", "free arch", "free asleep", "free ticklish"] or id == "ceiling" and kills or way == "neck") and how in ["", "shake"]:
		check(near < ON_YOU, "%s: but right in front of them" % name_)
	check(cut == 0, "%s: and the camera never cuts into it (%d times)" % [name_, cut])
	check(jump < JUMP, "%s: your view doesn't jump (%.2f m)" % [name_, jump])
	if how in ["crawl", "dodge"]:
		check(pl.health.hp[BodyHealth.Part.THORAX] > 80.0, "%s: you get away unharmed" % name_)
	elif not kills or how == "":
		check(held, "%s: it has you" % name_)
	if game.captivity == null and not kills:
		for i in 72 * 3:
			await physics_frame
		check(not pl.is_pinned and not pl.trampled and fr.body.sit < 0.05 and fr.body.bed == 0.0 and fr.body.perch == 0.0, "%s: afterwards all is as before" % name_)
	game.leave()
	pl.flat = true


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
		"dodge":
			if trick != null and trick.phase == "treads" and not pl.is_pinned:
				pl.global_position += Vector3(3, 0, 3) / 72
