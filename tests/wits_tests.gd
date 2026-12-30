extends SceneTree
## Run: godot --headless --path . --fixed-fps 72 -s tests/wits_tests.gd
## What she learns about you, and what she does with it. The last part adds a hiding place, a
## food and a trick she has never heard of, and she has to use all three by herself.

var _failed := 0
var _count := 0
var game: Node3D
var pl: Player
var fr: Friend


class Whistle extends Trick:
	var done := 0
	var seen := 0

	func _init() -> void:
		id = "whistle"

	func appeal(_her: Friend) -> float:
		return 1.0

	func watch(_her: Friend, _dt: float) -> void:
		seen += 1

	func tick(her: Friend, _dt: float) -> bool:
		done += 1
		return her._time > 1.0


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


## A new run, with her at `at` (layout units) and you at `pos` (metres).
func fresh(pos: Vector3, at := Vector3(28, 0, 4), mode := Friend.Mode.HUNTER) -> void:
	game.to_menu()
	await wait(0.1)
	game.start(mode)
	fr.traits = Friend.PLAIN
	fr.rng.seed = 7
	fr._place_at(at * Kitchen.K, 0.0)
	fr._wait = 1000.0
	pl.put(pos, 0.0)
	pl.health.hp.fill(1000.0)
	await wait(0.2)


func _until(what: Callable, seconds: float) -> float:
	var t := 0.0
	while t < seconds and not what.call():
		await physics_frame
		t += 1.0 / 72
	return t


func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	var part := "".join(OS.get_cmdline_user_args())
	game.SAVE = "user://test_wits_%s.cfg" % part
	game.SETTINGS = "user://test_wits_settings_%s.cfg" % part
	root.add_child(game)
	pl = game.player
	fr = game.friend
	await wait(0.4)
	# Give a, b or c after -- for one part, so that they can run side by side.
	if part in ["", "a"]:
		_memory()
		await _search()
		await _sweeps()
		await _traces()
		await _lying_in_wait()
		await _new_things()
		await _saved()
	if part in ["", "b"]:
		await _tricks()
	if part in ["", "c"]:
		await _whole_house()
	print("%d checks, %d failed" % [_count, _failed])
	quit(1 if _failed > 0 else 0)


func _memory() -> void:
	var w := Wits.new()
	var k := Kitchen.K
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	check(w.haunt(rng) == Vector3.INF and w.favourite(rng) != "", "at first she knows nothing about you")
	var table := Vector3(14, 0, 4) * k
	var sofa := Vector3(75, 0, 80) * k
	w.hour = 0.1
	for i in 6:
		w.note(table + Vector3(i * 0.5, 0, 0) * k, 0.5)
	w.hour = 0.9
	w.note(sofa, 2.0)
	check(w.habits.size() == 2 and w.how_sure(table) > 2.5 and w.how_sure(Vector3(-30, 0, -20) * k) == 0.0, "places close together are one place to her")
	var count := func(hour: float) -> int:
		w.hour = hour
		var n := 0
		for i in 200:
			n += int(w.haunt(rng).distance_to(table) < 9.0 * k)
		return n
	var morning: int = count.call(0.1)
	var night: int = count.call(0.9)
	check(morning > night + 40 and night > 10, "she knows at what time you are where, but isn't predictable (%d and %d of 200)" % [morning, night])
	var before := w.how_sure(table)
	w.checked(table)
	check(w.how_sure(table) < before, "finding nothing makes her doubt it")
	w.note(Kitchen.HOME, 1.0)
	w.note(Kitchen.HOME + Vector3(-1, 0, 0.5), 1.0)
	check(w.how_sure(Kitchen.HOME) == 2.0, "the mouse hole is one place")
	for i in 60:
		w.sleep()
	check(w.habits.is_empty(), "she forgets what you no longer do")
	for i in 100:
		w.note(Vector3(i * 9.0 - 40.0, 0, 0) * k, 1.0)
	check(w.habits.size() <= Wits.MOST, "she only remembers so much")


