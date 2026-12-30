extends SceneTree
## Run: godot --headless --path . --fixed-fps 72 -s tests/mind_tests.gd
## What she hears, where she thinks you are, and that she knows no more than that.
## Give a to f after -- for one part, so that they can run side by side.

var _failed := 0
var _count := 0
var game: Node3D
var pl: Player
var fr: Friend


func _initialize() -> void:
	# Breaking takes a real foot: "d kafka", for example.
	Rig.use_packed = OS.get_cmdline_user_args().size() > 1
	Character.chosen = OS.get_cmdline_user_args()[1] if Rig.use_packed else Character.chosen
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


## A look at the place she suspects is for her eyes alone. Her head carries you along in some scenes.
func _glances() -> void:
	await fresh(Vector3(56, 0, 47), Vector3(28, 0, 4))
	fr.enabled = false
	var b := fr.body
	b.look_at_point = b.eye() + b._forward() * 30.0 * Kitchen.K
	for i in 72:
		b.pose(1.0 / 72, false)
		await physics_frame
	var straight: Vector2 = b.living.eyes[0]
	var moved := 0.0
	var turned := 0.0
	for i in 40:
		var was := b.eye()
		b.glance = b.eye() + (b._forward() * 20.0 + b._side() * 12.0) * Kitchen.K
		b.pose(1.0 / 72, false)
		await physics_frame
		moved = maxf(moved, b.eye().distance_to(was))
		turned = maxf(turned, straight.distance_to(b.living.eyes[0]))
	check(turned > 0.1 and moved < 0.1, "she glances aside with her eyes only (%.2f, her head %.3f m in a tick)" % [turned, moved])


func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	var part: String = OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else ""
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
		await _glances()
	if part in ["", "b"]:
		await _over_there()
		await _no_cheating()
		await _finds_you()
	if part in ["", "c"]:
		_moods()
		_lessons()
		_theories()
		await _aims()
		await _kicks()
		await _toes()
		await _picks_up()
	if part in ["", "d"]:
		await _she_judges()
		await _asks()
		for limb: String in ["leg", "arm"]:
			if fr.body.rig != null:
				await _breaks(limb)
			await _eats(limb)
	if part in ["", "e"]:
		await _nurses()
		await _toy()
	if part in ["", "f"]:
		_plans()
		await _flour()
		await _fooled()
		await _drops()
		await _lets_you_go()
		await _keeps_in_mind()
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


func _moods() -> void:
	var m := Moods.new()
	check(m.now() == Moods.FINE and m.LOSSES[Moods.ANGRY] == 2 and m.LOSSES[Moods.OBSESSED] == 1, "calm at first")
	m.annoy(1.0)
	check(m.is_now(Moods.ANGRY) and m.haste() > 1.0, "what you take from her makes her angry, and quick")
	m = Moods.new()
	for i in Moods.ALWAYS:
		m.escaped("the door")
	check(m.is_now(Moods.OBSESSED) and m.silent(), "after %d escapes she thinks of nothing else, and is silent" % Moods.ALWAYS)
	m.losses = 1
	check(m.due(), "and one of your limbs is due")
	m.settled()
	check(not m.due(), "until she has had it")
	var n := Moods.new()
	n.from_dict(m.to_dict())
	check(n.escapes == m.escapes and n.now() == m.now(), "her mood is saved with the run")


func _lessons() -> void:
	var l := Lessons.new()
	for i in 2:
		l.dodged(1)
	check(l.side() == 0, "two dodges to the same side can be chance")
	l.dodged(1)
	check(l.side() == 1, "three are a habit")
	l.dodged(-1)
	check(l.side() == 0, "one to the other side and it is none")
	l.begin("ambush")
	l.worked(1)
	check(l.weight("ambush", 1) > 1.0, "what nearly worked comes back")
	for i in Lessons.FAILS:
		l.begin("bait")
		l._judge("bad", 1)
	check(l.weight("bait", 2) == 0.0 and l.weight("bait", 1 + Lessons.DROPPED) > 0.0, "what failed is dropped for some days")


