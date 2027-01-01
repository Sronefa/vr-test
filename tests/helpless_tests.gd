extends SceneTree
## Run: godot --headless --path . --fixed-fps 72 -s tests/helpless_tests.gd [-- a|b|c]
## Blood loss, long falls, lying there, what she does with someone who can't get up, and
## lying under her foot with your body in view.

const P := BodyHealth.Part

var _failed := 0
var _count := 0
var game: Node3D
var pl: Player
var fr: Friend


func _initialize() -> void:
	Rig.use_packed = false
	_run()


func check(ok: bool, what: String) -> void:
	_count += 1
	if not ok:
		_failed += 1
	print(("ok    " if ok else "FAIL  ") + what)


func wait(seconds: float) -> void:
	for i in int(seconds * 72):
		await physics_frame


func fresh(mode := Friend.Mode.HUNTER, at := Vector3(20, 0, -9)) -> void:
	game.to_menu()
	await wait(0.1)
	game.start(mode)
	fr.traits = Friend.PLAIN
	fr._place_at(at * Kitchen.K, 0.0)
	fr.knows = fr.hostile
	await wait(0.2)


## Off the edge of the counter.
func fall_down() -> void:
	pl.global_position = Vector3(-10, 18.1, -17.0) * Kitchen.K + Vector3(0, 0, 3)
	await wait(4.0)


func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	game.SAVE = "user://test_helpless%d.cfg" % OS.get_process_id()
	game.SETTINGS = "user://test_helpless_settings%d.cfg" % OS.get_process_id()
	root.add_child(game)
	pl = game.player
	fr = game.friend
	await wait(0.3)
	var parts := {a = [_check_blood, _check_falls, _check_under_her], b = [_check_who_comes], c = [_check_spat_out, _check_endings]}
	var asked := OS.get_cmdline_user_args()
	for part: String in parts:
		if asked.is_empty() or part in asked:
			for test: Callable in parts[part]:
				await test.call()
	var files := [game.SAVE, game.SETTINGS]
	game.queue_free()
	await wait(0.1)
	for file: String in files:
		DirAccess.remove_absolute(file)
	print("%d checks, %d failed" % [_count, _failed])
	quit(1 if _failed > 0 else 0)


func _check_blood() -> void:
	var h := BodyHealth.new()
	for i in 72 * 60:
		h.bleed[P.L_LEG] = BodyHealth.Bleed.HEAVY
		h.bleed[P.R_ARM] = BodyHealth.Bleed.HEAVY
		h.clot[P.L_LEG] = 45.0
		h.clot[P.R_ARM] = 45.0
		h.tick(1.0 / 12.0)
	check(not h.dead and h.blood == BodyHealth.BLOOD_LEAST and h.faint() == 1.0, "bleeding for six minutes does not kill (%.1f L)" % h.blood)
	h.bleed.fill(BodyHealth.Bleed.NONE)
	for i in 600:
		h.tick(1.0)
	check(h.blood > 3.0 and h.faint() < 1.0, "it comes back slowly (%.1f L)" % h.blood)


func _check_falls() -> void:
	await fresh()
	fr.enabled = false
	await fall_down()
	check(not pl.health.dead and pl.floored > 15.0 and pl.prone, "a fall from the counter leaves you alive on the floor (%.0f s)" % pl.floored)
	check(pl.health.hp[P.THORAX] < 12.0 and pl.health.locomotion() == BodyHealth.Move.CRAWL, "but hardly (%.0f)" % pl.health.hp[P.THORAX])
	var was := pl.global_position
	pl.toggle_prone()
	pl.jump()
	await wait(2.0)
	check(pl.prone and pl.global_position.distance_to(was) < 0.2, "you can't move")
	pl.floored = 0.1
	await wait(0.5)
	check(pl.floored <= 0.0 and pl.active and not pl.health.dead, "in the end you can crawl again")
	await fresh()
	fr.enabled = false
	pl.health.hp[P.THORAX] = 25.0
	await fall_down()
	check(pl.health.dead and pl.health.cause == "a long fall", "it kills you if you were badly hurt already (%s)" % pl.health.cause)


func on_your_body(what: String, foot: Vector3, yaw: float, side: int, clear := Player.OVERHEAD) -> void:
	var flat := foot * Vector3(1, 0, 1)
	var over_eyes := Footprint.under(pl.head() * Vector3(1, 0, 1), flat, yaw, side)
	var on := 0
	for i in 12:
		if Footprint.contains((pl.head() - pl.prone_dir * (0.7 + 0.08 * i)) * Vector3(1, 0, 1), flat, yaw, side):
			on += 1
	check(pl.trampled and pl.facing().dot(-pl.prone_dir) > 0.8 and over_eyes >= clear and on >= 6,
		"%s: you look along your body, and her foot is on it (%.1f above your eyes, %d of 12)" % [what, over_eyes, on])


