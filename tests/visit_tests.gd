extends SceneTree
## Run: godot --headless --path . --fixed-fps 72 -s tests/visit_tests.gd
## What she does with you while she keeps you, with every step in between: nobody jumps from
## one place to another, she holds you with her fingertips, you face her, and her feet stay
## out of the floor. Names of acts after -- run only those, "all" runs every one.

const SOME := ["squeeze", "taste", "snot", "tease", "hover", "nudge", "rag", "crush", "heel", "spit", "redlight", "ice", "shoe"]
const FACE := 1.55
const ALL := ["squeeze", "taste", "smear", "snot", "bell", "nurse", "stare", "scrub", "lick", "tease", "hover", "nudge", "rag", "crush", "heel", "spit", "wipe", "music",
	"redlight", "flypaper", "leash", "ankle", "toe", "ice", "shaker", "jar", "shoe", "break", "eat limb", "stuffed", "tongue", "tooth", "needle", "bud", "glue", "mask", "tape", "burnt", "savour", "ear", "blind", "stuck", "spun", "five"]
const JUMP := 0.95  # metres in one frame. The game's fastest honest ride is well below it.

var _failed := 0
var _count := 0
var game: Node3D
var pl: Player
var fr: Friend


func _initialize() -> void:
	# Nobody breaks anything under a box, which is the foot of the simple body.
	Rig.use_packed = Array(OS.get_cmdline_user_args()).any(func(a: String) -> bool: return a in ["break", "savour", "ear", "stuck", "blind", "spun"])
	_run()


func check(ok: bool, what: String) -> void:
	_count += 1
	_failed += int(not ok)
	print(("ok    " if ok else "FAIL  ") + what)


func wait(seconds: float) -> void:
	for i in int(seconds * 72):
		await physics_frame


func _run() -> void:
	# Its own, or a test that runs beside it changes the size of everything.
	load("res://scripts/game.gd").SETTINGS = "user://test_visit_settings_%s.cfg" % "".join(OS.get_cmdline_user_args())
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await wait(0.3)
	pl = game.player
	fr = game.friend
	var acts: Array = OS.get_cmdline_user_args()
	game.SAVE = "user://visit_run_%s.cfg" % "".join(acts).left(20)
	if acts.is_empty():
		await _check_goo()
		await _check_sneeze()
	for what: String in SOME if acts.is_empty() else (ALL if acts[0] == "all" else acts):
		if what.begins_with("clean"):
			var parts := what.split("-")  # like clean-scrub-side-lazy
			await _check_cleaning(parts[1], parts[2], parts.size() > 3)
		else:
			await _check_visit(what)
	if acts.is_empty():
		for way: String in Captivity.POSTURES:
			await _check_cleaning("scrub", way)
		await _check_cleaning("lick", "over")
		await _check_cleaning("scrub", "side", true)
	print("%d checks, %d failed" % [_count, _failed])
	quit(1 if _failed > 0 else 0)


func _kept() -> Captivity:
	game.start(Friend.Mode.HUNTER)
	pl.health = BodyHealth.new()
	# Worn down by one visit after another, you would faint in the next smelly place.
	pl.mind.from_dict(Mind.new().to_dict())
	pl.mind.broken = false
	# Lying still is falling asleep, once the day has been long enough.
	game.clock = 0.0
	pl.needs.level.energy = 100.0
	fr.dirt = 0.6
	game._on_captured()
	game.captivity.trip.arrive()
	game.captivity.trip_over()
	await wait(0.5)
	game.captivity._at_the_window()
	return game.captivity