## The same room, once too often.
func _sweeps() -> void:
	var k := Kitchen.K
	await fresh(Vector3(97.5, 0.02, 38.5) * k)
	fr._place_at(Vector3(10, 0, -9) * k, -PI / 2.0)
	fr.knows = true
	var from := Vector3(24, 0.5, -8) * k
	fr.hear("trap", from)
	await wait(1.0)
	fr.hear("trap", from)
	check(not fr.wits.fed_up(from), "one noise that goes on is one noise")
	await wait(Wits.APART + 1.0)
	fr.hear("trap", from + Vector3(-12, 0, 6) * k)
	check(fr.wits.fed_up(from), "a second one from the same room is one too many")
	var t := await _until(func() -> bool: return fr.trick == fr.sweep, 30.0)
	var all := Sweep.places(game.kitchen, Kitchen._between_walls(from)).size()
	check(fr.trick == fr.sweep and all > 12, "and she goes over all of the room (after %.0f s, %d places)" % [t, all])
	t = await _until(func() -> bool: return fr.trick != fr.sweep, 60.0 * 8.0)
	check(fr.sweep.seen >= all - 2 and fr.state == Friend.State.ROUTINE, "until she has looked everywhere (%d places, %.0f s)" % [fr.sweep.seen, t])
	check(not fr.wits.fed_up(from), "then she has had enough of it")
	fr.hear("trap", Kitchen.HOME)
	await wait(Wits.APART + 1.0)
	fr.hear("trap", Kitchen.HOME)
	check(not fr.wits.fed_up(from) and not fr.wits.fed_up(Kitchen.HOME), "noises in the mouse hole don't count")


## Where she looks after you got away.
func _search() -> void:
	var k := Kitchen.K
	await fresh(Kitchen.HOME)
	fr.enabled = false
	var from := Vector3(-2, 0, -6) * k
	var under := Vector3(2, 0, -6) * k
	var ahead := 0
	var known := 0
	var twice := 0
	var map := fr.hunch
	map.measure(fr, true)
	for i in 60:
		fr.wits = Wits.new()
		map.at(fr, from, 12.0, Vector3.RIGHT)
		for n in 40:
			map._spread(fr)
		var next := map.best(fr)
		ahead += int(next.x > from.x)
		map.looked(next)
		twice += int(map.best(fr).distance_to(next) < 1.0 * k)
		fr.wits.note(under, 5.0)
		map.at(fr, from + Vector3(-20, 0, 0) * k, 12.0)
		for n in 40:
			map._spread(fr)
		known += int(map.best(fr).distance_to(under) < 9.0 * k)
	map.stop()
	check(ahead > 45, "she looks the way you were running (%d of 60)" % ahead)
	check(known > 25, "and where you have hidden before (%d of 60)" % known)
	check(twice == 0, "but not twice at the same place (%d)" % twice)


func _traces() -> void:
	var k := Kitchen.K
	await fresh(Kitchen.HOME)
	var where := Vector3(24, 0, -8) * k
	fr._place_at(Vector3(10, 0, -9) * k, -PI / 2.0)
	pl.global_position = where
	fr.knows = true
	fr.hostile = false  # so that she doesn't look at you while you eat
	game._on_consumed("sugar")
	pl.global_position = Kitchen.HOME
	fr.hostile = true
	fr._path = PackedVector3Array([Vector3(16, 0, -9) * k])
	var t := await _until(func() -> bool: return fr.trick != null, 6.0)
	check(fr.trick is Tricks.Check and fr.wits.how_sure(where) >= 1.0 and fr.wits.tastes.get("sugar", 0) == 1,
		"she finds your crumbs, and learns what you like (%.1f s)" % t)
	t = await _until(func() -> bool: return fr.trick == null, 30.0)
	check(t < 30.0 and fr.state == Friend.State.ROUTINE and fr._flat(where).length() < 16.0 * k, "she has a closer look at them")
	pl.global_position = Kitchen.HOME
	fr.wits._traces.clear()
	game._on_consumed("sugar")
	check(fr.wits._traces.is_empty(), "nobody finds crumbs in the mouse hole")
	var item: Item = game._add_item("match", where + Vector3(0, 0.3, 0))
	fr._path.clear()
	fr._place_at(Vector3(10, 0, -9) * k, -PI / 2.0)
	await wait(1.5)
	check(fr.trick == null, "what always lay there is nothing to her")
	fr._place_at(Vector3(10, 0, -9) * k, -PI / 2.0)
	fr._path = PackedVector3Array([Vector3(16, 0, -9) * k])
	item.touched = true
	await _until(func() -> bool: return fr.trick != null, 3.0)
	check(fr.trick is Tricks.Check and item.found, "but she notices what you moved")


