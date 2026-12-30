extends SceneTree
## Run: godot --headless --path . --fixed-fps 72 -s tests/mind_tests.gd
## What she hears, where she thinks you are, and that she knows no more than that.
## Give a or b after -- for one part, so that they can run side by side.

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


func _until(what: Callable, seconds: float) -> float:
	var t := 0.0
	while t < seconds and not what.call():
		await physics_frame
		t += 1.0 / 72
	return t


## A new run, with her at `at` and you at `pos`, in layout units.
func fresh(pos: Vector3, at: Vector3, yaw := 0.0) -> void:
	game.to_menu()
	await wait(0.1)
	game.start(Friend.Mode.HUNTER)
	fr.traits = Friend.PLAIN
	fr.rng.seed = 7
	fr.knows = true
	fr._place_at(at * Kitchen.K, yaw)
	fr._wait = 1000.0
	pl.put(pos * Kitchen.K, 0.0)
	pl.health.hp.fill(1000.0)
	await wait(0.2)


func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	var part := "".join(OS.get_cmdline_user_args())
	game.SAVE = "user://test_mind_%s.cfg" % part
	game.SETTINGS = "user://test_mind_settings_%s.cfg" % part
	root.add_child(game)
	pl = game.player
	fr = game.friend
	await wait(0.4)
	if part in ["", "a"]:
		_ears()
		_kinds()
		await _measured()
		await _spreads()
		await _your_eyes()
	if part in ["", "b"]:
		await _over_there()
		await _no_cheating()
		await _finds_you()
	print("%d checks, %d failed" % [_count, _failed])
	quit(1 if _failed > 0 else 0)


func _ears() -> void:
	var e := Ears.new()
	check(e.hear("run", 54.0, true, false, false) == Ears.WAY, "running from 54 m: only where from")
	check(Ears.new().hear("run", 56.0, true, false, false) == Ears.NOTHING, "from 56 m nothing")
	check(Ears.new().hear("run", 109.0, false, true, true) == Ears.WAY, "twice as far when she is careful")
	var spot := -1.0
	for i in 60:
		e.tick(0.15)
		if e.hear("run", 40.0, true, false, false) == Ears.SPOT:
			spot = (i + 1) * 0.15
			break
	check(absf(spot - 5.0) < 0.3, "after five seconds of it she has you (%.1f)" % spot)
	e = Ears.new()
	e.hear("retch", 50.0, true, false, false)
	e.tick(20.0)
	check(e.hear("retch", 50.0, true, false, false) == Ears.SPOT, "and so has a second noise within a minute")
	e = Ears.new()
	e.hear("retch", 50.0, true, false, false)
	e.tick(61.0)
	check(e.hear("retch", 50.0, true, false, false) == Ears.WAY, "but not one after that")
	check(Ears.new().hear("breath", 14.0, true, false, false) == Ears.SPOT and Ears.new().hear("breath", 16.0, true, false, false) == Ears.NOTHING, "breathing is only heard close by, and then exactly")
	check(Ears.new().hear("trap", 170.0, true, false, false) == Ears.SPOT and Ears.new().hear("trap", 30.0, false, true, false) == Ears.NOTHING
		and Ears.new().hear("trap", 200.0, false, true, true) == Ears.SPOT, "a trap is heard in the whole room, and next door when she is careful")
	check(Ears.new().hear("car crash", 450.0, false, false, false) == Ears.SPOT, "a crash in the whole house")
	check(Ears.new().hear("crawl", 0.0, true, false, true) == Ears.NOTHING, "crawling is silent")
	check(Ears.new().hear("run", 40.0, true, false, false, 0.65) == Ears.NOTHING, "her television covers you")