## How far your eyes are under the skin of her sole there, in metres.
func _under_sole(i: int) -> float:
	if fr.body.foot_lay[i] == null or Footprint.soles[i] == null:
		return 9.0
	var at: Vector3 = Transform3D(fr.body.foot_lay[i], fr.body.feet[i]).affine_inverse() * pl.camera.global_position / Kitchen.K
	var least := 9.0
	for a in 9:
		var r := 0.0 if a == 0 else 0.03
		var low: float = Footprint.soles[i].under(at.x + r * cos(a * TAU / 8.0), at.z + r * sin(a * TAU / 8.0))
		if low < INF and at.y < 1.0:
			least = minf(least, (low - at.y) * Kitchen.K)
	return least


func _key(on: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_W
	e.pressed = on
	Input.parse_input_event(e)
	Input.flush_buffered_events()


## On your own legs from spot to spot, for every way she can hold her feet. `lazy` leaves the
## last one, and what that costs you.
func _check_cleaning(what: String, way: String, lazy := false) -> void:
	seed(hash(what + way))
	game.rehearse(what, way)
	var c: Captivity = game.captivity
	var label := "%s %s" % [what, way]
	for i in 72 * 40:
		await physics_frame
		if c.act == what:
			break
	check(c.act == what and c.spots.size() == Captivity.SPOTS, "%s: %d dirty spots" % [label, c.spots.size()])
	pl.flat = true
	var near := 9.0
	var far: Array[String] = []
	var spots: Array = c.spots.duplicate()
	var arm: Vector3 = pl.hands[0].position
	if lazy:
		spots[-1].left = 3.0  # not done by accident either
	for n in spots.size() - int(lazy):
		var s: Dictionary = spots[n]
		var t := 0.0
		_key(true)
		var way_there := func() -> Vector3: return (s.pos + Vector3(0.35 if what == "scrub" else 0.2, 0, 0) - pl.head()) * Vector3(1, 0, 1)
		while t < 9.0 and way_there.call().length() > 0.12:
			var to: Vector3 = way_there.call()
			pl.origin.rotate_y(pl.facing().signed_angle_to(to.normalized(), Vector3.UP))
			await physics_frame
			t += 1.0 / 72
			near = minf(near, minf(_under_sole(0), _under_sole(1)))
		_key(false)
		pl.flat = false
		var eyes := pl.head()
		if s.left > 0.0 and eyes.distance_to(s.pos) > (1.2 if what == "scrub" else 1.0):
			far.append("%s from %s" % [s.pos.snappedf(0.1), eyes.snappedf(0.1)])
		for i in 72 * 5:
			if s.left <= 0.0 or c.act != what:
				break
			if what == "lick":
				pl.camera.global_position = s.pos + (s.lay as Basis).y * -0.3
			else:
				pl.hands[0].global_position = s.pos + Vector3(0.05, 0.12 * sin(i * 0.5), 0)
			await physics_frame
		pl.camera.position = Vector3(0, 1.6, 0)
		pl.hands[0].position = arm
		pl.flat = true
	check(far.is_empty(), "%s: you can walk to every one of them (not %s)" % [label, ", ".join(far)])
	check(near > 0.05, "%s: her foot stays out of your eyes (%.2f m)" % [label, near])
	if not lazy:
		await physics_frame
		check(c.act != what and c.forfeit == "" and fr.dirt < 0.45, "%s: and then her foot is clean (%.2f)" % [label, fr.dirt])
	var t := 0.0
	var rubbed := 0.0
	var fastest := 0.0
	near = 9.0
	var fingers := 9.0
	var was := pl.head()
	# She waits 100 seconds for a clean foot, however early you stopped. Then she picks you up from
	# where she sits, or gets up and fetches you if you are too far away. What comes after that is `t`.
	var waits := 0.0
	var fetches := 0.0
	while t < 140.0 and waits < 100.0 and fetches < 60.0 and c.act != "" and game.phase == game.Phase.KEPT:
		await physics_frame
		if lazy and c.act == what:
			waits += 1.0 / 72
		elif lazy and c.act == "visit":
			fetches += 1.0 / 72
		else:
			t += 1.0 / 72
		if OS.has_environment("DBG") and (was.distance_to(pl.head()) > 0.6 or _under_sole(1) < 0.1):
			print("SCRIPT %s t=%.2f d=%.2f sole=%.2f deep=%.2f held=%s step=%s at=%s" % [c.act, c.time, was.distance_to(pl.head()), _under_sole(1), c.teasing._deep, pl.held, c.visit.steps[0][0] if c.visit != null and not c.visit.steps.is_empty() else "", ((Transform3D(fr.body.foot_lay[1], fr.body.feet[1]).affine_inverse() * pl.camera.global_position / Kitchen.K).snappedf(0.01) if fr.body.foot_lay[1] != null else null)])
		fastest = maxf(fastest, was.distance_to(pl.head()))
		was = pl.head()
		if not pl.held:
			near = minf(near, minf(_under_sole(0), _under_sole(1)))
		if c.act == "rag":
			rubbed += 1.0 / 72
			near = minf(near, _under_sole(1))
			if fr.body.rig != null:
				fingers = minf(fingers, fr.body.eye_room(pl.eyes()))
	if lazy:
		check(rubbed > 12.0 and not pl.health.dead, "%s: miss one, and she rubs her sole with you (%.0f s)" % [label, rubbed])
		check(pl.marks.dirt > 0.4, "%s: which leaves its marks (%.2f)" % [label, pl.marks.dirt])
		check(game.phase == game.Phase.ENDING, "%s: until you pass out (%.0f s, after waiting for %.0f s and %.0f s to get you)" % [label, t, waits, fetches])
	else:
		check(c.act == "" and pl.origin.basis.y.y > 0.999, "%s: you get home, with your head on straight (%.0f s)" % [label, t])
	check(fastest < JUMP, "%s: without a jump (%.2f m in a frame)" % [label, fastest])
	check(near > 0.05 and fingers > 0.005, "%s: nothing goes through your eyes (sole %.2f m, fingers %.2f m)" % [label, near, fingers])


## From the dollhouse out to wherever she wants you, all of it, and back in.
func _check_visit(what: String) -> void:
	var c := await _kept()
	if what in ["scrub", "lick", "rag"]:
		fr.dirt = 0.8
	pl.marks.collar = what in ["leash", "ankle", "toe"]
	Trample.only = what if what in ["heel", "spit"] else "flat"
	if what in ["ankle", "toe"]:
		c._asked = what
	c.start("crush" if what in ["heel", "spit"] else "leash" if what in ["ankle", "toe"] else what)
	var was := pl.head()
	var she := fr.body.ground
	var feet: Array[Vector3] = [fr.body.feet[0], fr.body.feet[1]]
	var fastest := 0.0
	var where := ""
	var kick := ""
	var loose := ""
	var strode := 0.0
	var kicked := 0.0
	var gap := 0.0
	var away := 0.0
	var turned := 0.0
	var spun := ""
	var back := ""
	var deep := ""
	var view := pl.facing()
	var sunk := 0.0
	var t := 0.0
	var held := 0.0
	var near := 9.0
	var nearest := ""
	var face := 9.0  # layout units from between her eyes to yours
	var faced := ""
	# One loser goes into a box and the other under her foot. PRICE picks something else.
	c.games.owed = OS.get_environment("PRICE") if OS.has_environment("PRICE") else ("ice" if what == "redlight" else "crush")
	var short := 0.0
	var price := ""
	while t < (380.0 if what in ["savour", "tooth"] else 260.0) and c.act != "" and not pl.health.dead and game.phase == game.Phase.KEPT:
		await physics_frame
		t += 1.0 / 72
		if c._fate in ["swallowed", "finished"]:
			c._fate = "spat"
		if c.act == "ice" and pl.cold > 0.6:
			pl.cold = 0.3
		if what in ["music", "redlight"]:
			# You lose, but you live to see what that costs.
			for i in pl.health.hp.size():
				pl.health.hp[i] = maxf(pl.health.hp[i], 40.0)
			if c.act != what and c.act in Games.FORFEITS:
				price = c.act
		if fr.body.rig != null and fr.body.crouch == 0.0 and (c.act == "crush" or c.act != "visit" and fr.body.feet[1].y < 0.3 and fr.body.foot_lay[1] == null):
			var ankle: Vector3 = fr.body.foot_frame(1) * Vector3(0, fr.body.rig.ankle_height, 1.1)
			short = maxf(short, (fr.body.rig.joint("rightFoot") - ankle).length() * Kitchen.K)
		var now := pl.head()
		var here := "%s %s at %.1f s" % [c.act, c.visit.steps[0][0] if c.visit != null and not c.visit.steps.is_empty() else "", t]
		if now.distance_to(was) > fastest:
			fastest = now.distance_to(was)
			where = here
		was = now
		strode = maxf(strode, fr.body.ground.distance_to(she))
		she = fr.body.ground
		for i in 2:
			if fr.body.feet[i].distance_to(feet[i]) > kicked:
				kicked = fr.body.feet[i].distance_to(feet[i])
				kick = here
			feet[i] = fr.body.feet[i]
			# A foot that is up across her leg, or on its way there, has its shin beside it.
			# And in the middle of a step her toes bend, which that height knows nothing of.
			if fr.body.foot_lay[i] != null and (what not in ["rag", "savour"] or fr.body.feet[i].y < 1.5) and not (what in ["ear", "stuck"] and fr.body.step[i] >= 0.0):
				var low: float = fr.body.lying_height(i, fr.body.foot_lay[i]) - fr.body.feet[i].y
				if low > sunk:
					sunk = low
					deep = here
		if pl.held:
			held += 1.0 / 72
			var off_face := fr.body.eye().distance_to(pl.head()) / Kitchen.K
			if off_face < face and c.tasting.maw == null and c.breaking.maw == null:
				face = off_face
				faced = here
			if view.angle_to(pl.facing()) > turned:
				turned = view.angle_to(pl.facing())
				spun = here
			if c.tasting.maw == null or not c.tasting.maw.inside:
				var room: float = fr.body.eye_room(pl.eyes())
				if room < near:
					near = room
					nearest = here
			if held > 1.5 and c.breaking.maw == null and fr.body.grasp_close > 0.95 and fr.body.rig != null:
				if pl.gap_to(fr.body.fingertips()) > gap:
					gap = pl.gap_to(fr.body.fingertips())
					loose = here
			var to := (fr.body.ground - now) * Vector3(1, 0, 1)
			if held > 1.5 and to.length() > 3.0 and fr.body.grasp != null and c.act != "tooth":  # you look out of her mouth there
				if pl.facing().angle_to(to.normalized()) > away:
					away = pl.facing().angle_to(to.normalized())
					back = here
		else:
			held = 0.0
		view = pl.facing()
	# At her toe it can be your end, if her dice say so.
	var out: bool = what in ["burnt", "savour"] and game.phase == game.Phase.ENDING  # you pass out in those
	check(c.act == "" or out or c.owning.tied_to == "toe" and pl.health.dead, "%s: comes to an end (%.0f s)" % [what, t])
	if pl.health.dead:
		print("  died of " + pl.health.cause)
	check(fastest < JUMP, "%s: you never jump (%.2f m in a frame, %s)" % [what, fastest, where])
	check(strode < 0.6 and kicked < 1.9, "%s: neither does she (%.2f), nor her feet (%.2f, %s)" % [what, strode, kicked, kick])
	check(turned < deg_to_rad(5.0), "%s: your view turns calmly (%.1f degrees in a frame, %s)" % [what, rad_to_deg(turned), spun])
	check(face > (0.75 if what in ["taste", "tooth"] else FACE), "%s: her face doesn't come down over you (%.1f, %s)" % [what, face, faced])
	# Her sole is between the two of you there.
	check(away < (1.0 if what in ["rag", "savour"] else 0.75), "%s: you face her in her hand (%.0f degrees off, %s)" % [what, rad_to_deg(away), back])
	if near < 9.0:
		check(near > 0.005, "%s: her fingers stay out of your eyes (%.2f m, %s)" % [what, near, nearest])
	# Her hand gives way for your eyes, so it is not always tight round you.
	check(gap < 0.55, "%s: her fingertips are on you (%.2f m off, %s)" % [what, gap, loose])
	check(short < 0.4, "%s: her leg is long enough for where she steps (%.2f m short)" % [what, short])
	if what == "heel":
		var leg := BodyHealth.Part.L_LEG + c.trample.leg
		check(pl.health.is_crushed(leg) and pl.health.fractured[leg] and not pl.health.is_crushed(BodyHealth.Part.L_LEG + 1 - c.trample.leg), "heel: one of your legs is broken for good, the other isn't")
	if what == "spit":
		check(pl.goo.covered() > 0.3 and pl.marks.saliva > 0.3, "spit: it is all over your face (%.2f)" % pl.goo.covered())
	if what in ["music", "redlight"]:
		check(price != "", "%s: you lost, and pay for it before you go home (%s)" % [what, price])
	# Standing on her heel, some of it hangs on her shin and is higher than its foot says.
	check(sunk < (0.12 if what == "heel" else 0.03), "%s: her feet stay out of the floor (%.2f, %s)" % [what, sunk, deep])
	check(pl.health.dead or out or pl.active and not pl.is_pinned and not pl.held and fr.body.grasp == null, "%s: then she lets go" % what)
	var there: String = {"jar": "jar", "shoe": "boot"}.get(what, "dollhouse")
	check(pl.health.dead or out or c.place == there, "%s: and you are in the %s (%s)" % [what, there, c.place])
	if what == "shoe":
		# Out of there again by her hand.
		await wait(3.0)
		c._vanish()
		c.time = c.alone_for - 11.0
		c.next = "squeeze"
		t = 0.0
		while t < 60.0 and c.act != "squeeze":
			await physics_frame
			t += 1.0 / 72
			var far := pl.head().distance_to(was)
			was = pl.head()
			fastest = maxf(fastest if t > 0.1 else 0.0, far)
		check(c.act == "squeeze" and fastest < JUMP, "she walks up to the boot and pulls you out (%.0f s, %.2f m in a frame)" % [t, fastest])


## Spit wipes off, snot leaves a film until you wash.
func _check_goo() -> void:
	game.start(Friend.Mode.HUNTER)
	fr.enabled = false
	pl.flat = false
	var goo := pl.goo
	goo.clean()
	await wait(0.1)
	check(not goo.visible, "a clean face to begin with")
	goo.splat("snot", 0.75)
	await wait(0.1)
	var full := goo.covered()
	check(goo.visible and full > 0.15 and full < 0.95, "snot covers part of your view (%.2f)" % full)
	await wait(4.0)
	check(goo.covered() > full * 0.7, "and stays there by itself (%.2f)" % goo.covered())
	var h := pl.hands[1]
	for i in 72 * 9:
		h.position = pl.camera.position + pl.camera.basis * Vector3(0.2 * sin(i * 0.12), 0.16 * sin(i * 0.017), -0.13)
		await physics_frame
	check(goo.covered() < 0.12 and goo.wiped > full * 0.6, "wiping with your hand clears it (%.2f left)" % goo.covered())
	check(goo.visible, "but for a thin film")
	goo.rinse(1.0)
	h.position = Vector3(0.3, 1.0, -0.3)
	await wait(0.1)
	check(not goo.visible, "that water takes off")
	goo.soak(0.85)
	goo.splat("saliva", 1.0)
	check(not goo._due.is_empty(), "spit lands over a few frames, not all in one")
	await wait(0.8)
	check(goo._due.is_empty() and goo.covered() > 0.5, "but soon it is all there (%.2f)" % goo.covered())
	var seen := 0
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if m.layers & Layers.BLURRED and m.is_visible_in_tree():
			seen += 1
	# The house is cut up by room, and about half of the pieces are behind you.
	check(seen > 10 and seen < 160, "the blurred picture behind it leaves out small things (%d in it)" % seen)
	check(fr.body.rig == null or fr.body.rig.find_children("*", "MeshInstance3D", true, false).all(func(m: MeshInstance3D) -> bool: return m.layers & Layers.BLURRED == 0), "and all that is costly about her")
	await wait(FaceGoo.DRIES + 5.0)
	var crust: float = goo._spit_most
	check(goo.visible and goo.dried() == 1.0 and crust > 0.5, "dry spit is still in the way (%.2f)" % crust)
	for i in 72 * 16:
		h.position = pl.camera.position + pl.camera.basis * Vector3(0.24 * sin(i * 0.12), 0.18 * sin(i * 0.017), -0.13)
		await physics_frame
	check(goo.covered() < 0.12, "until you wipe it (%.2f left)" % goo.covered())
	h.position = Vector3(0.3, 1.0, -0.3)
	goo.clean()
	await wait(1.5)
	check(not goo.near(pl.head() - Vector3(0, 1.2, 0), Vector3.UP, 0.5) and not goo.visible, "snot on the floor stays on the floor")
	check(goo.near(pl.head() - Vector3(0, 0.3, 0), Vector3.UP, 0.5), "but not with your face nearly in it")
	await wait(0.1)
	check(goo.visible and goo.covered() > 0.005, "then it is on your view (%.3f)" % goo.covered())
	var missed := 0
	for i in 200:
		goo.clean()
		goo._again = 0.0
		goo.near(pl.head() - Vector3(0, 0.3, 0), Vector3.UP, 0.5)
		missed += int(goo.covered() <= 0.005)
	check(missed == 0, "every time (%d of 200 missed)" % missed)
	goo.clean()
	pl.flat = true


func _check_sneeze() -> void:
	game.start(Friend.Mode.HUNTER)
	fr.enabled = false
	pl.global_position = Vector3(-28, 0.05, 0)
	fr.stage(Vector3(-28, 0, 9), pl.head(), 0.0)
	await wait(0.3)
	var s := Sneeze.new(game)
	game.add_child(s)
	s.burst(pl.head() + Vector3(0, 1.0, 0))
	await wait(10.0)  # it is a long way down from her nose
	var stuck := 0
	for r in s._rests:
		stuck += int(r == 1)
	check(stuck > 20, "what misses you sticks to the floor and the walls (%d)" % stuck)
	await wait(Sneeze.STAYS)
	check(not is_instance_valid(s), "and is gone after a while")
	# The same across a room, from high up.
	pl.goo.clean()
	fr.stage(Vector3(-10, 0, 26) * Kitchen.K, pl.head(), 0.0)
	pl.global_position = Vector3(-10, 0.05, 6) * Kitchen.K
	await wait(0.5)
	game.accidents._warning = 2.2
	game.accidents._get_snot()
	await wait(1.4)
	s = game.accidents._snot
	check(s._strands[0].on and s._strands[0].tip.y < s.nose().y - 1.0, "it hangs from her nose before she sneezes")
	await wait(5.0)
	var close := 0
	for i in Sneeze.BIG:
		close += int(s._rests[i] == 2 or s._at[i].distance_to(pl.global_position) < 12.0 * Kitchen.K)
	check(s.flew() and close > 8, "and it comes down around you (%d of %d)" % [close, Sneeze.BIG])
	game.start(Friend.Mode.HUNTER)
	await wait(0.1)
	check(not is_instance_valid(s), "a new day begins clean")