func _theories() -> void:
	var t := Theories.new()
	check(t.top().is_empty(), "without a clue she has no theory")
	for i in 4:
		t.clue(game.kitchen, "food", Kitchen.HOME)
	check(not t.top().is_empty(), "with some she has one")


func _in_front(way: Vector3) -> void:
	await fresh(Vector3(-10, 0.02, 0), Vector3(-10, 0, 0) - way * 6.0, atan2(-way.x, -way.z))
	fr.traits = Friend.PLAIN.merged({cunning = 1.0}, true)
	fr._scheme_in = 1000.0
	fr.suspicion.see(1.0, pl.global_position, 5.0)
	await _until(func() -> bool: return fr.sees_player > 0.0, 1.0)


## Run, and her foot is already there. Jump late, and it isn't.
func _aims() -> void:
	var k := Kitchen.K
	await _in_front(Vector3(0, 0, -1))
	fr._start_stomp()
	fr.hunch.heading = Vector3.RIGHT
	fr.hunch.speed = 4.0
	var at := fr._where_you_will_be(1.0) - fr.suspicion.last_known
	check(at.x > 3.0 and absf(at.z) < 0.1, "she aims ahead of you when you run (%.1f m)" % at.x)
	fr.hunch.speed = 0.0
	for i in 3:
		fr.lessons.dodged(1)
	at = fr._where_you_will_be(1.0) - fr.suspicion.last_known
	check(at.dot(fr._forward().cross(Vector3.UP)) > 1.0 * k, "and to the side you always jump to")
	fr._feint = true
	var high := true
	var down := 0.0
	while fr.state == Friend.State.STOMP and fr.body.feet[fr._stomp_foot].y <= 0.01 or fr.state == Friend.State.STOMP and fr._time < 1.2 and down < 3.0:
		await physics_frame
		down += 1.0 / 72
		if fr._re_aim > 0.0:
			high = high and fr.body.feet[fr._stomp_foot].y > 3.0 * k
	check(high and not fr._feint, "a faked step stays in the air")


## From the frame where her foot has come down beside you.
func _missed(off: Vector3, speed: Vector3) -> void:
	await _in_front(Vector3(0, 0, -1))
	fr._start_stomp()
	fr._feint = false
	while fr._time < 1.15:
		await physics_frame
	var ahead := Vector3(0, 0, -1)
	pl.put(fr._stomp_target * Vector3(1, 0, 1) + ahead * off.z * Kitchen.K + Vector3(off.x * Kitchen.K, 0.02, 0), 0.0)
	pl.velocity = speed


func _kicks() -> void:
	var k := Kitchen.K
	await _missed(Vector3(0.3, 0, 5.0), Vector3.ZERO)
	var from := pl.global_position
	var hp := pl.health.hp.duplicate()
	var t := await _until(func() -> bool: return fr.state == Friend.State.KICK, 3.0)
	check(t < 1.5, "away from the stomp in front of her: the same foot kicks (after %.1f s)" % t)
	t = await _until(func() -> bool: return pl._tumbles > 0.0, 2.0)
	check(t < 1.0, "it hits you")
	var stomps := 0
	for i in 72 * 2:
		await physics_frame
		stomps += int(fr.state == Friend.State.STOMP)
	var far := pl.global_position.distance_to(from) / k
	check(far > 4.0 and far < 25.0, "you fly over the floor (%.1f)" % far)
	check(pl.health.hp != hp and not pl.health.dead, "it hurts and doesn't kill")
	check(stomps == 0 and pl._tumbles <= 0.0, "no second stomp, and you can move again")
	await _missed(Vector3(0.0, 0, -6.0), Vector3.ZERO)
	t = await _until(func() -> bool: return fr.state in [Friend.State.KICK, Friend.State.TOES], 2.0)
	check(t >= 2.0, "behind her heel you are safe from both")