## Her sole, tilted as it is, against the highest thing under it. Below 0 she presses you in.
func rests_on_you(what: String) -> void:
	var foot := Transform3D(fr.body.foot_lay[1], fr.body.feet[1])
	var sole: Footprint.Sole = Footprint.soles[1]
	var gap := INF
	var parts := pl.body_points()
	for part: int in [BodyHealth.Part.THORAX, BodyHealth.Part.STOMACH, BodyHealth.Part.L_LEG, BodyHealth.Part.R_LEG]:
		for p: Vector3 in parts[part]:
			var at := foot.affine_inverse() * p / Kitchen.K
			var low := sole.under(at.x, at.z) if sole != null else 0.0
			if low < INF:
				gap = minf(gap, (at.y - low) * -Kitchen.K - Footprint.THICK[part])
	check(gap < 0.02 and gap > -0.4, "%s: her weight is on you, not in the air (%.2f m)" % [what, gap])


## Skin above your eyes, before them and behind them, and none of it in them.
func in_the_crease() -> void:
	var foot := Transform3D(fr.body.foot_lay[1], fr.body.feet[1])
	var sole: Footprint.Sole = Footprint.soles[1]
	var gaps := []
	for past: float in [-0.75, 0.0, 0.75]:
		var at := pl.head() + pl.prone_dir * past
		var local := foot.affine_inverse() * at / Kitchen.K
		var low := sole.under(local.x, local.z)
		gaps.append((low - local.y) * Kitchen.K)
	check(gaps[0] < INF and gaps[1] < INF and gaps[2] < INF, "her toes close over your head (%s)" % [gaps])
	check(gaps[1] > 0.08 and gaps[1] < 0.9 and gaps[1] > maxf(gaps[0], gaps[2]), "and your face is in the crease under them, with room for your eyes")


func _check_under_her() -> void:
	await fresh(Friend.Mode.HUNTER, Vector3(-28, 0, 16))
	pl.global_position = Vector3(-28, 0.05, 0)
	await wait(0.2)
	fr._grace = 0.0
	fr.body.foot_yaw[1] = 0.0
	var here := pl.global_position
	var at := Footprint.landing(here * Vector3(1, 0, 1), 0.0, 1)
	while Footprint.contains(here + Vector3(0.35, 0, 0), at, 0.0, 1):
		at.x -= 0.1
	fr.body.feet[1] = at
	fr._land_foot(1, Friend.STOMP_FORCE, "stomp")
	await wait(1.0)
	check(pl.is_pinned and pl.fx.blackout < 0.1, "pinned, and you can see")
	# With your head under it, where it caught you: more of that in underfoot_tests.gd.
	on_your_body("pinned by a stomp", fr.body.feet[1], fr.body.foot_yaw[1], 1, 0.0)
	check(fr.soles[1].size() == 1 and fr.soles[1][0].w <= Friend.MOST_BLOOD, "a little of your blood is on her sole")
	var most: float = fr.soles[1][0].w
	for i in 12:
		fr._wear_off(1)
	check(fr.soles[1].is_empty() or fr.soles[1][0].w < most * 0.7, "it wears off as she walks")
	fr._lift_off()
	check(not pl.is_pinned, "free")

	Captivity.hurry = true
	# How she wipes her feet on you is in foot_tests.gd.
	for act: String in ["crush"]:
		await fresh(Friend.Mode.HUNTER, Vector3(-28, 0, 16))
		game._on_captured()
		game.captivity.trip.arrive()
		game.captivity.trip_over()
		await wait(0.6)
		game.captivity.start(act)
		await wait(11.0)
		check(pl.fx.blackout < 0.1, "you see it")
		# With your face in the crease, in_the_crease() looks at the room for it.
		on_your_body("captive, " + act, fr.body.feet[1], fr.body.foot_yaw[1], 1, 0.0)
		rests_on_you("captive, " + act)
		if Footprint.soles[1] != null:
			in_the_crease()
	Captivity.hurry = false


func _check_who_comes() -> void:
	for from: Array in [["the kitchen", Vector3(20, 0, -9)], ["the bedroom", Vector3(0, 0, 50)], ["the hall", Vector3(30, 0, 60)]]:
		await fresh(Friend.Mode.HUNTER, from[1])
		await fall_down()
		var t := 4.0
		while game.captivity == null and t < 60.0 and pl.floored > 0.0:
			await physics_frame
			t += 1.0 / 72
		check(game.captivity != null and game.captivity.finish != null, "from %s she comes and finds you lying there (%.0f s)" % [from[0], t])
		check(not pl.active and game.phase == game.Phase.KEPT, "and you have no say in it")
	await fresh(Friend.Mode.CLUELESS)
	await fall_down()
	await wait(15.0)
	check(game.captivity == null and fr.state != Friend.State.FELL and pl.health.cause in ["", "stepped on"], "a clueless her does nothing with you (%s, %s)" % [Friend.State.keys()[fr.state], pl.health.cause])
	await fresh()
	fr.away = true
	await fall_down()
	await wait(8.0)
	check(game.captivity == null, "nobody hears it while she is out")
	await fresh()
	fr.hear_fall(Vector3(-10, 0, -10) * Kitchen.K)
	var t := 0.0
	while fr.state == Friend.State.FELL and t < 40.0:
		await physics_frame
		t += 1.0 / 72
	check(game.captivity == null and fr.state != Friend.State.FELL and t < 40.0, "if you are gone she searches instead (%.0f s, %s)" % [t, Friend.State.keys()[fr.state]])