## Every name that the game gives a noise is one that she knows.
func _kinds() -> void:
	var unknown := []
	var names := RegEx.create_from_string("\"([a-z, ]+)\"")
	var calls := 0
	for file in DirAccess.get_files_at("res://scripts"):
		if not file.ends_with(".gd"):
			continue
		for line in FileAccess.get_file_as_string("res://scripts/" + file).split("\n"):
			var at := maxi(line.find("player.sound("), maxi(line.find("p.sound("), line.find("\tsound(")))
			if at < 0:
				continue
			calls += 1
			var first := line.substr(at).get_slice("global_position", 0)
			for m in names.search_all(first):
				var said := m.get_string(1)
				if not Ears.KINDS.has(said) and not Ears.KINDS.keys().any(func(k: String) -> bool: return k.ends_with(said)):
					unknown.append(said)
	check(calls > 35 and unknown.is_empty(), "every noise has its line in Ears (%d of them, unknown %s)" % [calls, unknown])


func _measured() -> void:
	var map := Hunch.new()
	var took := 0.0
	var worst := 0.0
	var ticks := 0
	while not (map._whole and ticks > 0):
		var before := Time.get_ticks_usec()
		map.measure(fr)
		worst = maxf(worst, (Time.get_ticks_usec() - before) / 1000.0)
		took += (Time.get_ticks_usec() - before) / 1000.0
		ticks += 1
	var rooms := {}
	for i in map.spots.size():
		if not map._ways[i].is_empty():
			var room := Kitchen._between_walls(map.spots[i])
			rooms[room] = rooms.get(room, 0) + 1
	check(rooms.size() == 5 and rooms.values().min() > 60, "her map covers all five rooms (%s spots, %d places, %.0f ms in %d parts, %.1f at most)" % [rooms, map.places.size(), took, ticks, worst])
	map.at(fr, Vector3(0, 0, -8) * Kitchen.K)
	map.time = 1000.0
	for i in 400:
		map._spread(fr)
	var missed := 0
	for i in map.spots.size():
		missed += int(not map._ways[i].is_empty() and map._likely[i] < 0.0)
	check(missed == 0, "and from the kitchen you can get to every spot (%d missed)" % missed)
	check(map.places.all(func(p: Dictionary) -> bool: return not (p.sees as PackedInt32Array).is_empty()) and map.places.size() > 60, "she can look anywhere")


func _spreads() -> void:
	await fresh(Vector3(97, 0.02, 40), Vector3(28, 0, 4))
	fr.enabled = false
	var map := fr.hunch
	map.measure(fr, true)
	var k := Kitchen.K
	var start := Vector3(0, 0, -8) * k
	map.at(fr, start, 0.0, Vector3.LEFT)
	var reached := func() -> float:
		var far := 0.0
		for i in map.spots.size():
			if map._likely[i] > 0.0:
				far = maxf(far, map.spots[i].distance_to(start))
		return far
	fr.body.look_at_point = fr.body.eye() + Vector3(0, 50, -5)  # at nothing
	await wait(0.2)
	var worst := 0.0
	for i in 72 * 5:
		var before := Time.get_ticks_usec()
		map.tick(fr, 1.0 / 72)
		worst = maxf(worst, (Time.get_ticks_usec() - before) / 1000.0)
	var five: float = reached.call()
	for i in 72 * 5:
		map.tick(fr, 1.0 / 72)
	var ten: float = reached.call()
	check(five > 18.0 and five < 34.0 and ten > five + 15.0 and ten < 62.0, "it spreads as fast as you run (%.0f m after 5 s, %.0f after 10; %.2f ms at most)" % [five, ten, worst])
	var left := 0.0
	var right := 0.0
	for i in map.spots.size():
		if map.spots[i].x < start.x - 5.0:
			left += map.chance(i)
		elif map.spots[i].x > start.x + 5.0:
			right += map.chance(i)
	check(left > right * 2.0, "further the way you were going (%.1f to %.1f)" % [left, right])
	map.slow = true
	map.at(fr, start)
	for i in 72 * 10:
		map.tick(fr, 1.0 / 72)
	check(reached.call() < 25.0, "and slowly if you limp (%.0f m)" % reached.call())
	map.slow = false

	# She looks at the open floor in front of her.
	map.at(fr, start)
	map.time = 20.0
	fr._place_at(Vector3(6, 0, 14) * k, 0.0)
	for i in 40:
		map._spread(fr)
	var spot := Vector3(4, 0, -9) * k
	var open := map.nearest(spot)
	var under := map.nearest(Vector3(4, 0, -24) * k)
	var was := [map.chance(open), map.chance(under)]
	for i in 72 * 4:
		fr.body.look_at_point = spot
		await physics_frame
		map.tick(fr, 1.0 / 72)
	check(was[0] > 0.0 and map.chance(open) < was[0] * 0.05, "where she looks and finds nothing the chance is gone (%.3f, %.3f)" % [was[0], map.chance(open)])
	check(was[1] > 0.0 and map.chance(under) >= was[1] * 0.9, "but not under the counter, where she can't see (%.3f, %.3f)" % [was[1], map.chance(under)])
	var next := map.best(fr)
	check(next != Vector3.INF and game.kitchen.is_covered(next) or next.y > 1.5, "so that is where she looks next (%s)" % [(next / k).round()])
	map._open.fill(0.0)
	check(map.best(fr) == Vector3.INF, "and when nothing is left, she has no idea")
	map.stop()