func _toes() -> void:
	for tries: bool in [false, true]:
		await _missed(Vector3(0.0, 0, Footprint.HALF.y / Kitchen.K + 0.7), Vector3.ZERO)
		var t := await _until(func() -> bool: return fr.state == Friend.State.TOES, 3.0)
		check(t < 1.5, "close to her toes: they come for you (%.1f s)" % t)
		t = await _until(func() -> bool: return pl.is_pinned, 1.5)
		check(pl.is_pinned and fr.pin.by_toes and not pl.health.dead, "and hold you against the floor")
		if tries:
			fr.pin.struggle = fr.pin.needed
			await wait(0.1)
			check(fr.state == Friend.State.STUNNED, "with strength left you get out")
			continue
		var was := fr.captured_count
		t = await _until(func() -> bool: return fr.captured_count > was, 7.0)
		check(t > 2.0 and t < 6.0, "then her hand is there (after %.1f s)" % t)


func _picks_up() -> void:
	await _in_front(Vector3(0, 0, -1))
	pl.health.stamina = 2.0
	var was := fr.captured_count
	var stomps := false
	var t := 0.0
	while t < 14.0 and fr.captured_count == was:
		await physics_frame
		pl.health.stamina = minf(pl.health.stamina, 2.0)
		stomps = stomps or fr.state == Friend.State.STOMP
		t += 1.0 / 72
	check(t < 14.0 and not stomps, "out of breath: she only bends down and picks you up (after %.1f s)" % t)


# --- When she has you -------------------------------------------------------

func _kept() -> Captivity:
	await fresh(Vector3(-10, 0.02, 0), Vector3(-10, 0, 6))
	game._on_captured()
	game.captivity.trip.arrive()
	game.captivity.trip_over()
	await wait(0.3)
	game.captivity._at_the_window()
	pl.health = BodyHealth.new()
	pl.health.hp.fill(60.0)
	fr.traits = Friend.PLAIN.merged({cunning = 1.0}, true)
	fr.moods = Moods.new()
	return game.captivity


func _she_judges() -> void:
	var c := await _kept()
	check(c.choose() != "" and c.why != "", "she has a reason (%s)" % c.why)
	fr.moods.brave = 0.9
	var hard := 0
	for i in 300:
		hard += int(c.choose() in Captivity.FITS.brave)
	fr.moods.brave = 0.0
	var plain := 0
	for i in 300:
		plain += int(c.choose() in Captivity.FITS.brave)
	check(hard > plain, "if you are brave it gets dangerous more often (%d, %d of 300)" % [hard, plain])
	fr.moods.last_time = ["order", "obeyed"]
	var next := 0
	for i in 300:
		next += int(c.choose() == "redlight")
	fr.moods.last_time = ["", ""]
	var chance := 0
	for i in 300:
		chance += int(c.choose() == "redlight")
	check(next > chance * 1.5, "you obeyed: the next one is harder (%d, %d)" % [next, chance])
	fr.moods.losses = 9
	fr.moods.tales = [["ran", 0, 1], ["ran", 0, 1], ["climbed", 0, 1]]
	var due := c.choose()
	check(due in ["break", "eat limb"] and c.breaking.limb >= BodyHealth.Part.L_LEG, "too often away: a leg, because you ran (%s)" % due)


func _asks() -> void:
	var c := await _kept()
	Captivity.hurry = true
	c.start("ask")
	await wait(4.8)
	var theories := fr.theories.all.size()
	pl.set_physics_process(false)
	var t := 0.0
	while c.act == "ask" and t < 6.0:
		pl.hands[1].global_position = pl.head() + Vector3(0.45, -0.1, 0.1)
		pl.hands[1].gripping = true
		await physics_frame
		t += 1.0 / 72
	pl.set_physics_process(true)
	pl.hands[1].gripping = false
	check(c.act == "" and fr.past.times("told") > 0, "you point, and she believes it (%d theories)" % (fr.theories.all.size() - theories))
	Captivity.hurry = false


func _breaks(what: String) -> void:
	var c := await _kept()
	fr.moods.tales = [["ran", 0, 1], ["climbed", 1, 2]]
	Captivity.hurry = true
	c._asked = what
	c.start("break")
	var limb := c.breaking.limb
	var fits: bool = (limb < BodyHealth.Part.L_LEG) == (what == "arm")
	var stops := 0
	var t := 0.0
	while c.act == "break" and t < 90.0:
		await physics_frame
		t += 1.0 / 72
		stops = maxi(stops, int(c.breaking._now_in == "stops"))
	check(fits and pl.health.ruined[limb] and not pl.health.gone[limb] and not pl.health.dead, "%s: she breaks it (after %.0f s)" % [what, t])
	check(stops == 1 and pl.health.need("match", limb) == 0.0 and not fr.moods.due(), "after one stop, and no splint helps")
	check(c._broke and c.choose() not in ["break", "eat limb"], "one is enough until she catches you again")
	Captivity.hurry = false