## Her sole over a place: how far it is above it, and above the floor. INF beside her foot.
func skin_over(at: Vector3) -> Vector2:
	var foot := Transform3D(fr.body.foot_lay[1], fr.body.feet[1])
	var local := foot.affine_inverse() * at / Kitchen.K
	var sole: Footprint.Sole = Footprint.soles[1]
	var low := sole.under(local.x, local.z) if sole != null else (0.0 if absf(local.x) < 1.0 and absf(local.z) < 2.5 else INF)
	return Vector2((low - local.y) * Kitchen.K, (foot * (Vector3(local.x, low, local.z) * Kitchen.K)).y if low < INF else INF)


## You were not to her taste. Her foot has to find you, wherever she has spat you.
func _check_spat_out() -> void:
	for n in 3:
		await fresh()
		seed(n)
		game.rehearse("taste", "finished")
		var t := 0.0
		var near := INF
		while not pl.health.dead and t < 150.0:
			await physics_frame
			t += 1.0 / 72
			if pl.trampled and fr.body.foot_lay[1] != null and Footprint.soles[1] != null and skin_over(pl.camera.global_position).y < INF:
				near = minf(near, skin_over(pl.camera.global_position).x)
		check(pl.health.cause == "spat out and stepped on", "spat out, she steps on you (%.0f s, %s)" % [t, pl.health.cause])
		var under := skin_over(pl.under_middle())
		check(under.y < 0.6, "and not next to you: her sole is %.2f m over the floor where you lie" % under.y)
		check(near > 0.05, "without going through your eyes (%.2f m)" % near)


func _check_endings() -> void:
	for end: Array in [["crush", "ground into the floor under her bare foot"], ["eat", "swallowed alive"], ["toilet", "flushed down her toilet"]]:
		await fresh()
		await fall_down()
		var t := 0.0
		while game.captivity == null and t < 40.0:
			await physics_frame
			t += 1.0 / 72
		if game.captivity == null:
			check(false, "she never came")
			continue
		var f: Finish = game.captivity.finish
		f.begin(end[0])
		t = 0.0
		var dark := 0.0
		var near := INF
		var near_at := 0.0
		var low := INF
		var bitten := 0
		var shut := false
		while not pl.health.dead and t < 150.0:
			await physics_frame
			t += 1.0 / 72
			if pl.fx.blackout > 0.9:
				dark += 1.0 / 72
			if end[0] == "crush" and fr.body.foot_lay[1] != null and Footprint.soles[1] != null:
				var skin := skin_over(pl.camera.global_position)
				if skin.x < near:
					near = skin.x
					near_at = game.captivity.finish.time
			if end[0] == "eat" and game.captivity.tasting.maw != null:
				bitten = maxi(bitten, game.captivity.tasting.eating.bites if game.captivity.tasting.eating != null else 0)
				shut = shut or game.captivity.tasting.maw.bite > 0.95
		check(pl.health.cause == end[1] and t > 20.0, "%s: slow (%.0f s), and then it is over: %s" % [end[0], t, pl.health.cause])
		check(dark < 2.0, "and you see nearly all of it (%.1f s dark)" % dark)
		if end[0] == "crush":
			check(fr.soles[1].size() > 0, "your blood is on her sole")
			low = skin_over(pl.under_middle()).y
			check(low < 0.6 and (fr.body.foot_lay[1] as Basis).y.y > 0.999, "at the end her whole foot lies flat on you (%.2f m over the floor)" % low)
			check(near > 0.05, "and her skin never goes through your eyes (%.2f m, after %.1f s)" % [near, near_at])
		if end[0] == "eat":
			check(shut and bitten == Eating.BITES, "she chews you first (%d bites)" % bitten)
		await wait(12.0)
		check(game.phase == game.Phase.CARD, "then the card")
		game.to_menu()
		await wait(0.2)
		check(not pl.held and not pl.trampled and not pl.in_water and fr.body.reach_point == null
			and absf(game.kitchen.toilet_water.position.y - Bathroom.BOWL.y * Kitchen.K) < 0.01, "nothing of it is left in the next run (%s %s %s %s %.2f)" % [pl.held, pl.trampled, pl.in_water, fr.body.reach_point, game.kitchen.toilet_water.position.y])
	var seen := {}
	await fresh()
	pl.global_position = Vector3(-28, 0.05, 0)
	for i in 60:
		Finish.last = ""
		seen[Finish.pick(game)] = true
	check(seen.size() == 3, "she can choose any of the three")