## A glance at your way out gives it away.
func _your_eyes() -> void:
	var k := Kitchen.K
	var told := 0
	for turn: float in [PI / 2.0, 0.0]:
		await fresh(Vector3(-22, 0.02, 10), Vector3(-10, 0, -8))
		fr.enabled = false
		fr.hunch.measure(fr, true)
		fr.hunch.stop()
		pl.put(Vector3(-22, 0.02, 10) * k, turn)
		await wait(0.1)
		var door := Wits.door_of(game.kitchen, Kitchen.HOME)
		pl.rotation.y = 0.0
		for i in 60:
			if turn > 0.0:
				pl.rotation.y += wrapf(pl.facing().signed_angle_to((door - pl.head()) * Vector3(1, 0, 1), Vector3.UP), -PI, PI)
			fr.hunch.seen(fr, 1.0 / 72)
			await physics_frame
		var at := fr.hunch.gave_away()
		if turn > 0.0:
			told = int(at.distance_to(door) < 6.0 * k)
			check(told == 1, "she sees which hole you look at (%s)" % [(at / k).round()])
		else:
			check(at == Vector3.INF or at.distance_to(door) > 6.0 * k, "and not the one you don't look at")


## One noise from far away: she turns her head, listens, and only then has a look.
func _over_there() -> void:
	var k := Kitchen.K
	await fresh(Vector3(-39.5, 0.02, 27), Vector3(28, 0, -9), PI)
	var from := Vector3(12, 0.3, -9) * k
	fr.hear("run", from)
	check(fr.suspicion.last_known.distance_to(from) > 3.0 and fr.ears.told == Ears.WAY, "she doesn't know the spot")
	await wait(1.0)
	var off := fr._flat(fr.suspicion.last_known).angle_to(fr._flat(from))
	check(fr.state == Friend.State.INVESTIGATE and off < 0.25, "but where it came from (%.2f radians off)" % off)
	var stood := fr.body.ground
	await wait(4.0)
	check(fr.body.ground.distance_to(stood) < 2.0 and fr.careful(), "she stands still and listens")
	var t := await _until(func() -> bool: return fr.state == Friend.State.PEEK, 60.0)
	check(t < 60.0, "hears nothing more, and goes to look (after %.0f s)" % t)
	t = await _until(func() -> bool: return fr.state in [Friend.State.ROUTINE, Friend.State.LEAVING], 90.0)
	check(t < 90.0, "and in the end she lets it go (%.0f s)" % t)
	await fresh(Vector3(-39.5, 0.02, 27), Vector3(28, 0, -9), PI)
	fr.hear("run", from)
	await wait(4.0)
	fr.hear("slip", from)
	check(fr.suspicion.last_known.distance_to(from) < 0.1 and fr.suspicion.value > Suspicion.SEARCH_AT, "a second noise, and she comes straight for you")
	await fresh(Vector3(-39.5, 0.02, 27), Vector3(28, 0, -9), PI)
	fr.knows = false
	fr.hear("run", from)
	t = await _until(func() -> bool: return fr.state == Friend.State.ROUTINE and t > 1.0 or fr.suspicion.level == Suspicion.Level.CALM and fr._time > 5.0, 40.0)
	check(fr.body.ground.distance_to(Vector3(28, 0, -9) * k) < 4.0, "an insect isn't worth the walk")