func _eats(what: String) -> void:
	var c := await _kept()
	Captivity.hurry = true
	c._asked = what
	c.start("eat limb")
	var limb := c.breaking.limb
	var t := 0.0
	while c.act == "eat limb" and t < 90.0:
		await physics_frame
		t += 1.0 / 72
	check(pl.health.gone[limb] and pl.health.limbs() == 3 and not pl.health.dead, "%s: she eats it (after %.0f s)" % [what, t])
	check(pl.health.bleed[limb] == 0, "and holds it shut")
	pl.health.sleep()
	pl.health.restore(limb)
	check(pl.health.is_crushed(limb) and pl.health.gone[limb], "nothing brings it back")
	if what == "leg":
		check(pl.health.locomotion() == BodyHealth.Move.CRAWL, "with one leg you crawl")
	var other := BodyHealth.new()
	other.from_dict(pl.health.to_dict())
	check(other.gone[limb], "and it is saved like that")
	Captivity.hurry = false


func _nurses() -> void:
	var c := await _kept()
	pl.health.ruin(BodyHealth.Part.L_LEG, "test")
	var saved := false
	for i in 30:
		c.time = 11.0
		c.owning.mend(BodyHealth.Part.L_LEG, false)
		saved = saved or not pl.health.ruined[BodyHealth.Part.L_LEG]
	check(saved and not pl.health.is_crushed(BodyHealth.Part.L_LEG), "her nursing can bring a ruined leg back")


## Without arms and legs, for good.
func _toy() -> void:
	var c := await _kept()
	Captivity.hurry = true
	for part: int in [BodyHealth.Part.L_ARM, BodyHealth.Part.R_ARM, BodyHealth.Part.L_LEG, BodyHealth.Part.R_LEG]:
		pl.health.lose(part, "test")
	c.act = "eat limb"
	c._finish(0.0, 0.0)
	check(c.toy.on, "all four gone: her toy")
	pl.health.damage(BodyHealth.Part.THORAX, 999.0, "test")
	pl.health.die_of("test")
	check(not pl.health.dead, "she doesn't let you die")
	var did := {}
	fr.dirt = 0.5  # she only wipes feet that need it
	for share: float in [0.1, 0.4, 0.6, 0.75]:
		game.clock = share * Needs.DAY
		for i in 20:
			did[c.choose()] = true
	check(did.has("shoe") and did.has("squeeze") and did.has("leash") and did.has("rag"), "her day decides what for %s" % [did.keys()])
	pl.needs.level.food = 20.0
	c.last_act = ""
	check(c.choose() == "stuffed", "and she feeds you")
	c.act = ""
	c.place = "dollhouse"
	c.start("stuffed")
	var t := await _until(func() -> bool: return c.act != "stuffed", 40.0)
	check(pl.needs.level.food > 60.0, "whether you want it or not (%.0f s)" % t)
	for i in 3:
		c.toy.slept()
		c.toy.remark()
	check(c.toy.warned == 2 and fr.quiet_with_you > 0.3, "two warnings, and she talks to you less every day")
	pl.needs.level.food = 90.0
	pl.needs.level.water = 90.0
	check(c.choose() == "tongue", "then she has had enough of your crying")
	c.act = ""
	c.start("tongue")
	t = await _until(func() -> bool: return c.act != "tongue", 40.0)
	check(pl.voice.mute and not pl.health.dead and c.choose() != "tongue", "and you have nothing to say any more (%.0f s)" % t)
	# A day of it, with everything really happening.
	Captivity.hurry = false
	game.clock = 0.3 * Needs.DAY
	pl.needs.level.energy = 90.0
	t = await _until(func() -> bool: return pl.health.dead or game.phase != game.Phase.KEPT, 90.0)
	check(t >= 89.0 and not pl.health.dead and pl.mind.share() >= 0.45 and game.captivity == c and not c.free, "it goes on, with a clear head (%.0f s later)" % t)