func _lying_in_wait() -> void:
	var k := Kitchen.K
	var table: Rect2 = game.kitchen.covers[-1].rect
	var home := Vector3(table.get_center().x, 0.05, table.get_center().y)
	await fresh(home, Vector3(70, 0, 60))
	fr.knows = true
	check(Tricks.Ambush.new().appeal(fr) == 0.0, "she can't lie in wait for someone she knows nothing about")
	fr.wits.note(home, 4.0)
	var trick := Tricks.Ambush.new()
	check(fr.perform(trick), "she starts an ambush")
	check(fr.quiet_feet, "on tiptoe")
	var t := await _until(trick.waiting, 90.0)
	var door := Wits.door_of(game.kitchen, home)
	check(t < 90.0 and fr.body.ground.distance_to(door) < 20.0 * k and Kitchen._between_walls(fr.body.ground) == Kitchen._between_walls(door),
		"she stands by the way out (%.0f units away, after %.0f s)" % [fr.body.ground.distance_to(door) / k, t])
	await wait(4.0)
	check(fr.state == Friend.State.TRICK and fr._swing_foot < 0 and fr.dread() == 0.0, "without a move or a warning")
	fr.hear("slip", home, 0.5)
	await wait(0.5)
	check(fr.state == Friend.State.TRICK, "a noise doesn't give her away")
	pl.global_position = door + Vector3(0, 0.1, 0)
	var noticed := [false]
	t = await _until(func() -> bool:
		noticed[0] = noticed[0] or fr.state == Friend.State.NOTICED
		return fr.state in [Friend.State.HUNT, Friend.State.STOMP], 8.0)
	check(t < 8.0 and not noticed[0] and not fr.quiet_feet and fr.trick == null, "come out, and she is on you at once (%.1f s)" % t)
	await fresh(Kitchen.HOME)
	fr.knows = true
	fr.wits.note(Kitchen.HOME, 4.0)
	trick = Tricks.Ambush.new()
	fr.perform(trick)
	t = await _until(func() -> bool: return fr.trick == null, 150.0)
	check(t < 150.0 and fr.state == Friend.State.ROUTINE, "beside the mouse hole she gives up in the end (%.0f s)" % t)


func _tricks() -> void:
	var k := Kitchen.K
	# Every one of them, from every room, and nothing is left of it afterwards.
	for i in Tricks.all().size():
		for from: Vector3 in [Vector3(2, 0, -13), Vector3(54, 0, 5), Vector3(-5, 0, 60), Vector3(27, 0, 60), Vector3(80, 0, 60)]:
			await fresh(Kitchen.HOME, from)
			fr.knows = true
			fr.wits.note(Vector3(2, 0, -6) * k, 3.0)
			fr.wits.note(Vector3(56, 0, 47) * k, 3.0)
			fr.wits.tastes = {"biscuit": 3, "sweat": 9}
			var t: Trick = fr.tricks[i]
			if not fr.perform(t):
				check(false, "%s starts at %s" % [t.id, from])
				continue
			var spent := await _until(func() -> bool: return fr.trick == null, 220.0)
			if spent >= 220.0 or fr.state != Friend.State.ROUTINE or fr.body.reach_point != null or fr.quiet_feet or fr.listening:
				check(false, "%s from %s ends well (%.0f s, %s)" % [t.id, from, spent, Friend.State.keys()[fr.state]])
			if t.id == "bait":
				var left := get_nodes_in_group("items").filter(func(n: Item) -> bool: return n.laid != Vector3.ZERO and not n.is_queued_for_deletion())
				if left.size() != 1 or left[0].kind != "biscuit" or game.kitchen.is_covered(left[0].global_position):
					check(false, "the bait is what you like to eat, in the open (%s)" % [left])
		check(true, "she can do '%s' in every room" % fr.tricks[i].id)
	# Broken off half way.
	await fresh(Kitchen.HOME)
	fr.knows = true
	fr.wits.note(Vector3(2, 0, -6) * k, 3.0)
	fr.perform(fr.tricks[3])
	await wait(3.0)
	game.leave()
	await wait(0.2)
	check(fr.trick == null and fr.body.reach_point == null, "leaving the run ends her trick")