## Once you are out of her sight she must not know where you went.
func _no_cheating() -> void:
	var k := Kitchen.K
	var here := Vector3(-10, 0.02, 0)
	await fresh(here, Vector3(10, 0, -4), PI / 2.0)
	fr._since_hunt = 0.0
	fr.suspicion.see(1.0, pl.global_position, 5.0)
	await wait(0.1)
	check(fr.state == Friend.State.HUNT, "she is after you")
	pl.put(Vector3(-30, 0.02, 80) * k, 0.0)  # under the bed, two rooms away
	var strange := false
	var last := fr.suspicion.last_known
	for i in 72 * 5:
		await physics_frame
		if fr.sees_player > 0.0:
			break
		strange = strange or fr.state in [Friend.State.PEEK, Friend.State.STOMP, Friend.State.REACH] or fr.body.look_at_point.distance_to(pl.global_position) < 20.0
	check(not strange, "vanish, and she looks at the floor where you were, not under what you are under now")
	await wait(1.0)
	check(fr.suspicion.last_known.distance_to(pl.global_position) > 40.0 and fr.hunch.on and fr.hunch.from.distance_to(last) < 1.0, "she goes on from where she saw you last")
	# Her foot is up, and you are gone.
	await fresh(here, Vector3(-6, 0, 3), PI / 4.0)
	fr.suspicion.see(1.0, pl.global_position, 5.0)
	fr._start_stomp()
	pl.put(Vector3(-30, 0.02, 80) * k, 0.0)
	var aimed := true
	while fr.state == Friend.State.STOMP:
		aimed = aimed and fr._stomp_target.distance_to(here * k) < 12.0
		await physics_frame
	check(aimed, "her foot comes down where you were")


## Run from her and hide, over and over. She has to be good at it, and not perfect.
func _finds_you() -> void:
	var k := Kitchen.K
	var found := 0
	var times := []
	var searched := []
	for run: Array in [[Vector3(-4, 0.02, -8), Vector3(-7, 0.02, -23)], [Vector3(10, 0.02, -6), Vector3(12, 0.02, 9)], [Vector3(-14, 0.02, 60), Vector3(-26, 0.02, 66)],
			[Vector3(-12, 0.02, 4), Vector3(-33, 0.02, -27)], [Vector3(74, 0.02, 56), Vector3(74, 0.02, 85)], [Vector3(24, 0.02, 60), Vector3(18, 0.02, 69)]]:
		await fresh(run[0], Vector3(run[0].x, 0, run[0].z) + Vector3(9, 0, 9), PI / 4.0)
		fr.rng.seed = 11 + times.size()
		fr._patience = 0.0
		fr.suspicion.see(1.0, pl.global_position, 5.0)
		pl.velocity = (run[1] - run[0]).normalized() * 5.0
		fr.hunch.seen(fr, 0.01)
		pl.put(run[1] * k, 0.0)
		pl.prone = true
		fr.traits = Friend.PLAIN.merged({patience = 0.6}, true)
		var looks := 0
		var was := Vector3.INF
		var t := 0.0
		while t < 240.0 and fr.captured_count == 0 and not (t > 8.0 and fr.state in [Friend.State.ROUTINE, Friend.State.LEAVING]):
			await physics_frame
			t += 1.0 / 72
			if fr.state == Friend.State.PEEK and fr.suspicion.last_known != was:
				was = fr.suspicion.last_known
				looks += 1
			if t > 6.0 and fr.sees_player > 0.05:
				found += 1
				break
		times.append(roundi(t))
		searched.append(looks)
	check(found >= 2, "she finds you in %d of 6 hiding places (after %s s, %s looks)" % [found, times, searched])