# --- Plans, and what comes of them ------------------------------------------

func _plans() -> void:
	game.to_menu()
	game.start(Friend.Mode.HUNTER)
	fr.knows = true
	fr.plan.make(fr)
	check(fr.plan.goal == "", "without a clue there is nothing to plan")
	fr.theories.add(Vector3(8.5, 0.1, 45.0) * Kitchen.K, 0.5, "food")
	fr.plan.make(fr)
	check(fr.plan.goal == "find your nest" and fr.plan.steps.slice(0, 2) == ["flour", "read flour"], "a theory is tested first (%s)" % fr.plan.words())
	fr.plan.upset("you were somewhere else")
	check(fr.plan.goal == "" and fr.plan.steps.is_empty(), "something she didn't count on, and she thinks again")
	fr.nest_known = true
	fr.plan.make(fr)
	check(fr.plan.goal == "catch you" and fr.plan.steps.size() >= 2, "once she knows where you live she is after you (%s)" % fr.plan.words())
	fr.nest_known = false
	fr.plan.make(fr)
	fr.night()
	check(fr.flour.on, "she lays the flour while you sleep")


func _flour() -> void:
	var home := Vector3(8.5, 0.1, 45.0)
	for walked: bool in [true, false]:
		await fresh(Vector3(-4, 0, 8), Vector3(70, 0, 60))
		fr.traits = Friend.PLAIN.merged({cunning = 1.0}, true)
		fr.theories.add(home * Kitchen.K, 0.5, "food")
		var sure: float = fr.theories.top().sure
		var door := Wits.door_of(fr.kitchen, home * Kitchen.K) * Vector3(1, 0, 1)
		fr.flour.lay(home * Kitchen.K, door, fr.kitchen)
		var side := Vector3(Flour.RADIUS + 1.0, 0, 0) * Kitchen.K
		for i in 60:
			pl.put(door - side + side * 2.0 * i / 59.0 + Vector3(0, 0.02, 0 if walked else (Flour.RADIUS + 0.5) * Kitchen.K), 0.0)
			await physics_frame
			await physics_frame
		check(fr.flour.trodden() == walked, "%s through it: %d prints" % ["straight" if walked else "not", fr.flour.prints])
		pl.put(Vector3(-4, 0, 8) * Kitchen.K, 0.0)
		fr.flour.age = Flour.WAITS + 1.0
		check(fr.perform(fr.trick_of("read flour")), "she goes to read it")
		await _until(func() -> bool: return not fr.flour.on, 60.0)
		check(fr.theories.proven() if walked else fr.theories.near(home * Kitchen.K).is_empty() or fr.theories.near(home * Kitchen.K).sure < sure, "and %s" % ("now she knows" if walked else "believes it less"))


## The same trick twice. The second time she looks for whoever sent it.
func _fooled() -> void:
	await fresh(Vector3(74, 0, 64.5), Vector3(-14, 0, 2))
	fr.traits = Friend.PLAIN.merged({cunning = 1.0}, true)
	var at := Vector3(-24, 0.1, 14) * Kitchen.K
	fr.hear("trap", at, 0.9)
	check(fr.suspicion.last_known.distance_to(at) < 1.0, "a noise that nobody makes: she comes to it")
	await _until(func() -> bool: return fr.lessons.decoys > 0, 60.0)
	check(fr.lessons.decoys == 1, "and finds nobody")
	fr.suspicion.calm()
	fr._set_state(Friend.State.ROUTINE)
	fr._place_at(Vector3(-14, 0, 2) * Kitchen.K, 0.0)
	fr.hear("trap", at, 0.9)
	check(fr.suspicion.last_known.distance_to(at) > 2.0 * Kitchen.K, "the next time she looks for whoever did it")
	check(fr.suspicion.last_known.distance_to(pl.global_position) > 30.0 * Kitchen.K, "without knowing where you really are")