## 25 minutes of her life, to see where she goes and what she does.
func _whole_house() -> void:
	await fresh(Kitchen.HOME)
	fr._wait = 0.0
	fr.knows = true
	fr.traits = Friend.PLAIN.merged({cunning = 1.0, sneak = 0.0}, true)
	fr.wits.note(Vector3(2, 0, -6) * Kitchen.K, 3.0)
	fr.wits.note(Vector3(56, 0, 47) * Kitchen.K, 3.0)
	var rooms := {}
	var tricks := {}
	var busy := 0
	var gap := 0.0
	var away := {}
	var order: Array[String] = []
	game.phase = game.Phase.CARD  # nobody eats, sleeps or dies meanwhile
	game._card_read = false
	const LONG := 72 * 1500
	for i in LONG:
		await physics_frame
		if not fr.enabled:
			break
		var room := Kitchen._between_walls(fr.body.ground)
		for r: int in [-1, 0, 1, 2, 3]:
			away[r] = 0.0 if r == room else away.get(r, 0.0) + 1.0 / 72
			gap = maxf(gap, away[r])
		rooms[room] = rooms.get(room, 0.0) + 1.0 / 72
		game.kitchen.door.watch(fr)
		if fr.trick != null:
			busy += 1
			if fr._time < 0.02 and fr.trick in fr.tricks:
				tricks[fr.trick.id] = tricks.get(fr.trick.id, 0) + 1
				order.append(fr.trick.id)
	check(rooms.size() == 5 and rooms.values().min() > 50.0, "she uses all five rooms (%s s)" % [rooms.values().map(func(s: float) -> int: return int(s))])
	check(gap < 600.0, "and leaves none of them alone for long (%.0f s)" % gap)
	# The sock and the console need somebody who moves in there or jumps on the button, and her
	# soles somebody to come down on. tests/sole_tests.gd plays those, tests/car_tests.gd the cars.
	# Looking for shoes is rare, so in 25 minutes one of the two may still be to come.
	const RARE := ["shoes", "old boot"]
	# These wait for something you do. tests/mind_tests.gd and tests/action_tests.gd play them.
	const NEEDS_YOU := ["worst hour", "hum phone", "play dumb", "false leave", "let go", "follow", "flour", "read flour", "weak", "other side", "wait out", "ponder"]
	var never := fr.tricks.filter(func(t: Trick) -> bool: return not tricks.has(t.id) and t.id not in ["sock", "console", "car"] + NEEDS_YOU and t is not SoleTricks.OnYou)
	check(never.size() <= 1 and never.all(func(t: Trick) -> bool: return t.id in RARE and t.appeal(fr) > 0.0) \
		and "sock" not in tricks and "console" not in tricks, "she has tried every trick (%s, never %s)" % [tricks, never.map(func(t: Trick) -> String: return "%s %.1f" % [t.id, t.appeal(fr)])])
	check(busy > 0.1 * LONG and busy < 0.65 * LONG, "but does her chores as well (%.0f %% tricks)" % (100.0 * busy / LONG))


## Whatever is added later, she uses without a change to her own code.
func _new_things() -> void:
	var k := Kitchen.K
	await fresh(Kitchen.HOME)
	var kitchen: Kitchen = game.kitchen
	var rect := Rect2(Vector2(-12, 14) * k, Vector2(6, 6) * k)
	kitchen._cover(rect, 1.0 * k, Vector3(1, 0, 0))
	var middle := Vector3(rect.get_center().x, 0.5, rect.get_center().y)
	fr.enabled = false
	var found := 0
	var map := fr.hunch
	for i in 30:
		fr.wits = Wits.new()
		map.at(fr, middle + Vector3(6, 0, 0) * k, 12.0)
		for n in 40:
			map._spread(fr)
		# One search is a handful of places.
		for look in 5:
			var next := map.best(fr)
			if next == Vector3.INF:
				break
			if kitchen.cover_at(next) == kitchen.covers.size() - 1:
				found += 1
				break
			map.looked(next)
	map.stop()
	check(found > 15, "she searches a new hiding place (in %d of 30 searches)" % found)
	fr.wits.tastes = {"real_cake": 1}
	check(fr.wits.favourite(fr.rng) == "real_cake", "she baits you with any food you eat")
	fr.enabled = true
	var mine := Whistle.new()
	fr.tricks.append(mine)
	fr.traits = Friend.PLAIN.merged({cunning = 1.0}, true)
	await wait(1.0)
	check(mine.seen > 50, "a new trick can look out for its moment")
	fr._wait = 0.0
	var tries := 0
	while mine.done == 0 and tries < 12:
		tries += 1
		fr.trick = null
		fr._set_state(Friend.State.ROUTINE)
		fr._scheme_in = 0.0
		if not fr._scheme():
			continue
		await wait(0.1)
	check(mine.done > 0, "and she does it by herself (after %d tricks)" % tries)
	fr.tricks.erase(mine)


func _saved() -> void:
	await fresh(Kitchen.HOME)
	fr.wits.note(Vector3(2, 0, -6) * Kitchen.K, 3.0)
	fr.wits.tastes = {"grape": 2}
	fr.wits.trace("food", Vector3(5, 0, 5), "grape")
	game._save_run()
	game.to_menu()
	game.resume()
	check(fr.wits.how_sure(Vector3(2, 0, -6) * Kitchen.K) == 3.0 and fr.wits.tastes.get("grape") == 2 and fr.wits._traces.size() == 1, "what she knows is saved")
	game.to_menu()
	game.start(Friend.Mode.HUNTER)
	check(fr.wits.habits.is_empty(), "and a new run starts from nothing")
	game._erase_run()