func _drops() -> void:
	await fresh(Vector3(-4, 0, 8), Vector3(70, 0, 60))
	fr.traits = Friend.PLAIN.merged({cunning = 1.0}, true)
	var heavy := ""
	for kind: String in Item.KINDS:
		if Item.KINDS[kind].get("heavy", false):
			heavy = kind
			break
	for high: float in [2.0, 26.0]:
		fr.ears.last = ""
		var i: Item = game._add_item(heavy, Vector3(-20, 0, 8) * Kitchen.K + Vector3(0, high, 0))
		i.touched = true
		var heard := {}
		for n in 72 * 4:
			await physics_frame
			heard[fr.ears.last] = true
		check(heard.has("drop") == (high > 10.0), "%s from %.0f m: %s" % [heavy, high, "heard in the whole house" if high > 10.0 else "nothing"])
		i.queue_free()


## She watches you go home, and then she knows.
func _lets_you_go() -> void:
	await fresh(Vector3(-2, 0, 46), Vector3(-7, 0, 64))
	fr.traits = Friend.PLAIN.merged({cunning = 1.0}, true)
	var d := pl.global_position - fr.body.ground
	fr._place_at(fr.body.ground, atan2(-d.x, -d.z))
	pl.put(pl.global_position, atan2(-d.x, -d.z))
	fr.suspicion.last_known = pl.global_position
	await wait(0.5)
	check(fr.perform(fr.trick_of("let go")), "she only looks at you")
	await wait(2.0)
	check(fr.trick != null and fr.sees_player > 0.0, "and sees you")
	pl.put(Vector3(8.5, 0, 47) * Kitchen.K, 0.0)
	await _until(func() -> bool: return fr.trick == null, 25.0)
	var t: Dictionary = fr.theories.top()
	check(not t.is_empty() and t.sure >= 0.5 and t.why == "followed", "you went in under something, and she believes that you live there (%s)" % fr.theories.words())
	await fresh(Vector3(-4, 0, 8), Vector3(-34, 0, -14))
	fr.traits = Friend.PLAIN.merged({cunning = 1.0}, true)
	d = pl.global_position - fr.body.ground
	fr._place_at(fr.body.ground, atan2(-d.x, -d.z))
	pl.put(pl.global_position, atan2(d.x, d.z))
	fr.suspicion.last_known = pl.global_position
	await wait(0.3)
	fr.perform(fr.trick_of("let go"))
	await _until(func() -> bool: return fr.state == Friend.State.HUNT, 12.0)
	check(fr.state == Friend.State.HUNT, "look back for too long, and she comes")


func _keeps_in_mind() -> void:
	await fresh(Vector3(-4, 0, 8), Vector3(70, 0, 60))
	fr.moods.escapes = 3
	fr.moods.anger = 0.9
	fr.moods.tales = [["ran", 0, 1]]
	fr.lessons.decoys = 2
	fr.lessons.dodges[1] = 3
	fr.theories.add(Vector3(8.5, 0.1, 45.0) * Kitchen.K, 0.5, "food")
	pl.health.ruined[BodyHealth.Part.L_ARM] = true
	pl.health.gone[BodyHealth.Part.R_LEG] = true
	pl.health.hp[BodyHealth.Part.R_LEG] = 0.0
	game._save_run()
	game.to_menu()
	fr.forget()
	game.resume()
	check(fr.moods.escapes == 3 and fr.moods.is_now(Moods.ANGRY) and fr.moods.tales.size() == 1, "in the morning she is still angry")
	check(fr.lessons.decoys == 2 and fr.lessons.side() == 1 and fr.theories.all.size() == 1, "and hasn't forgotten a thing")
	check(pl.health.ruined[BodyHealth.Part.L_ARM] and pl.health.gone[BodyHealth.Part.R_LEG], "nothing has grown back either")
	game.to_menu()
	game.start(Friend.Mode.HUNTER)
	check(fr.moods.escapes == 0 and fr.lessons.decoys == 0 and fr.theories.all.is_empty() and pl.health.limbs() == 4, "a new run, and she knows nothing about you")
	game._erase_run()
